import importlib.util
import os
import unittest

SCRIPT_PATH = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "Asura-shell", "Shell", "quickshell", "Services", "dock_manager.py",
)

spec = importlib.util.spec_from_file_location("dock_manager", SCRIPT_PATH)
dm = importlib.util.module_from_spec(spec)
spec.loader.exec_module(dm)


class DockManagerTestCase(unittest.TestCase):
    def setUp(self):
        self.raw_monitors = [
            {
                "id": 0,
                "name": "HDMI-A-1",
                "x": 0,
                "y": 0,
                "width": 1920,
                "height": 1080,
                "scale": 1.0,
                "transform": 0,
                "activeWorkspace": {"id": 1},
                "focused": True,
            },
            {
                "id": 1,
                "name": "DP-1",
                "x": 1920,
                "y": 0,
                "width": 2560,
                "height": 1440,
                "scale": 1.25,
                "transform": 0,
                "activeWorkspace": {"id": 2},
                "focused": False,
            },
        ]
        self.monitors = dm.normalize_monitors(self.raw_monitors)

    def test_normalize_monitors_marks_primary_and_applies_scale(self):
        self.assertEqual(len(self.monitors), 2)
        self.assertTrue(self.monitors[0]["isPrimary"])
        self.assertFalse(self.monitors[1]["isPrimary"])
        self.assertAlmostEqual(self.monitors[1]["width"], 2560 / 1.25)
        self.assertAlmostEqual(self.monitors[1]["height"], 1440 / 1.25)

    def test_normalize_clients_filters_unmapped_and_preserves_special_workspaces(self):
        raw = [
            {
                "address": "0x111",
                "class": "kitty",
                "initialClass": "kitty",
                "title": "Terminal",
                "workspace": {"id": 1},
                "monitor": 0,
                "at": [100, 100],
                "size": [800, 600],
                "mapped": True,
                "hidden": False,
                "floating": True,
                "fullscreen": 0,
            },
            {
                "address": "0x222",
                "class": "spotify",
                "workspace": {"id": -98},
                "monitor": 0,
                "at": [0, 0],
                "size": [1920, 1080],
                "mapped": True,
                "hidden": False,
            },
            {
                "address": "0x333",
                "class": "hidden-win",
                "workspace": {"id": 1},
                "monitor": 0,
                "mapped": False,
                "hidden": True,
            },
            {
                "address": "0x444",
                "class": "zero-ws",
                "workspace": {"id": 0},
                "monitor": 0,
                "mapped": True,
                "hidden": False,
            },
        ]
        clients = dm.normalize_clients(raw, active_address="0x111", monitors=self.monitors)
        self.assertEqual(len(clients), 2)
        self.assertEqual(clients[0]["class"], "kitty")
        self.assertFalse(clients[0]["isSpecial"])
        self.assertEqual(clients[0]["monitorName"], "HDMI-A-1")
        self.assertTrue(clients[0]["focused"])
        self.assertEqual(clients[1]["class"], "spotify")
        self.assertEqual(clients[1]["workspaceId"], -98)
        self.assertTrue(clients[1]["isSpecial"])

    def test_smart_dodge_handles_active_and_inactive_special_workspace(self):
        special_clients = [{
            "workspaceId": -98,
            "isSpecial": True,
            "monitorName": "HDMI-A-1",
            "at": [200, 100],
            "size": [1520, 960],
            "fullscreen": False,
        }]

        # Underlying workspace 1 is empty and special workspace is closed -> should NOT dodge
        mon_closed = dict(self.monitors[0], activeSpecialWorkspaceId=0)
        self.assertFalse(dm.compute_dodge_state(mon_closed, special_clients, dock_position="bottom"))

        # Special workspace -98 is opened over empty workspace 1 -> MUST dodge
        mon_open = dict(self.monitors[0], activeSpecialWorkspaceId=-98)
        self.assertTrue(dm.compute_dodge_state(mon_open, special_clients, dock_position="bottom"))

        # A different special workspace -97 is opened -> should NOT dodge for -98's window
        mon_other = dict(self.monitors[0], activeSpecialWorkspaceId=-97)
        self.assertFalse(dm.compute_dodge_state(mon_other, special_clients, dock_position="bottom"))

    def test_smart_dodge_handles_name_only_special_workspace_without_id(self):
        # Hyprland v0.57+ omits "id" on special workspaces and uses name/type instead
        raw_mon = [{
            "id": 0,
            "name": "HDMI-A-1",
            "x": 0,
            "y": 0,
            "width": 1920,
            "height": 1080,
            "scale": 1.0,
            "transform": 0,
            "activeWorkspace": {"address": "3", "id": 3, "type": "normal", "name": "3"},
            "specialWorkspace": {"address": "special:special", "type": "special", "name": "special:special"},
            "focused": True,
        }]
        raw_clients = [{
            "address": "0x999",
            "class": "Spotify",
            "workspace": {"address": "special:special", "type": "special", "name": "special:special"},
            "monitor": 0,
            "at": [10, 46],
            "size": [1900, 1024],
            "mapped": True,
            "hidden": False,
            "floating": False,
            "fullscreen": 0,
        }]
        mons = dm.normalize_monitors(raw_mon)
        clients = dm.normalize_clients(raw_clients, monitors=mons)
        self.assertEqual(len(clients), 1)
        self.assertTrue(clients[0]["isSpecial"])
        self.assertEqual(clients[0]["workspaceName"], "special:special")
        self.assertTrue(dm.compute_dodge_state(mons[0], clients, dock_position="bottom"))

        # When special workspace is closed (empty name) -> must NOT dodge
        mons_closed = [dict(mons[0], activeSpecialWorkspaceName="", activeSpecialWorkspaceId=0)]
        self.assertFalse(dm.compute_dodge_state(mons_closed[0], clients, dock_position="bottom"))

    def test_smart_dodge_across_all_four_edges(self):
        mon = self.monitors[0]  # 1920x1080 at (0,0), workspace 1

        # 1. Empty workspace -> never dodges
        self.assertFalse(dm.compute_dodge_state(mon, [], dock_position="bottom"))

        # 2. Floating window centered away from all 4 edges -> does NOT dodge
        centered_win = [{
            "workspaceId": 1,
            "monitorName": "HDMI-A-1",
            "at": [500, 250],
            "size": [900, 500],
            "fullscreen": False,
        }]
        for pos in ("bottom", "top", "left", "right"):
            self.assertFalse(dm.compute_dodge_state(mon, centered_win, dock_position=pos))

        # 3. Fullscreen window -> always dodges on every edge
        fs_win = [{
            "workspaceId": 1,
            "monitorName": "HDMI-A-1",
            "at": [500, 250],
            "size": [500, 300],
            "fullscreen": True,
        }]
        for pos in ("bottom", "top", "left", "right"):
            self.assertTrue(dm.compute_dodge_state(mon, fs_win, dock_position=pos))

        # 4. Window overlapping bottom dock zone -> dodges on bottom, NOT on top/left/right
        bottom_win = [{
            "workspaceId": 1,
            "monitorName": "HDMI-A-1",
            "at": [600, 900],
            "size": [700, 170],
            "fullscreen": False,
        }]
        self.assertTrue(dm.compute_dodge_state(mon, bottom_win, dock_position="bottom"))
        self.assertFalse(dm.compute_dodge_state(mon, bottom_win, dock_position="top"))
        self.assertFalse(dm.compute_dodge_state(mon, bottom_win, dock_position="left"))
        self.assertFalse(dm.compute_dodge_state(mon, bottom_win, dock_position="right"))

        # 5. Window overlapping left edge -> dodges on left, NOT on right
        left_win = [{
            "workspaceId": 1,
            "monitorName": "HDMI-A-1",
            "at": [10, 300],
            "size": [400, 500],
            "fullscreen": False,
        }]
        self.assertTrue(dm.compute_dodge_state(mon, left_win, dock_position="left"))
        self.assertFalse(dm.compute_dodge_state(mon, left_win, dock_position="right"))

        # 6. Window on a different workspace does NOT trigger dodge
        other_ws_win = [{
            "workspaceId": 2,
            "monitorName": "HDMI-A-1",
            "at": [0, 0],
            "size": [1920, 1080],
            "fullscreen": True,
        }]
        self.assertFalse(dm.compute_dodge_state(mon, other_ws_win, dock_position="bottom"))

        # 7. Bar offset extends dock zone depth when bar & dock share the same edge
        near_top_win = [{
            "workspaceId": 1,
            "monitorName": "HDMI-A-1",
            "at": [500, 95],
            "size": [900, 400],
            "fullscreen": False,
        }]
        self.assertFalse(dm.compute_dodge_state(mon, near_top_win, dock_position="top", dock_thickness=64, edge_margin=10, bar_offset=0))
        self.assertTrue(dm.compute_dodge_state(mon, near_top_win, dock_position="top", dock_thickness=64, edge_margin=10, bar_offset=46))


if __name__ == "__main__":
    unittest.main()

