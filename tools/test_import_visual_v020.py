import tempfile
import unittest
from pathlib import Path
from import_visual_v020 import BUNDLE, EXPECTED, install_visual

class VisualImport(unittest.TestCase):
    def test_missing(self):
        with tempfile.TemporaryDirectory() as tmp:
            self.assertFalse(install_visual(Path(tmp)))
            with self.assertRaises(ValueError):
                install_visual(Path(tmp),True)
    def test_corrupt(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            (root/BUNDLE).write_bytes(b"wrong")
            with self.assertRaisesRegex(ValueError,"SHA-256 mismatch"):
                install_visual(root,True)
            self.assertFalse((root/"game").exists())
    def test_real(self):
        source=Path(__file__).resolve().parents[1]/BUNDLE
        if not source.is_file():
            self.skipTest("Visual package upload pending")
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            (root/BUNDLE).write_bytes(source.read_bytes())
            self.assertTrue(install_visual(root,True))
            self.assertEqual({str(p.relative_to(root)) for p in root.rglob("*.webp")},EXPECTED)

if __name__=="__main__":
    unittest.main()
