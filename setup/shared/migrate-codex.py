#!/usr/bin/env nix-shell
#! nix-shell -i python3 -I nixpkgs=flake:nixpkgs -p "python3.withPackages (p: [ p.tomlkit ])"
"""Detach the local Codex config after all clients have exited."""
import argparse
import os
from pathlib import Path
import stat
import tempfile

import tomlkit


def read_config(path):
    try:
        mode = path.stat().st_mode
    except FileNotFoundError:
        return None
    if not stat.S_ISREG(mode):
        raise ValueError(f"Expected a regular config at {path}")
    return path.read_bytes()


def migrate(home, system_config, defaults_file, backup_parent, repository, *, apply=False,
            detach_only=False, restore=None):
    config = home / "config.toml"
    folded = home.is_symlink()
    repository = repository.resolve()
    if any(p.resolve().is_relative_to(repository) for p in (home.parent, backup_parent)):
        raise ValueError("The destination and backup must be outside the dotfiles checkout.")
    if folded:
        # A Stow fold containing just the managed theme and config can be split
        # without touching the old directory or any of its files.
        print(f"Linked Codex directory: {home} -> {home.resolve(strict=True)}")
        extra = {p.name for p in home.iterdir()} - {"config.toml", "themes"}
        if extra:
            raise ValueError(f"Linked Codex directory also holds local state ({len(extra)} extra entries). "
                             "Stage the directory as documented in the README first.")
        print("Prepare a private directory and retain the theme link if present.")
    elif home.resolve().is_relative_to(repository):
        raise ValueError("The Codex directory resolves into the dotfiles checkout.")
    if config.is_symlink():
        print(f"Linked config: {config} -> {config.resolve()}")

    original = read_config(config)
    # A pull may already have removed the target of an old Stow link.
    if original is None and (restore is None or not home.is_dir()):
        raise ValueError(f"Expected an existing regular config at {config}")
    result = restore.read_bytes() if restore else original
    document = tomlkit.parse(result.decode())
    if not (detach_only or restore):
        template = defaults_file.read_bytes()
        if not system_config.is_file() or system_config.read_bytes() != template:
            message = f"Activate the matching {system_config} first."
            if apply:
                raise ValueError(message)
            print(message)
        expected = tomlkit.parse(template.decode())
        removed = []
        for table_name, defaults in [(None, expected), ("tui", expected.get("tui", {}))]:
            table = document if table_name is None else document.get(table_name)
            if not isinstance(table, dict):
                continue
            for key, value in defaults.items():
                if key == "tui" or key not in table:
                    continue
                actual = table[key]
                if type(actual) is type(value) and actual == value:
                    del table[key]
                    removed.append(f"{table_name}.{key}" if table_name else key)
        if removed:
            result = tomlkit.dumps(document).encode()
            print("Inherit from system:", ", ".join(removed))

    if (result == original and not (folded or config.is_symlink())
            and stat.S_IMODE(config.stat().st_mode) == 0o600):
        print("Already migrated.")
        return
    print(f"{'Replace' if apply else 'Would replace'} {config} with a private local file.")
    if not apply:
        return
    if original is not None:
        backup = Path(tempfile.mkdtemp(prefix="codex-config-backup.", dir=backup_parent))
        with (backup / "config.toml").open("xb") as stream:
            os.fchmod(stream.fileno(), 0o600)
            stream.write(original)
        print("Backup:", backup / "config.toml", flush=True)
    if read_config(config) != original:
        raise ValueError("Config changed during migration. Close clients and retry.")

    if folded:
        theme = home / "themes"
        with tempfile.TemporaryDirectory(dir=home.parent) as temp:
            local = Path(temp) / "local"
            local.mkdir(mode=0o700)
            if theme.exists() or theme.is_symlink():
                (local / "themes").symlink_to(theme.resolve(strict=True))
            write_local(local / "config.toml", result)
            # POSIX cannot rename a directory over a symlink. Keep the old
            # target intact and restore the link if the second rename fails.
            target = os.readlink(home)
            home.unlink()
            try:
                local.rename(home)
            except OSError:
                home.symlink_to(target)
                raise
    else:
        write_local(config, result)


def write_local(path, data):
    fd, filename = tempfile.mkstemp(dir=path.parent)
    temp = Path(filename)
    try:
        with os.fdopen(fd, "wb") as stream:
            stream.write(data)
        os.replace(temp, path)
    finally:
        temp.unlink(missing_ok=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", action="store_true", help="write changes (default: preview)")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--detach-only", action="store_true", help="keep every preference before pulling")
    mode.add_argument("--restore", type=Path, metavar="BACKUP", help="restore a saved local config")
    args = parser.parse_args()
    directory = Path(__file__).resolve().parent
    # Before a pull, the helper can be extracted from Git and run from ~/dotfiles.
    repository = directory.parent.parent if directory.name == "shared" else Path.cwd()
    try:
        migrate(Path(os.environ.get("CODEX_HOME") or Path.home() / ".codex"),
                Path("/etc/codex/config.toml"), directory / "codex-defaults.toml",
                Path.home(), repository, **vars(args))
    except (OSError, ValueError) as error:
        parser.exit(1, f"{error}\n")
