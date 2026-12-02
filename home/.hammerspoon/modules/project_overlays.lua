local ProjectOverlays = {}
ProjectOverlays.__index = ProjectOverlays

local tools = {
  editor = {"/run/current-system/sw/bin/nvim", "."},
  git = {"/run/current-system/sw/bin/lazygit"},
  terminal = {"/bin/zsh"},
}

local function projectFromWindow(window)
  if not window then return end
  local application = window:application()
  local title = window:title() or ""
  if application and application:bundleID() == "com.microsoft.VSCode" then
    local path = title:match("^(.-) | Code$")
    if path and path:sub(1, 2) == "~/" then path = os.getenv("HOME") .. path:sub(2) end
    if path and hs.fs.attributes(path, "mode") == "directory" then return path end
  end
  local encoded = title:match("^project%-tab%-%a+%-(%x+)$")
  if encoded and #encoded % 2 == 0 then
    return (encoded:gsub("..", function(byte) return string.char(tonumber(byte, 16)) end))
  end
end

function ProjectOverlays.new(launcher)
  return setmetatable({launcher = launcher, tasks = {}}, ProjectOverlays)
end

function ProjectOverlays:_run(arguments)
  local task
  task = hs.task.new(self.launcher, function() self.tasks[task] = nil end, arguments)
  self.tasks[task] = true
  if not task:start() then self.tasks[task] = nil end
end

function ProjectOverlays:toggle(tool)
  local project = projectFromWindow(hs.window.focusedWindow())
  if not project then
    hs.notify.new({title = "Project tools", informativeText = "Focus a path-based VS Code project or project tool."}):send()
    return
  end
  local encoded = project:gsub(".", function(byte) return string.format("%02x", byte:byte()) end)
  local arguments = {"project", "project-tab-" .. tool .. "-" .. encoded, project}
  for _, argument in ipairs(tools[tool]) do arguments[#arguments + 1] = argument end
  self:_run(arguments)
end

function ProjectOverlays:hideAll()
  self:_run({"session"})
end

return ProjectOverlays
