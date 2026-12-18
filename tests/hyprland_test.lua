-- Run from the repository root: lua tests/hyprland_test.lua
package.path = "home/.config/hypr/?.lua;tests/?.lua;" .. package.path
local support = require("hyprland_support")
local windows = require("lib.window_navigation")
local text_launcher = require("lib.text_launcher")
local process = require("lib.process")
local modifier = "SUPER + CTRL + ALT + "
local project_path = assert(os.getenv("HOME")) .. "/dotfiles"
local state_home = os.tmpname()
assert(os.remove(state_home))
local project_registry = state_home .. "/zellij/dev-projects"
assert(os.execute(process.command({ "mkdir", "-p", project_registry })))
local getenv = os.getenv
os.getenv = function(name)
    if name == "XDG_STATE_HOME" then return state_home end
    return getenv(name)
end
local passed = 0

local function picker_index(session, label)
    local request = assert(session.picker_request())
    local rows = assert(io.open(request.path))
    local index = 0
    for row in rows:lines() do
        if row == label then rows:close(); return index end
        index = index + 1
    end
    rows:close()
    error("Missing picker row: " .. label)
end

local function test(name, callback)
    local session = support.session()
    local ok, error_message = xpcall(function() callback(session) end, debug.traceback)
    session.close()
    assert(ok, name .. ": " .. tostring(error_message))
    passed = passed + 1
end

test("app selection restores a parked instance by a workspace move without a third tile", function(session)
    local left = session.add("kitty", 1, 0)
    local right = session.add("obsidian", 1, 3)
    local keepass = session.add("org.keepassxc.KeePassXC", 10, 1)
    session.focus(left)
    session.press(modifier .. "O")
    assert(#session.window_moves == 2, "Parking replacement must use two workspace moves")
    local parked, restored = table.unpack(session.window_moves)
    assert(parked.window == left and parked.workspace == "10")
    assert(restored.window == keepass and restored.workspace == "1" and restored.tile_count == 2)
    assert(session.focused == keepass and keepass.workspace.id == 1 and keepass.layout.is_master)
    assert(left.workspace.id == 10 and right.workspace.id == 1 and not right.layout.is_master)
end)

test("a failed move from Parking returns the displaced window to its slot", function(session)
    local left = session.add("kitty", 1, 0)
    local right = session.add("obsidian", 1, 3)
    local keepass = session.add("org.keepassxc.KeePassXC", 10, 1)
    session.focus(left)
    keepass.fail_move = true
    local ok, err = pcall(session.press, modifier .. "O")
    assert(not ok and err:find("Move failed", 1, true))
    assert(session.focused == left and left.workspace.id == 1 and left.layout.is_master)
    assert(right.workspace.id == 1 and not right.layout.is_master and keepass.workspace.id == 10)
end)

test("selecting a visible instance leaves its source display vacant", function(session)
    session.monitors[2].enabled = true
    local browser = session.add("google-chrome", 1, 0)
    local code = session.add("code", 2, 1)
    session.focus(browser)
    session.press(modifier .. "K"); session.flush()
    assert(session.focused == code and code.workspace.id == 1)
    assert(browser.workspace.id == 10 and #session.orders["2"] == 0)
end)

test("app selection does not refill a remembered vacancy on another display", function(session)
    session.monitors[2].enabled = true
    local remote = session.add("code", 2, 0)
    session.focus(remote)
    session.close_window(remote); session.flush()
    local browser = session.add("google-chrome", 1, 0)
    local code = session.add("code", 10, 1)
    session.focus(browser)
    session.press(modifier .. "K"); session.flush()
    assert(session.focused == code and code.workspace.id == 1)
    assert(browser.workspace.id == 10 and #session.orders["2"] == 0)
end)

test("K focuses VS Code and Shift+K has no desktop binding", function(session)
    local browser = session.add("google-chrome", 1, 0)
    local code = session.add("code", 10, 1)
    session.focus(browser)
    session.press(modifier .. "K")
    assert(session.focused == code and code.workspace.id == 1 and #session.commands == 0)
    assert(not session.bindings[modifier .. "SHIFT + K"])
end)

test("J launches Kitty and returns to the same window and session", function(session)
    local code = session.add("code", 1, 0)
    session.focus(code)
    session.press(modifier .. "J")
    assert(#session.commands == 1 and session.commands[1].arguments[1] == "kitty")
    local kitty = session.open_window("kitty", 1, 0)
    kitty.title = "test-terminal | Shell"
    session.flush()
    assert(session.focused == kitty and code.workspace.id == 10)
    session.press(modifier .. "K")
    assert(session.focused == code and kitty.workspace.id == 10)
    session.press(modifier .. "J")
    assert(session.focused == kitty and kitty.workspace.id == 1)
    assert(kitty.title == "test-terminal | Shell" and #session.commands == 1)
end)

for _, class in ipairs({ "md.obsidian.Obsidian", "obsidian" }) do
    test("semicolon reuses an open Obsidian window with class " .. class, function(session)
        local current = session.add("code", 1, 0)
        local obsidian = session.add(class, 10, 1)
        session.focus(current)
        session.press(modifier .. "semicolon")
        assert(session.focused == obsidian and obsidian.workspace.id == 1 and #session.commands == 0)
    end)
end

test("workspace reset waits for Kitty to switch from a project to the regular session", function(session)
    local record = assert(io.open(project_registry .. "/test-project", "w"))
    record:write(project_path, "\n")
    record:close()
    local kitty = session.add("kitty", 10, 0)
    kitty.title = "test-project | Neovim"
    local browser = session.add("google-chrome", 1, 0)
    session.focus(browser)
    session.press(modifier .. "SHIFT + R")
    session.choose(picker_index(session, "reset workspaces"))
    local command = session.commands[#session.commands].arguments
    assert(command[2] == "switch" and command[3] == "terminal")
    assert(session.focused == browser)
    kitty.title = "test-terminal | Shell"
    session.flush(100)
    assert(session.focused == kitty and kitty.workspace.id == 1)
end)

test("K launches and reuses VS Code", function(session)
    local browser = session.add("google-chrome", 1, 0)
    session.focus(browser)
    session.press(modifier .. "K")
    assert(#session.commands == 1 and #session.commands[1].arguments == 1)
    assert(session.commands[1].arguments[1] == "code")
    local code = session.open_window("code", 1, 0)
    session.flush()
    assert(session.focused == code and browser.workspace.id == 10)
    session.open_window("obsidian", 1, 0)
    session.flush()
    session.press(modifier .. "K")
    assert(session.focused == code and #session.commands == 1)
end)

test("S app creates a second slot and retains the first slot focus", function(session)
    local current = session.add("kitty", 1, 0)
    local keepass = session.add("org.keepassxc.KeePassXC", 10, 1)
    session.focus(current)
    session.held.s = true; session.press(modifier .. "O")
    assert(session.focused == current and current.workspace.id == 1 and current.layout.is_master)
    assert(keepass.workspace.id == 1 and not keepass.layout.is_master)
end)

test("S app replaces the nonfocused left slot without creating a third slot", function(session)
    local left = session.add("kitty", 1, 2)
    local right = session.add("obsidian", 1, 0)
    local keepass = session.add("org.keepassxc.KeePassXC", 10, 1)
    session.focus(right)
    session.held.s = true; session.press(modifier .. "O")
    assert(session.focused == right and not right.layout.is_master)
    assert(keepass.workspace.id == 1 and keepass.layout.is_master and left.workspace.id == 10)
end)

test("S app cannot duplicate the sole instance and prefers another instance", function(session)
    local current = session.add("org.keepassxc.KeePassXC", 1, 0)
    session.focus(current)
    session.held.s = true; session.press(modifier .. "O")
    assert(#session.commands == 0 and session.focused == current)
    local other = session.add("org.keepassxc.KeePassXC", 10, 1)
    session.press(modifier .. "O")
    assert(session.focused == current and other.workspace.id == 1)
end)

test("M focuses the other slot and N swaps contents while retaining the focused side", function(session)
    local left = session.add("code", 1)
    local right = session.add("kitty", 1)
    session.focus(left)
    session.press(modifier .. "M")
    assert(session.focused == right)
    session.press(modifier .. "N")
    assert(session.focused == left and not left.layout.is_master and right.layout.is_master)
end)

test("H follows the other display's active workspace instead of workspace numbers", function(session)
    session.monitors[2].enabled = true
    session.space(7).monitor = session.monitors[2]
    session.monitors[2].active_workspace = session.space(7)
    local current = session.add("kitty", 1, 0)
    session.add("code", 2, 1)
    local recent = session.add("google-chrome", 7, 2)
    session.add("obsidian", 7, 3)
    session.focus(current)
    session.press(modifier .. "H")
    assert(session.focused == recent and session.current.id == 7)
    session.press(modifier .. "H")
    assert(session.focused == current and session.monitors[2].active_workspace.id == 7)
end)

test("H handles an empty other display and a single display; G has no binding", function(session)
    local current = session.add("kitty", 1)
    session.focus(current)
    session.press(modifier .. "H")
    assert(session.focused == current and not session.bindings[modifier .. "G"])
    session.monitors[2].enabled = true
    session.press(modifier .. "H")
    assert(session.current.id == 2 and session.focused == nil)
    session.press(modifier .. "H")
    assert(session.focused == current)
end)

test("Parking groups windows without hiding them from selection", function(session)
    local current = session.add("kitty", 1, 0)
    local keepass = session.add("org.keepassxc.KeePassXC", 10, 1)
    local browser = session.add("google-chrome", 10, 2)
    session.focus(current)
    session.press(modifier .. "O")
    assert(session.focused == keepass and current.group and current.group == browser.group)
    assert(browser.hidden)
    session.press(modifier .. "L")
    assert(session.focused == browser and browser.workspace.id == 1)
end)

test("slash explicitly reduces to one slot without refilling it", function(session)
    local left = session.add("kitty", 1, 1)
    local right = session.add("code", 1, 0)
    session.focus(right)
    session.press(modifier .. "slash")
    session.flush()
    assert(session.focused == right and right.layout.is_master and left.workspace.id == 10)
end)

test("Shift slash restores the second slot from Parking without changing focus or ratio", function(session)
    local left = session.add("kitty", 1, 0)
    local right = session.add("code", 1, 2)
    local older = session.add("obsidian", 10, 3)
    session.focus(left)
    session.press(modifier .. "period"); session.press("slash")
    session.press(modifier .. "slash")
    assert(right.workspace.id == 10 and session.focused == left)
    session.press(modifier .. "SHIFT + slash")
    assert(right.workspace.id == 1 and not right.layout.is_master)
    assert(session.focused == left and left.layout.is_master)
    assert(session.space(1).ratio == 0.5 and older.workspace.id == 10)
end)

test("Shift slash remembers an empty second slot for the next normal window", function(session)
    local current = session.add("kitty", 1, 0)
    session.focus(current)
    session.press(modifier .. "SHIFT + slash")
    assert(session.focused == current)
    local browser = session.open_window("google-chrome", 1, 1)
    session.flush()
    assert(browser.workspace.id == 1 and not browser.layout.is_master)
    assert(current.workspace.id == 1 and current.layout.is_master)
end)

test("dot slash toggles the ratio per display and preserves the remembered single-window ratio", function(session)
    session.monitors[2].enabled = true
    local current = session.add("kitty", 1, 0)
    local keepass = session.add("org.keepassxc.KeePassXC", 10, 1)
    local remote = session.add("google-chrome", 2, 2)
    session.focus(current)
    session.press(modifier .. "period"); session.press("slash")
    assert(session.space(1).ratio == 0.5 and session.submap == "reset")
    session.held.s = true; session.press(modifier .. "O")
    assert(keepass.workspace.id == 1 and session.space(1).ratio == 0.5)
    session.press(modifier .. "H")
    assert(session.focused == remote and session.space(2).ratio == 0.7)
    session.press(modifier .. "H")
    session.press(modifier .. "period"); session.press("slash")
    assert(session.space(1).ratio == 0.7)
end)

test("closing the focused master refills its side from Parking MRU and preserves the peer", function(session)
    local left = session.add("code", 1, 0)
    local right = session.add("kitty", 1, 4)
    local recent = session.add("google-chrome", 10, 1)
    local older = session.add("obsidian", 10, 3)
    session.focus(left)
    session.press(modifier .. "W")
    session.flush()
    assert(session.focused == recent and recent.layout.is_master)
    assert(right.workspace.id == 1 and not right.layout.is_master and older.workspace.id == 10)
end)

test("refill does not undo a later focus change to the other display", function(session)
    session.monitors[2].enabled = true
    local left = session.add("code", 1, 0)
    local right = session.add("kitty", 1, 2)
    local parked = session.add("obsidian", 10, 1)
    local remote = session.add("google-chrome", 2, 3)
    session.focus(left)
    session.close_window(left)
    session.focus(remote)
    session.flush()
    assert(session.focused == remote and session.current.id == 2)
    assert(parked.workspace.id == 1 and parked.layout.is_master)
    assert(right.workspace.id == 1 and not right.layout.is_master)
end)

test("background close refills without taking focus or using other visible windows", function(session)
    session.monitors[2].enabled = true
    local left = session.add("code", 1, 4)
    local right = session.add("kitty", 1, 3)
    local remote = session.add("google-chrome", 2, 0)
    local parked = session.add("obsidian", 10, 5)
    session.focus(left); session.focus(remote)
    session.close_window(right)
    session.flush()
    assert(session.focused == remote and remote.workspace.id == 2)
    assert(parked.workspace.id == 1 and not parked.layout.is_master and left.layout.is_master)
end)

test("no replacement remembers the missing side until a new normal window opens", function(session)
    local left = session.add("code", 1, 0)
    local right = session.add("kitty", 1, 1)
    session.focus(left)
    session.close_window(left)
    session.flush()
    assert(session.focused == right and right.layout.is_master)
    local browser = session.open_window("google-chrome", 1, 0)
    session.flush()
    assert(browser.layout.is_master and not right.layout.is_master and right.workspace.id == 1)
end)

test("dialogs and project overlays are excluded from replacement history", function(session)
    local current = session.add("code", 1, 0)
    local dialog = session.add("dialog", 10, 1); dialog.floating = true
    local overlay = session.add("project-overlay-terminal-1234", 10, 2)
    local parked = session.add("kitty", 10, 3)
    session.focus(current)
    session.close_window(current)
    session.flush()
    assert(session.focused == parked and dialog.workspace.id == 10 and overlay.workspace.id == 10)
end)

test("closing the nonfocused slot preserves keyboard focus on the other side", function(session)
    local left = session.add("code", 1, 0)
    local right = session.add("kitty", 1, 2)
    local parked = session.add("obsidian", 10, 1)
    session.focus(left)
    session.close_window(right); session.flush()
    assert(session.focused == left and left.layout.is_master)
    assert(parked.workspace.id == 1 and not parked.layout.is_master)
end)

test("closing both slots in one event batch refills both without duplicating windows", function(session)
    local left = session.add("code", 1, 0)
    local right = session.add("kitty", 1, 1)
    local a = session.add("obsidian", 10, 2)
    local b = session.add("google-chrome", 10, 3)
    session.focus(left)
    session.close_window(left); session.close_window(right); session.flush()
    assert(a.workspace.id == 1 and b.workspace.id == 1)
    assert(a.layout.is_master and not b.layout.is_master)
end)

test("hidden workspace selection parks the displaced target instead of swapping into hidden work", function(session)
    local current = session.add("kitty", 1, 0)
    session.space(3).monitor = session.monitors[1]
    local keepass = session.add("org.keepassxc.KeePassXC", 3, 1)
    session.focus(current); session.press(modifier .. "O")
    assert(keepass.workspace.id == 1 and current.workspace.id == 10 and session.focused == keepass)
end)

test("a slot focus change prevents a delayed application from replacing the old target", function(session)
    local left = session.add("kitty", 1, 0)
    local right = session.add("obsidian", 1, 1)
    session.focus(left); session.press(modifier .. "O")
    session.focus(right)
    local keepass = session.add("org.keepassxc.KeePassXC", 1, 2)
    session.emit("window.open", keepass); session.flush()
    assert(keepass.workspace.id == 10 and session.focused == right)
    assert(left.workspace.id == 1)
end)

test("external floating dialogs and overlays do not replace the current slot", function(session)
    local current = session.add("code", 1, 0)
    session.focus(current)
    local dialog = session.add("dialog", 1); dialog.floating = true
    session.emit("window.open_early", dialog); session.emit("window.open", dialog)
    local overlay = session.add("project-overlay-terminal-1234", 1)
    session.emit("window.open_early", overlay); session.emit("window.open", overlay)
    session.flush()
    assert(current.workspace.id == 1 and session.focused == current)
end)

test("modal and portal dialogs float and center through window rules", function(session)
    local modal, portal
    for _, candidate in ipairs(session.window_rules) do
        if candidate.name == "center-modal-dialogs" then modal = candidate end
        if candidate.name == "center-portal-dialogs" then portal = candidate end
    end
    assert(modal and modal.match.modal and modal.float and modal.center)
    assert(portal and portal.match.initial_class == "^xdg-desktop-portal-gtk$"
        and portal.float and portal.center and portal.max_size[1] == 1280
        and portal.max_size[2] == 760)
end)

test("new tiled urgent windows move to the active workspace and receive focus", function(session)
    local current = session.add("code", 1, 0)
    session.focus(current)
    local document = session.add("document", 10, -1)
    session.emit("window.open_early", document)
    session.emit("window.open", document)
    session.emit("window.urgent", document)
    session.flush()
    assert(document.workspace.id == 1 and not document.floating)
    assert(session.focused == document and current.workspace.id == 10)

    session.press(modifier .. "P")
    assert(picker_index(session, "document") >= 0)
end)

test("new floating urgent windows retain floating and center on the active workspace", function(session)
    local current = session.add("code", 1, 0)
    session.focus(current)
    local dialog = session.add("dialog", 10, -1)
    dialog.floating = true
    session.emit("window.open_early", dialog)
    session.emit("window.open", dialog)
    session.emit("window.urgent", dialog)
    session.flush()
    assert(dialog.workspace.id == 1 and dialog.floating and dialog.centered)
    assert(session.focused == dialog and current.workspace.id == 1)
end)

test("urgency before window.open is placed after initial window handling", function(session)
    local current = session.add("code", 1, 0)
    session.focus(current)
    local document = session.add("document", 10, -1)
    session.emit("window.open_early", document)
    session.emit("window.urgent", document)
    session.emit("window.open", document)
    assert(not document.floating)
    session.flush()
    assert(document.workspace.id == 1 and not document.floating)
    assert(session.focused == document and current.workspace.id == 10)
end)

test("existing tiled urgent windows move into the focused slot", function(session)
    local current = session.add("code", 1, 0)
    local existing = session.add("chat", 10, 1)
    session.focus(current)
    session.emit("window.urgent", existing)
    session.flush()
    assert(existing.workspace.id == 1 and session.focused == existing)
    assert(current.workspace.id == 10 and not existing.floating)
end)

test("existing urgent windows leave their source display slot vacant", function(session)
    session.monitors[2].enabled = true
    local current = session.add("code", 1, 0)
    local remote = session.add("kitty", 2, 1)
    session.focus(current)
    session.emit("window.urgent", remote)
    session.flush()
    assert(remote.workspace.id == 1 and session.focused == remote)
    assert(current.workspace.id == 10 and #session.orders["2"] == 0)
end)

test("cross-display selection replaces a tile without shrinking the remaining slot", function(session)
    session.monitors[2].enabled = true
    local left = session.add("kitty", 1, 0)
    local right = session.add("obsidian", 1, 2)
    local code = session.add("code", 2, 1)
    session.focus(left)

    local dispatch = hl.dispatch
    hl.dispatch = function(action)
        local result = dispatch(action)
        assert(#session.orders["1"] == 2 and session.orders["1"][2] == right)
        return result
    end

    session.press(modifier .. "P")
    session.choose(picker_index(session, "code"))
    assert(session.focused == code and code.workspace.id == 1 and code.layout.is_master)
    assert(left.workspace.id == 10 and #session.orders["2"] == 0)
end)

test("existing floating urgent windows retain floating after moving", function(session)
    local current = session.add("code", 1, 0)
    local dialog = session.add("dialog", 10, 1)
    dialog.floating = true
    dialog.retile_on_move = true
    session.focus(current)
    session.emit("window.urgent", dialog)
    session.flush()
    assert(dialog.workspace.id == 1 and dialog.floating and dialog.centered)
    assert(session.focused == dialog and current.workspace.id == 1)
end)

test("urgent windows already on the active workspace only change focus", function(session)
    local left = session.add("code", 1, 0)
    local right = session.add("kitty", 1, 1)
    session.focus(left)
    session.emit("window.urgent", right)
    session.flush()
    assert(session.focused == right and right.workspace.id == 1)
    assert(left.workspace.id == 1 and left.layout.is_master and not right.layout.is_master)
end)

test("pending urgency is searchable in both window choosers until focus", function(session)
    local current = session.add("code", 1, 0)
    local existing = session.add("chat", 10, 1)
    session.focus(current)
    session.emit("window.urgent", existing)
    session.press(modifier .. "P")
    assert(picker_index(session, "chat (urgent)") == 1)
    local request = assert(session.picker_request())
    assert(request.arguments[5]:find("'1'", 1, true))
    session.press(modifier .. "Escape")
    session.press(modifier .. "comma")
    assert(picker_index(session, "chat (urgent)") == 1)
    session.choose(1)
    assert(session.focused == existing and existing.workspace.id == 1)
    session.press(modifier .. "P")
    assert(picker_index(session, "chat") >= 0)
end)

test("explicit launches retain slot placement even if they become urgent", function(session)
    local current = session.add("kitty", 1, 0)
    session.focus(current)
    session.press(modifier .. "O")
    local keepass = session.add("org.keepassxc.KeePassXC", 1, -1)
    session.emit("window.open", keepass)
    session.emit("window.urgent", keepass)
    session.flush()
    assert(keepass.workspace.id == 1 and not keepass.floating and current.workspace.id == 10)
end)

test("S launches retain focus when their new window requests urgency", function(session)
    local current = session.add("kitty", 1, 0)
    session.focus(current)
    session.held.s = true; session.press(modifier .. "O")
    local keepass = session.add("org.keepassxc.KeePassXC", 1, -1)
    session.emit("window.open", keepass)
    session.emit("window.urgent", keepass)
    session.flush()
    assert(current.workspace.id == 1 and keepass.workspace.id == 1)
    assert(session.focused == current and not keepass.floating)
end)

test("external new windows replace the focused slot rather than adding a third tile", function(session)
    local left = session.add("code", 1, 1)
    local right = session.add("kitty", 1, 0)
    session.focus(right)
    local browser = session.open_window("google-chrome", 1, 0)
    session.flush()
    assert(session.focused == browser and not browser.layout.is_master)
    assert(left.workspace.id == 1 and right.workspace.id == 10)
end)

test("reload restores a vacant left slot and the display ratio from session data", function(session)
    local left = session.add("code", 1, 0)
    local right = session.add("kitty", 1, 1)
    session.focus(left)
    local path = os.tmpname()
    session.cleanup_paths = { path }
    local options = { parking = "10", list = windows.list, move = windows.move, state_file = path }
    local controller = require("lib.slot_layout").new(options)
    controller.toggle_ratio()
    session.close_window(left); session.flush()
    session.emit("config.unload")
    local restored = require("lib.slot_layout").new(options)
    local replacement = session.add("obsidian", 10, 2)
    restored.refill()
    assert(replacement.workspace.id == 1 and replacement.layout.is_master)
    assert(right.workspace.id == 1 and not right.layout.is_master and session.space(1).ratio == 0.5)
end)

test("initial adoption retains the master and focused window from a three-tile layout", function(session)
    local master = session.add("code", 1, 2)
    local excess = session.add("kitty", 1, 1)
    local focused = session.add("google-chrome", 1, 0)
    session.focus(focused)
    require("lib.slot_layout").new({ parking = "10", list = windows.list, move = windows.move })
    session.flush()
    assert(master.workspace.id == 1 and focused.workspace.id == 1)
    assert(excess.workspace.id == 10 and session.focused == focused)
end)

test("new application replaces its requested slot only after it appears", function(session)
    local current = session.add("kitty", 1, 0)
    session.focus(current)
    session.press(modifier .. "O")
    assert(current.workspace.id == 1 and #session.commands == 1)
    local keepass = session.add("org.keepassxc.KeePassXC", 1, 1)
    session.emit("window.open", keepass); session.flush()
    assert(session.focused == keepass and current.workspace.id == 10)
end)

test("repeated launch requests use the latest other-slot preference", function(session)
    local current = session.add("kitty", 1, 0)
    session.focus(current)
    session.press(modifier .. "O")
    session.held.s = true; session.press(modifier .. "O")
    assert(#session.commands == 1 and session.commands[1].rules.no_initial_focus)
    local keepass = session.add("org.keepassxc.KeePassXC", 1, 1)
    session.emit("window.open", keepass); session.flush()
    assert(session.focused == current and current.workspace.id == 1 and keepass.workspace.id == 1)
end)

test("a delayed class cannot briefly replace the focused slot before S placement", function(session)
    local current = session.add("kitty", 1, 0)
    local peer = session.add("obsidian", 1, 2)
    session.focus(current)
    session.held.s = true; session.press(modifier .. "O")
    local keepass = session.add("", 1, 1)
    session.emit("window.open_early", keepass)
    session.emit("window.open", keepass)
    session.flush()
    assert(current.workspace.id == 1 and peer.workspace.id == 1)
    keepass.class = "org.keepassxc.KeePassXC"
    session.emit("window.class", keepass)
    session.flush()
    assert(current.workspace.id == 1 and session.focused == current)
    assert(keepass.workspace.id == 1 and peer.workspace.id == 10)
end)

test("superseded launches are parked without replacing a newer selection", function(session)
    local current = session.add("kitty", 1, 0)
    local chrome = session.add("google-chrome", 10, 1)
    session.focus(current)
    session.press(modifier .. "O"); session.press(modifier .. "L")
    local keepass = session.add("org.keepassxc.KeePassXC", 1)
    session.emit("window.open", keepass); session.flush()
    assert(keepass.workspace.id == 10 and session.focused == chrome)
end)

test("monitor focus change invalidates a pending launch even after returning", function(session)
    session.monitors[2].enabled = true
    local current = session.add("kitty", 1, 0)
    session.focus(current)
    session.press(modifier .. "O"); session.press(modifier .. "H"); session.press(modifier .. "H")
    local keepass = session.add("org.keepassxc.KeePassXC", 1)
    session.emit("window.open", keepass); session.flush()
    assert(keepass.workspace.id == 10 and session.focused == current)
end)

test("launch timeout allows retry and reports failure", function(session)
    session.press(modifier .. "O")
    session.flush(15000)
    assert(#session.notices == 1)
    session.press(modifier .. "O")
    assert(#session.commands == 2)
end)

test("F app opens the instance picker and replaces the selected slot", function(session)
    local current = session.add("kitty", 1, 0)
    local keepass = session.add("org.keepassxc.KeePassXC", 10, 1)
    session.focus(current)
    session.held.f = true; session.press(modifier .. "O")
    assert(session.picker_request())
    session.choose(0)
    assert(session.focused == keepass and current.workspace.id == 10)
end)

test("F S app selects a different instance for the other slot and retains focus", function(session)
    local current = session.add("org.keepassxc.KeePassXC", 1, 0)
    local other = session.add("org.keepassxc.KeePassXC", 10, 1)
    session.focus(current)
    session.held.f = true; session.held.s = true; session.press(modifier .. "O")
    session.choose(0)
    assert(session.focused == current and other.workspace.id == 1)
end)

test("P selects by MRU and S P targets the other slot", function(session)
    local current = session.add("kitty", 1, 0)
    local other = session.add("code", 10, 1)
    session.focus(current)
    session.held.s = true; session.press(modifier .. "P"); session.choose(0)
    assert(session.focused == current and other.workspace.id == 1)
    session.held.s = false
    session.press(modifier .. "P"); session.choose(1)
    assert(session.focused == other and other.layout.is_master and current.workspace.id == 1)
end)

test("the window chooser retains the Kitty app name alongside the session title", function(session)
    local terminal = session.add("kitty", 10, 0)
    terminal.title = "terminal"
    session.press(modifier .. "P")
    session.choose(picker_index(session, "Kitty — terminal"))
    assert(session.focused == terminal and terminal.workspace.id == 1)
end)

test("F P filters the window chooser to the focused application", function(session)
    local current = session.add("code", 1, 0)
    local other = session.add("code", 10, 1)
    session.add("kitty", 10, 2)
    session.focus(current)
    session.held.f = true; session.press(modifier .. "P")
    local rows = assert(io.open(session.picker_request().path))
    assert(rows:read("*a") == "code\ncode\n")
    rows:close()
    session.choose(1)
    assert(session.focused == other and current.workspace.id == 10)
end)

test("closed and reclassified windows cannot be selected", function(session)
    local keepass = session.add("org.keepassxc.KeePassXC", 10)
    session.held.f = true; session.press(modifier .. "O")
    keepass.class = "other"; session.choose(0)
    assert(session.focused == nil)
    session.press(modifier .. "P"); keepass.mapped = false; session.choose(0)
    assert(session.focused == nil)
end)

test("quick comma release replaces only the focused slot", function(session)
    local current = session.add("kitty", 1, 0)
    local previous = session.add("code", 10, 1)
    local peer = session.add("obsidian", 1, 2)
    session.focus(current)
    session.press(modifier .. "comma"); session.press("Alt_L")
    assert(session.focused == previous and current.workspace.id == 10 and peer.workspace.id == 1)
end)

test("Shift comma reverses selection rather than targeting the other slot", function(session)
    local current = session.add("kitty", 1, 0)
    session.add("code", 10, 1)
    local last = session.add("obsidian", 10, 2)
    session.focus(current)
    session.press(modifier .. "SHIFT + comma"); session.press("Alt_L")
    assert(session.focused == last and current.workspace.id == 10 and last.layout.is_master)
end)

test("mapped cycles defer replacement until the Rofi layer has closed", function(session)
    local current = session.add("kitty", 1, 0)
    local code = session.add("code", 10, 1)
    session.focus(current); session.press(modifier .. "comma")
    local request = session.map_picker()
    rofi_picker_selected(request.token, 1)
    assert(session.focused == current and current.workspace.id == 1)
    session.emit("layer.closed", { pid = 5000 }); session.flush()
    assert(session.focused == code and current.workspace.id == 10)
end)

test("F comma filters instances of the current application", function(session)
    local current = session.add("unconfigured-app", 1, 0)
    local previous = session.add("Unconfigured-App", 10, 1)
    session.add("kitty", 10, 2)
    session.focus(current); session.held.f = true
    session.press(modifier .. "comma"); session.press("Alt_L")
    assert(session.focused == previous and current.workspace.id == 10)
end)

test("F S Shift comma filters backwards and replaces the other slot", function(session)
    local current = session.add("code", 1, 0)
    local peer = session.add("obsidian", 1, 4)
    session.add("code", 10, 1)
    local older = session.add("code", 10, 2)
    session.add("kitty", 10, 3)
    session.focus(current)
    session.held.f = true; session.held.s = true
    session.press(modifier .. "SHIFT + comma"); session.press("Alt_L")
    assert(session.focused == current and current.workspace.id == 1)
    assert(older.workspace.id == 1 and not older.layout.is_master and peer.workspace.id == 10)
end)

test("Escape cancels and stale callbacks cannot select a later picker", function(session)
    session.add("kitty", 1)
    session.press(modifier .. "comma")
    local stale = session.map_picker()
    session.press(modifier .. "Escape")
    session.press(modifier .. "P")
    rofi_picker_selected(stale.token, 0)
    session.emit("layer.closed", { pid = 5000 })
    session.flush()
    assert(session.focused == nil)
    assert(not io.open(stale.path))
end)

test("malformed and out-of-range selections do nothing", function(session)
    session.add("kitty", 1)
    for _, index in ipairs({ -1, 0.5, "0", 10 }) do
        session.press(modifier .. "P")
        session.choose(index)
        assert(session.focused == nil)
    end
end)

test("launcher startup failure cleans up and restores keybindings", function(session)
    session.add("kitty", 1)
    session.press(modifier .. "comma")
    local request = session.picker_request()
    session.flush(3000)
    assert(not io.open(request.path) and #session.notices == 1)
    assert(session.bindings[modifier .. "comma"].enabled)
end)

test("a new picker invalidates a result waiting for keyboard focus restoration", function(session)
    session.press(modifier .. "Y")
    local request = session.map_picker()
    rofi_picker_selected(request.token, 0)
    session.emit("layer.closed", { pid = 5000 })
    session.focus(session.add("code", 1))
    session.press(modifier .. "period")
    session.press("E")
    session.flush()
    for _, command in ipairs(session.commands) do assert(command.arguments[1] ~= "playerctl") end
end)

test("a reload discards a result waiting for keyboard focus restoration", function(session)
    session.press(modifier .. "Y")
    local request = session.map_picker()
    rofi_picker_selected(request.token, 0)
    session.emit("layer.closed", { pid = 5000 })
    session.emit("config.unload")
    session.flush()
    for _, command in ipairs(session.commands) do assert(command.arguments[1] ~= "playerctl") end
end)

test("B cycles regular workspaces by last focus", function(session)
    session.monitors[2].enabled = true
    session.space("special:test")
    session.press(modifier .. "H")
    session.press(modifier .. "H")
    session.press(modifier .. "B")
    session.press("Control_R")
    assert(session.current.id == 2)
end)

test("Shift B starts at the opposite end of the MRU list", function(session)
    session.press(modifier .. "SHIFT + B")
    session.press("Super_L")
    assert(session.current.id == 10)
end)

test("removed workspaces are not recreated by stale selection", function(session)
    session.press(modifier .. "B")
    session.spaces["2"] = nil
    session.choose(1)
    assert(session.current.id == 1 and not session.spaces["2"])
end)

test("Y starts with Play/Pause and is confirmed by a quick release", function(session)
    session.press(modifier .. "Y")
    session.press("Alt_R")
    local arguments = session.commands[#session.commands].arguments
    assert(arguments[1] == "playerctl" and arguments[4] == "play-pause")
end)

test("Y uses the requested media action order", function(session)
    for _, action in ipairs({
        { index = 0, command = "play-pause" },
        { index = 2, command = "next" },
        { index = 3, command = "previous" },
    }) do
        session.press(modifier .. "Y")
        session.choose(action.index)
        local arguments = session.commands[#session.commands].arguments
        assert(arguments[1] == "playerctl" and arguments[4] == action.command)
    end
    session.press(modifier .. "Y")
    session.choose(1)
    assert(session.commands[#session.commands].arguments[1] == "spotify")
end)

test("Y shows Now Playing only when that row is selected", function(session)
    session.press(modifier .. "Y")
    local request = assert(session.picker_request())
    local rows = assert(io.open(request.path))
    assert(rows:read("*a") == "Play/Pause\nSpotify\nNext\nPrevious\nNow Playing\n")
    rows:close()
    local count = #session.commands
    session.press(modifier .. "Y")
    assert(#session.commands == count)
    session.choose(4)
    local notification = session.commands[#session.commands].arguments
    assert(notification[1] == "lua" and notification[2]:match("/lib/now_playing.lua$")
        and notification[3] == "spotify")
end)

test("I cycles Chat then Meet and U cycles Gmail then Calendar", function(session)
    for _, selection in ipairs({
        { key = "I", index = 0, url = "https://chat.google.com/" },
        { key = "I", index = 1, url = "https://meet.google.com/" },
        { key = "U", index = 0, url = "https://mail.google.com/" },
        { key = "U", index = 1, url = "https://calendar.google.com/" },
    }) do
        session.press(modifier .. selection.key)
        session.choose(selection.index)
        local arguments = session.commands[#session.commands].arguments
        assert(arguments[#arguments] == "--app=" .. selection.url)
    end
end)

test("F S Shift I chooses a Meet instance for the other slot", function(session)
    local current = session.add("kitty", 1, 0)
    local peer = session.add("obsidian", 1, 3)
    local meet = session.add("chrome-meet.google.com__-Default", 10, 1)
    session.focus(current)
    session.held.f = true; session.held.s = true
    session.press(modifier .. "SHIFT + I"); session.press("Alt_L")
    session.choose(0)
    assert(session.focused == current and meet.workspace.id == 1)
    assert(not meet.layout.is_master and peer.workspace.id == 10)
end)

test("reverse Y starts at Now Playing", function(session)
    session.press(modifier .. "SHIFT + Y")
    session.press("Control_L")
    local arguments = session.commands[#session.commands].arguments
    assert(arguments[1] == "lua" and arguments[2]:match("/lib/now_playing.lua$")
        and arguments[3] == "spotify")
end)

test("dot Y shows now playing on key release", function(session)
    session.press(modifier .. "period")
    session.key_down("Y")
    assert(session.submap == "dot" and #session.commands == 0)
    session.key_up("Y")
    local arguments = session.commands[#session.commands].arguments
    assert(session.submap == "reset" and arguments[1] == "lua"
        and arguments[2]:match("/lib/now_playing.lua$") and arguments[3] == "spotify")
end)

test("text launchers preserve Unicode and snippet escapes", function()
    assert(text_launcher.emoji("👩🏽‍💻 woman technologist").text == "👩🏽‍💻")
    assert(text_launcher.snippet([[Hello\n\nHenrik|greeting]]).text == "Hello\n\nHenrik")
    assert(text_launcher.snippet([[literal \\n and \t|escape]]).text == "literal \\n and \t")
    assert(not text_launcher.snippet("invalid"))
end)

test("period E opens the emoji dataset and returns the selected emoji", function(session)
    session.focus(session.add("code", 1))
    session.press(modifier .. "period")
    session.press("E")
    session.choose(0)
    local arguments = session.commands[#session.commands].arguments
    assert(arguments[1] == "wtype" and arguments[2] == "--" and arguments[3] == "😀")
end)

test("text insertion is cancelled when the original window loses focus", function(session)
    session.focus(session.add("code", 1))
    session.press(modifier .. "period")
    session.press("T")
    session.focus(session.add("kitty", 1))
    session.choose(0)
    for _, command in ipairs(session.commands) do assert(command.arguments[1] ~= "wtype") end
end)

test("literal text remains one safely quoted command argument", function()
    local command = process.command({ "wtype", "--", "a'b $(touch /tmp/never) `false`\n-next" })
    assert(command == "'wtype' '--' 'a'\\''b $(touch /tmp/never) `false`\n-next'")
    assert(not pcall(process.command, { "wtype", "a\0b" }))
end)

test("dot mode stays visible until Q captures a region", function(session)
    assert(session.bindings[modifier .. "period"].options.dont_inhibit)
    assert(session.bindings["dot:Q"].options.dont_inhibit)
    assert(not session.bindings["dot:Q"].options.release)
    assert(session.bindings["dot:Q:release"].options.release)
    session.press(modifier .. "period")
    assert(session.submap == "dot" and #session.commands == 0)
    local notice = session.notices[#session.notices]
    assert(notice.options.text == "dot mode" and notice.paused and notice.alive)
    session.press("Q")
    assert(session.submap == "reset" and not notice.alive)
    assert(table.concat(session.commands[1].arguments, " ") == "hyprshot --mode region")
end)

test("dot V waits for key release before opening Neovim", function(session)
    local code = session.add("code", 1)
    code.title = project_path .. " | Code"
    session.focus(code)
    session.press(modifier .. "period")
    session.key_down("V")
    assert(session.submap == "dot" and #session.commands == 0 and session.focused == code)
    session.key_up("V")
    assert(session.submap == "reset" and #session.commands == 1)
end)

test("primary and Parking workspaces remain persistent", function(session)
    local rules = {}
    for _, rule in ipairs(session.workspace_rules) do rules[rule.workspace] = rule end
    assert(rules["1"].persistent and rules["1"].default_name == ""
        and rules["1"].monitor == "HDMI-A-1")
    assert(rules["10"].persistent and rules["10"].default_name == "󰮍"
        and rules["10"].monitor == "HDMI-A-1" and rules["10"].layout == "monocle")
    assert(not rules["2"].persistent and rules["2"].monitor == "HDMI-A-2")
end)

test("dot mode captures the active window with A and active output with Z", function(session)
    session.focus(session.add("code", 1))
    session.press(modifier .. "period")
    session.press("A")
    assert(session.submap == "reset")
    assert(table.concat(session.commands[1].arguments, " ") == "hyprshot --mode window --mode active")
    session.press(modifier .. "period")
    session.press("Z")
    assert(table.concat(session.commands[2].arguments, " ") == "hyprshot --mode output --mode active")
end)

test("Escape and unknown keys leave dot mode without capturing", function(session)
    for _, key in ipairs({ "Escape", "X", "M", "R" }) do
        session.press(modifier .. "period")
        session.press(key)
        assert(session.submap == "reset" and #session.commands == 0)
    end
end)

test("entering dot mode cancels pending Rofi selections", function(session)
    session.press(modifier .. "Y")
    local request = session.map_picker()
    session.press(modifier .. "period")
    rofi_picker_selected(request.token, 0)
    session.emit("layer.closed", { pid = 5000 })
    session.flush()
    for _, command in ipairs(session.commands) do assert(command.arguments[1] ~= "playerctl") end
    assert(session.submap == "dot")
end)

test("dispatch failures stop navigation before focus changes", function(session)
    local keepass = session.add("org.keepassxc.KeePassXC", 2)
    keepass.fail_move = true
    assert(not pcall(session.press, modifier .. "O"))
    assert(session.focused == nil and keepass.workspace.id == 2)
end)

for _, failure in ipairs({ "move", "group_toggle" }) do
    test("failed parking restores the original tiles after " .. failure, function(session)
        local current = session.add("kitty", 1, 0)
        local incoming = session.add("org.keepassxc.KeePassXC", 2, 1)
        session.add("obsidian", 10, 2)
        session.focus(current)

        local dispatch = hl.dispatch
        hl.dispatch = function(action)
            if action.kind == failure and (failure ~= "move" or action.arguments.workspace == "10") then
                return { ok = false, error = "Parking failed" }
            end
            return dispatch(action)
        end

        assert(not pcall(session.press, modifier .. "O"))
        assert(session.focused == current and current.workspace.id == 1 and incoming.workspace.id == 2)
    end)
end

test("Ctrl shortcuts map browser actions to the focused Chrome window", function(session)
    local chrome = session.add("google-chrome", 1)
    session.focus(chrome)
    local expected = { p = { "CTRL SHIFT", "a" }, h = { "ALT", "Left" },
        j = { "CTRL SHIFT", "Tab" }, k = { "CTRL", "Tab" }, l = { "ALT", "Right" } }
    for key, shortcut in pairs(expected) do
        session.press("CTRL + " .. key)
        local actual = session.shortcuts[#session.shortcuts]
        assert(actual.mods == shortcut[1] and actual.key == shortcut[2] and actual.window == chrome)
    end
    assert(#session.commands == 0)
end)

test("Ctrl shortcuts follow focus and pass unchanged to other applications", function(session)
    session.focus(session.add("google-chrome", 1))
    session.press("CTRL + p")
    local editor = session.add("code", 1)
    session.focus(editor)
    for _, key in ipairs({ "p", "h", "j", "k", "l" }) do
        session.press("CTRL + " .. key)
        local actual = session.shortcuts[#session.shortcuts]
        assert(actual.mods == "CTRL" and actual.key == key and actual.window == editor)
    end
    editor.mapped = false
    session.press("CTRL + p")
    session.focus(nil)
    session.press("CTRL + p")
    assert(#session.shortcuts == 6)
end)

test("Shift R opens configured commands without a focused window and waits for selection", function(session)
    session.press(modifier .. "SHIFT + R")
    assert(#session.commands == 1)
    local request = session.map_picker()
    rofi_picker_selected(request.token, picker_index(session, "notify hallo"))
    assert(#session.commands == 1)
    session.emit("layer.closed", { namespace = "rofi", pid = 5000 })
    session.flush()
    local arguments = session.commands[#session.commands].arguments
    assert(arguments[1] == "bash" and arguments[2] == "-c" and arguments[3] == 'notify-send "Hallo"')
end)

test("workspace reset restores displays and focuses the terminal workspace", function(session)
    require("lib.monitor_configuration").set_workspace_roles({
        primary = "HDMI-A-1", secondary = "HDMI-A-2",
    })
    session.monitors[2].enabled = true
    local code = session.add("code", 1, 0)
    local terminal = session.add("kitty", 10, 1)
    terminal.title = "test-terminal | Shell"
    session.focus(code)
    session.press(modifier .. "SHIFT + R")
    session.choose(picker_index(session, "reset workspaces"))

    assert(session.spaces["1"].monitor.name == "HDMI-A-1")
    assert(session.spaces["2"].monitor.name == "HDMI-A-2")
    assert(session.spaces["10"].monitor.name == "HDMI-A-1")
    assert(session.current == session.spaces["1"] and session.focused == terminal)
    assert(terminal.workspace == session.spaces["1"] and code.workspace == session.spaces["10"])
end)

test("command cancellation never starts a configured command", function(session)
    session.press(modifier .. "SHIFT + R")
    session.map_picker()
    session.emit("layer.closed", { namespace = "rofi", pid = 5000 })
    session.flush()
    assert(#session.commands == 1)
end)

test("command data preserves shell syntax and duplicate labels retain row identity", function(session)
    local commands = require("lib.command_launcher")
    local picker = require("lib.rofi_picker").new({ modifier = "SHIFT", rows = 5, provider = "provider.lua" })
    local path = os.tmpname()
    local file = assert(io.open(path, "w"))
    file:write("\r\ninvalid\n |empty command\ntrue|   \n",
        "printf '%s' 'first'|duplicate\r\n",
        "printf '%s' '$HOME' | cat|duplicate\r\n")
    file:close()
    commands.open(picker, path)
    os.remove(path)
    local rows = assert(io.open(session.picker_request().path))
    assert(rows:read("*a") == "duplicate\nduplicate\n")
    rows:close()
    session.choose(1)
    assert(session.commands[#session.commands].arguments[3] == "printf '%s' '$HOME' | cat")
end)

test("period T inserts snippets and direct R remains the application launcher", function(session)
    session.focus(session.add("code", 1))
    session.press(modifier .. "period")
    session.press("T")
    assert(session.submap == "reset")
    session.choose(0)
    assert(session.commands[#session.commands].arguments[1] == "wtype")
    session.press(modifier .. "R")
    assert(table.concat(session.commands[#session.commands].arguments, " ") == "rofi -show drun")
    assert(not session.bindings[modifier .. "C"] and not session.bindings[modifier .. "E"]
        and not session.bindings[modifier .. "Q"])
end)

test("V starts the isolated clipboard history picker", function(session)
    for class, target in pairs({ code = "gui", kitty = "kitty", ["zellij-terminal"] = "kitty",
        ["zellij-dev"] = "kitty" }) do
        session.focus(session.add(class, 1))
        session.press(modifier .. "V")
        local args = session.commands[#session.commands].arguments
        assert(args[1] == "lua" and args[2]:match("/lib/clipboard_history_picker%.lua$"))
        assert(args[3]:match("/clipse/clipboard_history%.json$") and args[4] == target)
    end
end)

test("Shift P opens an actionable catalog with descriptions and right-aligned shortcuts", function(session)
    local code = session.add("code", 10)
    session.press(modifier .. "SHIFT + P")
    local request = assert(session.picker_request())
    local rows = assert(io.open(request.path))
    local labels = rows:read("*a")
    rows:close()
    local arguments = table.concat(session.commands[#session.commands].arguments, " ")

    assert(not labels:find("Switch to terminal session", 1, true))
    assert(not labels:find("Switch to last development project", 1, true))
    assert(not labels:find("Return to Zellij", 1, true))
    assert(arguments:find("window { width: calc(70% min 100ch); }", 1, true))
    assert(labels:find("Show command palette", 1, true))
    for _, command in ipairs(require("lib.command_launcher").items(
        "home/.config/hypr/launcher-data/execute.txt")) do
        assert(labels:find("\n" .. command.label .. " ", 1, true),
            "Missing configured command: " .. command.label)
    end
    assert(labels:find("Show command palette%s+MainMod %+ Shift %+ P\n"))
    assert(labels:find("Run configured command%s+MainMod %+ Shift %+ R\n"))
    assert(labels:find("Paste from clipboard history%s+MainMod %+ V\n"))
    assert(labels:find("Fill other slot with VS Code%s+MainMod %+ S %+ K\n"))
    assert(labels:find("Select VS Code instance%s+MainMod %+ F %+ K\n"))
    assert(labels:find("Select VS Code instance for other slot%s+MainMod %+ F %+ S %+ K\n"))
    assert(labels:find("Select focused application window for other slot%s+MainMod %+ F %+ S %+ P\n"))
    assert(labels:find("Cycle application windows backwards for other slot%s+MainMod %+ F %+ S %+ Shift %+ ,\n"))
    assert(labels:find("Cycle workspaces by last focus", 1, true))
    assert(not labels:find("MainMod + G +", 1, true))
    assert(labels:find("Toggle display split between 70:30 and 50:50", 1, true))
    assert(labels:find("MainMod + . → /", 1, true))
    assert(not labels:find("MainMod + . → M", 1, true))
    assert(not labels:find("MainMod + . → R", 1, true))
    assert(labels:find("Capture region", 1, true))
    assert(labels:find("Raise volume", 1, true))
    assert(labels:find("Fill focused slot with VS Code%s+MainMod %+ K\n"))
    assert(labels:find("Raise volume%s+XF86AudioRaiseVolume\n"))
    assert(not labels:find("catchall", 1, true))
    local row_width
    for row in labels:gmatch("[^\n]+") do
        row_width = row_width or assert(utf8.len(row))
        assert(utf8.len(row) == row_width)
    end
    assert(row_width <= 87)
    assert(labels:find("Cycle Mail / Calendar applications backwards with insta…", 1, true))
    for _, entry in ipairs(require("lib.shortcut_catalog").items()) do
        assert(type(entry.action) == "function", "Missing catalog action: " .. entry.shortcut)
    end

    session.choose(picker_index(session, labels:match("([^\n]*Fill focused slot with VS Code[^\n]*)")))
    assert(session.focused == code and code.workspace.id == 1)
end)

test("command palette runs a shell command directly after Rofi closes", function(session)
    session.press(modifier .. "SHIFT + P")
    local request = session.map_picker()
    local rows = assert(io.open(request.path))
    local labels = rows:read("*a")
    rows:close()
    rofi_picker_selected(request.token, picker_index(session, labels:match("([^\n]*notify hallo[^\n]*)")))
    assert(#session.commands == 1)
    session.emit("layer.closed", { namespace = "rofi", pid = 5000 })
    session.flush()
    local arguments = session.commands[#session.commands].arguments
    assert(arguments[1] == "bash" and arguments[2] == "-c" and arguments[3] == 'notify-send "Hallo"')
end)

test("command palette runs a configured Lua action directly", function(session)
    local code = session.add("code", 1)
    local kitty = session.add("kitty", 10)
    kitty.title = "test-terminal | Shell"
    session.focus(code)
    session.press(modifier .. "SHIFT + P")
    local rows = assert(io.open(session.picker_request().path))
    local labels = rows:read("*a")
    rows:close()
    session.choose(picker_index(session, labels:match("([^\n]*reset workspaces[^\n]*)")))
    assert(session.focused == kitty and kitty.workspace.id == 1 and code.workspace.id == 10)
end)

test("canceling the command palette never executes a configured command", function(session)
    session.press(modifier .. "SHIFT + P")
    session.map_picker()
    session.emit("layer.closed", { namespace = "rofi", pid = 5000 })
    session.flush()
    assert(#session.commands == 1)
end)

test("dot B shows display status and enables the selected output", function(session)
    session.press(modifier .. "period")
    session.press("B")
    local request = assert(session.picker_request())
    local rows = assert(io.open(request.path))
    local labels = rows:read("*a")
    rows:close()
    assert(labels:find("🟢 HDMI%-A%-1 · enabled") and labels:find("⚫ HDMI%-A%-2 · disabled"))
    session.choose(1)
    assert(session.monitors[2].enabled)
    assert(session.monitor_rules[#session.monitor_rules].output == "HDMI-A-2")
end)

test("enabling a display restores workspace roles without changing focus", function(session)
    local code = session.add("code", 1)
    session.focus(code)
    session.spaces["2"] = nil
    session.space(10).monitor = session.monitors[1]
    session.space(3).monitor = session.monitors[2]
    session.monitors[2].active_workspace = session.space(3)

    session.press(modifier .. "period")
    session.press("B")
    session.choose(1)
    session.flush(50)

    assert(session.spaces["1"].monitor == session.monitors[1])
    assert(session.spaces["2"].monitor == session.monitors[2])
    assert(session.spaces["10"].monitor == session.monitors[1])
    assert(session.focused == code and session.current == session.spaces["1"])
end)

test("dot B refuses to disable the last active display", function(session)
    session.press(modifier .. "period")
    session.press("B")
    session.choose(0)
    assert(session.monitors[1].enabled and #session.monitor_rules == 0)
    assert(session.notices[#session.notices].options.text == "The last enabled display must remain on.")
end)

test("Dot Mode opens project tools as tabs in the existing Kitty window", function(session)
    local code = session.add("code", 1)
    code.title = project_path .. " | Code"
    local kitty = session.add("kitty", 10)
    session.focus(code)
    session.press(modifier .. "period")
    session.key_down("J")
    assert(#session.commands == 0 and session.submap == "dot")
    session.key_up("J")
    local command = session.commands[1].arguments
    assert(command[2] == "project" and command[3]:match("^project%-tab%-terminal%-%x+$"))
    assert(command[4] == project_path and command[5] == "zsh")
    assert(session.focused == kitty and session.submap == "reset")

    kitty.title = command[3]
    for _, expected in ipairs({ { "V", "nvim", "." }, { "G", "lazygit" } }) do
        session.press(modifier .. "period")
        session.press(expected[1])
        local arguments = session.commands[#session.commands].arguments
        assert(arguments[2] == "project" and arguments[4] == project_path and arguments[5] == expected[2])
        assert(arguments[6] == expected[3])
    end
    assert(not session.bindings["dot:W"] and not session.bindings["dot:W:release"])
end)

os.getenv = getenv
for _, path in ipairs({
    project_registry .. "/test-project",
    state_home .. "/zellij/desktop-terminal",
    project_registry, state_home .. "/zellij", state_home,
}) do
    os.remove(path)
end
print(string.format("%d Hyprland scenarios passed", passed))
