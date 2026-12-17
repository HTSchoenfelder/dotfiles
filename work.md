# Work

This file is the single place for postponed work and the macOS test procedure.
Backlog entries are notes, not authorization to implement them; take one up only
when Henrik explicitly requests it. The test procedure can be run when requested.

## Pending work

### macOS keyboard parity

#### Verify application input boundaries

Add a manual verification matrix for native Cocoa inputs, Chrome page and address
fields, VS Code editor/Vim/list/terminal contexts, Kitty and Secure Input.
Automated event tests cannot prove every application boundary.

### Optional system decision

GNOME Keyring currently owns the Secret Service portal. Decide separately whether
KeePassXC should ever become its backend; do not enable a competing provider by
accident.

## macOS tests

Run these checks on the Mac after changes to Hammerspoon navigation. First verify
that `~/.hammerspoon` uses this checkout and that Hammerspoon has macOS
Accessibility permission. Use disposable app windows for the live checks because
they move, resize and close windows. `mainMod` means `Option + Control + Command`.
Changes to Lua files in the checkout should trigger Hammerspoon's path watcher;
confirm a reload before testing new behavior because `~/.hammerspoon` contains
symlinks to the checkout.
The app keys are listed in the
[README quick reference](readme.md#macos--hammerspoon-quick-reference).

### Automated checks

From the repository root, check the desktop launcher with the macOS system shell,
check Lua syntax and run all mocked Hammerspoon tests.
The macOS Nix configuration provides `lua` and `luac`; these commands do not need
a running Hammerspoon session:

```sh
cd ~/dotfiles
(
  set -e
  /bin/sh -n home/.local/bin/dev
  /bin/sh -n home/.local/bin/kitty-desktop
  find home/.hammerspoon -name '*.lua' -exec luac -p {} +
  for test in tests/hammerspoon_*_test.lua; do
    lua "$test"
  done
)
```

With Hammerspoon running, check the loaded shortcut catalog and test clipboard
persistence with a disposable database.

```sh
hs -c 'dofile(os.getenv("HOME") .. "/dotfiles/tests/hammerspoon_navigation_test.lua")'
hs -c 'dofile(os.getenv("HOME") .. "/dotfiles/tests/hammerspoon_clipboard_history_test.lua")'
```

### Live checks

Connect two displays, reload Hammerspoon from its menu to clear the in-memory
slot state, and keep the Hammerspoon Console open for Lua or Accessibility errors.

1. Select an app with `mainMod + app key`. Select a different app with
   `mainMod + S + app key`: it fills the other slot without moving focus.
   `mainMod + F + S + app key`: it chooses an instance for the other slot.
   A plain app key then replaces the focused slot without changing the slot count.
   `mainMod + M` changes slot focus; `mainMod + N` swaps contents while retaining
   the focused side. Check the Green active frame and Pink inactive frame.
2. Press `mainMod + /` for one slot and `mainMod + Shift + /` for two.
   The layout changes immediately and remembers its ratio. On the Bluetooth
   keyboard also check `Use two slots on focused display` in the shortcut palette.
   Minimize the only spare window before requesting two slots. Open a new
   window from the Dock or the application's File menu. Check that it keeps
   its native size and position. Select it with `mainMod + S + P` to fill the
   other side.
   Hold `mainMod`, press `.` and then `/`. The ratio changes on release of the slash.
3. Press `mainMod + H` to change the active display. Repeat with no slot window
   on the target display: its empty slot gets the Green frame even though native
   keyboard focus cannot move there. Open `mainMod + ,` and check that its list
   appears on that display. The next app selection fills that slot.
4. Use `mainMod + P` to select a window already in a slot on the other display;
   its source slot becomes vacant and the replaced window remains native on the
   original display. Check `mainMod + S + P` for the other slot and its
   focused-application filter with `mainMod + F + S + P`.
   Close a slot window with `mainMod + W`. A recent visible non-slot window
   on the same display refills it.
   Repeat with a spare visible window but close via the title bar. The spare
   and surviving slot window must keep their frames. Repeat with the native
   minimize button and by dragging a slot window. After dragging, press
   `mainMod + /` on that window to adopt it as the single slot.
5. Start Comma Selection with `mainMod + F + S + ,`. Release `F` and `S`,
   keep holding `mainMod`, and cycle both ways. The filter and target slot stay fixed.
   Use an arrow and release `mainMod` to accept the highlighted row. Repeat and press
   `Esc` with `mainMod` held to cancel. Check `mainMod + F + K` with VS Code
   closed and with a window open. The first launch goes straight into the target
   slot. An existing window appears in the instance chooser. During a cold
   launch, select another existing app before the requested window appears.
   The late window must not displace the second selection.
   Reload Hammerspoon and confirm that the in-memory slot state resets while
   application windows retain their positions and sizes. Focus one window,
   hover over another, then type into the first. Only a native click should
   transfer input to the other window. Repeat with a chooser open and confirm
   that it retains keyboard input while the pointer moves. Click a different
   app window while the chooser is open and verify that the clicked window
   keeps keyboard focus and its frame. Reopen the chooser, highlight a
   different window and press `Esc`. The selection should be discarded.
6. Open the macOS command palette with `mainMod + Shift + P` and select
   `Use two slots on focused display`, then open the palette again and choose
   a window selection command. Confirm that both run and that canceling the catalog performs
   no action. Confirm that `Reset window layout` appears with `MainMod + . → R`
   and runs directly. Check that Dot Mode `R` resets the layout without another
   chooser. `mainMod + Shift + R` lists configured commands. Run `Notify Hallo`
   from both palettes and confirm each selection produces one notification.
   `mainMod + R` still lists applications and `mainMod + P` still lists windows.
7. Use `mainMod + I` and `mainMod + U` to cycle Chat/Meet and Gmail/Calendar.
   Shift starts at Meet or Calendar, and release of `mainMod` accepts the current
   app. Check `F` for instance selection and `S` for the other slot without
   moving focus from the original side. Then use `mainMod + Y` and confirm that
   the order is Play/Pause, Spotify, Next, Previous and Now Playing.
   Start playback in the Spotify Chrome PWA, focus another app, select each
   player action and release `mainMod`. Check with another browser video active.
   Only the Spotify PWA responds. The Spotify
   entry activates the installed PWA in the selected slot. Open `Y` with `F`
   and `S` held, release them while cycling, and choose Spotify. The instance
   chooser must target the other slot and retain focus on the original side.
   Check that Now Playing and Dot Mode `Y` briefly show its track and artist while focus
   stays in the other app. Check that Shift starts on Now Playing and cycles
   backwards. Cancel once to verify that canceling sends no media action.
8. Copy two text values and an image outside a password manager. Press
   `mainMod + V`, filter the chooser and select each older item in turn. The
   chooser closes, the original window regains focus and the selected text or
   image is pasted. Copy a value in KeePassXC and confirm it does not appear.
   Reload Hammerspoon and confirm that the text and image still paste and the
   excluded item stays absent.
9. In TextEdit, check `Ctrl+N/O/P` for New/Open/Print. In Chrome, check that
   `Ctrl+P` still searches tabs and `Ctrl+T` opens a tab. Find text with multiple
   matches and navigate with `Ctrl+G` and `Ctrl+Shift+G`. `Ctrl+Click` on a link
   opens a background tab and `Ctrl+Shift+Click` activates the new tab. In VS
   Code, test `Ctrl+A/C/X/V/Z/Y` in Quick Open/search inputs and extension
   webview inputs such as Codex Chat using disposable text. Repeat the VS Code
   checks on NixOS: the shared bindings use the same keys and context boundaries
   on both platforms, including actions that match Linux defaults. Verify
   copy/paste in Explorer and lists, and `Ctrl+S/W/B` and other workbench actions
   outside editor text. In a disposable editor, test Normal, Insert, Visual and
   command-line modes: `Ctrl+E`, `Ctrl+Shift+E/G/F`, `Ctrl+Alt+S`,
   `Ctrl+Alt+I`, `Ctrl+P` and `Ctrl+Shift+P` must perform their workbench actions
   from every mode. `Ctrl+E` replaces VSCodeVim Normal-mode scrolling. Check whether
   `Ctrl+Alt+I` focuses the Codex view and whether its chat input receives the
   text cursor. The added GUI editing translation must never run in Monaco.
   Existing explicit Quick Open/MRU/terminal workbench exceptions still apply.
   Check `Ctrl+Shift+F` from both editor text and the sidebar; Edit > Find in
   Files and the Search sidebar must both show `Ctrl+Shift+F` on macOS.
   In Kitty/Zsh with Zellij Locked, check the standard Emacs keys `Alt+B/F`
   for word navigation and `Ctrl+A/E` for current-line boundaries on both
   platforms. In the integrated terminal, `Ctrl+A` still belongs to the shell,
   while `Ctrl+E` returns to the editor. In Zellij, test
   its default Normal-mode `Ctrl+P` and `Alt+F` actions, then enter Locked mode
   with `Ctrl+G` and check that those keys reach Zsh or Neovim. Compare
   `Ctrl+P/C` in the integrated terminal with Kitty/Zsh;
   `Ctrl+P` must open Quick Open and `Ctrl+E` must focus the editor in VS Code.
   The view, palette and Save All shortcuts must also run from terminal focus.
   `Ctrl+J` must hide the terminal, reopen it on the next press outside
   Vim Insert mode, and create one when none exists. In Vim Insert mode it must
   still insert a line break. Select harmless output and verify
   `Ctrl+Shift+C`, then paste harmless text using `Ctrl+Shift+V` in both terminals.
   In a disposable Zellij project, enter Dev mode with `Ctrl+.`. Check direct
   focus with `E/X/T/Y/G` and cancel with `Esc`. Move a tool pane to another
   tab, put Lazygit before Code and zoom the editor. Press `Ctrl+.`, then
   `R` and check that Code, Yazi and Lazygit are back in order, the split
   and stack are restored, and the moved tools retain their running state.
   Focus Finder and press `mainMod + Shift + K`. Finder should keep focus.
   Press `mainMod + J` to focus Kitty with its current session. In Kitty, switch
   projects with `Alt+P` and open the Session Manager with `Alt+Shift+S`. Add an extra tab
   in a disposable project and stop its session. Reopen it from the picker and
   confirm that the standard tabs open and the tools start immediately.
   Switch to a regular session, close Kitty and reopen it via `mainMod + J`.
   Verify that Kitty reattaches to the same pane IDs.
   With a regular shell tab active in Kitty, open a project tool from VS Code.
   Toggle the same tool again and confirm that Kitty returns to that shell tab.
   Press `mainMod + K` with VS Code closed, then again with another app focused.
   Check `F + K` for instance selection and `S + K` for the other slot.
10. In KeePassXC, use a disposable database with dummy credentials and TOTP.
    Check `Ctrl+B/C/U/T/Y` (username/password/URL/TOTP/password plus TOTP),
    `Ctrl+Shift+B/C/T` (visibility/show TOTP), `Ctrl+F`, new/edit/clone entry,
    settings, save and `Ctrl+L`/`Ctrl+Shift+L`. With two disposable databases,
    check `Ctrl+Tab`, `Ctrl+Shift+Tab`, `Ctrl+PageUp/PageDown`, `Alt+1..9` and
    `Ctrl+F4`. Test entry Auto-Type through `Ctrl+Shift+V` only into a disposable
    text field. Confirm normal text editing and that clipboard history still
    excludes KeePassXC. Do not change global Auto-Type or Secret Service settings.
11. Enter Dot Mode and release `Q` to start the region selector. Drag a rectangle,
    then check the PNG in `~/screenshots`, paste the image and confirm the preview
    notification. Repeat `Q` and cancel with `Escape`; the file count and clipboard
    should stay the same. Use `A` on a disposable window and `Z` on each display.
    Repeat `Z` after selecting an empty display with `mainMod + H` while keyboard
    focus stays on the former display. Confirm `A` takes no capture in that state.

### Failure handling and report

When running this as a coding task, fix failures in the repository, update tests
and affected documentation, and rerun the relevant checks plus `git diff --check`.
Report the automated results, which live cases were actually observed on macOS,
any Hammerspoon Console errors, and any cases that could not be verified. Do not
claim a live pass from mocked tests alone. Do not commit changes unless requested.
