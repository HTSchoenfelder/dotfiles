local CommaSelection = {}
CommaSelection.__index = CommaSelection

function CommaSelection.new(chooserFactory)
  return setmetatable({
    chooserFactory = chooserFactory,
    session = nil,
  }, CommaSelection)
end

function CommaSelection:cancel()
  local session = self.session
  self.session = nil
  if not session then return end
  session.tap:stop()
  if session.chooser and session.chooser:isVisible() then session.chooser:hide() end
  if session.onCancel then session.onCancel() end
end

function CommaSelection:complete(session, choice)
  if self.session ~= session then return end
  self.session = nil
  session.tap:stop()
  if choice and session.onSelect then session.onSelect(choice.item) end
end

local function nextIndex(index, count, direction)
  return (index - 1 + direction) % count + 1
end

function CommaSelection:_show(session, items, currentID)
  if self.session ~= session then return end
  if not items or #items == 0 then self:cancel(); return end

  local choices = {}
  local focusedIndex = session.firstDirection > 0 and 0 or 1
  for index, item in ipairs(items) do
    choices[index] = {
      text = item.text,
      subText = item.subText,
      image = item.image,
      item = item,
    }
    if item.id == currentID then focusedIndex = index end
  end
  session.count = #items
  local row = nextIndex(focusedIndex, session.count, session.pendingDirection)
  if session.released then
    self:complete(session, choices[row])
    return
  end

  session.chooser = self.chooserFactory()
  session.chooser:show(choices, function(choice) self:complete(session, choice) end, session.screen)
  session.chooser:selectedRow(row)
end

local baseModifiers = {alt = "alt", rightalt = "alt", cmd = "cmd", rightcmd = "cmd",
  ctrl = "ctrl", rightctrl = "ctrl"}

function CommaSelection:_newSession(kind, direction, options)
  self:cancel()
  local session = {
    kind = kind,
    firstDirection = direction,
    pendingDirection = direction,
    onSelect = options.onSelect,
    onCancel = options.onCancel,
    screen = options.screen,
  }
  local types = hs.eventtap.event.types
  session.tap = hs.eventtap.new({types.keyDown, types.flagsChanged}, function(event)
    if self.session ~= session then return false end
    if event:getType() == types.keyDown then
      local key = event:getKeyCode()
      if key == hs.keycodes.map.escape then self:cancel(); return true end
      if key == hs.keycodes.map.up or key == hs.keycodes.map.down then
        self:cycle(kind, key == hs.keycodes.map.up and -1 or 1)
        return true
      end
    else
      local modifier = baseModifiers[hs.keycodes.map[event:getKeyCode()]]
      if modifier and not event:getFlags()[modifier] and not session.released then
        session.released = true
        if session.chooser then
          if session.chooser:selectedRow() > 0 then session.chooser:select() else self:cancel() end
        end
      end
    end
    return false
  end)
  self.session = session
  session.tap:start()
  options.load(function(items, currentID) self:_show(session, items, currentID) end)
  return session
end

function CommaSelection:cycle(kind, direction, options)
  local session = self.session
  if not session or session.kind ~= kind then
    self:_newSession(kind, direction, options)
    return
  end
  if session.released then return end
  if session.chooser then
    local row = session.chooser:selectedRow()
    if row < 1 then return end
    local nextRow = nextIndex(row, session.count, direction)
    session.chooser:selectedRow(nextRow)
    -- The native chooser clamps the row to the last search result.
    if nextRow > row and direction > 0 and session.chooser:selectedRow() == row then
      session.chooser:selectedRow(1)
    end
  else
    session.pendingDirection = session.pendingDirection + direction
  end
end

CommaSelection.nextIndex = nextIndex

return CommaSelection
