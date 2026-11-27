# Development workflow

One Zellij session per project directory keeps the editor, Codex conversation,
shell state and file manager together. Switching away leaves them running. A Git
worktree has its own session because its directory is different.

## First layout

Neovim starts focused on the left with 60% of the width. Codex starts expanded
in the right-hand stack, with Terminal one keystroke away in the same space.
All three start in the project directory. The stack gives Codex and terminal
output the full height of the right side. Only one of the two is visible at a
time.

The Neovim Explorer opens at the left edge of the editor. The `Codex` and
`Terminal` labels sit side by side above the expanded pane. The status row
above Neovim shows the active file relative to the project root. A `●` marks
unsaved changes. The dashboard leaves the row blank. The two header rows
align the rounded frames and their content.

The `Code` tab holds those three panes. `Yazi` has its own tab and uses the
full terminal width. It stays open while working in the `Code` tab. On a new
session it starts in the project directory. Pressing `Alt+Y` in a project
session created under the old layout adds the tab using Neovim's working
directory when available, or the working directory of the focused pane.
Keep the `Yazi` tab name for the shortcut. After exiting with `q`, press Enter
in the held pane to start Yazi again. The shell command `y` still opens its
Kitty overlay when image previews are needed.

Run `dev` from anywhere in a Git project to open its root. Outside Git, `dev`
opens the current directory. Pass `dev <directory>` to use that exact directory.
Running `dev` again for the same directory reuses the session and its panes.
If Neovim or Codex exits, Enter in its held
pane restarts the command. Zellij can also restore saved sessions after a server
exit, with saved commands waiting for Enter.

## Names

`dev` names each session after the project directory. If that name is taken,
it adds the parent folder, as in `dotfiles · work`, and a number if needed.
The local project registry maps the name to its full path. Opening a running
legacy project through `dev` renames it in place. Open a saved legacy project
once to restore it, then run `dev` again to update its name.
Existing shells keep their original environment. Use `zellij --session <name>`
for native CLI actions from a shell created before the rename.
In [`dev.kdl`](home/.config/zellij/layouts/dev.kdl), `tab name=` sets `Code` and
`Yazi`, and `pane name=` labels `Neovim`, `Codex`, `Terminal` and `Yazi`.
The default tab template displays a blue folder icon, the session name, and
rounded Nerd Font tabs on one line. `dev.kdl` pins zjstatus to v0.25.0 and
configures its tab colors.
On first load, Zellij asks for the plugin's permissions,
including `RunCommands`. The configured bar has no shell command widgets.
Rounded pane frames show the tool names and use the same space as square
frames. The role shortcuts also identify
older panes by their running commands and restore their names. The Codex
conversation title remains visible inside Codex. `Alt+P` shows project names
and known paths, so equal folder names can be distinguished. The internal
session ID stays the same when switching via the chooser.

The project tab bar shows `↑ Scroll` or `↑ Search` while working in those
Zellij modes. Zellij 0.46 exposes a numeric position to status plugins in
single-pane title layouts. The horizontal stack with full frames uses the
mode indicator. The native Session Manager lists the running sessions.

## Navigation

| Shortcut | Action |
| --- | --- |
| `Alt+P` | Search project sessions by name or recorded path. Enter switches and Esc cancels. Use `dev` to open a project for the first time. |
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

## Command palette

Zellij opens `dev --commands` in a floating pane on `Alt+Shift+P`. The script
uses the same fzf interface as the project chooser. Enter runs the selected
command and Esc dismisses the palette. It includes `Reset layout`, `Switch
project`, `Session Manager`, and the same tool names shown in the pane frames.
`Alt+Shift+P` takes over the preset's pane group-marking shortcut.

[`dev.kdl`](home/.config/zellij/layouts/dev.kdl) is the standalone layout used
when creating a project session. `Reset layout` uses a named native swap
layout to arrange the `Code` tab. It brings existing tool panes back by ID,
starts missing tools, and restores the `Yazi` tab if needed. When upgrading an
older session, it moves the existing tools into a `Code` tab with the current
header and editor spacer. A `Yazi` tab containing leftover panes from the older
reset is kept as `Recovery <id>` so its processes stay available. Zellij closes a tab if
moving its last pane empties it. [Zellij swap layouts](https://zellij.dev/documentation/swap-layouts)

Alt is available for direct workflow actions in Locked mode. A Zellij binding
consumes the chord before the focused application can use it. For example,
`Alt+B` moves backward by a word in Zsh, and `Alt+C` opens fzf's directory picker.
`Alt+M` and `Alt+R` reach the Snacks picker, where they maximize it and switch
regex search. `Ctrl+J` already focuses the lower LazyVim split and accepts
Zsh input. `Ctrl+Alt+E/X/J` are candidates for direct focus. See the
[Zellij and Neovim keybinding inventory](docs/dev-keybindings.md) for the audit.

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
