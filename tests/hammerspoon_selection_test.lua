-- Run from the repository root: lua tests/hammerspoon_selection_test.lua
package.path = "home/.hammerspoon/?.lua;home/.hammerspoon/?/init.lua;" .. package.path

local taps = {}
hs = {
  keycodes = {map = {[55] = "cmd", [56] = "shift", escape = 53, down = 125, up = 126}},
  eventtap = {
    event = {types = {flagsChanged = 1, keyDown = 2}},
    new = function(_, callback)
      local tap = {callback = callback}
      function tap:start() self.running = true end
      function tap:stop() self.running = false end
      taps[#taps + 1] = tap
      return tap
    end,
  },
  timer = {doAfter = function(_, callback) callback() end},
}

local chooser
local function chooserFactory()
  chooser = {visible = false}
  function chooser:show(choices, callback) self.choices = choices; self.callback = callback; self.visible = true end
  function chooser:isVisible() return self.visible end
  function chooser:hide() self.visible = false end
  function chooser:selectedRow(row)
    if row then self.row = math.min(row, self.visibleCount or #self.choices) end
    return self.row
  end
  function chooser:select() self.callback(self.choices[self.row]) end
  return chooser
end

local CommaSelection = require("modules.comma_selection")
local MediaControls = require("modules.media_controls")
local RequestGate = require("modules.request_gate")
local comma = CommaSelection.new(chooserFactory)
local function event(eventType, key, flags)
  return taps[#taps].callback({
    getType = function() return eventType end,
    getKeyCode = function() return key end,
    getFlags = function() return flags end,
  })
end
local function releaseMainMod()
  event(hs.eventtap.event.types.flagsChanged, 55, {ctrl = true, alt = true})
end

local selected
comma:cycle("windows", 1, {
  load = function(done) done({{id = 1, text = "One"}, {id = 2, text = "Two"}}, 1) end,
  onSelect = function(item) selected = item.id end,
})
assert(chooser.row == 2)
releaseMainMod()
assert(selected == 2 and comma.session == nil)

selected = nil
comma:cycle("windows", -1, {
  load = function(done) done({{id = 1, text = "One"}, {id = 2, text = "Two"}}, 1) end,
  onSelect = function(item) selected = item.id end,
})
assert(chooser.row == 2)
chooser.callback(nil)
assert(selected == nil and comma.session == nil)

local pending
comma:cycle("workspaces", 1, {
  load = function(done) pending = done end,
  onSelect = function(item) selected = item.id end,
})
comma:cycle("workspaces", 1, {})
pending({{id = "1", text = "One"}, {id = "2", text = "Two"}})
assert(chooser.row == 2)

comma:cancel()
local rows = {{id = 1, text = "One"}, {id = 2, text = "Two"}, {id = 3, text = "Three"}}
local function openWindows(direction)
  comma:cycle("windows", direction, {
    load = function(done) done(rows) end,
    onSelect = function(item) selected = item.id end,
  })
end
openWindows(-1)
assert(chooser.row == 3, "backwards without a focused row starts at the end")
event(1, 56, {ctrl = true, alt = true, cmd = true})
assert(comma.session, "releasing Shift keeps the chooser open")
event(2, 126)
assert(chooser.row == 2)
chooser.visibleCount = 2
event(2, 125)
assert(chooser.row == 1, "arrows wrap within the filtered results")
releaseMainMod()
assert(selected == 1, "modifier release accepts the visible native selection")

selected = nil
openWindows(1)
local cancelledCallback = chooser.callback
assert(event(2, 53) and not comma.session and not chooser.visible)
releaseMainMod()
assert(selected == nil)
openWindows(-1)
cancelledCallback(nil)
assert(comma.session, "a late close callback cannot cancel a newer chooser")
releaseMainMod()
assert(selected == 3)
selected = nil
comma:cycle("windows", 1, {load = function(done) pending = done end,
  onSelect = function(item) selected = item.id end})
releaseMainMod()
pending(rows)
assert(selected == 1 and not comma.session, "a fast release accepts once the list arrives")

local mediaActions = {}
local spotifySelection
local mediaGate = RequestGate.new()
local media = MediaControls.new({
  commaSelection = comma,
  gate = mediaGate,
  spotifyBundleID = "test.spotify",
  openSpotify = function(mode, filtered)
    spotifySelection = {mode = mode, filtered = filtered}
    mediaActions[#mediaActions + 1] = "spotify"
  end,
})
local webArea = {
  AXRole = "AXWebArea",
  AXURL = {url = "https://open.spotify.com/playlist/test"},
  AXTitle = "Track • Artist",
}
local spotifyApp = {}
hs.application = {get = function(bundleID)
  assert(bundleID == "test.spotify")
  return spotifyApp
end}
local controls = {AXRole = "AXGroup", AXDescription = "Player controls", AXChildren = {}}
for _, title in ipairs({"Play", "Next", "Previous"}) do
  controls.AXChildren[#controls.AXChildren + 1] = {
    AXRole = "AXButton", AXTitle = title, AXEnabled = true,
    performAction = function(_, action)
      assert(action == "AXPress")
      mediaActions[#mediaActions + 1] = title
    end,
  }
end
hs.axuielement = {applicationElement = function(app)
  assert(app == spotifyApp)
  return {elementSearch = function(_, callback, matches)
    assert(not matches({AXRole = "AXGroup", AXDescription = "Navigation"}))
    if matches(controls) then callback("completed", {controls})
    else assert(matches(webArea)); callback("completed", {webArea}) end
  end}
end}
hs.notify = {new = function(options)
  assert(options.title == "Track" and options.informativeText == "Artist"
    and options.withdrawAfter == 2)
  return {send = function() mediaActions[#mediaActions + 1] = "now_playing" end}
end}

media:cycle(1)
assert(chooser.row == 1 and chooser.choices[1].text == "Play/Pause")
releaseMainMod()
assert(mediaActions[1] == "Play")

media:cycle(1, true, "other")
media:cycle(1, false, "focused")
assert(chooser.row == 2 and chooser.choices[2].text == "Spotify")
releaseMainMod()
assert(mediaActions[2] == "spotify")
assert(spotifySelection.mode == "other" and spotifySelection.filtered)

media:cycle(1)
media:cycle(1)
media:cycle(1)
assert(chooser.row == 3 and chooser.choices[3].text == "Next")
releaseMainMod()
assert(mediaActions[3] == "Next")

media:cycle(-1)
media:cycle(-1)
assert(chooser.row == 4 and chooser.choices[4].text == "Previous")
releaseMainMod()
assert(mediaActions[4] == "Previous")

media:cycle(-1)
assert(chooser.row == 5 and chooser.choices[5].text == "Now Playing")
releaseMainMod()
assert(mediaActions[5] == "now_playing")

media:cycle(1)
chooser.callback(nil)
assert(#mediaActions == 5, "cancel must not run a media action")
media:cycle(1, true, "other")
media:cycle(1, false, "focused")
mediaGate:next()
releaseMainMod()
assert(#mediaActions == 5, "a newer navigation request supersedes a pending Spotify choice")

controls.AXDescription = "Player-Steuerung"
controls.AXChildren[2].AXTitle = "Weiter"
media:execute(MediaControls.actions[3])
assert(#mediaActions == 6 and mediaActions[6] == "Next")
controls.AXChildren[2].AXEnabled = false
media:execute(MediaControls.actions[3])
assert(#mediaActions == 6)
spotifyApp = nil
media:execute(MediaControls.actions[1])
assert(#mediaActions == 6, "with Spotify closed, other players stay untouched")

print("Hammerspoon selection tests passed")
