import importlib.util
import os
import tempfile
import unittest
from unittest import mock

SCRIPT_PATH = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "Asura-shell", "Shell", "quickshell", "Services", "gtk_theme_manager.py",
)

spec = importlib.util.spec_from_file_location("gtk_theme_manager", SCRIPT_PATH)
gtm = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gtm)


class GtkThemeManagerTestCase(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)

        self.home = os.path.join(self.tmp.name, "home")
        self.themes_dir = os.path.join(self.tmp.name, "themes")
        self.icons_dir = os.path.join(self.tmp.name, "icons")
        os.makedirs(self.home, exist_ok=True)
        os.makedirs(self.themes_dir, exist_ok=True)
        os.makedirs(self.icons_dir, exist_ok=True)

        self.gtk3_ini = os.path.join(self.home, ".config", "gtk-3.0", "settings.ini")
        self.gtk4_ini = os.path.join(self.home, ".config", "gtk-4.0", "settings.ini")
        self.gtk2_rc = os.path.join(self.home, ".gtkrc-2.0")
        self.default_cursor = os.path.join(self.home, ".icons", "default", "index.theme")
        self.hypr_vars = os.path.join(self.home, ".config", "asura", "hypr-vars.lua")
        self.qt6ct_conf = os.path.join(self.home, ".config", "qt6ct", "qt6ct.conf")
        self.qt5ct_conf = os.path.join(self.home, ".config", "qt5ct", "qt5ct.conf")
        self.kdeglobals = os.path.join(self.home, ".config", "kdeglobals")
        self.cursor_cache = os.path.join(self.tmp.name, "cursor_cache")

        self.patches = [
            mock.patch.object(gtm, "HOME", self.home),
            mock.patch.object(gtm, "GTK3_INI", self.gtk3_ini),
            mock.patch.object(gtm, "GTK4_INI", self.gtk4_ini),
            mock.patch.object(gtm, "GTK2_RC", self.gtk2_rc),
            mock.patch.object(gtm, "DEFAULT_ICON_THEME_INI", self.default_cursor),
            mock.patch.object(gtm, "HYPR_VARS_FILE", self.hypr_vars),
            mock.patch.object(gtm, "QT6CT_CONF", self.qt6ct_conf),
            mock.patch.object(gtm, "QT5CT_CONF", self.qt5ct_conf),
            mock.patch.object(gtm, "KDEGLOBALS_FILE", self.kdeglobals),
            mock.patch.object(gtm, "CURSOR_PREVIEW_CACHE_DIR", self.cursor_cache),
            mock.patch.object(gtm, "THEME_SEARCH_DIRS", [self.themes_dir]),
            mock.patch.object(gtm, "ICON_SEARCH_DIRS", [self.icons_dir]),
            mock.patch.object(gtm, "_run_gsettings_get", return_value=None),
            mock.patch.object(gtm, "_run_gsettings_set", return_value=True),
            mock.patch.object(gtm.shutil, "which", return_value=None),
        ]
        for p in self.patches:
            p.start()
            self.addCleanup(p.stop)

    def test_discovery_separates_gtk_icon_and_cursor_themes_with_previews(self):
        # Create sample GTK themes with @define-color palette
        os.makedirs(os.path.join(self.themes_dir, "adw-gtk3-dark", "gtk-3.0"))
        with open(os.path.join(self.themes_dir, "adw-gtk3-dark", "gtk-3.0", "gtk.css"), "w", encoding="utf-8") as f:
            f.write("@define-color window_bg_color #121318;\n@define-color accent_bg_color #89b4fa;\n")
        os.makedirs(os.path.join(self.themes_dir, "Adwaita", "gtk-4.0"))
        os.makedirs(os.path.join(self.themes_dir, "NotATheme"))

        # Create sample Icon theme with preview SVG
        icon_pack = os.path.join(self.icons_dir, "Conflux")
        os.makedirs(os.path.join(icon_pack, "scalable", "places"))
        with open(os.path.join(icon_pack, "index.theme"), "w", encoding="utf-8") as f:
            f.write("[Icon Theme]\nName=Conflux Icons\nDirectories=scalable/places\n")
        with open(os.path.join(icon_pack, "scalable", "places", "folder.svg"), "w", encoding="utf-8") as f:
            f.write("<svg></svg>")

        # Create cursor-only theme with minimal valid 2x2 XCursor binary
        import struct
        cursor_pack = os.path.join(self.icons_dir, "Bibata-Modern-Ice")
        os.makedirs(os.path.join(cursor_pack, "cursors"))
        with open(os.path.join(cursor_pack, "index.theme"), "w", encoding="utf-8") as f:
            f.write("[Icon Theme]\nName=Bibata\nComment=Cursor only\n")
        xcur_header = b"Xcur" + struct.pack("<III", 16, 0x00010000, 1)
        toc_entry = struct.pack("<III", 0xFFFD0002, 24, 28)
        img_hdr = struct.pack("<IIIIIIIII", 36, 0xFFFD0002, 24, 1, 2, 2, 0, 0, 0)
        pixels = struct.pack("<BBBB", 255, 255, 255, 255) * 4
        with open(os.path.join(cursor_pack, "cursors", "left_ptr"), "wb") as f:
            f.write(xcur_header + toc_entry + img_hdr + pixels)

        gtk_themes = gtm.discover_gtk_themes()
        self.assertEqual([t["name"] for t in gtk_themes], ["adw-gtk3-dark", "Adwaita"])
        self.assertTrue(gtk_themes[0]["isDark"])
        self.assertEqual(gtk_themes[0]["palette"]["bg"], "#121318")
        self.assertEqual(gtk_themes[0]["palette"]["accent"], "#89b4fa")
        self.assertFalse(gtk_themes[1]["isDark"])

        icon_themes, cursor_themes = gtm.discover_icon_and_cursor_themes()
        self.assertEqual([i["name"] for i in icon_themes], ["Conflux"])
        self.assertEqual(icon_themes[0]["displayName"], "Conflux Icons")
        self.assertEqual(len(icon_themes[0]["previews"]), 1)
        self.assertEqual(icon_themes[0]["previews"][0]["label"], "Folder")
        self.assertEqual([c["name"] for c in cursor_themes], ["Bibata-Modern-Ice"])
        self.assertEqual(len(cursor_themes[0]["previews"]), 1)
        self.assertEqual(cursor_themes[0]["previews"][0]["label"], "Pointer")
        self.assertTrue(os.path.isfile(cursor_themes[0]["previews"][0]["path"]))

    def test_apply_settings_persists_all_files_and_preserves_existing_keys(self):
        # Pre-seed gtk3 ini & hypr-vars.lua with unrelated keys
        os.makedirs(os.path.dirname(self.gtk3_ini), exist_ok=True)
        with open(self.gtk3_ini, "w", encoding="utf-8") as f:
            f.write("[Settings]\ngtk-application-prefer-dark-theme=1\ngtk-error-bell=1\n")
        os.makedirs(os.path.dirname(self.hypr_vars), exist_ok=True)
        with open(self.hypr_vars, "w", encoding="utf-8") as f:
            f.write("return {\n    windowRounding = 15,\n}\n")

        res = gtm.apply_settings({
            "gtkTheme": "adw-gtk3-dark",
            "iconTheme": "Conflux",
            "cursorTheme": "Bibata-Modern-Ice",
            "cursorSize": 28,
            "fontFamily": "Inter",
            "fontSize": 12,
            "fontHinting": "full",
            "fontAntialiasing": "rgba",
            "fontRgbaOrder": "rgb",
            "toolbarStyle": "both-horiz",
            "buttonImages": True,
        })
        self.assertEqual(res["status"], "ok")
        self.assertEqual(res["settings"]["fontName"], "Inter 12")

        # Verify gtk-3.0 preserved unrelated keys and updated new ones
        gtk3 = gtm._read_ini_settings(self.gtk3_ini)
        self.assertEqual(gtk3["gtk-application-prefer-dark-theme"], "1")
        self.assertEqual(gtk3["gtk-theme-name"], "adw-gtk3-dark")
        self.assertEqual(gtk3["gtk-icon-theme-name"], "Conflux")
        self.assertEqual(gtk3["gtk-cursor-theme-name"], "Bibata-Modern-Ice")
        self.assertEqual(gtk3["gtk-cursor-theme-size"], "28")
        self.assertEqual(gtk3["gtk-font-name"], "Inter 12")
        self.assertEqual(gtk3["gtk-xft-hintstyle"], "hintfull")
        self.assertEqual(gtk3["gtk-button-images"], "1")

        # Verify gtk-4.0, .gtkrc-2.0, default cursor theme, and hypr-vars.lua
        gtk4 = gtm._read_ini_settings(self.gtk4_ini)
        self.assertEqual(gtk4["gtk-theme-name"], "adw-gtk3-dark")
        self.assertEqual(gtk4["gtk-font-name"], "Inter 12")
        self.assertTrue(os.path.isfile(self.gtk2_rc))
        with open(self.default_cursor, "r", encoding="utf-8") as f:
            self.assertIn("Inherits=Bibata-Modern-Ice", f.read())

        hypr_vars = gtm._read_hypr_vars()
        self.assertEqual(hypr_vars["windowRounding"], 15)
        self.assertEqual(hypr_vars["cursorTheme"], "Bibata-Modern-Ice")
        self.assertEqual(hypr_vars["cursorSize"], 28)

        # Partial update: changing only cursorSize keeps gtkTheme & fontName intact
        res2 = gtm.apply_settings({"cursorSize": 32})
        self.assertEqual(res2["status"], "ok")
        self.assertEqual(res2["settings"]["gtkTheme"], "adw-gtk3-dark")
        self.assertEqual(res2["settings"]["fontName"], "Inter 12")
        self.assertEqual(res2["settings"]["cursorSize"], 32)

        # Verify Qt6/KDE icon theme sync
        with open(self.qt6ct_conf, "r", encoding="utf-8") as f:
            self.assertIn("icon_theme=Conflux", f.read())
        with open(self.kdeglobals, "r", encoding="utf-8") as f:
            self.assertIn("Theme=Conflux", f.read())

    def test_resolve_icons_uses_active_theme_with_inherits_fallback(self):
        base_pack = os.path.join(self.icons_dir, "FallbackPack")
        os.makedirs(os.path.join(base_pack, "scalable", "apps"))
        with open(os.path.join(base_pack, "index.theme"), "w", encoding="utf-8") as f:
            f.write("[Icon Theme]\nName=Fallback\nDirectories=scalable/apps\n")
        with open(os.path.join(base_pack, "scalable", "apps", "firefox.svg"), "w", encoding="utf-8") as f:
            f.write("<svg>fallback</svg>")

        main_pack = os.path.join(self.icons_dir, "Conflux")
        os.makedirs(os.path.join(main_pack, "scalable", "apps"))
        with open(os.path.join(main_pack, "index.theme"), "w", encoding="utf-8") as f:
            f.write("[Icon Theme]\nName=Conflux\nInherits=FallbackPack\nDirectories=scalable/apps\n")
        with open(os.path.join(main_pack, "scalable", "apps", "kitty.svg"), "w", encoding="utf-8") as f:
            f.write("<svg>conflux</svg>")

        res = gtm.resolve_icons("Conflux", ["kitty", "firefox", "nonexistent-app"])
        self.assertEqual(res["status"], "ok")
        self.assertIn("Conflux", res["icons"]["kitty"])
        self.assertIn("FallbackPack", res["icons"]["firefox"])
        self.assertNotIn("nonexistent-app", res["icons"])


if __name__ == "__main__":
    unittest.main()

