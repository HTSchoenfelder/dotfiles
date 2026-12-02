local catalog = require("shortcut_catalog")
local textData = require("modules.text_data")

local DotMode = {}
DotMode.__index = DotMode

function DotMode.new(options)
  options.tasks = {}
  return setmetatable(options, DotMode)
end

function DotMode:_capture(...)
  local directory = self.screenshotDirectory
  if not hs.fs.attributes(directory) then hs.fs.mkdir(directory) end
  local stem = directory .. os.date("/%Y-%m-%d-%H%M%S")
  local path = stem .. "_screenshot.png"
  local suffix = 2
  while self.tasks[path] or hs.fs.attributes(path) do
    path = stem .. "-" .. suffix .. "_screenshot.png"
    suffix = suffix + 1
  end

  local arguments = {"-x", "-t", "png", ...}
  arguments[#arguments + 1] = path
  local task = hs.task.new("/usr/sbin/screencapture", function(exitCode, _, stderr)
    self.tasks[path] = nil
    if exitCode ~= 0 then
      if stderr ~= "" then
        hs.notify.new({title = "Screenshot failed", informativeText = stderr}):send()
      end
      return
    end
    if not hs.fs.attributes(path) then return end -- The region selection was cancelled.

    local image = hs.image.imageFromPath(path)
    local copied = image and hs.pasteboard.writeObjects(image)
    hs.notify.new({
      title = "Screenshot saved",
      informativeText = copied and (path .. "\nCopied to the clipboard.") or path,
      contentImage = image,
    }):send()
  end, arguments)
  self.tasks[path] = task
  if not task:start() then self.tasks[path] = nil end
end

function DotMode:_notice()
  local frame = self.activeScreen():frame()
  local width, height = 120, 32
  self.notice = hs.canvas.new({
    x = frame.x + frame.w - width - 16,
    y = frame.y + 16,
    w = width,
    h = height,
  })
  self.notice:appendElements({
    type = "rectangle",
    action = "fill",
    fillColor = {white = 0.12, alpha = 0.92},
    roundedRectRadii = {xRadius = 7, yRadius = 7},
  }, {
    type = "text",
    text = "dot mode",
    textColor = {white = 0.92, alpha = 1},
    textSize = 15,
    textAlignment = "center",
    frame = {x = "0%", y = "12%", w = "100%", h = "80%"},
  })
  self.notice:level(hs.canvas.windowLevels.status)
  self.notice:behaviorAsLabels({"canJoinAllSpaces", "stationary", "ignoresCycle"})
  self.notice:show()
end

function DotMode:exit()
  if self.keyTap then self.keyTap:stop() end
  if self.notice then self.notice:delete(); self.notice = nil end
  if self.modal then self.modal:exit() end
end

function DotMode:enter()
  if self.notice then return end
  self:_notice()
  self.modal:enter()
  self.keyTap:start()
end

function DotMode:_action(callback)
  return function()
    self:exit()
    hs.timer.doAfter(0, callback)
  end
end

function DotMode:_captureRegion()
  self:_capture("-i", "-s")
end

function DotMode:_captureRectangle(frame)
  local rectangle = string.format("%.0f,%.0f,%.0f,%.0f", frame.x, frame.y, frame.w, frame.h)
  self:_capture("-R", rectangle)
end

function DotMode:_captureWindow()
  local window = hs.window.focusedWindow()
  if window and window:screen() == self.activeScreen() then self:_captureRectangle(window:frame()) end
end

function DotMode:_captureScreen()
  self:_captureRectangle(self.activeScreen():fullFrame())
end

function DotMode:_bind(modifiers, key, callback, description)
  local action = self:_action(callback)
  self.modal:bind(modifiers, key, nil, action)
  local prefix = "MainMod + . → "
  local label = (#modifiers > 0 and "Shift + " or "") .. key:upper()
  catalog.add("Dot mode", prefix .. label, description, action)
end

function DotMode:start()
  self.modal = hs.hotkey.modal.new()
  self.binding = hs.hotkey.bind(self.modifiers, ".", function() self:enter() end)
  catalog.add("Dot mode", "MainMod + .", "Enter dot mode",
    function() self:enter() end)

  self:_bind({}, "q", function() self:_captureRegion() end, "Capture region")
  self:_bind({}, "a", function() self:_captureWindow() end, "Capture active window")
  self:_bind({}, "z", function() self:_captureScreen() end, "Capture active screen")
  self:_bind({}, "m", function() self.toggleRatio() end, "Toggle display split between 70:30 and 50:50")
  self:_bind({}, "v", function() self.overlays:toggle("editor") end, "Toggle project Neovim")
  self:_bind({}, "g", function() self.overlays:toggle("git") end, "Toggle project Lazygit")
  self:_bind({}, "j", function() self.overlays:toggle("terminal") end, "Toggle project terminal")
  self:_bind({}, "w", function() self.overlays:hideAll() end, "Hide all project overlays")
  self:_bind({}, "y", self.showNowPlaying, "Show Spotify's current track")
  self:_bind({}, "e", function()
    self.textLauncher:open(self.emojiPath, textData.emoji)
  end, "Insert emoji")
  self:_bind({}, "r", self.resetLayout, "Reset window layout")
  self:_bind({}, "t", function()
    self.textLauncher:open(self.snippetPath, textData.snippet)
  end, "Insert snippet")
  self.modal:bind({}, "escape", nil, function() self:exit() end)
  catalog.add("Dot mode", "MainMod + . → Escape", "Leave dot mode",
    function() self:exit() end)

  local recognized = {}
  for _, key in ipairs({"q", "a", "z", "m", "v", "g", "j", "w", "y", "e", "r", "t", "escape"}) do
    recognized[hs.keycodes.map[key]] = true
  end
  self.keyTap = hs.eventtap.new({hs.eventtap.event.types.keyDown}, function(event)
    if not recognized[event:getKeyCode()] then self:exit() end
    return false
  end)
end

return DotMode
