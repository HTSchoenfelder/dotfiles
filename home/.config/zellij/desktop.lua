local desktop = {}
local state = (os.getenv("XDG_STATE_HOME") or os.getenv("HOME") .. "/.local/state") .. "/zellij"

local function read(path)
    local file = io.open(path, "r")
    if not file then return end
    local value = file:read("*l")
    file:close()
    return value
end

local function session(title)
    local named_pane = title and title:match("^(.-) | .+$")
    local name = named_pane or title
    if not name or name == "" or name:match("^[.-]") or name:match("[/%c]") then return end
    if read(state .. "/dev-projects/" .. name) then return "project", name end
    -- Zellij uses only the session name when the focused pane has a default title.
    if named_pane or read(state .. "/desktop-terminal") == name then return "terminal", name end
end

function desktop.matches(kind, title, any_session)
    local actual, name = session(title)
    if actual ~= kind then return false end
    local last = not any_session and read(state .. "/desktop-" .. kind)
    return not last or last == name
end

function desktop.remember(title)
    local kind, name = session(title)
    if not kind then return end
    local path = state .. "/desktop-" .. kind
    if read(path) == name then return end
    local file = io.open(path .. ".tmp", "w")
    if not file then return end
    local written = file:write(name, "\n")
    local closed = file:close()
    if written and closed then os.rename(path .. ".tmp", path) end
end

return desktop
