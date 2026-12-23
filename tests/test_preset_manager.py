import importlib.util
import json
import os
import tempfile
import unittest
from unittest import mock


SCRIPT_PATH = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "Asura-shell", "Shell", "quickshell", "Services", "preset_manager.py",
)

spec = importlib.util.spec_from_file_location("preset_manager", SCRIPT_PATH)
pm = importlib.util.module_from_spec(spec)
spec.loader.exec_module(pm)


class PresetAndThemeIsolationTestCase(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)

        self.asura_dir = os.path.join(self.tmp.name, "asura")
        self.data_dir = os.path.join(self.asura_dir, "data")
        self.presets_dir = os.path.join(self.data_dir, "presets")
        self.themes_dir = os.path.join(self.data_dir, "themes")
        os.makedirs(self.asura_dir, exist_ok=True)

        self.config_file = os.path.join(self.asura_dir, "config.json")
        self.colors_file = os.path.join(self.asura_dir, "colors.json")
        self.bar_widgets_file = os.path.join(self.asura_dir, "bar_widgets.json")
        self.wp_file = os.path.join(self.tmp.name, "sample_wp.png")
        with open(self.wp_file, "wb") as f:
            f.write(b"\x89PNG\r\n\x1a\nFAKEIMAGE")

        self.initial_config = {
            # Appearance keys
            "wallpaper": self.wp_file,
            "theme": "ocean",
            "isDarkMode": True,
            "generalOpacity": 0.85,
            "generalRadius": 20,
            "blurEnabled": True,
            "blurStrength": "6",
            "barPosition": "top",
            "launcherPosition": "center",
            "appThemingEnabled": True,
            # Non-appearance system keys
            "nightLightEnabled": True,
            "nightLightTemp": 3400,
            "ecoMode": False,
            "autoPowerSaverThreshold": 20,
            "mouseSensitivity": 0.25,
            "defaultApps": {"browser": "firefox"},
            "launcherHiddenApps": ["lstopo"],
            "notificationTimeout": 4500,
            "customKeybinds": [{"key": "SUPER+X", "cmd": "kitty"}],
        }
        pm.write_json_file(self.config_file, self.initial_config)
        pm.write_json_file(self.colors_file, {"primary": "#89b4fa", "primarySlot": "base0D", "base0D": "#89b4fa"})
        pm.write_json_file(self.bar_widgets_file, {"left": [], "center": [], "right": []})

        self.patches = [
            mock.patch.object(pm, "ASURA_DIR", self.asura_dir),
            mock.patch.object(pm, "DATA_DIR", self.data_dir),
            mock.patch.object(pm, "PRESETS_DIR", self.presets_dir),
            mock.patch.object(pm, "PRESETS_INDEX_FILE", os.path.join(self.presets_dir, "presets.json")),
            mock.patch.object(pm, "THEMES_DIR", self.themes_dir),
            mock.patch.object(pm, "THEMES_INDEX_FILE", os.path.join(self.themes_dir, "themes.json")),
            mock.patch.object(pm, "CONFIG_FILE", self.config_file),
            mock.patch.object(pm, "COLORS_FILE", self.colors_file),
            mock.patch.object(pm, "BAR_WIDGETS_FILE", self.bar_widgets_file),
            mock.patch.object(pm, "WINDOW_MGR_SCRIPT", "/nonexistent/window_manager.py"),
            mock.patch.object(pm, "DEFAULT_APPS_MGR_SCRIPT", "/nonexistent/default_apps_manager.py"),
            mock.patch.object(pm, "MONITOR_MGR_SCRIPT", "/nonexistent/monitor_manager.py"),
            mock.patch.object(pm, "KEYBOARD_MGR_SCRIPT", "/nonexistent/keyboard_manager.py"),
            mock.patch.object(pm, "SHORTCUTS_MGR_SCRIPT", "/nonexistent/shortcuts_manager.py"),
            mock.patch.object(pm, "BLUR_MGR_SCRIPT", "/nonexistent/blur_manager.py"),
            mock.patch.object(pm.subprocess, "run", return_value=mock.Mock(returncode=0, stdout="{}")),
        ]
        for p in self.patches:
            p.start()
            self.addCleanup(p.stop)

    def test_theme_scope_is_strictly_appearance_only_and_isolated_from_presets(self):
        saved = pm.save_item("Midnight Ocean", scope="themes")
        self.assertEqual(saved["status"], "ok")
        theme_id = saved["item"]["id"]
        self.assertEqual(saved["item"]["modules"], pm.DEFAULT_THEME_MODULES)
        self.assertNotIn("general", saved["item"]["modules"])

        # Isolated stores: themes has user item + built-in default; presets only has built-in default
        themes_list = pm.list_items("themes")
        presets_list = pm.list_items("presets")
        self.assertEqual(len([t for t in themes_list if not t.get("builtIn")]), 1)
        self.assertEqual(len([p for p in presets_list if not p.get("builtIn")]), 0)

        # Mutate BOTH appearance and non-appearance keys on disk
        mutated = dict(self.initial_config)
        mutated["theme"] = "dracula"
        mutated["isDarkMode"] = False
        mutated["barPosition"] = "left"
        mutated["nightLightTemp"] = 5000
        mutated["ecoMode"] = True
        mutated["mouseSensitivity"] = -0.75
        mutated["launcherHiddenApps"] = ["lstopo", "htop"]
        mutated["notificationTimeout"] = 9000
        pm.write_json_file(self.config_file, mutated)

        # Applying theme MUST restore Appearance keys ONLY and preserve all non-Appearance keys
        res = pm.apply_item(theme_id, scope="themes")
        self.assertEqual(res["status"], "ok")

        after = pm.read_json_file(self.config_file)
        self.assertEqual(after["theme"], "ocean")
        self.assertEqual(after["isDarkMode"], True)
        self.assertEqual(after["barPosition"], "top")
        # System settings MUST remain untouched!
        self.assertEqual(after["nightLightTemp"], 5000)
        self.assertEqual(after["ecoMode"], True)
        self.assertEqual(after["mouseSensitivity"], -0.75)
        self.assertEqual(after["launcherHiddenApps"], ["lstopo", "htop"])
        self.assertEqual(after["notificationTimeout"], 9000)

    def test_preset_full_and_selective_restore_and_export_import(self):
        saved = pm.save_item("Work Profile", scope="presets")
        self.assertEqual(saved["status"], "ok")
        preset_id = saved["preset"]["id"]
        self.assertEqual(saved["preset"]["modules"], pm.DEFAULT_PRESET_MODULES)

        # Isolated stores: presets has user item + built-in default; themes only has built-in default
        self.assertEqual(len([p for p in pm.list_items("presets") if not p.get("builtIn")]), 1)
        self.assertEqual(len([t for t in pm.list_items("themes") if not t.get("builtIn")]), 0)

        # Export & import into a fresh copy
        archive_path = os.path.join(self.tmp.name, "work_profile.tar.gz")
        exp = pm.export_item(preset_id, archive_path, scope="presets")
        self.assertEqual(exp["status"], "ok")
        self.assertTrue(os.path.isfile(archive_path))

        imp = pm.import_item(archive_path, scope="presets")
        self.assertEqual(imp["status"], "ok")
        self.assertEqual(imp["imported"]["name"], "Work Profile")
        self.assertEqual(len([p for p in pm.list_items("presets") if not p.get("builtIn")]), 2)

        # Mutate config on disk
        mutated = dict(self.initial_config)
        mutated["theme"] = "nord"
        mutated["nightLightTemp"] = 6000
        mutated["mouseSensitivity"] = -0.5
        mutated["notificationTimeout"] = 8000
        pm.write_json_file(self.config_file, mutated)

        # Selective restore: restore ONLY ["display", "input"]
        res = pm.apply_item(preset_id, selected_modules=["display", "input"], scope="presets")
        self.assertEqual(res["status"], "ok")
        self.assertEqual(res["appliedModules"], ["display", "input"])

        after = pm.read_json_file(self.config_file)
        self.assertEqual(after["nightLightTemp"], 3400)
        self.assertEqual(after["mouseSensitivity"], 0.25)
        # Unselected modules remain mutated
        self.assertEqual(after["theme"], "nord")
        self.assertEqual(after["notificationTimeout"], 8000)

    def test_theme_batch_export_import_and_delete(self):
        t1 = pm.save_item("Ocean Breeze", scope="themes")["item"]["id"]
        t2 = pm.save_item("Warm Paper", scope="themes")["item"]["id"]
        t3 = pm.save_item("Nordic Dusk", scope="themes")["item"]["id"]
        self.assertEqual(len([t for t in pm.list_items("themes") if not t.get("builtIn")]), 3)

        # Batch export 2 themes into a single bundle archive
        bundle_path = os.path.join(self.tmp.name, "themes_bundle.tar.gz")
        exp = pm.export_batch([t1, t2], bundle_path, scope="themes")
        self.assertEqual(exp["status"], "ok")
        self.assertEqual(exp["count"], 2)
        self.assertTrue(os.path.isfile(bundle_path))

        # Single export of 3rd theme
        single_path = os.path.join(self.tmp.name, "nordic.tar.gz")
        exp_single = pm.export_item(t3, single_path, scope="themes")
        self.assertEqual(exp_single["status"], "ok")

        # Batch delete all 3 originals (+ attempting to include built-in default must skip default)
        deleted = pm.delete_batch([t1, t2, t3, pm.DEFAULT_THEME_ID], scope="themes")
        self.assertEqual(deleted["status"], "ok")
        self.assertEqual(deleted["count"], 3)
        remaining = pm.list_items("themes")
        self.assertEqual(len(remaining), 1)
        self.assertEqual(remaining[0]["id"], pm.DEFAULT_THEME_ID)

        # Batch import both the bundle (2 themes) and the single file (1 theme) at once -> 3 custom + 1 built-in
        imp = pm.import_batch([bundle_path, single_path], scope="themes")
        self.assertEqual(imp["status"], "ok")
        self.assertEqual(imp["count"], 3)
        self.assertEqual(len([t for t in pm.list_items("themes") if not t.get("builtIn")]), 3)

    def test_builtin_default_theme_and_preset_seeding_apply_and_protection(self):
        # 1. Auto-seeding on first list_items call
        themes = pm.list_items("themes")
        presets = pm.list_items("presets")
        self.assertEqual(len(themes), 1)
        self.assertEqual(len(presets), 1)

        def_theme = themes[0]
        def_preset = presets[0]
        self.assertEqual(def_theme["id"], pm.DEFAULT_THEME_ID)
        self.assertEqual(def_theme["name"], pm.DEFAULT_ITEM_NAME)
        self.assertTrue(def_theme.get("builtIn"))
        self.assertEqual(def_theme["modules"], pm.DEFAULT_THEME_MODULES)

        self.assertEqual(def_preset["id"], pm.DEFAULT_PRESET_ID)
        self.assertEqual(def_preset["name"], pm.DEFAULT_ITEM_NAME)
        self.assertTrue(def_preset.get("builtIn"))
        self.assertEqual(def_preset["modules"], pm.DEFAULT_PRESET_MODULES)

        # 2. Protection against delete & overwrite
        self.assertEqual(pm.delete_item(pm.DEFAULT_THEME_ID, scope="themes")["status"], "error")
        self.assertEqual(pm.delete_item(pm.DEFAULT_PRESET_ID, scope="presets")["status"], "error")
        self.assertEqual(pm.save_item("Overwrite Attempt", item_id=pm.DEFAULT_THEME_ID, scope="themes")["status"], "error")
        self.assertEqual(pm.save_item("Overwrite Attempt", item_id=pm.DEFAULT_PRESET_ID, scope="presets")["status"], "error")

        # 3. Mutate config heavily, then apply default theme -> restores Appearance only
        mutated = dict(self.initial_config)
        mutated["theme"] = "dracula"
        mutated["isDarkMode"] = False
        mutated["generalRadius"] = 0
        mutated["barPosition"] = "bottom"
        mutated["dockEnabled"] = False
        mutated["dockPosition"] = "left"
        mutated["desktopWidgets"] = [{"id": "dw_1", "type": "clock", "x": 0.5, "y": 0.3, "scale": 1.1, "rotation": 15, "mode": "stacked", "options": {"use24h": True}}]
        mutated["nightLightTemp"] = 5100
        mutated["ecoMode"] = True
        pm.write_json_file(self.config_file, mutated)

        res_t = pm.apply_item(pm.DEFAULT_THEME_ID, scope="themes")
        self.assertEqual(res_t["status"], "ok")
        after_theme = pm.read_json_file(self.config_file)
        self.assertEqual(after_theme["theme"], "ocean")
        self.assertEqual(after_theme["isDarkMode"], True)
        self.assertEqual(after_theme["generalRadius"], 20)
        self.assertEqual(after_theme["barPosition"], "top")
        self.assertEqual(after_theme["dockEnabled"], True)
        self.assertEqual(after_theme["dockPosition"], "bottom")
        self.assertEqual(after_theme["desktopWidgets"], [])
        # Non-appearance keys untouched by theme
        self.assertEqual(after_theme["nightLightTemp"], 5100)
        self.assertEqual(after_theme["ecoMode"], True)

        # 4. Apply default preset -> restores full system defaults including bar applets
        res_p = pm.apply_item(pm.DEFAULT_PRESET_ID, scope="presets")
        self.assertEqual(res_p["status"], "ok")
        after_preset = pm.read_json_file(self.config_file)
        self.assertEqual(after_preset["nightLightTemp"], 3500)
        self.assertEqual(after_preset["ecoMode"], False)
        self.assertEqual(after_preset["autoPowerSaverThreshold"], 20)
        restored_bar = pm.read_json_file(self.bar_widgets_file)
        self.assertTrue(len(restored_bar.get("left", [])) > 0)
        self.assertTrue(len(restored_bar.get("right", [])) > 0)

    def test_theme_and_preset_save_and_restore_dock_settings(self):
        # Simulate config.json with custom dock settings and missing default dock keys
        cfg = dict(self.initial_config)
        cfg["dockEnabled"] = False
        cfg["dockPosition"] = "left"
        cfg["dockIconSize"] = 56
        cfg["dockPinnedApps"] = ["kitty", "firefox"]
        cfg.pop("dockVisibilityMode", None)
        pm.write_json_file(self.config_file, cfg)

        saved_theme = pm.save_item("Custom Dock Theme", scope="themes")
        self.assertEqual(saved_theme["status"], "ok")
        t_id = saved_theme["item"]["id"]
        self.assertIn("dock", saved_theme["item"]["modules"])

        # Mutate dock settings, then apply saved theme -> must restore all dock settings (including default fallback)
        mutated = dict(cfg)
        mutated["dockEnabled"] = True
        mutated["dockPosition"] = "right"
        mutated["dockIconSize"] = 36
        mutated["dockPinnedApps"] = ["code"]
        mutated["dockVisibilityMode"] = "always"
        pm.write_json_file(self.config_file, mutated)

        self.assertEqual(pm.apply_item(t_id, scope="themes")["status"], "ok")
        after = pm.read_json_file(self.config_file)
        self.assertEqual(after["dockEnabled"], False)
        self.assertEqual(after["dockPosition"], "left")
        self.assertEqual(after["dockIconSize"], 56)
        self.assertEqual(after["dockPinnedApps"], ["kitty", "firefox"])
        self.assertEqual(after["dockVisibilityMode"], "dodge")

        # Also verify full Preset save & restore preserves dock settings
        saved_preset = pm.save_item("Custom Dock Preset", scope="presets")
        self.assertEqual(saved_preset["status"], "ok")
        p_id = saved_preset["item"]["id"]
        pm.write_json_file(self.config_file, mutated)
        self.assertEqual(pm.apply_item(p_id, scope="presets")["status"], "ok")
        after_p = pm.read_json_file(self.config_file)
        self.assertEqual(after_p["dockEnabled"], False)
        self.assertEqual(after_p["dockPosition"], "left")
        self.assertEqual(after_p["dockIconSize"], 56)
        self.assertEqual(after_p["dockPinnedApps"], ["kitty", "firefox"])

    def test_theme_and_preset_keys_cover_latest_settings(self):
        bar_keys = set(pm.THEME_MODULE_KEYS["bar"])
        dock_keys = set(pm.THEME_MODULE_KEYS["dock"])
        launcher_keys = set(pm.THEME_MODULE_KEYS["launcher"])
        wp_keys = set(pm.THEME_MODULE_KEYS["wallpaper"])
        defaults = pm.build_default_appearance_config()

        for k in ("barMeltEnabled", "barMeltRadius", "barMeltStyle", "barLiquidPhysicsEnabled",
                  "barLiquidIntensity", "barOrganicOutlineEnabled", "motionSpeed", "reduceMotion",
                  "barHoverMenusEnabled", "clockFormat", "clock24h", "weekStartsOnMonday"):
            self.assertIn(k, bar_keys)
            self.assertIn(k, defaults)

        self.assertIn("desktopWidgetsSnap", wp_keys)
        self.assertIn("desktopWidgetsSnap", defaults)
        self.assertNotIn("dockEdgeMargin", dock_keys)
        self.assertNotIn("dockEdgeMargin", defaults)

        for k in ("launcherPosition", "launcherMode", "launcherCommandsNoPrefix",
                  "launcherCalculatorNoPrefix", "launcherWebSearchNoPrefix"):
            self.assertIn(k, launcher_keys)
            self.assertIn(k, defaults)

        self.assertEqual(defaults["launcherPosition"], "bottom")
        self.assertEqual(defaults["launcherMode"], "default")

    def test_apply_item_normalizes_legacy_launcher_configs(self):
        def _write_theme(tid, cfg):
            folder = os.path.join(pm.THEMES_DIR, tid)
            os.makedirs(folder, exist_ok=True)
            payload = {
                "manifest": {"id": tid, "name": tid, "modules": ["launcher"]},
                "modules": ["launcher"],
                "config": cfg,
            }
            pm.write_json_file(os.path.join(folder, "theme.json"), payload)

        _write_theme("legacy_zen", {"launcherPosition": "zen mode"})
        _write_theme("legacy_bar", {"launcherPosition": "bar"})
        _write_theme("modern_left_cover", {"launcherPosition": "left", "launcherMode": "zen"})

        self.assertEqual(pm.apply_item("legacy_zen", scope="themes")["status"], "ok")
        c1 = pm.read_json_file(self.config_file)
        self.assertEqual(c1["launcherPosition"], "center")
        self.assertEqual(c1["launcherMode"], "zen")

        self.assertEqual(pm.apply_item("legacy_bar", scope="themes")["status"], "ok")
        c2 = pm.read_json_file(self.config_file)
        self.assertEqual(c2["launcherPosition"], "bottom")
        self.assertEqual(c2["launcherMode"], "default")

        self.assertEqual(pm.apply_item("modern_left_cover", scope="themes")["status"], "ok")
        c3 = pm.read_json_file(self.config_file)
        self.assertEqual(c3["launcherPosition"], "left")
        self.assertEqual(c3["launcherMode"], "zen")

    def test_theme_liquid_transition_wiring(self):
        repo_root = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
        qs_dir = os.path.join(repo_root, "Asura-shell", "Shell", "quickshell")
        with open(os.path.join(qs_dir, "Services", "PresetService.qml"), encoding="utf-8") as f:
            svc_src = f.read()
        with open(os.path.join(qs_dir, "Modules", "ThemeTransitionOverlay.qml"), encoding="utf-8") as f:
            ov_src = f.read()
        with open(os.path.join(qs_dir, "shell.qml"), encoding="utf-8") as f:
            shell_src = f.read()
        with open(os.path.join(repo_root, "Asura-shell", "hypr", "hyprland", "rules.lua"), encoding="utf-8") as f:
            rules_src = f.read()

        self.assertTrue(os.path.isfile(os.path.join(qs_dir, "Shaders", "theme_liquid_wipe.frag.qsb")))
        self.assertIn("_beginSnapshotTransition", svc_src)
        self.assertIn("transitionPhase", svc_src)
        self.assertIn("theme_liquid_wipe.frag.qsb", ov_src)
        self.assertIn("mask: Region {}", ov_src)
        self.assertIn("ThemeTransitionOverlay", shell_src)
        self.assertIn('target: "theme"', shell_src)
        self.assertIn("asura-theme-transition", rules_src)


if __name__ == "__main__":
    unittest.main()

