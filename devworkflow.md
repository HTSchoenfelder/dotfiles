# Development workflow

One Zellij session per project directory keeps the editor, Codex conversation,
shell state and file manager together. Switching away leaves them running. A Git
worktree has its own session because its directory is different.

## First layout

Kitty uses a 14-point Agave Nerd Font.
Neovim starts focused on the left with 60% of the width. Codex starts expanded
in the right-hand stack, with Terminal one keystroke away in the same space.
All three start in the project directory. The stack gives Codex and terminal
output the full height of the right side. Only one of the two is visible at a
time.

The Neovim Explorer opens on the left at 35 columns. The `Codex` and
`Terminal` labels sit side by side above the expanded pane. A blank row
above Neovim aligns the rounded frames and their content. In the Explorer,
`l` shows the selected file in the editor and keeps focus in the tree.
`Enter` opens the file and transfers focus to the editor. A blue `▶`
and a bold, underlined name identify the file shown in the editor.
Directories use bold names, with `▸` when closed or `▾` when open directly
before the folder icon.
`/` opens the filter and `Esc` clears it and returns to the tree. Git
status colors the filename and is shown at the right edge alongside
diagnostics. `M` marks a modified file.

The `Code` tab holds those three panes. `Yazi` and `Lazygit` have separate
full-width tabs that stay open while working in `Code`. Both start in the
project directory in a new session. `Alt+Y` or `Open Yazi` in the command
palette adds a missing Yazi tab, using Neovim's working directory when
available. `Open Lazygit` in the palette adds a missing Lazygit tab at the
registered project directory. Dev mode also opens both tools directly. Enter
in a held pane reruns its command. The shell command `y` opens Yazi in a Kitty tab
for image previews.

Run `dev` from anywhere in a Git project to open its root. Outside Git, `dev`
opens the current directory. Pass `dev <directory>` to use that exact directory.
Running `dev` again for the same directory reuses a running session and its
panes. If Neovim or Codex exits while the session is running, Enter in its held
pane restarts the command. After the project session stops, `dev` starts a fresh
session from `dev.kdl` using the tools on `PATH`. Project layouts disable Zellij
session serialization, so extra tabs and pane changes last until the session
stops. Opening a project through `dev` discards its old `EXITED` snapshot once.
Regular Zellij sessions still use Zellij's saved layout and command confirmation.

## Names

`dev` names each session after the project directory. If that name is taken,
it adds the parent folder, as in `dotfiles · work`, and a number if needed.
The local project registry maps the name to its full path. Opening a running
legacy project through `dev` renames it in place. A stopped legacy project
starts from `dev.kdl` under its short name.
Existing shells keep their original environment. Use `zellij --session <name>`
for native CLI actions from a shell created before the rename.
In [`dev.kdl`](home/.config/zellij/layouts/dev.kdl), `tab name=` sets `Code`,
`Yazi` and `Lazygit`, and `pane name=` labels `Neovim`, `Codex`, `Terminal`,
`Yazi` and `Lazygit`.
The default tab template displays a blue folder icon, the session name, and
rounded Nerd Font tabs on one line. `dev.kdl` pins zjstatus to v0.25.0 and
configures its tab colors.
On first load, Zellij asks for the plugin's permissions,
including `RunCommands`. The configured bar has no shell command widgets.
Rounded pane frames show the tool names and use the same space as square
frames. The role shortcuts also identify
older panes by their running commands and restore their names. The Codex
conversation title remains visible inside Codex. `Alt+P` shows registered project
names and paths, so equal folder names can be distinguished. Switching to a
running project via the chooser keeps its session ID.

The project tab bar shows one mode label on the right. `Locked` uses muted
gray, `Dev` uses muted green, and `Normal` and the other Zellij modes use
lighter gray. All mode labels use the same text weight. Zellij 0.46 exposes a
numeric position to status plugins in single-pane title layouts. The horizontal
stack with full frames uses the mode indicator. The native Session Manager lists
the running sessions.

## Navigation

On NixOS and macOS, `mainMod + J` switches to the last regular Zellij session or
creates `terminal` when needed. `mainMod + K` switches to the last development
project and starts it from `dev.kdl` if its session stopped. Both shortcuts
switch the client in the same Kitty window and focus the window after the
session changes. If the last project directory is unavailable,
the shortcut looks for another project with a listed session. Run `dev` in a
project to create its first development session. The home Stow step installs
the shared session helper alongside the Zellij configuration.

Closing the Kitty window detaches the client. The Zellij server keeps its panes running,
and the shortcut can reattach in a new Kitty window. The project registry keeps
paths available after a reboot, when stopped projects disappear from
`zellij list-sessions`.

| Shortcut | Action |
| --- | --- |
| `Alt+P` | Search known projects by name or recorded path. Enter opens the project and Esc cancels. Use `dev` to open a project for the first time. |
| `Alt+Shift+S` | Open the native Zellij Session Manager for all sessions |
| `Alt+,` | Switch immediately to the previous Zellij session. Press again to return. With no history, Zellij can pick another running session. |
| `Alt+E` | Focus Neovim |
| `Alt+X` | Focus Codex |
| `Alt+T` | Focus Terminal |
| `Alt+Y` | Focus the project's Yazi tab |
| `Alt+Shift+P` | Open the Zellij command palette |

The native Session Manager shortcut works from any Zellij input mode. From
Locked mode, the preset sequence `Ctrl+G`, then `o`, then `w` also opens it.
The other shortcuts work in Locked and Normal mode. Pane focus resolves the
pane roles to Zellij IDs at the time of the keypress, so changing a pane's
position keeps its shortcut.
`Alt+H/J/K/L` retain directional navigation. Outside project sessions, `Alt+Y`
passes through to the focused application.
Kitty and the desktop keep their existing roles. On macOS, use left Option for
terminal Alt. The bindings use the shared config and Zellij 0.46's CLI.

`Alt+,` is a first pass at the Comma Selection gesture. It uses native session
history, which can include ordinary Zellij sessions. The keypress switches
immediately. A chooser that previews projects while Alt is held and accepts on
release would need input handling beyond Zellij's keybinding interface. [Zellij keybinding actions](https://zellij.dev/documentation/keybindings-possible-actions)

### Dev mode

Press `Ctrl+.` in Locked or Normal mode, release Ctrl, then press an action
key. Tabs created with the current project bar show `Dev` while the mode is
active. Each action returns to Locked. `Esc`, `Enter`, `Ctrl+G` or `Ctrl+.`
cancels. Unassigned keys stay in the mode.

| Key | Action |
| --- | --- |
| `E` / `X` / `T` | Focus Neovim / Codex / Terminal |
| `Y` / `G` | Open or focus Yazi / Lazygit |
| `H/J/K/L` or arrows | Focus in that direction |
| `F` | Toggle pane zoom |
| `R` | Reset the project layout |
| `P` / `Shift+P` | Search projects / open the command palette |
| `,` | Switch to the previous session |

Kitty sends `Ctrl+.` through the enhanced keyboard protocol on NixOS and
macOS. Zellij uses its `Tmux` input mode for these bindings. The project tool
and reset actions use the session registry to resolve the current project.

## Command palette

Zellij opens the command palette in a floating pane on `Alt+Shift+P`. The
catalog in [`dev`](home/.local/bin/dev) lists project commands and the native
Zellij actions used in the workflow. Search by action, shortcut or origin.
`Dev` labels bindings set by the project workflow and `Zellij` labels
bindings provided by the `unlock-first` preset. A dash marks an action without
a bound key. `Alt+Shift+P` takes over the preset's pane group-marking shortcut.

`Toggle pane zoom` uses Zellij fullscreen on the tiled pane under the
palette. Run it again to restore the previous split and pane sizes. Zellij
still has its built-in `Ctrl+G`, `p`, `f` sequence for the same operation.

[`dev.kdl`](home/.config/zellij/layouts/dev.kdl) defines the initial layout and
the template for `Reset layout` (`Ctrl+.`, then `R`). Reset puts Neovim on
the left at 60%, Codex and Terminal in the right-hand stack, and Yazi and
Lazygit in their own full-width tabs. It puts Code, Yazi and Lazygit first in
that order, expands Codex in the stack and focuses Neovim. Existing tool
processes move by pane ID, including across tabs. Missing panes start in the
project directory.

Saved sessions reopen with their saved panes. Reset reapplies the Code swap
layout and checks the resulting positions. If required, it moves the existing
panes into a fresh tab with the current project bar and editor spacer. Extra
panes stay available. A leftover tab using a reserved project tab name becomes
`Recovery <id>`. Zellij closes a tab when moving its last pane empties it.
[Zellij swap layouts](https://zellij.dev/documentation/swap-layouts)

Alt is available for direct workflow actions in Locked mode. A Zellij binding
consumes the chord before the focused application can use it. For example,
`Alt+B` moves backward by a word in Zsh, and `Alt+C` opens fzf's directory picker.
`Alt+M` and `Alt+R` reach the Snacks picker, where they maximize it and switch
regex search. `Ctrl+J` already focuses the lower LazyVim split and accepts
Zsh input. The keybinding inventory covers the audited contexts.
[Zellij and Neovim keybinding inventory](docs/dev-keybindings.md)

Among `Alt+A` through `Alt+Z`, `Alt+V` was the only chord with no binding found
in Zellij, the audited Neovim mappings and Zsh's Emacs map with fzf. `Alt+S`
also reaches Flash from Snacks picker input. Codex input was outside this audit.

## Trial notes

Zellij's agent workflow uses sessions for projects and tabs for parallel agents.
ThePrimeagen's tmux-sessionizer pairs project lookup with direct keys for known
projects. zide puts Yazi beside the editor. In this workflow Yazi gets a full
tab, so browsing and file operations have room while the editor keeps its
current context. [Zellij agent workflow](https://zellij.dev/tutorials/zellij-with-coding-agents/)
[tmux-sessionizer](https://github.com/ThePrimeagen/tmux-sessionizer)
[zide](https://github.com/josephschmitt/zide)

### 2026-11-27

An isolated Zellij 0.46.0 test with stand-ins for Neovim and Codex verified
project creation, reuse, fuzzy selection, cancellation and the comma jump.
Direct focus also worked across tabs, from fullscreen and after restoring a
saved session. Bindings declared only in the layout worked in live sessions
but disappeared on restore, so the role shortcuts live in the shared config.

On NixOS, repeated Yazi shortcuts reused a single tab in both fresh and existing
sessions. The installed Yazi displayed the project files and restarted from
its held pane. The role shortcuts took focus back to the `Code` tab.

The command palette test restored a resized split, brought a moved Codex
pane back with its existing ID, kept shell state and an extra tab, and
recreated a missing Yazi tab.

The first layout tests whether Neovim can stay visible while Codex and shell
work take turns. Compare it during a real edit → Codex → test → edit loop on the
wide monitor and on the notebook. Notice whether the right column is wide
enough for diffs, and how often terminal output needs to remain visible while
writing a Codex prompt. If those two views frequently need to be visible
together, compare the stack with a split in the same right column.

Use two projects to try the comma jump during interruptions. When a third
project enters the loop, note whether fuzzy search covers that case or whether
the hold-and-cycle gesture would save enough effort to justify another input
layer.

Using `Alt+J` for direct terminal focus conflicted with Henrik's existing
directional pane navigation. `Alt+J` moves focus down again and `Alt+T` is back
as the direct terminal shortcut while we evaluate Ctrl bindings. `Ctrl+T` in
Locked mode reaches the application. To open a Zellij tab from Locked mode,
press `Ctrl+G`, then `t`, then `n`.
