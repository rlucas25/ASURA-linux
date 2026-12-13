#!/usr/bin/env python3
"""Unit tests for monitor_manager.py mirror generation, persistence, and cycle/chain sanitization."""

import os
import sys
import tempfile
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
SERVICES_DIR = REPO_ROOT / "Asura-shell" / "Shell" / "quickshell" / "Services"
sys.path.insert(0, str(SERVICES_DIR))

import monitor_manager


class MonitorManagerTestCase(unittest.TestCase):
    def test_normalize_mirror_and_lua_block(self) -> None:
        self.assertEqual(monitor_manager.normalize_mirror("HDMI-A-1", "eDP-1"), "eDP-1")
        self.assertEqual(monitor_manager.normalize_mirror("HDMI-A-1", "HDMI-A-1"), "")
        self.assertEqual(monitor_manager.normalize_mirror("HDMI-A-1", "none"), "")
        self.assertEqual(monitor_manager.normalize_mirror("HDMI-A-1", ""), "")
        self.assertEqual(monitor_manager.normalize_mirror("HDMI-A-1", None), "")

        block_mirrored = monitor_manager.build_monitor_lua_block(
            "HDMI-A-1", "1920x1080@60", "auto", 1.0, 0, False, mirror="eDP-1"
        )
        self.assertIn('mirror = "eDP-1"', block_mirrored)
        self.assertIn("vrr = false,", block_mirrored)

        block_ext = monitor_manager.build_monitor_lua_block(
            "HDMI-A-1", "1920x1080@60", "1920x0", 1.0, 0, False, mirror=""
        )
        self.assertNotIn("mirror =", block_ext)

    def test_sanitize_monitors_list_orders_sources_first_and_resolves_chains_cycles(self) -> None:
        # Mirror listed before source, plus chain C -> B -> A
        raw = [
            {"name": "DP-2", "mode": "1920x1080@60", "position": "auto", "mirror": "HDMI-A-1"},
            {"name": "HDMI-A-1", "mode": "1920x1080@60", "position": "auto", "mirror": "eDP-1"},
            {"name": "eDP-1", "mode": "1920x1080@60", "position": "0x0", "mirror": ""},
        ]
        ordered = monitor_manager.sanitize_monitors_list(raw)
        self.assertEqual(ordered[0]["name"], "eDP-1")
        self.assertEqual(ordered[0]["mirror"], "")
        by_name = {m["name"]: m for m in ordered}
        self.assertEqual(by_name["HDMI-A-1"]["mirror"], "eDP-1")
        self.assertEqual(by_name["DP-2"]["mirror"], "eDP-1")

        # Cycle A <-> B must not leave a cycle
        cyclic = [
            {"name": "A", "mirror": "B"},
            {"name": "B", "mirror": "A"},
        ]
        sanitized = monitor_manager.sanitize_monitors_list(cyclic)
        self.assertTrue(any(m["mirror"] == "" for m in sanitized))

    def test_persist_monitor_adds_and_removes_mirror(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            cfg = os.path.join(td, "hyprland.lua")
            Path(cfg).write_text(
                '-- Default monitor conf\nhl.monitor({\n    output = "HDMI-A-1",\n    mode = "1920x1080@60",\n    position = "1920x0",\n    scale = 1.0,\n    transform = 0,\n    vrr = false\n})\n',
                encoding="utf-8",
            )

            ok = monitor_manager.persist_monitor(
                "HDMI-A-1", "1920x1080@60", "auto", 1.0, 0, False, mirror="eDP-1", config_path=cfg
            )
            self.assertTrue(ok)
            content = Path(cfg).read_text(encoding="utf-8")
            self.assertIn('mirror = "eDP-1"', content)

            ok2 = monitor_manager.persist_monitor(
                "HDMI-A-1", "1920x1080@60", "1920x0", 1.0, 0, False, mirror="", config_path=cfg
            )
            self.assertTrue(ok2)
            content2 = Path(cfg).read_text(encoding="utf-8")
            self.assertNotIn("mirror =", content2)
            self.assertIn('position = "1920x0"', content2)


if __name__ == "__main__":
    unittest.main()

