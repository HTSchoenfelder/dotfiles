# Dotfiles

Personal NixOS, Hyprland and macOS configuration for Henrik's desktop workflow.

## Workflow goal

Hyprland is the reference environment for building Henrik's keyboard-driven
workflow. The macOS configuration reproduces that interaction model through
Hammerspoon and native Accessibility so the same muscle memory applies on both
systems. Shortcut shapes, modifier combinations, navigation semantics and
selection flows should remain aligned.

Reliable platform-native behavior takes precedence when exact parity would be
fragile. Intentional differences that affect muscle memory must stay explicit and
documented.

Keyboard parity extends beyond window management: Linux-shaped `Ctrl` editing,
text navigation and application shortcuts should retain their physical keys even
where macOS expects `Command` or `Option`. VS Code keeps editing translation
outside all Vim modes, and KeePassXC has its own application map. The current
implementation and platform boundaries are described in the
[macOS keyboard parity](docs/macos-keyboard-parity.md) document.

The fixed Kinesis Advantage 360 Pro ZMK layout is the physical foundation for
this workflow. Its thumb modifiers and layers are intentionally well suited to
both shortcut chords and Vim-style sequences; software adapts to that input
contract rather than redesigning the firmware around application conflicts. See
the [keyboard input model](docs/keyboard-input.md) for the ownership boundaries
and Zellij navigation.

Hammerspoon is the only macOS workflow and window-management process. It owns
shortcuts, modes, choosers, application intentions, MRU state, MIDI integration,
two-slot geometry and layout-slot frames through native windows. Hammerspoon
changes an application's window focus, stacking order, position or size only
when a navigation keybinding requests it. It observes native focus for selection
history. Use JankyBorders only with Hammerspoon's window frames disabled.
See the [macOS window-management architecture](docs/macos-window-management.md),
[navigation plan](docs/macos-navigation-plan.md) and
[optional appearance layer](docs/macos-appearance.md).

Both platforms retain one or two slots per display, including temporary vacancies.
App and window selection replaces a slot; held `F` filters application instances,
held `S` targets the other side, and Shift reverses cyclic selection.
`mainMod + W` closes and refills a slot by focus history. Hyprland also refills
on external closes. On both platforms `mainMod + /` keeps one slot,
`mainMod + Shift + /` requests two, and Dot Mode `/` toggles 70:30/50:50.

On Hyprland, returning a window from Parking uses a workspace move to resume
Wayland drawing. The displaced window moves out first so the workspace never
needs a third tile during the switch.

## Nix configuration

Use the NixOS and nix-darwin modules for persistent configuration they can
express directly, including packages, services, autostart and desktop
integration. Keep one persistent source for each setting. Keep application
configuration in its native format where that is simpler to maintain, such as
Hyprland and Hammerspoon Lua.

Linux and macOS use independent flakes and lock files under `setup/nixos` and
`setup/macos`. The NixOS flake defines the shared module stack once and supplies
host-specific hardware and hostname modules for `desktop`, `notebook` and `qemu`.
Each flake uses a latest Nixpkgs input for its default package set and a maintained
stable input for packages that need a separate update cadence. Add a commit-pinned
Nixpkgs input only when a particular package needs a particular revision; import
that input as a package set and select just that package from it. The commit is
then recorded in the flake lock file alongside the two regular Nixpkgs inputs.
For example, an exception for VS Code would add
`nixpkgs-vscode.url = "github:NixOS/nixpkgs/<commit>"` to the flake inputs, import
`nixpkgs-vscode` with the same system and unfree setting, and use that package
set's `vscode` in `packages.nix`. No package currently needs such a pin.
`nix flake update` advances a lock file within its configured branch; switching
to a newer stable release also requires changing the input URL in `flake.nix`.
Hyprland and its matching desktop portal use the latest Nixpkgs package set.
`nixupdatelatest` therefore updates Hyprland along with the other latest
packages. Nixpkgs releases can lag behind Hyprland's main branch, but their
prebuilt packages avoid a local compositor build when the binary cache has them.
An exact upstream commit can still be pinned as an exception when needed; that
may require compiling Hyprland locally.
The NixOS Hyprland module couples its UWSM option to a build flag. The
configuration keeps UWSM support in the cached Hyprland binary, but disables
the UWSM service so `start-hyprland` remains the session entry point. A full
`nixbuild` can still download or build other updated system packages.

On NixOS, `configuration.nix` owns system-level policy,
`desktop-integration.nix` owns toolkit and desktop integration, and
`desktop-session.nix` owns long-running graphical user services. Host hardware
stays in `configurations/<profile>/hardware.nix` and the chosen hostname in
`configurations/<profile>/host.nix` together with the initial
`system.stateVersion`; package and font selection stays in
`packages.nix`. On macOS, `configuration.nix` owns nix-darwin settings and
LaunchAgents, while `packages.nix` owns packages and fonts.
Both systems provide the Azure CLI, Go, Helm, Kustomize and Just. The shared Zsh
aliases `c` and `myip` copy through `wl-copy` on Linux and `pbcopy` on macOS.
`code` selects the Default profile on both systems and adds Wayland flags on Linux.

`system.stateVersion` records the NixOS release used for that host's first
installation. It does not select package versions and does not advance when the
latest or stable flake input is updated. The desktop was first installed with
26.05; notebook and qemu retain their previous 24.11 value until their own
initial installation state is confirmed.

Evaluate the declared systems without building them:

```sh
nix flake check --no-build ./setup/nixos
nix eval --raw ./setup/macos#darwinConfigurations.macbook.config.system.build.toplevel.drvPath
```

The macOS command explicitly evaluates the system derivation; `nix flake check`
alone only checks the `darwinConfigurations` output shape.

## NixOS initial setup and updates

Run `setup/nixos/setup-nixos.sh [desktop|notebook|qemu]` once on the installed
NixOS machine. It asks for a freely chosen hostname, generates the selected
profile's hardware module from the mounted filesystems, shows changes and saves
the previous files before replacing them. Filesystems use stable device paths
such as UUIDs; the script does not relabel partitions. It then evaluates and,
after confirmation, activates the selected configuration. The hostname remains
in the tracked `host.nix` module alongside the initial `system.stateVersion`.
The setup offers the value from an existing generated NixOS configuration when
available; otherwise it asks for the first-install release. The selected profile
is stored in `~/.config/dotfiles/nixos-profile` for later rebuilds. The setup also links the
host's Hyprland monitor configuration and the home dotfiles through Stow.
The existing desktop hardware module already uses UUIDs; notebook and qemu are
converted when their initial setup runs on those machines.

For subsequent updates, change the Nix files or update the desired flake inputs,
evaluate the configuration, and run `nixbuild` or `nixbuildv` from Zsh. Both use
the saved profile; `nixbuild <profile>` explicitly selects another one. On macOS,
`nixupdatemac` updates the lock file as the regular user and `nixbuildmac` runs
the installed `darwin-rebuild` against the local flake. These commands do not run
the one-time NixOS setup again.

## NixOS session startup

The login path is deliberately manual: systemd starts `getty@tty1`, PAM login
starts the per-user systemd manager and Zsh, and the shell remains a normal TTY
until `shl` runs `start-hyprland`. Starting Hyprland activates
`hyprland-session.target`, which binds the general `graphical-session.target` to
the compositor lifetime. Exiting Hyprland therefore stops both target-owned sets
of desktop processes without affecting the login shell or system services.

| Owner / trigger | Processes |
| --- | --- |
| System boot targets | `getty@tty1`, NetworkManager, Bluetooth, Avahi and machine-level initialization |
| System socket / D-Bus activation | CUPS, PC/SC and UDisks2 |
| User login / default target | The user D-Bus broker, SSH agent and GNOME Keyring login component |
| User socket activation | PipeWire and PipeWire Pulse; PipeWire starts WirePlumber |
| `graphical-session.target` | Dunst, the Polkit agent, NetworkManager and Blueman applets, Udiskie, Clipse clipboard watchers, Insync and KeePass RealTimeSync |
| `hyprland-session.target` | Waybar, Hyprpaper and Hypridle |
| D-Bus activation during the session | XDG Desktop Portal and its GTK and Hyprland backends |
| Hyprland Lua on explicit interaction | Short-lived launchers, screenshots, media commands and requested applications |

NixOS declares packages and units. `systemd --user` supervises long-running
desktop processes, including both sync services declared in
`setup/nixos/desktop-session.nix`.
Hyprland-specific daemons use the Hyprland target rather than
direct compositor `exec` calls, so they start only with `start-hyprland`, restart
on failure and stop with the compositor. Hyprland Lua owns compositor behavior
and user-triggered actions, not daemon lifetime.

## Google Drive sync on NixOS

The `insync.service` user unit starts Insync with the graphical session.
Insync's own **Run on startup** setting is off so systemd owns its lifecycle.
The NixOS package drops `QtWebEngineProcess.debug` before `autoPatchelf`
processes the bundled Qt executable.
On first setup, open Insync, connect Google Drive and choose a local Base Folder
such as `~/GoogleDrive`. In **Cloud Selective Sync**,
expand the Drive folder, select the subfolders you want locally and apply
**2-way sync**. Selecting a parent folder includes all its children.

Open the Base Folder in Nautilus to see sync status emblems and Insync context
menu actions.

## KeePass SFTP sync on NixOS

The `kp-realtimesync.service` user unit starts `~/kp/kp.ffs_real` with the
graphical session when that file exists. Unlock the KeePassXC database to load
its SFTP key into the SSH agent. Waybar shows the RealTimeSync icon beside
the tray while the watcher is active. FreeFileSync's run log shows the
outcome of each sync.

## KeePassXC entry access on Linux

NixOS installs `get-keepass-entry` (`gke`) from a pinned GitHub release.
Use `gke Henrik/raspi-home/test` to look up an entry. KeePassXC handles
access requests through its browser integration.
[Setup and commands](docs/get-keepass-entry.md)

## Shell editing

Zsh uses its standard Emacs navigation on both platforms. `Ctrl+J` accepts the
input. fzf's shell integration provides history search on `Ctrl+R`, path selection
on `Ctrl+T`, directory selection on `Alt+C` and fuzzy completion.

Zsh's standard navigation keys are:

| Shortcut | Action |
| --- | --- |
| `Alt+B` | Move backward one word |
| `Alt+F` | Move forward one word |
| `Ctrl+A` | Move to the beginning of the current line |
| `Ctrl+E` | Move to the end of the current line |

Zsh owns terminal navigation independently of the compositor and Hammerspoon.
Kitty binds `Ctrl+Shift+C/V` for copying and pasting, with `Command+C/V` aliases
on macOS. Terminal applications own the other keyboard shortcuts.
Zellij uses the built-in `unlock-first` preset and starts in Locked mode, so
`Ctrl+P/T/S` reach Zsh or Neovim. `Ctrl+G`, then `p` or `t`, enters Pane or Tab
mode; `Enter`, `Esc` or `Ctrl+G` returns to Locked. `Alt+Arrow` navigation
also works in Locked. Left/right crosses to the adjacent tab at the pane edge.
`Alt+F` toggles floating panes in Zellij and moves forward one word in Zsh
outside Zellij.
Full pane borders with rounded corners highlight the focused pane.
Zellij starts directly in the session after an update, with release notes disabled.
On macOS, Kitty treats only left Option as terminal Alt; right Option remains
available for AltGr characters and umlauts. Fully restart Kitty after changing
this setting. See the [Zellij boundary](docs/keyboard-input.md#zellij-boundary)
for the navigation shortcuts.

There are no manual `Ctrl+Left/Right` or `Home/End` sequence bindings, so these
keys depend on the terminal and shell environment. The macOS setup disables the
system's `Ctrl+Left/Right` Spaces shortcuts so applications receive those keys;
this does not add shell bindings.

`Ctrl+X`, then `Ctrl+E`, opens the current input in Neovim with its normal
configuration. Save and quit with `:wq` to return the edited input to the prompt;
Enter then executes it.
Run `exec zsh` in existing terminal sessions to drop previously loaded widgets
and bindings; sourcing `.zshrc` again does not remove them. VS Code's separate
`Ctrl+J` terminal toggle still takes precedence in its integrated terminal.

## Development workflow

Run `dev` from a project to open its Zellij session, or pass a directory with
`dev <directory>`. On both desktops, Zellij shortcuts operate inside the
focused terminal. Kitty opens the last available regular session or creates
`terminal`. Closing the Kitty window detaches its client and leaves the pane
processes running. Reopening a stopped project with `dev` or the project picker
starts it from `dev.kdl`. Extra tabs and pane changes last for the lifetime of
the project session. On Hyprland, the app launcher lists `Kitty` and the
window chooser shows the app name alongside the title, as in `Kitty — terminal`.

Both setup scripts link the home configuration with Stow. On an existing
installation, run `stow --dir="$HOME/dotfiles" --target="$HOME" --no-folding home`
and quit Kitty fully once to load its desktop socket. Zellij reattaches to the
existing sessions.

`Alt+P` searches known projects by name or path, including stopped projects.
`Alt+,` jumps back to the previous Zellij session, and `Alt+Shift+S` opens the
native Session Manager.
`Alt+E`, `Alt+X` and `Alt+T` focus Neovim, Codex and Terminal respectively.
The Codex and Terminal labels share one row above the active pane. A blank
row above Neovim keeps the editor and the active right pane the same height.
Kitty uses 14-point Agave Nerd Font. The Neovim Explorer opens at 35 columns.
`Alt+Y` opens the project's dedicated Yazi tab. Lazygit has its own tab and can
be opened from the command palette. `Alt+H/J/K/L` retain directional navigation.
`Alt+Shift+P` opens the palette, with shortcut origins labeled `Dev` or `Zellij`.
`Ctrl+.` opens Dev mode. Press `E/X/T` to focus Neovim, Codex or Terminal,
`Y/G` to open Yazi or Lazygit, or `R` to reset the layout. Each action returns
to Locked.
`Toggle pane zoom` expands the current pane and restores the split on the next
use. `Reset layout` moves the existing panes back to their original columns
and stack in Code or their dedicated Yazi and Lazygit tabs. It restores the
project tab order and starts missing tools. The top bar shows the short project
session name and rounded tabs. A single label on the right shows the current
mode in gray, with muted green for Dev.
Pane frames show tool names. See
[Development workflow](devworkflow.md) for the layout and trial notes, and the
[Zellij and Neovim keybinding inventory](docs/dev-keybindings.md) for Ctrl and
Alt shortcuts.

## Yazi

Yazi uses the Catppuccin Mocha flavor and matching code-preview theme on both
platforms. It shows hidden files and symlink targets, sorts directories first in
natural order and gives the preview pane the largest share of the window. Git
status signs appear beside files inside repositories. Nix installs the external
preview tools for archives, PDFs, SVGs, videos and additional image formats.
The repository vendors a stable-schema-compatible Catppuccin flavor and pins
`git.yazi` through `package.toml`; package upgrades must be run against the
checkout and revalidated before deployment.

In a `dev` project session, `Alt+Y` opens the persistent Yazi tab in Zellij.
For image previews, start Yazi through the `y` shell wrapper. Inside Zellij
the wrapper opens Yazi directly in a Kitty tab so image previews work. The
wrapper waits for the tab to close and uses Yazi's final directory. `q` changes
the calling shell to that directory. `Q` exits without changing it. Move
selected files with `x`, navigate to the destination and press `p`.

`!` opens a blocking shell in the current directory, `g r` moves to the current
Git repository root and `Esc` cancels create and rename inputs immediately. The
standard `~` or `F1` help remains the complete shortcut reference.

## Neovim

LazyVim is the standard Neovim configuration in `home/.config/nvim/`, started
with `nvim` or the `lazyvim` alias. It uses Catppuccin Mocha. The Snacks explorer,
Find Files and Grep include hidden files and directories by default. The explorer
opens on the left. `l` shows the selected file and keeps focus in the tree.
`Enter` opens the file for editing. In Normal mode, `Ctrl+P` opens Find Files in the project
root and `Ctrl+Shift+P` opens the command palette. The previous custom
configuration remains in `home/.config/nvim_t/` for reference; run it with
`NVIM_APPNAME=nvim_t nvim`.

Lazygit uses the same Catppuccin Mocha configuration in LazyVim, the shell,
project overlays and the Zellij project tab, from `home/.config/lazygit/config.yml`.

Nix supplies Neovim and external tools on both platforms, including LuaRocks,
Lua 5.1 compatibility and PDF, LaTeX and Mermaid preview tools. `lazy.nvim`
manages plugins; LazyVim retains its default Mason integration. See the
[Neovim configuration](docs/neovim.md) for ownership, the reference configuration
and health-check dependencies.

## VS Code Vim

VSCodeVim stays close to its defaults and uses the same physical workflow on
NixOS and macOS. Relative line numbers and Space as leader are the intentional
baseline customizations. The shared VS Code keybindings retain Quick Open, the
Command Palette, editor MRU selection, editor focus and the
intentional integrated-terminal controls on `Ctrl+J`, `Ctrl+Shift+J` and
`Ctrl+'`. `Ctrl+J` also toggles from terminal focus and creates a terminal if
needed. Insert-mode `Ctrl+J` is explicitly mapped to VSCodeVim `<Enter>` so the
terminal shortcut preserves standard editing behavior. The named editor, view,
Save All, Quick Open and Command Palette shortcuts also work from terminal focus;
`Ctrl+Shift+C/V` copies and pastes there. `Ctrl+E` focuses the editor;
`Ctrl+Shift+E/G/F` focus Explorer, Source Control and Find in Files;
`Ctrl+Alt+S` saves all files; `Ctrl+Alt+I` focuses the Codex view. These actions
also work in Vim modes and from terminal focus. In VSCodeVim,
`Ctrl+E` therefore replaces Vim's Normal-mode scrolling action. Standard `Ctrl` editing
and other workbench shortcuts are explicitly shared between Linux and macOS
outside editor text and the terminal, even when they match Linux defaults.
Hammerspoon also handles native and extension webview text inputs on macOS.
All Vim modes remain excluded from the additional editing translation. See the
active [VS Code Vim design](docs/vscode-vim.md) for the target and current state.

## macOS / Hammerspoon quick reference

`mainMod` = `Option + Control + Command`. Hammerspoon retains one or two slot sides
per display in memory. Application shortcuts use bundle IDs and the MRU history.
Normal selection replaces the focused side; held `S` fills the other side while
retaining focus. Held `F` opens the chooser for existing windows. When an app
has no window, its first new window goes directly into the requested slot.

An **App Key** is a configured key that identifies either one application or a
small application group while `mainMod` is held. References such as `F + App Key`
and `S + App Key` compose those modifiers with that key; for example,
`mainMod + F + S + L` chooses a Chrome instance for the other slot.

| Shortcut | Action |
| --- | --- |
| `mainMod + J/K/L/;/O` | Fill the focused slot with Kitty / VS Code / Chrome / Obsidian / KeePassXC |
| `mainMod + I` / `mainMod + Shift + I` | Cycle Google Chat → Google Meet / Meet → Chat; release `mainMod` to accept |
| `mainMod + U` / `mainMod + Shift + U` | Cycle Gmail → Google Calendar / Calendar → Gmail; release `mainMod` to accept |
| `mainMod + F + app key` | Choose an application instance for the focused slot |
| `mainMod + S + app key` | Fill the other slot with a distinct instance; retain focus |
| `mainMod + F + S + app key` | Choose an application instance for the other slot |
| `mainMod + P` / `mainMod + S + P` | Choose a window for the focused / other slot |
| `mainMod + F + P` / `mainMod + F + S + P` | Choose focused-app windows for the focused / other slot |
| `mainMod + ,` / `mainMod + Shift + ,` | Choose focused-slot content by MRU forward/backward; release `mainMod` to accept |
| `mainMod + F + ,` / `mainMod + F + Shift + ,` | Choose focused-app instances forward/backward |
| `mainMod + S + ,` / `mainMod + F + S + ,` | Choose all / focused-app windows for the other slot |
| `mainMod + Y` / `mainMod + Shift + Y` | Cycle through Play/Pause, Spotify, Next, Previous and Now Playing forward/backward. Release `mainMod` to accept. |
| `mainMod + M` | Focus the other occupied slot |
| `mainMod + N` | Swap slot contents while retaining the focused side |
| `mainMod + H` | Focus the other display's slot; show its active frame even when empty |
| `mainMod + /` | Keep the focused slot only |
| `mainMod + Shift + /` | Use two slots at the display's remembered ratio |
| `mainMod + .`, then `/` | Toggle the active display between 70:30 and 50:50 |
| `mainMod + W` | Close the focused window and refill its slot from eligible windows on this display |
| `mainMod + V` | Choose and paste a recent clipboard item |
| `mainMod + R` | Toggle the native application launcher |
| `mainMod + Shift + P` | Show all shortcuts and configured commands |
| `mainMod + Shift + R` | Select and run a configured command |
| `mainMod + Backslash` | Toggle the RØDECaster mute state |

Application, window and comma selection use the same compact `hs.chooser`
presentation with Catppuccin text colors, application icons and subdued window
titles. The application launcher lists top-level bundles from standard application
directories. Green marks the active slot, including an empty display selected by
`H`; other retained slots are Pink. Untracked windows have no frame. Both titles
and frames can be disabled in `home/.hammerspoon/config.lua`.

Comma Selection keeps its initial display, slot and app filter until acceptance.
Release `mainMod` to accept the highlighted row, or press `Esc` while holding it
to cancel. On the Bluetooth keyboard, `mainMod + Shift + P` also offers
`Use two slots on focused display` when the shifted slash chord sends no event.

The macOS palette shows the action first and its shortcut underneath. Both
palettes include session and power actions, Sound settings, Spotify, RDP, OBS
and notifications from `home/.hammerspoon/commands.lua`. The app launcher and
layout reset also appear with their shortcuts. In the Google app groups and the
Spotify row of the media chooser, held `F` selects an instance and held `S`
targets the other slot.

Hammerspoon retains the 100 most recent distinct clipboard items across reloads
in `~/Library/Application Support/Hammerspoon/clipboard.sqlite3`. Selecting an
entry restores its pasteboard formats and pastes into the originating window.
Capture skips configured password managers and concealed or transient items.

The application launcher places an existing app window into the captured
focused slot. When launching an app by bundle ID, it waits for that app's
window and uses the same slot. Windows opened from the Dock, Finder or an
app's own controls use native macOS placement.

`mainMod + W` refills the vacated side from visible non-slot windows on the same
display in MRU order. Closing via the title bar or an application's own shortcut,
or minimizing a window, leaves its side vacant. Use `mainMod + Shift + /` to
request a refill or select a window for the vacant side. Explicit selection can
restore a minimized window. Background slot placement raises its window while
preserving native focus and MRU order.
Selecting an occupant on the same display swaps the two slot contents. Selecting
one from another display leaves its source slot vacant and the replaced window
untracked on its original display. Native macOS focus cannot move to an empty
display, so the active frame and subsequent app selection follow Hammerspoon's
retained display state instead.

macOS owns click-to-focus. Moving the pointer alone preserves keyboard focus.
A direct layout action can adopt the focused window.

## Hyprland quick reference

`mainMod` = `Super + Ctrl + Alt`. Each display retains one or two slots.
The native master layout owns geometry; navigation changes slot contents.
VLC windows remain fully opaque despite the global window opacity settings.
The left slot is the master. The right slot is the only stack window. Direct app
keys are `J` for Kitty, `K` for VS Code, `L` for Chrome, `;` for Obsidian and
`O` for KeePassXC.
Group App Keys use the same modifier-release selection lifecycle
as Comma Selection and `Y`: `I` cycles Google Chat then Google Meet, while `U`
cycles Gmail then Google Calendar. Shift starts each group from its second entry.

### Application selection

| Shortcut | Action |
| --- | --- |
| `mainMod + J/K/L/;/O` | Fill the focused slot with Kitty / VS Code / Chrome / Obsidian / KeePassXC |
| `mainMod + I` / `mainMod + Shift + I` | Cycle Chat → Meet / Meet → Chat; release `mainMod` to accept |
| `mainMod + U` / `mainMod + Shift + U` | Cycle Gmail → Calendar / Calendar → Gmail; release `mainMod` to accept |
| `mainMod + F + app key` | Choose an instance for the focused slot |
| `mainMod + S + app key` | Fill the other slot, creating it if needed; retain focus on the original side |
| `mainMod + F + S + app key` | Choose an instance for the other slot; retain focus |
| `mainMod + R` | Toggle the Rofi application launcher |

Normal selection never adds a slot. A Parking or hidden-workspace selection
replaces the target and parks its previous occupant. Selecting the other slot on
the same display swaps both occupants. Selecting from another display parks the
target's previous occupant and leaves the source slot vacant. Selecting the current
occupant does nothing. A window cannot occupy both slots: `S` excludes
the focused instance, chooses another existing instance if available, and otherwise
does nothing when that app already has only the focused instance. If the app is
not running, its window is placed only after it appears; failed or stale launches
do not displace existing slot contents.

Selecting an existing window replaces an occupied slot in place, keeping the
other slot at its assigned size. Parking uses Monocle so joining or leaving its
tabbed group keeps windows full width.

### Slot focus and contents

| Shortcut | Action |
| --- | --- |
| `mainMod + P` / `mainMod + S + P` | Search for a window for the focused / other slot |
| `mainMod + F + P` / `mainMod + F + S + P` | Search focused-app windows for the focused / other slot |
| `mainMod + Shift + P` | Show all shortcuts and configured commands |
| `mainMod + Shift + R` | Select and run a configured command |
| `mainMod + V` | Choose and paste a recent Clipse item |
| `mainMod + ,` / `mainMod + Shift + ,` | Select by focus history forward/backward; replace the focused slot on modifier release |
| `mainMod + F + ,` / `mainMod + F + Shift + ,` | Select focused-app instances forward/backward |
| `mainMod + S + ,` / `mainMod + F + S + ,` | Select all / focused-app windows for the other slot |
| `mainMod + M` | Focus the other occupied slot on the same display |
| `mainMod + N` | Swap both slot contents; keep focus on the same visual side |
| `mainMod + H` | Focus the most recent slot window on the other display, or the empty display itself |
| `mainMod + W` | Close the focused window and refill its slot from Parking |

`H` preserves the other display's visible workspace and does nothing with one
enabled display. There is no held `G` display modifier or `G + H` / `G + /` action.
The existing Dot Mode project-tool keys are separate from display navigation.
Shift in Comma Selection always means backward, never the other slot.

When any slot window closes, its side is filled by the most recently focused
eligible window in Parking. Other visible windows are never taken for refill.
A targeted refill changes only that slot; an untargeted deferred refill considers
only the active workspace, never remembered vacancies on other displays.
A focused slot's replacement receives focus; background replacement preserves
keyboard focus. Floating utility windows, native floating dialogs, hidden group
members outside the Parking container, special-workspace windows and project
overlays are excluded from slot selection and refill. Parking windows share one
hidden tabbed group so they retain a usable client size while parked; its hidden
members remain selectable.

If Parking has no replacement, the remaining window temporarily fills the screen.
The missing slot and its side remain remembered; the next available normal window
restores the split. This also works after both slots become vacant. There are no
placeholder windows. Slot vacancies and per-display ratios survive config reloads
within the current compositor session via a private runtime-directory checkpoint.

New normal windows opened outside app shortcuts (including launcher and in-app
new-window actions) fill a remembered vacancy or replace the previously focused
slot. They do not create a third tile. On initial adoption of an older layout,
excess normal windows go to Parking while retaining the master and the focused
window when possible.

Urgent regular windows, whether newly opened or already present, move to the
current workspace and receive focus. Tiled windows enter the focused slot;
floating windows keep floating and center after moving. A window already on the
current workspace only receives focus. Explicit app launches still honor `S`
focus retention. Modal dialogs and GTK portal dialogs float and center.
Applications using the XDG FileChooser portal get graphical GTK open, folder
and save dialogs. NixOS selects this backend in
`setup/nixos/desktop-integration.nix`. GTK portal dialogs are limited to
1280×760. Applications that handle file selection directly use their native
dialogs. macOS uses its native Open and Save panels. Pending urgent windows
appear in the `mainMod + P` and Comma Selection window lists
with a green border and a searchable
`(urgent)` suffix. Focus clears urgency, so an automatically focused window
loses that marker. Choosing an urgent floating window focuses it without
placing it in a slot. Waybar workspace buttons do not indicate urgency.

### Layout

| Shortcut | Action |
| --- | --- |
| `mainMod + /` | Keep the focused window as the only slot; park the other content without refilling that slot |
| `mainMod + Shift + /` | Use two slots; refill the other side from Parking or remember it until a window appears |
| `mainMod + .`, then `/` | Toggle the focused display between 70:30 and 50:50 |

70:30 always means left 70%, right 30%, regardless of focus. The ratio is remembered
per display even with a single window. `Shift + /` and `S` selection expand a
one-slot layout using that ratio. With a temporarily vacant slot, focus can only
visit occupied slots because native master tiling has no independently focusable
empty slot.

For example, with VS Code focused on the left and Chrome on the right,
`mainMod + S + O` replaces Chrome with KeePassXC. Focus stays on VS Code.
`mainMod + N` then swaps the windows and keeps focus on the left.

Workspace selection remains `mainMod + B` / `Shift + B`; media selection remains
`mainMod + Y` / `Shift + Y`. `mainMod + Shift + P` opens all shortcuts and
individual commands from `home/.config/hypr/launcher-data/execute.txt`,
while `mainMod + Shift + R` opens configured commands. The existing workspace
reset explicitly restores a single terminal slot. The configured system actions
use Hyprshutdown to close applications before logout, restart or poweroff;
lock and suspend remain direct system actions. Hyprlauncher is
available as an additional trial launcher without replacing Rofi, and
Hyprpwcenter is available alongside Pavucontrol and Qpwgraph for comparison.

Clipboard history is recorded persistently by the existing text and PNG Clipse
watchers owned by `graphical-session.target`. `mainMod + V` starts a short-lived
Lua helper outside the compositor thread. The helper snapshots the history,
selects an entry with Rofi, restores text or PNG data with `wl-copy` and sends
`Ctrl+Shift+V` for Kitty or `Ctrl+V` for GUI windows after Rofi exits. Failures in Clipse, `jq`, Rofi or clipboard restoration
therefore cannot invalidate the Hyprland Lua configuration.

## Dot mode

Press `mainMod + .`; the top-right `dot mode` notice remains visible until the
next key ends the mode. The macOS implementation uses native `hs.chooser` surfaces
instead of Rofi.

| Key | Action |
| --- | --- |
| `Q` | Drag to capture a region. Press `Escape` to cancel. |
| `A` | Capture the visible area within the active window's bounds |
| `Z` | Capture the entire active display |
| `B` | Toggle a connected display (Hyprland only) |
| `/` | Toggle the active display split between 70:30 and 50:50 |
| `V` | Toggle a project Neovim tab |
| `G` | Toggle a project Lazygit tab |
| `J` | Toggle a project terminal tab |
| `Y` | Show Spotify's current track |
| `E` | Select and insert an emoji |
| `R` | Reset the current window layout (macOS only) |
| `T` | Select and insert a snippet |
| `Escape` | Leave dot mode |

On macOS, project identity is taken from path-based VS Code titles such as
`~/dotfiles | Code`; non-path titles are deliberately rejected.

On both platforms, the capture starts when you release `Q`, `A` or `Z` and the
Dot Mode notice closes. Each capture saves a timestamped PNG in `~/screenshots`,
copies the image to the clipboard and shows a brief notification with a preview.
macOS uses its native crosshair for `Q` and requires Screen Recording permission
for Hammerspoon.

Project tools use the absolute project path from the active VS Code title and
reuse one tab per project and tool in the same Kitty window. Toggling the active
tool returns to the previously active Kitty tab and keeps the tool running.
Dot Mode consumes the next key and runs its action on release, even while
`mainMod` is held. An unassigned key or `Esc` exits the mode.

The named Terminal and Parking workspaces remain present while empty. Their
workspace rules are scoped to the configured primary display so Waybar does not
duplicate their persistent buttons across outputs. When a display returns after
being disabled or disconnected, Hyprland restores Terminal and Parking to the
primary display and Display to the secondary display without resetting focus or
slot contents. Waybar, Hyprpaper and Hypridle are bound to
`hyprland-session.target` and supervised by `systemd --user`.

## Codex CLI

NixOS and nix-darwin install `setup/shared/codex-defaults.toml` as
`/etc/codex/config.toml` through the same module. Edit that template and run
the usual system rebuild to update the default model, reasoning effort, service
tier and display settings. Fullscreen mode keeps completed tool activity
collapsed in Zellij.

The Codex-specific Catppuccin Mocha theme uses the normal text color for bold
and italic prose, headings and table headers. Quotes are muted, links use a
subdued blue, and inline code uses a subdued green. Codex keeps its Markdown
font styles, and Kitty uses Agave Nerd Font for terminal text. Codex loads the
`.tmTheme` from `~/.codex/themes/` using `tui.theme`. Restart Codex after theme
file edits. The `/theme` picker can preview and select other themes.

Stow manages the theme. Clients on each machine share a writable
`$CODEX_HOME/config.toml` (normally `~/.codex/config.toml`). A local preference
overrides the system value across rebuilds. In a trusted project, its
`.codex/config.toml` takes precedence over the user file. This checkout keeps
its Full Access and approval settings there. Project trust, marketplaces, plugins,
desktop state, detection flags and app-managed MCP registrations (including
`node_repl`, `cua_repl` and their runtime paths) stay local to each installation.
[Codex configuration precedence](https://learn.chatgpt.com/docs/config-file/config-basic#configuration-precedence)

### Migrate an existing installation

Run `~/dotfiles/setup/shared/migrate-codex.py` for a read-only preview of
link targets and matching preferences. Keep the old Stow target in place while
any client is open. Close all Codex, ChatGPT and IDE clients, then run the
following in your regular Zsh session on NixOS.

```sh
nixbuild && ~/dotfiles/setup/shared/migrate-codex.py --apply
```

On macOS use `nixbuildmac` in place of `nixbuild`. The helper checks the active
system file against the template, rereads the local TOML, and saves its exact
bytes in a new private `~/codex-config-backup.*/config.toml` before each change.
It atomically replaces a config file link and removes only values identical to
the shared defaults. Differing overrides and application-owned tables survive.
For recovery, close the clients and run the following with the backup path
printed during migration. The restore also works if a pull already removed the
old config or left a dangling file link.

```sh
~/dotfiles/setup/shared/migrate-codex.py --restore "$backup_file" --apply
```

**Before pulling the deletion commit on another Mac**, close the clients and
detach the current config with all settings intact. From `~/dotfiles`, after
the change has reached `origin/main`, fetch the helper without touching the
working tree, then pull only after the helper succeeds.

```sh
git fetch origin main &&
  helper=$(mktemp "${TMPDIR:-/tmp}/migrate-codex.XXXXXX") &&
  git show FETCH_HEAD:setup/shared/migrate-codex.py > "$helper" &&
  chmod 700 "$helper" &&
  "$helper" --detach-only --apply &&
  git merge --ff-only FETCH_HEAD
```

If unstaged edits to the old config block the fast-forward, first verify that
the detached file is a separate, byte-identical copy and the index has no
staged change to that path. The following clears only that working-tree copy.

```sh
old=home/.codex/config.toml
local_config="${CODEX_HOME:-$HOME/.codex}/config.toml"
[[ ! "$old" -ef "$local_config" ]] && cmp -s "$old" "$local_config" &&
  git diff --cached --quiet -- "$old" && git restore --worktree -- "$old" &&
  git merge --ff-only FETCH_HEAD
```

Keep any staged or differing version for separate review. After pulling, run
`nixbuildmac && ~/dotfiles/setup/shared/migrate-codex.py --apply` before
reopening clients.

The helper can also split a linked Codex directory containing just the config
and managed theme. If it reports additional entries, inspect the resolved
directory from the preview. With clients closed, stage the entire directory
in a private sibling outside the checkout and save the current config.

```sh
codex_dir="${CODEX_HOME:-$HOME/.codex}"
source_dir=$(cd -P -- "$codex_dir" && pwd) &&
  stage=$(mktemp -d "$(dirname "$codex_dir")/.codex-handover.XXXXXX") &&
  cp -a "$source_dir" "$stage/local" &&
  chmod 700 "$stage/local" &&
  install -m 600 "$source_dir/config.toml" "$stage/config.toml" &&
  install -m 600 "$stage/config.toml" "$stage/new-config" &&
  mv -f "$stage/new-config" "$stage/local/config.toml" &&
  find "$stage/local" -type l -print
```

Verify the staged entries and permissions. Check each link for its final location,
including absolute links back into the checkout. Keep the managed theme linked
and give sessions, caches and credentials local storage. Keep the original
directory link under a spare name in its original parent while moving the
verified copy into place. Run the helper again before the fast-forward.

### Verify the client

In a fresh session use `/debug-config` to inspect the effective layers,
`/status` for the model and effort, and `/mcp` for server status. Exercise an
integration end to end. Ask the browser to open the Codex config guide and read
its “Configuration precedence” heading, or ask the document integration to
create a temporary Word document, change a sentence and read the saved text back.

Handle foreign or outdated app registrations as a separate local repair. Back
up the local file first. Check the marketplace source and the app-owned
`mcp_servers.node_repl` and `mcp_servers.cua_repl` tables against settings
from the same installed app version and platform. Restore individually
verified entries or use the owning integration's setup, then repeat the
workflow test. Preserve custom servers. A restart alone does not establish
that the app rewrote an invalid registration.

## Desktop application defaults

The tracked `~/.config/mimeapps.list` makes Google Chrome the default handler for
web pages and HTTP/HTTPS links. It also retains the user-level handlers for
email, Codex links and unknown web schemes.

Obsidian stores user-facing settings inside each vault even though it also has a
global application-data directory. The tracked `~/.config/obsidian-shared`
directory is the common source for app, appearance, core-plugin, graph and
hotkey settings. Run `link-obsidian-settings` after creating or registering a
vault; it links every file in that directory into every vault known to Obsidian,
replacing existing settings even when their contents differ. It prints a success
message after completing the run. `workspace.json` remains vault-local because it
contains open files and layout state.

The shared hotkeys map `Ctrl+P` to Quick switcher and `Ctrl+Shift+P` to Command
palette directly on both platforms. Quick switcher also retains a native `Mod+P`
alias (`Command+P` on macOS, `Ctrl+P` on Linux). Hammerspoon passes these `Ctrl`
shortcuts through and handles system editing and text navigation in Obsidian.
Its Obsidian-specific translations also cover formatting, links, reading view,
graph, properties, settings, numbered tabs, zoom, tab navigation and navigation
history. `Ctrl+H` opens Find and Replace through `Command+Option+F` on macOS.
Changes that Obsidian writes through these links are shared by all linked vaults
and appear as changes in the dotfiles repository.

## Application shortcut forwarding

On Hyprland, `Ctrl + P/H/J/K/L` reaches the focused application unchanged. Chrome
maps it to tab search, Back, previous tab, next tab and Forward. The macOS layer
implements the same actions and translates the common Linux-shaped Chrome and
system text shortcuts to their native macOS events. In Chrome, `Ctrl+Click` opens
a link in a background tab and `Ctrl+Shift+Click` opens it in the foreground.
`Ctrl+G` and `Ctrl+Shift+G` select the next and previous Find matches.
General GUI applications also receive `Ctrl+N/O/T` as their native `Command`
actions. `Ctrl+P` and
`Ctrl+Shift+P` remain application-owned; Chrome keeps its explicit `Ctrl+P` tab
search rule. Chrome, Obsidian and KeePassXC keep their specific meanings. VS Code remains
context-owned for commands, Monaco, Vim and its terminal, while native and webview text inputs
receive editing and navigation translation. Its status is documented in
[macOS keyboard parity](docs/macos-keyboard-parity.md).

Media, volume, microphone and brightness hardware keys use their native actions.
The `Y` selection contains Play/Pause, Spotify, Next, Previous and Now Playing
on both platforms. Now Playing and Dot Mode `Y` briefly show Spotify's title
and artist. Hyprland also displays the cover when Spotify supplies it through
MPRIS. macOS reads the title and artist from the installed Spotify Chrome PWA
through Accessibility. The Spotify row opens that PWA. Play/Pause, Next and
Previous operate its playback controls in the background.
The `I` and `U` Google PWA groups use locally installed Chrome app bundle IDs
and follow the same modifier-release selection flow as Hyprland.
KeePassXC maps its Linux `Ctrl` actions to native macOS shortcuts through
Hammerspoon, including username/password/TOTP copying, locking, Auto-Type and
database navigation. Its configuration and database remain application-owned.
The actionable Hyprland shortcut catalog shows the description first and aligns
the shortcut on the right. It includes global bindings, modifier combinations,
Dot mode, hardware/media bindings and each configured command, including commands
without shortcuts; selecting a row runs that action.
Hyprland's Lua entry point is `home/.config/hypr/hyprland.lua`; architecture and
interaction notes live in [`docs/hyprland-lua.md`](docs/hyprland-lua.md). The
active macOS responsibility split is documented in
[`docs/macos-window-management.md`](docs/macos-window-management.md). Explicitly
postponed work and the macOS test procedure are tracked in [`work.md`](work.md).
