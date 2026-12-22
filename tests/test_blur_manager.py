import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

SERVICES_DIR = Path(__file__).resolve().parent.parent / "Asura-shell" / "Shell" / "quickshell" / "Services"
if str(SERVICES_DIR) not in sys.path:
    sys.path.insert(0, str(SERVICES_DIR))

import blur_manager


class TestBlurManagerRules(unittest.TestCase):
    def test_persist_rules_does_not_spill_across_layer_rule_blocks(self):
        sample_rules = '''hl.layer_rule({
    name = "asura-dock",
    match = { namespace = "^(asura-dock.*)$" },
    no_anim = true,
    blur = false,
    ignore_alpha = 0.05,
})
hl.layer_rule({
    name      = "asura-dock",
    match     = { namespace = "^asura-dock-.*" },
    no_anim   = true,
})
hl.layer_rule({
    name      = "asura-settings-liquid-transition",
    match     = { namespace = "^asura-settings-liquid-transition.*" },
    no_anim   = true,
    blur      = false,
})
'''
        with tempfile.TemporaryDirectory() as tmpdir:
            rules_path = Path(tmpdir) / ".config" / "hypr" / "hyprland" / "rules.lua"
            rules_path.parent.mkdir(parents=True, exist_ok=True)
            rules_path.write_text(sample_rules, encoding="utf-8")

            with mock.patch("os.path.expanduser", return_value=str(rules_path)):
                self.assertTrue(blur_manager.persist_rules(True))

            updated = rules_path.read_text(encoding="utf-8")
            self.assertIn(
                'name = "asura-dock",\n    match = { namespace = "^(asura-dock.*)$" },\n    no_anim = true,\n    blur = true,',
                updated,
            )
            self.assertIn(
                'name      = "asura-settings-liquid-transition",\n    match     = { namespace = "^asura-settings-liquid-transition.*" },\n    no_anim   = true,\n    blur      = false,',
                updated,
            )

    def test_persist_rules_self_heals_corrupted_transition_blur(self):
        corrupted_rules = '''hl.layer_rule({
    name      = "asura-settings-liquid-transition",
    match     = { namespace = "^asura-settings-liquid-transition.*" },
    no_anim   = true,
    blur      = true,
})
'''
        with tempfile.TemporaryDirectory() as tmpdir:
            rules_path = Path(tmpdir) / ".config" / "hypr" / "hyprland" / "rules.lua"
            rules_path.parent.mkdir(parents=True, exist_ok=True)
            rules_path.write_text(corrupted_rules, encoding="utf-8")

            with mock.patch("os.path.expanduser", return_value=str(rules_path)):
                self.assertTrue(blur_manager.persist_rules(True))

            updated = rules_path.read_text(encoding="utf-8")
            self.assertIn("blur      = false,", updated)
            self.assertNotIn("blur      = true,", updated)


if __name__ == "__main__":
    unittest.main()
