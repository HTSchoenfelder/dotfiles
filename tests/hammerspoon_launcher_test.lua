-- Run from the repository root: lua tests/hammerspoon_launcher_test.lua
package.path = "home/.hammerspoon/?.lua;" .. package.path

local iconBundleID
hs = {
  application = {
    infoForBundlePath = function(path)
      if path == "/Applications/Visible.app" then
        return {CFBundleIdentifier = "example.visible", CFBundleDisplayName = "Visible"}
      end
      if path == "/Applications/Unidentified.app" then return nil end
      return {CFBundleIdentifier = "example.helper", CFBundleDisplayName = "Helper"}
    end,
  },
  image = {
    imageFromAppBundle = function(bundleID)
      iconBundleID = bundleID
      return "icon"
    end,
    iconForFile = function() return "file-icon" end,
  },
}

local Launcher = require("launcher")
local launcher = Launcher.new({})
local choices = launcher:_choices(table.concat({
  "/Applications/Visible.app",
  "/Applications/Visible.app/Contents/Helpers/Helper.app",
  "/System/Library/PrivateFrameworks/Example.framework/Helper.app",
}, "\n"))

assert(#choices == 1 and choices[1].text == "Visible")
assert(choices[1].image == "icon" and iconBundleID == "example.visible")

local RequestGate = require("modules.request_gate")
local ApplicationNavigation = require("modules.application_navigation")
local gate = RequestGate.new()
local placed, selected, finishSearch, finishOpen, launchedPath
local records = {{id = 8, title = "Window"}}
hs.task = {new = function(executable, callback, args)
  return {start = function()
    if executable == "/usr/bin/mdfind" then
      finishSearch = function() callback(0, "/Applications/Visible.app\n/Applications/Unidentified.app", "") end
    else
      assert(executable == "/usr/bin/open")
      assert(table.concat(args, "|") == "-g|-a|/Applications/Visible.app")
      finishOpen = function() callback(0) end
    end
    return true
  end}
end}
hs.application.get = function() return nil end
hs.application.launchOrFocus = function(path) launchedPath = path end
hs.timer = {secondsSinceEpoch = function() return 1 end}
local orchestrator = {
  capture = function(_, mode, generation)
    return {mode = mode, generation = generation, screen = "other"}
  end,
  activate = function(_, record, request) placed = {record = record, request = request} end,
  excluded = function() end,
  expectBundle = function() end,
}
local activeLauncher = Launcher.new({
  gate = gate, orchestrator = orchestrator,
  applications = ApplicationNavigation.new({
    gate = gate, orchestrator = orchestrator,
    repository = {listForBundle = function(_, bundleID, callback)
      assert(bundleID == "example.visible")
      callback(records)
    end},
  }),
  chooserFactory = function()
    return {isVisible = function() return false end, show = function(_, items, callback, screen)
      assert(screen == "other")
      selected = function(index) callback(items[index]) end
    end}
  end,
})
activeLauncher:toggle()
finishSearch()
selected(2)
assert(placed.record.id == 8 and placed.request.screen == "other")

-- A cold launch adopts only a window belonging to the selected bundle.
records, placed = {}, nil
activeLauncher:toggle()
finishSearch()
selected(2)
assert(finishOpen and not placed and not launchedPath)
records = {{id = 9, title = "New window"}}
finishOpen()
assert(placed.record.id == 9 and placed.request.generation == gate:current())

activeLauncher:toggle()
finishSearch()
selected(1)
assert(launchedPath == "/Applications/Unidentified.app")

-- Superseding a request discards both late Spotlight results and chooser selections.
placed, selected, launchedPath = nil, nil, nil
activeLauncher:toggle()
gate:next()
finishSearch()
assert(selected == nil)
activeLauncher:toggle()
finishSearch()
gate:next()
selected(1)
selected(2)
assert(launchedPath == nil and placed == nil)

print("Hammerspoon launcher tests passed")
