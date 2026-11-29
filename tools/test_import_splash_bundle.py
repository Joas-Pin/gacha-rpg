import tempfile
import unittest
from pathlib import Path
from import_splash_bundle import BUNDLE, EXPECTED, install_splash

class SplashTests(unittest.TestCase):
    def test_missing_optional(self):
        with tempfile.TemporaryDirectory() as tmp:
            self.assertFalse(install_splash(Path(tmp)))
    def test_missing_required(self):
        with tempfile.TemporaryDirectory() as tmp:
            with self.assertRaises(ValueError):
                install_splash(Path(tmp), required=True)
    def test_corrupt(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / BUNDLE).write_bytes(b"invalid archive")
            with self.assertRaisesRegex(ValueError, "SHA-256 mismatch"):
                install_splash(root, required=True)
            self.assertFalse((root / "game").exists())
    def test_real_bundle(self):
        source = Path(__file__).resolve().parents[1] / BUNDLE
        if not source.is_file():
            self.skipTest("New art bundle not uploaded")
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / BUNDLE).write_bytes(source.read_bytes())
            self.assertTrue(install_splash(root, required=True))
            self.assertEqual({str(p.relative_to(root)) for p in root.rglob("*.webp")}, EXPECTED)

if __name__ == "__main__":
    unittest.main()
