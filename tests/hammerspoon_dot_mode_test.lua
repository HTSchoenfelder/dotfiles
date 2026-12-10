-- Run from the repository root: lua tests/hammerspoon_dot_mode_test.lua
package.path = "home/.hammerspoon/?.lua;" .. package.path

local tap = {}
function tap:start() self.active = true end
function tap:stop() self.active = false end
local types = {keyDown = 1, keyUp = 2}
hs = {
  keycodes = {map = {}},
  hotkey = {bind = function(_, _, callback) return callback end},
  timer = {doAfter = function(_, callback) callback() end},
  eventtap = {
    event = {types = types, properties = {keyboardEventAutorepeat = 3}},
    new = function(_, callback) tap.handle = callback; return tap end,
  },
}
for code, key in ipairs({"q", "a", "z", "/", "v", "g", "j", "y", "e", "r", "t", "escape", ".", "x"}) do
  hs.keycodes.map[key] = code
end
local entered, toggled = 0, 0
local dot = require("modules.dot_mode").new({
  beforeEnter = function() entered = entered + 1 end,
  toggleRatio = function() toggled = toggled + 1 end,
  resetLayout = function() end,
  showNowPlaying = function() end,
})
function dot:_notice() self.notice = {delete = function() end} end
dot:start()

local function key(eventType, name, isRepeat)
  return tap.handle({
    getType = function() return eventType end,
    getKeyCode = function() return hs.keycodes.map[name] end,
    getProperty = function() return isRepeat and 1 or 0 end,
    getFlags = function() return {cmd = true, alt = true, ctrl = true} end,
  })
end
dot.binding()
assert(entered == 1 and tap.active)
assert(key(types.keyDown, ".", true) and not key(types.keyUp, "."))
assert(key(types.keyDown, "/") and key(types.keyDown, "/", true) and toggled == 0)
assert(key(types.keyUp, "/") and toggled == 1 and not tap.active)
for _, name in ipairs({"x", "escape"}) do
  dot.binding()
  assert(key(types.keyDown, name) and tap.active)
  assert(key(types.keyUp, name) and not tap.active and toggled == 1)
end

print("Hammerspoon Dot Mode tests passed")
