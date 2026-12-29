"""Regression tests for the one-time Codex config migration."""
from contextlib import redirect_stdout
from io import StringIO
import os
from pathlib import Path
import runpy
import stat
import tempfile
import tomllib
import unittest

SHARED = Path(__file__).resolve().parents[1] / "setup/shared"
migrate = runpy.run_path(str(SHARED / "migrate-codex.py"))["migrate"]


class MigrationTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.repo = self.root / "repo"
        self.repo.mkdir()
        (self.repo / ".git").mkdir()
        self.home = self.root / ".codex"
        self.home.mkdir()
        self.config = self.home / "config.toml"
        self.source = self.repo / "config.toml"
        self.defaults = SHARED / "codex-defaults.toml"
        self.active = self.root / "system.toml"
        self.original = self.defaults.read_bytes().replace(b'"low"', b'"medium"') + (
            b'screen_reader_detection_done = true\n# personal settings\n'
            b'[projects."local"]\ntrust_level = "trusted"\n'
            b'[mcp_servers.custom]\ncommand = "my-server"\n'
        )
        self.source.write_bytes(self.original)
        self.config.symlink_to(self.source)

    def migration(self, **options):
        migrate(self.home, self.active, self.defaults, self.root, self.repo, **options)

    def backups(self):
        return list(self.root.glob("codex-config-backup.*/config.toml"))

    def test_preview_activation_backup_overrides_and_retry(self):
        with redirect_stdout(StringIO()) as preview:
            self.migration()
        self.assertIn(f"{self.config} -> {self.source}", preview.getvalue())
        self.assertIn(f"Activate the matching {self.active}", preview.getvalue())
        with self.assertRaisesRegex(ValueError, "Activate"):
            self.migration(apply=True)
        self.assertTrue(self.config.is_symlink())
        self.assertEqual(self.backups(), [])
        self.active.write_bytes(self.defaults.read_bytes())
        original = self.original + b'enabled = true\n'
        self.source.write_bytes(original)  # A client wrote after preview.
        self.migration(apply=True)
        self.assertFalse(self.config.is_symlink())
        self.assertEqual(self.source.read_bytes(), original)
        result = self.config.read_bytes()
        self.assertIn(b"# personal settings", result)
        self.assertEqual(tomllib.loads(result.decode()), {
            "model_verbosity": "medium", "tui": {"screen_reader_detection_done": True},
            "projects": {"local": {"trust_level": "trusted"}},
            "mcp_servers": {"custom": {"command": "my-server", "enabled": True}},
        })
        backup, = self.backups()
        self.assertEqual(backup.read_bytes(), original)
        for path, mode in [(backup.parent, 0o700), (backup, 0o600), (self.config, 0o600)]:
            self.assertEqual(stat.S_IMODE(path.stat().st_mode), mode)
        inode = self.config.stat().st_ino
        self.migration(apply=True)
        self.assertEqual(self.config.stat().st_ino, inode)
        self.assertEqual(self.backups(), [backup])
        self.migration(restore=backup, apply=True)
        self.assertEqual(self.config.read_bytes(), original)

    def test_detach_before_pull(self):
        self.migration(detach_only=True, apply=True)
        self.assertFalse(self.config.is_symlink())
        self.assertEqual(self.config.read_bytes(), self.original)

    def test_restore_after_pull_removed_target_or_config(self):
        backup = self.root / "saved.toml"
        backup.write_bytes(self.original)
        self.source.unlink()
        self.migration(restore=backup)
        self.assertTrue(self.config.is_symlink())
        for dangling_link in (True, False):
            with self.subTest(dangling_link=dangling_link):
                self.assertEqual(self.config.is_symlink(), dangling_link)
                self.migration(restore=backup, apply=True)
                self.assertFalse(self.config.is_symlink())
                self.assertEqual(self.config.read_bytes(), self.original)
                self.assertEqual(stat.S_IMODE(self.config.stat().st_mode), 0o600)
                self.assertFalse(self.source.exists())
                self.assertEqual(self.backups(), [])
                self.config.unlink()

    def test_preserve_app_registrations_and_local_tui_override(self):
        local = (
            b'tui.animations = true\ntui.show_tooltips = false\n'
            b'[marketplaces.local]\nsource = "/installed/marketplace"\n'
            b'[plugins.local]\nenabled = true\n[desktop]\nmode = "local"\n'
            b'[mcp_servers.node_repl]\ncommand = "/installed/node_repl"\n'
            b'[mcp_servers.node_repl.env]\nNODE_REPL_NODE_PATH = "/installed/node"\n'
            b'[mcp_servers.cua_repl]\ncommand = "/installed/cua_repl"\n'
        )
        self.source.write_bytes(local)
        self.active.write_bytes(self.defaults.read_bytes())
        self.migration(apply=True)
        expected = tomllib.loads(local.decode())
        del expected["tui"]["show_tooltips"]
        self.assertEqual(tomllib.loads(self.config.read_text()), expected)
        self.assertEqual(self.source.read_bytes(), local)

    def test_refuse_parent_link_into_checkout(self):
        link = self.root / "linked-parent"
        link.symlink_to(self.repo)
        self.home = link / "codex"
        with self.assertRaisesRegex(ValueError, "outside the dotfiles checkout"):
            self.migration(detach_only=True, apply=True)
        self.assertEqual(self.source.read_bytes(), self.original)
        self.assertEqual(self.backups(), [])

    def test_folded_directory(self):
        self.config.unlink()
        self.home.rmdir()
        source_dir = self.repo / "codex"
        source_dir.mkdir()
        self.home.symlink_to(source_dir)
        (source_dir / "config.toml").write_bytes(self.original)
        (source_dir / "themes").mkdir()
        state = source_dir / "local-state"
        state.touch()
        with self.assertRaisesRegex(ValueError, "local state"):
            self.migration(detach_only=True, apply=True)
        self.assertTrue(self.home.is_symlink())
        self.assertEqual(self.backups(), [])
        state.unlink()
        self.migration(detach_only=True, apply=True)
        self.assertFalse(self.home.is_symlink())
        self.assertFalse(self.config.is_symlink())
        self.assertTrue(os.path.samefile(self.home / "themes", source_dir / "themes"))
        self.assertEqual((source_dir / "config.toml").read_bytes(), self.original)


if __name__ == "__main__":
    unittest.main()
