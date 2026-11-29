import tempfile
import unittest
from pathlib import Path
from import_enemy_bundle import BUNDLE, EXPECTED, install_enemies

class EnemyImportTests(unittest.TestCase):
    def test_missing_optional(self):
        with tempfile.TemporaryDirectory() as tmp:
            self.assertFalse(install_enemies(Path(tmp)))
            self.assertFalse((Path(tmp) / "game").exists())

    def test_missing_required(self):
        with tempfile.TemporaryDirectory() as tmp:
            with self.assertRaises(ValueError):
                install_enemies(Path(tmp), required=True)

    def test_reject_corruption(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / BUNDLE).write_bytes(b"bad archive")
            with self.assertRaisesRegex(ValueError, "SHA-256 mismatch"):
                install_enemies(root)
            self.assertFalse((root / "game").exists())

    def test_real_package_if_present(self):
        src = Path(__file__).resolve().parents[1] / BUNDLE
        if not src.is_file():
            self.skipTest("Enemy bundle not uploaded yet")
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / BUNDLE).write_bytes(src.read_bytes())
            self.assertTrue(install_enemies(root, required=True))
            self.assertEqual({str(p.relative_to(root)) for p in root.rglob("*.webp")}, EXPECTED)

if __name__ == "__main__":
    unittest.main()
