import tempfile
import unittest
from pathlib import Path
from import_media_bundle import BUNDLE, install, EXPECTED

class ImportTests(unittest.TestCase):
    def test_missing_optional(self):
        with tempfile.TemporaryDirectory() as temp:
            self.assertFalse(install(Path(temp)))
            self.assertFalse((Path(temp) / "game").exists())

    def test_missing_required(self):
        with tempfile.TemporaryDirectory() as temp:
            with self.assertRaises(ValueError):
                install(Path(temp), required=True)

    def test_corrupt_package_rejected(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            (root / BUNDLE).write_bytes(b"invalid zip")
            with self.assertRaisesRegex(ValueError, "SHA-256 mismatch"):
                install(root)
            self.assertFalse((root / "game").exists())

    def test_approved_package_if_present(self):
        src = Path(__file__).resolve().parents[1] / BUNDLE
        if not src.is_file():
            self.skipTest("Approved bundle not uploaded yet")
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            (root / BUNDLE).write_bytes(src.read_bytes())
            self.assertTrue(install(root, required=True))
            self.assertEqual({str(p.relative_to(root)) for p in root.rglob("*.webp")}, EXPECTED)

if __name__ == "__main__":
    unittest.main()
