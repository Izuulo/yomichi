#!/usr/bin/env python3
"""Unit tests for scripts/wallhaven-tags (no network, no daemon).
  python3 -I tests/wallhaven_tags_test.py"""
import importlib.machinery
import importlib.util
import os
import unittest

_path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "scripts", "wallhaven-tags")
_loader = importlib.machinery.SourceFileLoader("wallhaven_tags", _path)
_spec = importlib.util.spec_from_loader("wallhaven_tags", _loader)
wt = importlib.util.module_from_spec(_spec)
_loader.exec_module(wt)

API = {"tags": [{"name": "Sousou No Frieren"}, {"name": "Frieren"}, {"name": "  mountains "},
                {"name": "elf girl"}, {"name": "frieren"}]}


class BuildTags(unittest.TestCase):
    def test_lowercases_and_dedupes(self):
        self.assertEqual(wt.build_tags(API, "", []),
                         ["sousou no frieren", "frieren", "mountains", "elf girl"])

    def test_query_after_existing_before_wallhaven(self):
        self.assertEqual(wt.build_tags(API, "Frieren Himmel", ["woman", "mountains"]),
                         ["woman", "mountains", "frieren himmel", "sousou no frieren", "frieren", "elf girl"])

    def test_search_syntax_is_not_a_tag(self):
        self.assertEqual(wt.build_tags({"tags": []}, "@someuser", []), [])
        self.assertEqual(wt.build_tags({"tags": []}, "id:123", []), [])

    def test_missing_data_keeps_existing(self):
        self.assertEqual(wt.build_tags(None, "", ["a"]), ["a"])
        self.assertEqual(wt.build_tags({}, "", ["a", "A"]), ["a"])


class Helpers(unittest.TestCase):
    def test_safe_id(self):
        self.assertEqual(wt.safe_id("xe/wy;vv"), "xewyvv")

    def test_parse_tags(self):
        self.assertEqual(wt.parse_tags('["a","b"]'), ["a", "b"])
        self.assertEqual(wt.parse_tags(None), [])
        self.assertEqual(wt.parse_tags("nope"), [])
        self.assertEqual(wt.parse_tags(["x"]), ["x"])


if __name__ == "__main__":
    unittest.main()
