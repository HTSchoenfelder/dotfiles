# Neovim

## Active configuration

LazyVim is the standard configuration in `home/.config/nvim/`. Plain `nvim`
and the `lazyvim` shell alias both start it through the normal `nvim` app name.
The former isolated `nvim-lazyvim` test configuration is no longer used.

Catppuccin Mocha is selected through LazyVim's `colorscheme` option in
`lua/plugins/catppuccin.lua`. LazyVim supplies the Catppuccin plugin and its
integrations. The Snacks explorer, Find Files and Grep include hidden files and
directories by default, as configured in `lua/plugins/snacks.lua`. Git ignore
rules still apply. The explorer opens on the left at
35 columns. The tree lines are muted. A blue `▶` and a bold, underlined
name identify the file displayed in the editor. Directories use bold names
with `▸` for closed and `▾` for open directly before the folder icon. Git
status colors filenames and appears at the right edge alongside diagnostics.
`M` marks a modified
file, `●` marks a staged change, and `?` marks an untracked file.
The warning triangle indicates a warning, and the circled
`i` indicates an informational diagnostic. A collapsed folder can show the
highest severity in its descendants.

| Shortcut | Action |
| --- | --- |
| `Ctrl+P` | Find Files in the project root in Normal mode |
| `Ctrl+Shift+P` | Open the Neovim command palette in Normal mode |
| `Space`, `s`, `g` or `Space`, `/` | Search file contents in the project root |
| `l` in the Explorer | Show the selected file and keep focus in the tree, or toggle a directory |
| `Enter` in the Explorer | Open and focus the selected file, or toggle a directory |
| `/` in the Explorer | Show and focus the filter |
| `Esc` in the Explorer filter | Clear the filter and return to the tree |

Showing a file replaces the buffer visible in the editor window. A newly
shown file stays out of the listed buffers until opened. Loading a file can
still trigger filetype hooks and LSP attachment.

`Ctrl+P` replaces the built-in upward motion in Normal mode. Insert-mode
completion and the Snacks pickers' local `Ctrl+P` navigation keep their own
bindings. The shifted shortcut requires a terminal that distinguishes it from
`Ctrl+P`. See the [Terminal input](keyboard-input.md#zellij-boundary) configuration.

The remaining editor behavior follows LazyVim's defaults,
including Space as leader, relative line numbers, picker, completion, LSP,
formatting and keymaps. The starter's `lua/plugins/example.lua` returns an empty
spec and does not activate its example settings.

Lazygit uses `~/.config/lazygit/config.yml` from the shell, project overlays,
the Zellij project tab and LazyVim. Snacks opens the floating terminal with its
automatic Lazygit configuration disabled. The shared `nvim-remote` preset opens files in the parent
Neovim when launched there, and starts Neovim when launched directly.

The fixed ZMK layout supports native Vim sequences and Ctrl chords. The physical
input contract and Zellij's terminal navigation are documented in
[Keyboard input model](keyboard-input.md). Direct `Alt+H/J/K/L` navigation belongs
to Zellij even in Locked mode; on macOS use left Option, while right Option
remains available for AltGr characters.

## Ownership

- Nix installs Neovim and external tools on both NixOS and macOS, including
  declared language servers, formatters, linters and preview dependencies.
- `lazy.nvim` manages editor plugins from the repository's LazyVim configuration.
- LazyVim supplies editor defaults and retains its default Mason integration
  for language tools; no repository override disables Mason installation.
- Project shells may supply additional project-specific executables.

## Reference configuration

The previous custom configuration is preserved in `home/.config/nvim_t/` only
for looking up earlier settings. It is not loaded by the standard configuration.
Start it explicitly with:

```sh
NVIM_APPNAME=nvim_t nvim
```

The separate app name keeps its plugins, cache and state separate from LazyVim.
Its Telescope `Ctrl+P` mapping, `Space T W` wrapping toggle, native manual
completion and custom LSP, formatting and Ruby linting setup belong to this
reference configuration, not the active LazyVim setup.

## External tools and health checks

Nix supplies LuaRocks, Lua 5.1 compatibility and preview tools on both platforms.
LazyVim keeps LuaRocks support enabled. Both Nix package lists supply the external
health-check and preview tools:

| Package / command | Purpose |
| --- | --- |
| `ripgrep` / `rg`, `fd` | Picker search |
| `imagemagick` / `magick` | Image conversion |
| `lua51Packages.luarocks` / `luarocks` | Lua 5.1 plugin dependencies |
| `lua5.1` | Lua 5.1 compatibility command; the existing `lua` stays unchanged |
| `ghostscript` / `gs` | PDF previews |
| `tectonic` | LaTeX previews |
| `mermaid-cli` / `mmdc` | Mermaid previews |

On NixOS, Mermaid CLI uses the package's Chromium dependency. On macOS, only
the `mmdc` wrapper sets `PUPPETEER_EXECUTABLE_PATH` to the installed
`/Applications/Google Chrome.app/Contents/MacOS/Google Chrome`; other Puppeteer
processes keep their own browser configuration. Tectonic may download TeX assets
when first rendering a document.

After changing packages, activate them with `nixbuild` on NixOS or `nixbuildmac`
on macOS, then restart Neovim. If health checks still cannot find a
declared tool, inspect the active system and the editor's `PATH` before adding
duplicate package declarations.

Use `:LazyHealth` and save its report with
`:w /tmp/lazyvim-health.txt`. Snacks checks image dependencies even when its
image module is disabled. Additional Tree-sitter parsers for image rendering
remain plugin-managed; installing system tools does not enable the image module
or change LazyVim's parser selection. Which-key keymap-overlap notices and
Blink's dynamically enabled source notice are informational; keep the default
mappings and sources unless their actual behavior needs changing.
