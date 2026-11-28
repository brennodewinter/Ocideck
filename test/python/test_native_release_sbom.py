"""Exercise the release inventory against build-report and archive drift."""
from hashlib import sha256
import json
from pathlib import Path
import tempfile
import unittest
import zipfile

from tool.check_native_release_sbom import (
    check_installed_package_files,
    read_bundle,
    verify_binaries,
    verify_opencv,
)


ROOT = Path(__file__).resolve().parents[2]
INVENTORY = ROOT / "sbom/native-release.json"
# A shortened normal build report. Build paths, vendor setup and CPU compiler
# choices may differ without changing the contributed libraries.
WINDOWS_REPORT = b'''
General configuration for OpenCV 4.13.0 =====================================
  C/C++:
    Built as dynamic libs?:      NO
    Extra dependencies:
    3rdparty dependencies:       libprotobuf libjpeg-turbo libwebp libpng libtiff libopenjp2 zlib quirc
  Media I/O:
    ZLib:                        build (ver 1.3.1)
    JPEG:                        build-libjpeg-turbo (ver 3.1.2-70)
    WEBP:                        build (ver decoder: 0x0210, encoder: 0x0210, demux: 0x0107)
    PNG:                         build (ver 1.6.53)
    TIFF:                        build (ver 42 - 4.7.1)
    JPEG 2000:                   build (ver 2.5.3)
    GIF:                         YES
    HDR:                         YES
    SUNRASTER:                   YES
    PXM:                         YES
    PFM:                         YES
  Video I/O:
  Other third-party libraries:
    Custom HAL:                  NO
    Protobuf:                    build (3.19.1)
    Flatbuffers:                 builtin/3rdparty (25.9.23)
  Vulkan:                        YES
-----------------------------------------------------------------
'''


class NativeReleaseInventoryTest(unittest.TestCase):
    def setUp(self):
        self.inventory = json.loads(INVENTORY.read_text())

    def test_normal_windows_build_report_covers_every_library(self):
        for newline in (b'\n', b'\r\n'):
            with self.subTest(newline=newline):
                verify_opencv(WINDOWS_REPORT.replace(b'\n', newline), "windows-x64", self.inventory["opencv"])

    def test_detects_omission_new_dependency_and_changed_version(self):
        for old, new in (
            (b"libpng libtiff", b"libpng"),
            (b"libpng libtiff", b"libpng libtiff other_codec"),
            (b"ver 1.6.53", b"ver 1.6.54"),
            (b"    TIFF:", b"    Another codec:"),
            (b"4.13.0", b"4.14.0"),
        ):
            with self.subTest(new=new):
                with self.assertRaisesRegex(ValueError, "OpenCV"):
                    verify_opencv(WINDOWS_REPORT.replace(old, new), "windows-x64", self.inventory["opencv"])

    def test_missing_report_or_mismatched_webrtc_fails(self):
        with self.assertRaisesRegex(ValueError, "OpenCV build report"):
            verify_opencv(b"", "windows-x64", self.inventory["opencv"])
        webrtc = b"fixture for a prebuilt library"
        self.inventory["webrtc"]["windows-x64"]["binarySha256"] = sha256(webrtc).hexdigest()
        verify_binaries(WINDOWS_REPORT, webrtc, "windows-x64", self.inventory)
        with self.assertRaisesRegex(ValueError, "WebRTC differs"):
            verify_binaries(WINDOWS_REPORT, b"alternate prebuilt library", "windows-x64", self.inventory)

    def test_new_native_file_or_missing_library_in_final_archive_fails(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "bundle.zip"
            with zipfile.ZipFile(path, "w") as bundle:
                bundle.writestr("OciDeck/dartcv.dll", WINDOWS_REPORT)
                bundle.writestr("OciDeck/libwebrtc.dll", b"library")
            self.assertEqual(read_bundle(path, "windows-x64", self.inventory), [WINDOWS_REPORT, b"library"])
            with zipfile.ZipFile(path, "a") as bundle:
                bundle.writestr("OciDeck/new_codec.dll", b"library")
            with self.assertRaisesRegex(ValueError, "unaccounted"):
                read_bundle(path, "windows-x64", self.inventory)
            with zipfile.ZipFile(path, "w") as bundle:
                bundle.writestr("OciDeck/dartcv.dll", WINDOWS_REPORT)
            with self.assertRaisesRegex(ValueError, "Expected one libwebrtc.dll"):
                read_bundle(path, "windows-x64", self.inventory)

    def test_installed_linux_packages_cannot_place_native_code_outside_bundle(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory).resolve()
            bundle = root / "ocideck"
            bundle.mkdir()
            already_checked = bundle / "app.so"
            already_checked.write_bytes(b"\x7fELF")
            launcher = root / "launch"
            launcher.write_bytes(b"#!/bin/sh")
            paths = root / "paths"
            paths.write_text(f"{launcher}\n{already_checked}\n")
            check_installed_package_files(bundle, paths)
            launcher.write_bytes(b"\x7fELF")
            with self.assertRaisesRegex(ValueError, "outside the application bundle"):
                check_installed_package_files(bundle, paths)

    def test_archive_requires_one_root_and_one_copy_of_each_native_member(self):
        for name, message in (
            ("Other/flutter_windows.dll", "Duplicate native release member"),
            ("Other/ocideck.exe", "Multiple native bundle roots"),
        ):
            with self.subTest(name=name), tempfile.TemporaryDirectory() as directory:
                path = Path(directory) / "bundle.zip"
                with zipfile.ZipFile(path, "w") as bundle:
                    bundle.writestr("OciDeck/dartcv.dll", WINDOWS_REPORT)
                    bundle.writestr("OciDeck/libwebrtc.dll", b"library")
                    bundle.writestr("OciDeck/flutter_windows.dll", b"engine")
                    bundle.writestr(name, b"second file")
                with self.assertRaisesRegex(ValueError, message):
                    read_bundle(path, "windows-x64", self.inventory)
