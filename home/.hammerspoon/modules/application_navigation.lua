local WindowRepository = require("modules.window_repository")
local ApplicationNavigation = {}
ApplicationNavigation.__index = ApplicationNavigation

local function icon(record)
  if type(record.bundleID) == "string" and record.bundleID ~= ""
      and hs and hs.image and hs.image.imageFromAppBundle then
    return hs.image.imageFromAppBundle(record.bundleID)
  end
end

local function choice(record)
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

function ApplicationNavigation.new(options)
  return setmetatable({
    repository = options.repository,
    orchestrator = options.orchestrator,
    chooserFactory = options.chooserFactory,
    gate = options.gate,
    timeout = options.launchTimeoutSeconds or 15,
    pollInterval = options.launchPollIntervalSeconds or 0.1,
    launchTasks = {},
    pendingLaunches = {},
  }, ApplicationNavigation)
end

function ApplicationNavigation:_list(application, request, chooseInstance, callback)
  self.repository:listForBundle(application.bundleID, function(windows)
    if application.matchesTitle then
      local matches = {}
      for _, window in ipairs(windows) do
        if application.matchesTitle(window.title, chooseInstance or request.mode == "other") then
          matches[#matches + 1] = window
        end
      end
      windows = matches
    end
    callback(windows)
  end)
end

function ApplicationNavigation:_showOrChoose(windows, request, chooseInstance)
  if not request or not self.gate:isCurrent(request.generation) then return end
  local excluded = self.orchestrator:excluded(request)
  local candidates = {}
  for _, window in ipairs(windows) do
    if window.id ~= excluded and WindowRepository.isSlotCandidate(window) then
      candidates[#candidates + 1] = window
    end
  end
  windows = candidates
  if #windows == 0 then return end
  if chooseInstance then
    local choices = {}
    for _, window in ipairs(windows) do choices[#choices + 1] = choice(window) end
    local chooser = self.chooserFactory()
    chooser:show(choices, function(selected)
      if selected and self.gate:isCurrent(request.generation) then
        self.orchestrator:activate(selected.record, request)
      end
    end, request.screen)
    return
  end
  self.orchestrator:activate(windows[1], request)
end

function ApplicationNavigation:_launch(application, running, generation, callback)
  if running and application.newWindowShortcut and not application.launchArguments then
    hs.eventtap.keyStroke(
      application.newWindowShortcut.modifiers,
      application.newWindowShortcut.key,
      0,
      running
    )
    callback(true)
    return
  end

  local arguments = application.launchArguments or {"-g", "-b", application.bundleID}
  local task
  task = hs.task.new("/usr/bin/open", function(exitCode)
    self.launchTasks[generation] = nil
    callback(exitCode == 0)
  end, arguments)
  self.launchTasks[generation] = task
  if not task:start() then
    self.launchTasks[generation] = nil
    callback(false)
  end
end

function ApplicationNavigation:_finishLaunch(application)
  self.pendingLaunches[application] = nil
  for pending in pairs(self.pendingLaunches) do
    if pending.bundleID == application.bundleID then return end
  end
  self.orchestrator:expectBundle(application.bundleID, false)
end

function ApplicationNavigation:_waitForWindow(application, launch)
  local deadline = hs.timer.secondsSinceEpoch() + self.timeout
  local function poll()
    local request = launch.request
    local chooseInstance = launch.chooseInstance
    self:_list(application, request, chooseInstance, function(windows)
      if #windows > 0 then
        self:_finishLaunch(application)
        self:_showOrChoose(windows, request, chooseInstance)
        return
      end
      if hs.timer.secondsSinceEpoch() >= deadline then
        self:_finishLaunch(application)
        if self.gate:isCurrent(request.generation) then
          hs.notify.new({
            title = "Hammerspoon",
            informativeText = "No window opened for " .. application.name,
          }):send()
        end
        return
      end
      hs.timer.doAfter(self.pollInterval, poll)
    end)
  end
  poll()
end

function ApplicationNavigation:activate(application, mode, chooseInstance, request)
  local generation
  if request then
    generation = request.generation
    if not self.gate:isCurrent(generation) then return end
  else
    generation = self.gate:next()
    request = self.orchestrator:capture(mode, generation)
  end
  if not request then return end
  self:_list(application, request, chooseInstance, function(windows)
    if not self.gate:isCurrent(generation) then return end
    if #windows > 0 then
      self:_showOrChoose(windows, request, chooseInstance)
      return
    end

    local pending = self.pendingLaunches[application]
    if pending then
      pending.request, pending.chooseInstance = request, chooseInstance
      return
    end
    local launch = {request = request, chooseInstance = chooseInstance}
    self.pendingLaunches[application] = launch
    local running = hs.application.get(application.bundleID)
    self.orchestrator:expectBundle(application.bundleID, true)
    self:_launch(application, running, generation, function(launched)
      if not launched then
        self:_finishLaunch(application)
        if self.gate:isCurrent(launch.request.generation) then
          hs.notify.new({
            title = "Hammerspoon",
            informativeText = "Could not launch " .. application.name,
          }):send()
        end
        return
      end
      self:_waitForWindow(application, launch)
    end)
  end)
end

return ApplicationNavigation
