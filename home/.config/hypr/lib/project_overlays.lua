local compositor = require("lib.compositor")
local process = require("lib.process")
local project_overlays = {}

function project_overlays.is_overlay(window)
    return window and window.class:match("^project%-overlay%-") ~= nil
end

function project_overlays.project(window)
    if not window then return end
    if window.class:lower() == "code" then
        local path = window.title:match("^(.-)%s+|%s+Code$")
        if path then
            path = path:gsub("^~", function() return assert(os.getenv("HOME")) end)
            if path:sub(1, 1) == "/" and not path:find("[%z\r\n]") then return path end
        end
    end
    local identity = project_overlays.is_overlay(window) and window.class or window.title
    local encoded = identity:match("^project%-[%a]+%-%a+%-(%x+)$")
    if encoded and #encoded % 2 == 0 then
        return (encoded:gsub("..", function(byte) return string.char(tonumber(byte, 16)) end))
    end
end

function project_overlays.new(settings, launcher, focus_terminal)
    return {
        toggle = function(tool)
            local project = project_overlays.project(hl.get_active_window())
            if not project then
                compositor.notify("Focus a path-based VS Code project or project tool.")
                return
            end
            local encoded = project:gsub(".", function(byte) return string.format("%02x", byte:byte()) end)
            local arguments = { launcher, "project", "project-tab-" .. tool .. "-" .. encoded, project }
            for _, argument in ipairs(settings.tools[tool].command) do arguments[#arguments + 1] = argument end
            focus_terminal()
            process.spawn(arguments)
        end,
        hide_all = function() process.spawn({ launcher, "session" }) end,
    }
end

return project_overlays
