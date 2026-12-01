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

            backup_dir = asura_cli.create_backup(asura_dir, home_dir=fake_home)
            self.assertIsNotNone(backup_dir)
            has_bk, bk_ver = asura_cli.get_backup_info(home_dir=fake_home)
            self.assertTrue(has_bk)
            self.assertEqual(bk_ver, "1.0.1")

            new_src = root / "new_src"
            _create_mock_shell_tree(new_src, "1.0.2", marker_file="new_only.txt")
            asura_cli.sync_tree(new_src, asura_dir)
            asura_cli.post_update_fixups(asura_dir, "newsha222", home_dir=fake_home, run_system_hooks=False)

            self.assertEqual((asura_dir / "VERSION").read_text().strip(), "1.0.2")
            self.assertFalse((asura_dir / "old_only.txt").exists())
            self.assertTrue((asura_dir / "new_only.txt").exists())
            self.assertEqual((asura_dir / ".asura_commit").read_text().strip(), "newsha222")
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

    def test_config_migrations_preserve_user_preferences(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            cfg_path = Path(td) / "config.json"
            cfg_path.write_text(json.dumps({"generalRadius": 10, "autoUpdate": False}), encoding="utf-8")

            applied = asura_migrations.run_config_migrations(cfg_path)
            self.assertEqual(len(applied), 1)
            migrated = json.loads(cfg_path.read_text(encoding="utf-8"))
            self.assertEqual(migrated["configVersion"], asura_migrations.CURRENT_CONFIG_VERSION)
            self.assertEqual(migrated["generalRadius"], 10)
            self.assertFalse(migrated["autoUpdate"])
            self.assertTrue(migrated["workspacesFollowBarRadius"])

            # Running a second time must be idempotent
            self.assertEqual(asura_migrations.run_config_migrations(cfg_path), [])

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
            self.assertEqual(migrated["configVersion"], 1)
            self.assertEqual(migrated["generalRadius"], 20)
            self.assertTrue(migrated["workspacesFollowBarRadius"])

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
                ok = asura_cli.update(Namespace(check=False, force=False, json=False, no_reload=True))
                self.assertTrue(ok)
                mock_tarball.assert_called_once_with(asura_dir)


if __name__ == "__main__":
    unittest.main()
