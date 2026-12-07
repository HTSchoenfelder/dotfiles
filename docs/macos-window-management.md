# macOS window-management architecture

## Status

Hammerspoon is the only macOS workflow and window-management process. It owns
global input, application intentions, MRU history, chooser state and passive
two-slot geometry. It uses the supported macOS Accessibility window API
exposed by `hs.window`; AeroSpace, Stage Manager, Mission Control and native Spaces
are not workflow backends.

Hyprland remains the behavioral reference. Shortcut shape, selection lifecycle and
two-slot behavior stay aligned. macOS does not emulate Hyprland workspaces or
Parking; non-slot native windows form the logical refill pool.

Application shortcut and text-navigation parity is a separate input concern. Its
current ownership, incomplete coverage and target contract are documented in
[macOS keyboard parity](macos-keyboard-parity.md).
The [macOS tests](../work.md#macos-tests) cover automated and live validation of
this workflow.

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

Hammerspoon changes frames for explicit selection, close/refill and new-window
actions. It keeps only two slot identities per display in memory, not a model of
every native window. It does not run a permanent reflow loop, create virtual
workspaces or hide unrelated applications.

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
fills the usable display; two use 70:30 or 50:50, with `config.navigation.gap`
controlling inner and outer spacing. If a desired side is vacant, its identity is
remembered while the remaining window fills the display. On an entirely empty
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

`MainMod + /` opens a three-entry Comma Selection: one full-screen slot, two
50:50 slots and two 70:30 slots. Repeating `/` cycles the entries; releasing
`MainMod` applies the selected layout to the display captured when the chooser
opened. The chooser does not change geometry before acceptance. Either two-slot
choice immediately refills the other side from the non-slot MRU pool, restoring
a hidden or minimized candidate when needed. Background placement raises its
window without focusing it, so filling the other side does not distort MRU order.
Dot Mode `M` still toggles the ratio per display. `M` focuses the other occupied
side; `N` swaps contents while focus remains on the same visual side. Closing a
slot window refills its side from the most recently focused usable non-slot
window. If there is no candidate, a later normal window can fill the vacancy.
Window-created and close notifications trigger discrete updates; there is no
continuous tiler.

Hyprland retains direct `/` and `Shift + /` actions. On Henrik's Bluetooth
keyboard, the physical four-modifier `MainMod + Shift + /` chord sends no `/`
key event to Hammerspoon. The macOS layout chooser provides both actions and
an explicit ratio choice through the reliable three-modifier chord.

When an untracked native window has focus, choosing one slot adopts it as the
retained single slot; choosing two slots uses it as the first slot before
refilling the second. The click itself does not change window geometry.

Clicking or focusing an untracked native window only changes the active display;
it never adopts or resizes that window. Manual movement of a tracked window
removes it from its slot. Display topology changes clear the in-memory slot
records so the next explicit action adopts the focused native window.
`clearScreen` and Dot Mode reset remain explicit layout reset actions.

## Selection and modifiers

`F` selects an application instance or filters `P` and Comma Selection by
application. `S` targets the other slot. Shift with Comma Selection and media
selection means backward cycling, never placement or filtering. Comma Selection
queries native windows once, cycles locally and accepts on base `MainMod` release.
Its accepted window uses the captured target side, including across displays, and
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
windows use a synchronous focus path with no timer. Application shortcuts query only the target
application's windows instead of inventorying every desktop window. Repeating an
action skips native focus and frame calls when both already match the requested
slot, avoiding redundant Accessibility redraws.

`MainMod + K` focuses the most recently used VS Code window or opens one when
needed. Held `F` opens instance selection and `S` targets the other slot.
Zellij handles session and project selection inside the focused terminal.

Project tools open in tabs in the same Kitty window. Toggling the active tool
returns to the previously active Kitty tab and keeps the tool running.

Dot Mode dismisses its notice and starts capture on release of `Q`, `A` or `Z`.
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
The launcher places an existing application window in the captured focused slot;
new native windows are assigned from window-created events.
Player actions send native macOS media-key press/release pairs to the active
player. The Spotify launcher targets the installed Chrome PWA by bundle ID.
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
  applies explicit Accessibility operations and retains vacancies across close
  events. It publishes read-only snapshots to visual consumers.
- `modules/layout_observer.lua` debounces native window and display events and
  reports them to the orchestrator without owning or mutating layout state.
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

- Hyprland has Terminal, Display and Parking workspaces; macOS has no workflow
  workspaces. Native non-slot windows supply refill candidates instead of Parking;
  a replaced cross-display target remains native rather than being parked.
- Hyprland can focus an empty output; macOS cannot. Hammerspoon keeps a logical
  active display and paints its active slot frame so subsequent actions target it.
- Hyprland Dot Mode can toggle physical displays. macOS Accessibility cannot, so
  Dot Mode has no `B` action.
- macOS has no extra Dot Mode window movement or fullscreen actions.
- Hammerspoon rebuilds slot state and the active display after a reload.
  Hyprland preserves slot vacancies across config reloads in the same session.

VS Code project tools require a path-bearing title such as
`~/dotfiles | Code`. Non-path titles are rejected rather than guessed.
