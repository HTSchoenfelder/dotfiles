local LayoutObserver = {}
LayoutObserver.__index = LayoutObserver

function LayoutObserver.new(callbacks, options, runtime)
  options = options or {}
  runtime = runtime or {}
  return setmetatable({
    callbacks = callbacks,
    delay = options.validationDelaySeconds or 0.08,
    focusGeneration = 0,
    after = runtime.after or function(delay, callback) hs.timer.doAfter(delay, callback) end,
    filterNew = runtime.filterNew or function()
      return hs.window.filter.new()
        :rejectApp("Hammerspoon")
        :rejectApp("Control Center")
        :rejectApp("Notification Center")
        :rejectApp("Spotlight")
    end,
    events = runtime.events or {focused = hs.window.filter.windowFocused},
    screenWatcherNew = runtime.screenWatcherNew or function(callback)
      return hs.screen.watcher.new(callback)
    end,
  }, LayoutObserver)
end

function LayoutObserver:start()
  if self.filter then return self end
  self.filter = self.filterNew()
  self.filter:subscribe(self.events.focused, function()
    self.focusGeneration = self.focusGeneration + 1
    local generation = self.focusGeneration
    self.after(self.delay, function()
      if generation == self.focusGeneration then self.callbacks.onFocus() end
    end)
  end)
  self.screenWatcher = self.screenWatcherNew(self.callbacks.onScreensChanged):start()
  return self
end

function LayoutObserver:stop()
  self.focusGeneration = self.focusGeneration + 1
  if self.filter then self.filter:unsubscribeAll(); self.filter = nil end
  if self.screenWatcher then self.screenWatcher:stop(); self.screenWatcher = nil end
end

return LayoutObserver
