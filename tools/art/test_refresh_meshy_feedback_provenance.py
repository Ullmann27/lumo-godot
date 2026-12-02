#!/usr/bin/env python3
"""Exercise the restricted RSCC provenance update without running Godot."""
import copy
import struct
import unittest

import zstandard
import refresh_meshy_feedback_provenance as refresh


class ProvenanceRefreshTests(unittest.TestCase):
    def setUp(self) -> None:
        self.sources = {
            refresh.SOURCE_PATHS[0]: "e" * 64,
            refresh.RUNTIME: refresh.OLD_RUNTIME,
            refresh.SOURCE_PATHS[2]: "d" * 64,
        }

    def body(self, digest_offset: int | None = None) -> bytes:
        marker = b"metadata/feedback_generator_sha256\0"
        dictionary = b"".join(refresh.string_value(path) + refresh.string_value(self.sources[path])
                              for path in refresh.SOURCE_PATHS)
        natural_offset = len(marker) + dictionary.index(refresh.OLD_RUNTIME.encode())
        prefix = b"p" * (digest_offset - natural_offset) if digest_offset is not None else b""
        return prefix + marker + dictionary + bytes(range(256)) * 40

    def container(self, body: bytes) -> bytes:
        compressor = zstandard.ZstdCompressor(level=3)
        count = len(body) // 4096 + 1
        blocks = [compressor.compress(body[index * 4096:(index + 1) * 4096]) for index in range(count)]
        return (b"RSCC" + struct.pack("<III", 2, 4096, len(body))
                + struct.pack("<" + "I" * count, *(len(block) for block in blocks))
                + b"".join(blocks) + b"RSCC")

    def test_only_the_typed_runtime_digest_changes(self) -> None:
        body = self.body()
        original = self.container(body)
        original_copy = bytes(original)
        output, report = refresh.refresh_resource(original, self.sources, refresh.CANDIDATE_RUNTIME)
        actual, _, _ = refresh.decode_resource(output)
        self.assertEqual(actual, body.replace(refresh.OLD_RUNTIME.encode(), refresh.CANDIDATE_RUNTIME.encode(), 1))
        self.assertEqual(original, original_copy)
        self.assertTrue(report["outside_digest_bytes_exact"])
        self.assertEqual(report["before_outside_digest_sha256"], report["after_outside_digest_sha256"])
        self.assertEqual(len(report["recompressed_blocks"]), 1)

    def test_digest_crossing_a_compression_block_preserves_other_blocks(self) -> None:
        original = self.container(self.body(digest_offset=4090))
        output, report = refresh.refresh_resource(original, self.sources, refresh.CANDIDATE_RUNTIME)
        self.assertEqual(report["digest_offset"], 4090)
        self.assertEqual(report["recompressed_blocks"], [0, 1])
        _, old_blocks, _ = refresh.decode_resource(original)
        _, new_blocks, _ = refresh.decode_resource(output)
        self.assertEqual(old_blocks[2:], new_blocks[2:])

    def test_exact_block_multiple_keeps_the_empty_terminal_frame(self) -> None:
        body = self.body()
        body += b"x" * (-len(body) % 4096)
        output, _ = refresh.refresh_resource(self.container(body), self.sources, refresh.CANDIDATE_RUNTIME)
        observed, _, blocks = refresh.decode_resource(output)
        self.assertEqual(len(observed), len(body))
        self.assertEqual(blocks[-1], b"")

    def test_corrupt_or_unknown_compression_profiles_fail_closed(self) -> None:
        valid = self.container(self.body())
        cases = [valid[:-1], valid + b"extra", b"RSRC" + valid[4:],
                 valid[:4] + struct.pack("<I", 1) + valid[8:],
                 valid[:8] + struct.pack("<I", 8192) + valid[12:],
                 valid[:12] + struct.pack("<I", 8 * 1024 * 1024 + 1) + valid[16:],
                 valid[:16] + struct.pack("<I", 0) + valid[20:]]
        for case in cases:
            with self.subTest(prefix=case[:20]), self.assertRaises(ValueError):
                refresh.decode_resource(case)

    def test_missing_wrong_or_ambiguous_metadata_is_rejected(self) -> None:
        body = self.body()
        cases = [body.replace(b"feedback_generator_sha256", b"feedback_generator_sha255"),
                 body + refresh.OLD_RUNTIME.encode(),
                 body + refresh.CANDIDATE_RUNTIME.encode(),
                 body.replace(refresh.string_value(refresh.RUNTIME), refresh.string_value(refresh.RUNTIME[:-1] + "x")),
                 body.replace(refresh.OLD_RUNTIME.encode(), b"0" * 64)]
        for case in cases:
            with self.subTest(length=len(case)), self.assertRaises(ValueError):
                refresh.refresh_resource(self.container(case), self.sources, refresh.CANDIDATE_RUNTIME)

    def test_source_inventory_and_replacement_value_remain_strict(self) -> None:
        valid = self.container(self.body())
        for replacement in ("0" * 63, "z" * 64, refresh.OLD_RUNTIME):
            with self.subTest(replacement=replacement), self.assertRaises(ValueError):
                refresh.refresh_resource(valid, self.sources, replacement)
        changed = copy.deepcopy(self.sources)
        changed[refresh.RUNTIME] = "0" * 64
        with self.assertRaises(ValueError):
            refresh.refresh_resource(valid, changed, refresh.CANDIDATE_RUNTIME)
        with self.assertRaises(ValueError):
            refresh.refresh_resource(valid, dict(reversed(list(self.sources.items()))), refresh.CANDIDATE_RUNTIME)


if __name__ == "__main__":
    unittest.main(verbosity=2)
