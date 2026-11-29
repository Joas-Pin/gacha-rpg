import tempfile
import unittest
from pathlib import Path
from import_premium_v022 import BUNDLE, EXPECTED, install_premium

class PremiumImport(unittest.TestCase):
    def test_missing(self):
        with tempfile.TemporaryDirectory() as tmp:
            self.assertFalse(install_premium(Path(tmp)))
            with self.assertRaises(ValueError):
                install_premium(Path(tmp),True)
    def test_corrupt(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            (root/BUNDLE).write_bytes(b"bad")
            with self.assertRaises(ValueError):
                install_premium(root,True)
            self.assertFalse((root/"game").exists())
    def test_real(self):
        source=Path(__file__).resolve().parents[1]/BUNDLE
        if not source.is_file():
            self.skipTest("Premium art upload pending")
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            (root/BUNDLE).write_bytes(source.read_bytes())
            self.assertTrue(install_premium(root,True))
            self.assertEqual({str(p.relative_to(root)) for p in root.rglob("*.webp")},EXPECTED)

if __name__=="__main__":
    unittest.main()
