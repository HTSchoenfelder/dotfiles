local Store = require("modules.clipboard_store")
local ClipboardHistory = {}
ClipboardHistory.__index = ClipboardHistory

local function oneLine(value)
  value = value:gsub("[%c]+", " "):gsub("^%s+", ""):gsub("%s+$", "")
  local length = utf8.len(value)
  if length and length > 160 then
    return value:sub(1, utf8.offset(value, 158) - 1) .. "..."
  end
  return value
end

function ClipboardHistory.new(options)
  options = options or {}
  local runtime = options.runtime or {}
  return setmetatable({
    chooserFactory = assert(options.chooserFactory),
    excludedBundleIDs = options.excludedBundleIDs or {},
    maxEntries = options.maxEntries or 100,
    directory = options.directory,
    store = options.store,
    frontmostApplication = runtime.frontmostApplication or hs.application.frontmostApplication,
    focusedWindow = runtime.focusedWindow or hs.window.focusedWindow,
    keyStroke = runtime.keyStroke or hs.eventtap.keyStroke,
    readAllData = runtime.readAllData or hs.pasteboard.readAllData,
    readImage = runtime.readImage or hs.pasteboard.readImage,
    readString = runtime.readString or hs.pasteboard.readString,
    writeAllData = runtime.writeAllData or hs.pasteboard.writeAllData,
    watcherNew = runtime.watcherNew or hs.pasteboard.watcher.new,
    doAfter = runtime.doAfter or hs.timer.doAfter,
  }, ClipboardHistory)
end

function ClipboardHistory:_capture()
  local application = self.frontmostApplication()
  local bundleID = application and application:bundleID()
  if bundleID and self.excludedBundleIDs[bundleID] then return end

  local data = self.readAllData()
  if not data or not next(data) then return end
  if data["org.nspasteboard.ConcealedType"] or data["org.nspasteboard.TransientType"]
      or self.excludedBundleIDs[data["org.nspasteboard.source"]] then return end
  local text = self.readString()
  local image = not text and self.readImage() or nil
  local label = text and oneLine(text) or (image and "Image" or "Clipboard item")
  if label == "" then label = "Empty text" end

  self.store:put(data, label, image)
end

function ClipboardHistory:open()
  if not self.store then return end
  local choices = self.store:choices()
  if #choices == 0 then return end
  local origin = self.focusedWindow()
  local chooser = self.chooserFactory()
  chooser:show(choices, function(selected)
    if not selected then return end
    local data = self.store:read(selected.id)
    if data and self.writeAllData(data) then
      if origin then origin:focus() end
      self.doAfter(0.08, function() self.keyStroke({"cmd"}, "v", 0) end)
    end
  end, origin and origin:screen())
end

function ClipboardHistory:start()
  if not self.store then
    local ok, store = pcall(Store.open, self.directory, self.maxEntries)
    if not ok then
      hs.printf("Could not open clipboard history: %s", store)
      return self
    end
    self.store = store
  end
  -- The owner of a pasteboard item copied before startup is unknown.
  self.watcher = self.watcherNew(function() self:_capture() end)
  return self
end

return ClipboardHistory
