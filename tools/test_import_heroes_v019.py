import unittest
import tempfile
from pathlib import Path
from import_heroes_v019 import BUNDLE, EXPECTED, install_expansion

class TestExpansion(unittest.TestCase):
    def test_missing(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            self.assertFalse(install_expansion(root))
            with self.assertRaises(ValueError):
                install_expansion(root,True)
    def test_corrupt(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            (root/BUNDLE).write_bytes(b"corrupt")
            with self.assertRaises(ValueError):
                install_expansion(root,True)
            self.assertFalse((root/"game").exists())
    def test_real(self):
        source=Path(__file__).resolve().parents[1]/BUNDLE
        if not source.exists():
            self.skipTest("Expansion art upload pending")
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            (root/BUNDLE).write_bytes(source.read_bytes())
            self.assertTrue(install_expansion(root,True))
            self.assertEqual({str(p.relative_to(root)) for p in root.rglob("*.webp")},EXPECTED)

if __name__=="__main__":
    unittest.main()
