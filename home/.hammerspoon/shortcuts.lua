local config = require("config")
local applications = require("apps")
local ClipboardHistory = require("modules.clipboard_history")
local DotMode = require("modules.dot_mode")
local MediaControls = require("modules.media_controls")
local ProjectOverlays = require("modules.project_overlays")
local Rodecaster = require("modules.rodecaster")
local TextLauncher = require("modules.text_launcher")
local catalog = require("shortcut_catalog")

local shortcuts = {}

function shortcuts.start(services)
  local clipboardHistory = ClipboardHistory.new({
    chooserFactory = services.chooserFactory,
    directory = os.getenv("HOME") .. "/Library/Application Support/Hammerspoon",
    excludedBundleIDs = config.clipboardHistory.excludedBundleIDs,
    maxEntries = config.clipboardHistory.maxEntries,
  }):start()
  shortcuts.clipboardHistoryBinding = hs.hotkey.bind(config.hyper, "v", function()
    clipboardHistory:open()
  end)
  shortcuts.clipboardHistory = clipboardHistory
  catalog.add("Launchers", "MainMod + V", "Paste from clipboard history",
    function() clipboardHistory:open() end)

  local rodecaster = Rodecaster.new(config.rodecaster):start()
  shortcuts.rodecasterBinding = hs.hotkey.bind(config.hyper, "\\", function()
    rodecaster:toggleMute()
  end)
  shortcuts.rodecaster = rodecaster
  catalog.add("Media", "MainMod + \\", "Toggle RØDECaster mute",
    function() rodecaster:toggleMute() end)

  local spotify
  for _, application in ipairs(applications) do
    if application.id == "spotify" then spotify = application; break end
  end
  assert(spotify, "Spotify application must be configured")
  local mediaControls = MediaControls.new({
    commaSelection = services.commaSelection,
    gate = services.gate,
    openSpotify = function(mode, filtered) services.applications:activate(spotify, mode, filtered) end,
    spotifyBundleID = spotify.bundleID,
  })
  services.bindApplicationCycle("y", "Media", "Cycle Spotify and player actions", function(direction, filtered, mode)
    mediaControls:cycle(direction, filtered, mode, services.orchestrator:activeScreen())
  end)
  shortcuts.mediaControls = mediaControls

  local overlays = ProjectOverlays.new(os.getenv("HOME") .. "/.local/bin/kitty-desktop")
  local textLauncher = TextLauncher.new(services.chooserFactory)
  shortcuts.dotMode = DotMode.new({
    modifiers = config.hyper,
    beforeEnter = function() services.gate:next() end,
    overlays = overlays,
    textLauncher = textLauncher,
    resetLayout = function() services.orchestrator:resetFocused() end,
    toggleRatio = function() services.orchestrator:toggleRatio() end,
    showNowPlaying = function() mediaControls:showNowPlaying() end,
    activeScreen = function() return services.orchestrator:activeScreen() end,
    screenshotDirectory = config.paths.screenshots,
    emojiPath = config.paths.repository .. "/home/.config/hypr/launcher-data/emoji.txt",
    snippetPath = config.paths.repository .. "/home/.config/hypr/launcher-data/snippets.txt",
  })
  shortcuts.dotMode:start()
end

return shortcuts
