local tasks = {}

local function command(description, executable, arguments)
  return {description = description, action = function()
    local task
    task = hs.task.new(executable, function(status, _, stderr)
      tasks[task] = nil
      if status ~= 0 then hs.notify.new({title = description, informativeText = stderr}):send() end
    end, arguments)
    if task and task:start() then
      tasks[task] = true
    else
      hs.notify.new({title = description, informativeText = "Could not start " .. executable}):send()
    end
  end}
end

local player = "/run/current-system/sw/bin/spotify_player"
return {
  {description = "Lock session", action = hs.caffeinate.lockScreen},
  {description = "Suspend system", action = hs.caffeinate.systemSleep},
  {description = "Log out", action = hs.caffeinate.logOut},
  {description = "Reboot system", action = hs.caffeinate.restartSystem},
  {description = "Power off system", action = hs.caffeinate.shutdownSystem},
  command("Sound settings", "/usr/bin/open", {"x-apple.systempreferences:com.apple.Sound-Settings.extension"}),
  command("Spotify liked songs", player, {"playback", "start", "liked", "-r"}),
  command("Spotify player", os.getenv("HOME") .. "/.local/bin/kitty-desktop", {"run", "Spotify", player}),
  command("RDP", "/usr/bin/open", {"-b", "com.microsoft.rdc.macos"}),
  command("OBS", "/usr/bin/open", {"-b", "com.obsproject.obs-studio"}),
  {description = "Notify Hallo", action = function() hs.notify.new({title = "Hallo"}):send() end},
}
