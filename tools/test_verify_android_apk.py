import struct
import tempfile
import unittest
import zipfile
from pathlib import Path
from verify_android_apk import elf_loads, inspect_apk


def elf(align=16384, machine=62, offset=0, address=0, ptype=1):
    data = bytearray(128)
    data[:7] = b"\x7fELF\x02\x01\x01"
    struct.pack_into("<HHI", data, 16, 3, machine, 1)
    struct.pack_into("<Q", data, 32, 64)
    struct.pack_into("<HHH", data, 52, 64, 56, 1)
    struct.pack_into("<IIQQQQQQ", data, 64, ptype, 5, offset, address, address, 64, 64, align)
    return bytes(data)


class AlignmentTests(unittest.TestCase):
    def test_16k_and_64k(self):
        self.assertEqual(elf_loads(elf(), "x86_64"), [16384])
        self.assertEqual(elf_loads(elf(65536, 183), "arm64-v8a"), [65536])

    def test_invalid(self):
        for data in (elf(4096), elf(8192), elf(20000), elf(machine=183),
                     elf(address=4096), elf(ptype=2), elf()[:80], b"not elf"):
            with self.subTest(data=data[:8]), self.assertRaises(ValueError):
                elf_loads(data, "x86_64")

    def test_apk_requires_all_libraries_and_exact_abi(self):
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "test.apk"
            def build(entries):
                with zipfile.ZipFile(path, "w") as archive:
                    for name, data in entries:
                        archive.writestr(name, data)
            good = [("lib/x86_64/libgodot_android.so", elf()),
                    ("lib/x86_64/libc++_shared.so", elf())]
            build(good)
            self.assertEqual(len(inspect_apk(path, "x86_64")), 2)
            for entries in (good[:1], good + [("lib/arm64-v8a/extra.so", elf(machine=183))],
                            good + [("lib/x86_64/extra.so", elf(4096))]):
                build(entries)
                with self.assertRaises(ValueError):
                    inspect_apk(path, "x86_64")


if __name__ == "__main__":
    unittest.main()
