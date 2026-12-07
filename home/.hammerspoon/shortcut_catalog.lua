-- Keep chooser actions beside their shortcut descriptions.
local catalog = {
  entries = {},
  sectionOrder = {
    Applications = 1,
    Windows = 2,
    Navigation = 3,
    Launchers = 4,
    ["Dot mode"] = 5,
    Media = 6,
  },
}

function catalog.add(section, shortcut, description, action, command)
  catalog.entries[#catalog.entries + 1] = {
    section = section,
    shortcut = shortcut,
    description = description,
    action = action,
    command = command or shortcut == nil,
    order = #catalog.entries + 1,
  }
end

function catalog.items()
  local entries = {}
  for index, entry in ipairs(catalog.entries) do
    entries[index] = entry
  end
  table.sort(entries, function(first, second)
    local firstSection = catalog.sectionOrder[first.section] or math.huge
    local secondSection = catalog.sectionOrder[second.section] or math.huge
    if firstSection == secondSection then
      return first.order < second.order
    end
    return firstSection < secondSection
  end)
  return entries
end

local function show(commandsOnly)
  if not catalog.chooser then
    catalog.chooser = catalog.chooserFactory()
  end

  local choices = {}
  for _, entry in ipairs(catalog.items()) do
    if not commandsOnly or entry.command then
      choices[#choices + 1] = {
        text = entry.description,
        subText = entry.shortcut,
        action = entry.action,
      }
    end
  end
  catalog.chooser:show(choices, function(selected)
    if selected and selected.action then
      hs.timer.doAfter(0, selected.action)
    end
  end)
end

function catalog.show() show(false) end
function catalog.showCommands() show(true) end

function catalog.start(modifiers, chooserFactory, commands)
  catalog.chooserFactory = chooserFactory
  for _, command in ipairs(commands) do
    catalog.add("Commands", nil, command.description, command.action)
  end
  catalog.add("Launchers", "MainMod + Shift + P", "Show command palette", catalog.show)
  catalog.add("Launchers", "MainMod + Shift + R", "Run configured command", catalog.showCommands)
  local shiftedModifiers = {}
  for _, modifier in ipairs(modifiers) do
    shiftedModifiers[#shiftedModifiers + 1] = modifier
  end
  shiftedModifiers[#shiftedModifiers + 1] = "shift"
  catalog.binding = hs.hotkey.bind(shiftedModifiers, "p", catalog.show)
  catalog.commandBinding = hs.hotkey.bind(shiftedModifiers, "r", catalog.showCommands)
end

return catalog
