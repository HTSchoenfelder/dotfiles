-- Run from the repository root: lua tests/hammerspoon_key_remapper_test.lua
package.path = "home/.hammerspoon/?.lua;home/.hammerspoon/?/init.lua;" .. package.path

local KeyRemapper = require("modules.key_remapper")

local sent = {}
local createdTaps = {}
local frontmostBundleID = "com.google.Chrome"
local focusedElement
local clickedBundleID
local eventTypes = {keyDown = 1, leftMouseDown = 2, leftMouseDragged = 3, leftMouseUp = 4}

local function keyEvent(key)
  return {
    getType = function() return eventTypes.keyDown end,
    getFlags = function() return {ctrl = true} end,
    getKeyCode = function() return key end,
  }
end

local function axElement(attributes, parent)
  return {
    attributeValue = function(_, name)
      if name == "AXParent" then
        return parent
      end
      return attributes[name]
    end,
  }
end

local function newTap(_, callback)
  local tap = {callback = callback}
  function tap:start()
    self.started = true
    return self
  end
  function tap:stop()
    self.started = false
  end
  table.insert(createdTaps, tap)
  return tap
end

local remapper = KeyRemapper.new({
  chromeBundleID = "com.google.Chrome",
  vsCodeBundleID = "com.microsoft.VSCode",
  terminalBundleIDs = {"net.kovidgoyal.kitty"},
}, {
  eventtapNew = newTap,
  frontmostApplication = function()
    return {bundleID = function() return frontmostBundleID end}
  end,
  focusedUIElement = function() return focusedElement end,
  eventTypes = eventTypes,
  applicationAt = function() return {bundleID = function() return clickedBundleID end} end,
  keyName = function(keyCode) return keyCode end,
  send = function(mods, key)
    table.insert(sent, {mods = mods, key = key})
  end,
})

local function assertModifiers(actual, expected)
  assert(#actual == #expected, "unexpected modifier count")
  for index, modifier in ipairs(expected) do
    assert(actual[index] == modifier, "unexpected modifier at index " .. index)
  end
end

local function assertTarget(bundleID, key, flags, expectedMods, expectedKey, context)
  local target = remapper:translate(bundleID, key, flags, context)
  assert(target, "expected a target for " .. bundleID .. " " .. key)
  assert(target.key == expectedKey, "unexpected target key for " .. key)
  assertModifiers(target.mods, expectedMods)
end

local function assertIgnored(bundleID, key, flags)
  assert(remapper:translate(bundleID, key, flags) == nil, "expected shortcut to pass through")
end

local gui = "com.apple.TextEdit"
local chrome = "com.google.Chrome"
local terminal = "net.kovidgoyal.kitty"
local vscode = "com.microsoft.VSCode"
local keepass = "org.keepassxc.keepassxc"
local obsidian = "md.obsidian"

assertTarget(gui, "c", {ctrl = true}, {"cmd"}, "c")
assertTarget(gui, "n", {ctrl = true}, {"cmd"}, "n")
assertIgnored(gui, "p", {ctrl = true})
assertIgnored(gui, "p", {ctrl = true, shift = true})
assertIgnored(obsidian, "p", {ctrl = true})
assertIgnored(obsidian, "p", {ctrl = true, shift = true})
for _, key in ipairs({"a", "c", "f", "n", "o", "s", "t", "v", "w", "x", "z",
    "b", "d", "e", "g", "i", "k", "l", ",", "/", ";", "0", "1", "9", "-", "="}) do
  assertTarget(obsidian, key, {ctrl = true}, {"cmd"}, key)
  assertTarget(obsidian, key, {ctrl = true, shift = true}, {"cmd", "shift"}, key)
end
assertTarget(obsidian, "h", {ctrl = true}, {"cmd", "alt"}, "f")
assertTarget(obsidian, "pageup", {ctrl = true}, {"cmd", "shift"}, "[")
assertTarget(obsidian, "pagedown", {ctrl = true}, {"cmd", "shift"}, "]")
assertTarget(obsidian, "return", {ctrl = true}, {"cmd"}, "return")
assertTarget(obsidian, "return", {ctrl = true, alt = true}, {"cmd", "alt"}, "return")
assertTarget(obsidian, "return", {ctrl = true, alt = true, shift = true}, {"cmd", "alt", "shift"}, "return")
assertTarget(obsidian, "left", {ctrl = true, alt = true}, {"cmd", "alt"}, "left")
assertTarget(obsidian, "right", {ctrl = true, alt = true}, {"cmd", "alt"}, "right")
assertTarget(obsidian, "left", {ctrl = true}, {"alt"}, "left")
assertTarget(obsidian, "right", {ctrl = true, shift = true}, {"alt", "shift"}, "right")
assertTarget(obsidian, "delete", {ctrl = true}, {"alt"}, "delete")
assertTarget(obsidian, "home", {ctrl = true}, {"cmd"}, "up")
assertIgnored(obsidian, "tab", {ctrl = true})
assertIgnored(obsidian, "tab", {ctrl = true, shift = true})
assertIgnored(obsidian, "b", {cmd = true})
assertIgnored(obsidian, "b", {ctrl = true, alt = true})
assertIgnored(gui, "b", {ctrl = true})
assertTarget(gui, "z", {ctrl = true, shift = true}, {"cmd", "shift"}, "z")
assertTarget(gui, "y", {ctrl = true}, {"cmd", "shift"}, "z")
assertTarget(gui, "left", {ctrl = true}, {"alt"}, "left")
assertTarget(gui, "right", {ctrl = true, shift = true}, {"alt", "shift"}, "right")
assertTarget(gui, "delete", {ctrl = true}, {"alt"}, "delete")
assertTarget(gui, "forwarddelete", {ctrl = true}, {"alt"}, "forwarddelete")
assertTarget(gui, "home", {}, {"cmd"}, "left")
assertTarget(gui, "end", {shift = true}, {"cmd", "shift"}, "right")
assertTarget(gui, "home", {ctrl = true}, {"cmd"}, "up")
assertTarget(gui, "end", {ctrl = true, shift = true}, {"cmd", "shift"}, "down")
assertIgnored(gui, "c", {ctrl = true, cmd = true})

assertIgnored(terminal, "left", {ctrl = true})
assertIgnored(terminal, "p", {ctrl = true})
assertTarget(terminal, "c", {ctrl = true, shift = true}, {"cmd"}, "c")
assertTarget(terminal, "v", {ctrl = true, shift = true}, {"cmd"}, "v")
assertTarget(terminal, "z", {ctrl = true, shift = true}, {"cmd", "shift"}, "z")
assertIgnored(vscode, "c", {ctrl = true})
assertIgnored(vscode, "c", {ctrl = true, shift = true})

assertTarget(keepass, "y", {ctrl = true}, {"cmd"}, "y")
assertTarget(keepass, "b", {ctrl = true}, {"cmd"}, "b")
assertTarget(keepass, "c", {ctrl = true, shift = true}, {"cmd", "shift"}, "c")
assertTarget(keepass, "l", {ctrl = true, shift = true}, {"cmd", "shift"}, "l")
assertTarget(keepass, "v", {ctrl = true, shift = true}, {"cmd", "shift"}, "v")
assertTarget(keepass, "j", {ctrl = true, shift = true}, {"cmd", "shift"}, "j")
assertTarget(keepass, ",", {ctrl = true, shift = true}, {"cmd", "shift"}, ",")
assertTarget(keepass, "down", {ctrl = true}, {"cmd"}, "down")
assertTarget(keepass, "tab", {ctrl = true}, {"alt"}, "tab")
assertTarget(keepass, "tab", {ctrl = true, shift = true}, {"alt", "shift"}, "tab")
assertTarget(keepass, "pageup", {ctrl = true, shift = true}, {"cmd", "shift"}, "pageup")
assertTarget(keepass, "f4", {ctrl = true}, {"cmd"}, "w")
assertTarget(keepass, "9", {alt = true}, {"cmd"}, "9")
assertTarget(keepass, "left", {ctrl = true}, {"alt"}, "left")
assertIgnored(keepass, "h", {ctrl = true})
assertIgnored(keepass, "h", {ctrl = true, shift = true})
assertIgnored(keepass, "1", {ctrl = true})
assertIgnored(keepass, "y", {ctrl = true, alt = true, cmd = true})
assertIgnored(keepass, "a", {ctrl = true, alt = true})

local codexInput = axElement({
  AXRole = "AXTextArea",
  AXDescription = "Ask for follow-up changes",
})
local searchInput = axElement({
  AXRole = "AXTextField",
  AXDescription = "Search",
})
local codeGroup = axElement({AXRole = "AXGroup", AXSubrole = "AXCodeStyleGroup"})
local editorInput = axElement({AXRole = "AXTextArea"}, codeGroup)
local terminalInput = axElement({
  AXRole = "AXTextField",
  AXDescription = "Terminal 1, zsh Use Option+F1 for terminal accessibility help",
})

assert(remapper:_isVSCodeTextInput(codexInput))
assert(remapper:_isVSCodeTextInput(searchInput))
assert(not remapper:_isVSCodeTextInput(editorInput))
assert(not remapper:_isVSCodeTextInput(terminalInput))
assertTarget(vscode, "left", {ctrl = true}, {"alt"}, "left", {vsCodeTextInput = true})
assertTarget(vscode, "c", {ctrl = true}, {"cmd"}, "c", {vsCodeTextInput = true})
assertTarget(vscode, "y", {ctrl = true}, {"cmd", "shift"}, "z", {vsCodeTextInput = true})
assert(remapper:translate(vscode, "p", {ctrl = true}, {vsCodeTextInput = true}) == nil)
assert(remapper:translate(vscode, "p", {ctrl = true, shift = true}, {vsCodeTextInput = true}) == nil)
assertIgnored(vscode, "left", {ctrl = true})

assertTarget(chrome, "p", {ctrl = true}, {"cmd", "shift"}, "a")
assertTarget(chrome, "h", {ctrl = true}, {"cmd"}, "left")
assertTarget(chrome, "j", {ctrl = true}, {"ctrl", "shift"}, "tab")
assertTarget(chrome, "k", {ctrl = true}, {"ctrl"}, "tab")
assertTarget(chrome, "l", {ctrl = true}, {"cmd"}, "right")
assertTarget(chrome, "g", {ctrl = true}, {"cmd"}, "g")
assertTarget(chrome, "g", {ctrl = true, shift = true}, {"cmd", "shift"}, "g")
assertTarget(chrome, "t", {ctrl = true}, {"cmd"}, "t")
assertTarget(chrome, "t", {ctrl = true, shift = true}, {"cmd", "shift"}, "t")
assertTarget(chrome, "r", {ctrl = true}, {"cmd"}, "r")
assertTarget(chrome, "r", {ctrl = true, shift = true}, {"cmd", "shift"}, "r")
assertTarget(chrome, "n", {ctrl = true}, {"cmd"}, "n")
assertTarget(chrome, "n", {ctrl = true, shift = true}, {"cmd", "shift"}, "n")
assertTarget(chrome, "o", {ctrl = true}, {"cmd"}, "o")
assertTarget(chrome, "d", {ctrl = true}, {"cmd"}, "d")
assertTarget(chrome, "d", {ctrl = true, shift = true}, {"cmd", "shift"}, "d")
assertTarget(chrome, "1", {ctrl = true}, {"cmd"}, "1")
assertTarget(chrome, "0", {ctrl = true}, {"cmd"}, "0")
assertTarget(chrome, "b", {ctrl = true, shift = true}, {"cmd", "shift"}, "b")
assertTarget(chrome, "delete", {ctrl = true, shift = true}, {"cmd", "shift"}, "delete")
assertTarget(chrome, "w", {ctrl = true, shift = true}, {"cmd", "shift"}, "w")
assertTarget(chrome, "c", {ctrl = true}, {"cmd"}, "c")

remapper:start()
remapper:start()
assert(#createdTaps == 1 and createdTaps[1].started, "start must be idempotent")

local event = keyEvent("p")
assert(createdTaps[1].callback(event))
assert(#sent == 1)
assert(sent[1].key == "a")
assertModifiers(sent[1].mods, {"cmd", "shift"})

frontmostBundleID = vscode
focusedElement = codexInput
local wordLeftEvent = keyEvent("left")
assert(createdTaps[1].callback(wordLeftEvent))
assert(#sent == 2 and sent[2].key == "left")
assertModifiers(sent[2].mods, {"alt"})

focusedElement = editorInput
assert(not createdTaps[1].callback(wordLeftEvent))
assert(#sent == 2, "Monaco editor navigation must remain application-owned")

focusedElement = terminalInput
assert(not createdTaps[1].callback(wordLeftEvent))
assert(#sent == 2, "terminal navigation must remain shell-owned")

local copyEvent = keyEvent("c")
for _, element in ipairs({editorInput, terminalInput}) do
  focusedElement = element
  assert(not createdTaps[1].callback(copyEvent))
end
assert(#sent == 2, "editor and terminal copy must remain application-owned")
focusedElement = codexInput
assert(createdTaps[1].callback(copyEvent))
assert(#sent == 3 and sent[3].key == "c")
assertModifiers(sent[3].mods, {"cmd"})

frontmostBundleID = obsidian
local beforeObsidian = #sent
for _, key in ipairs({"c", "v", "b", "i", "k"}) do
  local shortcut = keyEvent(key)
  assert(createdTaps[1].callback(shortcut))
  assert(sent[#sent].key == key)
  assertModifiers(sent[#sent].mods, {"cmd"})
end
assert(#sent == beforeObsidian + 5)
assert(not createdTaps[1].callback(event))
assert(#sent == beforeObsidian + 5, "Obsidian Quick switcher must receive physical Ctrl+P")

local function mouseEvent(kind, flags)
  local rewritten
  assert(not createdTaps[1].callback({
    getType = function() return eventTypes[kind] end,
    location = function() return {x = 10, y = 20} end,
    getFlags = function() return flags end,
    setFlags = function(_, value) rewritten = value end,
  }))
  return rewritten
end

clickedBundleID = chrome
local down = mouseEvent("leftMouseDown", {ctrl = true, shift = true})
assert(down.cmd and down.shift and not down.ctrl)
clickedBundleID = gui
assert(mouseEvent("leftMouseDragged", {ctrl = true}).cmd)
assert(mouseEvent("leftMouseUp", {ctrl = true}).cmd)
frontmostBundleID = chrome
assert(mouseEvent("leftMouseDown", {ctrl = true}) == nil)
assert(mouseEvent("leftMouseUp", {ctrl = true}) == nil)
clickedBundleID = chrome
assert(mouseEvent("leftMouseDown", {}) == nil)
assert(mouseEvent("leftMouseDown", {ctrl = true, alt = true, cmd = true}) == nil)

remapper:stop()
assert(not createdTaps[1].started and remapper.tap == nil)

print("Hammerspoon key remapper tests passed")
