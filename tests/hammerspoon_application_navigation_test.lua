-- Run from the repository root: lua tests/hammerspoon_application_navigation_test.lua
package.path = "home/.hammerspoon/?.lua;home/.hammerspoon/?/init.lua;" .. package.path

hs = {
  timer = {
    secondsSinceEpoch = function() return 0 end,
    doAfter = function(_, callback) callback() end,
  },
  notify = {new = function() return {send = function() end} end},
}

local ApplicationNavigation = require("modules.application_navigation")
local RequestGate = require("modules.request_gate")
local gate = RequestGate.new()
local activated
local chooserShown
local excludedID
local records = {{id = 9, bundleID = "example.app", appName = "Example", title = "Only"}}
local focusedWindow = {}
local repository = {
  listForBundle = function(_, bundleID, callback)
    assert(bundleID == "example.app")
    callback(records)
  end,
  focusedWindow = function() return focusedWindow end,
  record = function(_, window)
    return window == focusedWindow and {id = 1, screen = "screen"} or nil
  end,
}
local appNavigation = ApplicationNavigation.new({
  repository = repository,
  orchestrator = {
    activate = function(_, record) activated = record end,
    activeScreen = function() return "screen" end,
    capture = function(_, mode, generation)
      return {screen = "screen", mode = mode, generation = generation}
    end,
    excluded = function() return excludedID end,
    expectBundle = function() end,
  },
  chooserFactory = function()
    return {show = function(_, choices, callback) chooserShown = choices; callback(choices[1]) end}
  end,
  gate = gate,
})

local generation = gate:next()
appNavigation:_showOrChoose(records, {generation = generation}, true)
assert(#chooserShown == 1 and activated.id == 9)

records = {
  {id = 9, bundleID = "example.app", appName = "Example", title = "First"},
  {id = 10, bundleID = "example.app", appName = "Example", title = "Second"},
}
appNavigation.chooserFactory = function()
  return {show = function(_, choices, callback) chooserShown = choices; callback(choices[2]) end}
end
appNavigation:_showOrChoose(records, {generation = generation}, true)
assert(#chooserShown == 2 and activated.id == 10)

excludedID = 9
activated = nil
appNavigation:_showOrChoose(records, {generation = generation, mode = "other"}, false)
assert(activated.id == 10)
excludedID = nil

activated = nil
appNavigation:activate({bundleID = "example.app"}, "focused", false)
assert(activated.id == 9)

activated = nil
local captured = {generation = gate:next(), mode = "other", screen = "screen"}
appNavigation:activate({bundleID = "example.app"}, "other", false, captured)
assert(activated.id == 9 and gate:current() == captured.generation)

activated = nil
gate:next()
appNavigation:activate({bundleID = "example.app"}, "other", false, captured)
assert(activated == nil)

activated = nil
local staleGeneration = gate:next()
gate:next()
appNavigation:_waitForWindow({bundleID = "example.app"}, {request = {generation = staleGeneration}})
assert(activated == nil)

local regular = {id = 20, appName = "Kitty", title = "terminal"}
local project = {id = 21, appName = "Kitty", title = "my-project | Codex"}
local launchCount, finishLaunch = 0, nil
hs.application = {get = function() return {} end}
appNavigation._launch = function(_, _, _, _, callback)
  launchCount = launchCount + 1
  finishLaunch = callback
end
local projectSession = {
  bundleID = "example.app",
  matchesTitle = function(title) return title == project.title end,
}
records = {regular}
appNavigation:activate(projectSession, "focused", false)
appNavigation:activate(projectSession, "focused", false)
assert(launchCount == 1 and activated == nil)
records = {regular, project}
finishLaunch(true)
assert(activated == project)

print("Hammerspoon application navigation tests passed")
