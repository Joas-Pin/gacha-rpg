import unittest
from unittest.mock import Mock
from supply_chain import replace_images, requirements, check_lock

class SupplyChainTests(unittest.TestCase):
    def test_image_rewrites_preserve_alias(self):
        resolve = Mock(side_effect=lambda x: x + "@sha256:" + "a" * 64)
        text = "FROM node:22-bookworm-slim AS runtime\nFROM runtime AS default\n"
        result = replace_images("server/Dockerfile", text, resolve)
        self.assertIn("node:22-bookworm-slim@sha256:" + "a" * 64, result)
        self.assertIn("FROM runtime AS default", result)
        resolve.assert_called_once_with("node:22-bookworm-slim")
        self.assertEqual(replace_images("server/Dockerfile", result, resolve), result)
    def test_python_lock_must_match_exact_requirements(self):
        rows = requirements("redis==5.2.1\n")
        check_lock("redis==5.2.1 --hash=sha256:" + "a" * 64, rows)
        for bad in ["redis==5.2.1", "redis==5.2.0 --hash=sha256:" + "a" * 64, "redis==5.2.1 --hash=sha256:no"]:
            with self.assertRaises(ValueError):
                check_lock(bad, rows)
        with self.assertRaises(ValueError):
            requirements("redis>=5")
if __name__ == "__main__":
    unittest.main()
