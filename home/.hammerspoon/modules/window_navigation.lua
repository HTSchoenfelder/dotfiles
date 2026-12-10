local WindowRepository = require("modules.window_repository")

local WindowNavigation = {}
WindowNavigation.__index = WindowNavigation

local function icon(record)
  if type(record.bundleID) == "string" and record.bundleID ~= ""
      and hs and hs.image and hs.image.imageFromAppBundle then
    return hs.image.imageFromAppBundle(record.bundleID)
  end
end

local function windowChoice(record)
  local title = record.title ~= "" and record.title ~= record.appName and record.title or nil
  return {
    text = record.appName,
    subText = title,
    image = icon(record),
    kind = "window",
    id = record.id,
    record = record,
  }
end

function WindowNavigation.new(options)
  options.allScreens = options.allScreens or function() return hs.screen.allScreens() end
  return setmetatable(options, WindowNavigation)
end

function WindowNavigation:_choices(request, instancesOnly, excluded, callback)
  self.repository:listAll(function(records)
    local focused = self.repository:focusedRecord(records)
    if focused and (focused.screenID ~= request.screenKey or not WindowRepository.isSlotCandidate(focused)) then
      focused = nil
    end
    local choices = {}
    for _, record in ipairs(self.repository:orderedByHistory(records)) do
      if WindowRepository.isSlotCandidate(record) and record.id ~= excluded
          and (not instancesOnly or (focused and record.bundleID == focused.bundleID)) then
        choices[#choices + 1] = windowChoice(record)
      end
    end
    callback(choices, focused and focused.id)
  end)
end

function WindowNavigation:chooseAny(mode, instancesOnly)
  local generation = self.gate:next()
  local request = self.orchestrator:capture(mode, generation)
  if not request then return end
  self:_choices(request, instancesOnly, self.orchestrator:excluded(request), function(choices)
    if #choices == 0 or not self.gate:isCurrent(generation) then return end
    local chooser = self.chooserFactory()
    chooser:show(choices, function(selected)
      if selected and self.gate:isCurrent(generation) then
        self.orchestrator:activate(selected.record, request)
      end
    end, request.screen)
  end)
end

function WindowNavigation:cycle(direction, instancesOnly, mode)
  local comma = self.commaSelection
  if comma.session and comma.session.kind == "windows" then
    comma:cycle("windows", direction)
    return
  end
  local request = self.orchestrator:capture(mode, self.gate:next())
  if not request then return end
  comma:cycle("windows", direction, {
    screen = request.screen,
    load = function(done) self:_choices(request, instancesOnly, nil, done) end,
    onSelect = function(item) self.orchestrator:activate(item.record, request) end,
  })
end

function WindowNavigation:focusNext()
  self.gate:next()
  self.orchestrator:focusNext()
end

function WindowNavigation:rotatePositions()
  self.gate:next()
  self.orchestrator:rotatePositions()
end

function WindowNavigation:closeFocused()
  self.gate:next()
  self.orchestrator:closeFocused()
end

function WindowNavigation:_otherScreen(current)
  local screens = self.allScreens()
  if #screens < 2 or not current then return nil end
  table.sort(screens, function(first, second)
    local firstFrame, secondFrame = first:frame(), second:frame()
    if firstFrame.x ~= secondFrame.x then return firstFrame.x < secondFrame.x end
    return firstFrame.y < secondFrame.y
  end)
  local currentID = WindowRepository.screenIdentifier(current)
  local currentIndex = 1
  for index, screen in ipairs(screens) do
    if WindowRepository.screenIdentifier(screen) == currentID then currentIndex = index; break end
  end
  return screens[currentIndex % #screens + 1]
end

function WindowNavigation:makeFocusedSingle(screen)
  self.gate:next()
  self.orchestrator:keepOnly(screen)
end

function WindowNavigation:enableTwo(screen)
  self.gate:next()
  self.orchestrator:enableTwo(screen)
end

function WindowNavigation:toggleRatio()
  self.gate:next()
  self.orchestrator:toggleRatio()
end

function WindowNavigation:focusOtherDisplay()
  self.gate:next()
  local targetScreen = self:_otherScreen(self.orchestrator:activeScreen())
  if not targetScreen then return end
  self.orchestrator:switchScreen(targetScreen)
end

WindowNavigation.windowChoice = windowChoice

return WindowNavigation
