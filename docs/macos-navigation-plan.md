# macOS navigation plan

Keep the Hyprland key sequence and the destination of the next keystroke
predictable on macOS. Start with Hammerspoon. It already resolves a selected
window by ID, calculates slot frames in Lua and calls Accessibility directly.
Revisit the geometry backend only if a specific placement or latency problem
survives the change to shortcut-driven navigation.

## What authorizes a window change

| Action | macOS navigation behavior |
| --- | --- |
| Hover, click, Command-Tab, app activation or a dialog opening | Let macOS deliver input. Observe native focus for history and the active-slot indicator. |
| Open, close, minimize, drag or resize a window outside a workflow shortcut | Leave the native result in place. Resolve eligible windows and vacancies when the next layout command needs them. |
| Reload Hammerspoon or reconnect a display | Let macOS arrange its windows. Resolve the next command against the available displays. |
| Select a window through a shortcut or its chooser | Apply the accepted choice to the captured display and slot. Clicking a row in the keyboard-opened chooser can complete the same request. Browsing rows only changes the highlight. |
| Launch an app with an app key or the application launcher (`mainMod + R`) | A bounded wait can finish the request when the identified app produces a usable window. A timeout, cancellation or superseding command ends the request. |
| Close a slot occupant with `mainMod + W` | Refill the vacated side from visible non-slot windows on that display after the requested close succeeds. A click on the native close button leaves the peer at its current size. |

This boundary covers focus, raising, restoring, closing, moving and resizing
application windows. A click can give a window native focus. Hammerspoon records
that result. A manually positioned window keeps the size and position Henrik chose
until he issues a relevant workflow command.

## Shortcut behavior to preserve

| Gesture with `mainMod` | Expected result |
| --- | --- |
| App key, `P`, or Comma Selection | Replace the focused slot. Held `F` chooses an app instance or filters by the focused app. Held `S` fills the other slot with a distinct window and keeps keyboard input on the original side. The modifiers compose. |
| Repeated comma, Shift, modifier release, Escape | Capture display, slot and filter on entry. Shift reverses cycling. Modifier release accepts once. Escape cancels even with the modifiers held. |
| `M`, `N`, `H` | Focus the other occupied slot, swap contents while keeping the focused side, or select the other display. With one display, `H` does nothing. |
| `/`, `Shift + /`, Dot Mode then `/` | Keep one slot, request two, or toggle 70:30 and 50:50 on the active display. The palette provides the same two-slot command for keyboards that omit the shifted slash event. |

Selecting the peer on the same display swaps occupants. Selecting across
displays leaves the source side vacant. macOS leaves the displaced window at
its native location. Hyprland can send it to Parking and refill after a native
close. On macOS, `Shift + /` is the explicit way to request a refill after a
native close. [Hyprland reference](hyprland-lua.md#cross-platform-interaction-model)

## Focus and input

Read native focus to identify the window receiving keyboard input. Track a
separate display and slot for the next navigation command.
For example, after `H` selects an empty display, typing still goes to the
original window. The active slot frame marks the destination for the next app
key. A chooser captures both the original focus and the intended destination
before its own search field takes input.

Review two cases on the real keyboard before changing focus policy. First,
click an untracked window on the other display and open filtered Comma
Selection with `mainMod + F + ,`.
Use that window for the app filter and its display for the new selection.
Second, type in VS Code while `S + App` starts a cold app. The next character
belongs in the same editor. If a click changes the input destination while
the app starts, the proposed policy is to abandon the pending placement.
Treat focus inside an editor, terminal or dialog as application-owned.
[Application keyboard parity](macos-keyboard-parity.md)

## Geometry backend decision

- **Hammerspoon** already accepts a specific window and an arbitrary frame.
  Keep the existing Lua frame calculation and slot state. Measure where time
  goes between accepting a selection, applying its frame and receiving the
  next keystroke. Separating the calculation alone would still leave the
  Accessibility calls on the critical path. [Hammerspoon window API](https://www.hammerspoon.org/docs/hs.window.html)
- **Go helper** is worth prototyping if native frame writes repeatedly block
  the Hammerspoon input loop. Test a one-shot helper with one identified
  window and one absolute frame. Hammerspoon would still own input, MRU,
  slot choice, cancellation and focus. The helper adds process startup,
  native window lookup, Accessibility authorization and handling of late
  completion. Establish reliable targeting for two windows of the same app
  before comparing timings. [Apple Accessibility API](https://developer.apple.com/documentation/applicationservices/axuielement_h)
- **Rectangle** provides named URL actions for halves and other presets. Its
  documented action URL takes an action name. Our background-slot command
  needs an exact window, display and frame while typing continues in another
  app. Use that case and an exact 70:30 split to evaluate Rectangle before
  considering it as the geometry backend. Disable drag snapping and other
  mouse-triggered actions for any trial. [Rectangle action URLs and snap areas](https://github.com/rxhanson/Rectangle#execute-an-action-by-url)

## Rollout

1. The shortcut boundary is in place. The regression suite checks that
   passive events produce zero native focus or frame writes and that an
   explicit navigation request can still place, restore or close its
   intended window.
2. Walk through a warm switch, cold launch, other-slot placement, cancelled
   selection and an empty second display. Record any wrong input destination,
   visible focus jump or delay in the existing [macOS tests](../work.md#macos-tests).
3. Keep the current backend if those interactions work smoothly. If an issue
   reproduces, compare the affected command against one candidate using the
   same windows, displays and ratio. Change ownership only if the candidate
   fixes that issue and preserves background typing and cancellation.
