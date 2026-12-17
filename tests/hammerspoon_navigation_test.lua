-- Run from the repository root: lua tests/hammerspoon_navigation_test.lua
package.path = "home/.hammerspoon/?.lua;home/.hammerspoon/?/init.lua;" .. package.path

local WindowHistory = require("modules.window_history")
local WindowRepository = require("modules.window_repository")
local RequestGate = require("modules.request_gate")

local history = WindowHistory.new()
history:seed({3, 2, 1})
history:remember(2)
local ordered = history:sort({{id = 1}, {id = 2}, {id = 3}, {id = 4}})
assert(ordered[1].id == 2)
assert(ordered[2].id == 3 and ordered[3].id == 1)
assert(ordered[4].id == 4)

local screen = {}
function screen:getUUID() return "display" end
local application = {}
function application:bundleID() return "example.app" end
function application:name() return "Example" end
local window = {}
function window:id() return 42 end
function window:isStandard() return true end
function window:isFullScreen() return false end
function window:isMinimized() return false end
function window:title() return "Title" end
function window:application() return application end
function window:screen() return screen end

local normalized = WindowRepository.windowRecord(window)
assert(normalized.id == 42 and normalized.bundleID == "example.app")
assert(normalized.screenID == "display" and normalized.window == window)
assert(WindowRepository.isSlotCandidate(normalized))
assert(not WindowRepository.isSlotCandidate({title = "project-overlay-terminal-123"}))

local secondWindow = setmetatable({}, {__index = window})
function secondWindow:id() return 2 end
local fullScreenWindow = setmetatable({}, {__index = window})
function fullScreenWindow:id() return 3 end
function fullScreenWindow:isFullScreen() return true end
function application:allWindows() return {window, secondWindow, fullScreenWindow} end
local allWindows = {secondWindow, window, fullScreenWindow, {id = function() end}}
local inventories = 0
local repository = WindowRepository.new(history, {
  applicationsForBundleID = function(bundleID)
    assert(bundleID == "example.app")
    return {application}
  end,
  orderedWindows = function() return {window, secondWindow, fullScreenWindow} end,
  allWindows = function()
    inventories = inventories + 1
    return allWindows
  end,
  focusedWindow = function() return secondWindow end,
})
local records
repository:listAll(function(values) records = values end)
assert(#records == 2 and repository:focusedRecord(records).id == 2)
local matches = repository:matchingBundle(records, "example.app")
assert(#matches == 2)
assert(repository:borderRecord(fullScreenWindow).id == 3)
local scoped
repository:listForBundle("example.app", function(values) scoped = values end)
assert(#scoped == 2 and scoped[1].id == 2 and scoped[2].id == 42)

inventories = 0
local snapshot = repository:windowsByID()
assert(inventories == 1 and snapshot[2] == secondWindow and snapshot[42] == window)
allWindows = {}
assert(next(repository:windowsByID()) == nil and inventories == 2)

local gate = RequestGate.new()
local first = gate:next()
local second = gate:next()
assert(not gate:isCurrent(first) and gate:isCurrent(second))

local definitions = require("apps")
local byKey = {}
for _, definition in ipairs(definitions) do
  if definition.key then byKey[definition.key] = definition end
end
assert(byKey.i == nil and byKey.u == nil)
local byID = {}
for _, definition in ipairs(definitions) do
  if definition.id then byID[definition.id] = definition end
end
assert(byID.chat.bundleID == "com.google.Chrome.app.pommaclcbfghclhalboakcipcmmndhcj")
assert(byID.meet.bundleID == "com.google.Chrome.app.kjgfgldnnfoeklkmfkjfagphfepbbdan")
assert(byID.gmail.bundleID == "com.google.Chrome.app.fmgjjmmmlfnkbppncabfkddbjimcfncm")
assert(byID.calendar.bundleID == "com.google.Chrome.app.kjbdgfilnfhdoflbpgamdcdgpehopbep")
assert(byID.spotify.bundleID == "com.google.Chrome.app.pjibgclleladliembfgfagdaldikeohf")
assert(definitions.groups[1].key == "i" and definitions.groups[1].applications[2] == "meet")
assert(definitions.groups[2].key == "u" and definitions.groups[2].applications[2] == "calendar")
assert(byKey.j.bundleID == "net.kovidgoyal.kitty" and byKey.k.bundleID == "com.microsoft.VSCode")
assert(byKey.c == nil)

if hs then
  local shortcuts = {}
  for _, entry in ipairs(require("shortcut_catalog").items()) do
    if entry.shortcut then shortcuts[entry.shortcut] = entry.description end
  end
  assert(shortcuts["MainMod + K"] == "Focus Code")
  assert(shortcuts["MainMod + J"] == "Focus Kitty")
  assert(not shortcuts["MainMod + Shift + K"])
  assert(not shortcuts["MainMod + . → W"])
  assert(shortcuts["MainMod + /"] == "Keep focused slot only")
  assert(shortcuts["MainMod + Shift + /"] == "Use two slots on focused display")
  assert(shortcuts["MainMod + . → /"] and not shortcuts["MainMod + . → M"])
end

local WindowNavigation = require("modules.window_navigation")
local focusedRecord = {id = 10, bundleID = "a", screenID = "first"}
local fakeRepository = {
  listAll = function(_, callback)
    callback({
      {id = 10, bundleID = "a", appName = "A", title = "One"},
      {id = 11, bundleID = "a", appName = "A", title = "Two"},
      {id = 12, bundleID = "b", appName = "B", title = "Three"},
    })
  end,
  focusedRecord = function()
    return focusedRecord
  end,
  orderedByHistory = function(_, values) return values end,
  isUsable = function(_, candidate) return candidate ~= nil end,
}
local chooserItems
local filteredChooser = WindowNavigation.new({
  repository = fakeRepository,
  gate = RequestGate.new(),
  orchestrator = {
    capture = function(_, mode, generation)
      assert(mode == "other")
      return {generation = generation, screenKey = "first", screen = {}}
    end,
    excluded = function() return nil end,
  },
  chooserFactory = function()
    return {show = function(_, choices) chooserItems = choices end}
  end,
})
filteredChooser:chooseAny("other", true)
assert(#chooserItems == 2 and chooserItems[1].id == 10 and chooserItems[2].id == 11)

local adoptedRecord, adoptedRequest
local commaGate = RequestGate.new()
local comma = {directions = {}}
function comma:cycle(kind, direction, options)
  self.directions[#self.directions + 1] = direction
  if options then
    self.session = {kind = kind}
    self.options = options
    options.load(function(items, currentID) self.items, self.currentID = items, currentID end)
  end
end
local activeScreen = "first"
local commaNavigation = WindowNavigation.new({
  repository = fakeRepository,
  commaSelection = comma,
  gate = commaGate,
  orchestrator = {
    capture = function(_, mode, generation)
      return {generation = generation, screenKey = activeScreen, screen = activeScreen, mode = mode}
    end,
    activate = function(_, record, request)
      adoptedRecord, adoptedRequest = record, request
    end,
  },
  allScreens = function() return {} end,
})
commaNavigation:cycle(1, true, "other")
assert(#comma.items == 2 and comma.currentID == 10)
commaNavigation:cycle(-1, false, "focused")
assert(comma.directions[2] == -1 and #comma.items == 2 and commaGate:current() == 1)
comma.options.onSelect(comma.items[2])
assert(adoptedRecord.id == 11 and adoptedRequest.mode == "other")
comma.session = nil
activeScreen = "empty"
commaNavigation:cycle(-1, false, "focused")
assert(comma.options.screen == "empty" and #comma.items == 3 and comma.currentID == nil)

local firstDisplay = {}
function firstDisplay:getUUID() return "first" end
function firstDisplay:frame() return {x = 0, y = 0, w = 1000, h = 800} end
local secondDisplay = {}
function secondDisplay:getUUID() return "second" end
function secondDisplay:frame() return {x = 1000, y = 0, w = 1000, h = 800} end
local activeDisplay = firstDisplay
local actions = {}
local placementGate = RequestGate.new()
local placementNavigation = WindowNavigation.new({
  repository = {},
  gate = placementGate,
  orchestrator = {
    activeScreen = function() return activeDisplay end,
    switchScreen = function(_, display) activeDisplay = display; actions[#actions + 1] = "switch" end,
    keepOnly = function() actions[#actions + 1] = "one" end,
    enableTwo = function() actions[#actions + 1] = "two" end,
    toggleRatio = function() actions[#actions + 1] = "ratio" end,
  },
  allScreens = function() return {secondDisplay, firstDisplay} end,
})
placementNavigation:makeFocusedSingle()
placementNavigation:enableTwo()
placementNavigation:toggleRatio()
placementNavigation:focusOtherDisplay()
assert(table.concat(actions, ",") == "one,two,ratio,switch")
assert(activeDisplay == secondDisplay)
placementNavigation:focusOtherDisplay()
assert(activeDisplay == firstDisplay)

print("Hammerspoon navigation tests passed")
