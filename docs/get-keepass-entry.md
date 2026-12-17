# KeePassXC entry access

NixOS installs `get-keepass-entry` and its alias `gke` from a tagged GitHub
release. The package uses the system flake's `nixpkgs-latest` input.

## Use

Enable **Tools → Settings → Browser Integration** in KeePassXC and open
`~/kp/Henrik.kdbx`. To use the package before the next system rebuild, run
`nix shell github:HTSchoenfelder/get-keepass-entry/v0.1.0`. Both command names are on the
system PATH after `nixbuild`.

```sh
gke status
gke pair
gke uri Henrik/raspi-home/test
# Add https://henrik--raspi-home--test.gke.invalid to the entry's Additional URLs.
get-keepass-entry info Henrik/raspi-home/test
gke Henrik/raspi-home/test
gke get Henrik/raspi-home/test --stdout | wc -c
```

When KeePassXC asks for access, select the intended entry and choose **Allow
Selected**. Terminal scrollback and a pipe recipient can retain the password.
[Entry setup and connection management](https://github.com/HTSchoenfelder/get-keepass-entry/tree/v0.1.0#readme)

## Update the package

To upgrade, change the release tag in `setup/nixos/flake.nix`, then update
the locked commit and rebuild from Zsh.

```sh
nix flake update get-keepass-entry --flake "$HOME/dotfiles/setup/nixos"
nixbuild
```
