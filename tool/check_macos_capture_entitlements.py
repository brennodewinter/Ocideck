#!/usr/bin/env python3
"""Verify the signed macOS app can ask for microphone and camera access."""

import argparse
from pathlib import Path
import plistlib
import subprocess
import sys


CAPTURE_REQUIREMENTS = {
    "com.apple.security.device.audio-input": "NSMicrophoneUsageDescription",
    "com.apple.security.device.camera": "NSCameraUsageDescription",
}


def check_bundle(app):
    info = plistlib.loads((app / "Contents/Info.plist").read_bytes())
    for usage_key in CAPTURE_REQUIREMENTS.values():
        description = info.get(usage_key)
        if not isinstance(description, str) or not description.strip():
            raise ValueError(f"Info.plist is missing {usage_key}")

    for arch in ("arm64", "x86_64"):
        signed = subprocess.check_output([
            "codesign", "--display", "--arch", arch, "--entitlements", "-", "--xml",
            str(app),
        ])
        entitlements = plistlib.loads(signed) if signed else {}
        for key in CAPTURE_REQUIREMENTS:
            if entitlements.get(key) is not True:
                raise ValueError(f"{arch} signature is missing enabled entitlement {key}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("app", type=Path)
    args = parser.parse_args()
    try:
        check_bundle(args.app)
    except (OSError, ValueError, plistlib.InvalidFileException, subprocess.CalledProcessError) as error:
        print(f"macOS capture signing check FAILED: {error}", file=sys.stderr)
        return 1
    print("macOS microphone and camera entitlements verified for arm64 and x86_64")
    return 0


if __name__ == "__main__":
    sys.exit(main())
