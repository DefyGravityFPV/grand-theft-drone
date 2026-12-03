local Support = {}
Support.__index = Support

local path = "/SCRIPTS/GTD/GTD-support.txt"
local header = "GTD SUPPORT 1\n"
local worldFields = { "world_bitmap_reads", "world_bitmap_loaded", "world_bitmap_misses", "world_bitmap_guards",
    "world_bitmap_deferred", "world_min_free_kib", "world_resumes", "world_first_resume_free_kib",
    "world_last_resume_free_kib", "walk_peak_draws", "walk_max_gap_ms",
    "flight_peak_draws", "flight_max_gap_ms" }
local fields = { "platform", "build", "device", "firmware", "display", "compatibility", "controls",
    "environment", "package", "runtime", "status", "stage", "reason", "screen",
    "last_failure_stage", "last_failure_reason", "last_failure_class", "last_artwork_issue", "last_result_stage", "last_result_free_kib",
    "action_key", "action_switch", "action_momentary", "launch_binding", "launch_mode", "map_binding",
    "missions_binding", "backpack_binding",
    "puzzle_input", "missing_axes", "bitmap_profile" }
for _, name in ipairs(worldFields) do fields[#fields+1] = name end
local radios = {
    tx15 = "tx15", tx15max = "tx15-max", ["tx15-max"] = "tx15-max",
    tx16s = "tx16s", tx16smk3 = "tx16s-mk3", boxer = "boxer",
    gx12 = "gx12", gx10 = "gx10", gx15 = "gx15", pocket = "pocket", tx12 = "tx12", zorro = "zorro",
    x20 = "x20", x18 = "x18", t15 = "t15", t20 = "t20", t16 = "t16", t18 = "t18",
    t15pro = "t15pro", t15h7 = "t15h7", t18h7 = "t18h7", t22 = "t22",
    x10 = "x10", x10express = "x10express", x12s = "x12s",
    pa01 = "pa01", el18 = "el18", nv14 = "nv14", pl18 = "pl18", pl18ev = "pl18ev", pl18u = "pl18u",
    st16 = "st16", v12 = "v12", v15 = "v15", c14 = "c14", h17 = "h17",
}
local displays = { ["320x240"] = true, ["320x480"] = true, ["480x272"] = true,
    ["480x320"] = true, ["800x480"] = true }
local stages = { load = true, source = true, bind = true, init = true, first = true, running = true }
local failures = { lua_version = true, package_load = true, source_load = true, source_bind = true,
    module_bind = true, runtime_mismatch = true, init_error = true, first_frame_error = true, runtime_error = true }
local faults = { unavailable = true, memory = true, invalid_argument = true, missing_value = true, lua_error = true }
local artworkIssues = { memory_guard = true, decode_failed = true, file_missing = true }
local resultStages = { retained = true, dismissed = true }
local screens = { title = true, splash = true, opening = true, play = true, blocked = true, pause = true, controls = true,
    settings = true, slots = true, confirm = true, missions = true, conversations = true, map = true,
    mapPlaces = true, diagnostics = true, benchmarks = true, bench = true, imageStatus = true, terminal = true, partExam = true, solder = true,
    charger = true, loaners = true, garage = true, workOrders = true, beerMenu = true, controlHelp = true,
    saveAlert = true }
local controlStates = { available = true, axes_missing = true, switches_missing = true, input_unavailable = true }
local actionKeys = { ok = true, unavailable = true }
local switches = { SA = true, SB = true, SC = true, SD = true, SE = true,
    SF = true, SG = true, SH = true, SI = true, SJ = true }
local launchModes = { maintained = true, momentary = true, action = true }
local puzzleModes = { sa_sd_ends = true, right_stick_action = true }
local axes = { "AIL", "ELE", "THR", "RUD" }

local function safeValue(value, allowed)
    return allowed[value] and value or "none"
end

local function switchName(value, fallback)
    return switches[value] and value or fallback
end

local function missingAxisNames(mask)
    if not mask then return "unknown" end
    if mask == 0 then return "none" end
    local names = {}
    for i, name in ipairs(axes) do
        if mask & (1 << (i-1)) ~= 0 then names[#names+1] = name end
    end
    return table.concat(names, ",")
end

local function previousReport()
    local file = io.open(path, "r")
    if not file then return "" end
    local contents = io.read(file, 1024)
    io.close(file)
    if type(contents) == "string" and string.sub(contents, 1, #header) == header then return contents end
    return ""
end

local function previousField(previous, key)
    return string.match(previous, "\n" .. key .. "=([%w_]+)\r?\n")
end

local function write(rows)
    local file = io.open(path, "w")
    if not file then return end
    io.write(file, header .. table.concat(rows, "\n") .. "\n")
    io.close(file)
end

local function dimension(value)
    return type(value) == "number" and value >= 1 and value <= 4096 and math.floor(value) == value and value
end

local function faultOf(detail)
    if type(detail) ~= "string" then return "unavailable" end
    if string.find(detail, "not enough memory", 1, true) or string.find(detail, "cannot allocate", 1, true) then return "memory" end
    if string.find(detail, "bad argument", 1, true) then return "invalid_argument" end
    if string.find(detail, "nil value", 1, true) then return "missing_value" end
    return "lua_error"
end

function Support:save()
    local rows = {}
    for i, key in ipairs(fields) do rows[i] = key .. "=" .. self[key] end
    pcall(write, rows)
end

function Support.new(build, package)
    local ok, previous = pcall(previousReport)
    if not ok then previous = "" end
    local known, firmware, hardware
    if getVersion then known, firmware, hardware = pcall(getVersion) end
    if not known then firmware, hardware = nil, nil end
    firmware = type(firmware) == "string" and string.match(firmware, "^(%d%d?%.%d%d?%.%d%d?)$") or "unknown"
    hardware = type(hardware) == "string" and string.lower(hardware) or ""
    local simulator = string.sub(hardware, -5) == "-simu"
    local device = radios[(string.gsub(hardware, "%-simu$", ""))] or "unknown"
    local width, height = dimension(LCD_W), dimension(LCD_H)
    local display = width and height and string.format("%dx%d", width, height) or "unknown"
    local compatibility = (not width or not height) and "display_unknown"
        or not displays[display] and "display_unsupported"
        or type(lcd.RGB) ~= "function" and "color_lcd_unavailable"
        or device == "unknown" and "unknown_device" or "supported"
    local wasFailed = previousField(previous, "status") == "failed"
    local resultFree = previousField(previous, "last_result_free_kib")
    local self = setmetatable({
        platform = "edgetx", build = build, device = device, firmware = firmware,
        display = display, compatibility = compatibility, controls = "unknown",
        environment = simulator and "simulator" or "radio", package = package == "source-only" and package or "standard",
        runtime = (simulator or package == "source-only") and "source" or "bytecode",
        status = "starting", stage = "init", reason = "none", screen = "none",
        action_key = "unknown", action_switch = "unknown", action_momentary = "unknown",
        launch_binding = "unknown", launch_mode = "unknown", map_binding = "unknown",
        missions_binding = "unknown", backpack_binding = "unknown",
        puzzle_input = "unknown", missing_axes = "unknown", bitmap_profile = "unknown",
        last_failure_stage = safeValue(previousField(previous, "last_failure_stage")
            or wasFailed and previousField(previous, "stage"), stages),
        last_failure_reason = safeValue(previousField(previous, "last_failure_reason")
            or wasFailed and previousField(previous, "reason"), failures),
        last_failure_class = safeValue(previousField(previous, "last_failure_class"), faults),
        last_artwork_issue = safeValue(previousField(previous, "last_artwork_issue"), artworkIssues),
        last_result_stage = safeValue(previousField(previous, "last_result_stage"), resultStages),
        last_result_free_kib = resultFree and #resultFree <= 7 and string.match(resultFree, "^%d+$") or "unknown",
    }, Support)
    for _, key in ipairs(worldFields) do
        local value = previousField(previous, key)
        self[key] = value and #value <= 7 and string.match(value, "^%d+$") or "unknown"
    end
    self:save()
    return self
end

function Support:scene(screen)
    self.screen = not screen and "none" or screens[screen] and screen or "other"
end

local function changedField(self, key, value)
    if self[key] == value then return false end
    self[key] = value
    return true
end

function Support:updateControls(platform)
    local controls = platform and platform.inputSupport
    local changed = changedField(self, "controls", controlStates[controls] and controls or "unknown")
    if not (platform and platform.supported and platform.controlReport) then return changed end
    local action, extra, momentary, launch, mode, map, puzzle, missing, missions, backpack = platform.controlReport()
    changed = changedField(self, "action_key", actionKeys[action] and action or "unknown") or changed
    changed = changedField(self, "action_switch", switchName(extra, "none")) or changed
    changed = changedField(self, "action_momentary", switchName(momentary, "none")) or changed
    changed = changedField(self, "launch_binding", switchName(launch, "action")) or changed
    changed = changedField(self, "launch_mode", launchModes[mode] and mode or "unknown") or changed
    changed = changedField(self, "map_binding", switchName(map, "pause_menu")) or changed
    changed = changedField(self, "missions_binding", switchName(missions, "pause_menu")) or changed
    changed = changedField(self, "backpack_binding", switchName(backpack, "pause_menu")) or changed
    changed = changedField(self, "puzzle_input", puzzleModes[puzzle] and puzzle or "unknown") or changed
    local mask = type(missing) == "number" and math.tointeger(missing)
    if not mask or mask < 0 or mask > 15 then mask = nil end
    if self.missingMask ~= mask then
        self.missingMask = mask
        changed = changedField(self, "missing_axes", missingAxisNames(mask)) or changed
    end
    return changed
end

local function safeNumber(value, scale)
    if type(value) ~= "number" or value < 0 or value ~= value or value >= math.huge then return "unknown" end
    return tostring(math.min(9999999, math.floor(value*(scale or 1))))
end

function Support:sampleWorld(world, stats)
    if not (world and stats) then return false end
    if world.attempts == 0 and world.guards == 0 and not world.resumeCount and not stats.walkDraws and not stats.flightDraws then return false end
    local changed = changedField(self, "world_bitmap_reads", safeNumber(world.attempts))
    changed = changedField(self, "world_bitmap_loaded", safeNumber(world.loaded)) or changed
    changed = changedField(self, "world_bitmap_misses", safeNumber(world.misses)) or changed
    changed = changedField(self, "world_bitmap_guards", safeNumber(world.guards)) or changed
    changed = changedField(self, "world_bitmap_deferred", safeNumber(world.deferred)) or changed
    changed = changedField(self, "world_min_free_kib", safeNumber(world.minFree, 1/1024)) or changed
    changed = changedField(self, "world_resumes", safeNumber(world.resumeCount)) or changed
    changed = changedField(self, "world_first_resume_free_kib", safeNumber(world.firstResumeFree, 1/1024)) or changed
    changed = changedField(self, "world_last_resume_free_kib", safeNumber(world.lastResumeFree, 1/1024)) or changed
    changed = changedField(self, "walk_peak_draws", safeNumber(stats.walkDraws)) or changed
    changed = changedField(self, "walk_max_gap_ms", safeNumber(stats.walkGap, 1000)) or changed
    changed = changedField(self, "flight_peak_draws", safeNumber(stats.flightDraws)) or changed
    changed = changedField(self, "flight_max_gap_ms", safeNumber(stats.flightGap, 1000)) or changed
    return changed
end

function Support:running(app, platform, exiting)
    local reason = "none"
    if not platform.supported then
        reason = type(lcd.RGB) == "function" and "display_unsupported" or "color_lcd_unavailable"
    elseif app.screen == "blocked" or app.screen == "splash" and app.safety ~= "off" then
        reason = app.safety == "on" and "rf_enabled" or "rf_unverified"
    end
    local issue = platform.artIssue()
    local inputChanged = self:updateControls(platform)
    local profile = platform.bitmapProfile
    local profileChanged = changedField(self, "bitmap_profile",
        (profile == "firmware_safe" or profile == "full") and profile or "unknown")
    local frame = app.nativeFrame
    local holding = frame and frame.reward and not frame.artHeld or false
    local resultChanged = holding ~= (self.holdingResult == true)
    if resultChanged then
        self.holdingResult = holding
        self.last_result_stage = holding and "retained" or "dismissed"
        if holding then self.last_result_free_kib = safeNumber(platform.freeMemory(), 1/1024) end
    end
    local screen = app.screen
    local inspect = self.previousScreen ~= screen and (screen == "pause" or screen == "diagnostics" or screen == "imageStatus")
    self.previousScreen = screen
    local sample = exiting or inspect
    if not sample and app.nativeIdle and not self.wasIdle then
        local now = getTime()
        if not self.nextWorldReport or now >= self.nextWorldReport then
            self.nextWorldReport = now+6000
            sample = true
        end
    end
    self.wasIdle = app.nativeIdle
    local worldChanged = sample and platform.worldArtStats and self:sampleWorld(platform.worldArtStats(), app.stats)
    if self.stage ~= "running" or self.reason ~= reason or inputChanged or profileChanged or worldChanged or resultChanged
        or reason ~= "none" and self.screen ~= screen
        or artworkIssues[issue] and issue ~= self.last_artwork_issue then
        self:scene(app.screen)
        self.status, self.stage, self.reason = reason == "none" and "ready" or "blocked", "running", reason
        if artworkIssues[issue] then self.last_artwork_issue = issue end
        self:save()
    end
end

function Support:fault(stage, reason, detail, screen, artwork)
    self:scene(screen)
    self.status, self.stage, self.reason = "failed", stage, reason
    self.last_failure_stage, self.last_failure_reason, self.last_failure_class = stage, reason, faultOf(detail)
    if artworkIssues[artwork] then self.last_artwork_issue = artwork end
    self:save()
end

return Support
