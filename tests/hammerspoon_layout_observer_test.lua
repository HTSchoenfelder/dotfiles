-- Run from the repository root: lua tests/hammerspoon_layout_observer_test.lua
package.path = "home/.hammerspoon/?.lua;home/.hammerspoon/?/init.lua;" .. package.path

local LayoutObserver = require("modules.layout_observer")
local timers, focusCalls, screenCalls = {}, 0, 0
local filter, watcher = {}, {}

function filter:subscribe(event, callback)
  assert(event == "focused", "only native focus is observed for window navigation")
  assert(not self.callback, "start must subscribe once")
  self.callback = callback
end
function filter:unsubscribeAll() self.callback = nil end
function watcher:start() self.started = true; return self end
function watcher:stop() self.started = false end

local observer = LayoutObserver.new({
  onFocus = function() focusCalls = focusCalls + 1 end,
  onScreensChanged = function() screenCalls = screenCalls + 1 end,
}, {validationDelaySeconds = 0.08}, {
  after = function(delay, callback)
    assert(delay == 0.08)
    local timer = {fire = callback, stop = function(self) self.stopped = true end}
    timers[#timers + 1] = timer
    return timer
  end,
  events = {focused = "focused"},
  filterNew = function() return filter end,
  screenWatcherNew = function(callback) watcher.callback = callback; return watcher end,
  pointerTapNew = function() error("pointer events must not participate in navigation") end,
}):start()
observer:start()
assert(filter.callback and watcher.started and #timers == 0)
filter.callback()
filter.callback()
for _, timer in ipairs(timers) do
  if not timer.stopped then timer.fire() end
end
assert(focusCalls == 1, "two native focus notifications settle to one observation")

watcher.callback()
assert(screenCalls == 1)
observer:stop()
assert(not filter.callback and not watcher.started)

print("Hammerspoon layout observer tests passed")
