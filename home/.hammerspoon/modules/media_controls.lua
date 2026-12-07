local MediaControls = {}
MediaControls.__index = MediaControls

local actions = {
  {
    id = "play_pause",
    text = "Play/Pause",
    mediaKey = "PLAY",
  },
  {
    id = "spotify",
    text = "Spotify",
    open = true,
  },
  {
    id = "next",
    text = "Next",
    mediaKey = "NEXT",
  },
  {
    id = "previous",
    text = "Previous",
    mediaKey = "PREVIOUS",
  },
  {
    id = "now_playing",
    text = "Now Playing",
    notify = true,
  },
}

local function sendMediaKey(key)
  hs.eventtap.event.newSystemKeyEvent(key, true):post()
  hs.eventtap.event.newSystemKeyEvent(key, false):post()
end

function MediaControls.new(options)
  options = options or {}
  return setmetatable({
    commaSelection = assert(options.commaSelection, "Comma Selection is required"),
    gate = assert(options.gate, "Request gate is required"),
    openSpotify = assert(options.openSpotify, "Spotify opener is required"),
    spotifyBundleID = assert(options.spotifyBundleID, "Spotify bundle ID is required"),
    sendMediaKey = options.sendMediaKey or sendMediaKey,
  }, MediaControls)
end

function MediaControls:showNowPlaying()
  local app = hs.application.get(self.spotifyBundleID)
  if not app then return end
  local element = hs.axuielement.applicationElement(app)
  if not element then return end

  local title, artist
  element:elementSearch(function()
    if not title then return end
    hs.notify.new({title = title, informativeText = artist, withdrawAfter = 2}):send()
  end, function(candidate)
    if candidate.AXRole ~= "AXWebArea" then return false end
    local url = candidate.AXURL
    if not url or not url.url or not url.url:match("^https://open%.spotify%.com/") then return false end
    title, artist = (candidate.AXTitle or ""):match("^(.+) • (.+)$")
    return title ~= nil
  end, {count = 1, depth = 12})
end

function MediaControls:execute(action, filtered, mode)
  if not action then return end
  if action.open then self.openSpotify(mode, filtered); return end
  if action.notify then self:showNowPlaying(); return end
  if action.mediaKey then self.sendMediaKey(action.mediaKey) end
end

function MediaControls:cycle(direction, filtered, mode, screen)
  local session = self.commaSelection.session
  if session and session.kind == "media" then
    self.commaSelection:cycle("media", direction)
    return
  end
  local generation = self.gate:next()
  self.commaSelection:cycle("media", direction, {
    currentID = direction > 0 and actions[#actions].id or actions[1].id,
    screen = screen,
    load = function(done) done(actions) end,
    onSelect = function(action)
      hs.timer.doAfter(0, function()
        if self.gate:isCurrent(generation) then self:execute(action, filtered, mode) end
      end)
    end,
  })
end

MediaControls.actions = actions

return MediaControls
