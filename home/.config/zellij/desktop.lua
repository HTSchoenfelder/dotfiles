local desktop = {}
local home = assert(os.getenv("HOME"))
local state = (os.getenv("XDG_STATE_HOME") or home .. "/.local/state") .. "/zellij"
desktop.launcher = home .. "/.local/bin/kitty-desktop"

local function read(path)
    local file = io.open(path, "r")
    if not file then return end
    local value = file:read("*l")
    file:close()
    return value
end

local function terminal_session(title)
    local named_pane = title and title:match("^(.-) | .+$")
    local name = named_pane or title
    if not name or name == "" or name:match("^[.-]") or name:match("[/%c]") then return end
    if read(state .. "/dev-projects/" .. name) then return end
    -- Zellij uses only the session name when the focused pane has a default title.
    if named_pane or read(state .. "/desktop-terminal") == name then return name end
end

function desktop.remember(title)
    local name = terminal_session(title)
    if not name then return end
    local path = state .. "/desktop-terminal"
    if read(path) == name then return end
    local file = io.open(path .. ".tmp", "w")
    if not file then return end
    local written = file:write(name, "\n")
    local closed = file:close()
    if written and closed then os.rename(path .. ".tmp", path) end
end

function desktop.new(options)
    local controller = {}
    local active

    function controller.launching()
        return active and active.launched
    end

    local function finish(window)
        local request = active
        active = nil
        options.finish(window, request.selection, request.launched)
    end

    local function poll()
        options.find(function(window)
            if window and terminal_session(window.title) then
                finish(window)
                return
            end
            if window and not active.sent and not active.launched then
                active.sent = true
                options.switch()
            elseif not window and not active.sent and not active.launched then
                active.launched = true
                options.launch(active.selection)
            end
            active.attempts = active.attempts + 1
            if active.attempts >= options.attempts then finish(nil)
            else options.later(poll) end
        end)
    end

    function controller.request(selection)
        if active then
            active.selection = selection
            return
        end
        active = { selection = selection, attempts = 0 }
        poll()
    end

    return controller
end

return desktop
