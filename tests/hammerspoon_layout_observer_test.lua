-- Run from the repository root: lua tests/hammerspoon_layout_observer_test.lua
package.path = "home/.hammerspoon/?.lua;home/.hammerspoon/?/init.lua;" .. package.path

local timers = {}
local calls = {created = 0, focus = 0, lifecycle = 0, move = 0, screens = 0}

local filter = {}
function filter:subscribe(events, callback) self.events = events; self.callback = callback end
function filter:unsubscribeAll() self.unsubscribed = true end

local watcher = {}
function watcher:start() self.started = true; return self end
function watcher:stop() self.stopped = true end
local pointerTap = setmetatable({}, {__index = watcher})

local window = {}
function window:id() return 42 end

local LayoutObserver = require("modules.layout_observer")
local observer = LayoutObserver.new({
  onCreated = function(candidate)
    assert(candidate == window)
    calls.created = calls.created + 1
  end,
  onFocus = function() calls.focus = calls.focus + 1 end,
  onLifecycle = function(candidate)
    assert(candidate == window)
    calls.lifecycle = calls.lifecycle + 1
  end,
  onMove = function(candidate)
    assert(candidate == window)
    calls.move = calls.move + 1
  end,
  onScreensChanged = function() calls.screens = calls.screens + 1 end,
}, {validationDelaySeconds = 0.08}, {
  after = function(delay, callback)
    assert(delay == 0.08)
    timers[#timers + 1] = callback
    return {stop = function(self) self.stopped = true end}
  end,
  events = {
    created = "created",
    destroyed = "destroyed",
    focused = "focused",
    moved = "moved",
    notInCurrentSpace = "notInCurrentSpace",
    notVisible = "notVisible",
  },
  filterNew = function() return filter end,
  screenWatcherNew = function(callback) watcher.callback = callback; return watcher end,
  pointerTapNew = function(callback) pointerTap.callback = callback; return pointerTap end,
}):start()

assert(filter.callback and watcher.started and #filter.events == 6)

filter.callback(window, nil, "created")
assert(calls.created == 1)

filter.callback(window, nil, "focused")
filter.callback(window, nil, "focused")
timers[1]()
timers[2]()
assert(calls.focus == 1)

filter.callback(window, nil, "moved")
filter.callback(window, nil, "moved")
timers[3]()
timers[4]()
assert(calls.move == 1)

filter.callback(window, nil, "destroyed")
timers[5]()
assert(calls.lifecycle == 1)

watcher.callback()
assert(calls.screens == 1)

local focusCount = 0
local focus = nil
local buttons = {}
local target = {isStandard = function() return true end,
  focus = function(self) focus = self; focusCount = focusCount + 1 end,
  application = function() return {bundleID = function() return "example.app" end} end}
hs = {
  eventtap = {checkMouseButtons = function() return buttons end},
  mouse = {absolutePosition = function() return {x = 30, y = 40} end},
  window = {focusedWindow = function() return focus end},
  axuielement = {systemElementAtPosition = function(point)
    assert(point.x == 30 and point.y == 40)
    return {AXWindow = {asHSWindow = function() return target end}}
  end},
}
pointerTap.callback(true)
pointerTap.callback(true)
assert(#timers == 6)
timers[6]()
assert(focusCount == 1)
focus = nil
pointerTap.callback(true)
local pending = observer.pointerTimer
pointerTap.callback(false)
assert(pending.stopped and not observer.pointerTimer)
buttons.left = true
pointerTap.callback(true)
timers[#timers]()
assert(focusCount == 1, "dragging keeps keyboard focus")
buttons.left = nil
focus = {isStandard = function() return false end, application = function() return nil end}
pointerTap.callback(true)
timers[#timers]()
assert(focusCount == 1, "a chooser or dialog keeps focus")

observer:stop()
assert(filter.unsubscribed and watcher.stopped and pointerTap.stopped)

print("Hammerspoon layout observer tests passed")
