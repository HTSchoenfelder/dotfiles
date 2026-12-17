# macOS window-management architecture

## Status

Hammerspoon is the only macOS workflow and window-management process. It owns
global input, application intentions, MRU history, chooser state and passive
two-slot geometry. It uses the supported macOS Accessibility window API
exposed by `hs.window`; AeroSpace, Stage Manager, Mission Control and native Spaces
are not workflow backends.

Hyprland remains the behavioral reference. Shortcut shape, selection lifecycle and
two-slot behavior stay aligned. macOS does not emulate Hyprland workspaces or
Parking. Visible non-slot windows on the target display supply refill candidates.

Application shortcut and text-navigation parity is a separate input concern. Its
current ownership, incomplete coverage and target contract are documented in
[macOS keyboard parity](macos-keyboard-parity.md).
The [macOS tests](../work.md#macos-tests) cover automated and live validation of
this workflow. The [navigation plan](macos-navigation-plan.md) compares the
Hyprland interactions and the options for implementing them on macOS.

## Responsibility boundaries

| Component | Responsibility |
| --- | --- |
| Hyprland | Reference interaction model and shortcut semantics |
| Hammerspoon | Global shortcuts, held-key state, Comma Selection, Dot Mode, chooser UI, application launch/focus, MRU state, MIDI, explicit window geometry and layout-slot frames |
| macOS Accessibility | Native window discovery, focus, close, minimize, restore, frame and display association |
| JankyBorders | Optional two-state alternative for global window borders; never layout or navigation |

Hammerspoon also hosts the current GUI key-remapping event tap. VS Code keeps
context-sensitive command, Monaco, Vim and terminal ownership in its native
keybinding system; Hammerspoon adds Accessibility-gated editing and navigation for
native and webview text inputs. This input boundary is intentionally documented
separately from window geometry.

Every focus, raise, restore, close, move or resize of an application window by
Hammerspoon starts with a navigation keybinding. Accepting a chooser opened by
that binding completes the request, as does placing a window launched for its
captured destination. A native focus change updates navigation state. Opening,
closing, minimizing or dragging a window in an app leaves other windows under
macOS control.

The live configuration is linked into `~/.hammerspoon` from this checkout. Its
path watcher observes the checkout directory itself so edits to linked Lua
targets trigger a reload. Reloading clears the in-memory slot identities.

The optional Catppuccin frame module draws only the retained layout slots. Its
canvases are visual and click-through; replacing the window in a slot does not
recreate or reposition that slot's frame. See the
[macOS appearance layer](macos-appearance.md) for switches, service ownership and
restore commands.

```text
keyboard
   |
   v
Hammerspoon intent and selection
   |
   v
macOS Accessibility window focus/frame operation
```

## Layout model

Hammerspoon retains per-display state in Lua memory:

```text
display ID -> { screen, desired slot count, focused side, ratio, slots [window ID?] }
active display ID -> display with the Green active-slot frame
```

Each display has at most two sides. The left side is the master. One occupied slot
fills the usable display after a layout action. Two use 70:30 or 50:50, with
`config.navigation.gap` controlling inner and outer spacing. If a side becomes
vacant outside navigation, the other window keeps its native frame. On an empty
display, the active slot frame is still drawn. `H` changes the active display even
when macOS cannot move native keyboard focus there; the next app or window action
uses that retained display and side.

App keys, `P` and Comma Selection replace the focused side. Held `S` fills the
other side, expanding one to two, without leaving focus there. Held `F` filters
`P` and Comma Selection to the focused application or requests an explicit
instance for an app key; `F + S` combines filter and placement.
A selected window in the other slot on the same display swaps identities. A
selection from another display leaves its source slot vacant and the replaced
window native and untracked on its original display. An untracked selection also
leaves the replaced window native and unchanged. Non-slot windows are neither
hidden nor minimized to emulate Parking.

Hyprland additionally uses its native urgent-window event to bring new or
existing regular urgent windows to the active workspace, focus them and mark
them in its window chooser until focus clears urgency. Their tiled or floating
state is retained. This Hammerspoon setup has no equivalent per-window urgency
signal, so this automatic placement and chooser marker are Hyprland-only.

`MainMod + /` immediately keeps the focused slot. `MainMod + Shift + /`
requests two slots at the display's remembered ratio. Dot Mode `/` toggles
between 70:30 and 50:50. `M` focuses the other occupied slot and `N` swaps
the windows while retaining the focused side.

Requesting two slots or closing a slot with `MainMod + W` refills the vacant
side with the most recently focused visible non-slot window on that display.
The close command checks that macOS has destroyed the requested window. If
it is still open after a short second check (for example, at a save prompt),
a later `MainMod + Shift + /` can request the refill.
The close command checks the original window immediately and once more after
`config.navigation.restoreDelaySeconds`. If a save dialog keeps the window
open beyond that check, a later `MainMod + Shift + /` can request a refill.
If there is no candidate, a later selection or layout shortcut can fill the
vacancy. Hidden and minimized windows remain available through explicit
selection. Background placement retains focus.

Henrik's Bluetooth keyboard can omit the slash key event for `MainMod + Shift + /`.
The existing `MainMod + Shift + P` palette runs the same `Use two slots on
focused display` action. `S + App` also creates the other slot when placing a window.

When an untracked native window has focus, choosing one slot adopts it as the
retained single slot; choosing two slots uses it as the first slot before
refilling the second. The click itself does not change window geometry.

Pointer movement preserves keyboard focus. A native click can change the input
window. Hammerspoon observes that focus for MRU order and display selection.
The next navigation action checks slot records against current windows. Changes
to display topology clear the in-memory layout. Manual moves and resizes,
native closes and display changes do not cause Hammerspoon to repair the
layout. Dot Mode reset remains an explicit layout action.

## Selection and modifiers

`F` selects an application instance or filters `P` and Comma Selection by
application. `S` targets the other slot. Shift with Comma Selection and media
selection means backward cycling, never placement or filtering. Comma Selection
queries native windows once and opens on the captured display. Repeated presses
retain the original filter and slot even after releasing `F` or `S`. Releasing a
base `MainMod` modifier accepts the highlighted row. `Esc` cancels with the
modifiers still held. Its accepted window uses the captured target side and
only swaps with another slot occupant on the same display.
Window and application choices use Hammerspoon's focus history. Held `G` display
placement is removed; `H` selects the other display without moving its existing
windows.

`I` cycles Google Chat then Google Meet, and `U` cycles Gmail then Google Calendar.
Shift starts at the second app; `F` requests an instance chooser after acceptance,
and `S` retains the other-slot destination captured when the group chooser opened.
The Google apps are identified by the bundle IDs of the installed Chrome PWAs.

## Application and terminal lifecycle

Application launch uses asynchronous `/usr/bin/open -g` tasks so a pending launch
does not intentionally steal focus. A request generation prevents a late result
from applying an obsolete layout intention. Existing hidden or minimized target
windows are restored before their Accessibility frame is changed. Already visible
windows use a synchronous focus path. Application shortcuts look up choices
within the target app. Slot validation takes one native window snapshot per
check and inspects the retained occupants. Repeating an
action skips native focus and frame calls when both already match the requested
slot, avoiding redundant Accessibility redraws.

`MainMod + J` selects Kitty and `MainMod + K` selects VS Code. Each app key
focuses the most recently used window or opens one when needed. Held `F` opens
instance selection for existing windows. A cold start places the first window
directly. Held `S` targets the other slot in both cases. Kitty keeps its current
tab and Zellij session when focused. Zellij handles session and project
selection inside the terminal.

Project tools open in tabs in the same Kitty window. Toggling the active tool
returns to the previously active Kitty tab and keeps the tool running.

Dot Mode consumes the next key and runs its action on key release, including
when the entry modifiers are still held. An unknown key or `Esc` dismisses it.
Screenshot capture starts on release of `Q`, `A` or `Z`.
`Q` opens the native region crosshair, with `Escape` to cancel. `A` captures the
visible area within the focused window's bounds if that window is on the active
display. `Z` captures the whole active display, including when `MainMod + H`
selects an empty display and native keyboard focus stays elsewhere.
With Screen Recording permission, Hammerspoon uses macOS `screencapture` to save
a timestamped PNG in `~/screenshots`, copies the image to the pasteboard and
posts a preview in Notification Center. This matches the Hyprshot sequence.

## Launcher and hardware integration

`hs.chooser` is the shared native selection surface for applications, windows,
instances, Spotify plus its player actions, emoji, snippets, commands and the
command palette. `MainMod + P` selects from all windows, `MainMod + R` opens
applications, and `MainMod + Shift + P` shows every shortcut and configured
command. `MainMod + Shift + R` lists the configured commands. These open the
native application launcher and Sound settings, control the session and power,
launch Windows App for RDP, start OBS and open the Spotify player in Kitty.
`Reset window layout` appears in both palettes with its Dot Mode `R` shortcut.
Commands without a shortcut appear by name. Choosing a Comma Selection or media
row opens its normal chooser for the final selection.
The launcher uses the captured focused slot for the selected application.
For a cold start with a known bundle ID, the launch request waits for that
application's window. Windows opened independently use native placement.
Player actions press Play/Pause, Next or Previous in the running Spotify Chrome
PWA's player controls through Accessibility. The launcher targets that same
PWA by bundle ID.
Opening the media chooser captures held `F` for instance selection and `S` for
the other slot. Repeating `Y` or reversing with Shift retains that choice.
The `Y` chooser follows the Hyprland order of Play/Pause, Spotify, Next,
Previous and Now Playing. Shift starts at Now Playing and reverses the order.
Now Playing and Dot Mode `Y` read the running Spotify PWA's accessible web
title and briefly show the track and artist without moving focus. Hyprland
also includes cover art when MPRIS provides it.

RØDECaster MIDI remains entirely in Hammerspoon. `MainMod + Backslash` sends one
absolute mute or unmute value; it does not emulate a momentary button press. The
physical mute control reports a press and release instead, so Hammerspoon toggles
its retained state only on the press and ignores the release. A narrowly scoped
echo guard prevents an outgoing mute command from being counted as another
physical press. The persisted overlay follows the primary display and remains an
assumed state after a Hammerspoon or device restart until the next interaction.

## Implemented modules

- `modules/window_repository.lua` exposes usable native windows and joins them with
  Hammerspoon MRU metadata.
- `modules/layout_planner.lua` calculates full and ratio-based split frames.
- `modules/layout_orchestrator.lua` exclusively owns the per-display slot records,
  validates them on navigation and applies the requested Accessibility operations.
  It publishes read-only snapshots to visual consumers.
- `modules/layout_observer.lua` reports native focus and changes to display topology.
- `modules/layout_borders.lua` renders event-driven Catppuccin slot frames without
  participating in layout decisions.
- Application and window navigation share the compact chooser and request gate.
- `modules/clipboard_history.lua` filters pasteboard changes and pastes the
  selected entry. `modules/clipboard_store.lua` retains up to 100 distinct
  entries in `~/Library/Application Support/Hammerspoon/clipboard.sqlite3`.
- `modules/media_controls.lua` applies the same selection lifecycle to Spotify.
- `modules/rodecaster.lua` owns MIDI discovery and reconnection, mute-button
  state commands, physical button events, persisted assumed state and its feedback
  overlay.
- `remapping.lua` owns the key-remapper lifecycle, while
  `modules/key_remapper.lua` contains the declarative, testable application
  shortcut and text-navigation translation layer. Its ownership and remaining
  application-specific work are described in
  [macOS keyboard parity](macos-keyboard-parity.md).
- Dot Mode owns screenshots, text launchers and project tool shortcuts.

## Platform differences

- Hyprland has Terminal, Display and Parking workspaces. macOS uses native
  displays and refills from visible non-slot windows on the target display.
  A displaced window keeps its native frame on its original display.
- Hyprland can place a new window or refill a slot in response to a compositor
  event. On macOS, only a navigation keybinding requests those operations.
- Hyprland can focus an empty output; macOS cannot. Hammerspoon keeps a logical
  active display and paints its active slot frame so subsequent actions target it.
- Hyprland Dot Mode can toggle physical displays. macOS Accessibility cannot, so
  Dot Mode has no `B` action.
- macOS has no extra Dot Mode window movement or fullscreen actions.
- Hammerspoon rebuilds slot state and the active display after a reload.
  Hyprland preserves slot vacancies across config reloads in the same session.

VS Code project tools require a path-bearing title such as
`~/dotfiles | Code`. Non-path titles are rejected rather than guessed.
