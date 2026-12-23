#!/usr/bin/env python3
"""Unit tests for the ASURA Shell CLI updater, backup/rollback, migrations, and changelog."""

import io
import json
import os
import stat
import subprocess
import sys
import tarfile
import tempfile
import unittest
from argparse import Namespace
from pathlib import Path
from unittest import mock

REPO_ROOT = Path(__file__).resolve().parent.parent
CLI_DIR = REPO_ROOT / "Asura-shell" / "cli"
sys.path.insert(0, str(CLI_DIR))

import main as asura_cli
import migrations as asura_migrations


def _create_mock_shell_tree(root: Path, version: str, marker_file: str | None = None) -> None:
    (root / "cli").mkdir(parents=True, exist_ok=True)
    (root / "Shell/quickshell/Services").mkdir(parents=True, exist_ok=True)
    (root / "hypr/scripts").mkdir(parents=True, exist_ok=True)
    (root / "VERSION").write_text(f"{version}\n", encoding="utf-8")
    (root / "Shell/quickshell/shell.qml").write_text("// mock shell\n", encoding="utf-8")
    (root / "cli/main.py").write_text("#!/usr/bin/env python3\n", encoding="utf-8")
    (root / "cli/migrations.py").write_text("#!/usr/bin/env python3\n", encoding="utf-8")
    (root / "Shell/quickshell/Services/brightness_watcher.py").write_text("#!/usr/bin/env python3\n", encoding="utf-8")
    (root / "hypr/scripts/gamemode.sh").write_text("#!/usr/bin/env bash\n", encoding="utf-8")
    if marker_file:
        (root / marker_file).write_text("marker\n", encoding="utf-8")


class UpdaterTestCase(unittest.TestCase):
    def test_safe_extract_tar_rejects_traversal_and_symlinks(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            extract_dir = root / "extract"
            extract_dir.mkdir()

            bad_tar = root / "traversal.tar.gz"
            with tarfile.open(bad_tar, "w:gz") as tf:
                info = tarfile.TarInfo("../evil.txt")
                data = b"pwn"
                info.size = len(data)
                tf.addfile(info, io.BytesIO(data))

            with tarfile.open(bad_tar, "r:gz") as tf:
                with self.assertRaises(ValueError):
                    asura_cli.safe_extract_tar(tf, extract_dir)

            sym_tar = root / "symlink.tar.gz"
            with tarfile.open(sym_tar, "w:gz") as tf:
                info = tarfile.TarInfo("sub/escape")
                info.type = tarfile.SYMTYPE
                info.linkname = "../../outside"
                tf.addfile(info)

            with tarfile.open(sym_tar, "r:gz") as tf:
                with self.assertRaises(ValueError):
                    asura_cli.safe_extract_tar(tf, extract_dir)

            # External symlinks in dotfiles/ must be skipped when filtering to Asura-shell
            repo_tar = root / "repo.tar.gz"
            with tarfile.open(repo_tar, "w:gz") as tf:
                ext_sym = tarfile.TarInfo("ASURA-linux-main/dotfiles/gtk-4.0/assets")
                ext_sym.type = tarfile.SYMTYPE
                ext_sym.linkname = "/usr/share/themes/adw-gtk3-dark/gtk-4.0/assets"
                tf.addfile(ext_sym)

                ver_info = tarfile.TarInfo("ASURA-linux-main/Asura-shell/VERSION")
                ver_data = b"1.0.2\n"
                ver_info.size = len(ver_data)
                tf.addfile(ver_info, io.BytesIO(ver_data))

            with tarfile.open(repo_tar, "r:gz") as tf:
                asura_cli.safe_extract_tar(tf, extract_dir, subdirs=("asura-shell",))

            self.assertTrue((extract_dir / "ASURA-linux-main/Asura-shell/VERSION").is_file())
            self.assertFalse((extract_dir / "ASURA-linux-main/dotfiles/gtk-4.0/assets").exists())

    def test_sync_tree_backup_and_rollback(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            fake_home = root / "home"
            asura_dir = fake_home / ".local/share/asura"
            _create_mock_shell_tree(asura_dir, "1.0.1", marker_file="old_only.txt")
            (asura_dir / ".asura_commit").write_text("oldsha111\n", encoding="utf-8")
            (asura_dir / ".asura_branch").write_text("main\n", encoding="utf-8")

            backup_dir = asura_cli.create_backup(asura_dir, home_dir=fake_home)
            self.assertIsNotNone(backup_dir)
            has_bk, bk_ver = asura_cli.get_backup_info(home_dir=fake_home)
            self.assertTrue(has_bk)
            self.assertEqual(bk_ver, "1.0.1")

            new_src = root / "new_src"
            _create_mock_shell_tree(new_src, "1.0.2", marker_file="new_only.txt")
            asura_cli.sync_tree(new_src, asura_dir)
            self.assertEqual((asura_dir / ".asura_branch").read_text().strip(), "main")
            asura_cli.post_update_fixups(
                asura_dir, "newsha222", home_dir=fake_home, run_system_hooks=False, branch="dev"
            )

            self.assertEqual((asura_dir / "VERSION").read_text().strip(), "1.0.2")
            self.assertFalse((asura_dir / "old_only.txt").exists())
            self.assertTrue((asura_dir / "new_only.txt").exists())
            self.assertEqual((asura_dir / ".asura_commit").read_text().strip(), "newsha222")
            self.assertEqual((asura_dir / ".asura_branch").read_text().strip(), "dev")
            for script in (
                asura_dir / "cli/main.py",
                asura_dir / "Shell/quickshell/Services/brightness_watcher.py",
                asura_dir / "hypr/scripts/gamemode.sh",
            ):
                self.assertTrue(script.stat().st_mode & stat.S_IXUSR)

            ok = asura_cli.rollback(Namespace(no_reload=True), home_dir=fake_home, run_system_hooks=False)
            self.assertTrue(ok)
            self.assertEqual((asura_dir / "VERSION").read_text().strip(), "1.0.1")
            self.assertTrue((asura_dir / "old_only.txt").exists())
            self.assertFalse((asura_dir / "new_only.txt").exists())
            self.assertEqual((asura_dir / ".asura_commit").read_text().strip(), "oldsha111")
            self.assertEqual((asura_dir / ".asura_branch").read_text().strip(), "main")

    def test_config_migrations_preserve_user_preferences(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            cfg_path = Path(td) / "config.json"
            cfg_path.write_text(
                json.dumps({"generalRadius": 10, "autoUpdate": False, "motionSpeed": 1.5, "launcherPosition": "default"}),
                encoding="utf-8",
            )

            applied = asura_migrations.run_config_migrations(cfg_path)
            self.assertEqual(len(applied), 4)
            migrated = json.loads(cfg_path.read_text(encoding="utf-8"))
            self.assertEqual(migrated["configVersion"], asura_migrations.CURRENT_CONFIG_VERSION)
            self.assertEqual(migrated["generalRadius"], 10)
            self.assertFalse(migrated["autoUpdate"])
            self.assertEqual(migrated["motionSpeed"], 1.5)
            self.assertEqual(migrated["launcherPosition"], "bottom")
            self.assertEqual(migrated["launcherMode"], "default")
            self.assertTrue(migrated["workspacesFollowBarRadius"])
            self.assertTrue(migrated["barLiquidPhysicsEnabled"])
            self.assertAlmostEqual(migrated["barLiquidIntensity"], 0.06)
            self.assertTrue(migrated["barOrganicOutlineEnabled"])
            self.assertFalse(migrated["reduceMotion"])

            # Running a second time must be idempotent
            self.assertEqual(asura_migrations.run_config_migrations(cfg_path), [])

            # Explicit center choice preserved and legacy zen mode decoupled into center + zen
            cfg_center = Path(td) / "config_center.json"
            cfg_center.write_text(json.dumps({"configVersion": 2, "launcherPosition": "center"}), encoding="utf-8")
            asura_migrations.run_config_migrations(cfg_center)
            migrated_center = json.loads(cfg_center.read_text(encoding="utf-8"))
            self.assertEqual(migrated_center["launcherPosition"], "center")
            self.assertEqual(migrated_center["launcherMode"], "default")

            cfg_zen = Path(td) / "config_zen.json"
            cfg_zen.write_text(json.dumps({"configVersion": 3, "launcherPosition": "zen mode"}), encoding="utf-8")
            asura_migrations.run_config_migrations(cfg_zen)
            migrated_zen = json.loads(cfg_zen.read_text(encoding="utf-8"))
            self.assertEqual(migrated_zen["launcherPosition"], "center")
            self.assertEqual(migrated_zen["launcherMode"], "zen")

    def test_post_update_fixups_loads_newly_synced_migrations(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            fake_home = Path(td)
            asura_dir = fake_home / ".local/share/asura"
            _create_mock_shell_tree(asura_dir, "1.0.2")
            (asura_dir / "cli/migrations.py").write_text(
                (CLI_DIR / "migrations.py").read_text(encoding="utf-8"),
                encoding="utf-8",
            )
            cfg_path = fake_home / ".config/asura/config.json"
            cfg_path.parent.mkdir(parents=True, exist_ok=True)
            cfg_path.write_text(json.dumps({"generalRadius": 20}), encoding="utf-8")

            asura_cli.post_update_fixups(asura_dir, "abc1234", home_dir=fake_home, run_system_hooks=False)
            migrated = json.loads(cfg_path.read_text(encoding="utf-8"))
            self.assertEqual(migrated["configVersion"], asura_migrations.CURRENT_CONFIG_VERSION)
            self.assertEqual(migrated["generalRadius"], 20)
            self.assertTrue(migrated["workspacesFollowBarRadius"])
            self.assertTrue(migrated["barLiquidPhysicsEnabled"])

    def test_extract_changelog_section(self) -> None:
        sample = "# Changelog\n\n## [1.0.2] - 2026-12-01\n- New updater\n\n## [1.0.1] - 2026-11-30\n- Power fix\n"
        self.assertEqual(asura_cli.extract_changelog_section(sample, "1.0.2"), "- New updater")
        self.assertEqual(asura_cli.extract_changelog_section(sample, "1.0.1"), "- Power fix")
        self.assertEqual(asura_cli.extract_changelog_section(sample, ""), "- New updater")

    def test_cli_update_check_json_without_git(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            fake_home = Path(td)
            asura_dir = fake_home / ".local/share/asura"
            _create_mock_shell_tree(asura_dir, "1.0.2")

            env = dict(os.environ, HOME=str(fake_home))
            res = subprocess.run(
                [sys.executable, str(CLI_DIR / "main.py"), "update", "--check", "--json", "--force"],
                capture_output=True, text=True, env=env,
            )
            self.assertEqual(res.returncode, 0, msg=res.stderr)
            payload = json.loads(res.stdout)
            self.assertEqual(payload["current_version"], "1.0.2")
            self.assertIn("update_available", payload)
            self.assertIn("has_backup", payload)
            self.assertIn("release_notes", payload)

    def test_update_ignores_legacy_git_repo_and_prefers_commit_marker(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            fake_home = Path(td)
            asura_dir = fake_home / ".local/share/asura"
            _create_mock_shell_tree(asura_dir, "1.0.0")

            # Simulate a legacy .git repo in ~/.local/share/asura
            subprocess.run(["git", "init", str(asura_dir)], check=True, capture_output=True)
            subprocess.run(["git", "-C", str(asura_dir), "config", "user.email", "test@example.com"], check=True, capture_output=True)
            subprocess.run(["git", "-C", str(asura_dir), "config", "user.name", "Test"], check=True, capture_output=True)
            subprocess.run(["git", "-C", str(asura_dir), "remote", "add", "origin", "https://example.com/old.git"], check=True, capture_output=True)
            subprocess.run(["git", "-C", str(asura_dir), "add", "VERSION"], check=True, capture_output=True)
            subprocess.run(["git", "-C", str(asura_dir), "commit", "-m", "legacy"], check=True, capture_output=True)

            (asura_dir / ".asura_commit").write_text("freshsha999\n", encoding="utf-8")
            self.assertEqual(asura_cli.get_local_commit(asura_dir), "freshsha999")

            with mock.patch.object(asura_cli.Path, "home", return_value=fake_home), \
                 mock.patch.object(asura_cli, "update_from_tarball", return_value=True) as mock_tarball:
                ok = asura_cli.update(Namespace(check=False, force=False, json=False, no_reload=True, branch=None))
                self.assertTrue(ok)
                mock_tarball.assert_called_once_with(asura_dir, branch="main")

    def test_branch_validation_and_urls(self) -> None:
        self.assertEqual(asura_cli.validate_branch_name("main"), "main")
        self.assertEqual(asura_cli.validate_branch_name(" dev "), "dev")
        self.assertEqual(asura_cli.validate_branch_name("feat/new-bar_1.0"), "feat/new-bar_1.0")

        for bad in ("", "   ", "../evil", "a..b", "has space", "-leading", "/leading", "trailing/", "a?b"):
            with self.assertRaises(ValueError, msg=f"Should reject {bad!r}"):
                asura_cli.validate_branch_name(bad)

        self.assertTrue(asura_cli.get_repo_tarball_url("dev").endswith("/archive/refs/heads/dev.tar.gz"))
        self.assertIn("/dev/Asura-shell/VERSION", asura_cli.get_repo_version_url("dev"))
        self.assertIn("/dev/CHANGELOG.md", asura_cli.get_repo_changelog_url("dev"))
        self.assertTrue(asura_cli.get_repo_commit_api_url("feat/x").endswith("/commits/feat/x"))

    def test_branch_resolution_precedence(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            asura_dir = Path(td)
            with mock.patch.dict(os.environ, {}, clear=True):
                self.assertEqual(asura_cli.get_configured_branch(asura_dir), "main")

                (asura_dir / ".asura_branch").write_text("dev\n", encoding="utf-8")
                self.assertEqual(asura_cli.get_configured_branch(asura_dir), "dev")

                os.environ["ASURA_BRANCH"] = "beta"
                self.assertEqual(asura_cli.get_configured_branch(asura_dir), "beta")

                self.assertEqual(asura_cli.get_configured_branch(asura_dir, explicit_branch="exp"), "exp")

    def test_check_update_cache_invalidates_on_branch_change(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            fake_home = Path(td)
            asura_dir = fake_home / ".local/share/asura"
            _create_mock_shell_tree(asura_dir, "1.0.2")

            cache_file = fake_home / ".cache/asura/update_check.json"
            cache_file.parent.mkdir(parents=True, exist_ok=True)
            cache_file.write_text(
                json.dumps({
                    "timestamp": 9999999999.0,
                    "branch": "main",
                    "current_version": "1.0.2",
                    "latest_version": "1.0.2",
                    "update_available": False,
                    "release_notes": "cached-main",
                }),
                encoding="utf-8",
            )

            class _FakeResp:
                def __init__(self, body: bytes) -> None:
                    self._body = body
                def __enter__(self):
                    return self
                def __exit__(self, *exc):
                    return False
                def read(self) -> bytes:
                    return self._body

            with mock.patch.object(asura_cli.Path, "home", return_value=fake_home), \
                 mock.patch.object(asura_cli.urllib.request, "urlopen", return_value=_FakeResp(b"1.1.0-dev\n")) as mock_open, \
                 mock.patch.object(asura_cli, "fetch_latest_changelog", return_value="- Dev note"):
                # Same branch -> cache hit (no network call)
                cached_res = asura_cli.check_update(asura_dir, force=False, branch="main")
                self.assertEqual(cached_res["branch"], "main")
                self.assertEqual(cached_res["release_notes"], "cached-main")
                mock_open.assert_not_called()

                # Different branch -> bypasses cache and queries dev
                dev_res = asura_cli.check_update(asura_dir, force=False, branch="dev")
                self.assertEqual(dev_res["branch"], "dev")
                self.assertEqual(dev_res["latest_version"], "1.1.0-dev")
                self.assertTrue(dev_res["update_available"])
                mock_open.assert_called_once()
                # Checking --branch dev must NOT create .asura_branch
                self.assertFalse((asura_dir / ".asura_branch").exists())

    def test_cli_update_check_json_includes_branch_without_persisting(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            fake_home = Path(td)
            asura_dir = fake_home / ".local/share/asura"
            _create_mock_shell_tree(asura_dir, "1.0.2")

            env = dict(os.environ, HOME=str(fake_home))
            env.pop("ASURA_BRANCH", None)
            res = subprocess.run(
                [sys.executable, str(CLI_DIR / "main.py"), "update", "--check", "--json", "--force", "--branch", "dev"],
                capture_output=True, text=True, env=env,
            )
            self.assertEqual(res.returncode, 0, msg=res.stderr)
            payload = json.loads(res.stdout)
            self.assertEqual(payload["branch"], "dev")
            self.assertFalse((asura_dir / ".asura_branch").exists())

    def test_rollback_progress_json_emits_monotonic_events(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            fake_home = Path(td)
            asura_dir = fake_home / ".local/share/asura"
            _create_mock_shell_tree(asura_dir, "1.1.0")
            asura_cli.create_backup(asura_dir, home_dir=fake_home)
            _create_mock_shell_tree(asura_dir, "1.1.1")

            from types import SimpleNamespace
            args = SimpleNamespace(no_reload=True, progress_json=True)
            buf = io.StringIO()
            with mock.patch("sys.stdout", buf):
                ok = asura_cli.rollback(args, home_dir=fake_home, run_system_hooks=False)

            self.assertTrue(ok)
            events = [json.loads(line) for line in buf.getvalue().splitlines() if line.strip().startswith("{")]
            self.assertGreaterEqual(len(events), 3)
            progresses = [e["progress"] for e in events]
            self.assertEqual(progresses, sorted(progresses))
            self.assertEqual(events[-1]["stage"], "complete")
            self.assertEqual(events[-1]["progress"], 1.0)

    def test_update_overlay_wiring_and_silent_auto_update(self) -> None:
        qs_dir = REPO_ROOT / "Asura-shell" / "Shell" / "quickshell"
        svc_src = (qs_dir / "Services" / "UpdateService.qml").read_text(encoding="utf-8")
        shell_src = (qs_dir / "shell.qml").read_text(encoding="utf-8")
        rules_src = (REPO_ROOT / "Asura-shell" / "hypr" / "hyprland" / "rules.lua").read_text(encoding="utf-8")

        self.assertTrue((qs_dir / "Modules" / "UpdateOverlay.qml").is_file())
        self.assertTrue((qs_dir / "Modules" / "UpdateOverlayContent.qml").is_file())
        self.assertTrue((qs_dir / "UpdateBridge" / "shell.qml").is_file())
        self.assertTrue((qs_dir / "Shaders" / "liquid_update_curtain.frag.qsb").is_file())
        # Auto-updates must remain silent and never trigger the fullscreen overlay
        self.assertIn("if (isAuto)", svc_src)
        self.assertIn("root.interactiveUpdateActive = false;", svc_src)
        self.assertIn("--progress-json", svc_src)
        self.assertIn("UpdateBridge/shell.qml", svc_src)
        self.assertIn("update_bridge_state.json", svc_src)
        self.assertIn("UpdateOverlay", shell_src)
        self.assertIn('target: "updater"', shell_src)
        self.assertIn("asura-update-overlay", rules_src)


if __name__ == "__main__":
    unittest.main()
