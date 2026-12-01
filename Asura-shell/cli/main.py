#!/usr/bin/env python3
import argparse
import json
import os
import shutil
import subprocess
import sys
import tarfile
import tempfile
import time
import urllib.request
from pathlib import Path

REPO_URL = "https://github.com/rlucas25/ASURA-linux"
REPO_GIT_URL = f"{REPO_URL}.git"
REPO_TARBALL_URL = f"{REPO_URL}/archive/refs/heads/main.tar.gz"
REPO_VERSION_URL = "https://raw.githubusercontent.com/rlucas25/ASURA-linux/main/Asura-shell/VERSION"
REPO_COMMIT_API_URL = "https://api.github.com/repos/rlucas25/ASURA-linux/commits/main"


def get_version() -> str:
    repo_v = Path(__file__).resolve().parent.parent / "VERSION"
    if repo_v.exists():
        try:
            v = repo_v.read_text().strip()
            if v:
                return v
        except Exception:
            pass

    inst_v = Path.home() / ".local/share/asura/VERSION"
    if inst_v.exists():
        try:
            v = inst_v.read_text().strip()
            if v:
                return v
        except Exception:
            pass

    return "0.1.6"


__version__ = get_version()

def get_quickshell_bin() -> str | None:
    """Find the Quickshell executable ('qs' or 'quickshell')."""
    return shutil.which("qs") or shutil.which("quickshell")


def get_shell_dir() -> Path:
    """Locate the installed or local Asura Quickshell directory."""
    shell_dir = Path.home() / ".local/share/asura/Shell/quickshell"
    if not (shell_dir / "shell.qml").exists():
        shell_dir = Path.home() / ".local/share/asura/Shell"
    return shell_dir


def ipc_call(target: str, action: str = "toggle", *extra_args) -> bool:
    """Send an IPC command to the active Quickshell instance."""
    qs_bin = get_quickshell_bin()
    if not qs_bin:
        print("Error: Quickshell is not installed! ('qs' or 'quickshell' not found in PATH)", file=sys.stderr)
        return False

    shell_dir = get_shell_dir()
    args = [action] + list(extra_args)

    # 1. Prefer targeting newest running instance (fastest path, ~20ms)
    cmd_newest = [qs_bin, "ipc", "-n", "call", target] + args
    res = subprocess.run(cmd_newest, capture_output=True, text=True)
    if res.returncode == 0:
        return True

    # 2. Fallback to specific shell directory
    cmd_path = [qs_bin, "-p", str(shell_dir), "ipc", "call", target] + args
    res = subprocess.run(cmd_path, capture_output=True, text=True)
    if res.returncode == 0:
        return True

    # 3. Fallback to default IPC call
    cmd_default = [qs_bin, "ipc", "call", target] + args
    res = subprocess.run(cmd_default, capture_output=True, text=True)
    if res.returncode != 0 and res.stderr:
        print(f"Error from quickshell ipc: {res.stderr.strip()}", file=sys.stderr)
    return res.returncode == 0


def kill(args):
    print("Stopping Asura Shell...")
    subprocess.run(["pkill", "-x", "qs"], check=False)
    subprocess.run(["pkill", "-x", "quickshell"], check=False)


def run(args):
    qs_bin = get_quickshell_bin()
    if not qs_bin:
        print("Error: Quickshell is not installed! Neither 'qs' nor 'quickshell' was found in PATH.", file=sys.stderr)
        print("Please install Quickshell (via AUR on Arch or COPR on Fedora).", file=sys.stderr)
        return

    shell_dir = get_shell_dir()
    print("Welcome to Asura Shell! :)")
    subprocess.Popen([qs_bin, "-d", "-p", str(shell_dir)])


def reload(args):
    kill(args)
    run(args)


def read_version_file(path: Path) -> str | None:
    """Read version string from a VERSION file."""
    if path.exists():
        try:
            v = path.read_text().strip()
            if v:
                return v.splitlines()[0].strip()
        except Exception:
            pass
    return None


def ensure_valid_git_repo(asura_dir: Path) -> bool:
    """Ensure asura_dir is a valid standalone git repository linked to remote."""
    git_dir = asura_dir / ".git"
    if git_dir.exists() and shutil.which("git"):
        res = subprocess.run(["git", "-C", str(asura_dir), "rev-parse", "--is-inside-work-tree"], capture_output=True, text=True)
        if res.returncode == 0 and res.stdout.strip() == "true":
            rem_res = subprocess.run(["git", "-C", str(asura_dir), "remote", "get-url", "origin"], capture_output=True, text=True)
            if rem_res.returncode == 0 and rem_res.stdout.strip():
                return True
    return False


def get_remote_commit() -> str:
    """Query latest main branch commit SHA from GitHub without requiring a local git repo."""
    if shutil.which("git"):
        try:
            res = subprocess.run(
                ["git", "ls-remote", REPO_GIT_URL, "refs/heads/main"],
                capture_output=True, text=True, timeout=5
            )
            if res.returncode == 0 and res.stdout.strip():
                return res.stdout.strip().split()[0]
        except Exception:
            pass

    try:
        req = urllib.request.Request(
            REPO_COMMIT_API_URL,
            headers={
                "User-Agent": "AsuraShell/UpdateCheck",
                "Accept": "application/vnd.github.sha",
            },
        )
        with urllib.request.urlopen(req, timeout=5) as resp:
            sha = resp.read().decode("utf-8").strip()
            if sha and len(sha) >= 7:
                return sha.splitlines()[0].strip()
    except Exception:
        pass

    return ""


def get_local_commit(asura_dir: Path) -> str:
    """Read local installed commit SHA from git repo or .asura_commit marker."""
    if ensure_valid_git_repo(asura_dir):
        try:
            res = subprocess.run(
                ["git", "-C", str(asura_dir), "rev-parse", "HEAD"],
                capture_output=True, text=True, timeout=3
            )
            if res.returncode == 0 and res.stdout.strip():
                return res.stdout.strip()
        except Exception:
            pass

    marker = asura_dir / ".asura_commit"
    if marker.exists():
        try:
            return marker.read_text().strip()
        except Exception:
            pass

    return ""


def check_update(asura_dir: Path, force: bool = False) -> dict:
    """Check if a new version is available, with 24h caching for performance."""
    cache_file = Path.home() / ".cache/asura/update_check.json"
    cache_file.parent.mkdir(parents=True, exist_ok=True)

    current_ver = read_version_file(asura_dir / "VERSION") or __version__

    # 1. Check cache (24 hours = 86400 seconds)
    if not force and cache_file.exists():
        try:
            cached = json.loads(cache_file.read_text())
            if time.time() - cached.get("timestamp", 0) < 86400:
                cached["current_version"] = current_ver
                return cached
        except Exception:
            pass

    # 2. Query latest version
    latest_ver = current_ver
    update_available = False
    fetched = False

    try:
        req = urllib.request.Request(REPO_VERSION_URL, headers={"User-Agent": "AsuraShell/UpdateCheck"})
        with urllib.request.urlopen(req, timeout=5) as resp:
            content = resp.read().decode("utf-8").strip()
            if content:
                remote_v = content.splitlines()[0].strip()
                if remote_v:
                    latest_ver = remote_v
                    fetched = True

        if latest_ver != current_ver:
            update_available = True
        else:
            remote_hash = get_remote_commit()
            local_hash = get_local_commit(asura_dir)
            if remote_hash:
                fetched = True
            if local_hash and remote_hash and local_hash != remote_hash:
                update_available = True
    except Exception:
        pass

    result = {
        "timestamp": time.time(),
        "current_version": current_ver,
        "latest_version": latest_ver,
        "update_available": update_available
    }

    if fetched:
        try:
            cache_file.write_text(json.dumps(result, indent=2))
        except Exception:
            pass

    return result


def safe_extract_tar(tar: tarfile.TarFile, dest: Path) -> None:
    """Safely extract tar archive verifying all members stay inside dest."""
    dest_resolved = dest.resolve()
    members = tar.getmembers()

    for member in members:
        if member.isdev() or member.isfifo():
            raise ValueError(f"Refusing unsafe special file in archive: {member.name}")

        member_path = (dest_resolved / member.name).resolve()
        if member_path != dest_resolved and not member_path.is_relative_to(dest_resolved):
            raise ValueError(f"Unsafe path traversal in archive: {member.name}")

        if member.issym():
            link_target = (member_path.parent / member.linkname).resolve()
            if link_target != dest_resolved and not link_target.is_relative_to(dest_resolved):
                raise ValueError(f"Unsafe symlink target in archive: {member.name} -> {member.linkname}")
        elif member.islnk():
            link_target = (dest_resolved / member.linkname).resolve()
            if link_target != dest_resolved and not link_target.is_relative_to(dest_resolved):
                raise ValueError(f"Unsafe hardlink target in archive: {member.name} -> {member.linkname}")

    tar.extractall(dest_resolved, members=members)


def _atomic_copy_file(src_file: Path, dst_file: Path) -> None:
    """Copy a file atomically via a temporary sibling file so running scripts update cleanly."""
    if dst_file.is_symlink():
        dst_file.unlink()
    elif dst_file.is_dir():
        shutil.rmtree(dst_file)

    dst_file.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=".asura_tmp_", dir=str(dst_file.parent))
    tmp_path = Path(tmp_name)
    try:
        os.close(fd)
        shutil.copy2(src_file, tmp_path)
        os.replace(tmp_path, dst_file)
    except Exception:
        if tmp_path.exists():
            try:
                tmp_path.unlink()
            except OSError:
                pass
        raise


def sync_tree(src: Path, dst: Path, _is_root: bool = True) -> None:
    """Recursively synchronize src into dst, removing obsolete files while preserving git/commit state."""
    preserve_names = {".git", ".asura_commit"} if _is_root else set()
    skip_names = {"__pycache__"}

    dst.mkdir(parents=True, exist_ok=True)
    src_names = set()

    for item in src.iterdir():
        if item.name in skip_names or item.name in preserve_names:
            continue
        src_names.add(item.name)
        target = dst / item.name

        if item.is_symlink():
            link_target = os.readlink(item)
            if target.is_symlink() or target.is_file():
                target.unlink()
            elif target.is_dir():
                shutil.rmtree(target)
            os.symlink(link_target, target)
        elif item.is_dir():
            if target.is_symlink() or target.is_file():
                target.unlink()
            sync_tree(item, target, _is_root=False)
        else:
            _atomic_copy_file(item, target)

    for existing in list(dst.iterdir()):
        if existing.name in preserve_names or existing.name in skip_names:
            continue
        if existing.name not in src_names:
            if existing.is_dir() and not existing.is_symlink():
                shutil.rmtree(existing)
            else:
                existing.unlink()


def post_update_fixups(asura_dir: Path, remote_commit: str = "", home_dir: Path | None = None) -> None:
    """Restore script permissions, refresh symlinks, clear update cache, and reload Hyprland."""
    home = home_dir or Path.home()

    if remote_commit:
        try:
            (asura_dir / ".asura_commit").write_text(remote_commit.strip() + "\n")
        except Exception:
            pass

    cli_source = asura_dir / "cli" / "main.py"
    if cli_source.exists():
        try:
            cli_source.chmod(0o755)
        except OSError:
            pass

    services_dir = asura_dir / "Shell/quickshell/Services"
    if services_dir.exists():
        for script_file in services_dir.glob("*.py"):
            try:
                script_file.chmod(0o755)
            except OSError:
                pass

    hypr_scripts_dir = asura_dir / "hypr/scripts"
    if hypr_scripts_dir.exists():
        for script_file in hypr_scripts_dir.glob("*.sh"):
            try:
                script_file.chmod(0o755)
            except OSError:
                pass

    symlink_pairs = [
        (home / ".config/hypr", asura_dir / "hypr", True),
        (home / ".config/quickshell", asura_dir / "Shell/quickshell", True),
        (home / ".local/bin/asura", cli_source, False),
    ]
    for link_path, target_path, is_dir in symlink_pairs:
        if not target_path.exists():
            continue
        try:
            if link_path.is_symlink():
                if link_path.resolve() != target_path.resolve():
                    link_path.unlink()
                    link_path.symlink_to(target_path, target_is_directory=is_dir)
            elif not link_path.exists():
                link_path.parent.mkdir(parents=True, exist_ok=True)
                link_path.symlink_to(target_path, target_is_directory=is_dir)
        except OSError:
            pass

    cache_file = home / ".cache/asura/update_check.json"
    if cache_file.exists():
        try:
            cache_file.unlink()
        except OSError:
            pass

    if shutil.which("hyprctl") and os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"):
        try:
            subprocess.run(["hyprctl", "reload"], capture_output=True, text=True, timeout=5, check=False)
        except Exception:
            pass


def update_from_tarball(asura_dir: Path) -> bool:
    """Download latest main archive from GitHub and sync Asura-shell into asura_dir."""
    try:
        with tempfile.TemporaryDirectory(prefix="asura-update-") as tmp_dir:
            tmp_path = Path(tmp_dir)
            archive_path = tmp_path / "main.tar.gz"
            extract_dir = tmp_path / "extracted"
            extract_dir.mkdir(parents=True, exist_ok=True)

            req = urllib.request.Request(REPO_TARBALL_URL, headers={"User-Agent": "AsuraShell/Updater"})
            with urllib.request.urlopen(req, timeout=30) as resp:
                with open(archive_path, "wb") as fh:
                    shutil.copyfileobj(resp, fh)

            with tarfile.open(archive_path, "r:gz") as tar:
                safe_extract_tar(tar, extract_dir)

            shell_src = None
            for root_candidate in extract_dir.iterdir():
                if not root_candidate.is_dir():
                    continue
                for name in ("Asura-shell", "Asura-Shell"):
                    candidate = root_candidate / name
                    if (candidate / "cli" / "main.py").exists():
                        shell_src = candidate
                        break
                if shell_src is not None:
                    break

            if shell_src is None:
                print("Error: Extracted archive does not contain Asura-shell.", file=sys.stderr)
                return False

            sync_tree(shell_src, asura_dir)
            remote_commit = get_remote_commit()
            post_update_fixups(asura_dir, remote_commit)
            return True
    except Exception as e:
        print(f"Update error: {e}", file=sys.stderr)
        return False


def update(args):
    asura_dir = Path.home() / ".local/share/asura"

    # Check only flag (works with or without .git)
    if getattr(args, "check", False):
        info = check_update(asura_dir, force=getattr(args, "force", False))
        if getattr(args, "json", False):
            print(json.dumps(info))
        else:
            print(f"Current version: {info['current_version']}")
            print(f"Latest version:  {info['latest_version']}")
            print(f"Update available: {'Yes' if info['update_available'] else 'No'}")
        return True

    print("Updating Asura Shell...")
    asura_dir.mkdir(parents=True, exist_ok=True)

    updated = False
    if ensure_valid_git_repo(asura_dir):
        res = subprocess.run(["git", "-C", str(asura_dir), "pull", "--recurse-submodules"], capture_output=True, text=True)
        if res.returncode == 0:
            post_update_fixups(asura_dir, get_local_commit(asura_dir))
            updated = True
        else:
            print(f"Update notice: {res.stderr.strip()}", file=sys.stderr)
            subprocess.run(["git", "-C", str(asura_dir), "fetch", "origin", "main"], capture_output=True, text=True)
            res_reset = subprocess.run(["git", "-C", str(asura_dir), "reset", "--hard", "origin/main"], capture_output=True, text=True)
            if res_reset.returncode == 0:
                post_update_fixups(asura_dir, get_local_commit(asura_dir))
                updated = True
            else:
                updated = update_from_tarball(asura_dir)
    else:
        updated = update_from_tarball(asura_dir)

    if updated:
        print("✓ Asura Shell updated successfully!")
        if not getattr(args, "no_reload", False):
            reload(args)
        return True

    print("Error: Could not update Asura Shell.", file=sys.stderr)
    return False


def doctor(args):
    print(f"Checking Asura Shell dependencies (CLI v{__version__})...")
    checks = {
        "Quickshell": get_quickshell_bin(),
        "Hyprland": shutil.which("hyprland"),
        "Awww": shutil.which("awww") or shutil.which("swww"),
        "Screen Recorder": shutil.which("wf-recorder"),
        "Audio Visualizer": shutil.which("cava"),
        "Kitty": shutil.which("kitty"),
        "Fish": shutil.which("fish"),
        "Starship": shutil.which("starship"),
        "Power Profiles": shutil.which("tuned-adm") or shutil.which("powerprofilesctl"),
    }
    for name, path in checks.items():
        status = f"OK ({path})" if path else "MISSING"
        print(f"  [{'✓' if path else '✗'}] {name}: {status}")


def main():
    parser = argparse.ArgumentParser(
        prog="asura",
        description=f"Asura Shell CLI v{__version__}"
    )
    parser.add_argument("-v", "--version", action="version", version=f"asura {__version__}")
    subparsers = parser.add_subparsers(dest="command", help="Subcommands")

    # Lifecycle commands
    p_run = subparsers.add_parser("run", help="Start Asura shell")
    p_run.set_defaults(func=run)

    p_kill = subparsers.add_parser("kill", help="Kill Asura shell")
    p_kill.set_defaults(func=kill)

    p_reload = subparsers.add_parser("reload", help="Restart Asura shell")
    p_reload.set_defaults(func=reload)

    p_update = subparsers.add_parser("update", help="Update Asura shell")
    p_update.add_argument("--check", action="store_true", help="Check for available updates without applying")
    p_update.add_argument("--force", action="store_true", help="Force refresh update check bypassing cache")
    p_update.add_argument("--json", action="store_true", help="Output update check result as JSON")
    p_update.add_argument("--no-reload", action="store_true", help="Do not restart shell after updating")
    p_update.set_defaults(func=update)

    p_doctor = subparsers.add_parser("doctor", help="Run diagnostic on Asura shell")
    p_doctor.set_defaults(func=doctor)

    # Shell IPC controls
    p_launcher = subparsers.add_parser("launcher", help="Toggle or control App Launcher")
    p_launcher.add_argument("action", nargs="?", default="toggle", help="Action to execute (default: toggle)")
    p_launcher.set_defaults(func=lambda args: ipc_call("launcher", args.action))

    p_wallpaper = subparsers.add_parser("wallpaper", help="Toggle or control Wallpaper Selector")
    p_wallpaper.add_argument("action", nargs="?", default="toggle", help="Action to execute (default: toggle)")
    p_wallpaper.set_defaults(func=lambda args: ipc_call("wallpaper", args.action))

    p_control = subparsers.add_parser("controlpanel", help="Toggle or control Control Panel")
    p_control.add_argument("action", nargs="?", default="toggle", help="Action to execute (default: toggle)")
    p_control.set_defaults(func=lambda args: ipc_call("controlpanel", args.action))

    p_player = subparsers.add_parser("player", help="Toggle or control Media Player widget")
    p_player.add_argument("action", nargs="?", default="toggle", help="Action to execute (default: toggle)")
    p_player.set_defaults(func=lambda args: ipc_call("player", args.action))

    p_settings = subparsers.add_parser("settings", help="Toggle or control Settings window")
    p_settings.add_argument("action", nargs="?", default="toggle", help="Action to execute (default: toggle)")
    p_settings.set_defaults(func=lambda args: ipc_call("settings", args.action))

    p_clip = subparsers.add_parser("clipboard", help="Toggle or control Clipboard panel")
    p_clip.add_argument("action", nargs="?", default="toggle", help="Action to execute (default: toggle)")
    p_clip.set_defaults(func=lambda args: ipc_call("clipboard", args.action))

    p_lock = subparsers.add_parser("lock", help="Lock screen or toggle lock screen")
    p_lock.add_argument("action", nargs="?", default="toggle", help="Action to execute (default: toggle)")
    p_lock.set_defaults(func=lambda args: ipc_call("lock", args.action))

    p_switcher = subparsers.add_parser("switcher", help="Control window switcher (next, prev, toggle)")
    p_switcher.add_argument("action", nargs="?", default="next", help="Action to execute (default: next)")
    p_switcher.set_defaults(func=lambda args: ipc_call("switcher", args.action))

    p_record = subparsers.add_parser("record", help="Toggle or control Screen Recorder")
    p_record.add_argument("action", nargs="?", default="toggle", choices=["toggle", "start", "stop"], help="Action to execute (default: toggle)")
    p_record.set_defaults(func=lambda args: ipc_call("recorder", args.action))

    p_shortcuts = subparsers.add_parser("shortcuts", help="Toggle or control Keyboard Shortcuts HUD")
    p_shortcuts.add_argument("action", nargs="?", default="toggle", help="Action to execute (default: toggle)")
    p_shortcuts.set_defaults(func=lambda args: ipc_call("shortcuts", args.action))

    p_toggle = subparsers.add_parser("toggle", help="Toggle an Asura shell module")
    p_toggle.add_argument("target", help="Module target name (e.g. launcher, controlpanel, wallpaper)")
    p_toggle.set_defaults(func=lambda args: ipc_call(args.target, "toggle"))

    p_ipc = subparsers.add_parser("ipc", help="Call Quickshell IPC directly")
    p_ipc.add_argument("target", help="IPC target name")
    p_ipc.add_argument("action", nargs="?", default="toggle", help="Function/action to call (default: toggle)")
    p_ipc.add_argument("extra_args", nargs="*", help="Additional arguments")
    p_ipc.set_defaults(func=lambda args: ipc_call(args.target, args.action, *args.extra_args))

    args = parser.parse_args()

    if getattr(args, "func", None):
        res = args.func(args)
        if res is False:
            sys.exit(1)
    else:
        parser.print_help()


if __name__ == "__main__":
    main()
