#!/usr/bin/env python3
import sys
import os
import re
import shutil
import subprocess
import json
import time
import tarfile
import tempfile
from datetime import datetime

ASURA_DIR = os.path.expanduser("~/.config/asura")
DATA_DIR = os.path.join(ASURA_DIR, "data")
PRESETS_DIR = os.path.join(DATA_DIR, "presets")
PRESETS_INDEX_FILE = os.path.join(PRESETS_DIR, "presets.json")
THEMES_DIR = os.path.join(DATA_DIR, "themes")
THEMES_INDEX_FILE = os.path.join(THEMES_DIR, "themes.json")

CONFIG_FILE = os.path.join(ASURA_DIR, "config.json")
COLORS_FILE = os.path.join(ASURA_DIR, "colors.json")
BAR_WIDGETS_FILE = os.path.join(ASURA_DIR, "bar_widgets.json")
HYPR_VARS_FILE = os.path.join(ASURA_DIR, "hypr-vars.lua")

_SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
WINDOW_MGR_SCRIPT = os.path.join(_SCRIPT_DIR, "window_manager.py")
DEFAULT_APPS_MGR_SCRIPT = os.path.join(_SCRIPT_DIR, "default_apps_manager.py")
MONITOR_MGR_SCRIPT = os.path.join(_SCRIPT_DIR, "monitor_manager.py")
KEYBOARD_MGR_SCRIPT = os.path.join(_SCRIPT_DIR, "keyboard_manager.py")
SHORTCUTS_MGR_SCRIPT = os.path.join(_SCRIPT_DIR, "shortcuts_manager.py")
BLUR_MGR_SCRIPT = os.path.join(_SCRIPT_DIR, "blur_manager.py")

# =============================================================================
# 1. THEME SCOPE (Appearance ONLY — strictly never modifies Display, Power,
#    Input, Apps, Notifications, or Shortcuts)
# =============================================================================
THEME_MODULE_KEYS = {
    "wallpaper": [
        "wallpaper", "wallpaperAnimation", "wallpaperAnimationDuration",
        "wallpaperFolder",
        # Glassmorphism, geometry & desktop widgets are part of Appearance
        "opacity", "generalOpacity", "generalRadius", "blurEnabled", "blurStrength",
        "desktopWidgets", "desktopWidgetsSnap"
    ],
    "colors": [
        "theme", "scheme", "isDarkMode", "colorsAutoGenerate", "primarySlot"
    ],
    "bar": [
        "barPosition", "barThickness", "barIconScale",
        "barMode", "widthS", "exclusiveMode", "autoHide", "barCapsuleRadius",
        "barFollowsGeneralOpacity", "barFollowsGeneralRadius",
        "barWidgetCapsuleFollowsBarRadius", "barWidgetCapsuleRadius",
        "barMeltEnabled", "barMeltRadius", "barMeltStyle",
        "barLiquidPhysicsEnabled", "barLiquidIntensity", "barOrganicOutlineEnabled",
        "motionSpeed", "reduceMotion",
        "barVisualizerEnabled", "barVisualizerType", "barVisualizerHeight",
        "barVisualizerOpacity", "barVisualizerBarsOrigin", "barVisualizerDensity",
        "barVisualizerGap", "barVisualizerSmoothing",
        "barEdgeSpacing", "barCapsulePadding", "barWidgetSpacing", "barCapsuleWidgetSpacing",
        "barWidgetHoverTextEnabled", "barHoverMenusEnabled",
        "clockFormat", "clock24h", "weekStartsOnMonday",
        "hardwareHidePercent", "hardwareShowAbsolute",
        "workspacesCount", "workspacesNumberStyle", "workspacesShowNumbers", "workspacesFollowBarRadius"
    ],
    "windows": [],
    "dock": [
        "dockEnabled", "dockPosition", "dockVisibilityMode", "dockMonitorMode",
        "dockShowLauncher", "dockLauncherPosition", "dockShowRunningUnpinned",
        "dockMagnification", "dockIconSize", "dockSpacing",
        "dockFollowsGeneralOpacity", "dockOpacity",
        "dockFollowsGeneralRadius", "dockRadius", "dockPinnedApps"
    ],
    "launcher": [
        "launcherPosition", "launcherMode", "launcherCommandsNoPrefix", "launcherCalculatorNoPrefix", "launcherWebSearchNoPrefix"
    ],
    "apptheming": [
        "appThemingEnabled", "disabledTemplates"
    ]
}

THEME_MODULE_LABELS = {
    "wallpaper": "Wallpaper",
    "colors": "Colors",
    "bar": "Bar",
    "dock": "Dock",
    "windows": "Windows",
    "launcher": "Launcher",
    "apptheming": "App Theming"
}

DEFAULT_THEME_MODULES = ["wallpaper", "colors", "bar", "dock", "windows", "launcher", "apptheming"]

# =============================================================================
# 2. PRESET SCOPE (Complete Asura System Snapshots / Profiles)
# =============================================================================
APPEARANCE_ALL_KEYS = []
for _k_list in THEME_MODULE_KEYS.values():
    for _k in _k_list:
        if _k not in APPEARANCE_ALL_KEYS:
            APPEARANCE_ALL_KEYS.append(_k)

PRESET_MODULE_KEYS = {
    "appearance": list(APPEARANCE_ALL_KEYS),
    "display": [
        "nightLightEnabled", "nightLightTemp",
        "nightLightScheduleEnabled", "nightLightStartHour", "nightLightStartMinute",
        "nightLightEndHour", "nightLightEndMinute"
    ],
    "power": [
        "ecoMode", "autoPowerSaverEnabled", "autoPowerSaverThreshold"
    ],
    "input": [
        "keyboardLayouts", "keyboardSwitchOption", "keyboardNumlockByDefault",
        "keyboardRepeatRate", "keyboardRepeatDelay", "mouseSensitivity",
        "mouseAccelProfile", "mouseNaturalScroll", "mouseLeftHanded",
        "mouseScrollFactor", "mouseFollowFocus", "touchpadNaturalScroll",
        "touchpadDisableWhileTyping", "touchpadTapToClick", "touchpadScrollFactor",
        "cursorNoWarps"
    ],
    "apps": [
        "defaultApps", "launcherHiddenApps"
    ],
    "notifications": [
        "notificationSound", "notificationTimeout", "notificationPosition",
        "notificationPrivacy", "alertsPopups", "soundEffects"
    ],
    "shortcuts": [
        "customKeybinds"
    ]
}

PRESET_MODULE_LABELS = {
    "appearance": "Appearance",
    "display": "Display",
    "power": "Power",
    "input": "Input",
    "apps": "Apps",
    "notifications": "Notifications",
    "shortcuts": "Shortcuts"
}

DEFAULT_PRESET_MODULES = ["appearance", "display", "power", "input", "apps", "notifications", "shortcuts"]

# Legacy tab name -> new canonical module name mapping (for backwards compatibility)
LEGACY_TO_THEME_MODULE = {
    "theme": "colors",
    "colors": "colors",
    "general": "wallpaper",
    "wallpaper": "wallpaper",
    "bar": "bar",
    "dock": "dock",
    "windows": "windows",
    "launcher": "launcher",
    "apptheming": "apptheming"
}

LEGACY_TO_PRESET_MODULE = {
    "appearance": "appearance",
    "theme": "appearance",
    "colors": "appearance",
    "general": "appearance",
    "wallpaper": "appearance",
    "bar": "appearance",
    "dock": "appearance",
    "windows": "appearance",
    "launcher": "appearance",
    "apptheming": "appearance",
    "display": "display",
    "monitors": "display",
    "power": "power",
    "input": "input",
    "keyboard": "input",
    "apps": "apps",
    "defaultapps": "apps",
    "notifications": "notifications",
    "shortcuts": "shortcuts"
}


DEFAULT_THEME_ID = "asura_default"
DEFAULT_PRESET_ID = "asura_default"
DEFAULT_ITEM_NAME = "Asura Default"


def is_builtin_id(item_id, scope: str = "presets") -> bool:
    if not item_id:
        return False
    expected = DEFAULT_THEME_ID if scope == "themes" else DEFAULT_PRESET_ID
    return str(item_id).strip() == expected


def get_default_wallpaper_path() -> str:
    bundled = os.path.normpath(os.path.join(_SCRIPT_DIR, "..", "Assets", "Wallpapers", "spacex-orbit.jpg"))
    if os.path.exists(bundled):
        return bundled
    user_wp = os.path.expanduser("~/Pictures/Wallpapers/spacex-orbit.jpg")
    if os.path.exists(user_wp):
        return user_wp
    return bundled


def build_default_appearance_config() -> dict:
    return {
        "wallpaper": get_default_wallpaper_path(),
        "wallpaperAnimation": "wave",
        "wallpaperAnimationDuration": 1,
        "wallpaperFolder": "/Pictures/Wallpapers",
        "opacity": 1,
        "generalOpacity": 0.85,
        "generalRadius": 20,
        "blurEnabled": True,
        "blurStrength": "3",
        "theme": "ocean",
        "scheme": "tonal-spot",
        "isDarkMode": True,
        "colorsAutoGenerate": True,
        "primarySlot": "base0D",
        "barPosition": "top",
        "barThickness": 36,
        "barIconScale": 1,
        "barMode": 1,
        "widthS": 0.85,
        "exclusiveMode": True,
        "autoHide": False,
        "barCapsuleRadius": 24,
        "barFollowsGeneralOpacity": True,
        "barFollowsGeneralRadius": True,
        "barWidgetCapsuleFollowsBarRadius": True,
        "barWidgetCapsuleRadius": 24,
        "barMeltEnabled": True,
        "barMeltRadius": 16,
        "barMeltStyle": "organic",
        "barLiquidPhysicsEnabled": True,
        "barLiquidIntensity": 0.06,
        "barOrganicOutlineEnabled": True,
        "motionSpeed": 1.0,
        "reduceMotion": False,
        "barVisualizerEnabled": False,
        "barVisualizerType": "bars",
        "barVisualizerHeight": 0.75,
        "barVisualizerOpacity": 0.45,
        "barVisualizerBarsOrigin": "bottom",
        "barVisualizerDensity": 10,
        "barVisualizerGap": 2,
        "barVisualizerSmoothing": 2,
        "barEdgeSpacing": 16,
        "barCapsulePadding": 6,
        "barWidgetSpacing": 8,
        "barCapsuleWidgetSpacing": 4,
        "barWidgetHoverTextEnabled": True,
        "barHoverMenusEnabled": False,
        "clockFormat": "time_calendar",
        "clock24h": False,
        "weekStartsOnMonday": False,
        "hardwareHidePercent": False,
        "hardwareShowAbsolute": False,
        "workspacesCount": 3,
        "workspacesNumberStyle": "roman",
        "workspacesShowNumbers": True,
        "workspacesFollowBarRadius": True,
        "dockEnabled": True,
        "dockPosition": "bottom",
        "dockVisibilityMode": "dodge",
        "dockMonitorMode": "primary",
        "dockShowLauncher": False,
        "dockLauncherPosition": "start",
        "dockShowRunningUnpinned": True,
        "dockMagnification": True,
        "dockIconSize": 44,
        "dockSpacing": 8,
        "dockFollowsGeneralOpacity": True,
        "dockOpacity": 0.9,
        "dockFollowsGeneralRadius": True,
        "dockRadius": 22,
        "dockPinnedApps": ["org.gnome.Nautilus", "kitty", "vivaldi-stable", "code"],
        "desktopWidgets": [],
        "desktopWidgetsSnap": True,
        "launcherPosition": "bottom",
        "launcherMode": "default",
        "launcherCommandsNoPrefix": False,
        "launcherCalculatorNoPrefix": False,
        "launcherWebSearchNoPrefix": False,
        "appThemingEnabled": True,
        "disabledTemplates": []
    }


def build_default_system_config() -> dict:
    cfg = build_default_appearance_config()
    cfg.update({
        "nightLightEnabled": False,
        "nightLightTemp": 3500,
        "nightLightScheduleEnabled": False,
        "nightLightStartHour": 19,
        "nightLightStartMinute": 0,
        "nightLightEndHour": 6,
        "nightLightEndMinute": 0,
        "ecoMode": False,
        "autoPowerSaverEnabled": False,
        "autoPowerSaverThreshold": 20,
        "defaultApps": {},
        "launcherHiddenApps": [],
        "notificationSound": "message.oga",
        "notificationTimeout": 4500,
        "notificationPosition": "top_right",
        "notificationPrivacy": False,
        "alertsPopups": True,
        "soundEffects": True,
        "customKeybinds": []
    })
    return cfg


DEFAULT_BAR_APPLETS = {
    "left": [
        {"id": "left-1", "type": "launcher", "category": "general_icons", "visible": True},
        {"id": "left-2", "type": "workspaces", "category": "general_icons", "visible": True, "hasBackground": False},
        {"id": "left-cpu", "type": "cpu", "category": "status_capsule", "visible": True},
        {"id": "left-ram", "type": "ram", "category": "status_capsule", "visible": True},
        {"id": "left-gpu", "type": "gpu", "category": "status_capsule", "visible": True},
        {"id": "left-3", "type": "tray", "category": "general_icons", "visible": True, "hasBackground": False}
    ],
    "center": [
        {"id": "center-1", "type": "player", "category": "general_icons", "visible": True, "hasBackground": False}
    ],
    "right": [
        {"id": "right-1", "type": "clock", "category": "general_icons", "visible": True, "hasBackground": False},
        {"id": "right-3", "type": "volume", "category": "status_capsule", "visible": True, "hasBackground": True},
        {"id": "right-bluetooth", "type": "bluetooth", "category": "status_capsule", "visible": True},
        {"id": "right-wifi", "type": "wifi", "category": "status_capsule", "visible": True},
        {"id": "right-6", "type": "battery", "category": "status_capsule", "visible": True, "hasBackground": True},
        {"id": "right-7", "type": "power", "category": "general_icons", "visible": True, "hasBackground": False}
    ]
}

DEFAULT_COLORS = {
    "primary": "#89B4FA",
    "secondary": "#94E2D5",
    "surface": "#1B1E26",
    "background": "#111318",
    "primarySlot": "base0D",
    "base0D": "#89B4FA"
}

DEFAULT_WINDOWS = {
    "windowGapsIn": 4,
    "windowGapsOut": 8,
    "singleWindowGapsOut": 8,
    "windowBorderSize": 2,
    "windowRounding": 15,
    "windowRoundingPower": 2,
    "activeOpacity": 1.0,
    "inactiveOpacity": 1.0
}


def ensure_builtin_default(scope: str = "presets"):
    ensure_dirs(scope)
    store_dir, index_file, data_filename = get_store_paths(scope)
    is_theme = (scope == "themes")
    default_id = DEFAULT_THEME_ID if is_theme else DEFAULT_PRESET_ID
    modules = list(DEFAULT_THEME_MODULES if is_theme else DEFAULT_PRESET_MODULES)
    labels_map = THEME_MODULE_LABELS if is_theme else PRESET_MODULE_LABELS

    item_folder = os.path.join(store_dir, default_id)
    data_path = os.path.join(item_folder, data_filename)
    os.makedirs(item_folder, exist_ok=True)

    wp_src = get_default_wallpaper_path()
    dest_wp_path = ""
    if wp_src and os.path.exists(wp_src):
        _, ext = os.path.splitext(wp_src)
        wp_ext = ext.lower() if ext else ".jpg"
        dest_wp_path = os.path.join(item_folder, f"wallpaper{wp_ext}")
        if not os.path.exists(dest_wp_path):
            try:
                shutil.copy2(wp_src, dest_wp_path)
            except Exception as e:
                sys.stderr.write(f"Failed to copy default wallpaper: {e}\n")
                dest_wp_path = ""

    default_cfg = build_default_appearance_config() if is_theme else build_default_system_config()
    now_iso = datetime.now().isoformat()

    manifest = {
        "id": default_id,
        "name": DEFAULT_ITEM_NAME,
        "scope": scope,
        "builtIn": True,
        "readOnly": True,
        "createdAt": now_iso,
        "updatedAt": now_iso,
        "modules": modules,
        "tabs": modules,
        "components": [labels_map.get(m, m.capitalize()) for m in modules],
        "wallpaperOriginalPath": default_cfg.get("wallpaper", ""),
        "wallpaperCopyPath": dest_wp_path,
        "primaryColor": DEFAULT_COLORS["primary"],
        "secondaryColor": DEFAULT_COLORS["secondary"],
        "surfaceColor": DEFAULT_COLORS["surface"],
        "backgroundColor": DEFAULT_COLORS["background"],
        "primarySlot": DEFAULT_COLORS["primarySlot"],
        "barPosition": default_cfg.get("barPosition", "top"),
        "barMode": default_cfg.get("barMode", 1),
        "activeCapsules": {"left": True, "center": True, "right": True},
        "theme": default_cfg.get("theme", "ocean"),
        "isDarkMode": True,
        "colorsAutoGenerate": True
    }

    builtin_revision = 5
    existing_payload = read_json_file(data_path, default=None) if os.path.exists(data_path) else None
    needs_payload_refresh = (
        not isinstance(existing_payload, dict)
        or int(existing_payload.get("builtinRevision") or 0) < builtin_revision
    )

    if needs_payload_refresh:
        if isinstance(existing_payload, dict) and isinstance(existing_payload.get("manifest"), dict):
            prev_created = existing_payload["manifest"].get("createdAt")
            if prev_created:
                manifest["createdAt"] = prev_created
        manifest["builtinRevision"] = builtin_revision
        full_payload = {
            "scope": scope,
            "builtIn": True,
            "builtinRevision": builtin_revision,
            "manifest": manifest,
            "modules": modules,
            "tabs": modules,
            "config": default_cfg,
            "colors": dict(DEFAULT_COLORS),
            "barWidgets": json.loads(json.dumps(DEFAULT_BAR_APPLETS)),
            "windows": dict(DEFAULT_WINDOWS),
            "monitors": [],
            "keyboard": {},
            "shortcuts": {}
        }
        write_json_file(data_path, full_payload)

    index_list = read_json_file(index_file, default=[])
    if not isinstance(index_list, list):
        index_list = []

    existing = next((p for p in index_list if isinstance(p, dict) and p.get("id") == default_id), None)
    if existing is None:
        manifest["builtinRevision"] = builtin_revision
        index_list.append(manifest)
        write_json_file(index_file, index_list)
    elif (
        not existing.get("builtIn")
        or not existing.get("readOnly")
        or int(existing.get("builtinRevision") or 0) < builtin_revision
    ):
        prev_created = existing.get("createdAt")
        existing.update(manifest)
        if prev_created:
            existing["createdAt"] = prev_created
        existing["builtIn"] = True
        existing["readOnly"] = True
        existing["builtinRevision"] = builtin_revision
        write_json_file(index_file, index_list)


def get_store_paths(scope: str):
    if scope == "themes":
        return THEMES_DIR, THEMES_INDEX_FILE, "theme.json"
    return PRESETS_DIR, PRESETS_INDEX_FILE, "preset.json"


def ensure_dirs(scope: str = "presets"):
    store_dir, _, _ = get_store_paths(scope)
    os.makedirs(store_dir, exist_ok=True)


def read_json_file(path, default=None):
    if default is None:
        default = {}
    if not os.path.exists(path):
        return default
    try:
        with open(path, "r", encoding="utf-8") as f:
            return json.load(f)
    except Exception:
        return default


def write_json_file(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=4, ensure_ascii=False)
    os.replace(tmp, path)


def check_zone_active(zone_list):
    if not zone_list or not isinstance(zone_list, list):
        return False
    return any(w.get("visible", True) for w in zone_list)


def normalize_modules(raw_modules, scope: str):
    if scope == "themes":
        mapping = LEGACY_TO_THEME_MODULE
        valid_order = DEFAULT_THEME_MODULES
    else:
        mapping = LEGACY_TO_PRESET_MODULE
        valid_order = DEFAULT_PRESET_MODULES

    if not raw_modules or not isinstance(raw_modules, list):
        return list(valid_order)

    seen = set()
    result = []
    for item in raw_modules:
        key = mapping.get(str(item).lower().strip())
        if key and key not in seen:
            seen.add(key)
            result.append(key)
    if not result:
        return list(valid_order)
    # Keep canonical display order
    return [m for m in valid_order if m in seen]


def get_window_settings():
    try:
        if os.path.exists(WINDOW_MGR_SCRIPT):
            res = subprocess.run(["python3", WINDOW_MGR_SCRIPT, "get"], capture_output=True, text=True, timeout=3)
            if res.returncode == 0 and res.stdout.strip():
                return json.loads(res.stdout)
    except Exception:
        pass
    return {}


def get_monitor_settings():
    try:
        if os.path.exists(MONITOR_MGR_SCRIPT):
            res = subprocess.run(["python3", MONITOR_MGR_SCRIPT, "get"], capture_output=True, text=True, timeout=3)
            if res.returncode == 0 and res.stdout.strip():
                return json.loads(res.stdout)
    except Exception as e:
        sys.stderr.write(f"Failed to get monitor settings: {e}\n")
    return []


def get_keyboard_settings():
    try:
        if os.path.exists(KEYBOARD_MGR_SCRIPT):
            res = subprocess.run(["python3", KEYBOARD_MGR_SCRIPT, "get"], capture_output=True, text=True, timeout=3)
            if res.returncode == 0 and res.stdout.strip():
                data = json.loads(res.stdout)
                if isinstance(data, dict):
                    data.pop("allAvailableLayouts", None)
                return data
    except Exception as e:
        sys.stderr.write(f"Failed to get keyboard settings: {e}\n")
    return {}


def get_shortcuts_settings():
    try:
        if os.path.exists(SHORTCUTS_MGR_SCRIPT):
            res = subprocess.run(["python3", SHORTCUTS_MGR_SCRIPT, "get_preset"], capture_output=True, text=True, timeout=3)
            if res.returncode == 0 and res.stdout.strip():
                return json.loads(res.stdout)
    except Exception as e:
        sys.stderr.write(f"Failed to get shortcuts settings: {e}\n")
    return {}


def list_items(scope: str = "presets"):
    ensure_dirs(scope)
    ensure_builtin_default(scope)
    store_dir, index_file, data_filename = get_store_paths(scope)
    index_data = read_json_file(index_file, default=[])
    if not isinstance(index_data, list):
        index_data = []

    labels = THEME_MODULE_LABELS if scope == "themes" else PRESET_MODULE_LABELS
    valid_items = []
    needs_save = False

    for p in index_data:
        if not isinstance(p, dict):
            needs_save = True
            continue
        p_id = p.get("id")
        if not p_id:
            needs_save = True
            continue
        p_dir = os.path.join(store_dir, p_id)
        if not os.path.exists(p_dir):
            needs_save = True
            continue

        # Repair wallpaperCopyPath if moved or missing extension
        wp_path = p.get("wallpaperCopyPath")
        if wp_path and not os.path.exists(wp_path):
            p["wallpaperCopyPath"] = ""
            for f in os.listdir(p_dir):
                if f.startswith("wallpaper."):
                    p["wallpaperCopyPath"] = os.path.join(p_dir, f)
                    needs_save = True
                    break

        raw_mods = p.get("modules") or p.get("tabs")
        norm_mods = normalize_modules(raw_mods, scope)
        if p.get("modules") != norm_mods:
            p["modules"] = norm_mods
            p["tabs"] = norm_mods
            p["components"] = [labels.get(m, m.capitalize()) for m in norm_mods]
            needs_save = True

        p["scope"] = scope

        # Ensure preview metadata fields exist
        if "primarySlot" not in p or "barPosition" not in p or "barMode" not in p or "activeCapsules" not in p:
            data_path = os.path.join(p_dir, data_filename)
            if not os.path.exists(data_path):
                alt_path = os.path.join(p_dir, "preset.json")
                if os.path.exists(alt_path):
                    data_path = alt_path
            p_full = read_json_file(data_path, default={})
            cfg = p_full.get("config", {})
            bw = p_full.get("barApplets") or p_full.get("barWidgets") or {}
            p.setdefault("primarySlot", p_full.get("colors", {}).get("primarySlot") or cfg.get("primarySlot") or "base0D")
            p.setdefault("barPosition", cfg.get("barPosition") or "top")
            p.setdefault("barMode", cfg.get("barMode", 1) if "barMode" in cfg else 1)
            p.setdefault("activeCapsules", {
                "left": check_zone_active(bw.get("left")) if "left" in bw else True,
                "center": check_zone_active(bw.get("center")) if "center" in bw else True,
                "right": check_zone_active(bw.get("right")) if "right" in bw else True
            })
            needs_save = True

        valid_items.append(p)

    if needs_save or len(valid_items) != len(index_data):
        write_json_file(index_file, valid_items)

    return valid_items


def save_item(name, item_id=None, selected_modules=None, scope: str = "presets"):
    ensure_dirs(scope)
    store_dir, index_file, data_filename = get_store_paths(scope)
    is_theme = (scope == "themes")

    if not name or not str(name).strip():
        prefix = "Theme " if is_theme else "Preset "
        name = prefix + datetime.now().strftime("%Y-%m-%d %H:%M")
    name = str(name).strip()

    if is_builtin_id(item_id, scope):
        return {"status": "error", "scope": scope, "message": "Cannot overwrite the built-in Asura Default item. Save as a new copy instead."}

    if not item_id:
        slug = re.sub(r'[^a-zA-Z0-9_\-]+', '_', name.lower()).strip('_')
        if not slug:
            slug = "theme" if is_theme else "preset"
        base_id = f"{slug}_{int(time.time())}"
        item_id = base_id
        suffix = 2
        while os.path.exists(os.path.join(store_dir, item_id)):
            item_id = f"{base_id}_{suffix}"
            suffix += 1

    item_folder = os.path.join(store_dir, item_id)
    os.makedirs(item_folder, exist_ok=True)

    modules = normalize_modules(selected_modules, scope)
    module_key_map = THEME_MODULE_KEYS if is_theme else PRESET_MODULE_KEYS
    labels_map = THEME_MODULE_LABELS if is_theme else PRESET_MODULE_LABELS

    include_wallpaper = ("wallpaper" in modules) if is_theme else ("appearance" in modules)
    include_colors = ("colors" in modules) if is_theme else ("appearance" in modules)
    include_bar = ("bar" in modules) if is_theme else ("appearance" in modules)
    include_windows = ("windows" in modules) if is_theme else ("appearance" in modules)
    include_display = (not is_theme) and ("display" in modules)
    include_input = (not is_theme) and ("input" in modules)
    include_shortcuts = (not is_theme) and ("shortcuts" in modules)

    # 1. Read Current Configuration Snapshots
    config_data = read_json_file(CONFIG_FILE, default={})
    colors_data = read_json_file(COLORS_FILE, default={}) if include_colors else {}
    bar_widgets_data = read_json_file(BAR_WIDGETS_FILE, default={}) if include_bar else {}
    window_data = get_window_settings() if include_windows else {}
    monitors_data = get_monitor_settings() if include_display else []
    keyboard_data = get_keyboard_settings() if include_input else {}
    shortcuts_data = get_shortcuts_settings() if include_shortcuts else {}

    # Primary accent color slot (always inspect colors.json for card preview swatches)
    preview_colors = read_json_file(COLORS_FILE, default={})
    primary_slot = preview_colors.get("primarySlot") or config_data.get("primarySlot", "base0D")
    if include_colors:
        colors_data["primarySlot"] = primary_slot

    # 2. Capture and Copy Wallpaper for preview/restore
    raw_wp = config_data.get("wallpaper", "")
    if raw_wp:
        raw_wp = re.sub(r'^file://', '', str(raw_wp)).strip()
    expanded_wp = os.path.expanduser(raw_wp) if raw_wp else ""
    dest_wp_path = ""

    if expanded_wp and os.path.exists(expanded_wp):
        _, ext = os.path.splitext(expanded_wp)
        wallpaper_ext = ext.lower() if ext else ".jpg"
        dest_wp_path = os.path.join(item_folder, f"wallpaper{wallpaper_ext}")
        try:
            # Remove stale wallpaper.* with different extension
            for existing in os.listdir(item_folder):
                if existing.startswith("wallpaper.") and existing != os.path.basename(dest_wp_path):
                    try:
                        os.remove(os.path.join(item_folder, existing))
                    except Exception:
                        pass
            if os.path.abspath(expanded_wp) != os.path.abspath(dest_wp_path):
                shutil.copy2(expanded_wp, dest_wp_path)
        except Exception as e:
            sys.stderr.write(f"Failed to copy wallpaper: {e}\n")

    # 3. Colors summary for preview cards
    if primary_slot in preview_colors and preview_colors[primary_slot]:
        primary_col = preview_colors[primary_slot]
        if include_colors:
            colors_data["primary"] = primary_col
    else:
        primary_col = preview_colors.get("primary", "#e0b0ff")
    secondary_col = preview_colors.get("secondary", "#b0c4de")
    surface_col = preview_colors.get("surface", "#1e1e2e")
    bg_col = preview_colors.get("base00", preview_colors.get("background", "#181825"))

    now_iso = datetime.now().isoformat()
    existing_created_at = now_iso
    index_list = read_json_file(index_file, default=[])
    if not isinstance(index_list, list):
        index_list = []

    for item in index_list:
        if item.get("id") == item_id and item.get("createdAt"):
            existing_created_at = item.get("createdAt")
            break

    # 4. Strictly filter config keys for the selected scope & modules
    default_cfg = build_default_appearance_config() if is_theme else build_default_system_config()
    filtered_config = {}
    for mod in modules:
        for k in module_key_map.get(mod, []):
            if k in config_data:
                filtered_config[k] = config_data[k]
            elif k in default_cfg:
                filtered_config[k] = default_cfg[k]
    if include_colors:
        filtered_config["primarySlot"] = primary_slot
    if not include_wallpaper:
        filtered_config.pop("wallpaper", None)

    components = [labels_map.get(m, m.capitalize()) for m in modules]

    bw_preview = read_json_file(BAR_WIDGETS_FILE, default={})
    manifest = {
        "id": item_id,
        "scope": scope,
        "name": name,
        "createdAt": existing_created_at,
        "updatedAt": now_iso,
        "wallpaperCopyPath": dest_wp_path,
        "originalWallpaper": raw_wp if include_wallpaper else "",
        "theme": config_data.get("theme", "ocean"),
        "colorsAutoGenerate": config_data.get("colorsAutoGenerate", True),
        "scheme": config_data.get("scheme", "tonal-spot"),
        "isDarkMode": config_data.get("isDarkMode", True),
        "primarySlot": primary_slot,
        "primaryColor": primary_col,
        "secondaryColor": secondary_col,
        "surfaceColor": surface_col,
        "backgroundColor": bg_col,
        "barPosition": config_data.get("barPosition") or "top",
        "barMode": config_data.get("barMode", 1) if "barMode" in config_data else 1,
        "activeCapsules": {
            "left": check_zone_active(bw_preview.get("left")) if "left" in bw_preview else True,
            "center": check_zone_active(bw_preview.get("center")) if "center" in bw_preview else True,
            "right": check_zone_active(bw_preview.get("right")) if "right" in bw_preview else True
        },
        "modules": modules,
        "tabs": modules,
        "components": components
    }

    full_payload = {
        "scope": scope,
        "manifest": manifest,
        "modules": modules,
        "tabs": modules,
        "config": filtered_config,
        "colors": colors_data if include_colors else {},
        "barWidgets": bar_widgets_data if include_bar else {},
        "windows": window_data if include_windows else {},
        "monitors": monitors_data if include_display else [],
        "keyboard": keyboard_data if include_input else {},
        "shortcuts": shortcuts_data if include_shortcuts else {}
    }

    write_json_file(os.path.join(item_folder, data_filename), full_payload)

    updated_index = [p for p in index_list if p.get("id") != item_id]
    updated_index.insert(0, manifest)
    write_json_file(index_file, updated_index)

    return {"status": "ok", "scope": scope, "preset": manifest, "item": manifest}


def apply_item(item_id, selected_modules=None, scope: str = "presets"):
    ensure_dirs(scope)
    if is_builtin_id(item_id, scope):
        ensure_builtin_default(scope)
    store_dir, _, data_filename = get_store_paths(scope)
    is_theme = (scope == "themes")

    item_folder = os.path.join(store_dir, item_id)
    data_path = os.path.join(item_folder, data_filename)
    if not os.path.exists(data_path):
        alt_path = os.path.join(item_folder, "preset.json")
        if os.path.exists(alt_path):
            data_path = alt_path

    if not os.path.exists(data_path):
        return {"status": "error", "scope": scope, "message": f"Item '{item_id}' not found"}

    full_data = read_json_file(data_path)
    manifest = full_data.get("manifest", {})
    saved_cfg = full_data.get("config", {})
    saved_colors = full_data.get("colors", {})
    saved_widgets = full_data.get("barApplets") or full_data.get("barWidgets") or {}
    saved_windows = full_data.get("windows", {})
    saved_monitors = full_data.get("monitors", [])
    saved_keyboard = full_data.get("keyboard", {})
    saved_shortcuts = full_data.get("shortcuts", {})

    saved_raw_mods = full_data.get("modules") or full_data.get("tabs") or manifest.get("modules") or manifest.get("tabs")
    saved_modules = normalize_modules(saved_raw_mods, scope)

    # Allow selective module restoration (intersect with modules present in the saved snapshot)
    if selected_modules and isinstance(selected_modules, list) and len(selected_modules) > 0:
        requested = normalize_modules(selected_modules, scope)
        active_modules = [m for m in requested if m in saved_modules]
    else:
        active_modules = list(saved_modules)

    if not active_modules:
        return {"status": "error", "scope": scope, "message": "No matching modules selected to restore"}

    module_key_map = THEME_MODULE_KEYS if is_theme else PRESET_MODULE_KEYS

    apply_wallpaper = ("wallpaper" in active_modules) if is_theme else ("appearance" in active_modules)
    apply_colors = ("colors" in active_modules) if is_theme else ("appearance" in active_modules)
    apply_bar = ("bar" in active_modules) if is_theme else ("appearance" in active_modules)
    apply_windows = ("windows" in active_modules) if is_theme else ("appearance" in active_modules)
    apply_display = (not is_theme) and ("display" in active_modules)
    apply_input = (not is_theme) and ("input" in active_modules)
    apply_apps = (not is_theme) and ("apps" in active_modules)
    apply_shortcuts = (not is_theme) and ("shortcuts" in active_modules)

    # Locate archived wallpaper if needed
    wp_copy = None
    if apply_wallpaper:
        cand = manifest.get("wallpaperCopyPath")
        if cand and os.path.exists(cand) and os.path.getsize(cand) > 0:
            wp_copy = cand
        if not wp_copy and os.path.isdir(item_folder):
            for f in os.listdir(item_folder):
                if f.startswith("wallpaper."):
                    c_path = os.path.join(item_folder, f)
                    if os.path.exists(c_path) and os.path.getsize(c_path) > 0:
                        wp_copy = c_path
                        break
        if not wp_copy:
            orig_wp = manifest.get("originalWallpaper") or manifest.get("wallpaper") or saved_cfg.get("wallpaper")
            if orig_wp:
                orig_wp = os.path.expanduser(re.sub(r'^file://', '', str(orig_wp)).strip())
                if os.path.exists(orig_wp) and os.path.getsize(orig_wp) > 0:
                    wp_copy = orig_wp

    # 1. Restore colors.json
    primary_slot = None
    if apply_colors:
        primary_slot = (
            saved_colors.get("primarySlot")
            or manifest.get("primarySlot")
            or saved_cfg.get("primarySlot")
            or "base0D"
        )
        if saved_colors:
            colors_copy = dict(saved_colors)
            colors_copy["primarySlot"] = primary_slot
            if primary_slot in colors_copy and colors_copy[primary_slot]:
                colors_copy["primary"] = colors_copy[primary_slot]
            write_json_file(COLORS_FILE, colors_copy)

    # 2. Restore bar_widgets.json
    if apply_bar and saved_widgets:
        write_json_file(BAR_WIDGETS_FILE, saved_widgets)

    # 3. Restore ONLY config.json keys belonging to active_modules in this scope
    current_cfg = read_json_file(CONFIG_FILE, default={})
    for mod in active_modules:
        for k in module_key_map.get(mod, []):
            if k in saved_cfg:
                current_cfg[k] = saved_cfg[k]

    # Backward-compatible normalization when applying older themes/presets
    apply_launcher = ("launcher" in active_modules) if is_theme else ("appearance" in active_modules)
    if apply_launcher:
        raw_pos = str(saved_cfg.get("launcherPosition", current_cfg.get("launcherPosition", "bottom")) or "").strip().lower()
        has_saved_mode = "launcherMode" in saved_cfg and str(saved_cfg.get("launcherMode") or "").strip() != ""
        if raw_pos in ("zen", "zen mode"):
            current_cfg["launcherPosition"] = "center"
            if not has_saved_mode:
                current_cfg["launcherMode"] = "zen"
        elif raw_pos in ("", "default", "bar"):
            current_cfg["launcherPosition"] = "bottom"
            if not has_saved_mode:
                current_cfg["launcherMode"] = "default"
        elif raw_pos == "centralizado":
            current_cfg["launcherPosition"] = "center"
            if not has_saved_mode:
                current_cfg["launcherMode"] = "default"
        elif raw_pos in ("bottom", "top", "left", "right", "center"):
            current_cfg["launcherPosition"] = raw_pos
            if not has_saved_mode:
                current_cfg["launcherMode"] = "default"
        else:
            current_cfg["launcherPosition"] = "bottom"
            if not has_saved_mode:
                current_cfg["launcherMode"] = "default"

        raw_mode = str(current_cfg.get("launcherMode", "default") or "").strip().lower()
        current_cfg["launcherMode"] = "zen" if raw_mode in ("zen", "zen mode") else "default"

    if apply_colors:
        if primary_slot:
            current_cfg["primarySlot"] = primary_slot
        for k in ["theme", "scheme", "isDarkMode", "colorsAutoGenerate"]:
            if k in saved_cfg:
                current_cfg[k] = saved_cfg[k]
            elif k in manifest:
                current_cfg[k] = manifest[k]

    if apply_wallpaper and wp_copy:
        current_cfg["wallpaper"] = wp_copy

    write_json_file(CONFIG_FILE, current_cfg)

    # 4. Apply Blur settings if wallpaper/appearance module was applied
    if apply_wallpaper and os.path.exists(BLUR_MGR_SCRIPT):
        if "blurEnabled" in current_cfg or "blurStrength" in current_cfg:
            b_en = "true" if current_cfg.get("blurEnabled", True) else "false"
            b_st = str(current_cfg.get("blurStrength", "3"))
            try:
                subprocess.run(["python3", BLUR_MGR_SCRIPT, "apply", b_en, b_st], capture_output=True, timeout=3)
            except Exception as e:
                sys.stderr.write(f"Failed to apply blur settings: {e}\n")

    # 5. Apply Window settings
    if apply_windows and saved_windows and os.path.exists(WINDOW_MGR_SCRIPT):
        try:
            subprocess.run(["python3", WINDOW_MGR_SCRIPT, "apply", json.dumps(saved_windows)], capture_output=True, timeout=3)
        except Exception as e:
            sys.stderr.write(f"Failed to apply window settings: {e}\n")

    # 6. Apply Wallpaper via awww/swww/hyprpaper
    if apply_wallpaper and wp_copy:
        anim = current_cfg.get("wallpaperAnimation", "wave")
        duration = current_cfg.get("wallpaperAnimationDuration", 1)
        wp_bin = shutil.which("awww") or shutil.which("swww") or "awww"
        try:
            subprocess.run([wp_bin, "img", wp_copy, "--transition-type", str(anim), "--transition-duration", str(duration)], capture_output=True, timeout=4)
        except Exception:
            try:
                subprocess.run(["hyprctl", "hyprpaper", "wallpaper", f",{wp_copy}"], capture_output=True, timeout=2)
            except Exception:
                pass

    # --- Full Preset System Modules (NEVER executed in 'themes' scope) ---
    if apply_apps and "defaultApps" in saved_cfg and os.path.exists(DEFAULT_APPS_MGR_SCRIPT):
        try:
            subprocess.run(["python3", DEFAULT_APPS_MGR_SCRIPT, "apply", json.dumps(saved_cfg["defaultApps"])], capture_output=True, timeout=3)
        except Exception as e:
            sys.stderr.write(f"Failed to apply default apps: {e}\n")

    if apply_display and saved_monitors and os.path.exists(MONITOR_MGR_SCRIPT):
        try:
            subprocess.run(["python3", MONITOR_MGR_SCRIPT, "apply_all", json.dumps(saved_monitors)], capture_output=True, timeout=4)
        except Exception as e:
            sys.stderr.write(f"Failed to apply monitor settings: {e}\n")

    if apply_input and saved_keyboard and os.path.exists(KEYBOARD_MGR_SCRIPT):
        try:
            subprocess.run(["python3", KEYBOARD_MGR_SCRIPT, "apply", json.dumps(saved_keyboard)], capture_output=True, timeout=3)
        except Exception as e:
            sys.stderr.write(f"Failed to apply keyboard settings: {e}\n")

    if apply_shortcuts and os.path.exists(SHORTCUTS_MGR_SCRIPT):
        try:
            payload = saved_shortcuts if isinstance(saved_shortcuts, dict) and saved_shortcuts else {
                "vars": {},
                "custom": saved_cfg.get("customKeybinds", [])
            }
            subprocess.run(["python3", SHORTCUTS_MGR_SCRIPT, "apply_preset", json.dumps(payload)], capture_output=True, timeout=4)
        except Exception as e:
            sys.stderr.write(f"Failed to apply shortcuts settings: {e}\n")

    return {
        "status": "ok",
        "scope": scope,
        "appliedId": item_id,
        "name": manifest.get("name", ""),
        "appliedModules": active_modules,
        "primarySlot": primary_slot if apply_colors else None
    }


def delete_item(item_id, scope: str = "presets"):
    ensure_dirs(scope)
    if is_builtin_id(item_id, scope):
        return {"status": "error", "scope": scope, "message": "Cannot delete the built-in Asura Default item"}
    store_dir, index_file, _ = get_store_paths(scope)
    item_folder = os.path.join(store_dir, item_id)
    if os.path.exists(item_folder):
        try:
            shutil.rmtree(item_folder)
        except Exception as e:
            sys.stderr.write(f"Failed to remove item folder: {e}\n")

    index_list = read_json_file(index_file, default=[])
    if isinstance(index_list, list):
        updated = [p for p in index_list if p.get("id") != item_id]
        write_json_file(index_file, updated)

    return {"status": "ok", "scope": scope, "deletedId": item_id}


def export_item(item_id, dest_path, scope: str = "presets"):
    ensure_dirs(scope)
    if is_builtin_id(item_id, scope):
        ensure_builtin_default(scope)
    store_dir, _, data_filename = get_store_paths(scope)
    item_folder = os.path.join(store_dir, item_id)
    data_path = os.path.join(item_folder, data_filename)
    if not os.path.exists(data_path):
        alt_path = os.path.join(item_folder, "preset.json")
        if os.path.exists(alt_path):
            data_path = alt_path

    if not os.path.exists(data_path):
        return {"status": "error", "scope": scope, "message": f"Item '{item_id}' not found"}

    if not dest_path or not str(dest_path).strip():
        return {"status": "error", "scope": scope, "message": "Destination path required"}

    dest_path = os.path.expanduser(str(dest_path).strip())
    if not dest_path.endswith(".tar.gz") and not dest_path.endswith(".asura-preset") and not dest_path.endswith(".json"):
        dest_path += ".tar.gz"

    os.makedirs(os.path.dirname(os.path.abspath(dest_path)), exist_ok=True)
    try:
        if dest_path.endswith(".json"):
            shutil.copy2(data_path, dest_path)
        else:
            with tarfile.open(dest_path, "w:gz") as tar:
                for fname in os.listdir(item_folder):
                    full_p = os.path.join(item_folder, fname)
                    if os.path.isfile(full_p):
                        tar.add(full_p, arcname=fname)
        return {"status": "ok", "scope": scope, "exportedId": item_id, "path": dest_path}
    except Exception as e:
        return {"status": "error", "scope": scope, "message": f"Export failed: {e}"}


def import_item(src_path, scope: str = "presets"):
    ensure_dirs(scope)
    store_dir, index_file, data_filename = get_store_paths(scope)

    if not src_path or not os.path.exists(os.path.expanduser(str(src_path).strip())):
        return {"status": "error", "scope": scope, "message": "Source file not found"}

    src_path = os.path.expanduser(str(src_path).strip())
    tmp_dir = tempfile.mkdtemp(prefix="asura_import_")
    try:
        if src_path.endswith(".json"):
            payload = read_json_file(src_path, default={})
            if not payload or not isinstance(payload, dict):
                return {"status": "error", "scope": scope, "message": "Invalid JSON snapshot"}
            extracted_wp = ""
        else:
            with tarfile.open(src_path, "r:*") as tar:
                for member in tar.getmembers():
                    if not member.isfile():
                        continue
                    base = os.path.basename(member.name)
                    if not base or base.startswith("."):
                        continue
                    f_obj = tar.extractfile(member)
                    if f_obj is not None:
                        with open(os.path.join(tmp_dir, base), "wb") as out_f:
                            shutil.copyfileobj(f_obj, out_f)
            json_candidates = [
                os.path.join(tmp_dir, data_filename),
                os.path.join(tmp_dir, "preset.json"),
                os.path.join(tmp_dir, "theme.json")
            ]
            json_path = next((p for p in json_candidates if os.path.exists(p)), "")
            if not json_path:
                return {"status": "error", "scope": scope, "message": "Archive does not contain a valid snapshot"}
            payload = read_json_file(json_path, default={})
            extracted_wp = ""
            for fname in os.listdir(tmp_dir):
                if fname.startswith("wallpaper."):
                    extracted_wp = os.path.join(tmp_dir, fname)
                    break

        manifest = dict(payload.get("manifest", {}))
        name = str(manifest.get("name") or os.path.splitext(os.path.basename(src_path))[0]).strip()
        slug = re.sub(r'[^a-zA-Z0-9_\-]+', '_', name.lower()).strip('_') or ("theme" if scope == "themes" else "preset")
        base_id = f"{slug}_{int(time.time())}"
        new_id = base_id
        suffix = 2
        while os.path.exists(os.path.join(store_dir, new_id)):
            new_id = f"{base_id}_{suffix}"
            suffix += 1
        dest_folder = os.path.join(store_dir, new_id)
        os.makedirs(dest_folder, exist_ok=True)

        dest_wp_path = ""
        if extracted_wp and os.path.exists(extracted_wp):
            dest_wp_path = os.path.join(dest_folder, os.path.basename(extracted_wp))
            shutil.copy2(extracted_wp, dest_wp_path)

        raw_mods = payload.get("modules") or payload.get("tabs") or manifest.get("modules") or manifest.get("tabs")
        modules = normalize_modules(raw_mods, scope)
        labels_map = THEME_MODULE_LABELS if scope == "themes" else PRESET_MODULE_LABELS
        now_iso = datetime.now().isoformat()

        manifest.update({
            "id": new_id,
            "scope": scope,
            "name": name,
            "createdAt": manifest.get("createdAt") or now_iso,
            "updatedAt": now_iso,
            "wallpaperCopyPath": dest_wp_path,
            "modules": modules,
            "tabs": modules,
            "components": [labels_map.get(m, m.capitalize()) for m in modules]
        })
        payload["scope"] = scope
        payload["manifest"] = manifest
        payload["modules"] = modules
        payload["tabs"] = modules

        write_json_file(os.path.join(dest_folder, data_filename), payload)

        index_list = read_json_file(index_file, default=[])
        if not isinstance(index_list, list):
            index_list = []
        index_list = [p for p in index_list if p.get("id") != new_id]
        index_list.insert(0, manifest)
        write_json_file(index_file, index_list)

        return {"status": "ok", "scope": scope, "imported": manifest, "preset": manifest}
    except Exception as e:
        return {"status": "error", "scope": scope, "message": f"Import failed: {e}"}
    finally:
        shutil.rmtree(tmp_dir, ignore_errors=True)


def delete_batch(item_ids, scope: str = "presets"):
    ensure_dirs(scope)
    store_dir, index_file, _ = get_store_paths(scope)
    if not isinstance(item_ids, list):
        item_ids = []
    target_set = set(str(i).strip() for i in item_ids if str(i).strip() and not is_builtin_id(i, scope))
    deleted = []
    for item_id in list(target_set):
        item_folder = os.path.join(store_dir, item_id)
        if os.path.exists(item_folder):
            try:
                shutil.rmtree(item_folder)
            except Exception as e:
                sys.stderr.write(f"Failed to remove item folder {item_id}: {e}\n")
        deleted.append(item_id)

    index_list = read_json_file(index_file, default=[])
    if isinstance(index_list, list):
        updated = [p for p in index_list if p.get("id") not in target_set]
        write_json_file(index_file, updated)

    return {"status": "ok", "scope": scope, "deletedIds": deleted, "count": len(deleted)}


def export_batch(item_ids, dest_path, scope: str = "presets"):
    ensure_dirs(scope)
    store_dir, _, data_filename = get_store_paths(scope)
    if not isinstance(item_ids, list) or not item_ids:
        return {"status": "error", "scope": scope, "message": "No items selected to export"}
    if not dest_path or not str(dest_path).strip():
        return {"status": "error", "scope": scope, "message": "Destination path required"}

    dest_path = os.path.expanduser(str(dest_path).strip())
    if not dest_path.endswith(".tar.gz"):
        dest_path += ".tar.gz"

    os.makedirs(os.path.dirname(os.path.abspath(dest_path)), exist_ok=True)
    exported_ids = []
    tmp_dir = tempfile.mkdtemp(prefix="asura_bundle_")
    try:
        bundle_meta = {"type": "asura-bundle", "scope": scope, "items": []}
        with tarfile.open(dest_path, "w:gz") as tar:
            for item_id in item_ids:
                item_id = str(item_id).strip()
                if not item_id:
                    continue
                if is_builtin_id(item_id, scope):
                    ensure_builtin_default(scope)
                item_folder = os.path.join(store_dir, item_id)
                data_path = os.path.join(item_folder, data_filename)
                if not os.path.exists(data_path):
                    alt_path = os.path.join(item_folder, "preset.json")
                    if os.path.exists(alt_path):
                        data_path = alt_path
                if not os.path.exists(data_path):
                    continue
                for fname in os.listdir(item_folder):
                    full_p = os.path.join(item_folder, fname)
                    if os.path.isfile(full_p):
                        tar.add(full_p, arcname=f"items/{item_id}/{fname}")
                bundle_meta["items"].append(item_id)
                exported_ids.append(item_id)

            if not exported_ids:
                return {"status": "error", "scope": scope, "message": "No valid items found to export"}

            bundle_json_path = os.path.join(tmp_dir, "bundle.json")
            write_json_file(bundle_json_path, bundle_meta)
            tar.add(bundle_json_path, arcname="bundle.json")

        return {
            "status": "ok",
            "scope": scope,
            "exportedIds": exported_ids,
            "count": len(exported_ids),
            "path": dest_path
        }
    except Exception as e:
        return {"status": "error", "scope": scope, "message": f"Batch export failed: {e}"}
    finally:
        shutil.rmtree(tmp_dir, ignore_errors=True)


def _import_payload_into_store(payload, extracted_wp, fallback_name, scope):
    store_dir, index_file, data_filename = get_store_paths(scope)
    manifest = dict(payload.get("manifest", {}))
    manifest.pop("builtIn", None)
    manifest.pop("readOnly", None)
    name = str(manifest.get("name") or fallback_name).strip()
    slug = re.sub(r'[^a-zA-Z0-9_\-]+', '_', name.lower()).strip('_') or ("theme" if scope == "themes" else "preset")
    base_id = f"{slug}_{int(time.time())}"
    new_id = base_id
    suffix = 2
    while os.path.exists(os.path.join(store_dir, new_id)):
        new_id = f"{base_id}_{suffix}"
        suffix += 1
    dest_folder = os.path.join(store_dir, new_id)
    os.makedirs(dest_folder, exist_ok=True)

    dest_wp_path = ""
    if extracted_wp and os.path.exists(extracted_wp):
        dest_wp_path = os.path.join(dest_folder, os.path.basename(extracted_wp))
        shutil.copy2(extracted_wp, dest_wp_path)

    raw_mods = payload.get("modules") or payload.get("tabs") or manifest.get("modules") or manifest.get("tabs")
    modules = normalize_modules(raw_mods, scope)
    labels_map = THEME_MODULE_LABELS if scope == "themes" else PRESET_MODULE_LABELS
    now_iso = datetime.now().isoformat()

    manifest.update({
        "id": new_id,
        "scope": scope,
        "name": name,
        "createdAt": manifest.get("createdAt") or now_iso,
        "updatedAt": now_iso,
        "wallpaperCopyPath": dest_wp_path,
        "modules": modules,
        "tabs": modules,
        "components": [labels_map.get(m, m.capitalize()) for m in modules]
    })
    payload["scope"] = scope
    payload["manifest"] = manifest
    payload["modules"] = modules
    payload["tabs"] = modules

    write_json_file(os.path.join(dest_folder, data_filename), payload)

    index_list = read_json_file(index_file, default=[])
    if not isinstance(index_list, list):
        index_list = []
    index_list = [p for p in index_list if p.get("id") != new_id]
    index_list.insert(0, manifest)
    write_json_file(index_file, index_list)
    return manifest


def import_batch(src_paths, scope: str = "presets"):
    ensure_dirs(scope)
    _, _, data_filename = get_store_paths(scope)
    if not isinstance(src_paths, list) or not src_paths:
        return {"status": "error", "scope": scope, "message": "No source files provided"}

    imported_items = []
    for raw_path in src_paths:
        src_path = os.path.expanduser(str(raw_path).strip())
        if not src_path or not os.path.isfile(src_path):
            continue
        tmp_dir = tempfile.mkdtemp(prefix="asura_batch_imp_")
        try:
            if src_path.endswith(".json"):
                payload = read_json_file(src_path, default={})
                if isinstance(payload, dict) and payload:
                    m = _import_payload_into_store(
                        payload, "", os.path.splitext(os.path.basename(src_path))[0], scope
                    )
                    imported_items.append(m)
            else:
                with tarfile.open(src_path, "r:*") as tar:
                    for member in tar.getmembers():
                        if not member.isfile():
                            continue
                        norm = os.path.normpath(member.name).lstrip("/")
                        if norm.startswith("..") or "/.." in norm:
                            continue
                        out_path = os.path.join(tmp_dir, norm)
                        os.makedirs(os.path.dirname(out_path), exist_ok=True)
                        f_obj = tar.extractfile(member)
                        if f_obj is not None:
                            with open(out_path, "wb") as out_f:
                                shutil.copyfileobj(f_obj, out_f)

                bundle_meta_path = os.path.join(tmp_dir, "bundle.json")
                if os.path.exists(bundle_meta_path):
                    bundle_meta = read_json_file(bundle_meta_path, default={})
                    for sub_id in bundle_meta.get("items", []):
                        sub_dir = os.path.join(tmp_dir, "items", str(sub_id))
                        if not os.path.isdir(sub_dir):
                            continue
                        json_cands = [
                            os.path.join(sub_dir, data_filename),
                            os.path.join(sub_dir, "theme.json"),
                            os.path.join(sub_dir, "preset.json")
                        ]
                        j_path = next((p for p in json_cands if os.path.exists(p)), "")
                        if not j_path:
                            continue
                        payload = read_json_file(j_path, default={})
                        wp = ""
                        for fname in os.listdir(sub_dir):
                            if fname.startswith("wallpaper."):
                                wp = os.path.join(sub_dir, fname)
                                break
                        m = _import_payload_into_store(payload, wp, str(sub_id), scope)
                        imported_items.append(m)
                else:
                    json_cands = [
                        os.path.join(tmp_dir, data_filename),
                        os.path.join(tmp_dir, "theme.json"),
                        os.path.join(tmp_dir, "preset.json")
                    ]
                    j_path = next((p for p in json_cands if os.path.exists(p)), "")
                    if j_path:
                        payload = read_json_file(j_path, default={})
                        wp = ""
                        for fname in os.listdir(tmp_dir):
                            if fname.startswith("wallpaper."):
                                wp = os.path.join(tmp_dir, fname)
                                break
                        m = _import_payload_into_store(
                            payload, wp, os.path.splitext(os.path.basename(src_path))[0], scope
                        )
                        imported_items.append(m)
        except Exception as e:
            sys.stderr.write(f"Failed to import {src_path}: {e}\n")
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)

    if not imported_items:
        return {"status": "error", "scope": scope, "message": "No valid themes or presets found in selected files"}

    return {
        "status": "ok",
        "scope": scope,
        "importedItems": imported_items,
        "count": len(imported_items)
    }


def parse_args(argv):
    scope = "presets"
    args = []
    i = 0
    while i < len(argv):
        if argv[i] == "--scope" and i + 1 < len(argv):
            val = argv[i + 1].strip().lower()
            if val in ("themes", "presets"):
                scope = val
            i += 2
        else:
            args.append(argv[i])
            i += 1
    return scope, args


def main():
    scope, args = parse_args(sys.argv[1:])
    if not args:
        print(json.dumps(list_items(scope)), flush=True)
        return

    cmd = args[0]
    if cmd == "list":
        print(json.dumps(list_items(scope)), flush=True)
    elif cmd == "save":
        payload_str = args[1] if len(args) > 1 else "{}"
        try:
            data = json.loads(payload_str)
        except Exception:
            data = {"name": payload_str}
        name = data.get("name", "")
        p_id = data.get("id", None)
        selected_mods = data.get("modules", data.get("tabs", None))
        print(json.dumps(save_item(name, p_id, selected_mods, scope=scope)), flush=True)
    elif cmd == "apply":
        p_id = args[1] if len(args) > 1 else ""
        selected_mods = None
        if len(args) > 2 and args[2].strip():
            try:
                selected_mods = json.loads(args[2])
            except Exception:
                selected_mods = None
        print(json.dumps(apply_item(p_id, selected_modules=selected_mods, scope=scope)), flush=True)
    elif cmd == "delete":
        p_id = args[1] if len(args) > 1 else ""
        print(json.dumps(delete_item(p_id, scope=scope)), flush=True)
    elif cmd == "overwrite":
        payload_str = args[1] if len(args) > 1 else ""
        try:
            data = json.loads(payload_str)
            p_id = data.get("id", "")
            p_name = data.get("name", "")
            p_mods = data.get("modules", data.get("tabs", None))
        except Exception:
            p_id = payload_str
            p_name = ""
            p_mods = None

        if not p_name or p_mods is None:
            _, index_file, _ = get_store_paths(scope)
            index_list = read_json_file(index_file, default=[])
            for p in index_list:
                if p.get("id") == p_id:
                    if not p_name:
                        p_name = p.get("name", "")
                    if p_mods is None:
                        p_mods = p.get("modules", p.get("tabs", None))
                    break
        print(json.dumps(save_item(p_name or p_id, p_id, p_mods, scope=scope)), flush=True)
    elif cmd == "export":
        p_id = args[1] if len(args) > 1 else ""
        dest = args[2] if len(args) > 2 else ""
        print(json.dumps(export_item(p_id, dest, scope=scope)), flush=True)
    elif cmd == "import":
        src = args[1] if len(args) > 1 else ""
        print(json.dumps(import_item(src, scope=scope)), flush=True)
    elif cmd == "delete_batch":
        raw = args[1] if len(args) > 1 else "[]"
        try:
            ids = json.loads(raw)
        except Exception:
            ids = []
        print(json.dumps(delete_batch(ids, scope=scope)), flush=True)
    elif cmd == "export_batch":
        raw = args[1] if len(args) > 1 else "[]"
        dest = args[2] if len(args) > 2 else ""
        try:
            ids = json.loads(raw)
        except Exception:
            ids = []
        print(json.dumps(export_batch(ids, dest, scope=scope)), flush=True)
    elif cmd == "import_batch":
        raw = args[1] if len(args) > 1 else "[]"
        try:
            paths = json.loads(raw)
        except Exception:
            paths = []
        print(json.dumps(import_batch(paths, scope=scope)), flush=True)
    else:
        sys.stderr.write(f"Unknown command {cmd}\n")
        sys.exit(1)


if __name__ == "__main__":
    main()
