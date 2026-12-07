-- Run from the repository root: lua tests/hammerspoon_shortcut_catalog_test.lua
package.path = "home/.hammerspoon/?.lua;" .. package.path

local catalog = require("shortcut_catalog")

catalog.add("Media", "Media", "Media action")
local runs = 0
catalog.add("Windows", "Window", "Window action", function() runs = runs + 1 end, true)
catalog.add("Applications", "Application", "Application action")

local items = catalog.items()
assert(#items == 3)
assert(items[1].shortcut == "Application")
assert(items[2].shortcut == "Window")
assert(items[3].shortcut == "Media")

local choices, selectChoice, pending
catalog.chooserFactory = function()
  return {
    show = function(_, shown, callback)
      choices, selectChoice = shown, callback
    end,
  }
end
hs = {timer = {doAfter = function(_, callback) pending = callback end}}
catalog.show()
assert(choices[2].text == "Window action" and choices[2].subText == "Window")
selectChoice(choices[2])
assert(runs == 0 and type(pending) == "function")
pending()
assert(runs == 1)
pending = nil
catalog.show()
selectChoice(nil)
assert(pending == nil and runs == 1)

local bindings = {}
hs.hotkey = {bind = function(modifiers, key, action)
  assert(table.concat(modifiers, "+") == "alt+ctrl+cmd+shift")
  bindings[key] = action
  return {key = key}
end}
catalog.start({"alt", "ctrl", "cmd"}, catalog.chooserFactory, {
  {description = "Unbound action", action = function() runs = runs + 10 end},
})
assert(bindings.p == catalog.show and bindings.r == catalog.showCommands)
bindings.p()
assert(#choices == 6 and choices[6].text == "Unbound action" and choices[6].subText == nil)
bindings.r()
assert(#choices == 2 and choices[1].subText == "Window" and choices[2].text == "Unbound action")
selectChoice(choices[2])
pending()
assert(runs == 11)

print("Hammerspoon shortcut catalog tests passed")
