# Direct Dev Workflow keybindings

Snapshot from Zellij 0.46.0, Neovim 0.12.6 with LazyVim, and Zsh 5.9.2 with
fzf 0.75.0 on NixOS. The letter tables cover `Ctrl+A` through `Ctrl+Z` and
`Alt+A` through `Alt+Z`. A `-` means no binding was found in that column's
context. A prefix such as `Ctrl+W` still occupies the chord. Zellij handles its
bindings before the focused application receives input. Codex's own shortcuts
and mouse gestures are outside this inventory.

## Alt letters

The Neovim column includes the regular editor and the audited Snacks views.
The Zsh column shows the Emacs keymap with the configured fzf integration.

| Shortcut | Zellij Locked and Normal | Neovim and Snacks | Zsh with fzf |
| --- | --- | --- | --- |
| `Alt+A` | - | - | Execute and retain the input |
| `Alt+B` | - | Browse GitHub item or toggle buffer mappings in the respective picker | Move back one word |
| `Alt+C` | - | - | Pick a directory with fzf |
| `Alt+D` | - | Inspect picker item | Delete next word |
| `Alt+E` | Focus Neovim pane in a project | - | - |
| `Alt+F` | Toggle floating panes | Toggle following symlinks in picker | Move forward one word |
| `Alt+G` | - | Toggle global mappings in Keymaps picker | Restore saved input |
| `Alt+H` | Focus left, or previous tab at the edge | Toggle hidden files in picker | Show command help |
| `Alt+I` | Move tab left | Toggle ignored files in picker | - |
| `Alt+J` | Focus pane below | Move line or selection down | - |
| `Alt+K` | Focus pane above | Move line or selection up | - |
| `Alt+L` | Focus right, or switch tabs at the edge | - | Lowercase word |
| `Alt+M` | - | Toggle picker maximize | - |
| `Alt+N` | Create pane | - | Search history forward |
| `Alt+O` | Move tab right | - | - |
| `Alt+P` | Search known projects | Toggle picker preview | Search history backward |
| `Alt+Q` | - | - | Save input for later |
| `Alt+R` | - | Toggle regex in picker input | - |
| `Alt+S` | - | Flash jump in picker input | Check spelling of word |
| `Alt+T` | Focus Terminal pane in a project | - | Transpose words |
| `Alt+U` | - | - | Uppercase word |
| `Alt+V` | - | - | - |
| `Alt+W` | - | Cycle picker windows | Copy selection into kill ring |
| `Alt+X` | Focus Codex pane in a project | - | Execute Zsh editing command by name |
| `Alt+Y` | Focus the project Yazi tab. Pass through in other sessions. | - | Cycle through kill ring entries |
| `Alt+Z` | - | - | Repeat last named editing command |

## Ctrl letters

The Neovim columns combine built-in commands and the loaded LazyVim mappings.
View-specific overrides are listed below. TTY actions for `Ctrl+C` and `Ctrl+Z`
are shown in the Zsh column because they matter when rebinding these keys.

| Shortcut | Zellij Locked | Neovim Normal | Neovim Insert / Replace | Neovim command-line | Zsh with fzf |
| --- | --- | --- | --- | --- | --- |
| `Ctrl+A` | - | Increment a number | Insert previous insertion | Insert all completions | Start of line |
| `Ctrl+B` | - | Page up or scroll Noice documentation | Scroll Noice or completion documentation up | Start of command line | Move back one character |
| `Ctrl+C` | - | Interrupt | Leave Insert | Cancel | Clear prompt input or interrupt foreground job |
| `Ctrl+D` | - | Half-page down | Unindent | List completions | Delete character, list completions, or EOF on empty input |
| `Ctrl+E` | - | Scroll down one line | Copy character from below, or cancel completion | End of command line, or cancel completion | End of line |
| `Ctrl+F` | - | Page down or scroll Noice documentation | Scroll Noice or completion documentation down. Can reindent with `cindent`. | Open command-line window | Move forward one character |
| `Ctrl+G` | Unlock | Show file and position | Undo and movement prefix | Next incremental-search match | Abort editing current input |
| `Ctrl+H` | - | Focus left editor split | Backspace | Backspace | Delete previous character |
| `Ctrl+I` | - | Jump forward | Tab | Complete with default `wildchar` | Completion with fzf |
| `Ctrl+J` | - | Focus lower editor split | New line | Execute command | Accept line |
| `Ctrl+K` | - | Focus upper editor split | Digraph prefix or completion signature help | Digraph prefix | Delete to end of line |
| `Ctrl+L` | - | Focus right editor split | Add one character from the active completion | Complete common prefix | Clear screen |
| `Ctrl+M` | - | First nonblank character of next line | New line | Execute command | Accept line |
| `Ctrl+N` | - | Move down | Next completion | Next completion or history | Move down a line or in history |
| `Ctrl+O` | - | Jump backward | Run one Normal command | - | Accept line and recall next history entry |
| `Ctrl+P` | - | Find project files | Previous completion | Previous completion or history | Move up a line or in history |
| `Ctrl+Q` | - | - | Quote next character | Quote next character | Save input for later |
| `Ctrl+R` | - | Redo | Insert from a register | Insert from a register or cursor context | Search history with fzf |
| `Ctrl+S` | - | Save | Save | Toggle Flash search | Search history forward |
| `Ctrl+T` | - | Return from tag jump | Indent | Previous incremental-search match | Pick files with fzf |
| `Ctrl+U` | - | Half-page up | Delete entered text and start an undo block | Delete back to command start | Delete whole line |
| `Ctrl+V` | - | Start blockwise Visual | Quote next character | Quote next character | Quote next character |
| `Ctrl+W` | - | Window command prefix | Delete previous word and start an undo block | Delete previous word | Delete previous word |
| `Ctrl+X` | - | Decrement a number | Completion prefix | - | Editing prefix, including `Ctrl+X` then `Ctrl+E` |
| `Ctrl+Y` | - | Scroll up one line | Copy character from above, or accept completion | Copy modeless selection, or accept completion | Yank from kill ring |
| `Ctrl+Z` | - | Suspend Neovim | Insert literal control character | Trigger completion | Suspend foreground job via TTY |

TTY flow control can consume `Ctrl+Q` or `Ctrl+S` when enabled. Neovim reserves
`Ctrl+X` for completion in command-line mode. In Insert mode the built-in LSP
signature-help binding on `Ctrl+S` is overridden by LazyVim's save mapping.

### Unassigned letters

| Scope | Modifier | Unassigned letters |
| --- | --- | --- |
| Zellij Locked | Ctrl | `A–F`, `H–Z` |
| Zellij Locked and Normal in a project | Alt | `A/B/C/D/G/M/Q/R/S/U/V/W/Z` |
| Zellij and audited Neovim contexts | Ctrl | - |
| Zellij project and audited Neovim contexts | Alt | `A/C/Q/U/V/Z` |
| Zellij, audited Neovim contexts, and Zsh with fzf | Ctrl | - |
| Zellij, audited Neovim contexts, and Zsh with fzf | Alt | `V` |

## Zellij

### Additional direct keys

| Shortcut | Mode | Action |
| --- | --- | --- |
| `Ctrl+.` | Locked, Normal | Enter Dev mode for a one-shot action |
| `Alt+Left/Right` | Locked, Normal | Focus left/right, or switch tabs at the edge |
| `Alt+Up/Down` | Locked, Normal | Focus pane above/below |
| `Alt+=` or `Alt++` | Locked, Normal | Increase pane size |
| `Alt+-` | Locked, Normal | Decrease pane size |
| `Alt+[` / `Alt+]` | Locked, Normal | Previous/next swap layout |
| `Alt+,` | Locked, Normal | Switch to previous session |
| `Alt+Shift+P` | Locked, Normal | Open Zellij command palette |
| `Alt+Shift+S` | All input modes | Open the native Session Manager |

The command palette shows whether shortcuts come from `Dev` or the native
`Zellij` preset. `Toggle pane zoom` uses Zellij fullscreen, also available
in the preset via `Ctrl+G`, `p`, `f`.

### Dev mode

Press `Ctrl+.`, then the action key. Each action returns to Locked.

| Key | Action |
| --- | --- |
| `E` / `X` / `T` | Focus Neovim / Codex / Terminal |
| `Y` / `G` | Open or focus Yazi / Lazygit |
| `H/J/K/L` or arrows | Focus left/down/up/right |
| `F` | Toggle pane zoom |
| `R` | Restore project pane and tab positions |
| `P` / `Shift+P` | Search known projects / open the command palette |
| `,` | Switch to the previous session |
| `Esc` / `Enter` / `Ctrl+.` / `Ctrl+G` | Return to Locked |

### Mode-specific bindings

| Input mode | Additional or different direct Ctrl and Alt actions |
| --- | --- |
| Normal, Pane, Tab, Resize, Move, Scroll, Search, Enter Search, Session | `Ctrl+G` locks. `Ctrl+Q` requests quit. |
| Scroll | `Ctrl+B/F` page up/down. `Ctrl+C` jumps to the bottom and locks. `Alt+H/J/K/L` and `Alt+Arrow` navigate and lock. |
| Search | `Ctrl+B/F` page up/down. `Ctrl+C` jumps to the bottom and locks. |
| Enter Search | `Ctrl+C` returns to Scroll mode. |
| Rename Pane, Rename Tab, Rename Session | `Ctrl+C` returns to Locked, like Enter. |

### Native Session Manager

| Shortcut | View | Action |
| --- | --- | --- |
| `Alt+W` | Sessions | Create a session in a window |
| `Alt+X` | Sessions | Disconnect other clients from this session |
| `Ctrl+L` | Sessions | Create a session with a layout |
| `Ctrl+R` | Sessions | Rename this session |
| `Ctrl+A` | Sessions | Save this session |
| `Ctrl+C` | Sessions | Clear the search |
| `Alt+Enter` | Inbox preview | Toggle keyboard input to the previewed pane |

Press `F1` in the native Session Manager for the current view's full help.
Print the installed preset with
`zellij setup --dump-keybinds unlock-first`. Local bindings are at the end of
[`config.kdl`](../home/.config/zellij/config.kdl).

## Neovim mappings

These global mappings were collected after LazyVim's `VeryLazy` event in a
real terminal. The mode names below refer to Neovim windows and buffers.

| Shortcut | Modes | Action |
| --- | --- | --- |
| `Ctrl+H/J/K/L` | Normal | Focus the left, lower, upper or right editor split |
| `Ctrl+Arrow` | Normal | Resize the editor split |
| `Ctrl+B/F` | Normal, Insert, Select | Scroll backward/forward, including Noice LSP documentation when present |
| `Ctrl+P` | Normal | Find project files |
| `Ctrl+Shift+P` | Normal | Open command palette |
| `Ctrl+S` | Normal, Insert, Visual, Select | Save file |
| `Ctrl+S` | Command-line | Toggle Flash search |
| `Ctrl+Space` | Normal, Visual, Operator-pending | Expand the Treesitter selection |
| `Ctrl+U/W` | Insert | Delete entered text / previous word with an undo boundary |
| `Ctrl+/` and `Ctrl+_` | Normal, Terminal | Focus the Snacks project terminal |
| `Alt+J/K` | Normal, Insert, Visual, Select | Move the line or selection down/up |

Zellij consumes `Alt+J/K` for pane movement in Locked and Normal mode. Those
two LazyVim mappings can be used in a Kitty window running Neovim directly.
Kitty itself consumes `Ctrl+Shift+C/V` for clipboard copy/paste.

## Neovim built-in controls by context

Other built-in chords include `Ctrl+@` in Insert, `Ctrl+[` for Escape,
`Ctrl+]` for tags or abbreviations, `Ctrl+^` for the alternate buffer or
language mappings, and `Ctrl+_` for reverse insertion when enabled.
`Ctrl+Tab` in Normal jumps to the last accessed tab. `Ctrl+Left/Right` move
by words in Normal, Insert and Command-line. `Ctrl+Home/End` move to the file
boundaries in Normal and Insert. `Ctrl+Shift+Q/V` can share the behavior of
`Ctrl+Q/V` depending on terminal encoding. `Ctrl+Space`, `Ctrl+2` and
`Ctrl+6` can arrive as control-character aliases on legacy terminals.

Visual mode inherits applicable Normal commands and adds selection-specific
behavior. `Ctrl+A/X` change selected numbers, `Ctrl+C` ends selection,
`Ctrl+G` toggles Visual/Select, `Ctrl+V` toggles blockwise Visual, and
`Ctrl+]` uses the selection as a tag. In Select mode, `Ctrl+H` deletes the
selection, `Ctrl+O` runs one Visual command, and `Ctrl+R` selects a register.
Operator-pending mode uses Normal motions, including mapped `Ctrl+Space`.
`Ctrl+\` is a built-in prefix. In Terminal mode, `Ctrl+\` followed by `Ctrl+N`
or `Ctrl+O` leaves Terminal mode or runs one Normal command.

See `:help index` and `:help visual-mode` for the full built-in command index,
including continuation keys. Unmapped Alt can have Escape-prefix behavior in
some terminal modes. [Neovim command index](https://neovim.io/doc/user/vimindex/)

## Contextual Neovim mappings

| Context | Direct Ctrl and Alt chords |
| --- | --- |
| Snacks picker | `Alt+D` inspect, `Alt+F` follow symlinks, `Alt+H/I` hidden/ignored files, `Alt+M` maximize, `Alt+P` preview, `Alt+R` regex in the input, `Alt+W` cycle picker windows. |
| Snacks picker | `Ctrl+A` select all, `Ctrl+B/F` scroll preview, `Ctrl+D/U` scroll results, `Ctrl+J/K` or `Ctrl+N/P` move down/up, `Ctrl+Q` quickfix, `Ctrl+S/V` open split/vertical split, `Ctrl+T` open tab. |
| Snacks picker input | `Alt+S` Flash jump, `Ctrl+Up/Down` history, `Ctrl+C` cancel, `Ctrl+W` delete word, `Ctrl+G` toggle live search. In the results list, `Ctrl+G` prints the path. |
| Snacks Explorer | `l` shows a file without moving focus. Enter opens and focuses it. On a directory both keys toggle the tree node. `/` shows the filter and `Esc` in the filter clears it. `Ctrl+C` sets tab working directory. `Ctrl+T` opens a terminal. |
| Snacks source overrides | Buffers and marks use `Ctrl+X` to delete an entry. Git branch picker uses `Ctrl+A/X` to add/delete a branch. Git status and diff use `Ctrl+R` to restore. GitHub pickers use `Alt+B` to browse and `Ctrl+Y` to copy. |
| Snacks source overrides | Projects uses `Ctrl+E/F/G/R` to open Explorer/files/grep/recent files, `Ctrl+W` to set the tab directory, and `Ctrl+T` to open a new tab and reopen the picker. Keymaps uses `Alt+G/B` to toggle global/buffer keymaps. Scratch uses `Ctrl+N/X` to create/delete. Yank history uses `Ctrl+Y` to add and `Ctrl+Shift+Y` to delete. |
| blink.cmp in Insert | `Ctrl+Space` completion/documentation, `Ctrl+E` cancel, `Ctrl+Y` accept, `Ctrl+N/P` next/previous, `Ctrl+B/F` scroll docs, `Ctrl+K` signature. |
| blink.cmp in Command-line | `Ctrl+Space` completion, `Ctrl+N/P` next/previous, `Ctrl+Y` accept, `Ctrl+E` cancel. |
| Trouble | `Ctrl+S/V` jump in split/vertical split. |

Plugins and filetypes can add buffer-local chords, and individual Snacks
sources can override the defaults above. In the actual view, use
`:verbose map <buffer>`, `:verbose imap <buffer>`, `:verbose cmap <buffer>`
or `:verbose tmap <buffer>` for its exact active map. For a single chord,
`:verbose nmap <C-j>` also reports where it was defined.

## Additional Zsh controls

| Shortcut | Action in the Emacs keymap |
| --- | --- |
| `Alt+0` through `Alt+9` | Build a numeric argument |
| `Alt+-` | Make the numeric argument negative |
| `Alt+.` / `Alt+_` | Insert the last argument of the previous command |
| `Alt+Space` / `Alt+!` | Expand history in the current input |
| `Alt+"` / `Alt+'` | Quote the selected region or the entire line |
| `Alt+$` | Check the spelling of the current word |
| `Alt+<` / `Alt+>` | Go to the beginning/end of the buffer or history |
| `Alt+?` | Identify the command at the cursor |
| `Alt+\|` | Go to the column specified by the numeric argument |
| `Alt+Backspace` | Delete the previous word |
| `Ctrl+Space` | Set the selection mark using the terminal's `Ctrl+@` alias |
| `Ctrl+_` | Undo |

`Alt+Shift+A/B/C/D/F/G/H/L/N/P/Q/S/T/U/W` also have Zsh bindings. They repeat
the corresponding unshifted action in the stock Emacs map. `Alt+Shift+C`
capitalizes a word, while fzf overrides the unshifted `Alt+C` for directory
selection.

Use `bindkey -M emacs` in an interactive Zsh to see the exact key sequences
and widget names. In the output, `^[` denotes the Escape prefix used for Alt.
