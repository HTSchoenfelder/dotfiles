local MediaControls = {}
MediaControls.__index = MediaControls

local actions = {
  {
    id = "play_pause",
    text = "Play/Pause",
    buttons = {Play = true, Pause = true, Wiedergabe = true},
  },
  {
    id = "spotify",
    text = "Spotify",
    open = true,
  },
  {
    id = "next",
    text = "Next",
    buttons = {Next = true, Weiter = true},
  },
  {
    id = "previous",
    text = "Previous",
    buttons = {Previous = true, ["Zurück"] = true},
  },
  {
    id = "now_playing",
    text = "Now Playing",
    notify = true,
  },
}

function MediaControls.new(options)
  options = options or {}
  return setmetatable({
    commaSelection = assert(options.commaSelection, "Comma Selection is required"),
    gate = assert(options.gate, "Request gate is required"),
    openSpotify = assert(options.openSpotify, "Spotify opener is required"),
    spotifyBundleID = assert(options.spotifyBundleID, "Spotify bundle ID is required"),
  }, MediaControls)
end

function MediaControls:_spotifyElement()
  local app = hs.application.get(self.spotifyBundleID)
  return app and hs.axuielement.applicationElement(app)
end

function MediaControls:showNowPlaying()
  local element = self:_spotifyElement()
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
  local element = self:_spotifyElement()
  if not element then return end
  element:elementSearch(function(_, groups)
    if not groups[1] then return end
    for _, button in ipairs(groups[1].AXChildren or {}) do
      if button.AXRole == "AXButton" and action.buttons[button.AXTitle] and button.AXEnabled then
        button:performAction("AXPress")
        return
      end
    end
  end, function(element)
    return element.AXRole == "AXGroup" and
      (element.AXDescription == "Player controls" or element.AXDescription == "Player-Steuerung")
  end, {count = 1, depth = 24})
end

function MediaControls:cycle(direction, filtered, mode, screen)
  local session = self.commaSelection.session
  if session and session.kind == "media" then
    self.commaSelection:cycle("media", direction)
    return
  end
  local generation = self.gate:next()
  self.commaSelection:cycle("media", direction, {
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
