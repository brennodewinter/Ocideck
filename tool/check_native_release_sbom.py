#!/usr/bin/env python3
"""Check the OpenCV and WebRTC inventory against desktop release bytes."""

import argparse
from hashlib import sha256
import json
from pathlib import Path
import re
import struct
import sys
import tarfile
import zipfile


_REPORT = re.compile(
    rb"General configuration for OpenCV ([^\s]+) =+\r?\n([^\x00]+?)\r?\n-{20,}"
)
_FIELDS = re.compile(r"^    (\S[^:\r\n]*):[ \t]*([^\r\n]+)\r?$", re.MULTILINE)
_ARCH = {0x01000007: "macos-x64", 0x0100000C: "macos-arm64"}
_BUILT_IN_CODECS = {"GIF": "YES", "HDR": "YES", "SUNRASTER": "YES", "PXM": "YES", "PFM": "YES"}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def report_fields(report, heading, next_heading):
    section = report.partition(f"  {heading}:")[2].partition(f"  {next_heading}:")[0]
    return {key: value.strip() for key, value in _FIELDS.findall(section)}


def verify_opencv(data, target, inventory):
    reports = _REPORT.findall(data)
    require(len(reports) == 1, f"{target}: expected exactly one OpenCV build report")
    version, report = reports[0]
    require(version.decode() == inventory["version"], f"{target}: OpenCV version changed")
    report = report.decode(errors="replace")
    profile = inventory["targets"][target]
    components = [inventory["components"][key] for key in profile["components"]]

    linked = {
        name
        for component_key in profile["components"]
        for name in inventory["components"][component_key].get("linkNames", [component_key])
    }
    for field, expected in (
        ("Built as dynamic libs?", "NO"),
        ("3rdparty dependencies", sorted(linked)),
        ("Extra dependencies", sorted(profile["extraLibraries"])),
    ):
        match = re.search(rf"^    {re.escape(field)}:([^\r\n]*)", report, re.MULTILINE)
        require(match is not None, f"{target}: missing OpenCV field {field}")
        observed = match[1].strip()
        if isinstance(expected, list):
            observed = sorted(observed.split())
        require(observed == expected, f"{target}: OpenCV {field}: {observed!r} != {expected!r}")

    observed = report_fields(report, "Media I/O", "Video I/O")
    observed.update(report_fields(report, "Other third-party libraries", "Vulkan"))
    expected = _BUILT_IN_CODECS | {"Custom HAL": profile["customHal"]}
    for component in components:
        expected.update(component.get("status", {}))
    require(observed == expected, f"{target}: OpenCV media/library report changed: "
            f"{sorted(observed.items() - expected.items())}; "
            f"expected {sorted(expected.items() - observed.items())}")


def macos_slices(binary):
    magic, count = struct.unpack_from(">II", binary)
    require(magic == 0xCAFEBABE and count == len(_ARCH), "Expected a universal Mach-O")
    slices = {}
    for index in range(count):
        cpu, _, start, size, _ = struct.unpack_from(">IIIII", binary, 8 + index * 20)
        require(cpu in _ARCH and _ARCH[cpu] not in slices and
                start >= 8 + count * 20 and size > 32 and start + size <= len(binary),
                "Invalid Mach-O slice")
        slices[_ARCH[cpu]] = binary[start:start + size]
    return slices


def macos_identity(binary):
    magic, _, _, _, count, length, _, _ = struct.unpack_from("<8I", binary)
    require(magic == 0xFEEDFACF and 32 + length <= len(binary), "Invalid 64-bit Mach-O")
    uuids = []
    code_sections = []
    cursor = 32
    for _ in range(count):
        command, size = struct.unpack_from("<II", binary, cursor)
        require(size >= 8 and cursor + size <= 32 + length, "Invalid Mach-O load command")
        if command == 0x1B and size == 24:  # LC_UUID
            uuids.append(binary[cursor + 8:cursor + 24].hex())
        if command == 0x19 and binary[cursor + 8:cursor + 24].rstrip(b"\x00") == b"__TEXT":
            section_count, = struct.unpack_from("<I", binary, cursor + 64)
            require(72 + 80 * section_count <= size, "Invalid Mach-O segment")
            for index in range(section_count):
                section = cursor + 72 + index * 80
                if binary[section:section + 16].rstrip(b"\x00") == b"__text":
                    code_length, offset = struct.unpack_from("<QI", binary, section + 40)
                    require(0 < code_length <= len(binary) - offset, "Invalid Mach-O text section")
                    code_sections.append(sha256(binary[offset:offset + code_length]).hexdigest())
        cursor += size
    require(len(uuids) == len(code_sections) == 1, "Missing or duplicate Mach-O UUID/text section")
    return {"uuid": uuids[0], "textSha256": code_sections[0]}


def verify_binaries(opencv, webrtc, target, inventory):
    if target == "macos":
        for arch, binary in macos_slices(opencv).items():
            verify_opencv(binary, arch, inventory["opencv"])
        observed = {arch: macos_identity(binary) for arch, binary in macos_slices(webrtc).items()}
        require(observed == inventory["webrtc"]["macos"]["machIdentity"],
                "macOS WebRTC differs from the pinned upstream framework")
    else:
        verify_opencv(opencv, target, inventory["opencv"])
        require(sha256(webrtc).hexdigest() == inventory["webrtc"][target]["binarySha256"],
                f"{target}: WebRTC differs from the pinned upstream binary")


_MACHO_MAGIC = {
    b"\xca\xfe\xba\xbe", b"\xca\xfe\xba\xbf", b"\xbe\xba\xfe\xca",
    b"\xfe\xed\xfa\xce", b"\xfe\xed\xfa\xcf", b"\xcf\xfa\xed\xfe",
    b"\xce\xfa\xed\xfe", b"\xbf\xba\xfe\xca",
}


def native_member(name, magic, target):
    return (magic.startswith(b"MZ") or magic == b"\x7fELF" or magic in _MACHO_MAGIC or
            (target == "windows-x64" and name.lower().endswith((".exe", ".dll"))))


def require_owned_member(name, magic, target, owned_paths):
    if native_member(name, magic, target):
        require(name in owned_paths, f"unaccounted native release member: {name}")


def archive_member_name(path, magic, target, owned_paths, roots, seen):
    root, separator, name = path.partition("/")
    if native_member(name, magic, target):
        require(separator and root not in (".", "..", ""), f"Invalid native archive path: {path}")
        require(name not in seen, f"Duplicate native release member: {name}")
        seen.add(name)
        roots.add(root)
        require(len(roots) == 1, f"Multiple native bundle roots in release archive: {sorted(roots)}")
        require_owned_member(name, magic, target, owned_paths)
    return name


def linux_flatpak_copies(manifest):
    # The consumer verifies FILES.sha256 and the associated per-package
    # CycloneDX inventory before supplying this filesystem to the native gate.
    for line in manifest.read_text().splitlines():
        checksum, name = line.split("  ", 1)
        relative = Path(name)
        require(re.fullmatch(r"[0-9a-f]{64}", checksum) and
                not relative.is_absolute() and ".." not in relative.parts,
                "Invalid Flatpak copied-file inventory")
        yield name


def check_installed_package_files(bundle, installed_paths):
    for row in installed_paths.read_text().splitlines():
        path = Path(row)
        require(path.is_absolute() and ".." not in path.parts,
                f"Invalid installed package member: {row}")
        if path.is_symlink() or not path.is_file() or path.resolve().is_relative_to(bundle):
            continue
        with path.open("rb") as stream:
            require(not native_member(row, stream.read(4), "linux-x64"),
                    f"unaccounted native release member outside the application bundle: {row}")


def read_bundle(path, target, inventory, flatpak_manifest=None):
    if target == "macos":
        names = ("Contents/Frameworks/dartcv.framework/Versions/A/dartcv",
                 "Contents/Frameworks/WebRTC.framework/Versions/A/WebRTC")
    elif target == "windows-x64":
        names = ("dartcv.dll", "libwebrtc.dll")
    else:
        names = ("lib/libdartcv.so", "lib/libwebrtc.so")

    hashes = {}
    if target == "linux-x64":
        xclip = inventory["xclip"]
        hashes[xclip["artifactPath"]] = xclip["binarySha256"]
    wanted = {*names, *hashes}
    owners = inventory["nativeFiles"][target]
    owned_paths = {name for files in owners.values() for name in files}
    if path.is_dir():
        scan_root = path
        if flatpak_manifest is not None:
            require(target == "linux-x64" and path.name == "ocideck" and path.parent.name == "lib",
                    "Flatpak bundle must be the installed lib/ocideck directory")
            scan_root = path.parent.parent
            owned_paths = {f"lib/ocideck/{name}" for name in owned_paths}
            owned_paths.update(linux_flatpak_copies(flatpak_manifest))
        for file in scan_root.rglob("*"):
            if file.is_symlink() or not file.is_file():
                continue
            with file.open("rb") as stream:
                require_owned_member(file.relative_to(scan_root).as_posix(), stream.read(4),
                                     target, owned_paths)
        binaries = {name: (path / name).read_bytes() for name in wanted}
        return verified_runtime_files(path, binaries, names, hashes)

    roots = set()
    seen = set()
    if target == "linux-x64":
        binaries = {}
        with tarfile.open(path, mode="r|gz") as archive:
            for member in archive:
                if not member.isfile():
                    continue
                with archive.extractfile(member) as binary:
                    magic = binary.read(4)
                    name = archive_member_name(member.name, magic, target, owned_paths, roots, seen)
                    if name in wanted:
                        require(name not in binaries, f"Expected one regular {name} in {path}")
                        binaries[name] = magic + binary.read()
        return verified_runtime_files(path, binaries, names, hashes)

    with zipfile.ZipFile(path) as archive:
        binaries = {}
        for member in archive.infolist():
            if member.is_dir() or ((member.external_attr >> 16) & 0o170000) == 0o120000:
                continue
            with archive.open(member) as binary:
                magic = binary.read(4)
                name = archive_member_name(member.filename, magic, target, owned_paths, roots, seen)
                if name in wanted:
                    require(name not in binaries, f"Expected one {name} in {path}")
                    binaries[name] = magic + binary.read()
        return verified_runtime_files(path, binaries, names, hashes)


def verified_runtime_files(archive, binaries, runtime_names, hashes):
    for name in (*runtime_names, *hashes):
        require(name in binaries, f"Expected one {name} in {archive}")
    for name, digest in hashes.items():
        require(sha256(binaries[name]).hexdigest() == digest,
                f"{name} differs from the pinned binary")
    return [binaries[name] for name in runtime_names]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--inventory", type=Path, default=Path("sbom/native-release.json"))
    parser.add_argument("--flatpak-copies", type=Path)
    parser.add_argument("--installed-files", type=Path)
    parser.add_argument("target", choices=("linux-x64", "windows-x64", "macos"))
    parser.add_argument("bundle", type=Path)
    args = parser.parse_args()
    try:
        inventory = json.loads(args.inventory.read_text())
        opencv, webrtc = read_bundle(args.bundle, args.target, inventory, args.flatpak_copies)
        verify_binaries(opencv, webrtc, args.target, inventory)
        if args.installed_files is not None:
            require(args.target == "linux-x64" and args.bundle.is_dir(),
                    "Installed file list requires an installed Linux bundle")
            check_installed_package_files(args.bundle.resolve(), args.installed_files)
    except (ValueError, KeyError, OSError, struct.error, zipfile.BadZipFile, tarfile.TarError) as error:
        print(f"Native release SBOM rejected {args.bundle}: {error}", file=sys.stderr)
        return 1
    print(f"Native release SBOM matches {args.bundle} ({args.target}).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
