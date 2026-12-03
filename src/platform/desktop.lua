local ArcadeSignals = require("gameplay.arcade_signals")
local tx15Signals = { "SA", "SB", "SC", "SD", downOnly = true }

return function()
    local p = host
    p.native = false
    function p.loadArcade(file)
        local folder = string.match(gtd_bundle, "^(.*[/\\])")
        if folder then return loadfile(folder .. file, "t") end
    end
    function p.arcadeBitmap(name, x, y) return p.bitmap(name, x, y, 100) end
    function p.arcadeBackdrop(name) return p.bitmap(name, 0, 0, 100) end
    function p.arcadeSignals(raw, dead, state)
        local device = raw.device or "keyboard"
        if device == "usb" and raw.radioModel == "tx15" then
            return ArcadeSignals.sample(raw, dead, state, "radio", nil, nil, raw.puzzleSwitches, tx15Signals)
        end
        local x, y
        if device == "gamepad" then
            x, y = raw.yaw, raw.z and -raw.z
        end
        return ArcadeSignals.sample(raw, dead, state, device, x, y)
    end
    p.stopArcadeAudio = p.stopAudio
    if p.fontHeight then
        p.adTextHeight = {}
        for _, size in ipairs({ "adTall", "adDisplay", "heading", "adBold", "normal", "small", "tiny", "adTiny" }) do
            p.adTextHeight[size] = p.fontHeight(size)
        end
    end
    p.axisLabels = "WASD"
    p.axisHelp = "WASD walks, rides and flies. Left and Right arrows control yaw."
    p.padHelp = "Either stick walks, rides or races. On camera runs, the right stick flies and the left stick aims."
    local keyboard = { device = "keyboard", action = "E / Enter", launchFlight = "F",
        returnFlight = "F", map = "M", hold = "Esc", back = "Esc", missions = "J", backpack = "I" }
    local gamepad = { device = "gamepad", action = "RT / A", launchFlight = "Y",
        returnFlight = "Y", map = "View", hold = "LT / B", back = "LT / B", missions = "LB", backpack = "RB" }
    local tx15 = { device = "usb", radioModel = "tx15", radioBrand = "RadioKing", action = "SF",
        actionSwitch = "SF", launchSwitch = "SD", launchFlight = "SD DOWN", returnFlight = "SD UP",
        map = "SC", hold = "Hold SF", back = "Esc", missions = "SA", backpack = "SB",
        momentaryMap = false, maintainedMenus = true }
    local levels, ends, active, actionSince, actionHeld = {}, {}, false, nil, false
    local function switchLevel(buttons, switch)
        local pair = (buttons >> ((switch-1)*2)) & 3
        if pair == 1 then return -1 end
        if pair == 2 then return 1 end
        return 0
    end
    local function maintained(buttons, switch)
        local level, previous = switchLevel(buttons, switch), ends[switch]
        levels[switch] = level
        if level ~= 0 or not active then ends[switch] = level end
        local down = ends[switch] == 1
        return active and previous ~= 1 and down, down, active and previous == 1 and not down
    end
    function p.readRadio(raw, buttons)
        if buttons == nil then
            if active then for i = 1, 4 do levels[i] = nil end end
            active, actionSince, actionHeld = false, nil, false
            raw.radioModel, raw.puzzleSwitches, raw.pause = nil, nil, nil
            raw.missionsHeld, raw.missionsClose, raw.backpackHeld, raw.backpackClose = nil, nil, nil, nil
            raw.mapHeld, raw.mapClose, raw.flightSelected, raw.switchLaunch, raw.switchReturn = nil, nil, nil, nil, nil
            return
        end
        if not active then levels = {} end
        raw.radioModel, raw.puzzleSwitches = "tx15", levels
        local missions, backpack, map
        missions, raw.missionsHeld, raw.missionsClose = maintained(buttons, 1)
        backpack, raw.backpackHeld, raw.backpackClose = maintained(buttons, 2)
        map, raw.mapHeld, raw.mapClose = maintained(buttons, 3)
        raw.switchLaunch, raw.flightSelected, raw.switchReturn = maintained(buttons, 4)
        raw.missions, raw.backpack, raw.map = raw.missions or missions, raw.backpack or backpack, raw.map or map
        local actionDown = switchLevel(buttons, 6) == 1
        if actionDown and not actionHeld and active then actionSince = p.now() end
        local long = actionSince and p.now()-actionSince >= 0.65
        if actionSince and (long or not actionDown) then
            if not long then raw.action = true end
            actionSince = nil
        end
        raw.pause = long or false
        actionHeld, active = actionDown, true
    end
    local function buttonLabel(button, key)
        return tonumber(button) and tonumber(button) > 0 and ("Button " .. button .. " / " .. key) or key
    end
    function p.controlBindings(_, raw)
        if raw.device == "gamepad" then return gamepad end
        if raw.device ~= "usb" and not raw.springless then return keyboard end
        if raw.radioModel == tx15.radioModel then return tx15 end
        local action, flight, map, back = string.match(raw.usbButtons or "", "^(%d+),(%d+),(%d+),(%d+)$")
        local launch = buttonLabel(flight, "F")
        return { device = "usb", radioModel = "mode2", action = buttonLabel(action, "E"),
            launchFlight = launch, returnFlight = launch, map = buttonLabel(map, "M"),
            hold = buttonLabel(back, "Esc"), back = buttonLabel(back, "Esc"), missions = "J", backpack = "I" }
    end
    local function compact(label)
        return (string.gsub(label, "^Button (%d+) / .+$", "B%1"))
    end
    function p.labels(labels, state, raw)
        local binding = p.controlBindings(state, raw)
        local pad = binding.device == "gamepad"
        local keys = binding.device == "keyboard"
        labels.device = binding.device
        labels.action = keys and "E" or pad and "RT" or compact(binding.action)
        labels.launch, labels.map = compact(binding.launchFlight), compact(binding.map)
        labels.back = pad and "LT" or keys and "Esc" or compact(binding.back)
        labels.missions, labels.backpack = binding.missions, binding.backpack
        labels.maintainedMenus = binding.maintainedMenus or false
        labels.launchFlight, labels.returnFlight = labels.launch, compact(binding.returnFlight)
        labels.launchSwitch, labels.momentaryMap = binding.launchSwitch or labels.launch, binding.momentaryMap ~= false
        labels.hold = pad and "LT" or compact(binding.hold)
        labels.menuMove = pad and "D-pad / either stick" or keys and "Arrow keys" or "STICK / ARROWS"
        labels.missionTabs = pad and "D-pad / stick L/R - Tabs" or keys and "Left / Right arrows - Tabs" or "STICK L/R  Tabs"
        labels.panMap = pad and "Right stick / D-pad L/R - Pan" or keys and "WASD - Pan" or "Right stick - Pan"
        labels.zoomMap = pad and "Left stick L/R / D-pad U/D - Zoom"
            or keys and "Down zooms in / Up zooms out" or "Q/Z / ARROWS  Zoom"
        labels.mapExit = pad and "View / LT" or keys and "M / Esc" or labels.map
        labels.cameraAim = keys and "Left / Right arrows" or pad and "Left stick L/R" or "LEFT YAW"
        p.axisLabels = keys and "WASD" or pad and "Either stick" or "Right stick"
        p.axisHelp = keys and "WASD walks, rides and flies. Left and Right arrows control yaw."
            or pad and p.padHelp or "Move with the right stick. Left yaw strafes on foot. Flight height is automatic."
    end
    function p.clockDate()
        local date = os.date("*t")
        date.mon = date.month
        return date
    end
    function p.heap() return math.floor(collectgarbage("count")) end
    function p.usage() return "--" end
    function p.version() return "Lua 5.3.6 / Windows" end
    function p.safe() return "desktop" end
    function p.exit() end
    return p
end
