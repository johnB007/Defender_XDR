import gzip
import hashlib
import importlib.util
import io
import pathlib
import unittest


PATH = pathlib.Path(__file__).resolve().parents[1] / "Verify-OscarCopy.py"
SPEC = importlib.util.spec_from_file_location("verify_oscar_copy", PATH)
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


class VerifierTests(unittest.TestCase):
    def test_raw_and_gzip(self):
        original = b"synthetic archive bytes" * 1000
        digest = hashlib.sha256(original).hexdigest()
        for transport, wrapped in ((original, False), (gzip.compress(original), True)):
            with self.subTest(wrapped=wrapped):
                result = MODULE.verify(io.BytesIO(transport), len(original), digest)
                self.assertEqual(result["gzipTransport"], wrapped)
                self.assertEqual(result["transportBytes"], len(transport))
                self.assertEqual(result["transportSha256"], hashlib.sha256(transport).hexdigest())
                self.assertTrue(result["verified"])

    def test_wrong_hash_or_length(self):
        original = b"synthetic evidence"
        digest = hashlib.sha256(original).hexdigest()
        for size, sha in ((len(original), "0" * 64), (len(original) - 1, digest),
                          (len(original) + 1, digest)):
            with self.subTest(size=size, sha=sha):
                with self.assertRaises(ValueError):
                    MODULE.verify(io.BytesIO(gzip.compress(original)), size, sha)

    def test_corrupt_gzip(self):
        original = b"synthetic evidence" * 1000
        data = gzip.compress(original)[:-4]
        with self.assertRaises(EOFError):
            MODULE.verify(io.BytesIO(data), len(original), hashlib.sha256(original).hexdigest())

    def test_large_compression_ratio_is_bounded(self):
        data = gzip.compress(b"\0" * (4 * 1024 * 1024))
        with self.assertRaises(ValueError):
            MODULE.verify(io.BytesIO(data), 1024, "0" * 64)


if __name__ == "__main__":
    unittest.main()
