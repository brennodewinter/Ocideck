#!/usr/bin/env python3
"""Check both supported Mac CPUs and the bundled Whisper deployment target.

Read Mach-O headers directly, so fixtures exercise the same gate on Linux and
Windows. Signing/notarization still establish executable validity separately.
The existing host-specific ffmpeg helper is outside this startup/Whisper gate;
it was already arm64-only in the published 0.7.14 bundle.
"""

import argparse
from pathlib import Path
import plistlib
import re
import struct
import sys


REQUIRED = {"arm64", "x86_64"}
CPUS = {0x01000007: "x86_64", 0x0100000C: "arm64"}
THIN = {
    b"\xcf\xfa\xed\xfe": ("<", 32),
    b"\xfe\xed\xfa\xcf": (">", 32),
    b"\xce\xfa\xed\xfe": ("<", 28),
    b"\xfe\xed\xfa\xce": (">", 28),
}
FAT = {
    b"\xca\xfe\xba\xbe": (">", False),
    b"\xbe\xba\xfe\xca": ("<", False),
    b"\xca\xfe\xba\xbf": (">", True),
    b"\xbf\xba\xfe\xca": ("<", True),
}
LC_VERSION_MIN_MACOSX = 0x24
LC_BUILD_VERSION = 0x32
PLATFORM_MACOS = 1


class ArchitectureError(ValueError):
    pass


def slice_cpu(stream, header, offset, size, maximum_macos):
    layout = THIN.get(header[:4])
    if layout is None or size < layout[1] or len(header) < layout[1]:
        raise ArchitectureError("missing or truncated Mach-O slice")
    endian, header_size = layout
    cpu = struct.unpack_from(endian + "I", header, 4)[0]
    if maximum_macos is not None:
        check_deployment_target(stream, header, offset, size, layout, cpu, maximum_macos)
    return cpu


def check_deployment_target(stream, header, offset, size, layout, cpu, maximum):
    endian, header_size = layout
    count, length = struct.unpack_from(endian + "II", header, 16)
    if length > size - header_size or count > length // 8:
        raise ArchitectureError("invalid Mach-O deployment load command table")
    end = offset + header_size + length
    cursor = offset + header_size
    raw_version = None
    for _ in range(count):
        if end - cursor < 8:
            raise ArchitectureError("truncated Mach-O load command header")
        stream.seek(cursor)
        command, command_size = struct.unpack(endian + "II", stream.read(8))
        if not 8 <= command_size <= end - cursor:
            raise ArchitectureError("invalid Mach-O load command size")
        cursor += command_size
        if command not in (LC_BUILD_VERSION, LC_VERSION_MIN_MACOSX):
            continue
        required_size = 24 if command == LC_BUILD_VERSION else 16
        if command_size < required_size or raw_version is not None:
            raise ArchitectureError("invalid or duplicate Mach-O deployment command")
        first, second = struct.unpack(endian + "II", stream.read(8))
        if command == LC_BUILD_VERSION and first != PLATFORM_MACOS:
            raise ArchitectureError("Whisper deployment platform is not macOS")
        raw_version = second if command == LC_BUILD_VERSION else first
    cpu_name = CPUS.get(cpu, hex(cpu))
    if not raw_version:
        raise ArchitectureError(f"Whisper {cpu_name} has no macOS deployment target")
    version = (raw_version >> 16, raw_version >> 8 & 255, raw_version & 255)
    if version > maximum:
        actual = ".".join(map(str, version))
        limit = ".".join(map(str, maximum))
        raise ArchitectureError(f"Whisper {cpu_name} targets macOS {actual}; "
                                f"the app supports macOS {limit}")


def architectures(path, *, maximum_macos=None):
    """Return CPUs for Mach-O files, None for data; reject malformed headers."""
    size = path.stat().st_size
    with path.open("rb") as stream:
        header = stream.read(32)
        if header[:4] in THIN:
            cpus = {slice_cpu(stream, header, 0, size, maximum_macos)}
        elif header[:4] in FAT:
            if len(header) < 8:
                raise ArchitectureError("truncated universal header")
            endian, wide = FAT[header[:4]]
            count = struct.unpack(endian + "I", header[4:8])[0]
            if not 1 <= count <= 16:
                raise ArchitectureError("invalid universal slice count")
            stride = 32 if wide else 20
            end = 8 + count * stride
            stream.seek(8)
            table = stream.read(count * stride)
            if len(table) != count * stride:
                raise ArchitectureError("truncated universal slice table")
            cpus, ranges = set(), []
            for index in range(count):
                entry = table[index * stride:(index + 1) * stride]
                fmt = endian + ("IIQQII" if wide else "IIIII")
                cpu, _, offset, length, align, *_ = struct.unpack(fmt, entry)
                if (offset < end or length < 28 or offset + length > size
                        or align > 63 or offset % (1 << align)):
                    raise ArchitectureError("invalid universal slice bounds")
                if any(offset < b and a < offset + length for a, b in ranges):
                    raise ArchitectureError("overlapping universal slices")
                stream.seek(offset)
                header = stream.read(min(32, length))
                if slice_cpu(stream, header, offset, length, maximum_macos) != cpu:
                    raise ArchitectureError("slice CPU disagrees with table")
                if cpu in cpus:
                    raise ArchitectureError("duplicate universal CPU")
                cpus.add(cpu)
                ranges.append((offset, offset + length))
        else:
            return None
    return {CPUS.get(cpu, hex(cpu)) for cpu in cpus}


def check_bundle(app):
    app = app.resolve(strict=True)
    info = plistlib.loads((app / "Contents/Info.plist").read_bytes())
    executable = info.get("CFBundleExecutable")
    if not isinstance(executable, str) or Path(executable).name != executable:
        raise ArchitectureError("invalid bundle executable name")
    minimum = info.get("LSMinimumSystemVersion")
    if not isinstance(minimum, str) or not re.fullmatch(r"[0-9]+(?:\.[0-9]+){0,2}", minimum):
        raise ArchitectureError("missing or invalid LSMinimumSystemVersion")
    version = tuple(map(int, minimum.split(".")))
    maximum_macos = version + (0,) * (3 - len(version))
    whisper = app / "Contents/Helpers/whisper-cli"
    required = {
        app / "Contents/MacOS" / executable,
        app / "Contents/Frameworks/App.framework/App",
        app / "Contents/Frameworks/FlutterMacOS.framework/FlutterMacOS",
        whisper,
    }
    files = set(required)
    for directory in [app / "Contents/MacOS", app / "Contents/Frameworks"]:
        files.update(p for p in directory.rglob("*") if p.is_file())
    checked, seen = [], set()
    for path in sorted(files):
        real = path.resolve(strict=True)
        if not real.is_relative_to(app):
            raise ArchitectureError(f"code points outside bundle: {path}")
        if real in seen and path != whisper:
            continue
        seen.add(real)
        cpus = architectures(real, maximum_macos=maximum_macos if path == whisper else None)
        if cpus is None and path not in required:
            continue
        if cpus is None or not REQUIRED.issubset(cpus):
            actual = ", ".join(sorted(cpus or [])) or "not Mach-O"
            raise ArchitectureError(f"{path.relative_to(app)}: needs arm64 and "
                                    f"x86_64, found {actual}")
        checked.append(str(path.relative_to(app)))
    return checked


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("app", type=Path)
    args = parser.parse_args()
    try:
        checked = check_bundle(args.app)
    except (ArchitectureError, OSError, plistlib.InvalidFileException) as error:
        print(f"macOS architecture gate FAILED: {error}", file=sys.stderr)
        return 1
    print(f"macOS Universal gate: {len(checked)} native binaries contain "
          "both arm64 and x86_64")
    return 0


if __name__ == "__main__":
    sys.exit(main())
