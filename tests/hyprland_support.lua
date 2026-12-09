local support = {}

function support.session()
    local session = { orders = {}, windows = {}, spaces = {}, monitors = {}, monitor_rules = {}, workspace_rules = {}, window_rules = {}, workspace_moves = {}, window_moves = {}, bindings = {}, events = {}, timers = {}, commands = {}, shortcuts = {}, notices = {}, held = {}, submap = "reset" }
    local defining_submap = "reset"
    local process = require("lib.process")
    local original_spawn = process.spawn
    process.spawn = function(arguments, rules)
        session.commands[#session.commands + 1] = { arguments = arguments, rules = rules }
    end

    function session.space(address)
        address = tostring(address)
        session.spaces[address] = session.spaces[address] or {
            addressable_name = address, name = address, id = tonumber(address),
            special = address:match("^special:") ~= nil, tiled_layout = "master",
            monitor = { width = 1920, height = 1080 }, master_orientation = "left",
        }
        return session.spaces[address]
    end
    session.current = session.space(1)
    session.space(2)
    session.space(10)
    session.monitors = {
        { name = "HDMI-A-1", enabled = true, focused = true, width = 1920, height = 1080,
            position = { x = 1920, y = 0 } },
        { name = "HDMI-A-2", enabled = false, focused = false, width = 1920, height = 1080,
            position = { x = 0, y = 0 } },
    }
    session.space(1).monitor = session.monitors[1]
    session.space(2).monitor = session.monitors[2]
    session.space(10).monitor = session.monitors[1]
    session.monitors[1].active_workspace = session.space(1)
    session.monitors[2].active_workspace = session.space(2)

    function session.emit(event, ...)
        for _, callback in ipairs(session.events[event] or {}) do callback(...) end
    end
    function session.flush(delay)
        local pending = session.timers
        session.timers = {}
        for _, timer in ipairs(pending) do
            if timer.delay <= (delay or 1) then timer.callback()
            else session.timers[#session.timers + 1] = timer end
        end
    end
    function session.add(class, workspace, rank)
        local window = {
            address = tostring(#session.windows + 1), class = class, title = class,
            workspace = session.space(workspace), focus_history_id = rank or 0,
            mapped = true, fullscreen = 0, fullscreen_client = 0, floating = false, pinned = false,
        }
        session.windows[#session.windows + 1] = window
        local key = window.workspace.addressable_name
        session.orders[key] = session.orders[key] or {}
        table.insert(session.orders[key], window)
        setmetatable(window, { __index = function(_, name)
            if name == "layout" and not window.floating then
                local order = session.orders[window.workspace.addressable_name] or {}
                return { is_master = order[1] == window, perc_master = window.workspace.ratio or 0.7 }
            elseif name == "at" then
                local order = session.orders[window.workspace.addressable_name] or {}
                return { x = order[1] == window and 0 or 1000, y = 0 }
            end
        end })
        return window
    end
    function session.remove_from_order(window)
        local order = session.orders[window.workspace.addressable_name] or {}
        for index, entry in ipairs(order) do
            if entry == window then table.remove(order, index); return end
        end
    end
    function session.close_window(window)
        local focused = session.focused == window
        session.emit("window.close", window)
        session.remove_from_order(window)
        window.mapped = false
        if focused then session.focus((session.orders[window.workspace.addressable_name] or {})[1], 8192) end
    end
    function session.open_window(class, workspace, rank)
        local window = session.add(class, workspace, rank)
        session.emit("window.open_early", window)
        session.focus(window)
        session.emit("window.open", window)
        return window
    end
    function session.retile_on_next_center(window)
        session.retile_before_center = window
    end
    function session.focus_monitor(monitor)
        for _, candidate in ipairs(session.monitors) do candidate.focused = candidate == monitor end
        session.current = monitor.active_workspace
        session.focused = nil
        session.emit("monitor.focused", monitor)
    end
    function session.focus(window, reason)
        session.focused = window
        if window then
            session.current = window.workspace
            if window.workspace.monitor then
                window.workspace.monitor.active_workspace = window.workspace
                for _, monitor in ipairs(session.monitors) do
                    monitor.focused = monitor == window.workspace.monitor
                end
            end
        end
        session.emit("window.active", window, reason or 2)
    end
    function session.key_down(key)
        local binding_key = session.submap == "reset" and key or session.submap .. ":" .. key
        local binding = session.bindings[binding_key] or session.bindings[session.submap .. ":catchall"]
        local release = session.bindings[binding_key .. ":release"]
            or session.bindings[session.submap .. ":catchall:release"]
        assert(binding or release, "Missing binding: " .. key)
        session.held_binding = release
        if binding and binding.enabled then
            if type(binding.callback) == "function" then binding.callback()
            else hl.dispatch(binding.callback) end
        end
    end
    function session.key_up()
        local binding = session.held_binding
        session.held_binding = nil
        if not binding or not binding.enabled then return end
        if type(binding.callback) == "function" then binding.callback()
        else hl.dispatch(binding.callback) end
    end
    function session.press(key)
        session.key_down(key)
        session.key_up()
    end
    function session.picker_request()
        for index = #session.commands, 1, -1 do
            local arguments = session.commands[index].arguments
            if arguments[1] == "rofi" and arguments[3] == "selection" then
                local provider = {}
                for value in arguments[5]:gmatch("'([^']*)'") do provider[#provider + 1] = value end
                return { token = provider[3], path = provider[4], arguments = arguments }
            end
        end
    end
    function session.map_picker(pid)
        local request = assert(session.picker_request())
        rofi_picker_started(request.token, pid or 5000)
        session.emit("layer.opened", { namespace = "rofi", pid = pid or 5000 })
        return request
    end
    function session.choose(index)
        local request = session.map_picker()
        rofi_picker_selected(request.token, index)
        session.emit("layer.closed", { namespace = "rofi", pid = 5000 })
        session.flush()
    end
    function session.close()
        session.emit("config.unload")
        for _, path in ipairs(session.cleanup_paths or {}) do os.remove(path) end
        process.spawn = original_spawn
    end

    local function dispatcher(kind)
        return function(arguments) return { kind = kind, arguments = arguments } end
    end
    hl = {
        config = function() end,
        workspace_rule = function(rule) session.workspace_rules[#session.workspace_rules + 1] = rule end,
        window_rule = function(rule) session.window_rules[#session.window_rules + 1] = rule end,
        layer_rule = function() end,
        get_layers = function() return {} end,
        get_active_workspace = function() return session.current end,
        get_active_special_workspace = function() return nil end,
        get_active_window = function() return session.focused end,
        get_urgent_window = function() return nil end,
        get_monitors = function(options)
            local monitors = {}
            for _, monitor in ipairs(session.monitors) do
                if options and options.all or monitor.enabled then monitors[#monitors + 1] = monitor end
            end
            return monitors
        end,
        get_monitor = function(selector)
            for _, monitor in ipairs(session.monitors) do
                if monitor.name == selector then return monitor end
            end
        end,
        get_active_monitor = function()
            for _, monitor in ipairs(session.monitors) do
                if monitor.focused then return monitor end
            end
        end,
        get_last_workspace = function() return nil end,
        get_workspace = function(address) return session.spaces[tostring(address)] end,
        get_workspaces = function()
            local spaces = {}
            for _, space in pairs(session.spaces) do spaces[#spaces + 1] = space end
            return spaces
        end,
        get_windows = function(filter)
            local windows = {}
            for _, window in ipairs(session.windows) do
                if (not filter.mapped or window.mapped)
                    and (not filter.workspace or window.workspace.addressable_name == filter.workspace) then
                    windows[#windows + 1] = window
                end
            end
            return windows
        end,
        is_key_down = function(key) return session.held[key] or false end,
        define_submap = function(name, callback)
            local previous = defining_submap
            defining_submap = name
            callback()
            defining_submap = previous
        end,
        get_current_submap = function() return session.submap end,
        bind = function(key, callback, options)
            key = defining_submap == "reset" and key or defining_submap .. ":" .. key
            if options and options.release then key = key .. ":release" end
            assert(not session.bindings[key], "Duplicate binding: " .. key)
            local binding = { callback = callback, enabled = true, options = options or {} }
            function binding:set_enabled(enabled) self.enabled = enabled end
            session.bindings[key] = binding
            return binding
        end,
        on = function(event, callback)
            session.events[event] = session.events[event] or {}
            table.insert(session.events[event], callback)
        end,
        timer = function(callback, options)
            local timer = { callback = callback, delay = options.timeout }
            session.timers[#session.timers + 1] = timer
            return timer
        end,
        monitor = function(specification)
            session.monitor_rules[#session.monitor_rules + 1] = specification
            for _, monitor in ipairs(session.monitors) do
                if monitor.name == specification.output then monitor.enabled = not specification.disabled end
            end
        end,
        notification = { create = function(options)
            local notice = { options = options, alive = true, paused = false }
            function notice:dismiss() self.alive = false end
            function notice:pause() self.paused = true end
            table.insert(session.notices, notice)
            return notice
        end },
        dsp = {
            send_shortcut = dispatcher("shortcut"), no_op = dispatcher("noop"), layout = dispatcher("layout"), focus = dispatcher("focus"), submap = dispatcher("submap"),
            exec_cmd = dispatcher("exec"),
            group = { toggle = dispatcher("group_toggle") },
            window = {
                swap = dispatcher("swap"), close = dispatcher("close"), move = dispatcher("move"), float = dispatcher("float"),
                resize = dispatcher("resize"), center = dispatcher("center"), deny_from_group = dispatcher("deny_group"),
                fullscreen_state = dispatcher("fullscreen"), pin = dispatcher("pin"),
            },
            workspace = { move = dispatcher("workspace_move") },
        },
        dispatch = function(action)
            local arguments = action.arguments
            local window = type(arguments) == "table" and arguments.window
            if action.kind == "shortcut" then table.insert(session.shortcuts, arguments)
            elseif action.kind == "exec" then
                session.commands[#session.commands + 1] = { command = arguments }
            elseif action.kind == "submap" then
                session.submap = arguments == "reset" and "reset" or arguments
                session.emit("keybinds.submap", arguments == "reset" and "" or arguments)
            elseif action.kind == "move" then
                if window.fail_move then return { ok = false, error = "Move failed" } end
                if arguments.workspace then
                    assert(arguments.follow == false)
                    session.remove_from_order(window)
                    window.workspace = session.space(arguments.workspace)
                    local key = window.workspace.addressable_name
                    session.orders[key] = session.orders[key] or {}
                    table.insert(session.orders[key], window)
                    table.insert(session.window_moves, { window = window, workspace = key, tile_count = #session.orders[key] })
                    if window.retile_on_move then window.floating = false end
                else
                    assert(arguments.relative == false)
                    window.position = { arguments.x, arguments.y }
                end
            elseif action.kind == "swap" then
                local target = arguments.target
                if window.fail_move or target.fail_move then return { ok = false, error = "Swap failed" } end
                local first, second = window.workspace, target.workspace
                local order_a, order_b = session.orders[first.addressable_name], session.orders[second.addressable_name]
                local ai, bi
                for i, w in ipairs(order_a) do if w == window then ai = i end end
                for i, w in ipairs(order_b) do if w == target then bi = i end end
                order_a[ai], order_b[bi] = target, window
                window.workspace, target.workspace = second, first
            elseif action.kind == "close" then session.close_window(window or session.focused)
            elseif action.kind == "focus" then
                if window then session.focus(window)
                elseif arguments.monitor then session.focus_monitor(hl.get_monitor(arguments.monitor))
                else
                    session.current = session.space(arguments.workspace)
                    if session.current.monitor then
                        session.current.monitor.active_workspace = session.current
                    end
                    session.emit("workspace.active", session.current)
                end
            elseif action.kind == "group_toggle" then
                local target = window or session.focused
                if target and not target.group then
                    local group = { members = { target }, current = target, current_index = 1, size = 1 }
                    function group:add(candidate, index)
                        if candidate.group and candidate.group ~= self then candidate.group:remove(candidate) end
                        table.insert(self.members, index or (#self.members + 1), candidate)
                        candidate.group = self
                        self.size = #self.members
                        for _, member in ipairs(self.members) do member.hidden = member ~= self.current end
                    end
                    function group:remove(candidate)
                        for index, member in ipairs(self.members) do
                            if member == candidate then table.remove(self.members, index); break end
                        end
                        candidate.group, candidate.hidden = nil, false
                        if self.current == candidate then self.current = self.members[1] end
                        self.size = #self.members
                        for _, member in ipairs(self.members) do member.hidden = member ~= self.current end
                    end
                    target.group = group
                end
            elseif action.kind == "float" then window.floating = arguments.action == "set"
            elseif action.kind == "resize" then window.size = { arguments.x, arguments.y }
            elseif action.kind == "center" then
                if session.retile_before_center == window then
                    session.retile_before_center = nil
                    window.floating = false
                end
                if not window.floating then return { ok = false, error = "No floating window found" } end
                window.centered = true
            elseif action.kind == "deny_group" then session.group_denied = true
            elseif action.kind == "workspace_move" then
                local workspace = session.space(arguments.workspace)
                for _, monitor in ipairs(session.monitors) do
                    if monitor.name == arguments.monitor then workspace.monitor = monitor end
                end
                session.workspace_moves[#session.workspace_moves + 1] = arguments
            elseif action.kind == "pin" then window.pinned = false
            elseif action.kind == "fullscreen" then
                window.fullscreen, window.fullscreen_client = 0, 0
                window.workspace.fullscreen_window = nil
            elseif action.kind == "layout" then
                local order = session.layout_order or {}
                if arguments:match("^mfact exact ") then
                    session.current.ratio = tonumber(arguments:match("mfact exact (.+)"))
                elseif arguments == "orientationleft" then
                    session.current.master_orientation = "left"
                elseif arguments == "orientationright" then
                    session.current.master_orientation = "right"
                elseif arguments == "swapwithmaster master ignoremaster" then
                    session.current.master_window = session.focused
                elseif arguments == "cyclenext" then
                    for index, item in ipairs(order) do
                        if item == session.focused then session.focused = order[index % #order + 1]; break end
                    end
                elseif arguments == "rollnext" and #order > 1 then
                    order[#order + 1] = table.remove(order, 1)
                end
            end
            return { ok = true }
        end,
    }
    package.loaded["config.workspaces"] = nil
    package.loaded["config.window_rules"] = nil
    package.loaded["config.keybindings"] = nil
    package.loaded["config.hardware_keys"] = nil
    require("lib.monitor_configuration").set_workspace_roles({
        primary = "HDMI-A-1", secondary = "HDMI-A-2",
    })
    local settings = require("config.navigation")
    require("config.window_rules")
    local state_file = settings.slot_state_file
    settings.slot_state_file = nil
    require("config.keybindings")
    settings.slot_state_file = state_file
    require("config.hardware_keys")
    return session
end

return support
