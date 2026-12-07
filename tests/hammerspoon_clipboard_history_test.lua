-- Run from the repository root: lua tests/hammerspoon_clipboard_history_test.lua
package.path = "home/.hammerspoon/?.lua;home/.hammerspoon/?/init.lua;" .. package.path

local current = { ["public.utf8-plain-text"] = "first" }
local text = "first"
local frontmost = {bundleID = function() return "com.example.Editor" end}
local watcherCallback
local choices
local selectedCallback
local pasted
local written
local origin = {focus = function() end, screen = function() return "screen" end}
local captured = {}
local store = {}
function store:put(data, label) captured[#captured + 1] = {data = data, label = label} end
function store:choices() return {{id = 2, text = captured[2].label}, {id = 1, text = captured[1].label}} end
function store:read(id) return captured[id] and captured[id].data end

local ClipboardHistory = require("modules.clipboard_history")
local history = ClipboardHistory.new({
  chooserFactory = function()
    return {show = function(_, items, callback, screen)
      choices, selectedCallback = items, callback
      assert(screen == "screen")
    end}
  end,
  store = store,
  excludedBundleIDs = { ["org.keepassxc.keepassxc"] = true },
  runtime = {
    frontmostApplication = function() return frontmost end,
    focusedWindow = function() return origin end,
    keyStroke = function(modifiers, key) pasted = modifiers[1] .. "+" .. key end,
    readAllData = function() return current end,
    readImage = function() return nil end,
    readString = function() return text end,
    writeAllData = function(data) written = data; return true end,
    watcherNew = function(callback) watcherCallback = callback; return {} end,
    doAfter = function(_, callback) callback() end,
  },
}):start()

assert(#captured == 0, "startup must not archive an existing pasteboard of unknown origin")
watcherCallback()
current, text = {["public.utf8-plain-text"] = "second"}, "second"
watcherCallback()
assert(#captured == 2 and captured[1].label == "first" and captured[2].label == "second")

frontmost = {bundleID = function() return "org.keepassxc.keepassxc" end}
current, text = {["public.utf8-plain-text"] = "secret"}, "secret"
watcherCallback()
frontmost = {bundleID = function() return "com.example.Editor" end}
for _, marker in ipairs({"org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType"}) do
  current = {["public.utf8-plain-text"] = "private", [marker] = ""}
  watcherCallback()
end
current = {["public.utf8-plain-text"] = "private", ["org.nspasteboard.source"] = "org.keepassxc.keepassxc"}
watcherCallback()
assert(#captured == 2)

history:open()
assert(#choices == 2 and choices[1].text == "second")
selectedCallback(choices[1])
assert(written["public.utf8-plain-text"] == "second" and pasted == "cmd+v")

if hs then
  local Store = require("modules.clipboard_store")
  local directory = hs.fs.temporaryDirectory() .. hs.host.uuid()
  local disk = Store.open(directory, 2)
  assert(hs.fs.attributes(directory .. "/clipboard.sqlite3", "permissions") == "rw-------")
  local binary = {['public.png'] = "\0\255\128\0", ['public.utf8-plain-text'] = "sample"}
  disk:put({plain = "oldest"}, "oldest")
  disk:put(binary, "binary", hs.image.imageFromAppBundle("com.apple.finder"))
  disk:put({plain = "recent"}, "recent")
  disk.db:close()
  disk = Store.open(directory, 2)
  local restored = disk:choices()
  assert(#restored == 2 and restored[1].text == "recent" and restored[2].image)
  local decoded = disk:read(restored[2].id)
  assert(decoded['public.png'] == binary['public.png'] and decoded['public.utf8-plain-text'] == "sample")
  disk:put(binary, "binary")
  assert(#disk:choices() == 2 and disk:choices()[1].text == "binary")
  disk.db:close()
  assert(os.remove(directory .. "/clipboard.sqlite3"))
  assert(hs.fs.rmdir(directory))
end

print("Hammerspoon clipboard history tests passed")
