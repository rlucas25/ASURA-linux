#!/usr/bin/env python3
"""Native GTK, Icon Theme, Mouse Cursor, and System Font manager for ASURA Shell.

Replaces nwg-look by reading/writing gsettings (org.gnome.desktop.interface),
~/.config/gtk-3.0/settings.ini, ~/.config/gtk-4.0/settings.ini, ~/.gtkrc-2.0,
~/.icons/default/index.theme, ~/.config/asura/hypr-vars.lua, and applying live
Hyprland cursor updates via `hyprctl setcursor`.
"""

import binascii
import configparser
import json
import os
import re
import shutil
import struct
import subprocess
import sys
import zlib

HOME = os.path.expanduser("~")
GTK3_INI = os.path.join(HOME, ".config", "gtk-3.0", "settings.ini")
GTK4_INI = os.path.join(HOME, ".config", "gtk-4.0", "settings.ini")
GTK2_RC = os.path.join(HOME, ".gtkrc-2.0")
DEFAULT_ICON_THEME_INI = os.path.join(HOME, ".icons", "default", "index.theme")
HYPR_VARS_FILE = os.path.join(HOME, ".config", "asura", "hypr-vars.lua")
QT6CT_CONF = os.path.join(HOME, ".config", "qt6ct", "qt6ct.conf")
QT5CT_CONF = os.path.join(HOME, ".config", "qt5ct", "qt5ct.conf")
KDEGLOBALS_FILE = os.path.join(HOME, ".config", "kdeglobals")
CURSOR_PREVIEW_CACHE_DIR = os.path.join(HOME, ".cache", "asura", "cursor_previews")

THEME_SEARCH_DIRS = [
    "/usr/share/themes",
    os.path.join(HOME, ".themes"),
    os.path.join(HOME, ".local", "share", "themes"),
]

ICON_SEARCH_DIRS = [
    "/usr/share/icons",
    os.path.join(HOME, ".icons"),
    os.path.join(HOME, ".local", "share", "icons"),
]

GSETTINGS_SCHEMA = "org.gnome.desktop.interface"

TOOLBAR_STYLE_TO_GTK = {
    "both": "GTK_TOOLBAR_BOTH",
    "both-horiz": "GTK_TOOLBAR_BOTH_HORIZ",
    "icons": "GTK_TOOLBAR_ICONS",
    "text": "GTK_TOOLBAR_TEXT",
}
GTK_TO_TOOLBAR_STYLE = {v: k for k, v in TOOLBAR_STYLE_TO_GTK.items()}

TOOLBAR_SIZE_TO_GTK = {
    "small": "GTK_ICON_SIZE_SMALL_TOOLBAR",
    "large": "GTK_ICON_SIZE_LARGE_TOOLBAR",
}
GTK_TO_TOOLBAR_SIZE = {v: k for k, v in TOOLBAR_SIZE_TO_GTK.items()}

HINTING_TO_XFT = {
    "none": "hintnone",
    "slight": "hintslight",
    "medium": "hintmedium",
    "full": "hintfull",
}
XFT_TO_HINTING = {v: k for k, v in HINTING_TO_XFT.items()}

PREVIEW_ICON_CANDIDATES = [
    ("Folder", ["folder", "inode-directory", "folder-blue", "folder-default"]),
    ("Home", ["user-home", "folder-home", "go-home"]),
    ("Downloads", ["folder-download", "folder-downloads", "download"]),
    ("Trash", ["user-trash", "user-trash-full", "trash-empty", "edit-delete"]),
    ("Files", ["system-file-manager", "org.gnome.Nautilus", "file-manager", "dolphin", "thunar"]),
    ("Terminal", ["utilities-terminal", "terminal", "org.gnome.Terminal", "konsole", "kitty"]),
    ("Browser", ["web-browser", "internet-web-browser", "firefox", "chromium", "google-chrome"]),
    ("Settings", ["preferences-system", "preferences-desktop", "systemsettings", "configure"]),
    ("Document", ["text-x-generic", "text-plain", "accessories-text-editor", "document-new"]),
    ("Pictures", ["folder-pictures", "image-x-generic", "image-png", "image-jpeg"]),
    ("Audio", ["audio-volume-high", "folder-music", "audio-x-generic", "multimedia-volume-control"]),
    ("Network", ["network-wireless", "network-wireless-signal-excellent", "preferences-system-network", "network-wired"]),
]

PREVIEW_CURSOR_CANDIDATES = [
    ("Pointer", ["left_ptr", "default", "arrow", "top_left_arrow"]),
    ("Link", ["hand2", "pointer", "hand1", "pointing_hand"]),
    ("Text", ["xterm", "text", "ibeam"]),
    ("Busy", ["left_ptr_watch", "progress", "watch", "wait"]),
    ("Move", ["fleur", "move", "all-scroll", "grabbing"]),
    ("Resize", ["sb_h_double_arrow", "ew-resize", "size_hor", "col-resize"]),
]


def _run_gsettings_get(key):
    if not shutil.which("gsettings"):
        return None
    try:
        res = subprocess.run(
            ["gsettings", "get", GSETTINGS_SCHEMA, key],
            capture_output=True,
            text=True,
            timeout=2,
        )
        if res.returncode == 0:
            val = res.stdout.strip()
            if (val.startswith("'") and val.endswith("'")) or (
                val.startswith('"') and val.endswith('"')
            ):
                val = val[1:-1]
            return val
    except Exception:
        pass
    return None


def _run_gsettings_set(key, value):
    if not shutil.which("gsettings"):
        return False
    try:
        res = subprocess.run(
            ["gsettings", "set", GSETTINGS_SCHEMA, key, str(value)],
            capture_output=True,
            text=True,
            timeout=2,
        )
        return res.returncode == 0
    except Exception:
        return False


def _read_ini_settings(path):
    data = {}
    if not os.path.exists(path):
        return data
    try:
        with open(path, "r", encoding="utf-8", errors="ignore") as f:
            in_settings = False
            for raw_line in f:
                line = raw_line.strip()
                if not line or line.startswith("#") or line.startswith(";"):
                    continue
                if line.startswith("[") and line.endswith("]"):
                    in_settings = line[1:-1].strip().lower() == "settings"
                    continue
                if in_settings and "=" in line:
                    k, v = line.split("=", 1)
                    data[k.strip()] = v.strip()
    except Exception:
        pass
    return data


def _write_ini_settings(path, updates):
    existing = _read_ini_settings(path)
    existing.update({k: str(v) for k, v in updates.items() if v is not None})
    os.makedirs(os.path.dirname(path), exist_ok=True)
    lines = ["[Settings]"]
    for k, v in existing.items():
        lines.append(f"{k}={v}")
    tmp_path = path + ".tmp"
    with open(tmp_path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    os.replace(tmp_path, path)


def _write_gtkrc2(updates):
    existing_lines = []
    if os.path.exists(GTK2_RC):
        try:
            with open(GTK2_RC, "r", encoding="utf-8", errors="ignore") as f:
                existing_lines = f.read().splitlines()
        except Exception:
            existing_lines = []

    key_map = {}
    other_lines = []
    for line in existing_lines:
        stripped = line.strip()
        m = re.match(r"^([a-zA-Z0-9\-_]+)\s*=\s*(.+)$", stripped)
        if m:
            key_map[m.group(1)] = m.group(2)
        elif stripped:
            other_lines.append(line)

    for k, v in updates.items():
        if isinstance(v, bool):
            key_map[k] = "1" if v else "0"
        elif isinstance(v, int):
            key_map[k] = str(v)
        elif isinstance(v, str):
            if v.startswith("GTK_"):
                key_map[k] = v
            else:
                escaped = v.replace('"', '\\"')
                key_map[k] = f'"{escaped}"'

    out_lines = other_lines + [f"{k}={v}" for k, v in key_map.items()]
    tmp_path = GTK2_RC + ".tmp"
    with open(tmp_path, "w", encoding="utf-8") as f:
        f.write("\n".join(out_lines) + "\n")
    os.replace(tmp_path, GTK2_RC)


def _write_default_cursor_index(cursor_theme):
    os.makedirs(os.path.dirname(DEFAULT_ICON_THEME_INI), exist_ok=True)
    content = (
        "[Icon Theme]\n"
        "Name=Default\n"
        "Comment=Default Cursor Theme\n"
        f"Inherits={cursor_theme}\n"
    )
    tmp_path = DEFAULT_ICON_THEME_INI + ".tmp"
    with open(tmp_path, "w", encoding="utf-8") as f:
        f.write(content)
    os.replace(tmp_path, DEFAULT_ICON_THEME_INI)


def _read_hypr_vars():
    data = {}
    if not os.path.exists(HYPR_VARS_FILE):
        return data
    try:
        with open(HYPR_VARS_FILE, "r", encoding="utf-8") as f:
            for line in f:
                s = line.strip()
                if (
                    not s
                    or s.startswith("--")
                    or s.startswith("return")
                    or s in ("{", "}")
                ):
                    continue
                m = re.match(r"^([a-zA-Z0-9_]+)\s*=\s*(.+?)[,;]?$", s)
                if m:
                    k, v = m.group(1), m.group(2).strip()
                    if v == "true":
                        data[k] = True
                    elif v == "false":
                        data[k] = False
                    elif re.match(r"^-?\d+$", v):
                        data[k] = int(v)
                    elif re.match(r"^-?\d+\.\d+$", v):
                        data[k] = float(v)
                    elif (v.startswith('"') and v.endswith('"')) or (
                        v.startswith("'") and v.endswith("'")
                    ):
                        data[k] = v[1:-1]
                    else:
                        data[k] = v
    except Exception:
        pass
    return data


def _write_hypr_vars(updates):
    data = _read_hypr_vars()
    data.update(updates)
    os.makedirs(os.path.dirname(HYPR_VARS_FILE), exist_ok=True)
    lines = ["-- Generated by Asura Settings", "return {"]
    for k, v in sorted(data.items()):
        if isinstance(v, bool):
            v_str = "true" if v else "false"
        elif isinstance(v, (int, float)):
            v_str = str(v)
        else:
            escaped = str(v).replace('"', '\\"')
            v_str = f'"{escaped}"'
        lines.append(f"    {k} = {v_str},")
    lines.append("}\n")
    tmp_path = HYPR_VARS_FILE + ".tmp"
    with open(tmp_path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))
    os.replace(tmp_path, HYPR_VARS_FILE)


def parse_font_name(font_name):
    raw = str(font_name or "Roboto Flex 11").strip()
    m = re.match(r"^(.*?)\s+(\d+(?:\.\d+)?)$", raw)
    if m:
        family = m.group(1).strip() or "Roboto Flex"
        size = int(round(float(m.group(2))))
        return family, max(6, min(36, size))
    return raw or "Roboto Flex", 11


def get_status():
    gtk3 = _read_ini_settings(GTK3_INI)
    hypr_vars = _read_hypr_vars()

    gtk_theme = _run_gsettings_get("gtk-theme") or gtk3.get("gtk-theme-name", "adw-gtk3-dark")
    icon_theme = _run_gsettings_get("icon-theme") or gtk3.get("gtk-icon-theme-name", "Conflux")
    cursor_theme = (
        _run_gsettings_get("cursor-theme")
        or gtk3.get("gtk-cursor-theme-name")
        or str(hypr_vars.get("cursorTheme", "Bibata-Modern-Ice"))
    )
    raw_cursor_size = (
        _run_gsettings_get("cursor-size")
        or gtk3.get("gtk-cursor-theme-size")
        or str(hypr_vars.get("cursorSize", 24))
    )
    try:
        cursor_size = int(float(raw_cursor_size))
    except Exception:
        cursor_size = 24

    font_name = _run_gsettings_get("font-name") or gtk3.get("gtk-font-name", "Roboto Flex 11")
    font_family, font_size = parse_font_name(font_name)

    raw_scale = _run_gsettings_get("text-scaling-factor") or "1.0"
    try:
        text_scaling = round(float(raw_scale), 2)
    except Exception:
        text_scaling = 1.0

    hinting = _run_gsettings_get("font-hinting") or XFT_TO_HINTING.get(
        gtk3.get("gtk-xft-hintstyle", "hintslight"), "slight"
    )
    antialiasing = _run_gsettings_get("font-antialiasing")
    if not antialiasing:
        antialiasing = "grayscale" if gtk3.get("gtk-xft-antialias", "1") == "1" else "none"
    rgba_order = _run_gsettings_get("font-rgba-order") or gtk3.get("gtk-xft-rgba", "rgb")

    toolbar_style = _run_gsettings_get("toolbar-style") or GTK_TO_TOOLBAR_STYLE.get(
        gtk3.get("gtk-toolbar-style", "GTK_TOOLBAR_ICONS"), "icons"
    )
    toolbar_icon_size = _run_gsettings_get("toolbar-icons-size") or GTK_TO_TOOLBAR_SIZE.get(
        gtk3.get("gtk-toolbar-icon-size", "GTK_ICON_SIZE_LARGE_TOOLBAR"), "large"
    )
    button_images = gtk3.get("gtk-button-images", "0") in ("1", "true", "True")
    menu_images = gtk3.get("gtk-menu-images", "0") in ("1", "true", "True")

    return {
        "gtkTheme": gtk_theme,
        "iconTheme": icon_theme,
        "cursorTheme": cursor_theme,
        "cursorSize": cursor_size,
        "fontName": f"{font_family} {font_size}",
        "fontFamily": font_family,
        "fontSize": font_size,
        "textScalingFactor": text_scaling,
        "fontHinting": hinting,
        "fontAntialiasing": antialiasing,
        "fontRgbaOrder": rgba_order,
        "toolbarStyle": toolbar_style,
        "toolbarIconSize": toolbar_icon_size,
        "buttonImages": button_images,
        "menuImages": menu_images,
    }


# ---------------------------------------------------------------------------
# Pure-Python XCursor binary decoder -> cached RGBA PNG preview generator
# ---------------------------------------------------------------------------

def _encode_png_rgba(width, height, rgba_bytes):
    """Encode raw RGBA bytes into a valid PNG byte stream using stdlib only."""
    def chunk(tag, data):
        crc = binascii.crc32(tag + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

    raw_rows = bytearray()
    stride = width * 4
    for y in range(height):
        raw_rows.append(0)  # Filter type 0 (None)
        raw_rows.extend(rgba_bytes[y * stride : (y + 1) * stride])

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(raw_rows), level=6)
    return (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", ihdr)
        + chunk(b"IDAT", idat)
        + chunk(b"IEND", b"")
    )


def decode_xcursor_to_png(cursor_file, out_png_path, target_size=32):
    """Decode an XCursor binary file and write the image closest to target_size as PNG."""
    try:
        with open(cursor_file, "rb") as f:
            data = f.read()
    except OSError:
        return False

    if len(data) < 16 or data[:4] != b"Xcur":
        return False

    header_size, _version, ntoc = struct.unpack_from("<III", data, 4)
    if header_size < 16 or ntoc <= 0 or header_size + ntoc * 12 > len(data):
        return False

    XCURSOR_IMAGE_TYPE = 0xFFFD0002
    best_pos = None
    best_diff = 10**9

    for i in range(ntoc):
        off = header_size + i * 12
        ctype, subtype, pos = struct.unpack_from("<III", data, off)
        if ctype != XCURSOR_IMAGE_TYPE:
            continue
        diff = abs(subtype - target_size)
        if diff < best_diff:
            best_diff = diff
            best_pos = pos

    if best_pos is None or best_pos + 36 > len(data):
        return False

    img_hdr_size, img_type, _sub, _ver, width, height, _xhot, _yhot, _delay = struct.unpack_from(
        "<IIIIIIIII", data, best_pos
    )
    if img_type != XCURSOR_IMAGE_TYPE or width == 0 or height == 0 or width > 256 or height > 256:
        return False

    pixel_offset = best_pos + img_hdr_size
    pixel_count = width * height
    if pixel_offset + pixel_count * 4 > len(data):
        return False

    # XCursor pixels are little-endian ARGB32 (BGRA bytes) premultiplied by alpha
    rgba = bytearray(pixel_count * 4)
    for i in range(pixel_count):
        b, g, r, a = struct.unpack_from("<BBBB", data, pixel_offset + i * 4)
        if a > 0 and a < 255:
            r = min(255, (r * 255) // a)
            g = min(255, (g * 255) // a)
            b = min(255, (b * 255) // a)
        rgba[i * 4] = r
        rgba[i * 4 + 1] = g
        rgba[i * 4 + 2] = b
        rgba[i * 4 + 3] = a

    os.makedirs(os.path.dirname(out_png_path), exist_ok=True)
    tmp_path = out_png_path + ".tmp"
    with open(tmp_path, "wb") as f:
        f.write(_encode_png_rgba(width, height, rgba))
    os.replace(tmp_path, out_png_path)
    return True


def _build_cursor_previews(theme_name, theme_dir):
    cursors_dir = os.path.join(theme_dir, "cursors")
    if not os.path.isdir(cursors_dir):
        return []

    safe_theme = re.sub(r"[^a-zA-Z0-9_\-.]+", "_", theme_name)
    cache_subdir = os.path.join(CURSOR_PREVIEW_CACHE_DIR, safe_theme)
    previews = []

    for label, candidates in PREVIEW_CURSOR_CANDIDATES:
        src = None
        for cand in candidates:
            p = os.path.join(cursors_dir, cand)
            if os.path.isfile(p):
                src = p
                break
        if not src:
            continue

        out_png = os.path.join(cache_subdir, f"{label.lower()}.png")
        try:
            src_mtime = os.path.getmtime(src)
            if os.path.isfile(out_png) and os.path.getmtime(out_png) >= src_mtime:
                previews.append({"label": label, "path": out_png})
                continue
        except OSError:
            pass

        if decode_xcursor_to_png(src, out_png, target_size=32):
            previews.append({"label": label, "path": out_png})

    return previews


# ---------------------------------------------------------------------------
# GTK Theme CSS color extraction (for live App Style widget preview & swatches)
# ---------------------------------------------------------------------------

def _parse_gtk_css_colors(css_path):
    colors = {}
    if not os.path.isfile(css_path):
        return colors
    try:
        with open(css_path, "r", encoding="utf-8", errors="ignore") as f:
            text = f.read()
    except OSError:
        return colors

    for m in re.finditer(r"@define-color\s+([a-zA-Z0-9_\-]+)\s+([^;]+);", text):
        k = m.group(1).strip()
        v = m.group(2).strip()
        if v.startswith("#") and len(v) in (4, 7, 9):
            colors[k] = v
        elif v.startswith("rgb"):
            nums = re.findall(r"\d+", v)
            if len(nums) >= 3:
                r, g, b = [max(0, min(255, int(n))) for n in nums[:3]]
                colors[k] = f"#{r:02x}{g:02x}{b:02x}"
    return colors


def _extract_gtk_theme_palette(theme_dir, theme_name, is_dark):
    defaults = (
        {
            "bg": "#242424",
            "surface": "#303030",
            "headerBg": "#1e1e1e",
            "fg": "#ffffff",
            "accent": "#3584e4",
            "accentFg": "#ffffff",
            "border": "#424242",
        }
        if is_dark
        else {
            "bg": "#fafafa",
            "surface": "#ffffff",
            "headerBg": "#ebebeb",
            "fg": "#2e3436",
            "accent": "#3584e4",
            "accentFg": "#ffffff",
            "border": "#d4d4d4",
        }
    )

    candidates = [
        os.path.join(theme_dir, "gtk-3.0", "gtk-dark.css" if is_dark else "gtk.css"),
        os.path.join(theme_dir, "gtk-3.0", "gtk.css"),
        os.path.join(theme_dir, "gtk-4.0", "gtk-dark.css" if is_dark else "gtk.css"),
        os.path.join(theme_dir, "gtk-4.0", "gtk.css"),
    ]
    # Include user Matugen/Asura GTK overrides for adw-gtk3 themes so live preview matches reality
    if theme_name.lower().startswith("adw-gtk3"):
        user_css = os.path.join(HOME, ".config", "gtk-3.0", "gtk.css")
        if is_dark:
            candidates.insert(0, user_css)

    merged = {}
    for p in reversed(candidates):
        merged.update(_parse_gtk_css_colors(p))

    def pick(*keys, fallback):
        for k in keys:
            if k in merged:
                return merged[k]
        return fallback

    return {
        "bg": pick("window_bg_color", "theme_bg_color", "bg_color", fallback=defaults["bg"]),
        "surface": pick("view_bg_color", "card_bg_color", "theme_base_color", "base_color", fallback=defaults["surface"]),
        "headerBg": pick("headerbar_bg_color", "dialog_bg_color", "popover_bg_color", fallback=defaults["headerBg"]),
        "fg": pick("window_fg_color", "theme_fg_color", "view_fg_color", "fg_color", fallback=defaults["fg"]),
        "accent": pick("accent_bg_color", "accent_color", "theme_selected_bg_color", fallback=defaults["accent"]),
        "accentFg": pick("accent_fg_color", "theme_selected_fg_color", fallback=defaults["accentFg"]),
        "border": pick("borders", "headerbar_border_color", "unfocused_borders", fallback=defaults["border"]),
    }


def discover_gtk_themes():
    seen = {}
    for base in THEME_SEARCH_DIRS:
        if not os.path.isdir(base):
            continue
        try:
            entries = sorted(os.listdir(base))
        except OSError:
            continue
        for name in entries:
            full = os.path.join(base, name)
            if not os.path.isdir(full):
                continue
            has_gtk = (
                os.path.isdir(os.path.join(full, "gtk-3.0"))
                or os.path.isdir(os.path.join(full, "gtk-4.0"))
                or os.path.isfile(os.path.join(full, "index.theme"))
            )
            if not has_gtk:
                continue
            is_dark = "dark" in name.lower()
            seen[name] = {
                "name": name,
                "path": full,
                "isDark": is_dark,
                "hasGtk4": os.path.isdir(os.path.join(full, "gtk-4.0")),
                "palette": _extract_gtk_theme_palette(full, name, is_dark),
            }
    return sorted(seen.values(), key=lambda x: x["name"].lower())


# ---------------------------------------------------------------------------
# Rich Icon Theme discovery & 12-icon preview resolver (Directories + Inherits)
# ---------------------------------------------------------------------------

def _dir_priority_score(rel_dir):
    low = rel_dir.lower()
    score = 0
    if "@2x" in low or "symbolic" in low:
        score += 500
    if "scalable" in low:
        score += 10
    elif "64" in low:
        score += 20
    elif "48" in low:
        score += 30
    elif "32" in low:
        score += 40
    elif "96" in low or "128" in low:
        score += 50
    elif "24" in low or "22" in low:
        score += 80
    elif "16" in low:
        score += 120
    else:
        score += 60
    return score


def _collect_theme_icon_dirs(theme_dir, dirs_list):
    resolved = []
    for rel in dirs_list:
        rel_clean = rel.strip().strip("/")
        if not rel_clean:
            continue
        full = os.path.join(theme_dir, rel_clean)
        if os.path.isdir(full):
            resolved.append((_dir_priority_score(rel_clean), full))
    resolved.sort(key=lambda pair: pair[0])
    return [p for _, p in resolved]


def _resolve_rich_icon_previews(theme_name, raw_themes_by_name):
    """Resolve up to 12 labeled desktop icons following index.theme Directories + Inherits."""
    # Build ordered chain of search directories from this theme + its inherited fallbacks
    visited = set()
    queue = [theme_name]
    search_dirs = []

    while queue:
        curr = queue.pop(0)
        if not curr or curr in visited:
            continue
        visited.add(curr)
        meta = raw_themes_by_name.get(curr)
        if not meta:
            continue
        search_dirs.extend(meta["iconDirs"])
        for parent in meta.get("inherits", []):
            if parent and parent not in visited:
                queue.append(parent)

    if not search_dirs:
        return []

    previews = []
    for label, candidates in PREVIEW_ICON_CANDIDATES:
        found = None
        for d in search_dirs:
            for base in candidates:
                for ext in (".svg", ".png"):
                    cand = os.path.join(d, base + ext)
                    if os.path.isfile(cand):
                        found = cand
                        break
                if found:
                    break
            if found:
                break
        if found:
            previews.append({"label": label, "path": found})
    return previews


def discover_icon_and_cursor_themes():
    raw_icon_themes = {}
    visible_icon_names = []
    cursor_themes = {}

    for base in ICON_SEARCH_DIRS:
        if not os.path.isdir(base):
            continue
        try:
            entries = sorted(os.listdir(base))
        except OSError:
            continue
        for name in entries:
            if name == "default":
                continue
            full = os.path.join(base, name)
            if not os.path.isdir(full):
                continue

            if os.path.isdir(os.path.join(full, "cursors")):
                cursor_themes[name] = {
                    "name": name,
                    "path": full,
                    "previews": _build_cursor_previews(name, full),
                }

            index_file = os.path.join(full, "index.theme")
            if not os.path.isfile(index_file):
                continue
            cfg = configparser.ConfigParser(interpolation=None, strict=False)
            try:
                cfg.read(index_file, encoding="utf-8")
            except Exception:
                continue
            if "Icon Theme" not in cfg:
                continue
            sec = cfg["Icon Theme"]
            dirs_str = sec.get("Directories", "").strip()
            dirs_list = [d.strip() for d in dirs_str.split(",") if d.strip()]
            inherits_str = sec.get("Inherits", "").strip()
            inherits = [i.strip() for i in inherits_str.split(",") if i.strip()]
            icon_dirs = _collect_theme_icon_dirs(full, dirs_list)

            # Store even hicolor/Adwaita in raw lookup for Inherits fallback
            raw_icon_themes[name] = {
                "name": name,
                "displayName": sec.get("Name", name).strip() or name,
                "comment": sec.get("Comment", "").strip(),
                "path": full,
                "iconDirs": icon_dirs,
                "inherits": inherits,
            }

            is_hidden = sec.get("Hidden", "false").strip().lower() == "true"
            if name not in ("hicolor", "locolor") and not is_hidden and len(icon_dirs) > 0:
                if name not in visible_icon_names:
                    visible_icon_names.append(name)

    icon_themes = []
    for name in sorted(visible_icon_names, key=lambda s: s.lower()):
        meta = raw_icon_themes[name]
        previews = _resolve_rich_icon_previews(name, raw_icon_themes)
        icon_themes.append({
            "name": meta["name"],
            "displayName": meta["displayName"],
            "comment": meta["comment"],
            "path": meta["path"],
            "previews": previews,
        })

    return (
        icon_themes,
        sorted(cursor_themes.values(), key=lambda x: x["name"].lower()),
    )


def discover_fonts():
    if not shutil.which("fc-list"):
        return ["Google Sans", "Roboto Flex", "Inter", "Noto Sans", "JetBrains Mono"]
    try:
        res = subprocess.run(
            ["fc-list", ":scalable=true", "family"],
            capture_output=True,
            text=True,
            timeout=5,
        )
        if res.returncode == 0:
            families = set()
            for line in res.stdout.splitlines():
                for part in line.split(","):
                    fam = part.strip()
                    low = fam.lower()
                    if not fam or low.endswith(".pcf") or low.endswith(".bdf"):
                        continue
                    families.add(fam)
            if families:
                return sorted(families, key=lambda s: s.lower())
    except Exception:
        pass
    return ["Google Sans", "Roboto Flex", "Inter", "Noto Sans", "JetBrains Mono"]


def _update_ini_section_key(path, section_name, key_name, value):
    """Update a single key in an INI file section while preserving all other sections/lines."""
    lines = []
    if os.path.exists(path):
        try:
            with open(path, "r", encoding="utf-8", errors="ignore") as f:
                lines = f.read().splitlines()
        except OSError:
            lines = []

    target_header = f"[{section_name}]"
    out = []
    in_target = False
    section_found = False
    key_written = False

    for line in lines:
        stripped = line.strip()
        if stripped.startswith("[") and stripped.endswith("]"):
            if in_target and not key_written:
                out.append(f"{key_name}={value}")
                key_written = True
            in_target = (stripped == target_header)
            if in_target:
                section_found = True
            out.append(line)
            continue

        if in_target and "=" in stripped and not stripped.startswith(("#", ";")):
            k = stripped.split("=", 1)[0].strip()
            if k == key_name:
                out.append(f"{key_name}={value}")
                key_written = True
                continue
        out.append(line)

    if in_target and not key_written:
        out.append(f"{key_name}={value}")
        key_written = True
    elif not section_found:
        if out and out[-1].strip():
            out.append("")
        out.append(target_header)
        out.append(f"{key_name}={value}")

    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp_path = path + ".tmp"
    with open(tmp_path, "w", encoding="utf-8") as f:
        f.write("\n".join(out) + "\n")
    os.replace(tmp_path, path)


def _sync_qt_icon_theme(icon_theme):
    """Keep Qt6/Qt5/KDE icon theme configs synchronized with the selected icon theme."""
    if not icon_theme:
        return
    try:
        _update_ini_section_key(QT6CT_CONF, "Appearance", "icon_theme", icon_theme)
    except Exception:
        pass
    try:
        if os.path.exists(QT5CT_CONF) or os.path.isdir(os.path.dirname(QT5CT_CONF)):
            _update_ini_section_key(QT5CT_CONF, "Appearance", "icon_theme", icon_theme)
    except Exception:
        pass
    try:
        _update_ini_section_key(KDEGLOBALS_FILE, "Icons", "Theme", icon_theme)
    except Exception:
        pass


def resolve_icons(theme_name, icon_names):
    """Resolve a list of icon names to file paths using the given icon theme + Inherits chain."""
    if not isinstance(icon_names, list):
        return {"status": "error", "message": "icon_names must be a list"}

    requested = []
    for raw in icon_names:
        s = str(raw or "").strip()
        if s and s not in requested:
            requested.append(s)

    if not requested:
        return {"status": "ok", "theme": theme_name, "icons": {}}

    # Index raw icon themes across search dirs (including hicolor/Adwaita for Inherits)
    raw_themes = {}
    for base in ICON_SEARCH_DIRS:
        if not os.path.isdir(base):
            continue
        try:
            entries = os.listdir(base)
        except OSError:
            continue
        for name in entries:
            if name == "default":
                continue
            full = os.path.join(base, name)
            index_file = os.path.join(full, "index.theme")
            if not os.path.isfile(index_file):
                continue
            cfg = configparser.ConfigParser(interpolation=None, strict=False)
            try:
                cfg.read(index_file, encoding="utf-8")
            except Exception:
                continue
            if "Icon Theme" not in cfg:
                continue
            sec = cfg["Icon Theme"]
            dirs_list = [d.strip() for d in sec.get("Directories", "").split(",") if d.strip()]
            inherits = [i.strip() for i in sec.get("Inherits", "").split(",") if i.strip()]
            raw_themes[name] = {
                "iconDirs": _collect_theme_icon_dirs(full, dirs_list),
                "inherits": inherits,
            }

    # Build ordered chain of search directories from requested theme -> Inherits -> hicolor -> pixmaps
    visited = set()
    queue = [theme_name] if theme_name else []
    search_dirs = []
    while queue:
        curr = queue.pop(0)
        if not curr or curr in visited:
            continue
        visited.add(curr)
        meta = raw_themes.get(curr)
        if not meta:
            continue
        search_dirs.extend(meta["iconDirs"])
        for parent in meta.get("inherits", []):
            if parent and parent not in visited:
                queue.append(parent)

    if "hicolor" in raw_themes and "hicolor" not in visited:
        search_dirs.extend(raw_themes["hicolor"]["iconDirs"])
    if os.path.isdir("/usr/share/pixmaps"):
        search_dirs.append("/usr/share/pixmaps")

    # Single-pass scan: map icon stem -> best path (first directory wins; .svg preferred over .png)
    needed_lower = set()
    for name in requested:
        if not name.startswith("/") and not name.startswith("file://"):
            needed_lower.add(name.lower())

    stem_map = {}
    for d in search_dirs:
        if not needed_lower:
            break
        try:
            files = os.listdir(d)
        except OSError:
            continue
        # Sort so .svg is visited before .png/.xpm within the same directory
        for fname in sorted(files, key=lambda f: (0 if f.endswith(".svg") else (1 if f.endswith(".png") else 2), f)):
            dot = fname.rfind(".")
            if dot <= 0:
                continue
            ext = fname[dot:].lower()
            if ext not in (".svg", ".png", ".xpm"):
                continue
            stem = fname[:dot].lower()
            if stem in needed_lower and stem not in stem_map:
                stem_map[stem] = os.path.join(d, fname)
                needed_lower.discard(stem)

    resolved = {}
    for name in requested:
        if name.startswith("/") and os.path.isfile(name):
            resolved[name] = name
        else:
            hit = stem_map.get(name.lower())
            if hit:
                resolved[name] = hit

    return {"status": "ok", "theme": theme_name, "icons": resolved}


def get_catalog():
    gtk_themes = discover_gtk_themes()
    icon_themes, cursor_themes = discover_icon_and_cursor_themes()
    fonts = discover_fonts()
    return {
        "gtkThemes": gtk_themes,
        "iconThemes": icon_themes,
        "cursorThemes": cursor_themes,
        "fonts": fonts,
    }


def apply_settings(patch):
    if not isinstance(patch, dict):
        return {"status": "error", "message": "Invalid settings payload"}

    current = get_status()
    merged = dict(current)
    merged.update(patch)

    # Recompute fontName if fontFamily or fontSize changed
    if "fontFamily" in patch or "fontSize" in patch:
        fam = str(merged.get("fontFamily") or "Roboto Flex").strip()
        try:
            sz = max(6, min(36, int(round(float(merged.get("fontSize", 11))))))
        except Exception:
            sz = 11
        merged["fontFamily"] = fam
        merged["fontSize"] = sz
        merged["fontName"] = f"{fam} {sz}"
    elif "fontName" in patch:
        fam, sz = parse_font_name(patch["fontName"])
        merged["fontFamily"] = fam
        merged["fontSize"] = sz
        merged["fontName"] = f"{fam} {sz}"

    if "cursorSize" in patch:
        try:
            merged["cursorSize"] = max(12, min(64, int(round(float(patch["cursorSize"])))))
        except Exception:
            merged["cursorSize"] = 24

    if "textScalingFactor" in patch:
        try:
            merged["textScalingFactor"] = round(
                max(0.5, min(2.0, float(patch["textScalingFactor"]))), 2
            )
        except Exception:
            merged["textScalingFactor"] = 1.0

    # 1. Apply gsettings
    if "gtkTheme" in patch:
        _run_gsettings_set("gtk-theme", merged["gtkTheme"])
    if "iconTheme" in patch:
        _run_gsettings_set("icon-theme", merged["iconTheme"])
    if "cursorTheme" in patch:
        _run_gsettings_set("cursor-theme", merged["cursorTheme"])
    if "cursorSize" in patch:
        _run_gsettings_set("cursor-size", merged["cursorSize"])
    if "fontFamily" in patch or "fontSize" in patch or "fontName" in patch:
        _run_gsettings_set("font-name", merged["fontName"])
    if "textScalingFactor" in patch:
        _run_gsettings_set("text-scaling-factor", merged["textScalingFactor"])
    if "fontHinting" in patch:
        _run_gsettings_set("font-hinting", merged["fontHinting"])
    if "fontAntialiasing" in patch:
        _run_gsettings_set("font-antialiasing", merged["fontAntialiasing"])
    if "fontRgbaOrder" in patch:
        _run_gsettings_set("font-rgba-order", merged["fontRgbaOrder"])
    if "toolbarStyle" in patch:
        _run_gsettings_set("toolbar-style", merged["toolbarStyle"])
    if "toolbarIconSize" in patch:
        _run_gsettings_set("toolbar-icons-size", merged["toolbarIconSize"])

    # 2. Update GTK 3.0 & GTK 4.0 settings.ini + .gtkrc-2.0
    gtk3_updates = {}
    gtk4_updates = {}
    gtk2_updates = {}

    if "gtkTheme" in patch:
        gtk3_updates["gtk-theme-name"] = merged["gtkTheme"]
        gtk4_updates["gtk-theme-name"] = merged["gtkTheme"]
        gtk2_updates["gtk-theme-name"] = merged["gtkTheme"]
    if "iconTheme" in patch:
        gtk3_updates["gtk-icon-theme-name"] = merged["iconTheme"]
        gtk4_updates["gtk-icon-theme-name"] = merged["iconTheme"]
        gtk2_updates["gtk-icon-theme-name"] = merged["iconTheme"]
    if "cursorTheme" in patch:
        gtk3_updates["gtk-cursor-theme-name"] = merged["cursorTheme"]
        gtk4_updates["gtk-cursor-theme-name"] = merged["cursorTheme"]
        gtk2_updates["gtk-cursor-theme-name"] = merged["cursorTheme"]
    if "cursorSize" in patch:
        gtk3_updates["gtk-cursor-theme-size"] = merged["cursorSize"]
        gtk4_updates["gtk-cursor-theme-size"] = merged["cursorSize"]
        gtk2_updates["gtk-cursor-theme-size"] = merged["cursorSize"]
    if "fontFamily" in patch or "fontSize" in patch or "fontName" in patch:
        gtk3_updates["gtk-font-name"] = merged["fontName"]
        gtk4_updates["gtk-font-name"] = merged["fontName"]
        gtk2_updates["gtk-font-name"] = merged["fontName"]
    if "toolbarStyle" in patch:
        gtk_tb = TOOLBAR_STYLE_TO_GTK.get(merged["toolbarStyle"], "GTK_TOOLBAR_ICONS")
        gtk3_updates["gtk-toolbar-style"] = gtk_tb
        gtk2_updates["gtk-toolbar-style"] = gtk_tb
    if "toolbarIconSize" in patch:
        gtk_sz = TOOLBAR_SIZE_TO_GTK.get(merged["toolbarIconSize"], "GTK_ICON_SIZE_LARGE_TOOLBAR")
        gtk3_updates["gtk-toolbar-icon-size"] = gtk_sz
        gtk2_updates["gtk-toolbar-icon-size"] = gtk_sz
    if "buttonImages" in patch:
        val = "1" if merged["buttonImages"] else "0"
        gtk3_updates["gtk-button-images"] = val
        gtk2_updates["gtk-button-images"] = bool(merged["buttonImages"])
    if "menuImages" in patch:
        val = "1" if merged["menuImages"] else "0"
        gtk3_updates["gtk-menu-images"] = val
        gtk2_updates["gtk-menu-images"] = bool(merged["menuImages"])
    if "fontAntialiasing" in patch:
        aa = "0" if merged["fontAntialiasing"] == "none" else "1"
        gtk3_updates["gtk-xft-antialias"] = aa
    if "fontHinting" in patch:
        h = merged["fontHinting"]
        gtk3_updates["gtk-xft-hinting"] = "0" if h == "none" else "1"
        gtk3_updates["gtk-xft-hintstyle"] = HINTING_TO_XFT.get(h, "hintslight")
    if "fontRgbaOrder" in patch:
        gtk3_updates["gtk-xft-rgba"] = merged["fontRgbaOrder"]

    if gtk3_updates:
        _write_ini_settings(GTK3_INI, gtk3_updates)
    if gtk4_updates:
        _write_ini_settings(GTK4_INI, gtk4_updates)
    if gtk2_updates:
        _write_gtkrc2(gtk2_updates)

    # 2b. Synchronize Qt6 / Qt5 / KDE icon theme configs
    if "iconTheme" in patch:
        _sync_qt_icon_theme(merged["iconTheme"])

    # 3. Cursor live apply + Hyprland persistence
    if "cursorTheme" in patch or "cursorSize" in patch:
        _write_default_cursor_index(merged["cursorTheme"])
        _write_hypr_vars({
            "cursorTheme": merged["cursorTheme"],
            "cursorSize": merged["cursorSize"],
        })
        if shutil.which("hyprctl"):
            try:
                subprocess.run(
                    ["hyprctl", "setcursor", str(merged["cursorTheme"]), str(merged["cursorSize"])],
                    capture_output=True,
                    timeout=2,
                )
            except Exception:
                pass

    return {"status": "ok", "settings": merged}


def main():
    if len(sys.argv) < 2:
        print(json.dumps({"status": "error", "message": "Usage: gtk_theme_manager.py [status|list|apply <json>]"}))
        sys.exit(1)

    cmd = sys.argv[1]
    if cmd == "status":
        print(json.dumps({"status": "ok", "settings": get_status()}))
    elif cmd == "list":
        print(json.dumps({"status": "ok", "catalog": get_catalog()}))
    elif cmd == "apply":
        if len(sys.argv) < 3:
            print(json.dumps({"status": "error", "message": "Missing JSON payload"}))
            sys.exit(1)
        try:
            payload = json.loads(sys.argv[2])
        except Exception as e:
            print(json.dumps({"status": "error", "message": f"Invalid JSON: {e}"}))
            sys.exit(1)
        print(json.dumps(apply_settings(payload)))
    elif cmd == "resolve_icons":
        if len(sys.argv) < 4:
            print(json.dumps({"status": "error", "message": "Usage: gtk_theme_manager.py resolve_icons <theme> <json_names>"}))
            sys.exit(1)
        theme_arg = sys.argv[2]
        try:
            names_arg = json.loads(sys.argv[3])
        except Exception as e:
            print(json.dumps({"status": "error", "message": f"Invalid JSON: {e}"}))
            sys.exit(1)
        print(json.dumps(resolve_icons(theme_arg, names_arg)))
    else:
        print(json.dumps({"status": "error", "message": f"Unknown command: {cmd}"}))
        sys.exit(1)


if __name__ == "__main__":
    main()
