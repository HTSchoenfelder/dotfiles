-- Run from the repository root: lua tests/hammerspoon_layout_test.lua
package.path = "home/.hammerspoon/?.lua;home/.hammerspoon/?/init.lua;" .. package.path

local planner = require("modules.layout_planner")
local RequestGate = require("modules.request_gate")
local LayoutOrchestrator = require("modules.layout_orchestrator")

local half = planner.frames({x = 0, y = 0, w = 1000, h = 800}, 2, 5, 0.5)
local wide = planner.frames({x = 0, y = 0, w = 1000, h = 800}, 2, 5, 0.7)
assert(half[1].w == 492 and half[2].x == 502)
assert(wide[1].w == 689 and wide[2].x == 699)

local function fixture()
  local firstScreen = {uuid = "first", x = 0}
  local secondScreen = {uuid = "second", x = 1000}
  for _, screen in ipairs({firstScreen, secondScreen}) do
    function screen:getUUID() return self.uuid end
    function screen:frame() return {x = self.x, y = 0, w = 1000, h = 800} end
  end
  local windows, focused, rank = {}, nil, {}
  local timers, effects = {}, 0
  local application = {isHidden = function() return false end,
    bundleID = function() return "example.app" end}
  local function add(id, screen, options)
    options = options or {}
    local window = {number = id, display = screen, minimized = options.minimized == true,
      visible = options.visible ~= false, focusCount = 0, raiseCount = 0,
      currentFrame = {x = screen.x + 30, y = 30, w = 400, h = 300}}
    function window:id() return self.number end
    function window:screen() return self.display end
    function window:frame() return self.currentFrame end
    function window:application() return application end
    function window:isMinimized() return self.minimized end
    function window:unminimize()
      effects = effects + 1
      self.minimized = false
      self.visible = true
    end
    function window:focus()
      effects = effects + 1
      self.focusCount = self.focusCount + 1
      focused = self
    end
    function window:raise() effects = effects + 1; self.raiseCount = self.raiseCount + 1 end
    function window:destroy()
      self.closed = true
      windows[id] = nil
      if focused == self then focused = nil end
    end
    function window:close()
      effects = effects + 1
      self:destroy()
      return true
    end
    function window:setFrameWithWorkarounds(frame)
      effects = effects + 1
      self.currentFrame = frame
      self.display = frame.x >= 1000 and secondScreen or firstScreen
    end
    windows[id] = window
    rank[id] = id
    return window
  end
  local repository = {
    focusedWindow = function() return focused end,
    isUsable = function(_, window) return window and not window.closed end,
    windowsByID = function() return windows end,
    recordForID = function(self, id) return self:record(windows[id]) end,
    record = function(_, window)
      return window and {id = window:id(), window = window, screen = window:screen(),
        screenID = window:screen():getUUID(), minimized = window.minimized,
        visible = window.visible}
    end,
    listAll = function(_, callback)
      local records = {}
      for id, window in pairs(windows) do
        records[#records + 1] = {id = id, window = window,
          screen = window:screen(), screenID = window:screen():getUUID(),
          minimized = window.minimized, visible = window.visible}
      end
      callback(records)
    end,
    orderedByHistory = function(_, records)
      table.sort(records, function(a, b) return rank[a.id] < rank[b.id] end)
      return records
    end,
  }
  local filter = {}
  function filter:subscribe(event, callback) self[event] = callback end
  function filter:unsubscribeAll() self.focused = nil end
  local watcher = {start = function(self) return self end, stop = function() end}
  hs = {printf = function() end, axuielement = {
    windowElement = function(window)
      return {isValid = function() return not window.closed end}
    end,
  }}
  local gate = RequestGate.new()
  local orchestrator = LayoutOrchestrator.new(repository, gate, {gap = 5}, {
    after = function(_, callback)
      local timer = {fire = callback, stop = function(self) self.stopped = true end}
      timers[#timers + 1] = timer
      return timer
    end,
    mainScreen = function() return firstScreen end,
    filterNew = function() return filter end,
    screenWatcherNew = function(callback) watcher.callback = callback; return watcher end,
    events = {focused = "focused"},
  }):start()
  local function runTimers()
    local pending = timers
    timers = {}
    for _, timer in ipairs(pending) do
      if not timer.stopped then timer.fire() end
    end
  end
  local function select(window, mode)
    orchestrator:activate({id = window:id(), window = window}, orchestrator:capture(mode, gate:next()))
  end
  return {first = firstScreen, second = secondScreen, add = add, select = select,
    focus = function(window) focused = window end, focused = function() return focused end,
    rank = rank, gate = gate, orchestrator = orchestrator, runTimers = runTimers,
    effects = function() return effects end,
    emit = function(event, window)
      if filter[event] then filter[event](window, nil, event) end
    end,
    screensChanged = watcher.callback}
end

local session = fixture()
local left = session.add(1, session.first)
local parked = session.add(2, session.first)
local older = session.add(3, session.first)
session.focus(left)
session.select(parked, "focused")
local layout = session.orchestrator.layouts.first
assert(layout.wanted == 1 and layout.slots[1].windowID == 2)
assert(left:screen() == session.first and session.focused() == parked)
-- The unselected window stays native and remains a refill candidate.
session.select(older, "other")
assert(layout.wanted == 2 and layout.slots[1].windowID == 2 and layout.slots[2].windowID == 3)
assert(session.focused() == parked and parked:frame().w == 689)
assert(older.raiseCount == 1 and older.focusCount == 0)
session.orchestrator:focusNext()
assert(session.focused() == older)
session.orchestrator:rotatePositions()
assert(layout.slots[1].windowID == 3 and layout.slots[2].windowID == 2)
assert(session.focused() == parked)
session.orchestrator:toggleRatio()
assert(layout.ratio == 0.5 and older:frame().w == 492)
session.orchestrator:keepOnly()
assert(layout.wanted == 1 and layout.slots[1].windowID == 2)
session.orchestrator:enableTwo()
assert(layout.wanted == 2 and layout.slots[2].windowID == 1)
assert(session.focused() == parked)
assert(left.raiseCount == 1 and left.focusCount == 0)
assert(layout.ratio == 0.5 and parked:frame().w == 492)
session.orchestrator:toggleRatio()
assert(layout.ratio == 0.7 and parked:frame().w == 689)
session.orchestrator:toggleRatio()
assert(layout.ratio == 0.5 and parked:frame().w == 492)

local minimizedRefill = fixture()
local visibleMaster = minimizedRefill.add(5, minimizedRefill.first)
local minimizedCandidate = minimizedRefill.add(
  6, minimizedRefill.first, {minimized = true, visible = false}
)
minimizedRefill.focus(visibleMaster)
minimizedRefill.rank[6] = 0
local remoteCandidate = minimizedRefill.add(60, minimizedRefill.second)
local hiddenCandidate = minimizedRefill.add(61, minimizedRefill.first, {visible = false})
minimizedRefill.orchestrator:capture("focused", minimizedRefill.gate:next())
minimizedRefill.orchestrator:enableTwo()
local restored = minimizedRefill.orchestrator.layouts.first
assert(restored.wanted == 2 and restored.slots[2].windowID == nil)
assert(minimizedCandidate.minimized and not hiddenCandidate.visible)
assert(remoteCandidate:screen() == minimizedRefill.second)
minimizedRefill.select(minimizedCandidate, "other")
minimizedRefill.runTimers()
assert(restored.slots[2].windowID == 6 and not minimizedCandidate.minimized)
assert(minimizedRefill.focused() == visibleMaster)

local freshLayout = fixture()
local freshWindow = freshLayout.add(70, freshLayout.first)
freshLayout.focus(freshWindow)
freshLayout.orchestrator:enableTwo()
assert(freshLayout.orchestrator:layoutSnapshot().first.active)
assert(freshLayout.orchestrator.layouts.first.wanted == 2)

local nativeFocus = fixture()
local tracked = nativeFocus.add(7, nativeFocus.first)
nativeFocus.focus(tracked)
nativeFocus.orchestrator:capture("focused", nativeFocus.gate:next())
local untracked = nativeFocus.add(8, nativeFocus.first)
local nativeFrame = untracked:frame()
nativeFocus.focus(untracked)
nativeFocus.emit("focused", untracked)
nativeFocus.runTimers()
local nativeLayout = nativeFocus.orchestrator.layouts.first
assert(nativeLayout.wanted == 1 and nativeLayout.slots[1].windowID == 7)
assert(nativeFocus.orchestrator:_slotForWindow(8) == nil)
assert(untracked:frame() == nativeFrame)
nativeFocus.orchestrator:enableTwo()
assert(nativeLayout.wanted == 2 and nativeLayout.slots[1].windowID == 8)
assert(nativeLayout.slots[2].windowID == 7 and nativeFocus.focused() == untracked)
assert(untracked:frame().w == 689 and tracked:frame().w == 296)

local singleNative = fixture()
local previous = singleNative.add(9, singleNative.first)
singleNative.focus(previous)
singleNative.orchestrator:capture("focused", singleNative.gate:next())
local clicked = singleNative.add(10, singleNative.first)
singleNative.focus(clicked)
singleNative.emit("focused", clicked)
singleNative.runTimers()
singleNative.orchestrator:keepOnly()
assert(singleNative.orchestrator.layouts.first.slots[1].windowID == 10)
assert(clicked:frame().w == 990 and singleNative.focused() == clicked)

local remote = session.add(4, session.second)
session.select(remote, "focused")
assert(layout.slots[1].windowID == 4 and remote:screen() == session.first)
assert(session.orchestrator.layouts.first.slots[2].windowID == 1)
assert(session.orchestrator.layouts.second == nil)
session.orchestrator:switchScreen(session.second)
local empty = session.orchestrator:layoutSnapshot().second
assert(empty.active and empty.focusedSlot == 1 and empty.slots[1].windowID == nil)
assert(session.orchestrator:activeScreen() == session.second)
session.select(left, "focused")
assert(session.orchestrator.layouts.second.slots[1].windowID == 1)
assert(left:screen() == session.second)

local closing = fixture()
local master = closing.add(11, closing.first)
local peer = closing.add(12, closing.first)
local replacement = closing.add(13, closing.first)
closing.rank[13] = 0
closing.focus(master)
closing.select(peer, "other")
local close = master.close
master.close = function() return true end -- A native save prompt keeps the window open.
closing.orchestrator:closeFocused()
closing.runTimers()
assert(closing.orchestrator.layouts.first.slots[1].windowID == master:id())
master.close = close
closing.orchestrator:closeFocused()
closing.runTimers()
assert(closing.orchestrator.layouts.first.slots[1].windowID == 13)
assert(closing.orchestrator.layouts.first.slots[2].windowID == 12)
assert(closing.focused() == replacement)

local vacant = fixture()
local current = vacant.add(21, vacant.first)
vacant.focus(current)
vacant.orchestrator:capture("focused", vacant.gate:next())
vacant.orchestrator:enableTwo()
local state = vacant.orchestrator.layouts.first
assert(state.wanted == 2 and state.slots[2].windowID == nil)
assert(current:frame().w == 990)
vacant.orchestrator:closeFocused()
vacant.runTimers()
assert(state.wanted == 2 and state.slots[1].windowID == nil
  and state.slots[2].windowID == nil)
assert(vacant.orchestrator:layoutSnapshot().first.active)

local exchange = fixture()
local localWindow = exchange.add(31, exchange.first)
local remoteWindow = exchange.add(32, exchange.second)
exchange.focus(localWindow)
exchange.orchestrator:capture("focused", exchange.gate:next())
exchange.orchestrator:switchScreen(exchange.second)
assert(exchange.orchestrator.layouts.second.slots[1].windowID == 32)
exchange.select(remoteWindow, "focused")
exchange.orchestrator:switchScreen(exchange.first)
exchange.select(remoteWindow, "focused")
assert(exchange.orchestrator.layouts.first.slots[1].windowID == 32)
assert(exchange.orchestrator.layouts.second.slots[1].windowID == nil)
assert(remoteWindow:screen() == exchange.first and localWindow:screen() == exchange.first)

local emptyScreen = fixture()
local original = emptyScreen.add(51, emptyScreen.first)
emptyScreen.focus(original)
emptyScreen.orchestrator:capture("focused", emptyScreen.gate:next())
emptyScreen.orchestrator:switchScreen(emptyScreen.second)
local destination = emptyScreen.orchestrator:layoutSnapshot().second
assert(destination.active and destination.slots[1].frame.w == 990)
assert(emptyScreen.focused() == original)
local selected = emptyScreen.add(52, emptyScreen.first)
emptyScreen.select(selected, "focused")
assert(selected:screen() == emptyScreen.second)
assert(emptyScreen.orchestrator.layouts.second.slots[1].windowID == 52)

-- Capture and focus navigation can run before any geometry has been requested.
local focusOnly = fixture()
local here = focusOnly.add(61, focusOnly.first)
local there = focusOnly.add(62, focusOnly.second)
local nativeHere, nativeThere = here:frame(), there:frame()
focusOnly.focus(here)
focusOnly.orchestrator:focusNext()
focusOnly.orchestrator:capture("focused", focusOnly.gate:next())
assert(focusOnly.effects() == 0)
focusOnly.orchestrator:switchScreen(focusOnly.second)
assert(focusOnly.focused() == there and there.focusCount == 1)
assert(here:frame() == nativeHere and there:frame() == nativeThere)

-- A native open, click or display change can update state, never another window.
local opened = fixture()
local initial = opened.add(41, opened.first)
opened.focus(initial)
opened.orchestrator:enableTwo()
local before = opened.effects()
local incoming = opened.add(42, opened.first)
opened.emit("created", incoming)
opened.focus(incoming)
opened.emit("focused", incoming)
opened.runTimers()
assert(opened.effects() == before and opened.focused() == incoming)
assert(opened.orchestrator.layouts.first.slots[2].windowID == nil)
opened.screensChanged()
opened.runTimers()
assert(opened.effects() == before and opened.focused() == incoming)

-- Losing a window externally preserves its peer's focus and split geometry.
for _, event in ipairs({"closed", "minimized", "hidden", "moved"}) do
  local native = fixture()
  local peer = native.add(1, native.first)
  local removed = native.add(2, native.first)
  native.add(3, native.first)
  native.focus(peer)
  native.select(removed, "other")
  native.focus(removed)
  native.emit("focused", removed)
  native.runTimers()
  local splitFrame = peer:frame()
  local effectCount = native.effects()
  if event == "closed" then
    removed:destroy()
    native.emit("destroyed", removed)
  elseif event == "moved" then
    removed.currentFrame = {x = 30, y = 40, w = 450, h = 350}
    native.emit("moved", removed)
  else
    removed.minimized = event == "minimized"
    removed.visible = false
    native.emit("notVisible", removed)
  end
  native.focus(peer)
  native.emit("focused", peer)
  native.runTimers()
  assert(native.effects() == effectCount and native.focused() == peer, event)
  native.orchestrator:focusNext()
  assert(native.orchestrator.layouts.first.slots[2].windowID == nil, event)
  assert(native.effects() == effectCount and peer:frame() == splitFrame, event)
end

-- A delayed native close belongs to a single close shortcut.
for _, nextAction in ipairs({"wait", "minimize", "new request", "switch display", "focus peer"}) do
  local pending = fixture()
  local master = pending.add(1, pending.first)
  local peer = pending.add(2, pending.first)
  local spare = pending.add(3, pending.first)
  pending.focus(master)
  pending.select(peer, "other")
  master.close = function() return true end
  pending.orchestrator:closeFocused()
  assert(pending.focused() == master and pending.orchestrator.layouts.first.slots[1].windowID == 1)
  if nextAction == "new request" then
    pending.orchestrator:capture("focused", pending.gate:next())
  elseif nextAction == "switch display" then
    pending.orchestrator:switchScreen(pending.second)
  elseif nextAction == "focus peer" then
    pending.orchestrator:focusNext()
  end
  if nextAction == "minimize" then
    master.minimized, master.visible = true, false
  else
    master:destroy()
  end
  local effectCount = pending.effects()
  pending.runTimers()
  if nextAction == "wait" then
    assert(pending.orchestrator.layouts.first.slots[1].windowID == 3)
    assert(pending.focused() == spare)
  else
    assert(pending.effects() == effectCount, nextAction)
  end
end

print("Hammerspoon slot layout tests passed")
