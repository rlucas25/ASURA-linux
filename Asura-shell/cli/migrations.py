#!/usr/bin/env python3
"""Versioned configuration migrations and post-update dependency checks for Asura Shell."""

import json
import os
import shutil
import tempfile
from pathlib import Path

CURRENT_CONFIG_VERSION = 4


def _migrate_v1(cfg: dict) -> bool:
    """Populate new 1.0.2 curvature defaults if absent without overwriting user choices."""
    changed = False
    defaults = {
        "barWidgetCapsuleFollowsBarRadius": True,
        "barWidgetCapsuleRadius": 24,
        "workspacesFollowBarRadius": True,
    }
    for key, val in defaults.items():
        if key not in cfg:
            cfg[key] = val
            changed = True
    return changed


def _migrate_v2(cfg: dict) -> bool:
    """Populate liquid motion and organic bar melt defaults if absent without overwriting user choices."""
    changed = False
    defaults = {
        "barMeltEnabled": True,
        "barMeltRadius": 16,
        "barMeltStyle": "organic",
        "barLiquidPhysicsEnabled": True,
        "barLiquidIntensity": 0.06,
        "barOrganicOutlineEnabled": True,
        "motionSpeed": 1.0,
        "reduceMotion": False,
    }
    for key, val in defaults.items():
        if key not in cfg:
            cfg[key] = val
            changed = True
    return changed


def _migrate_v3(cfg: dict) -> bool:
    """Migrate legacy launcherPosition ('default'/'bar') to 'bottom' and normalize aliases."""
    raw = cfg.get("launcherPosition")
    norm = str(raw).strip().lower() if raw is not None else ""
    if norm in ("", "default", "bar"):
        cfg["launcherPosition"] = "bottom"
        return True
    if norm == "centralizado":
        cfg["launcherPosition"] = "center"
        return True
    if norm == "zen":
        cfg["launcherPosition"] = "zen mode"
        return True
    return False


def _migrate_v4(cfg: dict) -> bool:
    """Decouple launcherMode ('default' | 'zen') from launcherPosition."""
    changed = False
    raw_pos = str(cfg.get("launcherPosition", "")).strip().lower()
    if raw_pos in ("zen", "zen mode"):
        cfg["launcherPosition"] = "center"
        cfg["launcherMode"] = "zen"
        changed = True
    elif "launcherMode" not in cfg or not str(cfg.get("launcherMode", "")).strip():
        cfg["launcherMode"] = "default"
        changed = True
    return changed


MIGRATIONS: list[tuple[int, str, object]] = [
    (1, "Add bar widget capsule and workspace curvature keys", _migrate_v1),
    (2, "Add liquid motion and organic bar melt defaults", _migrate_v2),
    (3, "Default launcher position to bottom edge with adaptive integration", _migrate_v3),
    (4, "Decouple launcherMode from launcherPosition", _migrate_v4),
]


def run_config_migrations(config_path: Path | None = None) -> list[str]:
    """Run pending config migrations idempotently and return applied descriptions."""
    target = config_path or (Path.home() / ".config/asura/config.json")
    if not target.exists():
        return []

    try:
        raw = target.read_text(encoding="utf-8")
        data = json.loads(raw) if raw.strip() else {}
    except Exception:
        return []

    if not isinstance(data, dict):
        return []

    current = data.get("configVersion", 0)
    if not isinstance(current, int):
        current = 0

    applied: list[str] = []
    dirty = False

    for version, desc, fn in MIGRATIONS:
        if current < version:
            if fn(data):
                dirty = True
            data["configVersion"] = version
            current = version
            dirty = True
            applied.append(f"v{version}: {desc}")

    if data.get("configVersion") != CURRENT_CONFIG_VERSION:
        data["configVersion"] = CURRENT_CONFIG_VERSION
        dirty = True

    if dirty:
        target.parent.mkdir(parents=True, exist_ok=True)
        fd, tmp_name = tempfile.mkstemp(prefix=".asura_cfg_", dir=str(target.parent))
        tmp_path = Path(tmp_name)
        try:
            os.close(fd)
            tmp_path.write_text(json.dumps(data, indent=4, sort_keys=True) + "\n", encoding="utf-8")
            os.replace(tmp_path, target)
        except Exception:
            if tmp_path.exists():
                try:
                    tmp_path.unlink()
                except OSError:
                    pass
            raise

    return applied


def detect_distro() -> str:
    """Identify host Linux distribution ('Arch', 'Fedora', or 'Linux')."""
    os_release = Path("/etc/os-release")
    if os_release.exists():
        try:
            text = os_release.read_text(encoding="utf-8").lower()
            if "fedora" in text:
                return "Fedora"
            if "arch" in text or "cachyos" in text or "endeavouros" in text:
                return "Arch"
        except OSError:
            pass
    return "Linux"


def check_missing_dependencies() -> dict:
    """Check core runtime binaries and return missing items with distro-specific install hint."""
    checks = [
        ("quickshell", shutil.which("qs") or shutil.which("quickshell"), "quickshell", "quickshell"),
        ("hyprland", shutil.which("hyprland"), "hyprland", "hyprland"),
        ("brightnessctl", shutil.which("brightnessctl"), "brightnessctl", "brightnessctl"),
        ("awww", shutil.which("awww") or shutil.which("swww"), "awww", "awww"),
        ("wf-recorder", shutil.which("wf-recorder"), "wf-recorder", "wf-recorder"),
        ("cava", shutil.which("cava"), "cava", "cava"),
        ("power-profiles", shutil.which("tuned-adm") or shutil.which("powerprofilesctl"), "power-profiles-daemon", "tuned tuned-ppd"),
    ]

    distro = detect_distro()
    missing: list[str] = []
    pkgs: list[str] = []

    for label, found, arch_pkg, fedora_pkg in checks:
        if not found:
            missing.append(label)
            pkg = fedora_pkg if distro == "Fedora" else arch_pkg
            for p in pkg.split():
                if p not in pkgs:
                    pkgs.append(p)

    install_hint = ""
    if pkgs:
        if distro == "Fedora":
            install_hint = f"sudo dnf install -y {' '.join(pkgs)}"
        elif distro == "Arch":
            install_hint = f"sudo pacman -S --needed {' '.join(pkgs)}"
        else:
            install_hint = f"Install missing packages: {' '.join(pkgs)}"

    return {
        "distro": distro,
        "missing": missing,
        "install_hint": install_hint,
    }
