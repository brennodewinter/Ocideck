import importlib.util
from pathlib import Path
import plistlib
import tempfile
import unittest
from unittest.mock import patch


SPEC = importlib.util.spec_from_file_location(
    "macos_capture_entitlements",
    Path(__file__).resolve().parents[1] / "tool/check_macos_capture_entitlements.py",
)
gate = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(gate)


class MacOSCaptureEntitlementsTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.app = Path(temp.name) / "OciDeck.app"
        self.info = self.app / "Contents/Info.plist"
        self.info.parent.mkdir(parents=True)
        self.descriptions = {key: "Usage description" for key in gate.CAPTURE_REQUIREMENTS.values()}
        self.info.write_bytes(plistlib.dumps(self.descriptions))
        self.entitlements = dict.fromkeys(gate.CAPTURE_REQUIREMENTS, True)

    @patch.object(gate.subprocess, "check_output")
    def test_checks_the_signed_entitlements_for_both_architectures(self, codesign):
        codesign.return_value = plistlib.dumps(self.entitlements)
        gate.check_bundle(self.app)
        archs = [call.args[0][3] for call in codesign.call_args_list]
        self.assertEqual(archs, ["arm64", "x86_64"])

    @patch.object(gate.subprocess, "check_output")
    def test_missing_camera_in_either_slice_fails(self, codesign):
        camera = "com.apple.security.device.camera"
        for arch in ["arm64", "x86_64"]:
            with self.subTest(arch=arch):
                good_signature = plistlib.dumps(self.entitlements)
                bad_signature = plistlib.dumps({**self.entitlements, camera: False})
                codesign.side_effect = (
                    [bad_signature, good_signature] if arch == "arm64"
                    else [good_signature, bad_signature]
                )
                with self.assertRaisesRegex(ValueError, f"{arch}.*camera"):
                    gate.check_bundle(self.app)

    @patch.object(gate.subprocess, "check_output")
    def test_blank_usage_description_fails(self, codesign):
        self.descriptions["NSMicrophoneUsageDescription"] = " "
        self.info.write_bytes(plistlib.dumps(self.descriptions))
        with self.assertRaisesRegex(ValueError, "NSMicrophoneUsageDescription"):
            gate.check_bundle(self.app)
        codesign.assert_not_called()


if __name__ == "__main__":
    unittest.main()
