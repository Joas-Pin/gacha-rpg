import hashlib
import tempfile
import unittest
from pathlib import Path
from release_manifest import make_manifest

class ReleaseManifestTests(unittest.TestCase):
    def test_web_files_and_hash(self):
        with tempfile.TemporaryDirectory() as directory:
            folder = Path(directory)
            for name in ("index.html", "index.wasm", "index.pck", "index.js"):
                (folder / name).write_bytes(b"astral")
            (folder / "manifest-web.json").write_text("old")
            result = make_manifest(folder, "web")
            self.assertEqual(result["version"], "0.0.41")
            self.assertEqual(len(result["files"]), 4)
            for file in result["files"]:
                self.assertEqual(file["bytes"], 6)
                self.assertEqual(file["sha256"], hashlib.sha256(b"astral").hexdigest())

    def test_missing_or_empty_export(self):
        with tempfile.TemporaryDirectory() as directory:
            folder = Path(directory)
            with self.assertRaises(ValueError):
                make_manifest(folder, "android-debug")
            (folder / "astral-debug.apk").touch()
            with self.assertRaises(ValueError):
                make_manifest(folder, "android-debug")

    def test_emulator_separate_from_arm64(self):
        with tempfile.TemporaryDirectory() as directory:
            folder = Path(directory)
            (folder / "astral-debug.apk").write_bytes(b"arm64")
            (folder / "astral-emulator-debug.apk").write_bytes(b"x86_64")
            result = make_manifest(folder, "android-emulator")
            self.assertEqual([f["name"] for f in result["files"]], ["astral-emulator-debug.apk"])

    def test_beta_does_not_include_debug(self):
        with tempfile.TemporaryDirectory() as directory:
            folder = Path(directory)
            (folder / "astral-debug.apk").write_bytes(b"debug")
            (folder / "astral-beta.apk").write_bytes(b"beta")
            result = make_manifest(folder, "android-beta")
            self.assertEqual([f["name"] for f in result["files"]], ["astral-beta.apk"])

if __name__ == "__main__":
    unittest.main()
