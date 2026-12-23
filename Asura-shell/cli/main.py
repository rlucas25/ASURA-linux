#!/usr/bin/env python3
import argparse
import importlib
import importlib.util
import json
import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import time
import urllib.parse
import urllib.request
from pathlib import Path

REPO_URL = "https://github.com/rlucas25/ASURA-linux"
REPO_GIT_URL = f"{REPO_URL}.git"
DEFAULT_BRANCH = "main"
_BRANCH_RE = re.compile(r"^[A-Za-z0-9._/-]+$")


def validate_branch_name(branch: str) -> str:
    """Validate and normalize a git branch name for safe URL and ref usage."""
    cleaned = (branch or "").strip()
    if (
        not cleaned
        or not _BRANCH_RE.match(cleaned)
        or ".." in cleaned
        or cleaned.startswith(("-", "/"))
        or cleaned.endswith("/")
    ):
        raise ValueError(f"Invalid branch name: {branch!r}")
    return cleaned


def get_configured_branch(asura_dir: Path, explicit_branch: str | None = None) -> str:
    """Resolve active update branch: explicit flag > ASURA_BRANCH env > .asura_branch > main."""
    if explicit_branch is not None and explicit_branch.strip():
        return validate_branch_name(explicit_branch)

    env_branch = os.environ.get("ASURA_BRANCH", "").strip()
    if env_branch:
        return validate_branch_name(env_branch)

    marker = asura_dir / ".asura_branch"
    if marker.is_file():
        try:
            stored = marker.read_text(encoding="utf-8").strip().splitlines()
            if stored and stored[0].strip():
                return validate_branch_name(stored[0])
        except Exception:
            pass

    return DEFAULT_BRANCH


def get_repo_tarball_url(branch: str = DEFAULT_BRANCH) -> str:
    quoted = urllib.parse.quote(validate_branch_name(branch), safe="/")
    return f"{REPO_URL}/archive/refs/heads/{quoted}.tar.gz"


def get_repo_version_url(branch: str = DEFAULT_BRANCH) -> str:
    quoted = urllib.parse.quote(validate_branch_name(branch), safe="/")
    return f"https://raw.githubusercontent.com/rlucas25/ASURA-linux/{quoted}/Asura-shell/VERSION"


def get_repo_changelog_url(branch: str = DEFAULT_BRANCH) -> str:
    quoted = urllib.parse.quote(validate_branch_name(branch), safe="/")
    return f"https://raw.githubusercontent.com/rlucas25/ASURA-linux/{quoted}/CHANGELOG.md"


def get_repo_commit_api_url(branch: str = DEFAULT_BRANCH) -> str:
    quoted = urllib.parse.quote(validate_branch_name(branch), safe="/")
    return f"https://api.github.com/repos/rlucas25/ASURA-linux/commits/{quoted}"


REPO_TARBALL_URL = get_repo_tarball_url(DEFAULT_BRANCH)
REPO_VERSION_URL = get_repo_version_url(DEFAULT_BRANCH)
REPO_CHANGELOG_URL = get_repo_changelog_url(DEFAULT_BRANCH)
REPO_COMMIT_API_URL = get_repo_commit_api_url(DEFAULT_BRANCH)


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
    env = os.environ.copy()
    qml_paths = [str(shell_dir)]
    for var_name in ("QML_IMPORT_PATH", "QML2_IMPORT_PATH"):
        existing = env.get(var_name, "")
        env[var_name] = ":".join(qml_paths + ([existing] if existing else []))
    subprocess.Popen([qs_bin, "-d", "-p", str(shell_dir)], env=env)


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


def validate_shell_tree(path: Path) -> bool:
    """Ensure a shell directory contains the required entry points before syncing or restoring."""
    return (
        path.exists()
        and (path / "VERSION").is_file()
        and (path / "cli" / "main.py").is_file()
        and (path / "Shell" / "quickshell" / "shell.qml").is_file()
    )


def get_backup_info(home_dir: Path | None = None) -> tuple[bool, str]:
    """Check whether a valid rollback backup exists and return (has_backup, version)."""
    home = home_dir or Path.home()
    backup_dir = home / ".local/share/asura-backup"
    if validate_shell_tree(backup_dir):
        return True, (read_version_file(backup_dir / "VERSION") or "")
    return False, ""


def create_backup(asura_dir: Path, home_dir: Path | None = None) -> Path | None:
    """Atomically snapshot the currently installed asura_dir for rollback."""
    if not validate_shell_tree(asura_dir):
        return None

    home = home_dir or Path.home()
    backup_dir = home / ".local/share/asura-backup"
    backup_dir.parent.mkdir(parents=True, exist_ok=True)

    staging_dir = Path(tempfile.mkdtemp(prefix=".asura-backup-tmp-", dir=str(backup_dir.parent)))
    try:
        sync_tree(asura_dir, staging_dir)
        for meta_name in (".asura_commit", ".asura_branch"):
            meta_file = asura_dir / meta_name
            if meta_file.is_file():
                shutil.copy2(meta_file, staging_dir / meta_name)

        if backup_dir.is_symlink() or backup_dir.is_file():
            backup_dir.unlink()
        elif backup_dir.exists():
            shutil.rmtree(backup_dir)

        staging_dir.replace(backup_dir)
        return backup_dir
    except Exception:
        if staging_dir.exists():
            try:
                shutil.rmtree(staging_dir)
            except OSError:
                pass
        return None


def extract_changelog_section(markdown_text: str, version: str = "") -> str:
    """Extract the matching version section (or latest top section) from CHANGELOG.md."""
    if not markdown_text or not markdown_text.strip():
        return ""

    target_ver = version.lstrip("v").strip()
    lines = markdown_text.splitlines()
    sections: list[tuple[str, list[str]]] = []
    current_heading = ""
    current_lines: list[str] = []

    for line in lines:
        if line.startswith("## "):
            if current_heading:
                sections.append((current_heading, current_lines))
            current_heading = line[3:].strip()
            current_lines = []
        elif current_heading:
            current_lines.append(line)

    if current_heading:
        sections.append((current_heading, current_lines))

    if not sections:
        return ""

    chosen_lines: list[str] | None = None
    if target_ver:
        for heading, body in sections:
            if f"[{target_ver}]" in heading or heading.startswith(target_ver) or f"v{target_ver}" in heading:
                chosen_lines = body
                break

    if chosen_lines is None:
        chosen_lines = sections[0][1]

    return "\n".join(chosen_lines).strip()


def fetch_latest_changelog(version: str = "", branch: str = DEFAULT_BRANCH) -> str:
    """Fetch release notes for the given version from GitHub or local CHANGELOG.md fallback."""
    try:
        req = urllib.request.Request(
            get_repo_changelog_url(branch),
            headers={"User-Agent": "AsuraShell/UpdateCheck"},
        )
        with urllib.request.urlopen(req, timeout=4) as resp:
            content = resp.read().decode("utf-8", errors="replace")
            notes = extract_changelog_section(content, version)
            if notes:
                return notes
    except Exception:
        pass

    local_changelog = Path(__file__).resolve().parent.parent.parent / "CHANGELOG.md"
    if local_changelog.is_file():
        try:
            return extract_changelog_section(local_changelog.read_text(encoding="utf-8"), version)
        except Exception:
            pass

    return ""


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


def get_remote_commit(branch: str = DEFAULT_BRANCH) -> str:
    """Query latest commit SHA for the given branch from GitHub without requiring a local git repo."""
    branch = validate_branch_name(branch)
    if shutil.which("git"):
        try:
            res = subprocess.run(
                ["git", "ls-remote", REPO_GIT_URL, f"refs/heads/{branch}"],
                capture_output=True, text=True, timeout=5
            )
            if res.returncode == 0 and res.stdout.strip():
                return res.stdout.strip().split()[0]
        except Exception:
            pass

    try:
        req = urllib.request.Request(
            get_repo_commit_api_url(branch),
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
    """Read local installed commit SHA from .asura_commit marker or git repo fallback."""
    marker = asura_dir / ".asura_commit"
    if marker.exists():
        try:
            sha = marker.read_text().strip()
            if sha:
                return sha
        except Exception:
            pass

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

    return ""


def check_update(asura_dir: Path, force: bool = False, branch: str | None = None) -> dict:
    """Check if a new version is available, with 24h caching for performance."""
    cache_file = Path.home() / ".cache/asura/update_check.json"
    cache_file.parent.mkdir(parents=True, exist_ok=True)

    active_branch = get_configured_branch(asura_dir, explicit_branch=branch)
    current_ver = read_version_file(asura_dir / "VERSION") or __version__
    has_backup, backup_ver = get_backup_info()

    # 1. Check cache (24 hours = 86400 seconds), invalidated on branch change
    if not force and cache_file.exists():
        try:
            cached = json.loads(cache_file.read_text())
            if (
                time.time() - cached.get("timestamp", 0) < 86400
                and cached.get("branch", DEFAULT_BRANCH) == active_branch
            ):
                cached["branch"] = active_branch
                cached["current_version"] = current_ver
                cached["has_backup"] = has_backup
                cached["backup_version"] = backup_ver
                cached.setdefault("release_notes", "")
                return cached
        except Exception:
            pass

    # 2. Query latest version
    latest_ver = current_ver
    update_available = False
    fetched = False

    try:
        req = urllib.request.Request(
            get_repo_version_url(active_branch),
            headers={"User-Agent": "AsuraShell/UpdateCheck"},
        )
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
            remote_hash = get_remote_commit(active_branch)
            local_hash = get_local_commit(asura_dir)
            if remote_hash:
                fetched = True
            if local_hash and remote_hash and local_hash != remote_hash:
                update_available = True
    except Exception:
        pass

    release_notes = fetch_latest_changelog(latest_ver, branch=active_branch) if fetched else ""

    result = {
        "timestamp": time.time(),
        "branch": active_branch,
        "current_version": current_ver,
        "latest_version": latest_ver,
        "update_available": update_available,
        "has_backup": has_backup,
        "backup_version": backup_ver,
        "release_notes": release_notes,
    }

    if fetched:
        try:
            cache_file.write_text(json.dumps(result, indent=2))
        except Exception:
            pass

    return result


def safe_extract_tar(tar: tarfile.TarFile, dest: Path, subdirs: tuple[str, ...] | None = None) -> None:
    """Safely extract tar archive (optionally filtered to specific repo subdirs) verifying all members stay inside dest."""
    dest_resolved = dest.resolve()
    selected_members: list[tarfile.TarInfo] = []

    for member in tar.getmembers():
        if subdirs is not None:
            parts = [p for p in member.name.split("/") if p and p != "."]
            if len(parts) < 2 or parts[1].lower() not in subdirs:
                continue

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

        selected_members.append(member)

    tar.extractall(dest_resolved, members=selected_members)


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
    """Recursively synchronize src into dst, removing obsolete files while preserving git/commit/branch state."""
    preserve_names = {".git", ".asura_commit", ".asura_branch"} if _is_root else set()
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


def _load_migrations_module(asura_dir: Path):
    """Load cli/migrations.py directly from disk, bypassing stale importlib caches."""
    candidates = [
        asura_dir / "cli" / "migrations.py",
        Path(__file__).resolve().parent / "migrations.py",
    ]
    for migrations_path in candidates:
        if not migrations_path.is_file():
            continue
        importlib.invalidate_caches()
        spec = importlib.util.spec_from_file_location("asura_migrations", str(migrations_path))
        if spec and spec.loader:
            mod = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(mod)
            return mod
    return None


def _emit_progress(enabled: bool, stage: str, progress: float, message: str) -> None:
    """Emit a structured JSON progress line when --progress-json is active."""
    if not enabled:
        return
    payload = {
        "event": "progress",
        "stage": stage,
        "progress": round(max(0.0, min(1.0, float(progress))), 4),
        "message": message,
    }
    print(json.dumps(payload), flush=True)


def post_update_fixups(
    asura_dir: Path,
    remote_commit: str = "",
    home_dir: Path | None = None,
    run_system_hooks: bool = True,
    branch: str = "",
    progress_json: bool = False,
) -> None:
    """Restore script permissions, run config migrations, check deps, refresh symlinks, and reload Hyprland."""
    home = home_dir or Path.home()

    if remote_commit:
        try:
            (asura_dir / ".asura_commit").write_text(remote_commit.strip() + "\n")
        except Exception:
            pass

    if branch:
        try:
            (asura_dir / ".asura_branch").write_text(validate_branch_name(branch) + "\n")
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

    # Run versioned user config migrations
    _emit_progress(progress_json, "migrating", 0.88, "Running configuration migrations...")
    asura_migrations = None
    try:
        asura_migrations = _load_migrations_module(asura_dir)
        if asura_migrations is not None:
            applied = asura_migrations.run_config_migrations(home / ".config/asura/config.json")
            for note in applied:
                print(f"  ✓ Config migrated ({note})")
    except Exception as e:
        print(f"Notice: Could not run config migrations: {e}", file=sys.stderr)
        asura_migrations = None

    cache_file = home / ".cache/asura/update_check.json"
    if cache_file.exists():
        try:
            cache_file.unlink()
        except OSError:
            pass

    if not run_system_hooks:
        _emit_progress(progress_json, "migrating", 0.96, "Finalizing update...")
        return

    # Attempt optional native C++ Asura.Liquid plugin build (non-fatal; falls back to QML ShaderEffect)
    plugin_build_script = asura_dir / "plugin" / "build.sh"
    if plugin_build_script.exists() and shutil.which("cmake"):
        _emit_progress(progress_json, "migrating", 0.92, "Building native liquid engine...")
        try:
            plugin_build_script.chmod(0o755)
            res = subprocess.run(
                ["bash", str(plugin_build_script), str(asura_dir / "Shell/quickshell/Asura/Liquid")],
                capture_output=True, text=True, timeout=90, check=False
            )
            if res.returncode == 0:
                print("  ✓ Built native Asura.Liquid C++ plugin")
        except Exception:
            pass

    # Check runtime dependencies and notify user if anything new is missing
    if asura_migrations is not None:
        try:
            dep_info = asura_migrations.check_missing_dependencies()
            if dep_info.get("missing"):
                missing_str = ", ".join(dep_info["missing"])
                hint = dep_info.get("install_hint", "")
                print(f"Notice: Missing runtime dependencies ({missing_str}).", file=sys.stderr)
                if hint:
                    print(f"        Install with: {hint}", file=sys.stderr)
                if shutil.which("notify-send") and (os.environ.get("WAYLAND_DISPLAY") or os.environ.get("DISPLAY")):
                    subprocess.run(
                        [
                            "notify-send",
                            "-i", "system-software-update",
                            "Asura Shell — Missing Dependencies",
                            f"Missing: {missing_str}\n{hint}",
                        ],
                        capture_output=True, text=True, timeout=3, check=False
                    )
        except Exception:
            pass

    if shutil.which("hyprctl") and os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"):
        _emit_progress(progress_json, "migrating", 0.96, "Reloading Hyprland rules...")
        try:
            subprocess.run(["hyprctl", "reload"], capture_output=True, text=True, timeout=5, check=False)
        except Exception:
            pass


def update_from_tarball(asura_dir: Path, branch: str = DEFAULT_BRANCH, progress_json: bool = False) -> bool:
    """Download latest archive for the given branch from GitHub and sync Asura-shell into asura_dir."""
    try:
        branch = validate_branch_name(branch)
        _emit_progress(progress_json, "preparing", 0.05, f"Preparing update ({branch})...")
        with tempfile.TemporaryDirectory(prefix="asura-update-") as tmp_dir:
            tmp_path = Path(tmp_dir)
            archive_path = tmp_path / "repo.tar.gz"
            extract_dir = tmp_path / "extracted"
            extract_dir.mkdir(parents=True, exist_ok=True)

            _emit_progress(progress_json, "downloading", 0.10, "Downloading Asura Shell package...")
            req = urllib.request.Request(
                get_repo_tarball_url(branch),
                headers={"User-Agent": "AsuraShell/Updater"},
            )
            with urllib.request.urlopen(req, timeout=30) as resp:
                total_bytes = 0
                try:
                    hdr = resp.headers.get("Content-Length") if getattr(resp, "headers", None) else None
                    total_bytes = int(hdr) if hdr else 0
                except Exception:
                    total_bytes = 0

                downloaded = 0
                last_emit = 0.10
                with open(archive_path, "wb") as fh:
                    while True:
                        chunk = resp.read(65536)
                        if not chunk:
                            break
                        fh.write(chunk)
                        downloaded += len(chunk)
                        if total_bytes > 0:
                            frac = min(1.0, downloaded / total_bytes)
                            cur = 0.10 + frac * 0.35
                            if cur - last_emit >= 0.03 or frac >= 1.0:
                                pct = int(round(frac * 100))
                                _emit_progress(progress_json, "downloading", cur, f"Downloading package ({pct}%)...")
                                last_emit = cur
                        else:
                            # Smooth asymptotic progress when GitHub sends chunked transfer without Content-Length
                            est = 1.0 - (1.0 / (1.0 + downloaded / 1_800_000.0))
                            cur = 0.10 + est * 0.34
                            if cur - last_emit >= 0.04:
                                mb = downloaded / 1_048_576.0
                                _emit_progress(progress_json, "downloading", cur, f"Downloading package ({mb:.1f} MB)...")
                                last_emit = cur

            _emit_progress(progress_json, "extracting", 0.48, "Extracting update archive...")
            with tarfile.open(archive_path, "r:gz") as tar:
                safe_extract_tar(tar, extract_dir, subdirs=("asura-shell",))

            shell_src = None
            for root_candidate in extract_dir.iterdir():
                if not root_candidate.is_dir():
                    continue
                for name in ("Asura-shell", "Asura-Shell"):
                    candidate = root_candidate / name
                    if validate_shell_tree(candidate):
                        shell_src = candidate
                        break
                if shell_src is not None:
                    break

            if shell_src is None:
                _emit_progress(progress_json, "error", 0.55, "Archive does not contain a valid Asura-shell.")
                print("Error: Extracted archive does not contain a valid Asura-shell.", file=sys.stderr)
                return False

            _emit_progress(progress_json, "backup", 0.64, "Creating rollback snapshot...")
            create_backup(asura_dir)

            _emit_progress(progress_json, "syncing", 0.74, "Syncing Asura Shell files...")
            sync_tree(shell_src, asura_dir)

            _emit_progress(progress_json, "migrating", 0.85, "Applying permissions & migrations...")
            remote_commit = get_remote_commit(branch)
            post_update_fixups(asura_dir, remote_commit, branch=branch, progress_json=progress_json)
            _emit_progress(progress_json, "complete", 1.0, "Update installed successfully!")
            return True
    except Exception as e:
        _emit_progress(progress_json, "error", 0.0, f"Update error: {e}")
        print(f"Update error: {e}", file=sys.stderr)
        return False


def update(args):
    asura_dir = Path.home() / ".local/share/asura"

    try:
        branch = get_configured_branch(asura_dir, explicit_branch=getattr(args, "branch", None))
    except ValueError as e:
        print(f"Error: {e}", file=sys.stderr)
        return False

    # Check only flag (works with or without .git)
    if getattr(args, "check", False):
        info = check_update(asura_dir, force=getattr(args, "force", False), branch=branch)
        if getattr(args, "json", False):
            print(json.dumps(info))
        else:
            if info.get("branch") and info["branch"] != DEFAULT_BRANCH:
                print(f"Branch:          {info['branch']}")
            print(f"Current version: {info['current_version']}")
            print(f"Latest version:  {info['latest_version']}")
            print(f"Update available: {'Yes' if info['update_available'] else 'No'}")
            if info.get("has_backup"):
                print(f"Backup available: v{info.get('backup_version') or 'unknown'}")
        return True

    progress_json = bool(getattr(args, "progress_json", False))
    if not progress_json:
        if branch != DEFAULT_BRANCH:
            print(f"Updating Asura Shell (branch: {branch})...")
        else:
            print("Updating Asura Shell...")
    asura_dir.mkdir(parents=True, exist_ok=True)

    if progress_json:
        updated = update_from_tarball(asura_dir, branch=branch, progress_json=True)
    else:
        updated = update_from_tarball(asura_dir, branch=branch)

    if updated:
        if not progress_json:
            print("✓ Asura Shell updated successfully!")
        if not getattr(args, "no_reload", False):
            reload(args)
        return True

    print("Error: Could not update Asura Shell.", file=sys.stderr)
    return False


def rollback(args, home_dir: Path | None = None, run_system_hooks: bool = True) -> bool:
    """Restore the previous Asura Shell installation from backup."""
    home = home_dir or Path.home()
    asura_dir = home / ".local/share/asura"
    backup_dir = home / ".local/share/asura-backup"
    progress_json = bool(getattr(args, "progress_json", False))

    if not validate_shell_tree(backup_dir):
        _emit_progress(progress_json, "error", 0.0, "No valid backup available to restore.")
        print("Error: No valid backup available to restore.", file=sys.stderr)
        return False

    backup_ver = read_version_file(backup_dir / "VERSION") or "unknown"
    _emit_progress(progress_json, "preparing", 0.12, f"Preparing restore of v{backup_ver}...")
    if not progress_json:
        print(f"Restoring Asura Shell from backup (v{backup_ver})...")

    _emit_progress(progress_json, "syncing", 0.42, f"Restoring files from v{backup_ver} backup...")
    sync_tree(backup_dir, asura_dir)
    backup_commit_file = backup_dir / ".asura_commit"
    target_commit_file = asura_dir / ".asura_commit"
    backup_commit = ""
    if backup_commit_file.is_file():
        backup_commit = backup_commit_file.read_text().strip()
        target_commit_file.write_text(backup_commit + "\n")
    elif target_commit_file.exists():
        try:
            target_commit_file.unlink()
        except OSError:
            pass

    backup_branch_file = backup_dir / ".asura_branch"
    target_branch_file = asura_dir / ".asura_branch"
    backup_branch = ""
    if backup_branch_file.is_file():
        backup_branch = backup_branch_file.read_text().strip()
        target_branch_file.write_text(backup_branch + "\n")
    elif target_branch_file.exists():
        try:
            target_branch_file.unlink()
        except OSError:
            pass

    post_update_fixups(asura_dir, backup_commit, home_dir=home, run_system_hooks=run_system_hooks, branch=backup_branch, progress_json=progress_json)
    _emit_progress(progress_json, "complete", 1.0, f"Restored Asura Shell v{backup_ver}!")
    if not progress_json:
        print(f"✓ Restored Asura Shell v{backup_ver}!")
    if not getattr(args, "no_reload", False):
        reload(args)
    return True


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
    p_update.add_argument("--progress-json", action="store_true", help="Emit newline-delimited JSON progress events")
    p_update.add_argument("--branch", default=None, help="Git branch to track and update from (persists on update)")
    p_update.set_defaults(func=update)

    p_rollback = subparsers.add_parser("rollback", help="Restore previous Asura shell version from backup")
    p_rollback.add_argument("--no-reload", action="store_true", help="Do not restart shell after restoring")
    p_rollback.add_argument("--progress-json", action="store_true", help="Emit newline-delimited JSON progress events")
    p_rollback.set_defaults(func=rollback)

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
