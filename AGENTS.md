# AGENTS.md

These instructions apply to the entire repository.

## Working rules

- Communicate with Henrik in German unless asked otherwise.
- Keep responses concise and direct by default. Provide detailed explanations
  only when explicitly requested.
- Write UI text, documentation headings, shortcut descriptions, code identifiers
  and comments in English. Preserve external application and window titles.
- This is a personal power-user repository. Optimize for Henrik's workflow and
  keep launchers, choosers and overlays free of onboarding text and keyboard hints.
- Inspect the repository and current diff before editing. Preserve unrelated work.
- Prefer small, reviewable changes. Do not commit, push, reset or rebase unless
  explicitly requested.
- Implement agreed behavior with the simplest direct solution. Add abstractions,
  fallback layers and special cases only when a concrete requirement needs them.
- In shared configuration, declare shared behavior once for all platforms, even
  when it matches a platform default. Use platform conditions only for necessary
  technical differences; retain context boundaries such as editor and terminal
  focus.
- Update every affected document and shortcut reference with each behavior or
  architecture change. Always inspect `readme.md`.
- `work.md` is the single backlog and macOS test document. Only act on a pending
  work entry when Henrik explicitly requests it.
- Explain ownership boundaries and material trade-offs before broad architecture
  changes.

## Product and architecture

Hyprland defines the reference workflow. macOS should preserve its shortcut shapes,
modifier combinations, action semantics and selection lifecycle wherever reliable.
Behavioral parity matters more than using identical platform mechanisms. Document
any deliberate difference that affects muscle memory.

The macOS architecture is:

- Hammerspoon owns global input, held-key state, Comma Selection, Dot Mode,
  `hs.chooser`, application intentions, MRU state, MIDI integration and passive
  two-slot geometry through macOS Accessibility.
- macOS owns native windows and displays. Mission Control Spaces, Stage Manager
  and third-party window managers are not workflow backends.
- A navigation keybinding must initiate every Hammerspoon action that focuses,
  raises, restores, closes, moves or resizes an application window. Native focus
  changes may update MRU history and the active slot. Pointer movement, window
  lifecycle events, display changes and reloads must never trigger placement
  or focus changes. Do not hide unrelated windows to emulate Parking.

The active design is documented in `docs/macos-window-management.md`.

## Configuration ownership

- Use the existing NixOS and nix-darwin modules for persistent configuration
  whenever Nix can express it directly. This includes packages, system and user
  services, autostart, and desktop integration.
- Keep one persistent source for each setting, including while a Nix rebuild or
  activation is pending.
- Keep native application configuration in its own files where that is simpler
  to maintain, including Hyprland and Hammerspoon Lua.
- NixOS declares long-running desktop services in
  `setup/nixos/desktop-session.nix`. `systemd --user` supervises them.
- NixOS declares desktop integration in `setup/nixos/desktop-integration.nix`.
- Hyprland owns compositor behavior, bindings, window rules and compositor events.
- Shell and terminal behavior stays independent of Hyprland where practical.

## Hyprland

- Use the installed Hyprland 0.55+ Lua API and current official documentation.
  Entry point: `home/.config/hypr/hyprland.lua`.
- Keep reusable behavior in `home/.config/hypr/lib/`; the active configuration must
  not depend on legacy `.conf` fragments or `scripts/*.sh`.
- Keep blocking process I/O out of the compositor Lua thread.
- `setup/nixos/setup-nixos.sh` creates the host-specific `config/monitor.lua`
  symlink.
- `mainMod` is `SUPER + CTRL + ALT`.
- **Comma Selection** cycles in Rofi and accepts on `mainMod` release.
- Hyprland has one or two normal slots per display. App keys, instance selection,
  `P` and Comma Selection replace the focused slot's content.
- `S + App` and `S + P` fill the other slot (creating it when needed),
  retaining focus. One window cannot occupy both slots.
- Selection from another slot on the same display swaps its contents. Selection
  from another display, Parking or a hidden workspace parks the displaced
  occupant and leaves the source slot vacant.
- Closing a slot window refills its side from Parking MRU, skipping visible slots,
  floating utility windows/dialogs, hidden group members outside the Parking
  container and project overlays. Refill never populates a remembered vacancy on
  another display unless that display is the explicit target or active workspace.
  If no replacement exists, remember the vacancy and temporarily use native
  single-window geometry. `/` explicitly reduces to one slot without refilling;
  `Shift + /` requests two slots and refills the other side when possible.
- `M` focuses the other occupied slot; `N` swaps contents and retains the focused
  side. `H` only focuses the other display and does nothing with one monitor.
- There is no held `G` display modifier. Dot Mode `/` toggles 70:30/50:50 per display.
  Existing Dot Mode project-tool keys remain separate from navigation.
- `F + App` chooses an instance and `F + comma` filters by the focused app.
- On both desktops `mainMod + J` selects Kitty and `mainMod + K` selects VS Code.
  Keep Zellij shortcuts inside the terminal. `mainMod + Shift + K` is unassigned.
- Comma Selection captures the display, target slot and app filter when it opens.
  Shift reverses direction. Escape cancels even with `mainMod` held.
- macOS uses the same direct layout keys. The shortcut palette also offers
  `Use two slots on focused display` for keyboards that omit the shifted slash event.
  `mainMod + W` refills from visible non-slot windows on the same display in
  MRU order. Closing through macOS leaves the side vacant until a layout or
  selection shortcut uses it.
  Slot state and the active display remain in Hammerspoon Lua memory. `H` paints
  an active frame on an empty display even while native keyboard focus stays elsewhere.
- `mainMod + P` selects all windows; `mainMod + R` opens all applications.
  `mainMod + Shift + P` opens all defined shortcuts and configured commands,
  including commands without shortcuts. `mainMod + Shift + R` selects only
  configured commands on both platforms.
  macOS Dot Mode `R` resets the window layout directly and appears in the palette.
- **Dot Mode** is the submap entered with `mainMod + period`.
- **Terminal Workspace** is workspace 1 (``) on the primary display.
- **Display Workspace** is workspace 2 (`󰍹`) on the secondary display.
- **Parking Workspace** is workspace 10 (`󰮍`).
- Hyprland workspace Comma Selection uses `mainMod + B`.
- Hyprpaper and Hypridle remain compositor-session processes. Do not resume the
  currently paused Hypridle process unless Henrik requests it.

## System guardrails

- The login path is `tty1 -> login/PAM -> zsh -> start-hyprland -> Hyprland`.
  Do not add a display manager or automatic compositor start without discussion.
- Preserve normal login and recovery on the other TTYs when touching getty, PAM,
  boot or session startup.
- Do not duplicate services between Hyprland, XDG autostart and systemd.
- Do not manually start portals; they use the configured packages and D-Bus
  activation. GNOME Keyring remains the Secret Service backend.
- Do not activate a NixOS generation with `sudo` unless explicitly requested.

## Validation

- Run the narrowest meaningful checks for the changed area.
- For Hyprland changes, validate Lua syntax, behavioral tests and the installed
  compositor API where available.
- For Nix and service changes, evaluate the relevant configuration and inspect real
  unit/session state rather than inferring it.
- Run `git diff --check` and review the final diff before reporting completion.
