#!/usr/bin/env python3
"""Tests for build_library.py: determinism, schema, uniqueness, and that every non-virtual path exists.
Run: python3 -m unittest tools/assets/test_build_library.py   (or python3 tools/assets/test_build_library.py)"""
import pathlib, sys, unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import build_library as bl

FIELDS = {"id", "type", "path", "status", "source", "credits", "review_score", "git_tracked", "sha256", "size_bytes", "notes"}


class LibraryTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.m, cls.index = bl.build()

    def test_deterministic(self):
        m2, i2 = bl.build()
        self.assertEqual(bl.dump(self.m), bl.dump(m2))
        self.assertEqual(self.index, i2)

    def test_schema(self):
        for e in self.m["entries"]:
            self.assertEqual(set(e), FIELDS, e["id"])
            self.assertIn(e["status"], bl.STATUSES, e["id"])
            self.assertRegex(e["sha256"], r"^[0-9a-f]{64}$")

    def test_unique_ids_and_paths_exist(self):
        ids = [e["id"] for e in self.m["entries"]]
        self.assertEqual(len(ids), len(set(ids)))
        for e in self.m["entries"]:
            self.assertTrue((bl.ROOT / e["path"].split("#")[0]).exists(), e["path"])

    def test_known_entries(self):
        by = {e["path"]: e for e in self.m["entries"]}
        self.assertEqual(by["art/reviews/shots/moods/01_soho_pump_wide.png"]["review_score"], 78)
        self.assertEqual(by["art/reviews/shots/moods/02_clara_lamp_rim.png"]["review_score"], 64)
        self.assertIn("game/assets/characters/clara_meshy.glb", by)
        self.assertEqual(len([e for e in self.m["entries"] if e["type"] == "audio-cue"]), 10)

    def test_no_self_reference(self):
        self.assertFalse([e for e in self.m["entries"] if e["path"].startswith("assets/library/")])


if __name__ == "__main__":
    unittest.main()
