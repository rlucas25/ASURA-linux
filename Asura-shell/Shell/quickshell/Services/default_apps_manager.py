#!/usr/bin/env python3
import sys
import os
import re
import glob
import subprocess
import json
import shutil

ASURA_DIR = os.path.expanduser("~/.config/asura")
HYPR_VARS_FILE = os.path.join(ASURA_DIR, "hypr-vars.lua")
HYPR_DEFAULT_VARS_FILE = os.path.expanduser("~/.config/hypr/variables.lua")
CONFIG_FILE = os.path.join(ASURA_DIR, "config.json")

# Metadata mapping categories to groups, Hyprland variables, MIME types, and known apps
APP_CATEGORIES = {
    # --- Group 1: System & Core ---
    "fileExplorer": {
        "group": "system",
        "title": "File Manager",
        "desc": "System file browser and directory navigator",
        "icon": "folder",
        "hyprVar": "fileExplorer",
        "keybind": "SUPER + E",
        "default": "nautilus",
        "mime": ["inode/directory"],
        "known": [
            {"id": "nautilus", "name": "Nautilus (GNOME Files)", "cmd": "nautilus", "desktop": "org.gnome.Nautilus.desktop", "icon": "org.gnome.Nautilus"},
            {"id": "nemo", "name": "Nemo (Cinnamon Files)", "cmd": "nemo", "desktop": "nemo.desktop", "icon": "nemo"},
            {"id": "dolphin", "name": "Dolphin (KDE)", "cmd": "dolphin", "desktop": "org.kde.dolphin.desktop", "icon": "system-file-manager"},
            {"id": "thunar", "name": "Thunar (XFCE)", "cmd": "thunar", "desktop": "thunar.desktop", "icon": "org.xfce.thunar"},
            {"id": "pcmanfm", "name": "PCManFM", "cmd": "pcmanfm", "desktop": "pcmanfm.desktop", "icon": "system-file-manager"},
            {"id": "yazi", "name": "Yazi (Terminal FM)", "cmd": "kitty -e yazi", "desktop": "yazi.desktop", "icon": "yazi"},
            {"id": "ranger", "name": "Ranger (Terminal FM)", "cmd": "kitty -e ranger", "desktop": "ranger.desktop", "icon": "utilities-terminal"}
        ]
    },
    "terminal": {
        "group": "system",
        "title": "Terminal Emulator",
        "desc": "Primary command line and shell environment",
        "icon": "terminal",
        "hyprVar": "terminal",
        "keybind": "SUPER + T / SUPER + Enter",
        "default": "kitty",
        "mime": [],
        "known": [
            {"id": "kitty", "name": "Kitty", "cmd": "kitty", "desktop": "kitty.desktop", "icon": "kitty"},
            {"id": "alacritty", "name": "Alacritty", "cmd": "alacritty", "desktop": "Alacritty.desktop", "icon": "Alacritty"},
            {"id": "ghostty", "name": "Ghostty", "cmd": "ghostty", "desktop": "com.mitchellh.ghostty.desktop", "altDesktop": "ghostty.desktop", "icon": "com.mitchellh.ghostty"},
            {"id": "foot", "name": "Foot", "cmd": "foot", "desktop": "foot.desktop", "icon": "foot"},
            {"id": "wezterm", "name": "WezTerm", "cmd": "wezterm", "desktop": "org.wezfurlong.wezterm.desktop", "icon": "org.wezfurlong.wezterm"},
            {"id": "konsole", "name": "Konsole", "cmd": "konsole", "desktop": "org.kde.konsole.desktop", "icon": "utilities-terminal"},
            {"id": "gnome-terminal", "name": "GNOME Terminal", "cmd": "gnome-terminal", "desktop": "org.gnome.Terminal.desktop", "icon": "org.gnome.Terminal"}
        ]
    },
    "browser": {
        "group": "system",
        "title": "Web Browser",
        "desc": "Internet browser for web pages and HTTP URLs",
        "icon": "language",
        "hyprVar": "browser",
        "keybind": "SUPER + B",
        "default": "vivaldi",
        "mime": ["x-scheme-handler/http", "x-scheme-handler/https", "text/html"],
        "known": [
            {"id": "vivaldi", "name": "Vivaldi", "cmd": "vivaldi", "desktop": "vivaldi-stable.desktop", "icon": "vivaldi"},
            {"id": "firefox", "name": "Firefox", "cmd": "firefox", "desktop": "firefox.desktop", "icon": "firefox"},
            {"id": "brave", "name": "Brave", "cmd": "brave", "desktop": "brave-browser.desktop", "icon": "brave-desktop"},
            {"id": "chromium", "name": "Chromium", "cmd": "chromium", "desktop": "chromium.desktop", "icon": "chromium"},
            {"id": "google-chrome", "name": "Google Chrome", "cmd": "google-chrome-stable", "desktop": "google-chrome.desktop", "icon": "google-chrome"},
            {"id": "zen-browser", "name": "Zen Browser", "cmd": "zen-browser", "desktop": "zen.desktop", "icon": "zen-browser"},
            {"id": "microsoft-edge", "name": "Microsoft Edge", "cmd": "microsoft-edge-stable", "desktop": "microsoft-edge.desktop", "icon": "microsoft-edge"}
        ]
    },
    "audioSettings": {
        "group": "system",
        "title": "Audio Control",
        "desc": "Volume mixer and sound device management",
        "icon": "volume_up",
        "hyprVar": "audioSettings",
        "keybind": "CTRL + ALT + V",
        "default": "pavucontrol",
        "mime": [],
        "known": [
            {"id": "pavucontrol", "name": "Volume Control (Pavucontrol)", "cmd": "pavucontrol", "desktop": "org.pulseaudio.pavucontrol.desktop", "icon": "multimedia-volume-control"},
            {"id": "qpwgraph", "name": "PipeWire Graph (qpwgraph)", "cmd": "qpwgraph", "desktop": "org.rncbc.qpwgraph.desktop", "icon": "org.rncbc.qpwgraph"},
            {"id": "helvum", "name": "Helvum (Patchbay)", "cmd": "helvum", "desktop": "org.pipewire.Helvum.desktop", "icon": "org.pipewire.Helvum"},
            {"id": "alsamixer", "name": "Alsamixer", "cmd": "kitty -e alsamixer", "desktop": "alsamixer.desktop", "icon": "audio-volume-high"}
        ]
    },
    "systemMonitor": {
        "group": "system",
        "title": "System Monitor",
        "desc": "CPU, memory, GPU, and running process monitor",
        "icon": "monitoring",
        "hyprVar": "systemMonitor",
        "keybind": "System",
        "default": "btop",
        "mime": [],
        "known": [
            {"id": "btop", "name": "btop++", "cmd": "kitty -e btop", "desktop": "btop.desktop", "icon": "btop"},
            {"id": "htop", "name": "htop", "cmd": "kitty -e htop", "desktop": "htop.desktop", "icon": "htop"},
            {"id": "missioncenter", "name": "Mission Center", "cmd": "missioncenter", "desktop": "io.missioncenter.MissionCenter.desktop", "icon": "io.missioncenter.MissionCenter"},
            {"id": "resources", "name": "Resources", "cmd": "resources", "desktop": "net.nokyan.Resources.desktop", "icon": "net.nokyan.Resources"},
            {"id": "gnome-system-monitor", "name": "GNOME System Monitor", "cmd": "gnome-system-monitor", "desktop": "org.gnome.SystemMonitor.desktop", "icon": "org.gnome.SystemMonitor"},
            {"id": "plasma-systemmonitor", "name": "KDE System Monitor", "cmd": "plasma-systemmonitor", "desktop": "org.kde.plasma-systemmonitor.desktop", "icon": "utilities-system-monitor"}
        ]
    },

    # --- Group 2: Productivity & Files ---
    "editor": {
        "group": "productivity",
        "title": "Text Editor / IDE",
        "desc": "Source code editor and plain text tool",
        "icon": "edit_note",
        "hyprVar": "editor",
        "keybind": "SUPER + C",
        "default": "code",
        "mime": [
            "text/plain", "text/markdown", "text/x-python", "text/x-c", "text/x-c++",
            "text/x-csrc", "text/x-chdr", "text/x-lua", "text/x-shellscript",
            "application/x-shellscript", "application/json", "application/xml",
            "text/html", "text/css", "text/javascript", "application/javascript"
        ],
        "known": [
            {"id": "code", "name": "Visual Studio Code", "cmd": "code", "desktop": "code.desktop", "altDesktop": "com.microsoft.VSCode.desktop", "icon": "visual-studio-code"},
            {"id": "codium", "name": "VSCodium", "cmd": "codium", "desktop": "vscodium.desktop", "icon": "vscodium"},
            {"id": "nvim", "name": "Neovim", "cmd": "kitty -e nvim", "desktop": "nvim.desktop", "icon": "nvim"},
            {"id": "vim", "name": "Vim", "cmd": "vim", "desktop": "vim.desktop", "icon": "gvim"},
            {"id": "micro", "name": "Micro", "cmd": "micro", "desktop": "micro.desktop", "icon": "micro"},
            {"id": "nano", "name": "Nano", "cmd": "kitty -e nano", "desktop": "nano.desktop", "icon": "nano"},
            {"id": "kate", "name": "Kate", "cmd": "kate", "desktop": "org.kde.kate.desktop", "icon": "kate"},
            {"id": "subl", "name": "Sublime Text", "cmd": "subl", "desktop": "sublime_text.desktop", "icon": "sublime-text"},
            {"id": "zed", "name": "Zed", "cmd": "zed", "desktop": "dev.zed.Zed.desktop", "icon": "zed"}
        ]
    },
    "pdfViewer": {
        "group": "productivity",
        "title": "PDF / Document Viewer",
        "desc": "Reader for PDFs and digital documents",
        "icon": "picture_as_pdf",
        "hyprVar": "pdfViewer",
        "keybind": "Documents",
        "default": "evince",
        "mime": ["application/pdf"],
        "known": [
            {"id": "papers", "name": "Papers (GNOME Document Viewer)", "cmd": "papers", "desktop": "org.gnome.Papers.desktop", "icon": "org.gnome.Papers"},
            {"id": "evince", "name": "Evince (Document Viewer)", "cmd": "evince", "desktop": "org.gnome.Evince.desktop", "icon": "org.gnome.Evince"},
            {"id": "okular", "name": "Okular", "cmd": "okular", "desktop": "org.kde.okular.desktop", "icon": "okular"},
            {"id": "zathura", "name": "Zathura", "cmd": "zathura", "desktop": "org.pwmt.zathura.desktop", "icon": "org.pwmt.zathura"},
            {"id": "atril", "name": "Atril", "cmd": "atril", "desktop": "atril.desktop", "icon": "atril"},
            {"id": "mupdf", "name": "MuPDF", "cmd": "mupdf", "desktop": "mupdf.desktop", "icon": "mupdf"},
            {"id": "sioyek", "name": "Sioyek", "cmd": "sioyek", "desktop": "sioyek.desktop", "icon": "sioyek"}
        ]
    },
    "archiveManager": {
        "group": "productivity",
        "title": "Archive Manager",
        "desc": "Compress and extract ZIP, TAR, 7z, and RAR archives",
        "icon": "folder_zip",
        "hyprVar": "archiveManager",
        "keybind": "Archives",
        "default": "file-roller",
        "mime": [
            "application/zip", "application/x-tar", "application/x-7z-compressed",
            "application/gzip", "application/x-rar", "application/x-compressed-tar"
        ],
        "known": [
            {"id": "file-roller", "name": "File Roller (GNOME Archive)", "cmd": "file-roller", "desktop": "org.gnome.FileRoller.desktop", "icon": "org.gnome.FileRoller"},
            {"id": "ark", "name": "Ark (KDE)", "cmd": "ark", "desktop": "org.kde.ark.desktop", "icon": "ark"},
            {"id": "engrampa", "name": "Engrampa", "cmd": "engrampa", "desktop": "engrampa.desktop", "icon": "engrampa"},
            {"id": "xarchiver", "name": "Xarchiver", "cmd": "xarchiver", "desktop": "xarchiver.desktop", "icon": "xarchiver"},
            {"id": "peazip", "name": "PeaZip", "cmd": "peazip", "desktop": "peazip.desktop", "icon": "peazip"}
        ]
    },
    "calculator": {
        "group": "productivity",
        "title": "Calculator",
        "desc": "Scientific and everyday desktop calculator",
        "icon": "calculate",
        "hyprVar": "calculator",
        "keybind": "Utilities",
        "default": "gnome-calculator",
        "mime": [],
        "known": [
            {"id": "gnome-calculator", "name": "GNOME Calculator", "cmd": "gnome-calculator", "desktop": "org.gnome.Calculator.desktop", "icon": "org.gnome.Calculator"},
            {"id": "kcalc", "name": "KCalc", "cmd": "kcalc", "desktop": "org.kde.kcalc.desktop", "icon": "accessories-calculator"},
            {"id": "qalculate-gtk", "name": "Qalculate!", "cmd": "qalculate-gtk", "desktop": "qalculate-gtk.desktop", "icon": "qalculate"},
            {"id": "galculator", "name": "Galculator", "cmd": "galculator", "desktop": "galculator.desktop", "icon": "galculator"},
            {"id": "speedcrunch", "name": "SpeedCrunch", "cmd": "speedcrunch", "desktop": "speedcrunch.desktop", "icon": "speedcrunch"}
        ]
    },
    "emailClient": {
        "group": "productivity",
        "title": "Email Client",
        "desc": "Desktop mail reader and mailto handler",
        "icon": "mail",
        "hyprVar": "emailClient",
        "keybind": "Mail",
        "default": "thunderbird",
        "mime": ["x-scheme-handler/mailto"],
        "known": [
            {"id": "thunderbird", "name": "Thunderbird", "cmd": "thunderbird", "desktop": "org.mozilla.Thunderbird.desktop", "altDesktop": "thunderbird.desktop", "icon": "thunderbird"},
            {"id": "betterbird", "name": "Betterbird", "cmd": "betterbird", "desktop": "eu.betterbird.Betterbird.desktop", "icon": "betterbird"},
            {"id": "geary", "name": "Geary", "cmd": "geary", "desktop": "org.gnome.Geary.desktop", "icon": "org.gnome.Geary"},
            {"id": "evolution", "name": "Evolution", "cmd": "evolution", "desktop": "org.gnome.Evolution.desktop", "icon": "evolution"},
            {"id": "kmail", "name": "KMail", "cmd": "kmail", "desktop": "org.kde.kmail2.desktop", "icon": "kmail"}
        ]
    },

    # --- Group 3: Media ---
    "mediaPlayer": {
        "group": "media",
        "title": "Video / Media Player",
        "desc": "Video and multimedia playback application",
        "icon": "movie",
        "hyprVar": "mediaPlayer",
        "keybind": "Video",
        "default": "vlc",
        "mime": ["video/mp4", "video/x-matroska", "video/mkv", "video/webm"],
        "known": [
            {"id": "vlc", "name": "VLC Media Player", "cmd": "vlc", "desktop": "vlc.desktop", "icon": "vlc"},
            {"id": "mpv", "name": "MPV Player", "cmd": "mpv", "desktop": "mpv.desktop", "icon": "mpv"},
            {"id": "showtime", "name": "Showtime", "cmd": "showtime", "desktop": "org.gnome.Showtime.desktop", "icon": "org.gnome.Showtime"},
            {"id": "clapper", "name": "Clapper", "cmd": "clapper", "desktop": "com.github.rafostar.Clapper.desktop", "icon": "com.github.rafostar.Clapper"},
            {"id": "celluloid", "name": "Celluloid", "cmd": "celluloid", "desktop": "io.github.celluloid_player.Celluloid.desktop", "icon": "io.github.celluloid_player.Celluloid"},
            {"id": "totem", "name": "Videos (Totem)", "cmd": "totem", "desktop": "org.gnome.Totem.desktop", "icon": "org.gnome.Totem"}
        ]
    },
    "musicPlayer": {
        "group": "media",
        "title": "Music Player",
        "desc": "Dedicated audio library and music player",
        "icon": "music_note",
        "hyprVar": "musicPlayer",
        "keybind": "Audio",
        "default": "amberol",
        "mime": ["audio/mpeg", "audio/flac", "audio/ogg", "audio/wav", "audio/mp4"],
        "known": [
            {"id": "amberol", "name": "Amberol", "cmd": "amberol", "desktop": "io.bassi.Amberol.desktop", "icon": "io.bassi.Amberol"},
            {"id": "spotify", "name": "Spotify", "cmd": "spotify", "desktop": "spotify.desktop", "altDesktop": "com.spotify.Client.desktop", "icon": "spotify"},
            {"id": "rhythmbox", "name": "Rhythmbox", "cmd": "rhythmbox", "desktop": "org.gnome.Rhythmbox3.desktop", "icon": "org.gnome.Rhythmbox3"},
            {"id": "lollypop", "name": "Lollypop", "cmd": "lollypop", "desktop": "org.gnome.Lollypop.desktop", "icon": "org.gnome.Lollypop"},
            {"id": "elisa", "name": "Elisa", "cmd": "elisa", "desktop": "org.kde.elisa.desktop", "icon": "elisa"},
            {"id": "audacious", "name": "Audacious", "cmd": "audacious", "desktop": "audacious.desktop", "icon": "audacious"},
            {"id": "strawberry", "name": "Strawberry", "cmd": "strawberry", "desktop": "org.strawberrymusicplayer.strawberry.desktop", "icon": "strawberry"}
        ]
    },
    "imageViewer": {
        "group": "media",
        "title": "Image Viewer",
        "desc": "Picture viewer for wallpapers and graphics",
        "icon": "image",
        "hyprVar": "imageViewer",
        "keybind": "Images",
        "default": "loupe",
        "mime": ["image/png", "image/jpeg", "image/webp"],
        "known": [
            {"id": "loupe", "name": "Loupe (GNOME Image Viewer)", "cmd": "loupe", "desktop": "org.gnome.Loupe.desktop", "icon": "org.gnome.Loupe"},
            {"id": "eog", "name": "Eye of GNOME (eog)", "cmd": "eog", "desktop": "org.gnome.eog.desktop", "altDesktop": "eog.desktop", "icon": "org.gnome.eog"},
            {"id": "imv", "name": "imv (Wayland Image Viewer)", "cmd": "imv", "desktop": "imv.desktop", "icon": "imv"},
            {"id": "viewnior", "name": "Viewnior", "cmd": "viewnior", "desktop": "viewnior.desktop", "icon": "viewnior"},
            {"id": "feh", "name": "feh", "cmd": "feh", "desktop": "feh.desktop", "icon": "feh"},
            {"id": "gwenview", "name": "Gwenview", "cmd": "gwenview", "desktop": "org.kde.gwenview.desktop", "icon": "gwenview"}
        ]
    }
}

_ICON_INDEX_CACHE = None


def build_icon_index() -> set:
    """Index available icon stems across standard XDG icon theme & pixmap dirs."""
    global _ICON_INDEX_CACHE
    if _ICON_INDEX_CACHE is not None:
        return _ICON_INDEX_CACHE

    stems = set()
    icon_roots = [
        os.path.expanduser("~/.local/share/icons"),
        os.path.expanduser("~/.icons"),
        "/usr/local/share/icons",
        "/usr/share/icons",
        "/usr/share/pixmaps",
        "/var/lib/flatpak/exports/share/icons",
        os.path.expanduser("~/.local/share/flatpak/exports/share/icons"),
    ]
    valid_exts = (".svg", ".png", ".xpm", ".ico", ".webp")
    for root_dir in icon_roots:
        if not os.path.isdir(root_dir):
            continue
        for _, _, files in os.walk(root_dir):
            for fname in files:
                low = fname.lower()
                if low.endswith(valid_exts):
                    stem = os.path.splitext(fname)[0]
                    stems.add(stem)
                    stems.add(stem.lower())
    _ICON_INDEX_CACHE = stems
    return stems


def icon_exists(icon_name: str) -> bool:
    if not icon_name:
        return False
    icon_name = icon_name.strip()
    if os.path.isabs(icon_name):
        return os.path.isfile(icon_name)
    idx = build_icon_index()
    return (icon_name in idx) or (icon_name.lower() in idx)


def resolve_valid_icon(candidates, desktop_by_id, desktop_by_bin, desktop_ids=None, base_bin="") -> str:
    """Resolve the best valid icon name from .desktop entries and fallback candidates."""
    to_check = []
    if desktop_ids:
        for did in desktop_ids:
            if did and did in desktop_by_id:
                ic = desktop_by_id[did].get("icon", "")
                if ic:
                    to_check.append(ic)
    if base_bin and base_bin in desktop_by_bin:
        ic = desktop_by_bin[base_bin].get("icon", "")
        if ic:
            to_check.append(ic)
    for c in candidates:
        if c:
            to_check.append(c)

    seen = set()
    for ic in to_check:
        if ic in seen:
            continue
        seen.add(ic)
        if icon_exists(ic):
            return ic
    return ""


def ensure_asura_dir():
    os.makedirs(ASURA_DIR, exist_ok=True)


def read_hypr_vars_file() -> dict:
    ensure_asura_dir()
    if not os.path.exists(HYPR_VARS_FILE):
        return {}
    data = {}
    try:
        with open(HYPR_VARS_FILE, "r", encoding="utf-8") as f:
            content = f.read()
        for line in content.splitlines():
            line = line.strip()
            if not line or line.startswith("--") or line.startswith("return") or line.startswith("{") or line.startswith("}"):
                continue
            m = re.match(r'([a-zA-Z0-9_]+)\s*=\s*(.+?)[,;]?$', line)
            if m:
                k = m.group(1).strip()
                v = m.group(2).strip()
                if v == "true":
                    data[k] = True
                elif v == "false":
                    data[k] = False
                elif re.match(r'^-?\d+$', v):
                    data[k] = int(v)
                elif re.match(r'^-?\d+\.\d+$', v):
                    data[k] = float(v)
                elif (v.startswith('"') and v.endswith('"')) or (v.startswith("'") and v.endswith("'")):
                    data[k] = v[1:-1]
                else:
                    data[k] = v
    except Exception as e:
        sys.stderr.write(f"read_hypr_vars_file error: {e}\n")
    return data


def write_hypr_vars_file(data: dict):
    ensure_asura_dir()
    lines = ["-- Generated by Asura Settings", "return {"]
    for k, v in sorted(data.items()):
        if isinstance(v, bool):
            v_str = "true" if v else "false"
        elif isinstance(v, (int, float)):
            v_str = str(v)
        elif isinstance(v, str):
            v_str = f'"{v}"'
        else:
            v_str = f'"{v}"'
        lines.append(f"    {k} = {v_str},")
    lines.append("}\n")
    content = "\n".join(lines)
    tmp_path = HYPR_VARS_FILE + ".tmp"
    with open(tmp_path, "w", encoding="utf-8") as f:
        f.write(content)
    os.replace(tmp_path, HYPR_VARS_FILE)


def read_hypr_default_vars() -> dict:
    if not os.path.exists(HYPR_DEFAULT_VARS_FILE):
        return {}
    data = {}
    try:
        with open(HYPR_DEFAULT_VARS_FILE, "r", encoding="utf-8") as f:
            for line in f.read().splitlines():
                m = re.match(r'^\s*([a-zA-Z0-9_]+)\s*=\s*["\']([^"\']+)["\']', line)
                if m:
                    data[m.group(1)] = m.group(2)
    except Exception:
        pass
    return data


def is_cmd_available(cmd_name: str) -> bool:
    if not cmd_name:
        return False
    first = cmd_name.strip().split()[0]
    return shutil.which(first) is not None


def get_installed_desktop_apps():
    """Scan standard desktop entry directories for installed apps."""
    dirs = [
        os.path.expanduser("~/.local/share/applications"),
        "/usr/local/share/applications",
        "/usr/share/applications",
        "/var/lib/flatpak/exports/share/applications",
        os.path.expanduser("~/.local/share/flatpak/exports/share/applications"),
    ]
    seen_desktops = set()
    apps = []

    for d in dirs:
        if not os.path.isdir(d):
            continue
        for f in sorted(glob.glob(os.path.join(d, "*.desktop"))):
            desktop_id = os.path.basename(f)
            if desktop_id in seen_desktops:
                continue
            try:
                with open(f, "r", encoding="utf-8", errors="ignore") as fh:
                    content = fh.read()
                name, exec_cmd, icon, nodisplay = "", "", "", False
                in_entry = False
                for line in content.splitlines():
                    stripped = line.strip()
                    if stripped.startswith("["):
                        in_entry = (stripped == "[Desktop Entry]")
                        continue
                    if not in_entry:
                        continue
                    if stripped.startswith("Name=") and not name:
                        name = stripped[5:].strip()
                    elif stripped.startswith("Exec=") and not exec_cmd:
                        raw_exec = stripped[5:].strip()
                        exec_cmd = re.sub(r'%[a-zA-Z]', '', raw_exec).strip()
                    elif stripped.startswith("Icon=") and not icon:
                        icon = stripped[5:].strip()
                    elif stripped == "NoDisplay=true":
                        nodisplay = True

                if exec_cmd and not nodisplay:
                    base_binary = os.path.basename(exec_cmd.split()[0].strip('"').strip("'"))
                    if is_cmd_available(exec_cmd.split()[0].strip('"').strip("'")):
                        seen_desktops.add(desktop_id)
                        apps.append({
                            "desktop": desktop_id,
                            "name": name or base_binary,
                            "cmd": base_binary,
                            "icon": icon
                        })
            except Exception:
                pass
    return apps


def get_all_settings():
    hypr_vars = read_hypr_vars_file()
    hypr_defaults = read_hypr_default_vars()
    desktop_apps = get_installed_desktop_apps()

    desktop_by_id = {}
    desktop_by_bin = {}
    for da in desktop_apps:
        desktop_by_id[da["desktop"]] = da
        b = da["cmd"].lower()
        if b not in desktop_by_bin:
            desktop_by_bin[b] = da

    current_apps = {}
    categories_result = []

    EXCLUDED_KEYWORDS = [
        "avahi", "zeroconf", "ssh server", "vnc server", "jconsole", "openjdk",
        "dbus", "kernel", "schedext", "scx-manager", "virt-manager", "qdbusviewer",
        "qv4l2", "qvidcap", "remote viewer", "autorun", "prompt"
    ]

    for cat_key, meta in APP_CATEGORIES.items():
        var_name = meta["hyprVar"]

        # Collect installed options for this category
        detected_options = []
        added_cmds = set()
        added_names = set()

        # 1. Check known candidates
        for k in meta["known"]:
            cmd_tokens = k["cmd"].split()
            cmd_root = cmd_tokens[0]
            # For terminal-wrapped apps like "kitty -e btop", verify the target binary too
            target_bin = cmd_tokens[-1] if (len(cmd_tokens) >= 3 and cmd_tokens[1] == "-e") else cmd_root
            if is_cmd_available(cmd_root) and is_cmd_available(target_bin):
                base_bin = os.path.basename(target_bin).lower()
                if base_bin not in added_cmds:
                    resolved_icon = resolve_valid_icon(
                        [k.get("icon", ""), base_bin],
                        desktop_by_id,
                        desktop_by_bin,
                        desktop_ids=[k.get("desktop"), k.get("altDesktop")],
                        base_bin=base_bin
                    )
                    detected_options.append({
                        "id": k["id"],
                        "name": k["name"],
                        "cmd": k["cmd"],
                        "desktop": k.get("desktop", ""),
                        "icon": resolved_icon,
                        "isKnown": True
                    })
                    added_cmds.add(k["cmd"].lower())
                    added_cmds.add(base_bin)
                    added_cmds.add(k["id"].lower())
                    added_names.add(k["name"].lower())

        # 2. Match additional installed desktop apps
        for da in desktop_apps:
            base_bin = os.path.basename(da["cmd"]).lower()
            name_lower = da["name"].lower()
            if base_bin not in added_cmds and name_lower not in added_names:
                c_lower = da["cmd"].lower()
                d_lower = da.get("desktop", "").lower()

                if any(ex in c_lower or ex in name_lower or ex in d_lower for ex in EXCLUDED_KEYWORDS):
                    continue

                matched = False
                if cat_key == "browser" and any(x in c_lower or x in name_lower for x in ["browser", "chrome", "firefox", "vivaldi", "brave", "chromium"]):
                    matched = True
                elif cat_key == "terminal" and any(x in c_lower or x in name_lower for x in ["term", "kitty", "alacritty", "ghostty", "foot"]):
                    matched = True
                elif cat_key == "fileExplorer" and any(x in c_lower or x in name_lower for x in ["nautilus", "nemo", "thunar", "dolphin", "pcmanfm", "yazi", "ranger"]):
                    matched = True
                elif cat_key == "editor" and any(x in c_lower or x in name_lower for x in ["code", "codium", "editor", "nvim", "vim", "micro", "nano", "zed"]):
                    matched = True
                elif cat_key == "audioSettings" and any(x in c_lower or x in name_lower for x in ["volume", "audio", "mixer", "pulse", "pavucontrol", "qpwgraph", "helvum"]):
                    matched = True
                elif cat_key == "systemMonitor" and any(x in c_lower or x in name_lower for x in ["system monitor", "btop", "htop", "missioncenter", "resources"]):
                    matched = True
                elif cat_key == "pdfViewer" and any(x in c_lower or x in name_lower for x in ["pdf", "evince", "okular", "zathura", "papers", "document viewer"]):
                    matched = True
                elif cat_key == "archiveManager" and any(x in c_lower or x in name_lower for x in ["archive", "file-roller", "ark", "engrampa", "xarchiver", "peazip"]):
                    matched = True
                elif cat_key == "calculator" and any(x in c_lower or x in name_lower for x in ["calculator", "kcalc", "qalculate", "galculator", "speedcrunch", "mate-calc"]):
                    matched = True
                elif cat_key == "emailClient" and any(x in c_lower or x in name_lower for x in ["mail", "thunderbird", "geary", "evolution", "betterbird"]):
                    matched = True
                elif cat_key == "mediaPlayer" and any(x in c_lower or x in name_lower for x in ["vlc", "mpv", "celluloid", "clapper", "totem", "showtime"]):
                    matched = True
                elif cat_key == "musicPlayer" and any(x in c_lower or x in name_lower for x in ["music", "amberol", "rhythmbox", "lollypop", "elisa", "audacious", "strawberry", "spotify"]):
                    matched = True
                elif cat_key == "imageViewer" and any(x in c_lower or x in name_lower for x in ["loupe", "eog", "imv", "viewnior", "feh", "gwenview", "gthumb"]):
                    matched = True

                if matched:
                    resolved_icon = resolve_valid_icon(
                        [da.get("icon", ""), base_bin],
                        desktop_by_id,
                        desktop_by_bin,
                        desktop_ids=[da.get("desktop")],
                        base_bin=base_bin
                    )
                    detected_options.append({
                        "id": da["cmd"],
                        "name": da["name"],
                        "cmd": da["cmd"],
                        "desktop": da["desktop"],
                        "icon": resolved_icon,
                        "isKnown": False
                    })
                    added_cmds.add(da["cmd"].lower())
                    added_cmds.add(base_bin)
                    added_names.add(name_lower)

        # Determine active value (saved -> hypr defaults -> installed default -> first detected -> "")
        active_val = hypr_vars.get(var_name) or hypr_defaults.get(var_name) or ""
        if not active_val:
            if is_cmd_available(meta["default"]):
                active_val = meta["default"]
            elif detected_options:
                active_val = detected_options[0]["cmd"]

        current_apps[cat_key] = active_val

        # Resolve active app display name & verified icon
        cur_name = ""
        cur_icon = ""
        if active_val:
            cur_lower = active_val.strip().lower()
            cur_tokens = cur_lower.split()
            cur_base = os.path.basename(cur_tokens[-1] if (len(cur_tokens) >= 3 and cur_tokens[1] == "-e") else cur_tokens[0])
            for opt in detected_options:
                opt_cmd = opt["cmd"].strip().lower()
                opt_tokens = opt_cmd.split()
                opt_base = os.path.basename(opt_tokens[-1] if (len(opt_tokens) >= 3 and opt_tokens[1] == "-e") else opt_tokens[0])
                if cur_lower == opt_cmd or cur_base == opt_base:
                    cur_name = opt["name"]
                    cur_icon = opt["icon"]
                    break
            if not cur_name:
                da = desktop_by_bin.get(cur_base)
                if da:
                    cur_name = da["name"]
                    cur_icon = resolve_valid_icon([da.get("icon", ""), cur_base], desktop_by_id, desktop_by_bin, [da.get("desktop")], cur_base)
                else:
                    cur_name = cur_base.capitalize()
                    cur_icon = resolve_valid_icon([cur_base], desktop_by_id, desktop_by_bin, None, cur_base)

        categories_result.append({
            "key": cat_key,
            "group": meta["group"],
            "hyprVar": meta["hyprVar"],
            "title": meta["title"],
            "desc": meta["desc"],
            "icon": meta["icon"],
            "keybind": meta["keybind"],
            "current": active_val,
            "currentName": cur_name,
            "currentIcon": cur_icon,
            "options": detected_options
        })

    return {
        "current": current_apps,
        "categories": categories_result
    }


def apply_settings(payload: dict):
    if not isinstance(payload, dict):
        return {"status": "error", "message": "Invalid payload format"}

    ensure_asura_dir()
    hypr_vars = read_hypr_vars_file()

    applied_count = 0
    for cat_key, meta in APP_CATEGORIES.items():
        var_name = meta["hyprVar"]
        if cat_key in payload:
            val = str(payload[cat_key]).strip()
            if val:
                hypr_vars[var_name] = val
                applied_count += 1
        elif var_name in payload:
            val = str(payload[var_name]).strip()
            if val:
                hypr_vars[var_name] = val
                applied_count += 1

    write_hypr_vars_file(hypr_vars)

    try:
        cfg_data = {}
        if os.path.exists(CONFIG_FILE):
            with open(CONFIG_FILE, "r", encoding="utf-8") as f:
                cfg_data = json.load(f)
        if "defaultApps" not in cfg_data or not isinstance(cfg_data["defaultApps"], dict):
            cfg_data["defaultApps"] = {}
        for cat_key in APP_CATEGORIES:
            var_name = APP_CATEGORIES[cat_key]["hyprVar"]
            if var_name in hypr_vars:
                cfg_data["defaultApps"][cat_key] = hypr_vars[var_name]
        with open(CONFIG_FILE + ".tmp", "w", encoding="utf-8") as f:
            json.dump(cfg_data, f, indent=4, ensure_ascii=False)
        os.replace(CONFIG_FILE + ".tmp", CONFIG_FILE)
    except Exception as e:
        sys.stderr.write(f"config.json write error: {e}\n")

    hypr_reloaded = False
    try:
        res = subprocess.run(["hyprctl", "reload"], capture_output=True, text=True, timeout=3)
        hypr_reloaded = (res.returncode == 0)
    except Exception as e:
        sys.stderr.write(f"hyprctl reload error: {e}\n")

    desktop_apps = get_installed_desktop_apps()
    for cat_key, meta in APP_CATEGORIES.items():
        chosen_cmd = payload.get(cat_key) or payload.get(meta["hyprVar"])
        if not chosen_cmd:
            continue

        base_bin = os.path.basename(chosen_cmd.split()[0])

        if cat_key == "terminal":
            try:
                subprocess.run(["gsettings", "set", "org.gnome.desktop.default-applications.terminal", "exec", base_bin], capture_output=True, timeout=2)
                subprocess.run(["gsettings", "set", "org.gnome.desktop.default-applications.terminal", "exec-arg", "-e"], capture_output=True, timeout=2)
            except Exception:
                pass
            continue

        if not meta.get("mime"):
            continue

        matched_desktop = ""
        for k in meta["known"]:
            if os.path.basename(k["cmd"].split()[0]) == base_bin:
                candidates = [k.get("desktop"), k.get("altDesktop")]
                for cand in candidates:
                    if cand and any(da["desktop"] == cand for da in desktop_apps):
                        matched_desktop = cand
                        break
                if not matched_desktop and k.get("desktop"):
                    matched_desktop = k["desktop"]
                break
        if not matched_desktop:
            for da in desktop_apps:
                if da["cmd"] == base_bin and da.get("desktop"):
                    matched_desktop = da["desktop"]
                    break

        if matched_desktop:
            for m in meta["mime"]:
                try:
                    subprocess.run(["xdg-mime", "default", matched_desktop, m], capture_output=True, timeout=2)
                except Exception:
                    pass
            if cat_key == "browser":
                try:
                    subprocess.run(["xdg-settings", "set", "default-web-browser", matched_desktop], capture_output=True, timeout=2)
                except Exception:
                    pass

    return {
        "status": "ok",
        "appliedCount": applied_count,
        "hyprReloaded": hypr_reloaded,
        "current": hypr_vars
    }


def launch_command(cmd: str):
    if not cmd or not cmd.strip():
        return {"status": "error", "message": "Empty command"}
    try:
        subprocess.Popen(cmd.strip(), shell=True, start_new_session=True)
        return {"status": "ok", "launched": cmd.strip()}
    except Exception as e:
        return {"status": "error", "message": str(e)}


def main():
    if len(sys.argv) < 2:
        print(json.dumps(get_all_settings(), indent=2))
        return

    cmd = sys.argv[1]
    if cmd == "get":
        print(json.dumps(get_all_settings()))
    elif cmd == "apply":
        payload_str = sys.argv[2] if len(sys.argv) > 2 else "{}"
        try:
            payload = json.loads(payload_str)
        except Exception:
            payload = {}
        print(json.dumps(apply_settings(payload)))
    elif cmd == "launch":
        to_run = sys.argv[2] if len(sys.argv) > 2 else ""
        print(json.dumps(launch_command(to_run)))
    else:
        sys.stderr.write(f"Unknown command {cmd}\n")
        sys.exit(1)


if __name__ == "__main__":
    main()
