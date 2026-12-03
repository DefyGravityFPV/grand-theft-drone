-- Run the packaged tool entry points with a restricted EdgeTX-shaped Lua environment.
-- Firmware UI, LCD driver, timing, and peripheral behavior are measured separately.
local gtd_bundle = gtd_bundle or assert(arg[1], "Pass the Windows bundle to locate both builds")
local dir = assert(string.match(gtd_bundle, "^(.*)/Windows/game%.lua$")) .. "/EdgeTX/SCRIPTS/TOOLS/"
local desktop = setmetatable({ host = { now = function() return 0 end, read = function() end } }, { __index = _ENV })
local _, import = assert(loadfile(gtd_bundle, "t", desktop))()
local Save, downtown = import("engine.save"), import("data.downtown")
local Auth = import("engine.save_auth")
assert(Auth.hex(Auth.hmac(string.rep(string.char(11), 20), "Hi There"))
    == "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7")
local vehicles = import("data.vehicles")
local cabinets = import("data.arcade")
local sourceRoot = arg[2]
local gameFile = assert(io.open(dir .. "GrandTheftDrone.lua", "r"))
assert(gameFile:read("*l") == "---- TNS|Grand Theft Drone|TNE")
assert(#gameFile:read("*a") < 7400, "The radio launcher source must stay below 7,400 bytes")
gameFile:close()
local compiledLauncher = assert(io.open(dir .. "GrandTheftDrone.luac", "rb"))
assert(compiledLauncher:seek("end") < 5632, "The packaged radio launcher must stay below 5.5 KiB")
compiledLauncher:close()
local function checkMusic(folder, name, seconds)
    local file = assert(io.open(folder .. name, "rb"))
    local header = assert(file:read(44))
    local size = file:seek("end")
    file:close()
    assert(string.sub(header, 1, 4) == "RIFF" and string.sub(header, 9, 16) == "WAVEfmt ", name)
    local encoding, channels, rate, _, _, bits = string.unpack("<I2I2I4I4I2I2", header, 21)
    assert(encoding == 1 and channels == 1 and rate == 16000 and bits == 16,
        name .. " must be a radio-compatible mono PCM track")
    local chunk, bytes = string.unpack("<c4I4", header, 37)
    assert(chunk == "data" and bytes == seconds*rate*2 and size == 44+bytes,
        name .. " must contain the full timed cue")
end
for name, seconds in pairs({ ["theme.wav"] = 4, ["jukebox.wav"] = 6,
    ["jukeboxHipHop.wav"] = 11, ["jukeboxReggae.wav"] = 12,
    ["revealMusic.wav"] = 5.65, ["revealMix.wav"] = 5.65 }) do
    checkMusic(dir .. "../GTD/", name, seconds)
    if sourceRoot then checkMusic(sourceRoot .. "/SCRIPTS/GTD/", name, seconds) end
end
local tx, disk, values, labels = {}, {}, {}, {}
local mockOpeningSeen = true
for _, key in ipairs({ "_VERSION", "assert", "collectgarbage", "error", "getmetatable", "ipairs", "math", "next",
    "pairs", "pcall", "rawequal", "rawget", "rawset", "select", "setmetatable", "string", "table", "tonumber",
    "tostring", "type" }) do tx[key] = _ENV[key] end

local micros, audio, haptic, themeCues, jukeboxCues = 0, 0, 0, 0, 0
local lastJukeboxCue
local internal, external, radio, firmware = nil, nil, "tx15", "2.12.3"
local rectangles, bitmaps, failedBitmap, badHeightBitmap
local missingBitmaps = {}
local imageSizes = {}
local coldBudget = 802*1024
local vehicleBandLimit
local sceneReads
local texturePool
local texture = {
    __gc = function(handle) handle.pool.resident = handle.pool.resident-handle.bytes end,
}
local function record(_, _, value) labels[value] = true end
local function showingFlight()
    for label in pairs(labels) do
        if string.match(label, "^BATT %d+%%$") then return true end
    end
    return false
end
local function nop() end
local function path(name) return "/SCRIPTS/GTD/" .. name end
local function saved()
    return Save.new({ authenticatedSaves = true, read = function(name) return disk[path(name)] end }, downtown)
end
local function campaignFixture(state, seq, schema, newVenues)
    if newVenues then return Save.encode(state, seq, schema) end
    -- Tests about other systems start after any venue introductions at their fixture locations.
    local seen, seenMore, seenMissions = state.venueSeen, state.venueSeenMore, state.venueSeenMissions
    state.venueSeen, state.venueSeenMore, state.venueSeenMissions = 65535, 65535, 16777215
    local payload = Save.encode(state, seq, schema)
    state.venueSeen, state.venueSeenMore, state.venueSeenMissions = seen, seenMore, seenMissions
    return payload
end
local function seedLegacy(state, seq, newVenues)
    -- Consecutive fixtures represent independent radio installs, with their own save data.
    for _, name in ipairs({ "gtd-save.key", "gtd-a.sealed", "gtd-b.sealed", "gtd-high.auth", "gtd-b.sav",
        "gtd-settings.cfg", "gtd-settings.bak" }) do
        disk[path(name)] = nil
    end
    disk[path("gtd-a.sav")] = campaignFixture(state, seq, nil, newVenues)
end
local mode, opens, rejectRuntime, sourceFiles, sourceCache = nil, 0, false, {}, {}
local arcadeSource, cabinetReads, observeCabinetInput
local privateSample = "C:\\Users\\SyntheticPilot\\pilot@example.invalid"
local function assertRedactedDiagnostics(contents)
    assert(not string.find(contents, "SyntheticPilot", 1, true)
        and not string.find(contents, "pilot@example.invalid", 1, true))
end
tx.loadScript = function(name, access)
    local simulator = string.sub(string.lower(radio), -5) == "-simu"
    local cabinet = string.match(name, "^/SCRIPTS/GTD/(arcade/[a-z0-9-]+)%.lua$")
    if cabinet then
        assert(access == (simulator and "tx" or "bt"))
        cabinetReads = cabinetReads+1
        local file = arcadeSource and (sourceRoot .. "/SCRIPTS/GTD/" .. cabinet .. ".lua")
            or (dir .. "../GTD/" .. cabinet .. ".luac")
        local chunk, failure = loadfile(file, arcadeSource and "t" or "b", tx)
        if not chunk or not observeCabinetInput then return chunk, failure end
        return function(environment)
            local module = chunk(environment)
            local new = module.new
            module.new = function(host, seed, checkpoint)
                local run = new(host, seed, checkpoint)
                local step = run.step
                run.step = function(self, dt, input)
                    observeCabinetInput(input)
                    return step(self, dt, input)
                end
                return run
            end
            return module
        end
    end
    local part = string.match(name, "^/SCRIPTS/GTD/(source%-.+/part%d%d)$")
    if part then
        assert(sourceRoot and access == (simulator and "tx" or "bt"))
        mode, opens = access, opens+1
        sourceFiles[part] = (sourceFiles[part] or 0)+1
        if rejectRuntime then return nil, "Source part unavailable: " .. privateSample end
        if access == "bt" and sourceCache[part] then return load(sourceCache[part], name, "b", tx) end
        local chunk = assert(loadfile(sourceRoot .. "/SCRIPTS/GTD/" .. part .. ".lua", "t", tx))
        if access == "bt" then sourceCache[part] = string.dump(chunk, true) end
        return chunk
    end
    assert(name == path("gtd-runtime") and (access == "bx" or access == "tx"))
    mode, opens = access, opens+1
    if rejectRuntime then return nil, "Fixture could not load the game file: " .. privateSample end
    return loadfile(dir .. "../GTD/gtd-runtime." .. (access == "bx" and "luac" or "lua"), string.sub(access, 1, 1), tx)
end
local function imageSize(pathname)
    local size = imageSizes[pathname]
    if not size then
        local name = assert(string.match(pathname, "^/SCRIPTS/GTD/([^/]+)$"))
        local f = io.open(dir .. "../GTD/" .. name, "rb")
        if not f then return 0, 0 end
        local header = f:read(34)
        f:close()
        local w, h
        if string.sub(header, 1, 2) == "BM" then
            w, h = string.unpack("<i4i4", header, 19)
            local planes, depth, compression = string.unpack("<I2I2I4", header, 27)
            assert(planes == 1 and depth == 24 and compression == 0, name)
            h = math.abs(h)
        else
            assert(header and string.sub(header, 1, 8) == "\137PNG\r\n\26\n", name)
            w, h = string.unpack(">I4I4", header, 17)
        end
        size = { w, h }
        imageSizes[pathname] = size
    end
    return size[1], size[2]
end

local function assertBands(name, width, height, x, y, zoom)
    local covered = y
    for top = 0, height-1, 16 do
        local file = path(name .. "_band_" .. top .. ".bmp")
        local part = assert(bitmaps[file], file .. " was not drawn")
        local columns, rows = imageSize(file)
        assert(columns == width and rows == math.min(18, height-top), file .. " has the wrong source dimensions")
        assert(part[1] == x and part[2] == y+((top+rows)*zoom)//100-(rows*zoom)//100
            and part[2] <= covered and part[3] == zoom, file .. " has the wrong viewport placement")
        covered = part[2]+(rows*zoom)//100
    end
    assert(covered == y+(height*zoom)//100)
end
tx.LCD_W, tx.LCD_H, tx.SMLSIZE, tx.MIDSIZE, tx.TINSIZE, tx.SOLID = 480, 320, 1, 2, 3, 255
tx.DBLSIZE = 4
tx.BOLD, tx.XLSIZE, tx.XXLSIZE = 5, 6, 7
tx.EVT_VIRTUAL_ENTER, tx.EVT_VIRTUAL_EXIT, tx.EVT_VIRTUAL_NEXT, tx.EVT_VIRTUAL_PREV,
    tx.EVT_TOUCH_TAP = 1, 2, 3, 4, 5
tx.EVT_VIRTUAL_ENTER_LONG = 6
tx.lcd = {
    RGB = function(color) assert(type(color) == "number"); return color end,
    drawFilledRectangle = function(x, y, w, h, color, opacity)
        assert(x >= 0 and y >= 0 and x+w <= tx.LCD_W and y+h <= tx.LCD_H and color >= 0)
        if opacity then assert(opacity >= 0 and opacity <= 15) end
        if rectangles then rectangles[#rectangles+1] = { x, y, w, h } end
    end,
    drawFilledCircle = function(x, y, radius, color)
        assert(radius > 0 and x-radius >= 0 and y-radius >= 0
            and x+radius < tx.LCD_W and y+radius < tx.LCD_H and color >= 0)
    end,
    sizeText = function(text, flags)
        if flags == tx.DBLSIZE then return #text*16, 32 end
        if flags == tx.BOLD then return #text*9, 17 end
        if flags == tx.XLSIZE then return #text*20, 42 end
        if flags == tx.XXLSIZE then return #text*25, 52 end
        return #text*(flags == tx.TINSIZE and 5 or 7), 12
    end,
    drawText = record, drawBitmap = function(name, x, y, scale)
        assert(name ~= "failed" and name ~= "bad-height", "Attempted to draw an invalid image")
        if type(name) == "table" then name = name.filename end
        if bitmaps then bitmaps[name] = { x, y, scale or 100 } end
    end, drawLine = nop, drawFilledTriangle = nop,
    resetBacklightTimeout = nop, clear = nop,
}
tx.Bitmap = {
    open = function(filename)
        if sceneReads and string.find(filename, "_band_", 1, true) then
            sceneReads[filename] = (sceneReads[filename] or 0)+1
        end
        if missingBitmaps[filename] then return "failed" end
        if filename == failedBitmap then failedBitmap = nil; return "failed" end
        if filename == badHeightBitmap then badHeightBitmap = nil; return "bad-height" end
        local w, h = imageSize(filename)
        if w == 0 or h == 0 or w*h*6 > coldBudget then return "failed" end
        if vehicleBandLimit and string.find(filename, "/v_.+_band_") and w*h*4 > vehicleBandLimit then
            return "failed"
        end
        if texturePool then
            local peak = texturePool.resident+w*h*6
            if peak > coldBudget then
                collectgarbage("collect")
                peak = texturePool.resident+w*h*6
                if peak > coldBudget then return "failed" end
            end
            texturePool.peak = math.max(texturePool.peak, peak)
            texturePool.resident = texturePool.resident+w*h*2
            return setmetatable({ filename = filename, w = w, h = h, bytes = w*h*2, pool = texturePool }, texture)
        end
        return filename
    end,
    getSize = function(file)
        if file == "failed" then return 0, 0 end
        if file == "bad-height" then return 24, 0 end
        if type(file) == "table" then return file.w, file.h end
        return imageSize(file)
    end,
}
local ids = { ail = 1, ele = 2, thr = 3, rud = 4, sf = 5, sd = 6, sc = 7, sa = 8, sb = 9, sh = 10, se = 11 }
tx.getSourceIndex = function(name) return ids[string.lower(name)] or 0 end
tx.getSourceValue = function(index) return values[index] or (index >= ids.sf and -1024 or 0) end
tx.getTime = function() return micros end
tx.getVersion = function()
    local major, minor, patch = string.match(firmware, "^(%d+)%.(%d+)%.(%d+)$")
    return firmware, radio, tonumber(major), tonumber(minor), tonumber(patch), "EdgeTX"
end
tx.getUsage = function() return 0 end
tx.getAvailableMemory = function() return coldBudget-(texturePool and texturePool.resident or 0) end
tx.playFile = function(filename)
    assert(string.match(filename, "%.wav$"))
    audio = audio+1
    if filename == path("theme.wav") then themeCues = themeCues+1 end
    if string.match(filename, "/jukebox%a*%.wav$") then
        jukeboxCues, lastJukeboxCue = jukeboxCues+1, filename
    end
end
tx.playHaptic = function() haptic = haptic+1 end
tx.model = { getModule = function(index)
    if index == 0 then return internal and { Type = internal } end
    return external and { Type = external }
end }
tx.io = {
    open = function(name, mode)
        assert(mode == "r" or mode == "w")
        if mockOpeningSeen and mode == "r" and name == path("gtd-opening.seen") then return name end
        local text = mode == "r" and (
            string.match(name, "^/SCRIPTS/GTD/(gtd%-font%-%d%d%.bin)$")
            or not disk[name] and string.match(name, "^/SCRIPTS/GTD/(gtd%-locale%-%d%d%.tsv)$"))
        if text then return io.open(dir .. "../GTD/" .. text, "rb") end
        local preview = mode == "r" and not disk[name] and string.match(name, "^/SCRIPTS/GTD/(preview_[%w_]+%.gtr)$")
        if preview then return io.open(dir .. "../GTD/" .. preview, "rb") end
        local backdrop = mode == "r" and string.match(name, "^/SCRIPTS/GTD/(arcade_bad%-reflex_%x+_backdrop%-.+_%d%d%d%.bmp)$")
        if backdrop then return io.open(dir .. "../GTD/" .. backdrop, "rb") end
        local track = mode == "r" and not disk[name] and string.match(name, "^/SCRIPTS/GTD/(jukebox%a*%.wav)$")
        if track then return io.open(dir .. "../GTD/" .. track, "rb") end
        if mode == "r" and not disk[name] then return nil end
        return name
    end,
    read = function(name, count)
        if type(name) == "userdata" then return name:read(count) end
        if mockOpeningSeen and name == path("gtd-opening.seen") and not disk[name] then return "GTD OPENING 1\n" end
        return string.sub(disk[name], 1, count)
    end,
    seek = function(file, offset)
        if type(file) == "userdata" and file:seek("set", offset) == offset then return 0 end
        return 1
    end,
    write = function(name, data) disk[name] = data end,
    close = function(name) if type(name) == "userdata" then name:close() end end,
}

local function startTool(file, format, directory)
    local tool = assert(loadfile((directory or dir) .. file, format or "t", tx))()
    assert(type(tool) == "table" and type(tool.init) == "function" and type(tool.run) == "function")
    tool.init()
    return tool
end

local fullSceneTicks = 24 -- Twenty 480×320 bands, plus setup and screen handoff callbacks.
local function loadTool(file, showSplash)
    local tool = startTool(file)
    if file == "GrandTheftDrone.lua" then
        for _ = 1, 4 do
            micros = micros+4
            assert(tool.run(0) == 0)
        end
    end
    if file == "GrandTheftDrone.lua" and not showSplash and internal == 0 and external == 0 then
        for _ = 1, fullSceneTicks do
            micros = micros+4
            assert(tool.run(0) == 0)
        end
        micros = micros+430
        assert(tool.run(0) == 0)
        for _ = 1, fullSceneTicks do
            micros = micros+4
            assert(tool.run(0) == 0)
        end
    end
    return tool
end
local function tick(tool, event, touch)
    micros = micros+4
    return tool.run(event or 0, touch)
end
local function enterGame(tool)
    for _ = 1, fullSceneTicks do tick(tool) end
    tick(tool, tx.EVT_VIRTUAL_ENTER)
    for _ = 1, fullSceneTicks do tick(tool) end
    tick(tool, tx.EVT_VIRTUAL_ENTER)
    tick(tool) -- Let a resumed slot draw after its checkpoint callback.
end
local function tapSF(tool)
    values[ids.sf] = 1024
    tick(tool)
    values[ids.sf] = 0
    tick(tool)
end

local function checkNativeBoundary(tool, event, writesExpected, touch)
    local writes, reads, draws = 0, 0, 0
    local write, bitmap = tx.io.write, tx.Bitmap.open
    local lcd = tx.lcd
    local producers = {}
    for _, name in ipairs({ "clear", "drawText", "drawBitmap", "drawFilledRectangle", "drawFilledCircle",
        "drawFilledTriangle", "drawLine" }) do
        local producer = lcd[name]
        producers[name] = producer
        lcd[name] = function(...)
            draws = draws+1
            return producer(...)
        end
    end
    tx.io.write = function(name, data)
        if string.match(name, "%.sealed$") or string.match(name, "high%.auth$") then writes = writes+1 end
        return write(name, data)
    end
    tx.Bitmap.open = function(name)
        reads = reads+1
        return bitmap(name)
    end
    labels = {}
    local result = tick(tool, event, touch)
    tx.io.write, tx.Bitmap.open = write, bitmap
    for name, producer in pairs(producers) do lcd[name] = producer end
    assert(result == 0 and not labels["The game stopped."])
    assert((writesExpected == nil or (writes > 0) == writesExpected) and draws == 0 and reads == 0,
        string.format("A native transition must isolate its checkpoint (writes=%d, LCD=%d, bitmap=%d)", writes, draws, reads))
end

local function openDiagnosticsFromTitle(tool)
    tick(tool, tx.EVT_TOUCH_TAP, { x = 380, y = 144 })
    assert(labels["SETTINGS"])
    tick(tool, tx.EVT_VIRTUAL_PREV)
    tick(tool, tx.EVT_VIRTUAL_PREV)
    tick(tool, tx.EVT_VIRTUAL_ENTER)
    assert(labels["DIAGNOSTICS"] and labels["GTD-support.txt"])
end

-- Some firmware builds register the string library without a string metatable.
debug.setmetatable("", nil)
local function firstLoadingFrame(start, plain)
    local openFile, openBitmap, budget = tx.io.open, tx.Bitmap.open, coldBudget
    local fileAttempts, bitmapAttempts = 0, 0
    tx.io.open = function(...)
        fileAttempts = fileAttempts+1
        return openFile(...)
    end
    tx.Bitmap.open = function(...)
        bitmapAttempts = bitmapAttempts+1
        return openBitmap(...)
    end
    local frame = {}
    rectangles, coldBudget = frame, 0
    local tool = start()
    local result = tick(tool)
    tx.io.open, tx.Bitmap.open = openFile, openBitmap
    rectangles, coldBudget = nil, budget
    assert(result == 0 and labels["Grand Theft Drone"] and labels["Loading game files..."] and labels["RTN  Exit"])
    assert(fileAttempts == 0 and bitmapAttempts == 0, "The themed loading frame must draw before opening any SD files")
    if plain then
        assert(#frame == 0, "The plain fallback must not depend on color drawing")
    else
        assert(#frame > 4 and #frame <= 40, "Draw the loader skyline with a bounded number of LCD primitives")
    end
    return tool
end

do
    local boot, previous, support = path("gtd-boot.log"), path("gtd-boot-prev.log"), path("GTD-support.txt")
    internal, external = 0, 0
    local before = themeCues
    local loader = firstLoadingFrame(function() return startTool("GrandTheftDrone.luac", "b") end)
    assert(opens == 0 and not disk[boot], "The loading frame must appear before reading the runtime")
    assert(tick(loader, tx.EVT_VIRTUAL_EXIT) == 1 and opens == 0)
    assert(themeCues == before, "Leaving the file loading screen must leave the audio queue alone.")
    local rgb = tx.lcd.RGB
    tx.lcd.RGB, labels = nil, {}
    loader = firstLoadingFrame(function() return startTool("GrandTheftDrone.luac", "b") end, true)
    assert(tick(loader, tx.EVT_VIRTUAL_EXIT) == 1 and opens == 0, "RTN also exits the plain fallback")
    tx.lcd.RGB = rgb

    rejectRuntime = true
    loader = startTool("GrandTheftDrone.luac", "b")
    tick(loader)
    tick(loader)
    assert(labels["Check the game files on the SD card."] and mode == "bx" and opens == 1)
    assert(not string.find(disk[support] or "", "status=failed", 1, true), "Show the failure before writing the report")
    micros = micros+100
    tick(loader)
    local failed = disk[boot]
    assert(string.find(failed, "Opening game bytecode", 1, true) and string.find(failed, "Error: package_load", 1, true))
    assert(string.find(disk[support], "GTD SUPPORT 1", 1, true) and string.find(disk[support], "stage=load", 1, true))
    assertRedactedDiagnostics(disk[support] .. failed)
    assert(tick(loader, tx.EVT_VIRTUAL_EXIT) == 1)
    assert(themeCues == before, "A failed runtime load has no opening cue.")
    rejectRuntime = false
    loader = loadTool("GrandTheftDrone.lua", true)
    assert(mode == "bx" and opens == 2 and disk[previous] == failed)
    assert(string.find(disk[boot], "Starting game", 1, true) and not string.find(disk[boot], "First game frame", 1, true))
    tick(loader)
    assert(string.find(disk[boot], "First game frame complete", 1, true))
    assert(string.find(disk[support], "last_failure_reason=package_load", 1, true))

    radio = "tx15-simu"
    loader = loadTool("GrandTheftDrone.lua", true)
    assert(mode == "tx" and string.find(disk[boot], "Loaded game source", 1, true))
    radio, disk = "tx15", {}
    print("PASS themed first loading frame needs no storage or bitmap, radio uses packaged bytecode, and boot logs survive a retry")
end
do
    local boot, support = path("gtd-boot.log"), path("GTD-support.txt")
    local readVersion, readFile, readBitmap, readScript = tx.getVersion, tx.io.open, tx.Bitmap.open, tx.loadScript
    local rawExit, previousRadio, previousFirmware = tx.EVT_EXIT_BREAK, radio, firmware
    tx.EVT_EXIT_BREAK = 91
    local launchers = {
        { name = "standard", start = function() return startTool("GrandTheftDrone.luac", "b") end,
            ticks = 2, mode = "bx" },
    }
    if sourceRoot then
        launchers[#launchers+1] = { name = "source-only", start = function()
            return startTool("GrandTheftDroneSource.lua", "t", sourceRoot .. "/SCRIPTS/TOOLS/")
        end, ticks = 3, mode = "bt" }
    end
    local targets = {
        { "tx15", 3 }, { "t15h7", 5 }, { "t18h7", 5 }, { "v15", 5 }, { "h17", 5 }, { "gx10", 6 },
        { "T15H7-SIMU", 5, true }, { "GX10-MAX-simu", 6, true }, { "gx10max", 6 },
    }
    local function denied(launcher, minimum, detected, context)
        local attempts, audioBefore, hapticBefore = 0, audio, haptic
        local function forbidRead()
            attempts = attempts+1
            error("Firmware preflight attempted to open a file")
        end
        tx.io.open, tx.Bitmap.open, tx.loadScript = forbidRead, forbidRead, forbidRead
        labels, rectangles, opens = {}, {}, 0
        disk = { [boot] = "existing boot trace", [support] = "previous crash report" }
        local tool = launcher.start()
        assert(tick(tool, tx.EVT_VIRTUAL_ENTER) == 0, context)
        assert(tick(tool, tx.EVT_VIRTUAL_ENTER_LONG) == 0, context)
        assert(tick(tool, tx.EVT_TOUCH_TAP, { x = 160, y = 120 }) == 0, context)
        assert(labels["Requires EdgeTX " .. minimum .. "+"] and labels["Detected: " .. detected]
            and labels["RTN  Exit"], context)
        assert(#rectangles > 4 and #rectangles <= 120, "The upgrade screen must use bounded LCD artwork")
        assert(tick(tool, tx.EVT_EXIT_BREAK) == 1 and tick(launcher.start(), tx.EVT_VIRTUAL_EXIT) == 1, context)
        assert(opens == 0 and attempts == 0 and audioBefore == audio and hapticBefore == haptic, context)
        assert(disk[boot] == "existing boot trace" and disk[support] == "previous crash report")
        for label in pairs(labels) do assertRedactedDiagnostics(label) end
        tx.io.open, tx.Bitmap.open, tx.loadScript = readFile, readBitmap, readScript
    end
    for _, launcher in ipairs(launchers) do
        tx.getVersion = readVersion
        for _, target in ipairs(targets) do
            local patch, simulator = target[2], target[3]
            local minimum = "2.12." .. patch
            radio, firmware = target[1], "2.12." .. (patch-1)
            local context = launcher.name .. " on " .. radio
            denied(launcher, minimum, firmware, context .. " below its floor")
            firmware, labels, rectangles, disk = minimum, {}, nil, {}
            local tool = launcher.start()
            assert(tick(tool) == 0 and opens == 0 and labels["Loading game files..."], context)
            for _ = 2, launcher.ticks do assert(tick(tool) == 0, context) end
            assert(opens == 1 and mode == (simulator and "tx" or launcher.mode), context .. " at its floor")
            assert(tick(tool, tx.EVT_VIRTUAL_EXIT) == 1, context)
        end

        tx.getVersion = nil
        denied(launcher, "2.12.3", "unknown", launcher.name .. " with no version API")
        tx.getVersion = function() error(privateSample) end
        denied(launcher, "2.12.3", "unknown", launcher.name .. " with a failed version API")
        tx.getVersion = function() return "2.12.6", "gx10" end
        denied(launcher, "2.12.6", "unknown", launcher.name .. " without structured version data")
        tx.getVersion = function() return "2.12.6", "gx10", 2, 12, 6.5, "EdgeTX" end
        denied(launcher, "2.12.6", "unknown", launcher.name .. " with a fractional patch number")
        tx.getVersion = function() return "2.12.6", "gx10", 2, "12", 6, "EdgeTX" end
        denied(launcher, "2.12.6", "unknown", launcher.name .. " with a string version component")
        tx.getVersion = function() return "2.12.6", "gx10", 2, 12, 6 end
        denied(launcher, "2.12.6", "unknown", launcher.name .. " with no firmware family")
        tx.getVersion = function() return "2.12.6", "gx10", 2, 12, 6, "OpenTX" end
        denied(launcher, "2.12.6", "unknown", launcher.name .. " with an incompatible firmware family")
        tx.getVersion = function() return "2.12.6", nil, 2, 12, 6, "EdgeTX" end
        denied(launcher, "2.12.3", "unknown", launcher.name .. " with no target")
        tx.getVersion = function() return "2.12.6", privateSample, 2, 12, 6, "EdgeTX" end
        denied(launcher, "2.12.3", "unknown", launcher.name .. " with a malformed target")
        tx.getVersion = function() return "99.99.99", "gx10", 2, 12, 5, "EdgeTX" end
        denied(launcher, "2.12.6", "2.12.5", launcher.name .. " with a misleading version string")
    end
    tx.getVersion, tx.EVT_EXIT_BREAK = readVersion, rawExit
    radio, firmware, labels, rectangles, disk, opens = previousRadio, previousFirmware, {}, nil, {}, 0
    sourceFiles, sourceCache = {}, {}
    print("PASS both radio launchers enforce their model's firmware floor, reject unverified versions, and keep RTN working")
end
if sourceRoot then
    local boot, support = path("gtd-boot.log"), path("GTD-support.txt")
    local function openSourceLauncher()
        return startTool("GrandTheftDroneSource.lua", "t", sourceRoot .. "/SCRIPTS/TOOLS/")
    end
    local function sourceStart()
        labels, disk, opens = {}, {}, 0
        local tool = firstLoadingFrame(openSourceLauncher)
        assert(opens == 0)
        return tool
    end
    local runtimeVersion = tx._VERSION
    tx._VERSION, labels, disk, opens = "Lua 5.2", {}, {}, 0
    local oldTool = openSourceLauncher()
    tick(oldTool)
    assert(labels["Requires EdgeTX 2.12.3+"] and opens == 0 and next(disk) == nil)
    assert(tick(oldTool, tx.EVT_VIRTUAL_EXIT) == 1)
    tx._VERSION = runtimeVersion
    local function sourceBoot()
        local before = themeCues
        local tool = sourceStart()
        for _ = 1, 70 do
            local count = opens
            assert(tick(tool) == 0 and opens-count <= 1)
            local firstFrame = string.find(disk[boot] or "", "First game frame complete", 1, true)
            if themeCues ~= before then
                assert(firstFrame and themeCues == before+1,
                    "The source package queues one opening cue after it starts drawing the game.")
                return opens
            end
        end
        error("No source package opening cue: " .. (disk[boot] or "no startup log"))
    end
    local tool = sourceStart()
    rejectRuntime = true
    tick(tool)
    tick(tool)
    assert(labels["Check the source files on the SD card."])
    micros = micros+100
    tick(tool)
    assert(string.find(disk[support], "reason=source_load", 1, true))
    assertRedactedDiagnostics(disk[support] .. disk[boot])
    rejectRuntime = false
    local parts = sourceBoot()
    assert(parts >= 12 and mode == "bt")
    assert(string.find(disk[support], "package=source-only", 1, true))
    assert(sourceBoot() == parts and mode == "bt")
    for _, count in pairs(sourceFiles) do assert(count >= 2) end
    radio = "tx15-simu"
    assert(sourceBoot() == parts and mode == "tx")
    radio, labels, disk, opens = "tx15", {}, {}, 0
    print("PASS source-only startup, cached restart, Companion, missing-source report, and one opening cue")
end
do
    local boot, previous, support = path("gtd-boot.log"), path("gtd-boot-prev.log"), path("GTD-support.txt")
    local firmware, sourceValue = tx.getVersion, tx.getSourceValue
    tx.getVersion = function() return "2.12.3-" .. privateSample, "unrecognized", 2, 12, 3, "EdgeTX" end
    labels, disk, tx.LCD_W, tx.LCD_H = {}, { [boot] = privateSample }, 444, 300
    local tool = loadTool("GrandTheftDrone.lua", true)
    tick(tool)
    local report = disk[support]
    assert(string.find(report, "device=unknown\nfirmware=unknown\ndisplay=444x300\n", 1, true))
    assert(string.find(report, "status=blocked\nstage=running\nreason=display_unsupported\n", 1, true))
    assertRedactedDiagnostics(report .. disk[boot] .. disk[previous])
    tx.LCD_W, tx.LCD_H, tx.getVersion = 480, 320, firmware
    local crashNow = false
    tx.getSourceValue = function(index)
        if crashNow then error("bad argument: " .. privateSample) end
        return sourceValue(index)
    end
    tool = loadTool("GrandTheftDrone.lua", true)
    tick(tool)
    crashNow = true
    local ready = disk[support]
    tick(tool)
    assert(labels["The game stopped."] and labels["Report: GTD-support.txt"])
    assert(disk[support] == ready, "The first failure frame leaves storage untouched")
    assert(tick(tool) == 0 and disk[support] == ready, "Keep an immediate exit window before the report")
    micros = micros+100
    tick(tool)
    report = disk[support]
    assert(string.find(report, "status=failed\nstage=running\nreason=runtime_error\n", 1, true))
    assert(string.find(report, "last_failure_class=invalid_argument", 1, true))
    assertRedactedDiagnostics(report)
    assert(tick(tool, tx.EVT_VIRTUAL_EXIT) == 1)
    tx.getSourceValue = sourceValue
    tool = loadTool("GrandTheftDrone.lua", true)
    tick(tool)
    report = disk[support]
    assert(string.find(report, "status=ready", 1, true) and string.find(report, "last_failure_reason=runtime_error", 1, true))
    labels, disk = {}, {}
    print("PASS native support report redacts private data, explains unsupported displays and keeps the last failure")
end
do
    local previousRadio, previousFirmware = radio, firmware
    local support = path("GTD-support.txt")
    firmware = "2.12.6"
    for _, target in ipairs({ "gx15", "t18h7", "t22", "st16", "v12", "v15", "c14", "h17" }) do
        radio, labels, disk = target, {}, {}
        local tool = loadTool("GrandTheftDrone.lua", true)
        tick(tool)
        local report = assert(disk[support])
        assert(string.find(report, "\ndevice=" .. target .. "\n", 1, true), target)
        assert(string.find(report, "\ncompatibility=supported\n", 1, true), target)
    end
    radio, firmware, labels, disk = previousRadio, previousFirmware, {}, {}
    print("PASS native support report recognizes the advertised community radio targets")
end
do
    local support = path("GTD-support.txt")
    local sourceValue, rawExit, write = tx.getSourceValue, tx.EVT_EXIT_BREAK, tx.io.write
    local failInput = false
    tx.getSourceValue = function(index)
        if failInput then error("not enough memory") end
        return sourceValue(index)
    end
    internal, external, labels, disk = 0, 0, {}, {}
    local tool = loadTool("GrandTheftDrone.lua", true)
    tick(tool)
    local ready = disk[support]
    failInput = true
    tick(tool)
    assert(labels["The game stopped."] and disk[support] == ready)
    tx.EVT_EXIT_BREAK = 91
    assert(tick(tool, tx.EVT_EXIT_BREAK) == 1 and disk[support] == ready,
        "The physical RTN release must win over delayed reporting after a memory fault")
    failInput = false
    tool = loadTool("GrandTheftDrone.lua", true)
    tick(tool)
    failInput = true
    tick(tool)
    tx.io.write = function() error("Storage write failed") end
    micros = micros+100
    assert(tick(tool) == 0 and tick(tool, tx.EVT_EXIT_BREAK) == 1)
    tx.getSourceValue, tx.EVT_EXIT_BREAK, tx.io.write, labels, disk = sourceValue, rawExit, write, {}, {}
    print("PASS physical RTN exits memory faults before reporting and after a report write error")
end
do
    local support = path("GTD-support.txt")
    local sourceValue, write = tx.getSourceValue, tx.io.write
    local missing, reports = false, 0
    tx.getSourceValue = function(index)
        if missing and index == ids.ele then return nil end
        return sourceValue(index)
    end
    tx.io.write = function(name, data)
        if name == support then reports = reports+1 end
        write(name, data)
    end
    local tool = loadTool("GrandTheftDrone.lua")
    local function field(name, value)
        return string.find(disk[support], "\n" .. name .. "=" .. value .. "\n", 1, true)
    end
    assert(field("action_key", "ok") and field("action_switch", "none") and field("action_momentary", "SF"))
    assert(field("launch_binding", "SD") and field("launch_mode", "maintained") and field("map_binding", "SC"))
    assert(field("puzzle_input", "sa_sd_ends") and field("missing_axes", "none"))
    local unchanged = reports
    values[ids.ail] = 915
    tick(tool)
    assert(reports == unchanged and not string.find(disk[support], "915", 1, true))
    missing = true
    tick(tool)
    assert(reports == unchanged+1 and field("controls", "axes_missing") and field("missing_axes", "ELE"))
    tick(tool)
    assert(reports == unchanged+1)
    missing = false
    tick(tool)
    assert(reports == unchanged+2 and field("controls", "available") and field("missing_axes", "none"))
    tx.getSourceValue, tx.io.write, labels, disk, values = sourceValue, write, {}, {}, {}
    print("PASS support names effective TX-15 controls and writes only when input availability changes")
end
local function showCover(tool)
    for _ = 1, fullSceneTicks do tick(tool) end
end
local function finishOpeningCue(tool)
    micros = micros+420
    assert(tick(tool) == 0)
    assert(tick(tool) == 0)
end
local function compactShown(report, asset)
    local line = string.match(report or "", asset .. "%.gtr  ([^\n]+)")
    return line and string.find(string.lower(line), "rendered", 1, true)
        and string.find(line, "illustration", 1, true)
end
local function exactPortraitShown(report, asset)
    local line = string.match(report or "", asset .. "%.gtr  ([^\n]+)")
    return line and string.find(line, "156x162 portrait pixels", 1, true)
end

for index, spec in ipairs({ { 5, 0 }, { 0, 5 }, { 0 } }) do
    internal, external = spec[1], spec[2]
    labels, bitmaps = {}, {}
    local tool = loadTool("GrandTheftDrone.lua", true)
    showCover(tool)
    assert(bitmaps[path("boot_band_0.bmp")] and not labels["RF CHECK FAILED"] and not labels["Start game"],
        "Show the cover first even when radio output is enabled or unverified.")
    if index == 1 then micros = micros+405 end
    assert(tick(tool, index ~= 1 and tx.EVT_VIRTUAL_ENTER or nil) == 0)
    assert(labels["RF CHECK FAILED"] and labels["Internal RF"] and labels["External RF"]
        and labels["Your USB Joystick model works with both modules off."] and labels["Exit to EdgeTX"])
    assert(labels[spec[2] == nil and "Could not verify both RF modules are off." or "An RF module is enabled."])
    assert(disk[path("gtd-a.sav")] == nil and disk[path("gtd-b.sav")] == nil and not disk[path("gtd-save.key")])
    assert(tick(tool, tx.EVT_VIRTUAL_EXIT) == 1)
end
bitmaps = nil

do
    local badCopy = path("gtd-a.sealed")
    internal, external, disk, labels = 5, 0, { [badCopy] = "Invalid sealed save" }, {}
    local unsafe = loadTool("GrandTheftDrone.lua", true)
    showCover(unsafe)
    tick(unsafe, tx.EVT_VIRTUAL_ENTER)
    assert(labels["RF CHECK FAILED"] and not labels["FAA INTERCEPT"] and not labels["Start game"],
        "The RF gate takes priority over the save warning after the cover.")
    assert(tick(unsafe, tx.EVT_VIRTUAL_EXIT) == 1)

    labels, bitmaps = {}, {}
    local safe = loadTool("GrandTheftDrone.lua", true)
    showCover(safe)
    assert(bitmaps[path("boot_band_0.bmp")] and not labels["FAA INTERCEPT"])
    internal = 0
    tick(safe, tx.EVT_VIRTUAL_ENTER)
    tick(safe)
    local warningAt = micros
    assert(labels["FAA INTERCEPT"] and not labels["Fictional warning. Nothing was sent."]
        and labels["Enabling WiFi Access Point"] and not labels["Decline to comment"]
        and not labels["RF CHECK FAILED"] and not labels["Start game"],
        "Recheck the radio now and present the save warning directly after the cover.")
    showCover(safe)
    assertBands("faa_intercept", 480, 320, 0, 0, 100)
    for i, status in ipairs({ "Connecting to FAA ...", "Uploading incident report to FAA",
        "Upload done - disabling access point", "Wiping local logs", "FAA incident report uploaded successfully" }) do
        labels, bitmaps, micros = {}, {}, warningAt+i*200
        tick(safe, tx.EVT_VIRTUAL_ENTER)
        assert(labels[status] and not labels["Start game"] and next(bitmaps) == nil, status)
        labels = {}
        tick(safe, tx.EVT_VIRTUAL_EXIT)
        assert(next(labels) == nil, "Early RTN must leave the retained warning in place")
    end
    micros = warningAt+1201
    tick(safe, tx.EVT_VIRTUAL_ENTER)
    assert(not labels["Start game"], "Action cannot dismiss a completed warning")
    tick(safe, tx.EVT_VIRTUAL_EXIT)
    assert(labels["Start game"] and not labels["SAVE SLOTS"])
    enterGame(safe)
    assert(labels["Save could not be verified. Choose another slot."] and disk[badCopy] == "Invalid sealed save")
    disk, labels, bitmaps = {}, {}, nil
    print("PASS warning follows the cover, retains each two-second stage, ignores skips, and leaves a rejected save locked")
end

do
    local budget = coldBudget
    local preview = path("preview_faa_intercept.gtr")
    coldBudget, internal, external = 109*1024, 0, 0
    for _, damaged in ipairs({ false, true }) do
        disk, labels, bitmaps = { [path("gtd-a.sealed")] = "Invalid sealed save" }, {}, {}
        if damaged then disk[preview] = "invalid FAA intercept preview" end
        local tool = loadTool("GrandTheftDrone.lua", true)
        showCover(tool)
        labels = {}
        tick(tool, tx.EVT_VIRTUAL_ENTER)
        finishOpeningCue(tool)
        assert(labels["FAA INTERCEPT"] and labels["Enabling WiFi Access Point"] and not labels["Loading artwork..."],
            "Keep the warning and console status visible while preparing the compact preview")
        if not damaged then
            showCover(tool)
            assert(compactShown(disk[path("gtd-image.log")], "faa_intercept"))
        end
        labels = {}
        micros = micros+1201
        tick(tool, tx.EVT_VIRTUAL_EXIT)
        showCover(tool)
        assert(labels["Start game"] and not labels["FAA INTERCEPT"] and next(bitmaps) == nil,
            "Low memory must allow leaving the warning without native bitmap calls")
    end
    disk, labels, bitmaps, coldBudget = {}, {}, nil, budget
    print("PASS low-memory FAA warning holds and releases through RTN even with damaged artwork")
end

do
    local sys = tx.EVT_SYS_BREAK
    tx.EVT_SYS_BREAK = 98
    local copyA, marker = "gtd-a.sealed", "gtd-high.auth"
    local keyfile = "GTDKEY1 I\n" .. string.rep("45", 32) .. "\n"
    local key = assert(Auth.readKey({}, keyfile))
    local state = Save.defaults(downtown)
    state.cash, state.story, state.whoop = 321, 5, 1
    disk = { [path(Auth.keyFile)] = keyfile }
    local seed = Save.new({ authenticatedSaves = true,
        read = function(name) return disk[path(name)] end,
        write = function(name, data) disk[path(name)] = data; return true end,
    }, downtown)
    seed.seq = 35
    assert(seed:write(state))
    disk[path(copyA)], disk[path(marker)] = "Invalid sealed save", Auth.seal(key, marker, "37")
    labels = {}
    local tool = loadTool("GrandTheftDrone.lua")
    assert(labels["FAA INTERCEPT"] and labels["A verified backup is available."])
    assert(tick(tool, tx.EVT_SYS_BREAK) == 0 and not disk[path("gtd-recovery.auth")])
    micros = micros+1201
    assert(tick(tool) == 0 and disk[path("gtd-recovery.auth")])
    assert(tick(tool, tx.EVT_SYS_BREAK) == 1)
    assert(disk[path(copyA)] == "Invalid sealed save" and saved().state.cash == 321)
    labels = {}
    local reboot = loadTool("GrandTheftDrone.lua")
    assert(labels.Continue and not labels["FAA INTERCEPT"])
    enterGame(reboot)
    assert(labels["$321 0 SUBS"] and saved().state.cash == 321 and not saved().integrityIssue)
    tx.EVT_SYS_BREAK, disk, labels = sys, {}, {}
    print("PASS SYS closes the finished warning and the authenticated backup survives a reboot")
end

do
    local marker, report = path("gtd-opening.seen"), path("gtd-image.log")
    local open, bitmapReads = tx.Bitmap.open, 0
    tx.Bitmap.open = function(...)
        bitmapReads = bitmapReads+1
        return open(...)
    end
    mockOpeningSeen, internal, external = false, 0, 0
    coldBudget = 109*1024
    disk[path("preview_opening_street.gtr")] = "invalid opening preview"

    local audioBefore, themesBefore = audio, themeCues
    local tool = loadTool("GrandTheftDrone.lua", true)
    local titles = { "Welcome to LiPo City", "Every block has a line.", "Find your crew.", "Presented by Variable Gravity" }
    for index, scene in ipairs({ "city", "street", "pilots", "drones" }) do
        local shown
        for _ = 1, 15 do
            if scene == "street" then
                shown = labels["Every block has a line."] and string.find(disk[report], "opening_street.gtr  Illustration unavailable", 1, true)
            else shown = compactShown(disk[report], "opening_" .. scene) end
            if shown then break end
            assert(tick(tool) == 0 and not labels["The game stopped."])
            assert(index == 1 or not labels["Loading artwork..."], "A later opening shot must never show the loading glyph")
        end
        assert(shown and audio == audioBefore and not disk[marker], "Native opening did not show " .. scene .. " silently")
        assert(labels[titles[index]])
        labels, rectangles = {}, {}
        for _ = 1, 25 do assert(tick(tool) == 0) end
        micros = micros+185
        assert(tick(tool) == 0 and audio == audioBefore and not disk[marker], "Hold each opening shot for three seconds")
        assert(next(labels) == nil and #rectangles == 0, "Preloading must leave the last visible LCD frame untouched")
        micros = micros+20
        assert(tick(tool) == 0 and not labels["Loading artwork..."])
        rectangles = nil
    end
    for _ = 1, 12 do assert(tick(tool) == 0) end
    assert(disk[marker] == "GTD OPENING 1\n" and themeCues == themesBefore+1 and bitmapReads == 0)
    assert(compactShown(disk[report], "boot"))

    local restart = loadTool("GrandTheftDrone.lua")
    assert(labels["Start game"] and themeCues == themesBefore+2 and bitmapReads == 0)
    assert(tick(restart, tx.EVT_VIRTUAL_EXIT) == 1)

    disk, labels = {}, {}
    local skipped = loadTool("GrandTheftDrone.lua", true)
    showCover(skipped)
    assert(tick(skipped, tx.EVT_VIRTUAL_EXIT) == 0 and disk[marker] == "GTD OPENING 1\n")
    assert(not labels["Start game"], "Opening skip must leave the ordinary splash in place")

    disk, labels, internal = {}, {}, 5
    local unsafe = loadTool("GrandTheftDrone.lua", true)
    showCover(unsafe)
    assert(not disk[marker] and compactShown(disk[report], "boot"))
    assert(tick(unsafe, tx.EVT_VIRTUAL_ENTER) == 0)
    showCover(unsafe)
    assert(labels["RF CHECK FAILED"])
    assert(not disk[marker] and not string.find(disk[report], "opening_city", 1, true))

    tx.Bitmap.open, mockOpeningSeen, internal = open, true, 0
    coldBudget, disk, labels = 802*1024, {}, {}
    print("PASS compact native opening preloads between visible frames, stays silent, and preserves recovery, skip and RF")
end

do
    local artReport = path("gtd-image.log")
    mockOpeningSeen, disk, labels, bitmaps = false, {}, {}, {}
    local themesBefore = themeCues
    local opening = loadTool("GrandTheftDrone.lua", true)
    for _, scene in ipairs({ "city", "street", "pilots", "drones" }) do
        local name = "opening_" .. scene
        showCover(opening)
        assertBands(name, 480, 320, 0, 0, 100)
        assert(string.find(disk[artReport] or "", name .. ".bmp  Rendered 480x320", 1, true))
        assert(themeCues == themesBefore, "The montage should stay silent")
        labels, rectangles = {}, {}
        tick(opening)
        assert(next(labels) == nil and #rectangles == 0, "Full native art must start loading over the retained shot")
        micros = micros+305
        tick(opening)
        assert(not labels["Loading artwork..."], "A slow next shot must hold the last picture, even after its dwell ends")
        rectangles = nil
    end
    showCover(opening)
    assertBands("boot", 480, 320, 0, 0, 100)
    assert(themeCues == themesBefore+1)
    finishOpeningCue(opening)
    showCover(opening)
    assertBands("rooftop_menu", 480, 320, 0, 0, 100)
    labels, rectangles = {}, {}
    tick(opening, tx.EVT_VIRTUAL_ENTER)
    assert(next(labels) == nil and #rectangles == 0, "The rooftop menu must stay visible while slot artwork prepares")
    tick(opening, tx.EVT_VIRTUAL_ENTER)
    assert(not labels.PILOT, "The previous frame must not accept a choice reserved for an unseen screen")
    showCover(opening)
    assert(labels["SAVE SLOTS"] and not labels["Loading artwork..."])
    labels, rectangles = {}, {}
    checkNativeBoundary(opening, tx.EVT_VIRTUAL_ENTER, true)
    assert(next(labels) == nil and #rectangles == 0, "The slot screen must stay visible while the pilot portrait prepares")
    showCover(opening)
    assert(labels.PILOT and not labels["Loading artwork..."])
    rectangles = nil
    mockOpeningSeen, disk, labels, bitmaps = true, {}, {}, nil
    print("PASS seamless full-resolution TX-15 montage, cover, title, slots and first pilot card at 1:1")
end

do
    local stock = tx.io
    local a, b = "/MODELS/model1.yml", "/MODELS/model6.yml"
    local header = 'semver: 2.12.0\nheader:\n  name: '
    local content = {
        [a] = header .. 'Flight Model\nusbJoystickIfMode: JOYSTICK\nmoduleData:\n  0:\n    type: TYPE_CROSSFIRE\n',
        [b] = header .. '"USB Joystick"\nusbJoystickIfMode: JOYSTICK\n',
    }
    local function directory(pathname)
        assert(pathname == "/MODELS")
        local order = { "model1.yml", "model6.yml" }
        local index = 0
        return function() index = index+1; return order[index] end
    end
    tx.dir = directory
    tx.fstat = function(name) return { size = #assert(content[name]), attrib = 0 } end
    tx.io = {
        open = function(name, mode)
            if content[name] then assert(mode == "r"); return { data = content[name], offset = 0 } end
            return stock.open(name, mode)
        end,
        read = function(file, count)
            if type(file) == "table" then return string.sub(file.data, file.offset+1, file.offset+count) end
            return stock.read(file, count)
        end,
        seek = function(file, offset) file.offset = offset; return 0 end,
        close = stock.close, write = stock.write,
    }
    internal, external, labels, disk, bitmaps = 5, 0, {}, {}, {}
    local blocked = loadTool("GrandTheftDrone.lua", true)
    tick(blocked)
    local physicalExit = tx.EVT_EXIT_BREAK
    tx.EVT_EXIT_BREAK = 91
    assert(tick(blocked, tx.EVT_EXIT_BREAK) == 1, "Physical RTN must exit an unsafe radio before the cover finishes.")
    tx.EVT_EXIT_BREAK = physicalExit

    blocked = loadTool("GrandTheftDrone.lua", true)
    showCover(blocked)
    tick(blocked, tx.EVT_VIRTUAL_ENTER)
    assert(labels["RF CHECK FAILED"] and labels["Exit to EdgeTX"] and not labels["USB Joystick"])
    assert(tick(blocked, tx.EVT_VIRTUAL_EXIT) == 1, "RTN must work before the card finishes loading")

    disk[path("gtd-image.log")] = nil
    blocked = loadTool("GrandTheftDrone.lua", true)
    showCover(blocked)
    tick(blocked, tx.EVT_VIRTUAL_ENTER)
    showCover(blocked)
    assertBands("rf_warning", 480, 320, 0, 0, 100)
    assert(labels["Select this model in EdgeTX"] and labels["USB Joystick"] and labels["Exit to EdgeTX"])
    assert(not string.find(disk[path("GTD-support.txt")], "USB Joystick", 1, true))
    tick(blocked, tx.EVT_VIRTUAL_ENTER)
    assert(not labels["Start game"], "A suggestion must leave the RF gate active")
    assert(tick(blocked, tx.EVT_VIRTUAL_EXIT) == 1)

    labels, disk, bitmaps, sceneReads, coldBudget = {}, {}, {}, {}, 145*1024
    blocked = loadTool("GrandTheftDrone.lua", true)
    showCover(blocked)
    tick(blocked, tx.EVT_VIRTUAL_ENTER)
    for _ = 1, 18 do tick(blocked) end
    assert(labels["USB Joystick"] and labels["Exit to EdgeTX"] and next(sceneReads) == nil)
    assert(tick(blocked, tx.EVT_VIRTUAL_EXIT) == 1, "RTN must work with the bitmap guard active")
    tx.io, tx.dir, tx.fstat = stock, nil, nil
    labels, disk, bitmaps, sceneReads, coldBudget = {}, {}, nil, nil, 802*1024
    print("PASS RF artwork and model suggestion remain safe to exit during scanning and below the bitmap budget")
end

do
    local template = "/TEMPLATES/EdgeTX Games/EdgeTX Games.yml"
    local templateHint = "New Model > EdgeTX Games"
    local originalWrite = tx.io.write
    local originalRadio, originalMode = radio, tx.getStickMode
    local file = assert(io.open(dir .. "../.." .. template, "rb"))
    local size = file:seek("end")
    file:close()
    local probes = 0
    tx.fstat = function(name)
        assert(name == template)
        probes = probes+1
        return { size = size, attrib = 0 }
    end
    tx.io.write = function(name, data)
        assert(string.match(name, "^/SCRIPTS/GTD/"), "GTD must never modify model storage")
        return originalWrite(name, data)
    end
    for _, fixture in ipairs({ { "tx15", 2, true }, { "tx15", 1, false }, { "tx16smk3", 2, false } }) do
        local target, stickMode, showTemplate = table.unpack(fixture)
        radio, internal, external, labels, disk = target, 5, 0, {}, {}
        tx.getStickMode = function() return stickMode end
        local before = probes
        local blocked = loadTool("GrandTheftDrone.lua", true)
        showCover(blocked)
        tick(blocked, tx.EVT_VIRTUAL_ENTER)
        assert(labels["RF CHECK FAILED"] and not labels["Start game"])
        assert((labels[templateHint] == true) == showTemplate and (probes > before) == showTemplate, target)
        assert(tick(blocked, tx.EVT_VIRTUAL_EXIT) == 1)
    end
    radio, tx.getStickMode = originalRadio, originalMode
    tx.fstat, tx.io.write, labels, disk = nil, originalWrite, {}, {}
    print("PASS the RF gate suggests the shared model only on a Mode 2 TX-15, with no model writes or bypass")
end

do
    local bitmapOpen, terrainReads, compactReads = tx.Bitmap.open, 0, 0
    tx.Bitmap.open = function(filename)
        if string.match(filename, "^/SCRIPTS/GTD/g%d+_%d+%.png$") then terrainReads = terrainReads+1 end
        if string.match(filename, "^/SCRIPTS/GTD/g%d+_%d+_sd%.png$") then compactReads = compactReads+1 end
        return bitmapOpen(filename)
    end
    internal, external, labels, disk, coldBudget = 0, 0, {}, {}, 200*1024
    local state = Save.defaults(downtown)
    state.story, state.whoop = 5, 1
    seedLegacy(state, 1)
    local tool = loadTool("GrandTheftDrone.lua")
    enterGame(tool)
    for _ = 1, 12 do tick(tool) end
    assert(terrainReads == 0 and compactReads > 0 and labels["$50 0 SUBS"] and not labels.Pause,
        "Use compact native terrain when the regular tile exceeds the decode budget")
    tx.Bitmap.open, labels, disk, coldBudget = bitmapOpen, {}, {}, 802*1024
    print("PASS world terrain uses compact tiles below the regular decode budget")
end

do
    local state = Save.defaults(downtown)
    state.story, state.whoop, state.controlCardsSeen = 5, 1, 1
    values = { [ids.thr] = -1024, [ids.sd] = -1024 }
    seedLegacy(state, 1)
    local tool = loadTool("GrandTheftDrone.lua")
    enterGame(tool)
    values[ids.sd] = 1024
    tick(tool)
    assert(showingFlight())

    local nativeOpen, reads, lastRead, compact = tx.Bitmap.open, 0, -3, false
    tx.Bitmap.open = function(filename)
        reads = reads+1
        if string.match(filename, "/g%d+_%d+_sd%.png$") then compact = true end
        return nativeOpen(filename)
    end
    values[ids.ail] = 1024
    for frame = 1, 60 do
        reads = 0
        tick(tool)
        if reads > 0 then
            assert(reads == 1 and frame-lastRead >= 3, "Space flight texture decodes across rendered frames.")
            lastRead = frame
        end
    end
    tx.Bitmap.open, labels, disk, values = nativeOpen, {}, {}, {}
    assert(compact, "Expose new compact terrain while continuing to fly.")
    print("PASS native flight spreads new bitmap decodes across frames and uses compact terrain")
end

do
    local state = Save.defaults(downtown)
    state.story, state.whoop, state.controlCardsSeen, state.music = 5, 1, 1, 0
    disk, values, labels = {}, { [ids.thr] = -1024, [ids.sd] = -1024 }, {}
    seedLegacy(state, 1)
    texturePool = { resident = 0, peak = 0 }
    local tool = loadTool("GrandTheftDrone.lua")
    enterGame(tool)
    values[ids.sd] = 1024
    for _ = 1, 325 do tick(tool) end
    assert(labels["BATT 100%"] and texturePool.resident > 0)
    local write, residentAtSave = tx.io.write
    tx.io.write = function(name, data)
        if name == path("gtd-a.sealed") or name == path("gtd-b.sealed") then
            residentAtSave = texturePool.resident
        end
        write(name, data)
    end
    values[ids.sd] = -1024
    for _ = 1, 60 do
        coldBudget = texturePool.resident+190*1024
        tick(tool)
        if residentAtSave then break end
    end
    assert(residentAtSave == 0 and saved().state.clips == 1,
        "Release flight art before saving a landed clip with little memory left.")
    tx.io.write, texturePool, coldBudget = write, nil, 802*1024
    disk, values, labels = {}, {}, {}
    print("PASS constrained native landing releases world textures before saving the flight")
end

do
    local state = Save.defaults(downtown)
    state.story, state.whoop, state.inside, state.mallWins, state.faaCard = 5, 1, 2, 1, 1
    state.x, state.y = table.unpack(downtown.mallInterior.pad)
    seedLegacy(state, 1)
    texturePool = { resident = 0, peak = 0 }
    local tool = loadTool("GrandTheftDrone.lua")
    enterGame(tool)
    showCover(tool)
    assert(labels["NEW FACTION"] and texturePool.resident == 0,
        "The painted FAA portrait must not retain decoded strips")
    local nativeOpen, opened = tx.Bitmap.open, {}
    tx.Bitmap.open = function(filename)
        opened[#opened+1] = filename
        return nativeOpen(filename)
    end
    tick(tool, tx.EVT_VIRTUAL_ENTER)
    assert(saved().state.faaCard == 0 and texturePool.resident == 0 and #opened == 0)
    local firstTile
    for frame = 1, 5 do
        opened = {}
        tick(tool)
        if #opened ~= 0 then
            assert(not firstTile and frame >= 3 and #opened == 1 and string.match(opened[1], "/m%d+_%d+%.png$"),
                "Healthy memory should resume the full Red Tag floor one tile at a time.")
            firstTile = frame
        end
    end
    assert(firstTile, "Red Tag's full floor must recover after the checkpoint and first room paint")
    for _ = 1, 24 do
        opened = {}
        tick(tool)
        assert(#opened <= 3, "Keep a shared per-frame ceiling after the recovery window ends.")
    end
    tx.Bitmap.open, texturePool = nativeOpen, nil
    disk, values, labels = {}, {}, {}
    print("PASS native FAA card releases its textures and resumes detailed Red Tag scenery gradually")
end

do
    internal, external, disk, labels = 0, 0, {}, {}
    local before = themeCues
    local fresh = loadTool("GrandTheftDrone.lua")
    assert(themeCues == before+1, "Fresh installations play one opening cue.")
    tick(fresh, tx.EVT_TOUCH_TAP, { x = 280, y = 224 })
    assert(labels["ABOUT"] and labels.DefyGravityFPV and labels["CONTRIBUTING.md"], "Find About on the title menu.")
    labels = {}
    tick(fresh, tx.EVT_VIRTUAL_EXIT)
    assert(labels["Start game"] and labels.About)
    openDiagnosticsFromTitle(fresh)
    tick(fresh, tx.EVT_VIRTUAL_ENTER)
    assert(disk[path("diagnostic.txt")] == "Grand Theft Drone I/O test\n")
    assert(labels["Storage passed. Check for the sound and vibration."])
    tick(fresh, tx.EVT_VIRTUAL_NEXT)
    tick(fresh, tx.EVT_VIRTUAL_NEXT)
    tick(fresh, tx.EVT_VIRTUAL_ENTER)
    local previousUsage, previousBudget = tx.getUsage, coldBudget
    tx.getUsage, coldBudget = function() return 21 end, 320*1024
    tick(fresh, tx.EVT_VIRTUAL_ENTER)
    tick(fresh)
    tx.getUsage, coldBudget = function() return 46 end, 285*1024
    tick(fresh)
    tx.getUsage, coldBudget = previousUsage, previousBudget
    labels = {}
    tick(fresh, tx.EVT_VIRTUAL_EXIT)
    assert(labels["Peak Lua budget 46%   Min free 285 KB   Max gap 40 ms"],
        "The benchmark must retain the frame gap, peak instructions, and memory low-water mark from the test run.")
    assert(not disk[path("gtd-a.sealed")] and not disk[path("gtd-b.sealed")])
    tick(fresh, tx.EVT_VIRTUAL_EXIT)
    micros = micros+600
    tick(fresh, tx.EVT_VIRTUAL_EXIT)
    labels = {}
    tick(fresh, tx.EVT_VIRTUAL_EXIT)
    assert(labels["Start game"] and labels.About)
    assert(themeCues == before+1, "Returning to the title later must not play the opening cue again.")
    local muted = Save.defaults(downtown)
    muted.music = 0
    seedLegacy(muted, 49)
    loadTool("GrandTheftDrone.lua")
    assert(themeCues == before+1, "A persisted music-off preference stays off.")
    disk, labels = {}, {}
    print("PASS built-in support and storage test, one opening cue, and saved music preference")
end

do
    disk, labels, values = {}, {}, {}
    local tool = loadTool("GrandTheftDrone.lua")
    openDiagnosticsFromTitle(tool)
    assert(labels["Measure radio performance"])
    local open, read, bitmap = tx.io.open, tx.io.read, tx.Bitmap.open
    tx.io.open = function(name, mode)
        local file = mode == "r" and string.match(name, "^/SCRIPTS/GTD/(venue_[%w_]+_band_%d+%.bmp)$")
        if not file then return open(name, mode) end
        micros = micros+1
        return io.open(dir .. "../GTD/" .. file, "rb")
    end
    tx.io.read = function(handle, count)
        if type(handle) == "userdata" then micros = micros+2 end
        return read(handle, count)
    end
    tx.Bitmap.open = function(name)
        if string.match(name, "/venue_[%w_]+_band_") then micros = micros+5 end
        return bitmap(name)
    end
    local result = path("GTD-calibration.txt")
    local target = { x = 170, y = 241 }
    tick(tool, tx.EVT_TOUCH_TAP, target)
    tick(tool)
    labels = {}
    assert(tick(tool, tx.EVT_VIRTUAL_EXIT) == 0 and labels["DIAGNOSTICS"] and not disk[result],
        "RTN must close the active calibration without publishing a partial report")
    tick(tool, tx.EVT_TOUCH_TAP, target)
    labels = {}
    for _ = 1, 300 do
        assert(tick(tool) == 0)
        if disk[result] then break end
    end
    local report = assert(disk[result], "Calibration should write its measurements")
    assert(labels["GTD-calibration.txt"] and string.find(report, "GTD CALIBRATION 1", 1, true)
        and string.find(report, "radio=TX-15", 1, true)
        and string.find(report, "sd_read_operations=16\n", 1, true)
        and string.find(report, "sd_open_read_close_operations=24\n", 1, true)
        and string.find(report, "bitmap_read_decode_successes=3\n", 1, true))
    assert(not disk[path("gtd-a.sealed")] and not disk[path("gtd-save.key")])
    tx.io.open, tx.io.read, tx.Bitmap.open = open, read, bitmap
    disk, labels = {}, {}
    print("PASS opt-in TX-15 hardware calibration can be canceled or saved without opening a slot")
end

do
    local first, second = Save.defaults(downtown), Save.defaults(downtown)
    first.music, second.music, second.story, second.inside = 0, 1, 5, 6
    local x, y, width, depth = table.unpack(downtown.beerInterior.jukebox)
    second.x, second.y = x+width//2, y+depth+17
    local firstFile, secondFile = path("gtd-a.sav"), path("gtd-2-a.sav")
    local firstData, secondData = campaignFixture(first, 51), campaignFixture(second, 52)
    disk, labels, values = { [firstFile] = firstData, [secondFile] = secondData }, {}, {}
    local before = themeCues
    local function toggleTitleMusic(tool)
        labels = {}
        tick(tool, tx.EVT_TOUCH_TAP, { x = 380, y = 144 })
        assert(labels["SETTINGS"] and labels["Music"])
        for _ = 1, 3 do tick(tool, tx.EVT_VIRTUAL_NEXT) end
        tapSF(tool)
        assert(disk[path("gtd-settings.cfg")])
        assert(disk[firstFile] == firstData and disk[secondFile] == secondData)
        assert(not disk[path("gtd-save.key")] and not disk[path("gtd-a.sealed")] and not disk[path("gtd-2-a.sealed")],
            "Settings must not create or checkpoint a campaign from the title.")
    end

    local tool = loadTool("GrandTheftDrone.lua")
    assert(themeCues == before, "First legacy slot seeds the opening cue preference before selecting a campaign.")
    toggleTitleMusic(tool)
    tool = loadTool("GrandTheftDrone.lua")
    assert(themeCues == before+1, "The installation-wide setting wins over the older muted campaign on reboot.")
    toggleTitleMusic(tool)
    tool = loadTool("GrandTheftDrone.lua")
    assert(themeCues == before+1, "The installation-wide mute persists on reboot.")
    tick(tool, tx.EVT_VIRTUAL_ENTER)
    showCover(tool)
    tick(tool, tx.EVT_VIRTUAL_NEXT)
    tick(tool, tx.EVT_VIRTUAL_ENTER)
    local jukeboxBefore = jukeboxCues
    labels = {}
    tick(tool)
    assert(labels["OK/SF - Play jukebox"])
    tapSF(tool)
    assert(jukeboxCues == jukeboxBefore, "Loading a legacy slot with Music on must not override the shared mute.")
    disk, labels, values = {}, {}, {}
    print("PASS native title Music writes shared settings only and the mute survives reboot and legacy slot selection")
end

do
    for _, music in ipairs({ 0, 1 }) do
        local count = jukeboxCues
        local bar = Save.defaults(downtown)
        bar.story, bar.inside, bar.music, bar.sound = 5, 6, music, 1-music
        bar.cash = 0
        bar.detail = music -- The sign works with procedural flooring and loaded textures.
        local x, y, width = table.unpack(downtown.beerInterior.jukebox)
        bar.x, bar.y = x+width+17, y+25
        seedLegacy(bar, 50)
        local visit = loadTool("GrandTheftDrone.lua")
        enterGame(visit)
        for _ = 1, 100 do tick(visit) end
        assert(jukeboxCues == count and labels["JUKEBOX"] and labels["OK/SF - Play jukebox"],
            "Standing by the jukebox only shows its action.")
        local cash = saved().state.cash
        if music == 1 then
            disk[path("jukeboxReggae.wav")] = "bad header"
            tapSF(visit)
            assert(jukeboxCues == count and saved().state.cash == cash,
                "Reject unreadable track files without changing the wallet.")
            disk[path("jukeboxReggae.wav")] = nil
        end
        tapSF(visit)
        assert(jukeboxCues == count+music, "The jukebox responds to SF and honors the Music toggle.")
        assert(saved().state.cash == cash)
        tick(visit, tx.EVT_VIRTUAL_ENTER)
        assert(jukeboxCues == count+music and saved().state.cash == cash,
            "A press during playback must not enqueue a second clip.")
        if music == 1 then
            assert(lastJukeboxCue == path("jukeboxReggae.wav"))
            for _, nextTrack in ipairs({ { 315, "jukebox.wav" }, { 165, "jukeboxHipHop.wav" }, { 290, "jukeboxReggae.wav" } }) do
                local previous = jukeboxCues
                for _ = 1, nextTrack[1] do tick(visit) end
                assert(jukeboxCues == previous, "The jukebox must finish silently without looping.")
                tick(visit, tx.EVT_VIRTUAL_ENTER)
                assert(jukeboxCues == previous+1 and lastJukeboxCue == path(nextTrack[2]),
                    "OK starts the next track after the clip finishes.")
                assert(saved().state.cash == cash)
            end
        end
    end
    labels, disk = {}, {}
    print("PASS Beer Goggles jukebox is free at $0, cycles verified tracks and respects Music without autoplay or stacking")
end

if cabinets[1].pack then
    local room, budget = downtown.beerInterior, coldBudget
    local oldFill, recordText = tx.lcd.drawFilledRectangle, tx.lcd.drawText
    local function startCabinet(index, source, action)
        local cabinet = cabinets[index]
        local state = Save.defaults(downtown)
        state.story, state.inside, state.cash = 5, 6, 0
        state.x, state.y = room.arcade[1]+32+(index-1)*room.cabinetPitch, room.arcade[2]+104
        seedLegacy(state, 52)
        arcadeSource, cabinetReads = source, 0
        local tool = loadTool("GrandTheftDrone.lua")
        enterGame(tool)
        local prompt = (action or "OK/SF") .. " - Play " .. cabinet.title
        local playBox, playText
        tx.lcd.drawFilledRectangle = function(x, y, w, h, rgb, opacity)
            if rgb == cabinet.color and y >= tx.LCD_H*0.75 then playBox = { x, y, w, h } end
            oldFill(x, y, w, h, rgb, opacity)
        end
        tx.lcd.drawText = function(x, y, value, flags)
            if value == prompt then
                playText = { x, y, tx.lcd.sizeText(value, flags-import("config").colors.ink) }
            end
            recordText(x, y, value, flags)
        end
        labels = {}
        tick(tool)
        tx.lcd.drawFilledRectangle, tx.lcd.drawText = oldFill, recordText
        assert(cabinetReads == 0 and labels[prompt])
        assert(playBox and playText and playText[1] >= playBox[1] and playText[2] >= playBox[2]
            and playText[1]+playText[3] <= playBox[1]+playBox[3] and playText[2]+playText[4] <= playBox[2]+playBox[4],
            "The play hint needs a highlighted, readable footer box")
        return tool
    end

    for i, cabinet in ipairs(cabinets) do
        if cabinet.pack then
            local tool = startCabinet(i, sourceRoot and i == 2)
            bitmaps = {}
            values[ids.sf] = 1024
            tick(tool)
            values[ids.sf] = 0
            checkNativeBoundary(tool)
            if cabinet.direct then
                assert(cabinetReads == 0, "Show loading before Bad Reflex opens its bytecode")
                tick(tool)
                assert(labels["Loading artwork..."])
                checkNativeBoundary(tool, nil, false)
                assert(cabinetReads == 1)
                tick(tool)
                if cabinet.pack.reflexCheckpoint then
                    checkNativeBoundary(tool, nil, true)
                    tick(tool)
                end
                assert(labels["ONE SIGN STILL SHINES"] and not labels["Free play"])
            else
                assert(cabinetReads == 1)
                tick(tool)
                assert(labels[cabinet.title] and labels["Free play"])
                for _ = 1, 19 do tick(tool) end
                assertBands(cabinet.art .. "_hero", 220, 300, 250, 10, 100)
                bitmaps = {}
                tick(tool)
                assert(not next(bitmaps), "The cabinet hero must stay in the framebuffer after painting.")
                labels = {}
                tick(tool, tx.EVT_VIRTUAL_ENTER)
            end
            for _ = 1, 23 do tick(tool) end
            assert(not labels["Cabinet unavailable."], cabinet.title .. " must draw and advance on native controls")
            checkNativeBoundary(tool, tx.EVT_VIRTUAL_EXIT)
            tick(tool)
            assert(labels["OK/SF - Play " .. cabinet.title] and saved().state.cash == 0)
            bitmaps = nil
        end
    end
    local flappy = cabinets[2].pack
    local field = flappy and flappy.nativeBitmaps and flappy.nativeBitmaps.playfield
    if field then
        local tool = startCabinet(2, false)
        tapSF(tool)
        for _ = 1, fullSceneTicks do tick(tool) end
        assert(labels["Throttle check"] and field[2] == 120 and field[3] == 58 and field[4] == 400)
        local fieldPath, launchPath = path(field[1] .. ".bmp"), path(flappy.sounds.launch .. ".wav")
        local cue = assert(io.open(dir .. "../GTD/" .. flappy.sounds.launch .. ".wav", "rb"))
        local byteRate = string.unpack("<I4", cue:read(44), 29)
        local pcmBytes = cue:seek("end")-44
        cue:close()
        local testDirectory = string.match(arg[0] or "", "^(.*[/\\])") or ""
        local SdBudget = dofile(testDirectory .. "sd_budget.lua")
        local storage = SdBudget.new({ bytesPerSecond = 120*1024, latencyMs = 12, bufferBytes = 2048,
            refillBytes = 1024, pcmBytesPerMs = byteRate/1000 })
        local open, play = tx.Bitmap.open, tx.playFile
        local opens, launch = 0, nil
        tx.Bitmap.open = function(name)
            if name == fieldPath then
                opens = opens+1
                storage:gameIO(micros*10, 120*58*3+54)
                micros = math.ceil(storage.busyUntilMs/10)
            end
            return open(name)
        end
        tx.playFile = function(name)
            if name == launchPath then
                assert(opens == 1)
                launch = micros*10
                storage:startAudio(launch, pcmBytes)
            end
            return play(name)
        end
        bitmaps, coldBudget, texturePool = {}, 109*1024, { resident = 0, peak = 0 }
        values[ids.thr] = 0
        tick(tool, tx.EVT_VIRTUAL_ENTER)
        assert(opens == 0 and not launch, "Release ready art before the skyline read")
        tick(tool)
        assert(opens == 1 and not launch, "Decode the skyline before running simulation or playing its cue")
        for _ = 1, 12 do tick(tool) end
        tx.Bitmap.open, tx.playFile = open, play
        storage:advance(micros*10)
        local painted = assert(bitmaps[fieldPath], "The active cabinet must render the standalone skyline")
        assert(painted[1] == 0 and painted[2] == 48 and painted[3] == 400)
        assert(launch and opens == 1 and storage.audioOverlapMs == 0 and storage.underrunBytes == 0)
        assert(texturePool.resident == 120*58*2 and texturePool.peak == 120*58*6)
        tick(tool, tx.EVT_VIRTUAL_EXIT)
        assert(texturePool.resident == 0, "Release the skyline when leaving the cabinet")
        coldBudget, bitmaps, texturePool = budget, nil, nil
        print("PASS Flappy Drone skyline decodes once at 109 KiB before its cue on the restricted SD budget")
    end
    local tool = startCabinet(1, false)
    coldBudget, labels = 40*1024, {}
    tapSF(tool)
    assert(cabinetReads == 0 and labels["Cabinet unavailable."], "A low heap must leave the bar and its exit usable")
    coldBudget = budget
    tapSF(tool)
    tick(tool, tx.EVT_VIRTUAL_ENTER)
    internal, labels = 1, {}
    for _ = 1, fullSceneTicks*2 do tick(tool) end
    assert(labels["RF CHECK FAILED"] and labels["An RF module is enabled."] and cabinetReads == 1)
    internal = 0

    local oldRadio, oldFirmware, oldMode = radio, firmware, tx.getStickMode
    local oldWidth, oldHeight, oldText = tx.LCD_W, tx.LCD_H, tx.lcd.drawText
    local oldField, oldSwitchInfo = tx.getFieldInfo, tx.getSwitchInfo
    local captured
    observeCabinetInput = function(input) captured = { input.x, input.y, input.throttle } end
    tx.getFieldInfo = function(name)
        local index = ids[string.lower(name)]
        if index and index >= ids.sf then return { id = index, desc = "Switch " .. string.upper(string.sub(name, 2)) } end
    end
    local profiles = {
        { "tx15", "2.12.3", 1, 480, 320, "sf", "ail", "thr", "ele", 1 },
        { "t15h7", "2.12.5", 2, 480, 320, "sf", "ail", "ele", "thr", 2 },
        { "tx16smk3", "2.12.6", 3, 800, 480, "sh", "rud", "thr", "ele", 3 },
        { "gx10", "2.12.6", 4, 320, 240, "sh", "rud", "ele", "thr", 2 },
        { "c14", "2.12.6", false, 480, 272, false, "ail", "ele", "thr", 1 },
    }
    for _, spec in ipairs(profiles) do
        local target, version, stickMode, width, height, spring, rightX, rightY, leftY, index = table.unpack(spec)
        radio, firmware, tx.LCD_W, tx.LCD_H = target, version, width, height
        tx.getStickMode = stickMode and function() return stickMode end or nil
        tx.getSwitchInfo = function(index)
            local kind = (index == ids.sa or index == ids.sb or index == ids.sc or index == ids.sd) and 3 or 2
            if spring and index == ids[spring] then kind = target == "tx16smk3" and 2 or 1 end
            return { type = kind }
        end
        local action = spring and ("OK/" .. string.upper(spring)) or "OK"
        if not cabinets[index].pack then index = 1 end
        local movement = index == 2 and "Left stick up/down - Set height" or "Right stick - Move"
        values, captured = {}, nil
        tool = startCabinet(index, false, action)
        local function press()
            labels = {}
            if spring then
                values[ids[spring]] = 1024
                tick(tool)
                values[ids[spring]] = -1024
                tick(tool)
            else tick(tool, tx.EVT_VIRTUAL_ENTER) end
        end
        if width == 320 then
            tx.lcd.drawText = function(x, y, value, flags)
                if value == movement or value == action .. " - Start" or value == "RTN - Back to bar" then
                    local w, h = tx.lcd.sizeText(value, tx.SMLSIZE)
                    assert(x >= 0 and x+w <= width and y >= 0 and y+h <= height,
                        "A cabinet control hint must fit the small native display")
                end
                oldText(x, y, value, flags)
            end
        end
        press()
        if cabinets[index].direct then
            for _ = 1, fullSceneTicks*2 do tick(tool) end
            assert(cabinetReads == 1, target)
            assert(labels["ONE SIGN STILL SHINES"] and not labels[action .. " - Start"], target)
        else
            assert(cabinetReads == 1, target)
            tick(tool)
            local movementShown = labels[movement]
            for space in string.gmatch(movement, "() ") do
                movementShown = movementShown or labels[string.sub(movement, 1, space-1)]
                    and labels[string.sub(movement, space+1)]
            end
            assert(movementShown and labels[action .. " - Start"] and labels["RTN - Back to bar"], target)
            assert(labels["House scores"], "The house board must be visible on " .. target)
            for _, standing in ipairs(cabinets[index].standings) do
                assert(labels[standing[1]] and labels[tostring(standing[2])],
                    "The complete house board must fit on " .. target)
            end
            press()
            tick(tool)
        end
        tx.lcd.drawText = oldText
        captured = nil
        values[ids[rightX]], values[ids[leftY]] = 1024, 512
        for _ = 1, 3 do
            tick(tool)
            if captured then break end
        end
        assert(captured and captured[1] == 1 and captured[2] == 0 and captured[3] == 0.75,
            target .. " should steer right and read independent left-stick height")
        values[ids[rightX]], values[ids[rightY]], values[ids[leftY]] = 0, 1024, -512
        tick(tool)
        assert(captured[1] == 0 and captured[2] == -1 and captured[3] == 0.25,
            target .. " should steer up on the physical right gimbal")
        values, labels = {}, {}
        if target == "gx10" then
            values[ids.sh] = 1024
            for _ = 1, 18 do tick(tool) end
            values[ids.sh] = -1024
            tick(tool)
            assert(cabinetReads == 1, "Releasing the held action must not reopen the cabinet")
        else
            tick(tool, tx.EVT_VIRTUAL_EXIT)
            tick(tool)
        end
        assert(labels[action .. " - Play " .. cabinets[index].title], target .. " should return to the bar")
    end
    radio, firmware, tx.getStickMode = oldRadio, oldFirmware, oldMode
    tx.LCD_W, tx.LCD_H, tx.getFieldInfo, tx.getSwitchInfo = oldWidth, oldHeight, oldField, oldSwitchInfo
    observeCabinetInput = nil
    coldBudget, arcadeSource, cabinetReads = budget, nil, nil
    labels, disk, values = {}, {}, {}
    print("PASS modeled EdgeTX cabinets load on action, return with RTN, and respect the heap and live RF checks")
    print("PASS cabinet input follows four physical stick modes and the Mode 2 fallback with stock SF, SH and OK actions")
end

if cabinets[3].pack and cabinets[3].pack.reflexCheckpoint and cabinets[3].pack.backdrops then
    local cabinet, bar = cabinets[3], downtown.beerInterior
    local budget = coldBudget
    local testDirectory = string.match(arg[0], "^(.*[/\\])") or ""
    local oldOpen, oldLoad, oldBitmap, oldPlay = tx.io.open, tx.loadScript, tx.Bitmap.open, tx.playFile
    local SdBudget = dofile(testDirectory .. "sd_budget.lua")
    local loadingHint = "Loading artwork...  |  RTN - Back to bar"
    local pcmBytesPerMs
    local function storyCard(key, title, caption, hold)
        local asset = assert(cabinet.pack.sounds["scene-" .. key]) .. ".wav"
        local file = assert(io.open(dir .. "../GTD/" .. asset, "rb"))
        local wave = assert(file:read(44))
        file:close()
        assert(string.sub(wave, 37, 40) == "data")
        local rate = string.unpack("<I4", wave, 29)/1000
        assert(not pcmBytesPerMs or pcmBytesPerMs == rate)
        pcmBytesPerMs = rate
        return { title = title, caption = caption, hold = hold,
            band = path(assert(cabinet.pack.backdrops["story-" .. key])),
            cue = path(asset), bytes = string.unpack("<I4", wave, 41) }
    end
    local openingCards = {
        storyCard("city", "ONE SIGN STILL SHINES", "Every light in town went out. One sign stayed on.", 500),
        storyCard("theft", "THE HERON TOOK IT", "It stole the city's last fuse. Take it back.", 600),
    }
    local lastBossCard = storyCard("sun", "THE FALSE SUN WAKES", "Put the fuse back while the thing is looking.", 600)
    local function atCabinet(audible, cleared)
        local pilot = Save.defaults(downtown)
        pilot.story, pilot.inside, pilot.music, pilot.sound = 5, 6, 0, audible and 1 or 0
        pilot.x, pilot.y = bar.arcade[1]+32+2*bar.cabinetPitch, bar.arcade[2]+104
        labels, disk, values, cabinetReads, arcadeSource = {}, {}, {}, 0, false
        if cleared then
            pilot.arcadeReflexCleared, pilot.arcadeReflexSeed = cleared, 7481
            pilot.arcadeReflex, pilot.arcadeReflexBank = cleared*100, cleared*100
            pilot.venueSeen, pilot.venueSeenMore, pilot.venueSeenMissions = 65535, 65535, 16777215
            local store = { authenticatedSaves = true,
                read = function(name) return disk[path(name)] end,
                write = function(name, data) disk[path(name)] = data; return true end,
                saveEntropy = function() return string.rep("d7", 32) end }
            assert(Save.new(store, downtown):write(pilot))
        else
            seedLegacy(pilot, 52)
        end
        local tool = loadTool("GrandTheftDrone.lua")
        enterGame(tool)
        return tool
    end

    local function replayIntro(slow, audible, laterFight)
        local refillBytes = pcmBytesPerMs*10
        local sd = SdBudget.new {
            bytesPerSecond = 120*1024, latencyMs = 12, refillLatencyMs = 4, pcmBytesPerMs = pcmBytesPerMs,
            refillBytes = refillBytes, bufferBytes = 3*refillBytes,
        }
        local tool = atCabinet(audible, laterFight and 8)
        local pool = { peak = 0, resident = 0 }
        local storyCards = laterFight and { lastBossCard } or openingCards
        local timeline, frameBands, retries, headerReads = {}, 0, 0, 0
        for i = 1, #storyCards do timeline[i] = { bands = 0 } end
        local image = laterFight and cabinet.pack.compactBitmaps["header-sun"] or cabinet.pack.bitmaps["header-heron"]
        local header = path(image[1] .. ".bmp")
        local lastBand = laterFight and "_sd_144.bmp" or "_304.bmp"
        local expectedBands = laterFight and 10 or 20
        local loading, fightAt
        local function storage(bytes, duration)
            sd:gameIO(micros*10, bytes, not slow and 0 or duration)
            micros = math.ceil(sd.busyUntilMs/10)
            sd:advance(micros*10)
        end
        coldBudget, texturePool, bitmaps = 290*1024, pool, {}
        tx.loadScript = function(name, mode)
            local chunk = oldLoad(name, mode)
            -- Measured with the packaged 32-bit Lua loader.
            if name == path(cabinet.pack.file) then coldBudget = coldBudget-(laterFight and 181 or 152)*1024 end
            return chunk
        end
        tx.io.open = function(name, mode)
            if mode == "r" and string.find(name, "_backdrop-story-", 1, true) then storage(35, 45) end
            return oldOpen(name, mode)
        end
        tx.Bitmap.open = function(name)
            for i, card in ipairs(storyCards) do
                if string.sub(name, 1, #card.band) == card.band then
                    frameBands = frameBands+1
                    local w, h = imageSize(name)
                    storage(w*h*3+54)
                    if slow and audible and not laterFight and i == 1 and name == card.band .. "_016.bmp" and retries == 0 then
                        retries = 1
                        return "failed"
                    end
                    timeline[i].bands = timeline[i].bands+1
                end
            end
            if name == header then
                headerReads = headerReads+1
                fightAt = fightAt or micros
                local w, h = imageSize(name)
                storage(w*h*3+54)
            end
            return oldBitmap(name)
        end
        tx.playFile = function(name)
            for i, card in ipairs(storyCards) do
                if name == card.cue then
                    local scene = timeline[i]
                    assert(audible and not scene.cueAt and scene.readyAt and pool.resident == 0,
                        "Play each scene cue once after its final band has been collected")
                    scene.cueAt = micros
                    sd:startAudio(micros*10, card.bytes)
                end
            end
            oldPlay(name)
        end
        assert(tick(tool, tx.EVT_VIRTUAL_ENTER) == 0 and cabinetReads == 0)
        for _ = 1, 650 do
            frameBands, labels, rectangles = 0, {}, {}
            assert(tick(tool) == 0 and not labels["Cabinet unavailable."] and not labels["The game stopped."])
            sd:advance(micros*10)
            assert(frameBands <= 1)
            loading = loading or labels["Loading artwork..."]
            for i, card in ipairs(storyCards) do
                local scene = timeline[i]
                if bitmaps[card.band .. lastBand] and pool.resident == 0 then
                    scene.readyAt = scene.readyAt or micros
                end
                if labels[card.title] then
                    assert(labels[card.caption] and not labels["Loading artwork..."] and not labels["RTN - Back to bar"],
                        "Show the complete story caption without a full-width loading footer")
                    if scene.readyAt then assert(not labels[loadingHint], "Clear the corner hint on the completed card") end
                    for _, rect in ipairs(rectangles) do
                        assert(not (rect[1] == 0 and rect[2] >= 294 and rect[3] == 480),
                            "Keep full-width footer backgrounds clear of the story caption")
                    end
                    scene.startAt = scene.startAt or micros
                end
            end
            if bitmaps[header] then break end
        end
        rectangles = nil
        assert(cabinetReads == 1 and loading and fightAt and bitmaps[header] and retries == (slow and audible and not laterFight and 1 or 0),
            "The authored boss header must paint after the story at the selected heap budget")
        local drawn = bitmaps[header]
        assert(drawn[1] == 241 and drawn[2] == 1 and drawn[3] == (laterFight and 200 or 100))
        assert(pool.resident == image[2]*image[3]*2 and headerReads == 1)
        for i, card in ipairs(storyCards) do
            local scene, nextAt = timeline[i], timeline[i+1] and timeline[i+1].startAt or fightAt
            assert(scene.bands == expectedBands and scene.startAt and scene.readyAt)
            local loadTime, dwell = scene.readyAt-scene.startAt, nextAt-scene.readyAt
            if slow and not laterFight then
                assert(loadTime >= card.hold, "The slow SD replay must exceed the original story hold")
                local expected = audible and card.bytes/pcmBytesPerMs/10 or 60
                assert(dwell >= expected-5 and dwell <= expected+45,
                    string.format("A loaded card must only wait for the read time or cue (%.0f cs; expected %.0f cs)", dwell, expected))
            elseif not laterFight then
                local total = nextAt-scene.startAt
                assert(loadTime < card.hold and total >= card.hold-5 and total <= card.hold+20,
                    "A fast card should keep the original wall-clock reading window")
            end
            assert((scene.cueAt ~= nil) == audible)
        end
        assert(sd.remainingPcmBytes == 0 and sd.underrunBytes == 0 and sd.audioOverlapMs == 0,
            "Story backdrops and boss headers must stay off the SD bus during playback")
        for _ = 1, 10 do
            bitmaps = {}
            tick(tool)
            assert(bitmaps[header] and headerReads == 1, "Reuse the decoded header without repeated SD reads")
        end
        checkNativeBoundary(tool, tx.EVT_VIRTUAL_EXIT, false)
        assert(pool.resident == 0, "Leaving the cabinet must release its images before painting the bar")
        tx.io.open, tx.loadScript, tx.Bitmap.open, tx.playFile = oldOpen, oldLoad, oldBitmap, oldPlay
        coldBudget, texturePool, bitmaps = budget, nil, nil
        tick(tool)
        assert(labels["OK/SF - Play Bad Reflex"])
    end
    replayIntro(false, true)
    replayIntro(true, false)
    replayIntro(true, true)
    local compactHeaders = assert(cabinet.pack.compactBitmaps, "Keep compact Bad Reflex fight headers in the radio package")
    for _, key in ipairs({ "heron", "clerk", "bell", "coat", "conductor", "moon", "moth", "unmaker", "sun" }) do
        local image = assert(compactHeaders["header-" .. key])
        local w, h = imageSize(path(image[1] .. ".bmp"))
        assert(w == 109 and h == 28 and image[4] == 200, "Ship the complete compact header for " .. key)
    end
    replayIntro(true, true, true)
    print("PASS Bad Reflex paints the final boss's authored header at 109 KiB without extra SD reads or audio underruns")

    local streaming = atCabinet(false, 1)
    bitmaps = {}
    local oldText, captionBottom, hintY, hintRight = tx.lcd.drawText
    tx.lcd.drawText = function(x, y, value, flags)
        if value == "Downstairs, the Night Clerk is waiting." then
            local _, height = tx.lcd.sizeText(value, flags)
            captionBottom = y+height
        elseif value == loadingHint then
            hintY, hintRight = y, x+tx.lcd.sizeText(value, flags)
        end
        oldText(x, y, value, flags)
    end
    tick(streaming, tx.EVT_VIRTUAL_ENTER)
    local clerkArt = path(assert(cabinet.pack.backdrops["story-clerk"]))
    local firstBand = clerkArt .. "_000.bmp"
    for _ = 1, 16 do
        if bitmaps[firstBand] then break end
        assert(tick(streaming) == 0)
    end
    tx.lcd.drawText = oldText
    assert(bitmaps[firstBand] and not bitmaps[clerkArt .. "_304.bmp"])
    assert(captionBottom and hintY and hintY >= captionBottom and hintRight >= 448 and hintRight <= 462,
        "Keep the loading and RTN hint in the lower-right margin below the second story line")
    checkNativeBoundary(streaming, tx.EVT_VIRTUAL_EXIT, false)
    tick(streaming)
    assert(labels["OK/SF - Play Bad Reflex"], "RTN must return to the bar during an unfinished story card")
    bitmaps = nil

    local tool = atCabinet(true)
    tx.loadScript = function(name, mode)
        local chunk = oldLoad(name, mode)
        if name ~= path(cabinet.pack.file) then return chunk end
        return function(env)
            local module = chunk(env)
            function module.new() error("simulated failure after loading the module") end
            return module
        end
    end
    tick(tool, tx.EVT_VIRTUAL_ENTER)
    for _ = 1, 6 do tick(tool) end
    assert(cabinetReads == 1 and labels["Cabinet unavailable."] and saved().state.arcadeReflexSeed == 0)
    checkNativeBoundary(tool, tx.EVT_VIRTUAL_EXIT, false)
    tick(tool)
    assert(labels["OK/SF - Play Bad Reflex"], "An unsuccessful launch must return to the bar cleanly")
    tx.loadScript, arcadeSource, cabinetReads, labels, disk, values = oldLoad, nil, nil, {}, {}, {}
    print("PASS Bad Reflex keeps story captions clear, credits artwork loading, isolates both cues, and keeps RTN during loading")
end

if cabinets[3].pack and not cabinets[3].pack.segments then
    local cabinet, bar = cabinets[3], downtown.beerInterior
    local backdrops = assert(cabinet.pack.backdrops)
    local matrix = import("data.bad_reflex_qr").modules
    local oldRadio, oldFirmware, oldWidth, oldHeight, budget = radio, firmware, tx.LCD_W, tx.LCD_H, coldBudget
    local oldRect = tx.lcd.drawFilledRectangle
    for _, profile in ipairs({ { "tx15", "2.12.3", 480, 320, 160*1024 }, { "gx10", "2.12.6", 320, 240, 70*1024 },
        { "gx10", "2.12.6", 320, 240, 24*1024 } }) do
        local available
        radio, firmware, tx.LCD_W, tx.LCD_H, available = table.unpack(profile)
        local state = Save.defaults(downtown)
        state.story, state.inside, state.music = 5, 6, 0
        state.venueSeen, state.venueSeenMore, state.venueSeenMissions = 65535, 65535, 16777215
        state.x, state.y = bar.arcade[1]+32+2*bar.cabinetPitch, bar.arcade[2]+104
        state.arcadeReflexCleared, state.arcadeReflexSeed, state.arcadeReflexBank = 9, 7481, 900
        disk, labels, values = {}, {}, {}
        local store = { authenticatedSaves = true,
            read = function(name) return disk[path(name)] end,
            write = function(name, data) disk[path(name)] = data; return true end,
            saveEntropy = function() return string.rep("d7", 32) end }
        assert(Save.new(store, downtown):write(state))
        cabinetReads, arcadeSource, coldBudget = 0, false, budget
        local tool = loadTool("GrandTheftDrone.lua")
        enterGame(tool)
        local pool = { peak = 0, resident = 0 }
        coldBudget, texturePool, bitmaps, labels = available, pool, {}, {}
        tick(tool, tx.EVT_VIRTUAL_ENTER)
        for _ = 1, fullSceneTicks*2 do tick(tool) end
        local quietZone, finalZone, marks = nil, 0, {}
        tx.lcd.drawFilledRectangle = function(x, y, w, h, color, opacity)
            oldRect(x, y, w, h, color, opacity)
            if color == 0xffffff and w == h and w >= 82 then
                quietZone, finalZone, marks = { x, y, w }, finalZone+1, {}
            elseif color == 0 and quietZone then
                marks[#marks+1] = { x, y, x+w, y+h }
            end
        end
        tick(tool, tx.EVT_VIRTUAL_ENTER)
        for _ = 1, fullSceneTicks*2 do tick(tool) end
        tx.lcd.drawFilledRectangle = oldRect
        assert(cabinetReads == 0 and labels["github.com/DefyGravityFPV/bad-reflex"], "The end cards must use no game segment")
        assert(quietZone and quietZone[3] % (#matrix+8) == 0, "QR modules must snap to whole physical pixels")
        local x, y, width = table.unpack(quietZone)
        local step = width // (#matrix+8)
        for row = -3, #matrix+4 do
            for column = -3, #matrix+4 do
                local px, py = x+(column+3.5)*step, y+(row+3.5)*step
                local black = false
                for _, mark in ipairs(marks) do
                    if px >= mark[1] and px < mark[3] and py >= mark[2] and py < mark[4] then black = true; break end
                end
                local expected = matrix[row] and column >= 1 and string.sub(matrix[row], column, column) == "1"
                assert(black == (expected or false), "The native QR must preserve every module and quiet-zone pixel center")
            end
        end
        if available >= 70*1024 then
            local suffix = available < 160*1024 and "_sd_144.bmp" or "_304.bmp"
            assert(bitmaps[path(assert(backdrops["cabinet-last-fuse"]) .. suffix)])
            assert(bitmaps[path(assert(backdrops["cabinet-standalone"]) .. suffix)])
            assert(finalZone == 1 and pool.resident == 0, "Draw the native QR once after releasing the final art band")
        else
            assert(labels["THE CABINET GOES DARK"] and labels["SCAN FOR THE FULL GAME"] and not next(bitmaps),
                "The QR and complete navigation must survive without an art decode")
        end
        coldBudget, texturePool, bitmaps = budget, nil, nil
        tick(tool, tx.EVT_VIRTUAL_EXIT)
        assert(saved().state.arcadeReflexCleared == 9, "RTN must preserve the Chapter 1 clear")
    end
    radio, firmware, tx.LCD_W, tx.LCD_H, coldBudget = oldRadio, oldFirmware, oldWidth, oldHeight, budget
    arcadeSource, cabinetReads, labels, disk, values = nil, nil, {}, {}, {}
    print("PASS TX15 and compact EdgeTX handoff release art bands and show the QR even without an art decode")
end

if cabinets[3].pack and cabinets[3].pack.segments then
    local cabinet, bar = cabinets[3], downtown.beerInterior
    local pack = cabinet.pack
    local oldRadio, oldFirmware, oldMode = radio, firmware, tx.getStickMode
    local oldWidth, oldHeight, budget = tx.LCD_W, tx.LCD_H, coldBudget
    local oldField, oldSwitch, oldLoad = tx.getFieldInfo, tx.getSwitchInfo, tx.loadScript
    local oldPlay, oldBitmap, oldText = tx.playFile, tx.Bitmap.open, tx.lcd.drawText
    local loads, cues, attempts, pool = {}, {}, {}, { peak = 0, resident = 0 }
    local cabinetPixels = 0
    local tuning = pack.backdrops and pack.backdrops["undertone-lock"]
    radio, firmware, tx.LCD_W, tx.LCD_H = "gx10", "2.12.6", 320, 240
    tx.getStickMode = function() return 2 end
    tx.getFieldInfo = function(name)
        local index = ids[string.lower(name)]
        return index and index >= ids.sf and { id = index, desc = "Switch " .. string.upper(string.sub(name, 2)) }
    end
    tx.getSwitchInfo = function(index)
        if radio == "tx15" then
            return { type = index == ids.sf and 1 or index == ids.se and 2 or 3 }
        end
        return { type = (index == ids.sb or index == ids.sc or index == ids.se or index == ids.sf) and 3 or 1 }
    end
    tx.loadScript = function(name, access)
        if string.match(name, "^/SCRIPTS/GTD/arcade/bad%-reflex%-.+%.lua$") then loads[#loads+1] = name end
        return oldLoad(name, access)
    end
    tx.playFile = function(name)
        cues[name] = (cues[name] or 0)+1
        oldPlay(name)
    end
    tx.Bitmap.open = function(name)
        local cabinetArt = string.find(name, "arcade_bad-reflex_", 1, true)
        local bmp = oldBitmap(name)
        if cabinetArt then
            attempts[name] = (attempts[name] or 0)+1
            if type(bmp) == "table" then cabinetPixels = math.max(cabinetPixels, bmp.w*bmp.h) end
        end
        return bmp
    end
    tx.lcd.drawText = function(x, y, value, flags)
        if value == "CHECK THE SIGNALS" or value == "UNDERTONE LOCK" or value == "SB" or value == "SF"
            or value == "THE BELLS WON'T STOP" or value == "A CITY INSIDE THE FUSE" then
            local w, h = tx.lcd.sizeText(value, flags)
            assert(x >= 0 and x+w <= 320 and y >= 0 and y+h <= 240, value .. " must fit the small native display")
        end
        oldText(x, y, value, flags)
    end

    local function verifyArt(key, drawn)
        local image = assert(pack.bitmaps[key], key)
        local filename = path(image[1] .. ".bmp")
        local w, h = imageSize(filename)
        assert(w == image[2] and h == image[3] and w*h <= 12000, key)
        assert((bitmaps[filename] ~= nil) == drawn, key .. " displayed incorrectly")
        return filename
    end
    local function backdropBand(key, top, compact)
        local stem = assert(pack.backdrops[key], key)
        return path(stem .. (compact and "_sd" or "") .. string.format("_%03d.bmp", top))
    end
    local function verifyBackdrop(key, compact)
        local width, height = compact and 240 or 480, compact and 160 or 320
        for top = 0, height-1, 16 do
            local file = backdropBand(key, top, compact)
            local w, h = imageSize(file)
            assert(w == width and h == math.min(18, height-top), file)
            assert(bitmaps[file] and attempts[file] == 1, "Backdrop bands must paint once: " .. file)
        end
        assert(pool.resident == 0, "A completed backdrop must release all decoded bands.")
    end
    local function verifyCue(key)
        local name = assert(pack.sounds[key], key) .. ".wav"
        assert(cues[path(name)], key .. " did not play on the native entry point")
        local f = assert(io.open(dir .. "../GTD/" .. name, "rb"))
        local header = assert(f:read(44))
        f:close()
        local encoding, channels, _, _, _, bits = string.unpack("<I2I2I4I4I2I2", header, 21)
        assert(string.sub(header, 1, 4) == "RIFF" and string.sub(header, 9, 12) == "WAVE"
            and encoding == 1 and channels == 1 and (bits == 8 or bits == 16), key)
    end
    local function startAt(cleared)
        labels, disk, values = {}, {}, { [ids.sb] = 0, [ids.sc] = 0, [ids.se] = 0, [ids.sf] = 0 }
        coldBudget, texturePool = 300*1024, pool
        local state = Save.defaults(downtown)
        state.story, state.inside, state.sound, state.music = 5, 6, 1, 0
        state.venueSeen, state.venueSeenMore, state.venueSeenMissions = 65535, 65535, 16777215
        state.x, state.y = bar.arcade[1]+32+2*bar.cabinetPitch, bar.arcade[2]+104
        if cleared > 0 then
            state.arcadeReflexCleared, state.arcadeReflexSeed, state.arcadeReflexBank = cleared, 7481, cleared*100
        end
        local store = { authenticatedSaves = true,
            read = function(name) return disk[path(name)] end,
            write = function(name, data) disk[path(name)] = data; return true end,
            saveEntropy = function() return string.rep("d7", 32) end }
        assert(Save.new(store, downtown):write(state))
        assert(Save.new(store, downtown).state.arcadeReflexCleared == cleared)
        cabinetReads, arcadeSource = 0, false
        local tool = loadTool("GrandTheftDrone.lua")
        enterGame(tool)
        labels, loads, cues, attempts, bitmaps = {}, {}, {}, {}, {}
        tick(tool, tx.EVT_VIRTUAL_ENTER)
        tick(tool)
        local expected = cleared == 0 and pack.file or pack.segments.encore.file
        if cleared == 27 then
            assert(cabinetReads == 0 and #loads == 0, "An earned result must not load a simulation segment.")
        else
            assert(cabinetReads == 1 and #loads == 1 and loads[1] == path(expected), "Only the active segment may load")
        end
        assert(not labels["Cabinet unavailable."])
        return tool
    end
    local function exitCabinet(tool, cleared)
        labels = {}
        tick(tool, tx.EVT_VIRTUAL_EXIT)
        assert(labels[(radio == "tx15" and "OK/SF" or "OK/SH") .. " - Play Bad Reflex"],
            "RTN must return to the cabinet in the bar")
        assert(saved().state.arcadeReflexCleared == cleared, "An unfinished encounter must preserve the signed checkpoint")
    end
    local function checkSignals(tool)
        for lane, index in ipairs({ ids.sb, ids.sc, ids.se, ids.sf }) do
            local cue = path(assert(pack.sounds["encore-lane-" .. lane]) .. ".wav")
            values[index], labels = 1024, {}
            tick(tool)
            values[index] = 0
            tick(tool)
            values[index] = 1024
            tick(tool)
            assert(cues[cue] == nil, "Center and held down cannot play an unarmed signal.")
            values[index] = -1024
            tick(tool)
            values[index] = 0
            tick(tool)
            assert(cues[cue] == nil, "Up only arms the signal.")
            values[index] = 1024
            tick(tool)
            for _ = 1, 4 do tick(tool) end
            assert(cues[cue] == 1, "Holding the down switch cannot repeat the signal.")
            verifyCue("encore-lane-" .. lane)
        end
        assert(labels["HEARD"] and labels["SB"] and labels["SF"])
    end
    local function checkTuning(tool)
        assert(labels["UNDERTONE LOCK"])
        for _ = 1, 3 do tick(tool) end
        local switches = { ids.sb, ids.sc, ids.se, ids.sf }
        local function laneCue(lane) return path(assert(pack.sounds["encore-lane-" .. lane]) .. ".wav") end
        local moves = { { ids.ail, -1024 }, { ids.ele, 1024 }, { ids.ail, 1024 }, { ids.ele, -1024 } }
        for _, move in ipairs(moves) do
            values[move[1]] = move[2]
            tick(tool)
            values[move[1]] = 0
            tick(tool)
        end
        for lane = 1, 4 do assert(cues[laneCue(lane)] == nil, "Steering must stay silent.") end
        assert(labels["Start with all four switches fully up."])
        for _, index in ipairs(switches) do values[index] = -1024 end
        tick(tool)
        values[switches[2]] = 1024
        tick(tool)
        assert(labels["Follow the numbered switch order."])
        values[switches[2]] = -1024
        tick(tool)
        for lane, index in ipairs(switches) do
            local key = laneCue(lane)
            local previous = cues[key] or 0
            values[index] = 1024
            tick(tool)
            for _ = 1, 4 do tick(tool) end
            assert(cues[key] == previous + 1, "One down edge delivers one real note")
            values[index], labels = 0, {}
            tick(tool)
            assert(labels["Raise that switch all the way up."], "Center must not complete the step")
            values[index] = -1024
            tick(tool)
            assert(cues[key] == previous + 1, "Up rearms quietly")
        end
        assert(labels["UNDERTONE LOCK OPEN"])
    end

    local tool = startAt(0)
    assert(labels["ONE SIGN STILL SHINES"])
    if pack.backdrops then
        for _ = 1, 22 do tick(tool) end
        verifyBackdrop("story-city")
    else verifyArt("story-city", true) end
    verifyCue("scene-city")
    assert(pool.resident <= 24000, "Only one cabinet bitmap may remain resident")
    exitCabinet(tool, 0)

    tool = startAt(9)
    assert(labels[tuning and "UNDERTONE LOCK" or "CHECK THE SIGNALS"])
    if pack.backdrops then
        for _ = 1, 22 do tick(tool) end
        verifyBackdrop(tuning and "undertone-lock" or "signal-hall")
    end
    if tuning then checkTuning(tool) else checkSignals(tool) end
    for _ = 1, 20 do tick(tool) end
    assert(labels["THE BELLS WON'T STOP"])
    if pack.backdrops then verifyBackdrop("encore-bellmouth")
    else verifyArt("encore-bellmouth", true) end
    verifyCue("encore-bellmouth")
    assert(pool.resident <= 24000)
    for _ = 1, 125 do tick(tool) end
    assert(labels["THE BELLMOUTH"] and not labels["Cabinet unavailable."])
    verifyArt("encore-head-bellmouth", true)
    assert(pool.resident <= 24000)
    exitCabinet(tool, 9)

    tool = startAt(18)
    if tuning then checkTuning(tool) else checkSignals(tool) end
    for _ = 1, 20 do tick(tool) end
    assert(labels["A CITY INSIDE THE FUSE"])
    exitCabinet(tool, 18)

    if tuning then
        radio = "tx15"
        for _, fixture in ipairs({ {9, "THE BELLS WON'T STOP"}, {18, "A CITY INSIDE THE FUSE"} }) do
            tool = startAt(fixture[1])
            assert(labels["UNDERTONE LOCK"] and labels["ACTION TO SKIP TUNING"])
            values[ids.sf] = 1024
            tick(tool)
            values[ids.sf] = -1024
            for _ = 1, 20 do tick(tool) end
            assert(labels[fixture[2]], "A physical SF tap must skip tuning")
            exitCabinet(tool, fixture[1])
        end
        radio = "gx10"
    end

    if pack.backdrops then
        tool = startAt(27)
        for _ = 1, 22 do tick(tool) end
        assert(labels["THE CITY WAKES"] and labels["27 of 27 bosses cleared"], "The ending keeps its live text.")
        verifyBackdrop("finish-dawn")
        exitCabinet(tool, 27)
    end

    local before = collectgarbage("count")
    local faults = pack.backdrops and { "compact", "low-memory", "missing", "bad-size" }
        or { "low-memory", "missing", "bad-size" }
    for _, fault in ipairs(faults) do
        tool = startAt(18)
        assert(labels[tuning and "UNDERTONE LOCK" or "CHECK THE SIGNALS"])
        local filename = pack.backdrops and backdropBand("encore-teeth", 0) or verifyArt("encore-teeth", false)
        if fault == "compact" then coldBudget = 66*1024
        elseif fault == "low-memory" then coldBudget = (pack.backdrops and 12 or 100)*1024
        elseif fault == "missing" then missingBitmaps[filename] = true
        else badHeightBitmap = filename end
        tick(tool, tx.EVT_VIRTUAL_ENTER)
        for _ = 1, 20 do tick(tool) end
        assert(labels["A CITY INSIDE THE FUSE"] and not labels["Cabinet unavailable."])
        if pack.backdrops and fault ~= "low-memory" then verifyBackdrop("encore-teeth", true)
        else verifyArt("encore-teeth", false) end
        verifyCue("encore-teeth")
        assert((attempts[filename] ~= nil) == (fault == "missing" or fault == "bad-size"),
            "Only sufficient heap should admit the full bitmap decode.")
        assert(pool.resident == 0, "A rejected or completed backdrop must leave no bitmap resident.")
        if fault == "low-memory" then
            for _ = 1, 125 do tick(tool) end
            assert(labels["THE CARTOGRAPHER OF TEETH"] and not labels["Cabinet unavailable."])
            verifyArt("encore-head-teeth", false)
        end
        coldBudget, missingBitmaps[filename], badHeightBitmap = 300*1024, nil, nil
        exitCabinet(tool, 18)
        tool = nil
        collectgarbage("collect")
    end
    assert(collectgarbage("count") < before+32, "Segment re-entry must release Lua objects")
    radio, firmware, tx.getStickMode = oldRadio, oldFirmware, oldMode
    tx.LCD_W, tx.LCD_H, coldBudget = oldWidth, oldHeight, budget
    tx.getFieldInfo, tx.getSwitchInfo, tx.loadScript = oldField, oldSwitch, oldLoad
    tx.playFile, tx.Bitmap.open, tx.lcd.drawText = oldPlay, oldBitmap, oldText
    labels, disk, values, bitmaps, cabinetReads, arcadeSource, texturePool = {}, {}, {}, nil, nil, nil, nil
    print(string.format("PASS Bad Reflex 320x240 native cabinet: both modules, all chapters, signed resume, four signals, audio, tight/missing/corrupt art and RTN (largest cabinet decode %.1f KiB, one resident bitmap)", cabinetPixels*6/1024))
end

do
    local budget = coldBudget
    coldBudget, internal, external = 50*1024, 0, 0
    local bar = Save.defaults(downtown)
    bar.story, bar.inside = 5, 6
    bar.x, bar.y = table.unpack(downtown.beerInterior.entry)
    seedLegacy(bar, 46, true)
    local original, opens = tx.Bitmap.open, 0
    tx.Bitmap.open = function(...)
        opens = opens+1
        return original(...)
    end
    local visit = loadTool("GrandTheftDrone.lua")
    enterGame(visit)
    labels, opens = {}, 0
    for _ = 1, 48 do tick(visit) end
    assert(labels["Beer Goggles"] and labels["OK/SF - Continue"] and opens == 0,
        "The first visit needs a legible card below the native bitmap reserve.")
    assert(compactShown(disk[path("gtd-image.log")], "venue_beer"),
        "The packaged venue illustration should paint before Continue becomes available.")
    assert(saved().state.venueSeen == 0)
    tick(visit, tx.EVT_VIRTUAL_ENTER)
    local seen = saved().state
    assert(seen.inside == 6 and seen.venueSeen & (1 << 5) ~= 0,
        "Continue must save the card without using the exit under it.")
    local restarted = loadTool("GrandTheftDrone.lua")
    labels = {}
    enterGame(restarted)
    for _ = 1, 30 do tick(restarted) end
    assert(not labels["OK/SF - Continue"] and saved().state.inside == 6)

    local cards = {}
    for _, card in ipairs(import("data.venues").entries) do cards[card[1]] = card end
    for _, id in ipairs({ "red_tag_service", "blue_beast", "fairway_survey" }) do
        local card = cards[id]
        local pilot = Save.defaults(downtown)
        pilot.story, pilot.mallBrief, pilot.mallWins, pilot.devTalk, pilot.foodPaid = 5, 1, 1, 1, 1
        if card.cameraJob then
            pilot.partCert, pilot.mavix, pilot.equipped = 1, 1, 4
            pilot.mavixCompleted, pilot.mavixAccepted = card.cameraJob-1, 1
        end
        pilot.x, pilot.y = table.unpack(downtown[card.point])
        disk, labels, values = {}, {}, {}
        seedLegacy(pilot, 47, true)
        local arrival = loadTool("GrandTheftDrone.lua")
        enterGame(arrival)
        labels, opens = {}, 0
        for _ = 1, 48 do tick(arrival) end
        assert(labels[card[2]] and labels["OK/SF - Continue"] and opens == 0, id)
        assert(compactShown(disk[path("gtd-image.log")], card.asset), id)
        checkNativeBoundary(arrival, tx.EVT_VIRTUAL_ENTER, true)
        assert(saved().state[card.bank] & card.bit ~= 0, id)
    end
    coldBudget = 109*1024
    for _, lesson in ipairs({ { 3, 1, "shortcut_map", ids.sc, "LIPO CITY MAP", "SC UP - Close map" },
        { 4, 2, "shortcut_backpack", ids.sb, "DRONE BACKPACK", "SB UP - Back" },
        { 5, 4, "shortcut_missions", ids.sa, "MISSIONS", "SA UP - Back" } }) do
        local pilot = Save.defaults(downtown)
        pilot.story, pilot.shortcutPending = lesson[1], lesson[2]
        if lesson[2] ~= 1 then pilot.whoop, pilot.equipped = 1, 1 end
        disk, labels, values, bitmaps = {}, {}, {}, {}
        texturePool = { resident = 0, peak = 0 }
        seedLegacy(pilot, 48)
        local arrival = loadTool("GrandTheftDrone.lua")
        enterGame(arrival)
        opens = 0
        for _ = 1, 30 do tick(arrival) end
        if lesson[2] == 1 then
            assert(opens == 0 and compactShown(disk[path("gtd-image.log")], lesson[3]), lesson[3])
        else
            assertBands(lesson[3], 480, 320, 0, 0, 100)
            assert(texturePool.resident == 0 and texturePool.peak <= 480*18*6,
                "A first-use shortcut must release each band before decoding the next.")
        end
        bitmaps = {}
        tick(arrival, tx.EVT_VIRTUAL_ENTER)
        assert(saved().state.shortcutLessons == lesson[2] and saved().state.shortcutPending == 0)
        for _ = 1, 30 do tick(arrival) end
        if lesson[2] ~= 1 then
            assertBands(lesson[2] == 2 and "shortcut_backpack" or "mission_board", 480, 320, 0, 0, 100)
            assert(texturePool.resident == 0, "The usable menu must hold its art in the framebuffer.")
        end
        if lesson[2] == 2 then
            bitmaps, labels = {}, {}
            tick(arrival, tx.EVT_VIRTUAL_NEXT)
            assert(labels["DRONE BACKPACK"] and labels["OK/SF - Select"] and not next(bitmaps),
                "Backpack navigation must redraw the live list without reloading its art.")
            labels = {}
            tick(arrival, tx.EVT_VIRTUAL_PREV)
            assert(labels["DRONE BACKPACK"] and labels["OK/SF - Details"] and not next(bitmaps))
        end
        if lesson[2] == 4 then
            -- Find a fresh frame so a 40 ms axis event exercises the faster input redraw path.
            for _ = 1, 7 do
                labels = {}
                tick(arrival)
                if labels["MISSIONS"] then break end
            end
            assert(labels["MISSIONS"])
            labels, values[ids.ail] = {}, 1024
            tick(arrival)
            assert(labels["MISSIONS"], "Right stick tab movement must redraw this callback")
            for _ = 1, 10 do tick(arrival) end
            assert(labels["MISSION HISTORY"], "Holding right on the board should reach History")
            labels, values[ids.ail] = {}, -1024
            tick(arrival)
            assert(labels["MISSIONS"] and not labels["MISSION HISTORY"],
                "Reversing left should redraw without waiting for a sampled neutral")
            values[ids.ail] = 0
        end
        labels, values[lesson[4]] = {}, 1024
        tick(arrival)
        assert(labels[lesson[5]] and labels[lesson[6]], "A forced menu can arm its shortcut after OK opened it.")
        labels, values[lesson[4]] = {}, -1024
        tick(arrival)
        for _ = 1, 5 do tick(arrival) end
        assert(not labels[lesson[5]], "The same switch closes its first-use menu without reopening it.")
        if lesson[2] ~= 1 then
            bitmaps, values[lesson[4]] = {}, 1024
            tick(arrival)
            for _ = 1, 4 do tick(arrival) end
            local background = lesson[2] == 2 and "shortcut_backpack" or "mission_board"
            assert(bitmaps[path(background .. "_band_0.bmp")] and not bitmaps[path(background .. "_band_304.bmp")])
            labels = {}
            tick(arrival, tx.EVT_VIRTUAL_EXIT)
            for _ = 1, 8 do tick(arrival) end
            assert(not labels[lesson[5]] and not bitmaps[path(background .. "_band_304.bmp")],
                "RTN must be available before menu artwork has finished loading.")
            values[lesson[4]] = -1024
            tick(arrival)
            if lesson[2] == 4 then
                bitmaps, values[ids.sb] = {}, 1024
                tick(arrival)
                for _ = 1, 26 do tick(arrival) end
                assertBands("shortcut_backpack", 480, 320, 0, 0, 100)
                bitmaps, values[ids.sa] = {}, 1024
                tick(arrival)
                for _ = 1, 26 do tick(arrival) end
                assertBands("mission_board", 480, 320, 0, 0, 100)
                labels, values[ids.sa], values[ids.sb] = {}, -1024, -1024
                tick(arrival)
                for _ = 1, 8 do tick(arrival) end
                assert(not labels["MISSIONS"] and not labels["DRONE BACKPACK"],
                    "An independent maintained shortcut must redraw and return to play.")
            end
        end
    end
    tx.Bitmap.open = original
    coldBudget, disk, labels, values, bitmaps, texturePool = budget, {}, {}, {}, nil, nil
    print("PASS Beer Goggles, Red Tag loading bays, Blue Beast and Fox Run Survey art on the low-memory TX-15 path")
end

do
    local bar = Save.defaults(downtown)
    bar.story, bar.inside = 5, 6
    bar.x, bar.y = table.unpack(downtown.beerInterior.entry)
    seedLegacy(bar, 46, true)
    local visit = loadTool("GrandTheftDrone.lua")
    local budget, pool, reads = coldBudget, texturePool, sceneReads
    coldBudget, texturePool, sceneReads = 328*1024, { resident = 0, peak = 0 }, {}
    local open, residentBeforeBand = tx.Bitmap.open, 0
    tx.Bitmap.open = function(filename)
        if string.find(filename, "venue_beer_band_", 1, true) then
            residentBeforeBand = math.max(residentBeforeBand, texturePool.resident)
        end
        return open(filename)
    end
    failedBitmap = path("venue_beer_band_96.bmp")
    labels, bitmaps = {}, {}
    enterGame(visit)
    for _ = 1, 36 do tick(visit) end
    assertBands("venue_beer", 480, 320, 0, 0, 100)
    assert(labels["Beer Goggles"] and labels["OK/SF - Continue"])
    local log = disk[path("gtd-image.log")] or ""
    assert(string.find(log, "venue_beer.bmp  Recovered on try 2 and rendered 480x320", 1, true))
    assert(sceneReads[path("venue_beer_band_0.bmp")] == 1 and sceneReads[path("venue_beer_band_96.bmp")] == 2,
        "A failed strip must retry without decoding the strips already on the LCD")
    assert(texturePool.resident == 0 and residentBeforeBand == 0)
    labels, bitmaps, sceneReads = {}, {}, {}
    for _ = 1, 240 do tick(visit) end
    assert(not next(bitmaps) and not next(sceneReads) and texturePool.resident == 0,
        "The completed venue card must wait in the framebuffer without holding its strips")
    assert(tick(visit, tx.EVT_VIRTUAL_ENTER) == 0)
    coldBudget, texturePool, sceneReads, tx.Bitmap.open = budget, pool, reads, open
    disk, labels, bitmaps = {}, {}, nil
    print("PASS full-resolution Beer Goggles at 328 KiB, transient strip retry, and decoded memory release")
end

do
    local budget, pool, firmwareBefore = coldBudget, texturePool, firmware
    local bitmapOpen, diskWrite = tx.Bitmap.open, tx.io.write
    local Progress = import("engine.content_progress")
    local qualifier = import("data.campaign").bits.qualifier
    local slotStorage = {
        authenticatedSaves = true,
        read = function(name) return disk[path(name)] end,
        write = function(name, payload) disk[path(name)] = payload; return true end,
    }
    local visits = { { 1, 690 }, { 1, 50 }, { 2, 66 }, { 2, 50 }, { 2, 12 } }
    for _, visitSpec in ipairs(visits) do
        local slot, freeKiB = table.unpack(visitSpec)
        local prefix = slot == 1 and "gtd-" or "gtd-2-"
        local function checkpoint() return Save.new(slotStorage, downtown, slot) end
        local pilot = Save.defaults(downtown)
        pilot.story, pilot.x, pilot.y = 5, table.unpack(downtown.beerGoggles)
        if slot == 2 then pilot.expDone = qualifier end
        disk, labels, values = { [path(Auth.keyFile)] = "GTDKEY1 I\n" .. string.rep("45", 32) .. "\n" }, {}, {}
        assert(checkpoint():write(pilot))
        firmware, internal, external = "2.12.6", 0, 0
        local visit = loadTool("GrandTheftDrone.lua")
        tick(visit, tx.EVT_VIRTUAL_ENTER)
        showCover(visit)
        if slot == 2 then tick(visit, tx.EVT_VIRTUAL_NEXT) end

        coldBudget = (freeKiB == 66 and 328 or freeKiB)*1024
        texturePool = { resident = 0, peak = 0 }
        local opens, opensThisTick, peakOpens = 0, 0, 0
        local venueReads, checkpointWrites, trackVenue = 0, 0, false
        tx.Bitmap.open = function(filename)
            if trackVenue and string.find(filename, "_band_", 1, true) then
                assert(texturePool.resident == 0, "A streamed card must release its previous bitmap before decoding")
                local width, height = imageSize(filename)
                assert(width > 0 and height > 0 and tx.getAvailableMemory() >= 40*1024+width*height*6,
                    "A streamed card must reserve memory for the actual packaged strip dimensions")
                if string.match(filename, "/venue_beer.*_band_") then venueReads = venueReads+1 end
            end
            opens, opensThisTick = opens+1, opensThisTick+1
            return bitmapOpen(filename)
        end
        tx.io.write = function(name, payload)
            if name == path(prefix .. "a.sealed") or name == path(prefix .. "b.sealed") or name == path(prefix .. "high.auth") then
                checkpointWrites = checkpointWrites+1
            end
            return diskWrite(name, payload)
        end
        local function step(event)
            labels, rectangles, opensThisTick = {}, {}, 0
            venueReads, checkpointWrites = 0, 0
            assert(tick(visit, event) == 0 and not labels["The game stopped."])
            assert(venueReads <= 1, "A native venue may admit one checked SD strip per callback")
            assert(venueReads == 0 or checkpointWrites == 0,
                "Opening the venue card must not decode a band in the authenticated checkpoint callback")
            peakOpens = math.max(peakOpens, opensThisTick)
        end
        local function waitFor(label)
            local peakFills = 0
            for _ = 1, 145 do
                step()
                peakFills = math.max(peakFills, #rectangles)
                if labels[label] then return peakFills end
            end
            error("Missing " .. label .. " at " .. freeKiB .. " KiB")
        end

        step(tx.EVT_VIRTUAL_ENTER)
        assert(checkpointWrites == 0 or opensThisTick == 0,
            "Starting a slot must not decode a world bitmap in the authenticated checkpoint callback")
        if not labels["OK/SF - Enter Beer Goggles"] then waitFor("OK/SF - Enter Beer Goggles") end
        assert(checkpoint().state.inside == 0, "Start outside the Beer Goggles door")
        if freeKiB == 66 then
            for _ = 1, 18 do
                if texturePool.resident > 0 then break end
                step()
            end
            assert(texturePool.resident > 0, "Warm the outdoor bitmap cache before cutting the free-memory budget")
        end
        coldBudget = freeKiB*1024+texturePool.resident
        opens, peakOpens, trackVenue = 0, 0, true
        bitmaps = {}
        step(tx.EVT_VIRTUAL_ENTER)
        assert(checkpoint().state.inside == 0 and checkpointWrites == 0 and venueReads == 0 and texturePool.resident == 0,
            "The door action must release outdoor art before saving or preparing the room illustration")
        coldBudget = freeKiB*1024
        step()
        assert(checkpoint().state.inside == 6 and checkpointWrites > 0 and venueReads == 0,
            "The subsequent callback must checkpoint the entered room before any venue bitmap decode")
        local venueFills = waitFor("OK/SF - Continue")
        if freeKiB == 690 then
            assertBands("venue_beer", 480, 320, 0, 0, 100)
        elseif freeKiB == 66 then
            assertBands("venue_beer_sd", 240, 160, 0, 0, 200)
        elseif freeKiB == 50 then
            assert(compactShown(disk[path("gtd-image.log")], "venue_beer") and venueFills <= 128,
                "The recovery illustration needs multiple bounded LCD callbacks")
        end
        assert(texturePool.resident == 0)
        bitmaps = {}
        step(tx.EVT_VIRTUAL_ENTER)
        assert(checkpoint().state.venueSeen & (1 << 5) ~= 0 and checkpointWrites > 0)
        assert(#rectangles == 0 and not next(labels) and not next(bitmaps) and opensThisTick == 0,
            "Acknowledging Beer Goggles must keep the completed illustration on the LCD during the save callback")

        if slot == 1 then
            step(freeKiB == 690 and tx.EVT_VIRTUAL_ENTER or nil)
            assert(#rectangles > 0 and labels["BEER GOGGLES"] and checkpointWrites == 0 and opensThisTick == 0,
                "The first indoor frame must draw in its own callback after acknowledgment")
            local visited = checkpoint().state
            assert(visited.inside == 6 and visited.mallWins == 0 and visited.foodJob == 0,
                "A repeated OK on the still-visible card must not exit the room or change story progress")
            step(tx.EVT_VIRTUAL_EXIT)
            if not labels.PAUSE then waitFor("PAUSE") end
        else
            local prompt = "OK/SF - Talk to Infinity FPV"
            values[ids.ail], values[ids.ele] = 568, 852
            waitFor(prompt)
            values[ids.ail], values[ids.ele] = 0, 0
            bitmaps = {}
            step(tx.EVT_VIRTUAL_ENTER)
            local introFills = waitFor("NEW CONTACT")
            assert(labels["INFINITY FPV"] and labels["Continue"])
            if freeKiB == 66 then
                assertBands("i_headroom", 156, 162, 24, 44, 100)
            elseif freeKiB == 50 then
                assert(exactPortraitShown(disk[path("gtd-image.log")], "i_headroom") and introFills <= 208,
                    "The original introduction portrait needs multiple bounded LCD callbacks")
            end
            local finishedOpens = opens
            bitmaps = {}
            for _ = 1, 12 do step() end
            assert(opens == finishedOpens and not next(bitmaps) and texturePool.resident == 0,
                "The completed portrait must wait on the LCD without reopening any image")
            step(tx.EVT_VIRTUAL_ENTER)
            assert(Progress.complete(checkpoint().state, "intro.headroom") and #rectangles == 0)
            step()
            assert(labels["INFINITY FPV"])
            step(tx.EVT_VIRTUAL_EXIT)
            assert(labels[prompt], "RTN must close the optional conversation and return to the venue")
            step(tx.EVT_VIRTUAL_EXIT)
            step()
            assert(labels.PAUSE, "RTN must still pause from the venue")
            assert(peakOpens <= 1 and (freeKiB == 66 or opens == 0),
                "Under tight memory, only one streamed band per callback may reach the native decoder")
        end

        tx.Bitmap.open, tx.io.write = bitmapOpen, diskWrite
        coldBudget, texturePool = budget, pool
        disk, labels, values, bitmaps, rectangles = {}, {}, {}, nil, nil
    end
    firmware = firmwareBefore
    print("PASS Slot 1 first Beer Goggles visit before Leftovers at 690 and 50 KiB, isolated acknowledgment and room paint, and RTN")
    print("PASS Slot 2 Beer Goggles to Infinity at 66, 50 and 12 KiB, staged door checkpoint, bounded art release and RTN")
end

internal, external, labels = 0, 0, {}
values[ids.thr] = -1024
local game = loadTool("GrandTheftDrone.lua")
tick(game)
assert(labels["Start game"])
tick(game, tx.EVT_VIRTUAL_NEXT)
tick(game, tx.EVT_VIRTUAL_NEXT)
tick(game, tx.EVT_VIRTUAL_ENTER)
assert(labels["Radio quick guide"])
labels = {}
tick(game, tx.EVT_VIRTUAL_ENTER)
showCover(game)
assert(labels["Radio quick guide"] and labels["SC DOWN - Open city map"] and labels["SD UP - Return + land"],
    "Native Controls should replay the quick guide with the current radio bindings.")
tick(game, tx.EVT_VIRTUAL_EXIT)
tick(game, tx.EVT_VIRTUAL_EXIT)
tapSF(game)
assert(labels["SAVE SLOTS"] and labels["Slot 1"])
assert(not labels["Playtime"])
showCover(game)
tapSF(game)
bitmaps = {}
showCover(game)
assert(labels["PILOT"] and labels["FIRST OBJECTIVE"] and not labels["Find Bot in the alley"])
assert(labels["Right stick - Move"] and labels["Hold OK/SF - Pause"]
    and labels["SC DOWN - Open city map"] and labels["SC UP - Close map"],
    "The native pilot intro should explain movement, pause, and both positions of the map switch.")
assertBands("i_player", 156, 162, 24, 44, 100)
bitmaps = nil
local bootSave = saved()
assert(bootSave.state.story == 1 and disk[path("gtd-a.sealed")])
local first = bootSave.state.x
checkNativeBoundary(game, tx.EVT_VIRTUAL_ENTER, true)
tick(game)
assert(labels["Find Bot in the alley"])
checkNativeBoundary(game, tx.EVT_TOUCH_TAP, true, { x = 18, y = 15 })
tick(game, tx.EVT_VIRTUAL_ENTER)
if not labels.PAUSE then showCover(game) end
assert(labels["PAUSE"], "The compact gameplay menu icon must still open Pause by touch.")
tick(game, tx.EVT_VIRTUAL_EXIT)
local acknowledged = saved()
assert(acknowledged.state.pilotIntroSeen == 1)
values[ids.ail] = 1024
values[ids.thr] = 0
tick(game)
values[ids.thr] = 1024
for _ = 1, 18 do tick(game) end
assert(saved().seq == acknowledged.seq, "Holding the action switch must not repeat the action.")
values[ids.ail], values[ids.sf] = 0, 1024
for _ = 1, 18 do tick(game) end
assert(labels["PAUSE"])
labels = {}
values[ids.sf] = 0
tick(game)
assert(labels["PAUSE"], "Release after holding SF must not trigger the highlighted action.")
local standing = saved().state
assert(standing.playDeciseconds > acknowledged.state.playDeciseconds)
local second = standing.x
assert(second > first)
assert(standing.y == downtown.spawn[2], "A parked throttle must not walk on its own.")
tick(game, tx.EVT_VIRTUAL_EXIT)
labels = {}
checkNativeBoundary(game, tx.EVT_VIRTUAL_ENTER_LONG, true)
tick(game)
if not labels.PAUSE then showCover(game) end
assert(labels["PAUSE"] and labels["Settings"] and labels["Map"])
assert(labels["SC DOWN - Open city map"] and labels["SC UP - Close map"]
    and labels["SD DOWN - Launch drone"] and labels["SD UP - Return + land"]
    and labels["Tap OK/SF - Select"] and labels["RTN - Resume"],
    "Pause should teach the stock switches and distinguish selection from resuming.")
labels = {}
tick(game, tx.EVT_VIRTUAL_ENTER)
assert(labels["PAUSE"], "Releasing a long OK press must not select Continue.")
values[ids.ail] = 1024
tick(game)
values[ids.ail] = 0
tick(game)
labels = {}
tick(game, tx.EVT_VIRTUAL_ENTER)
assert(labels["LIPO CITY MAP"] and labels["Left yaw / wheel - Zoom"])
values[ids.sc] = -1024
tick(game)
values[ids.sc] = 1024
tick(game)
values[ids.sc] = -1024
labels = {}
tick(game)
assert(labels["LIPO CITY MAP"] and not labels["SC UP - Close map"],
    "A manually opened pause map should stay open at SC up and show its own close action.")
tick(game, tx.EVT_VIRTUAL_ENTER_LONG)
tick(game, tx.EVT_VIRTUAL_ENTER)
tick(game, tx.EVT_VIRTUAL_PREV)
assert(labels["Exit"], "The last Pause choice should be Exit.")
tick(game, tx.EVT_VIRTUAL_PREV)
tick(game, tx.EVT_VIRTUAL_PREV)
labels = {}
tick(game, tx.EVT_VIRTUAL_ENTER)
assert(labels["SETTINGS"] and labels["Language"])
tick(game, tx.EVT_VIRTUAL_ENTER_LONG)
tick(game, tx.EVT_VIRTUAL_ENTER)
tick(game, tx.EVT_VIRTUAL_ENTER_LONG)
tick(game, tx.EVT_VIRTUAL_ENTER)
print("PASS one-button Pause, full map, Settings, and back using OK, SF and right stick")
values[ids.sc], labels = 1024, {}
tick(game)
assert(labels["LIPO CITY MAP"] and labels["SC UP - Close map"], "SC down opens the city map.")
values[ids.sc], labels = 0, {}
tick(game)
assert(not next(labels) or labels["LIPO CITY MAP"], "The middle position leaves the map open.")
for _ = 1, 30 do tick(game) end
labels = {}
for _ = 1, 30 do tick(game) end
assert(not next(labels), "An idle map should stay on the LCD without a redraw.")
values[ids.rud] = 1024
tick(game)
assert(labels["DISTRICT VIEW"], "Yaw should zoom the held map in the same callback.")
values[ids.rud], values[ids.ail] = 0, 1024
for _ = 1, 2 do
    labels = {}
    tick(game)
    assert(labels["LIPO CITY MAP"], "Panning should redraw the map in each moving callback.")
end
values[ids.ail] = 0
tick(game, tx.EVT_VIRTUAL_ENTER)
assert(labels["MAP DESTINATIONS"])
values[ids.sc], labels = -1024, {}
tick(game)
assert(labels["Find Bot in the alley"] and not labels["MAP DESTINATIONS"], "SC up closes Places inside its map.")
values[ids.sa], values[ids.sb] = -1024, -1024
tick(game)
values[ids.sa], labels = 1024, {}
tick(game)
showCover(game)
assert(labels["MISSIONS"] or labels["Main story"], "SA down opens Missions.")
values[ids.sa], labels = 0, {}
tick(game)
assert(not next(labels) or labels["SA UP - Back"], "SA middle keeps Missions open.")
values[ids.sa], labels = -1024, {}
tick(game)
assert(labels["Find Bot in the alley"], "SA up closes its Missions screen.")
values[ids.sb], labels = 1024, {}
tick(game)
showCover(game)
assert(labels["SB UP - Back"], "SB down opens the Backpack and names its close shortcut.")
values[ids.sb], labels = -1024, {}
tick(game)
assert(labels["Find Bot in the alley"], "SB up closes the Backpack.")
tick(game, tx.EVT_TOUCH_TAP, { x = 391, y = 23 })
assert(labels["LIPO CITY MAP"])
internal = 5
for _ = 1, 16 do tick(game) end
assert(labels["An RF module is enabled."])
print("PASS packaged native lifecycle, RF gate, switch edge, gimbal, touch, and SD save")

internal, external, labels = 0, 0, {}
local demoState = Save.defaults(downtown)
demoState.story, demoState.inside, demoState.introduced = 3, 1, 4
demoState.vehicleSeen = vehicles.mask & ~(vehicles.bench.bit | vehicles.whoop.bit)
demoState.x, demoState.y = downtown.interior.jb[1]+22, downtown.interior.jb[2]+1
seedLegacy(demoState, 50)
values[ids.sd], values[ids.thr] = -1024, 0
local demo = loadTool("GrandTheftDrone.lua")
enterGame(demo)
for _ = 1, 9 do
    tick(demo, tx.EVT_VIRTUAL_ENTER)
    tick(demo)
    if labels["SD DOWN - Launch Low Expectations"] then break end
end
assert(labels["SD DOWN - Launch Low Expectations"])
tapSF(demo)
showCover(demo)
assert(labels["Drone controls"] and not showingFlight(), "Show the drill before flying the first loaner.")
tick(demo, tx.EVT_VIRTUAL_ENTER)
tick(demo)
assert(showingFlight() and labels["LOW EXPECTATIONS"])
values[ids.sf], values[ids.ail] = 0, 600
for _ = 1, 12 do tick(demo) end
assert(labels["SD UP - It's drifting. Bring it back."])
values[ids.ail] = 0
tick(demo, tx.EVT_VIRTUAL_ENTER)
for _ = 1, 240 do
    if labels["That PID tune's got two modes. Twitch and panic."] then break end
    tick(demo)
end
assert(labels["That PID tune's got two modes. Twitch and panic."])
for _ = 1, 20 do
    tick(demo, tx.EVT_VIRTUAL_ENTER)
    if labels["SD DOWN - Launch the Bench Special"] then break end
end
assert(labels["SD DOWN - Launch the Bench Special"] and not labels["Chuggy-FPV"] and saved().state.blunteSeen == 0)
coldBudget, vehicleBandLimit = 420*1024, 24*1024
texturePool = { resident = 0, peak = 0 }
bitmaps = {}
values[ids.sd], values[ids.ail] = 1024, 620
tick(demo)
showCover(demo)
assertBands("v_bench", 236, 210, 19, 42, 100)
assert(labels["Bench Special"])
assert(string.find(disk[path("gtd-image.log")], "v_bench.bmp  Rendered 236x210 in 14 bands", 1, true))
tick(demo, tx.EVT_VIRTUAL_ENTER)
tick(demo)
assert(labels["BENCH SPECIAL"])
local warningAt
for _ = 1, 70 do
    if not warningAt and labels["The motor is sputtering"] then warningAt = micros end
    if labels["There goes the bench special"] then break end
    tick(demo)
end
assert(warningAt and labels["There goes the bench special"] and micros-warningAt >= 144)
values[ids.sd], values[ids.ail] = -1024, 0
for _ = 1, 55 do tick(demo) end
for _ = 1, #import("data.content").dialogue.shopBeforeReveal do tick(demo, tx.EVT_VIRTUAL_ENTER) end
for _ = 1, 12 do tick(demo, tx.EVT_VIRTUAL_ENTER) end
local duringReveal = saved().state
assert(duringReveal.story == 3 and duringReveal.whoop == 0)
for _ = 1, 96 do tick(demo) end
assert(labels["Both gasp."] and not labels["The Drone Chooses the Pilot"])
for _ = 1, 55 do tick(demo) end
assert(labels["The Drone Chooses the Pilot"])
local reaction
for line in pairs(labels) do
    if string.find(line, "I've fixed a lot of these.", 1, true) then reaction = true end
end
assert(labels["Both gasp."] and reaction and not labels["The drone chooses the pilot."])
for _ = 1, 2 do tick(demo, tx.EVT_VIRTUAL_ENTER) end
local heardBetaWing = false
for text in pairs(labels) do
    if string.find(text, "BetaWing", 1, true) then heardBetaWing = true end
end
assert(heardBetaWing, "The reveal should complete before JB comments on the BetaWing diff file")
for _ = 3, #import("data.content").dialogue.shopReveal do tick(demo, tx.EVT_VIRTUAL_ENTER) end
showCover(demo)
assertBands("v_whoop", 236, 210, 19, 42, 100)
assert(labels["Tiny Whoop"])
assert(string.find(disk[path("gtd-image.log")], "v_whoop.bmp  Rendered 236x210 in 14 bands", 1, true))
tick(demo, tx.EVT_VIRTUAL_ENTER)
local owned = saved().state
assert(owned.story == 4 and owned.whoop == 1 and owned.cash == 50 and owned.clips == 0)
assert(texturePool.peak >= 236*18*6 and texturePool.peak <= coldBudget)
bitmaps, coldBudget, vehicleBandLimit, texturePool = nil, 802*1024, nil, nil
print("PASS packaged JB audition, Bench Special countdown, bounded-memory cards, and Tiny Whoop handoff")

internal, external, labels = 0, 0, {}
local jb = Save.defaults(downtown)
values[ids.thr] = -1024
jb.story, jb.whoop, jb.inside = 4, 1, 1
jb.x, jb.y = downtown.interior.jb[1]+22, downtown.interior.jb[2]+1
seedLegacy(jb, 100)
values[ids.sd] = 1024
local tutorial = loadTool("GrandTheftDrone.lua")
tick(tutorial)
enterGame(tutorial)
assert(labels["SD DOWN - Launch the Tiny Whoop"] and not labels["Launch the Tiny Whoop"] and not showingFlight(),
    "The first flight combines its launch action and objective in one line.")
values[ids.sd] = 0
tick(tutorial)
assert(not showingFlight())
values[ids.sd] = -1024
tick(tutorial)
values[ids.sd] = 1024
tick(tutorial)
showCover(tutorial)
assert(labels["Drone controls"] and not showingFlight(), "A valid SD launch should show the first-use drill.")
values[ids.sd] = -1024
tick(tutorial)
assert(not labels["AUTO RETURN"], "The card stays open when SD is flipped up.")
labels = {}
tick(tutorial, tx.EVT_VIRTUAL_ENTER)
tick(tutorial)
assert(labels["AUTO RETURN"], "An SD-up change during the card takes effect on resume.")
for _ = 1, 70 do tick(tutorial) end
values[ids.sd], labels = 1024, {}
tick(tutorial)
tick(tutorial)
assert(showingFlight() and labels["Fly through the next gate"] and labels["$50 0 SUBS"]
    and labels["SD UP - Return + land"] and labels["SIG 100%"],
    "Show the active gate and return control without hiding the player's cash or subs during flight.")
local gateDistance
for label in pairs(labels) do if string.match(label, "^Goal %d+ ft$") then gateDistance = true end end
assert(gateDistance, "The active gate's distance belongs in the footer.")
local promptedNeutral = false
for text in pairs(labels) do
    if string.find(text, "Center the left throttle", 1, true) then promptedNeutral = true end
end
assert(not promptedNeutral, "Assisted laps must work while left throttle is parked")
do
    local drawText, flightFrames = tx.lcd.drawText, 0
    tx.lcd.drawText = function(x, y, label, flags)
        if string.match(label, "^BATT %d+%%$") then flightFrames = flightFrames+1 end
        drawText(x, y, label, flags)
    end
    values[ids.ail], values[ids.ele] = 0, 0
    for _ = 1, 20 do tick(tutorial) end
    assert(flightFrames >= 9 and flightFrames <= 11, "A hovering drone should use the slower native render interval")
    flightFrames, values[ids.ail] = 0, 300
    for _ = 1, 6 do tick(tutorial) end
    assert(flightFrames == 6, "Stick input must restore the normal native render interval immediately")
    tx.lcd.drawText, values[ids.ail] = drawText, 0
end
assert(not labels["AUTO RETURN"], "Holding SD down must not trigger a return.")
values[ids.sd] = 0
tick(tutorial)
assert(not labels["AUTO RETURN"], "The middle of a three-position launch switch should hold the last end.")
tick(tutorial, tx.EVT_VIRTUAL_EXIT)
values[ids.sd] = -1024
tick(tutorial)
tick(tutorial, tx.EVT_VIRTUAL_EXIT)
assert(labels["AUTO RETURN"], "An SD-up change during pause must take effect when play resumes.")
for _ = 1, 100 do
    labels = {}
    tick(tutorial)
    if labels["$50 0 SUBS"] and not showingFlight() then break end
end
assert(labels["$50 0 SUBS"] and not showingFlight())
tick(tutorial, tx.EVT_VIRTUAL_ENTER)
tick(tutorial)
assert(labels["BATT 100%"], "The next launch should get a full pack automatically.")
print("PASS packaged first-flight assistance, SD return and immediate relaunch with a fresh pack")
do
    local returned, landed
    for _ = 1, 4200 do
        labels = {}
        assert(tick(tutorial) == 0)
        if labels["AUTO RETURN"] then returned = true end
        if labels["$50 0 SUBS"] and not showingFlight() then landed = true; break end
    end
    assert(returned and landed, "An untouched native flight must return and land on low battery")
    print("PASS untouched native hover through low-battery return and landing")
end

do
    local function after(tool, centiseconds, event)
        micros = micros+centiseconds
        assert(tool.run(event or 0) == 0)
    end

    for _, pauseForUpload in ipairs({ false, true }) do
        disk, labels, values = {}, {}, { [ids.thr] = -1024, [ids.sd] = -1024 }
        local pilot = Save.defaults(downtown)
        pilot.story, pilot.whoop, pilot.pilotIntroSeen, pilot.controlCardsSeen = 5, 1, 1, 31
        pilot.x, pilot.y = 400, 990
        seedLegacy(pilot, 170)
        local tool = loadTool("GrandTheftDrone.lua")
        enterGame(tool)
        values[ids.sd], labels = 1024, {}
        tick(tool)
        assert(labels["CLIP 0/10s"], "The flight starts with no recorded time")

        if pauseForUpload then
            for _ = 1, 20 do after(tool, 18) end
            after(tool, 18, tx.EVT_VIRTUAL_EXIT)
            after(tool, 4)
            assert(labels.PAUSE)
            for _ = 1, 12 do after(tool, 100) end
            after(tool, 4, tx.EVT_VIRTUAL_EXIT)
            for _ = 1, 34 do after(tool, 18) end
        else
            for _ = 1, 55 do after(tool, 18) end
        end
        assert(labels["CLIP 9/10s"] and not labels["CLIP 10/10s"],
            "The meter needs piloted elapsed time, with slower callbacks and any pause excluded")
        values[ids.sd] = -1024
        after(tool, pauseForUpload and 10 or 9)
        for _ = 1, 20 do tick(tool) end
        if pauseForUpload then
            assert(saved().state.clips == 1 and labels["VIDEO PUBLISHED 8 VIEWS / +0 SUBS"],
                "Ten seconds must qualify on the SD-up callback while the display still showed nine")
        else
            assert(saved().state.clips == 0 and labels["Clip skipped. Fly 10 seconds before"],
                "Auto-return must leave a 9.99-second flight below the threshold")
        end
    end
    print("PASS radio free-flight uploads use elapsed piloted time across slow callbacks, pause, and SD-up")
end

local silt = Save.defaults(downtown)
silt.story, silt.whoop, silt.rcBrief = 5, 1, 1
silt.vehicleSeen = vehicles.mask
silt.x, silt.y = downtown.rcCar[1], downtown.rcCar[2]
seedLegacy(silt, 140)
labels, values = {}, { [ids.thr] = 1000 }
local buggy = loadTool("GrandTheftDrone.lua")
enterGame(buggy)
tick(buggy, tx.EVT_VIRTUAL_ENTER)
showCover(buggy)
assert(labels["RC car controls"] and not labels["THROTTLE DOWN"], "Show the first-use car drill before simulating the buggy.")
tick(buggy, tx.EVT_VIRTUAL_ENTER)
tick(buggy)
assert(labels["0 ft/s"] and labels["THROTTLE DOWN"])
values[ids.thr], values[ids.ele], labels = -1024, -1024, {}
tick(buggy)
assert(labels["BRAKE"], "Right elevator should not drive the ground model.")
values[ids.thr], values[ids.ail], labels = 512, 300, {}
for _ = 1, 12 do tick(buggy) end
local powered = false
for label in pairs(labels) do
    if (tonumber(string.match(label, "^POWER (%d+)%%")) or 0) > 60 then powered = true end
end
assert(powered)
values[ids.thr], labels = -1024, {}
for _ = 1, 20 do tick(buggy) end
assert(labels["BRAKE"] and labels["0 ft/s"])
print("PASS packaged RC throttle interlock, independent right stick and zero-throttle braking")

local suncrest = Save.defaults(downtown)
suncrest.story, suncrest.whoop, suncrest.rcBrief, suncrest.rcPlaneBest = 5, 1, 63, 1900
suncrest.vehicleSeen = vehicles.mask
suncrest.x, suncrest.y = downtown.rcRidgePlane[1], downtown.rcRidgePlane[2]
seedLegacy(suncrest, 150)
labels, values = {}, { [ids.thr] = -1024 }
local airplane = loadTool("GrandTheftDrone.lua")
enterGame(airplane)
tick(airplane, tx.EVT_VIRTUAL_ENTER)
showCover(airplane)
assert(labels["Fixed-wing controls"] and not labels["ALT 0 ft / POWER 0%"],
    "The first fixed-wing run must pause for its controls.")
labels = {}
tick(airplane, tx.EVT_VIRTUAL_ENTER)
tick(airplane)
assert(labels["ALT 0 ft / POWER 0%"] and labels["Left throttle up. Pull back to take off."]
    and not labels["LAP 1/3"], "On the runway, show flight controls without a duplicate lap readout.")
local wind = false
for label in pairs(labels) do
    if string.find(label, "WIND ", 1, true) then wind = true end
end
assert(wind, "The model airplane needs a wind readout.")
values[ids.thr], values[ids.ele] = 744, -470
for _ = 1, 59 do tick(airplane) end
local airborne = false
for label in pairs(labels) do
    if string.find(label, "ARCH 36 ft", 1, true) then airborne = true end
end
assert(airborne, "The physical throttle and elevator should rotate the airplane on the runway.")
values[ids.ele], labels = 0, {}
tick(airplane, tx.EVT_VIRTUAL_ENTER)
tick(airplane)
assert(labels["$50 0 SUBS"] and not labels["ALT 0 ft / POWER 0%"])
print("PASS packaged Suncrest wind display, throttle, takeoff, and single-button loaner return")

local function recordedRectangle(x, y, w, h)
    for _, rect in ipairs(rectangles) do
        if rect[1] == x and rect[2] == y and rect[3] == w and rect[4] == h then return true end
    end
    return false
end

for _, spec in ipairs({ { 480, 272, "tx16s" }, { 800, 480, "tx16smk3" },
    { 320, 240, "pa01" }, { 320, 480, "el18" } }) do
    local w, h = spec[1], spec[2]
    tx.LCD_W, tx.LCD_H, radio = w, h, spec[3]
    labels, disk, values, rectangles, bitmaps = {}, {}, {}, {}, {}
    local scale = math.min(w/480, h/320)
    local viewW, viewH = math.floor(480*scale+0.5), math.floor(320*scale+0.5)
    local x, y = (w-viewW)//2, (h-viewH)//2
    local scaled = loadTool("GrandTheftDrone.lua")
    tick(scaled)
    assert((labels["Start game"] or labels["Start"] and labels["game"]) and recordedRectangle(x, y, viewW, viewH))
    assertBands("rooftop_menu", 480, 320, x, y, math.floor(scale*100+0.5))
    assertBands("boot", 480, 320, x, y, math.floor(scale*100+0.5))
    assert(recordedRectangle(0, 0, x > 0 and x or w, x > 0 and h or y), "Missing viewport margin")
    tick(scaled, tx.EVT_TOUCH_TAP, { x = x+280*scale, y = y+74*scale })
    showCover(scaled)
    tick(scaled, tx.EVT_TOUCH_TAP, { x = x+49*scale, y = y+129*scale })
    showCover(scaled)
    assert(labels["PILOT"])
    tick(scaled, tx.EVT_TOUCH_TAP, { x = x+90*scale, y = y+298*scale })
    tick(scaled)
    assert(labels["Find Bot in the alley"], "Scaled touch input must select the displayed row")
    tick(scaled, tx.EVT_VIRTUAL_EXIT)
    tick(scaled)
    local action = spec[3] == "pa01" and "OK/SF" or "OK/SH"
    assert(labels[action .. " - Select"] or labels[action] and labels["- Select"],
        "The alternate momentary switch must appear in the controls")
end
print("PASS native 480x272, 800x480, 320x240 and 320x480 layout, touch and switches")

do
    local oldRadio, oldValue = radio, tx.getSourceValue
    local oldLookup = tx.getSourceIndex
    local oldWidth, oldHeight = tx.LCD_W, tx.LCD_H
    local oldFirmware = firmware
    firmware = "2.12.6"
    tx.LCD_W, tx.LCD_H = 480, 320
    local kinds = { [ids.sd] = 0, [ids.sc] = 3, [ids.sa] = 2, [ids.sb] = 3,
        [ids.sf] = 2, [ids.sh] = 0, [ids.se] = 1 }
    tx.getSwitchInfo = function(index) return { type = kinds[index] or 0, name = privateSample } end
    tx.getSourceName = function(index) return kinds[index] ~= 0 and privateSample or nil end
    tx.getSourceIndex = function(name)
        return name == "SA" and ids.sb or oldLookup(name)
    end
    tx.MIXSRC_SA = ids.sa
    radio, values = "unknown-color", {}
    local savedGame = Save.defaults(downtown)
    savedGame.story, savedGame.whoop, savedGame.inside, savedGame.recordsJob = 5, 1, 5, 1
    savedGame.x, savedGame.y = table.unpack(downtown.recordsInterior.safe)
    disk, labels = { [path("gtd-a.sav")] = campaignFixture(savedGame, 10) }, {}
    local custom = loadTool("GrandTheftDrone.lua")
    tick(custom)
    assert(labels["OK/SE - Select"], "Reported momentary SE must override a maintained SF or disabled SH.")
    local support = path("GTD-support.txt")
    assert(string.find(disk[support], "\naction_momentary=SE\nlaunch_binding=SA\nlaunch_mode=maintained\nmap_binding=SC\n"
        .. "missions_binding=SF\nbackpack_binding=SB\npuzzle_input=right_stick_action\n", 1, true))
    assertRedactedDiagnostics(disk[support])
    enterGame(custom)
    tick(custom, tx.EVT_VIRTUAL_ENTER)
    assert(labels["ARCHIVE TERMINAL"] and labels["LEFT"] and not labels["SA"],
        "An advertised but disabled puzzle switch must leave the stick route available.")
    tick(custom, tx.EVT_TOUCH_TAP, { x = 240, y = 296 })
    assert(labels["RECORDS ANNEX"], "Touch back must work on radios without a physical exit key.")

    kinds[ids.sd] = 3
    disk, labels = { [path("gtd-a.sav")] = campaignFixture(savedGame, 10) }, {}
    custom = loadTool("GrandTheftDrone.lua")
    enterGame(custom)
    tick(custom, tx.EVT_VIRTUAL_ENTER)
    assert(labels["SA"] and labels["SB"] and labels["SC"] and labels["SD"],
        "A canonical hardware ID must take precedence over a conflicting menu alias.")

    local alternate = Save.defaults(downtown)
    alternate.mapMapping, alternate.pilotIntroSeen = 6, 1 -- Momentary SE
    values[ids.se], labels = -1024, {}
    seedLegacy(alternate, 11)
    custom = loadTool("GrandTheftDrone.lua")
    enterGame(custom)
    values[ids.se] = 1024
    tick(custom)
    assert(labels["LIPO CITY MAP"], "A remapped momentary switch opens the map.")
    values[ids.se], labels = -1024, {}
    tick(custom)
    assert(labels["LIPO CITY MAP"] and labels["SE - Close map"],
        "A momentary map binding should stay open on release and show the switch to press again.")
    values[ids.se], labels = 1024, {}
    tick(custom)
    assert(labels["Find Bot in the alley"], "Pressing a momentary map switch twice toggles the map.")

    for index in pairs(kinds) do kinds[index] = 0 end
    labels, disk = {}, {}
    local noSwitches = loadTool("GrandTheftDrone.lua")
    tick(noSwitches)
    assert(labels["OK - Select"])
    assert(string.find(disk[support], "\nlaunch_binding=action\nlaunch_mode=action\nmap_binding=pause_menu\n"
        .. "missions_binding=pause_menu\nbackpack_binding=pause_menu\npuzzle_input=right_stick_action\n", 1, true))
    enterGame(noSwitches)
    showCover(noSwitches)
    tick(noSwitches, tx.EVT_VIRTUAL_ENTER)
    tick(noSwitches)
    assert(labels["Find Bot in the alley"], "OK alone must select slots and advance cards.")

    local freeFlight = Save.defaults(downtown)
    freeFlight.story, freeFlight.whoop, freeFlight.pilotIntroSeen, freeFlight.controlCardsSeen = 5, 1, 1, 1
    freeFlight.x, freeFlight.y = 400, 990
    seedLegacy(freeFlight, 12)
    noSwitches = loadTool("GrandTheftDrone.lua")
    enterGame(noSwitches)
    tick(noSwitches, tx.EVT_VIRTUAL_ENTER_LONG)
    tick(noSwitches, tx.EVT_VIRTUAL_ENTER) -- Release the held wheel without selecting a Pause card.
    tick(noSwitches, tx.EVT_TOUCH_TAP, { x = 65, y = 157 })
    showCover(noSwitches)
    assert(labels["DRONE BACKPACK"] and labels["Launch Tiny Whoop"])
    for _ = 1, 4 do tick(noSwitches, tx.EVT_VIRTUAL_NEXT) end
    tick(noSwitches, tx.EVT_VIRTUAL_ENTER)
    assert(showingFlight(), "A button-only radio can launch free flight from the backpack")

    tx.getSwitchInfo, tx.getSourceName, tx.MIXSRC_SA = nil, nil, nil
    tx.getSourceValue, tx.getSourceIndex, radio = oldValue, oldLookup, oldRadio
    firmware = oldFirmware
    tx.LCD_W, tx.LCD_H = oldWidth, oldHeight
    print("PASS runtime switch discovery, disabled source filtering, hardware indexes and button-only fallback")
end

do
    local oldRadio, oldFirmware, oldField = radio, firmware, tx.getFieldInfo
    local oldWidth, oldHeight = tx.LCD_W, tx.LCD_H
    local oldLookup = tx.getSourceIndex
    local names = { SA = ids.sa, SB = ids.sb, SC = ids.sc, SD = ids.sd, SE = ids.se,
        SF = ids.sf, SG = 12, SH = ids.sh }
    local function setSwitch(tool, switch, down)
        values[names[switch]], labels = down and 1024 or -1024, {}
        assert(tick(tool) == 0)
    end
    local family = { SA = 3, SB = 3, SC = 3, SD = 3, SE = 2, SF = 1 }
    local priority = {
        { "tx16smk3-max", "2.12.3", 800, 480, "SH", "SD", "SA", "SB", "controls_radioking_mk3",
            { SA = 3, SB = 3, SC = 3, SD = 3, SE = 3, SF = 2, SG = 3, SH = 2 }, "SC" },
        { "gx15", "2.12.6", 480, 320, "SH", "SD", "SA", "SB", false,
            { SA = 3, SB = 3, SC = 3, SD = 3, SE = 3, SF = 2, SG = 3, SH = 1 } },
        { "t15pro", "2.12.4", 480, 320, "SF", "SD", "SA", "SB", "controls_jumpshark",
            { SA = 3, SB = 3, SC = 3, SD = 3, SE = 2, SF = 2 }, "SA" },
        { "t15h7", "2.12.6", 480, 320, "SF", "SD", "SA", "SB", "controls_jumpshark", family },
        { "gx10", "2.12.6", 320, 240, "SH", "SB", "SE", "SF", false,
            { SA = 1, SB = 3, SC = 3, SD = 1, SE = 3, SF = 3, SG = 1, SH = 1 } },
    }
    for _, spec in ipairs(priority) do
        radio, firmware, tx.LCD_W, tx.LCD_H = spec[1], spec[2], spec[3], spec[4]
        local action, flight, missions, backpack, art, kinds, omitted = table.unpack(spec, 5)
        local actual = {}
        for name, kind in pairs(kinds) do actual[names[name]] = kind end
        tx.getFieldInfo = function(name)
            local letter = string.match(name, "^s([a-h])$")
            local index = letter and names["S" .. string.upper(letter)]
            if index and actual[index] then return { id = index, desc = "Switch " .. string.upper(letter) } end
        end
        tx.getSourceIndex = function(name) return name == "SI" and 40 or oldLookup(name) end
        tx.getSwitchInfo = function(index)
            assert(index ~= 40 or firmware == "2.12.6", "Early firmware must not probe an unverified alias")
            if not omitted or index ~= names[omitted] then
                return { type = actual[index] or 0, name = privateSample }
            end
        end
        local pilot = Save.defaults(downtown)
        pilot.story, pilot.whoop, pilot.pilotIntroSeen = 5, 1, 1
        pilot.controlCardsSeen = art and 0 or 1
        pilot.x, pilot.y = 400, 990
        disk, labels, values, bitmaps = {}, {}, { [ids.thr] = -1024 }, {}
        seedLegacy(pilot, 42)
        local tool = loadTool("GrandTheftDrone.lua")
        local report = disk[path("GTD-support.txt")]
        for field, result in pairs({ action_momentary = action, launch_binding = flight, map_binding = "SC",
            missions_binding = missions, backpack_binding = backpack }) do
            assert(string.find(report, "\n" .. field .. "=" .. result .. "\n", 1, true), radio .. " " .. field)
        end
        local puzzle = radio == "gx10" and "right_stick_action" or "sa_sd_ends"
        assert(string.find(report, "\npuzzle_input=" .. puzzle .. "\n", 1, true))
        setSwitch(tool, action, true)
        setSwitch(tool, action, false)
        showCover(tool)
        assert(labels["SAVE SLOTS"])
        tick(tool, tx.EVT_VIRTUAL_ENTER)
        setSwitch(tool, "SC", true)
        assert(labels["LIPO CITY MAP"])
        values[ids.sc], labels = 0, {}
        tick(tool)
        assert(not next(labels) or labels["LIPO CITY MAP"], "Map stays open across the center detent")
        setSwitch(tool, "SC", false)
        assert(not labels["LIPO CITY MAP"])
        setSwitch(tool, missions, true)
        showCover(tool)
        assert(labels["MISSIONS"] or labels["Main story"], radio .. " must open Missions")
        setSwitch(tool, missions, false)
        setSwitch(tool, backpack, true)
        showCover(tool)
        assert(labels["DRONE BACKPACK"])
        setSwitch(tool, backpack, false)
        setSwitch(tool, flight, true)
        if art then
            for _ = 1, fullSceneTicks do tick(tool) end
            local scale = math.min(tx.LCD_W/480, tx.LCD_H/320)
            assertBands(art, 480, 320, (tx.LCD_W-480*scale)//2, 0, math.floor(scale*100+0.5))
            assert(labels["Drone controls"])
            tick(tool, tx.EVT_VIRTUAL_ENTER)
        end
        tick(tool)
        assert(showingFlight(), radio .. " must launch on the configured switch")
        setSwitch(tool, flight, false)
        local returned, landed = labels["AUTO RETURN"], false
        for _ = 1, 108 do
            labels = {}
            tick(tool)
            returned = returned or labels["AUTO RETURN"]
            if returned and labels["$50 0 SUBS"] and not showingFlight() then landed = true; break end
        end
        assert(returned and landed, radio .. " must return at the other end")
    end
    radio, firmware, tx.getFieldInfo = oldRadio, oldFirmware, oldField
    tx.LCD_W, tx.LCD_H, tx.getSourceIndex, tx.getSwitchInfo = oldWidth, oldHeight, oldLookup, nil
    bitmaps = nil
    print("PASS stock TX16S MK3, GX15, JumpShark T15 Pro/H7 and GX10 bindings, shortcuts, flight and illustrated guides")
end

do
    local previousSettings = tx.getGeneralSettings
    local previousWidth, previousHeight, previousRadio = tx.LCD_W, tx.LCD_H, radio
    tx.LCD_W, tx.LCD_H, radio = 480, 320, "tx15"
    local radioSettings = { language = "FR", imperial = 0, voice = "en" }
    local settingsFile = path("gtd-settings.cfg")
    local previousOpen, catalogs, missing = tx.io.open, {}
    tx.io.open = function(name, mode)
        if mode == "r" and string.match(name, "/gtd%-locale%-%d%d%.tsv$") then
            catalogs[#catalogs+1] = name
            if missing then return end
        end
        return previousOpen(name, mode)
    end
    local function globalSettings(language, units)
        local saved = assert(disk[settingsFile])
        assert(string.find(saved, "\nlanguage=" .. language .. "\n", 1, true))
        assert(string.find(saved, "\nunits=" .. units .. "\n", 1, true))
    end
    tx.getGeneralSettings = function() return radioSettings end
    disk, labels, values = {}, {}, {}
    local tool = loadTool("GrandTheftDrone.lua")
    globalSettings(3, 0)
    assert(labels["Démarrer"] and #catalogs == 1 and catalogs[1] == path("gtd-locale-03.tsv"),
        "Only the inherited language catalog is opened and used")
    assert(not disk[path("gtd-save.key")], "Locale seeding must not create a campaign")
    tick(tool, tx.EVT_TOUCH_TAP, { x = 380, y = 144 })
    tick(tool, tx.EVT_VIRTUAL_NEXT)
    tick(tool, tx.EVT_VIRTUAL_ENTER) -- Use imperial units in the game only.
    tick(tool, tx.EVT_VIRTUAL_PREV)
    tick(tool, tx.EVT_VIRTUAL_ENTER) -- Language picker.
    tick(tool, tx.EVT_VIRTUAL_NEXT)
    tick(tool, tx.EVT_VIRTUAL_ENTER) -- Español.
    globalSettings(1, 1)
    assert(#catalogs == 2 and catalogs[2] == path("gtd-locale-01.tsv"))

    radioSettings = { language = "DE", imperial = 0 }
    tool = loadTool("GrandTheftDrone.lua")
    globalSettings(1, 1)
    enterGame(tool)
    globalSettings(1, 1)

    local legacy = Save.defaults(downtown)
    legacy.language, legacy.units = 4, 1
    disk, labels, values = {}, {}, {}
    seedLegacy(legacy, 320)
    tool = loadTool("GrandTheftDrone.lua")
    enterGame(tool)
    globalSettings(4, 1)

    radioSettings = { language = "unsupported", imperial = 0, voice = "fr" }
    disk, labels, values, catalogs = {}, {}, {}, {}
    loadTool("GrandTheftDrone.lua")
    globalSettings(0, 0)
    assert(#catalogs == 0, "English must not open a locale catalog")

    radioSettings = { language = "FR", imperial = 0 }
    disk, labels, values, catalogs, missing = {}, {}, {}, {}, true
    tool = loadTool("GrandTheftDrone.lua")
    globalSettings(3, 0)
    for _ = 1, 100 do tick(tool) end
    assert(labels["Start game"] and #catalogs == 1, "A missing catalog falls back without drawing-time reads")

    disk, labels, values, catalogs, missing = {}, {}, {}, {}, false
    disk[path("gtd-locale-03.tsv")] = "GTD LOCALE 1\tfr\t19\t1\ntruncated"
    loadTool("GrandTheftDrone.lua")
    globalSettings(3, 0)
    assert(labels["Start game"] and #catalogs == 1, "A truncated catalog uses English")
    tx.io.open = previousOpen
    tx.getGeneralSettings = previousSettings
    tx.LCD_W, tx.LCD_H, radio = previousWidth, previousHeight, previousRadio
    print("PASS radio language and units, one selected catalog, zero English reads, and safe catalog fallback")
end

local glyphDraws, openedFonts = 0, {}
local openLocale = tx.io.open
tx.io.open = function(name, mode)
    if string.match(name, "/gtd%-font%-%d%d%.bin$") then openedFonts[#openedFonts+1] = name end
    return openLocale(name, mode)
end
tx.Bitmap.toMask = function() error("Localized glyphs must not need the bitmap decoder.") end
tx.lcd.drawBitmapPattern = function(mask, x, y)
    local w, h = string.unpack("<I2I2", mask)
    assert(w > 0 and h >= 8 and #mask == w*h+4)
    assert(x >= 0 and x+w <= tx.LCD_W and y >= 0 and y+h <= tx.LCD_H)
    assert(string.find(mask, string.char(255), 5, true), "Localized glyph masks need visible pixels.")
    glyphDraws = glyphDraws+1
end
for _, screen in ipairs({ { 480, 320 }, { 320, 240 }, { 800, 480 } }) do
    tx.LCD_W, tx.LCD_H = screen[1], screen[2]
    for _, language in ipairs({ 2, 5, 6, 7, 8, 11 }) do
        local state = Save.defaults(downtown)
        state.language = language
        disk, values, rectangles, bitmaps = { [path("gtd-a.sav")] = campaignFixture(state, 200) }, {}, nil, nil
        openedFonts = {}
        local previous = glyphDraws
        local localized = loadTool("GrandTheftDrone.lua")
        tick(localized)
        enterGame(localized)
        assert(glyphDraws > previous+3)
        assert(#openedFonts == 1 and openedFonts[1] == path(string.format("gtd-font-%02d.bin", language)),
            "The radio should load only its selected language's font file.")
    end
end
do
    local budget, pool = coldBudget, texturePool
    tx.LCD_W, tx.LCD_H = 480, 320
    coldBudget, texturePool = 109*1024, nil
    local function localizedTool(language)
        local state = Save.defaults(downtown)
        state.story, state.whoop, state.controlCardsSeen = 5, 1, 1
        state.x, state.y, state.language = 581, 659, language
        disk, labels, values, openedFonts = {}, {}, { [ids.thr] = -1024, [ids.sd] = -1024 }, {}
        seedLegacy(state, 321)
        local tool = loadTool("GrandTheftDrone.lua")
        enterGame(tool)
        return tool
    end
    local before = glyphDraws
    localizedTool(3)
    assert(glyphDraws > before and #openedFonts == 1, "The French catalog and compact atlas fit at 109 KiB")

    local standby = localizedTool(5)
    for _ = 1, 200 do tick(standby) end
    assert(#openedFonts == 1, "An atlas above the memory floor must not reopen after a header-size rejection")
    coldBudget = 350*1024
    for _ = 1, 100 do tick(standby) end
    assert(#openedFonts == 1, "Settled world rendering must defer cold font reads")
    before = glyphDraws
    values[ids.ail] = 1024
    for _ = 1, 10 do tick(standby) end
    assert(#openedFonts == 2 and glyphDraws > before, "Map movement with sufficient memory retries the selected atlas")
    assert(not labels["The game stopped."])
    coldBudget, texturePool = budget, pool
    print("PASS 109 KiB French glyphs, one rejected oversized atlas header, and retry after the world wakes")
end
tx.io.open = openLocale
print("PASS packaged Cyrillic, Han, Japanese, Korean and Devanagari at three display sizes without mask bitmap decoding")

tx.LCD_W, tx.LCD_H, radio = 480, 320, "tx15"
local bike = Save.defaults(downtown)
bike.story, bike.whoop, bike.x, bike.y = 5, 1, 400, 990
bike.vehicleSeen = vehicles.ebike.bit | vehicles.whoop.bit
local artLog = path("gtd-image.log")
disk, values, labels, bitmaps = { [path("gtd-a.sav")] = campaignFixture(bike, 200, 17) }, {}, {}, {}
local firstRide = loadTool("GrandTheftDrone.lua")
enterGame(firstRide)
failedBitmap = path("v_ebike_band_16.bmp")
disk[failedBitmap] = "Readable test image"
checkNativeBoundary(firstRide, tx.EVT_VIRTUAL_ENTER, true)
tick(firstRide)
assert(bitmaps[path("v_ebike_band_0.bmp")] and not bitmaps[path("v_ebike_band_16.bmp")]
    and not labels["LiPo City E-bike"])
tick(firstRide)
assert(string.find(disk[artLog], "Retrying / first decode failed", 1, true))
local beforeArt = saved().state
assert(beforeArt.mounted == 1 and beforeArt.vehicleSeen & vehicles.ebike.bit == 0)
tick(firstRide, tx.EVT_VIRTUAL_ENTER)
assert(not labels["LiPo City E-bike"] and bitmaps[path("v_ebike_band_16.bmp")])
showCover(firstRide)
assertBands("v_ebike", 236, 210, 19, 42, 100)
assert(labels["LiPo City E-bike"])
assert(labels["OK/SF - Start ride"])
assert(string.find(disk[artLog], "Recovered on try 2", 1, true))
assert(string.find(disk[artLog], "v_ebike.bmp", 1, true))
labels = {}
tick(firstRide, tx.EVT_VIRTUAL_ENTER)
local rideHint = labels["First ride - Move with the right stick."]
    or labels["First ride - Move with the"] and labels["right stick."]
assert(rideHint and not labels["OK/SF - Dismount e-bike"])
tick(firstRide, tx.EVT_VIRTUAL_ENTER)
local learning = saved().state
assert(learning.mounted == 1 and learning.bikeLesson == 0 and learning.vehicleSeen & vehicles.ebike.bit == 0)
values[ids.ail] = 1024
for _ = 1, 24 do tick(firstRide) end
values[ids.ail] = 0
tick(firstRide)
assert(labels["OK/SF - Dismount e-bike"])
local seen = saved().state
assert(seen.bikeLesson == 1 and seen.x >= beforeArt.x+32 and seen.mounted == 1)
assert(seen.vehicleSeen & vehicles.ebike.bit ~= 0 and seen.vehicleSeen & vehicles.whoop.bit ~= 0)

disk, values, labels, bitmaps = { [path("gtd-a.sav")] = campaignFixture(bike, 200, 17) }, {}, {}, {}
missingBitmaps[path("v_ebike_band_0.bmp")] = true
local compact = loadTool("GrandTheftDrone.lua")
enterGame(compact)
tick(compact, tx.EVT_VIRTUAL_ENTER)
showCover(compact)
assertBands("v_ebike_sd", 118, 105, 19, 42, 200)
assert(string.find(disk[artLog], "Fallback v_ebike_sd", 1, true))

disk, values, labels, bitmaps = {
    [path("gtd-a.sav")] = campaignFixture(bike, 200, 17),
    [path("preview_v_ebike.gtr")] = "Truncated e-bike illustration",
}, {}, {}, {}
rectangles = {}
missingBitmaps[path("v_ebike_sd_band_0.bmp")] = true
local noArt = loadTool("GrandTheftDrone.lua")
enterGame(noArt)
tick(noArt, tx.EVT_VIRTUAL_ENTER)
showCover(noArt)
assert(labels["LiPo City E-bike"] and recordedRectangle(19, 42, 236, 210))
assert(string.find(disk[artLog], "v_ebike.gtr  Illustration unavailable", 1, true))
tick(noArt, tx.EVT_VIRTUAL_ENTER)
assert(saved().state.vehicleSeen & vehicles.ebike.bit == 0)
values[ids.ail] = 1024
for _ = 1, 24 do tick(noArt) end
assert(saved().state.bikeLesson == 1 and saved().state.vehicleSeen & vehicles.ebike.bit == 0)
missingBitmaps = {}
rectangles = nil
print("PASS first ride on the radio, verified art retry, compact fallback, and separate lesson and art progress")

local byBot = Save.defaults(downtown)
byBot.x, byBot.y = downtown.dumpster[1], downtown.dumpster[2]+24
byBot.pilotIntroSeen = 1
disk, values, labels, bitmaps = { [path("gtd-a.sav")] = campaignFixture(byBot, 200) }, {}, {}, {}
local botCard = loadTool("GrandTheftDrone.lua")
enterGame(botCard)
tick(botCard, tx.EVT_VIRTUAL_ENTER)
failedBitmap = path("i_bot_band_16.bmp")
tick(botCard, tx.EVT_VIRTUAL_ENTER)
assert(bitmaps[path("i_bot_band_0.bmp")] and not labels["NEW CONTACT"])
tick(botCard, tx.EVT_VIRTUAL_ENTER)
showCover(botCard)
assertBands("i_bot", 156, 162, 24, 44, 100)
assert(labels["NEW CONTACT"])
assert(string.find(disk[artLog], "i_bot.bmp  Recovered on try 2 and rendered", 1, true))
print("PASS contact introduction waits for verified art on the first visit")

do
    local chatState = Save.defaults(downtown)
    chatState.x, chatState.y = byBot.x, byBot.y
    chatState.pilotIntroSeen, chatState.introduced = 1, 3
    disk, values, labels, bitmaps = { [path("gtd-a.sav")] = campaignFixture(chatState, 200) }, {}, {}, {}
    local chat = loadTool("GrandTheftDrone.lua")
    enterGame(chat)
    local previousBudget = coldBudget
    -- Enough for the actual chat crop, below the preflight for a full intro portrait.
    coldBudget = 210*1024
    tick(chat, tx.EVT_VIRTUAL_ENTER)
    for _ = 1, 6 do
        if bitmaps[path("p_player0.png")] then break end
        tick(chat)
    end
    assert(bitmaps[path("p_player0.png")] and labels.YOU, "Show the chat portrait in a tight memory budget")
    tick(chat, tx.EVT_VIRTUAL_ENTER)
    for _ = 1, 12 do tick(chat) end
    assert(bitmaps[path("p_bot0.png")] and labels.BOTSHREDDER, "Show the new speaker on the next line")
    assert(not bitmaps[path("p_player1.png")] and not bitmaps[path("p_bot1.png")], "Keep chat portraits stable")
    coldBudget = previousBudget
    print("PASS native chat portraits stay visible below the full intro memory budget")
end

do
    local state = Save.defaults(downtown)
    state.story, state.whoop, state.pilotIntroSeen, state.controlCardsSeen = 5, 1, 1, 1
    disk, values, labels = { [path("gtd-a.sav")] = campaignFixture(state, 200) }, { [ids.sd] = -1024 }, {}
    local voltage, reads, fill = 7.68, 0, nil
    tx.getValue = function(source)
        assert(source == "tx-voltage")
        reads = reads+1
        return voltage
    end
    tx.getGeneralSettings = function() return { battMin = 6.6, battMax = 8.4 } end
    local previousDraw, previousText = tx.lcd.drawFilledRectangle, tx.lcd.drawText
    local txX, txY, economyX, economyY
    tx.lcd.drawFilledRectangle = function(x, y, w, h, color, opacity)
        if x >= 50 and x < 85 and y == 15 and h == 6 then fill = w end
        return previousDraw(x, y, w, h, color, opacity)
    end
    tx.lcd.drawText = function(x, y, label, flags)
        if label == "TX" then txX, txY = x, y end
        if label == "$50 0 SUBS" then economyX, economyY = x, y end
        return previousText(x, y, label, flags)
    end
    local field = loadTool("GrandTheftDrone.lua")
    enterGame(field)
    assert(labels.TX and fill == 9, "The transmitter icon should use the real configured battery range")
    local a, b, c, d = txX, txY, economyX, economyY
    assert(a < 75 and b < 30 and c > a and c < 150 and d < 30,
        "Keep TX and the wallet together in the upper-left group")
    values[ids.sd], labels = 1024, {}
    txX, txY, economyX, economyY = nil, nil, nil, nil
    tick(field)
    assert(showingFlight() and txX == a and txY == b and economyX == c and economyY == d,
        "TX and wallet should stay in exactly the same positions in flight")
    local before = reads
    for _ = 1, 12 do tick(field) end
    assert(reads == before, "Battery telemetry should not be queried on every frame")
    voltage, fill, labels = 6.6, nil, {}
    micros = micros+110
    tick(field)
    assert(labels.TX and not fill, "Keep the icon visible at empty")
    voltage, labels = nil, {}
    micros = micros+110
    tick(field)
    assert(not labels.TX, "Hide the transmitter icon when the actual reading is unavailable")
    tx.getValue, tx.getGeneralSettings, tx.lcd.drawFilledRectangle, tx.lcd.drawText = nil, nil, previousDraw, previousText
    print("PASS live radio battery icon shows fill, empty and unavailable states with throttled reads")
end

local atBar = Save.defaults(downtown)
atBar.story, atBar.inside, atBar.pilotIntroSeen = 5, 6, 1
atBar.x, atBar.y = table.unpack(downtown.beerInterior.counter)
disk, values, labels, bitmaps = { [path("gtd-a.sav")] = campaignFixture(atBar, 200) }, {}, {}, {}
local tessCard = loadTool("GrandTheftDrone.lua")
enterGame(tessCard)
tick(tessCard, tx.EVT_VIRTUAL_ENTER)
showCover(tessCard)
assertBands("i_tess", 156, 162, 24, 44, 100)
assert(labels["TESS TAPLINE"])
local barSaves = saved()
assert(barSaves.state.tessSeen == 0)
checkNativeBoundary(tessCard, tx.EVT_VIRTUAL_ENTER, true)
barSaves = saved()
assert(barSaves.state.tessSeen == 1)
print("PASS native Tess portrait loads before acknowledging her introduction in the save")

do
    local previousBudget, previousPool = coldBudget, texturePool
    local open, read, write, bitmapOpen = tx.io.open, tx.io.read, tx.io.write, tx.Bitmap.open
    local fill = tx.lcd.drawFilledRectangle
    local state = Save.defaults(downtown)
    local room = downtown.beerInterior
    state.story, state.inside, state.pilotIntroSeen, state.tessSeen = 5, 6, 1, 1
    state.x, state.y = table.unpack(room.regulars)
    disk, values, labels = { [path("gtd-a.sav")] = campaignFixture(state, 201) }, {}, {}
    local bar = loadTool("GrandTheftDrone.lua")
    enterGame(bar)
    coldBudget, texturePool = 33*1024, nil

    local expectedFile, portrait, pixels, count, fills, writes
    local slabs, slabReads, slabBytes
    local left, top, width, height = 20, 241, 56, 57
    tx.io.open = function(filename, mode)
        local handle = open(filename, mode)
        if string.match(filename, "/preview_p_.+%.gtr$") then
            assert(string.match(filename, "_pixels%.gtr$"), "Do not substitute a block portrait in live dialogue")
            if filename == expectedFile then portrait, pixels = handle, {} end
        end
        return handle
    end
    tx.io.read = function(handle, bytes)
        local data = read(handle, bytes)
        if handle == portrait and bytes > 6 then
            slabs, slabReads, slabBytes = slabs+1, slabReads+1, slabBytes+bytes
            assert(bytes <= 64*2*4 and #data == bytes, "Read at most four complete portrait rows at once")
        end
        return data
    end
    tx.io.write = function(filename, data)
        if string.match(filename, "%.sealed$") or string.match(filename, "high%.auth$") then writes = writes+1 end
        return write(filename, data)
    end
    tx.Bitmap.open = function(filename)
        assert(not string.match(filename, "/p_.+%.png$"), "33 KiB cannot admit a native dialogue bitmap")
        return bitmapOpen(filename)
    end
    tx.lcd.drawFilledRectangle = function(x, y, w, h, color, opacity)
        if pixels and x >= left and x+w <= left+width and y >= top and y+h <= top+height then
            fills = fills+1
            for row = y-top, y-top+h-1 do
                for col = x-left, x-left+w-1 do
                    local index = row*width+col+1
                    assert(not pixels[index], "The retained portrait must paint each pixel once")
                    pixels[index], count = color, count+1
                end
            end
        end
        return fill(x, y, w, h, color, opacity)
    end

    local function advance(event)
        fills, writes, slabs = 0, 0, 0
        assert(tick(bar, event) == 0 and not labels["The game stopped."])
        assert(fills <= 112 and (fills == 0 or writes == 0),
            "The portrait stream must bound LCD work and leave save callbacks clear")
        assert(slabs <= 1, "Portrait painting may transfer one row slab per callback")
    end
    local function checkSpeaker(label, name)
        expectedFile, portrait, pixels, count = path("preview_" .. name .. "_pixels.gtr"), nil, nil, 0
        slabReads, slabBytes = 0, 0
        labels = {}
        advance(tx.EVT_VIRTUAL_ENTER)
        for _ = 1, 50 do
            if count == width*height then break end
            advance()
        end
        assert(labels[label] and count == width*height, "Complete the original portrait at 33 KiB: " .. label)
        assert(slabReads == 17 and slabBytes == 64*66*2, "Stream every original row once in four-row slabs")
        local file = assert(io.open(dir .. "../GTD/preview_" .. name .. "_pixels.gtr", "rb"))
        local data = file:read("*a")
        file:close()
        assert(#data == 6+64*66*2 and string.sub(data, 1, 4) == "GTP1")
        -- Compare the pixels painted on the real dialogue path with the original 565 raster.
        for y = 0, 65 do
            local a, b = (y*height+33)//66, ((y+1)*height+33)//66
            for x = 0, 63 do
                local u, v = (x*width+32)//64, ((x+1)*width+32)//64
                local color = string.unpack("<I2", data, (y*64+x)*2+7)
                local r, g, b5 = color >> 11, (color >> 5) & 63, color & 31
                local rgb = ((r << 3 | r >> 2) << 16) | ((g << 2 | g >> 4) << 8) | (b5 << 3 | b5 >> 2)
                for row = a, b-1 do
                    for col = u, v-1 do assert(pixels[row*width+col+1] == rgb, "Retain original portrait colors") end
                end
            end
        end
        for _ = 1, 4 do advance() end
        assert(fills == 0, "Hold the completed portrait in the LCD without repainting")
        expectedFile, pixels = nil, nil
    end

    checkSpeaker("IPA REGULAR", "p_ipaRegular0")
    checkSpeaker("YOU", "p_player0")
    checkSpeaker("TAPROOM REGULAR", "p_tapRegular0")
    advance(tx.EVT_VIRTUAL_EXIT)
    labels = {}
    advance(tx.EVT_VIRTUAL_EXIT)
    for _ = 1, 4 do advance() end
    assert(labels.PAUSE, "RTN must still close the conversation and then open Pause")
    tx.io.open, tx.io.read, tx.io.write, tx.Bitmap.open, tx.lcd.drawFilledRectangle = open, read, write, bitmapOpen, fill
    coldBudget, texturePool = previousBudget, previousPool
    print("PASS 33 KiB Beer Goggles dialogues stream exact pixels in one slab per callback and leave RTN live")
end

do
    local previousFirmware, available, oldPool = firmware, coldBudget, texturePool
    local previousMissing, previousBadHeight = missingBitmaps, badHeightBitmap
    local encounters = import("data.encounters")
    local captain = encounters.people.vanny
    local function hasLine()
        for line in pairs(labels) do
            if string.find(line, "Can't talk.", 1, true) then return true end
        end
    end

    firmware = "2.12.6"
    for _, run in ipairs({ { 690, "bands" }, { 50, "pixels" }, { 50, "corrupt" } }) do
        local budget, appearance = table.unpack(run)
        local state = Save.defaults(downtown)
        state.story, state.whoop, state.pilotIntroSeen, state.shortcutLessons = 5, 1, 1, 7
        state.x, state.y = table.unpack(downtown[encounters.arenaGuests.vanny])
        disk, values, labels, bitmaps = {}, {}, {}, {}
        missingBitmaps, badHeightBitmap = {}, nil
        seedLegacy(state, 355)
        coldBudget, texturePool = 802*1024, { resident = 0, peak = 0 }
        local pits = loadTool("GrandTheftDrone.lua")
        enterGame(pits)
        coldBudget = budget*1024
        if appearance == "corrupt" then
            disk[path("preview_i_vanny_pixels.gtr")] = "GTP1truncated"
            disk[path("preview_p_vanny0_pixels.gtr")] = "GTP1truncated"
            missingBitmaps[path("p_vanny0.png")] = true
        end

        labels, bitmaps = {}, {}
        tapSF(pits)
        if appearance == "pixels" then
            assert(tick(pits) == 0 and not labels["NEW CONTACT"])
            checkNativeBoundary(pits, tx.EVT_VIRTUAL_EXIT, true)
            assert(tick(pits) == 0 and labels.PAUSE and saved().state.introduced & captain.introBit == 0,
                "RTN pauses a portrait that is still streaming without acknowledging it")
            assert(tick(pits, tx.EVT_VIRTUAL_EXIT) == 0)
            labels = {}
        end
        for _ = 1, 145 do
            if labels["NEW CONTACT"] then break end
            tick(pits)
        end
        assert(labels["CAPT VANNY"] and labels["NEW CONTACT"] and not labels["The game stopped."])
        assert(saved().state.introduced & captain.introBit == 0)
        if appearance == "bands" then
            assertBands("i_vanny", 156, 162, 24, 44, 100)
        elseif appearance == "pixels" then
            assert(exactPortraitShown(disk[path("gtd-image.log")], "i_vanny"))
        else
            assert(string.find(disk[path("gtd-image.log")], "i_vanny.gtr  Illustration unavailable", 1, true))
        end

        labels, bitmaps = {}, {}
        tapSF(pits)
        for _ = 1, 12 do assert(tick(pits) == 0) end
        assert(hasLine() and saved().state.introduced & captain.introBit ~= 0)
        assert(tick(pits, tx.EVT_VIRTUAL_EXIT) == 0 and not labels["The game stopped."])
        labels = {}
        tapSF(pits)
        assert(hasLine() and not labels["NEW CONTACT"], "Dismissed portraits must not reappear when a pilot speaks again")
        tapSF(pits)
        labels = {}
        checkNativeBoundary(pits, tx.EVT_VIRTUAL_EXIT, true)
        assert(tick(pits) == 0 and labels.PAUSE and not labels["The game stopped."])
    end
    firmware, coldBudget, texturePool = previousFirmware, available, oldPool
    missingBitmaps, badHeightBitmap = previousMissing, previousBadHeight
    print("PASS Blue Beast Capt Vanny first contact and repeat dialogue with bands, exact pixels, and corrupt portrait data")
end

do
    local atBench = Save.defaults(downtown)
    atBench.story, atBench.inside, atBench.pilotIntroSeen = 5, 1, 1
    atBench.x, atBench.y = table.unpack(downtown.interior.blunte)
    disk, values, labels, bitmaps = { [path("gtd-a.sav")] = campaignFixture(atBench, 200) }, {}, {}, {}
    local shop = loadTool("GrandTheftDrone.lua")
    enterGame(shop)
    tick(shop, tx.EVT_VIRTUAL_ENTER)
    showCover(shop)
    assertBands("i_blunte", 156, 162, 24, 44, 100)
    assert(labels["Chuggy-FPV"] and saved().state.blunteSeen == 0)
    checkNativeBoundary(shop, tx.EVT_VIRTUAL_ENTER, true)
    tick(shop)
    local heardDataLead
    for line in pairs(labels) do
        if string.find(line, "tape carries", 1, true) then heardDataLead = true end
    end
    assert(saved().state.blunteSeen == 1 and heardDataLead)
    print("PASS native Chuggy-FPV optional follow-up, portrait, and first-meeting acknowledgment")
end

labels, disk, bitmaps, sceneReads = {}, {}, {}, {}
coldBudget, texturePool = 290*1024, { resident = 0, peak = 0 }
local beforeOpening = themeCues
local cold = loadTool("GrandTheftDrone.lua", true)
tick(cold, tx.EVT_VIRTUAL_ENTER)
assert(labels["Loading artwork..."] and not labels["Start game"] and themeCues == beforeOpening)
showCover(cold)
assertBands("boot_sd", 240, 160, 0, 0, 200)
assert(not sceneReads[path("boot_band_0.bmp")], "An incomplete full cover must never consume the compact reserve")
assert(themeCues == beforeOpening+1, "A constrained cold start queues one cue when it displays the cover.")
assert(string.find(disk[artLog], "240x160 in 10 bands", 1, true))
assert(texturePool.peak <= 112*1024)
coldBudget, texturePool, sceneReads = 802*1024, nil, nil
print("PASS the first Run event keeps the splash and compact bands draw under a constrained texture budget")

do
    local campaign = Save.defaults(downtown)
    campaign.story, campaign.pilotIntroSeen = 5, 1
    disk, labels, values = {}, {}, {}
    seedLegacy(campaign, 200)
    coldBudget, texturePool = 290*1024, { resident = 0, peak = 0 }
    local tool = loadTool("GrandTheftDrone.lua")
    tick(tool, tx.EVT_VIRTUAL_ENTER)
    showCover(tool)
    assert(labels["Choose a save slot"] and texturePool.resident > 0)

    local write, residentAtWrite = tx.io.write
    tx.io.write = function(name, data)
        if name == path("gtd-a.sealed") or name == path("gtd-b.sealed") then
            residentAtWrite = residentAtWrite or texturePool.resident
        end
        write(name, data)
    end
    tick(tool, tx.EVT_VIRTUAL_ENTER)
    tx.io.write = write
    assert(residentAtWrite == 0 and saved().seq > 200, "Release slot artwork before the first campaign checkpoint.")
    coldBudget, texturePool = 802*1024, nil
    print("PASS slot artwork is released before the first authenticated campaign save")
end

do
    labels, disk, bitmaps, rectangles = {}, {}, {}, {}
    badHeightBitmap = path("boot_band_32.bmp")
    texturePool, sceneReads = { resident = 0, peak = 0 }, {}
    local before = themeCues
    local splash = loadTool("GrandTheftDrone.lua", true)
    tick(splash)
    tick(splash)
    assert(not bitmaps[path("boot_band_0.bmp")] and labels["Loading artwork..."])
    assert(themeCues == before, "Failed art decode must not start the opening cue early.")
    micros = micros+340
    for _ = 1, fullSceneTicks do
        assert(tick(splash) == 0)
        if bitmaps[path("boot_band_304.bmp")] then break end
    end
    assertBands("boot", 480, 320, 0, 0, 100)
    assert(texturePool.resident > 0 and themeCues == before, "First paint the cover with no queued cue")

    local testDirectory = string.match(arg[0] or "", "^(.*[/\\])") or ""
    local SdBudget = dofile(testDirectory .. "sd_budget.lua")
    local budget = { bytesPerSecond = 120*1024, latencyMs = 12, bufferBytes = 2048, refillBytes = 512 }
    local storage = SdBudget.new(budget)
    local open, read, write, seek = tx.io.open, tx.io.read, tx.io.write, tx.io.seek
    local bitmap, play = tx.Bitmap.open, tx.playFile
    local titleReads = {}
    local function charge(bytes) storage:gameIO(micros*10, bytes) end
    tx.io.open = function(...) charge(0); return open(...) end
    tx.io.read = function(...)
        local data = read(...)
        charge(data and #data or 0)
        return data
    end
    tx.io.write = function(handle, data) charge(#data); return write(handle, data) end
    tx.io.seek = function(...) charge(0); return seek(...) end
    tx.Bitmap.open = function(name)
        local filename = assert(string.match(name, "^/SCRIPTS/GTD/(.+)$"))
        local file = assert(io.open(dir .. "../GTD/" .. filename, "rb"))
        local bytes = file:seek("end")
        file:close()
        charge(bytes)
        if string.find(filename, "rooftop_menu_band_", 1, true) then
            titleReads[#titleReads+1] = { micros*10, bytes }
        end
        return bitmap(name)
    end
    local cue = assert(io.open(dir .. "../GTD/theme.wav", "rb"))
    local pcmBytes = cue:seek("end")-44
    cue:close()
    tx.playFile = function(name)
        if name == path("theme.wav") then storage:startAudio(micros*10, pcmBytes) end
        return play(name)
    end
    labels, rectangles = {}, {}
    assert(tick(splash) == 0 and texturePool.resident == 0 and themeCues == before,
        "Release the painted cover before asking EdgeTX to play the theme")
    assert(tick(splash, tx.EVT_VIRTUAL_ENTER) == 0 and themeCues == before+1,
        "Queue exactly one theme in the callback after releasing artwork")
    local cueQueuedAt = micros
    micros = cueQueuedAt+195
    assert(tick(splash, tx.EVT_TOUCH_TAP, { x = 240, y = 160 }) == 0)
    micros = cueQueuedAt+410
    assert(tick(splash) == 0 and themeCues == before+1)
    storage:advance(micros*10)
    assert(storage.gameOperations == 0 and storage.underrunBytes == 0 and next(labels) == nil and #rectangles == 0,
        "Protect the queued cue and retained LCD while OK and touch are pressed")
    rectangles = nil

    assert(tick(splash) == 0 and not labels["Loading artwork..."])
    showCover(splash)
    assert(labels["Start game"] and sceneReads[path("rooftop_menu_band_0.bmp")])
    assertBands("rooftop_menu", 480, 320, 0, 0, 100)
    storage:advance(micros*10)
    tx.io.open, tx.io.read, tx.io.write, tx.io.seek = open, read, write, seek
    tx.Bitmap.open, tx.playFile = bitmap, play
    assert(#titleReads == 20 and storage.gameOperations >= #titleReads and storage.underrunBytes == 0
        and storage.audioOverlapMs == 0, "The modeled card must transfer the actual title with no audio overlap")
    for i = 2, #titleReads do
        assert(titleReads[i][1] > titleReads[i-1][1], "Only one buffered title band may be read per callback")
    end

    -- Reproduce the previous same-cue title preloading with the same packaged bands and cadence.
    local overlapping = SdBudget.new(budget)
    overlapping:startAudio(0, pcmBytes)
    for _, item in ipairs(titleReads) do overlapping:gameIO(item[1]-titleReads[1][1]+40, item[2]) end
    overlapping:advance(4000)
    assert(overlapping.audioOverlapMs > 0 and overlapping.underrunBytes > 0,
        "The slow-card workload must be able to expose an overlapping startup read")
    print(string.format("PASS 120 KiB/s SD profile with 12 ms latency and 2 KiB audio buffer: %.0f underrun bytes with prior preloading, 0 with isolated playback",
        overlapping.underrunBytes))

    -- Physical TX-15, EdgeTX 2.12.6: 483 KiB/s read floor and 50 ms for each of three 480x18 bitmap loads.
    -- Treat the entire bitmap call as possible SD contention. The calibration does not time firmware WAV refills.
    local function replayMeasuredTitle(competing)
        local model = SdBudget.new({ bytesPerSecond = 483*1024, refillLatencyMs = 12 })
        model:startAudio(0, pcmBytes)
        for index, item in ipairs(titleReads) do
            local at = competing and 40+((index-1)//2)*40 or item[1]-cueQueuedAt*10
            model:gameIO(at, item[2], 50)
        end
        model:advance(6000)
        return model
    end
    local measuredOverlap, measuredIsolated = replayMeasuredTitle(true), replayMeasuredTitle(false)
    assert(measuredOverlap.underrunBytes > 0 and measuredIsolated.underrunBytes == 0
        and measuredIsolated.audioOverlapMs == 0 and measuredOverlap.gameBytes == measuredIsolated.gameBytes,
        "The new startup must protect playback even when measured bitmap calls guide contention")
    print(string.format("PASS calibrated TX-15 bitmap contention replay: %.0f possible underrun bytes before, 0 with isolated playback",
        measuredOverlap.underrunBytes))

    openDiagnosticsFromTitle(splash)
    tick(splash, tx.EVT_VIRTUAL_NEXT)
    tick(splash, tx.EVT_VIRTUAL_ENTER)
    assert(labels["Recent image loads"] and labels["GTD-support.txt"])
    assert(string.find(disk[artLog], "boot.bmp  Recovered on try 2 and rendered", 1, true))
    assert(themeCues == before+1)

    texturePool, sceneReads = nil, {}
    disk, labels = {}, {}
    local exiting = loadTool("GrandTheftDrone.lua", true)
    showCover(exiting)
    assert(themeCues == before+2 and not sceneReads[path("rooftop_menu_band_0.bmp")])
    assert(tick(exiting, tx.EVT_VIRTUAL_EXIT) == 1, "RTN exits during the audible cover")

    disk, labels, sceneReads = {}, {}, {}
    local unsafe = loadTool("GrandTheftDrone.lua", true)
    showCover(unsafe)
    assert(themeCues == before+3)
    labels, internal = {}, 5
    for _ = 1, 12 do tick(unsafe) end
    assert(labels["RF CHECK FAILED"] and not labels["Start game"] and not sceneReads[path("rf_warning_band_0.bmp")],
        "An enabled RF module blocks immediately without additional art reads during the cue")
    assert(tick(unsafe, tx.EVT_VIRTUAL_EXIT) == 1)

    local muted = Save.defaults(downtown)
    muted.music = 0
    internal, disk, labels, bitmaps, sceneReads = 0, {}, {}, {}, {}
    seedLegacy(muted, 49)
    local quiet = loadTool("GrandTheftDrone.lua", true)
    showCover(quiet)
    assertBands("boot", 480, 320, 0, 0, 100)
    assert(sceneReads[path("rooftop_menu_band_0.bmp")] and themeCues == before+3,
        "A muted cover can start preparing title art as soon as it has painted")
    tick(quiet, tx.EVT_VIRTUAL_ENTER)
    showCover(quiet)
    assert(labels.Continue and themeCues == before+3)
    print("PASS native cover paints and releases before the theme, holds through playback with RTN and RF live, and preloads immediately when muted")
end

disk, values, labels, bitmaps = {
    [artLog] = "boot.bmp  Preparing / 420 KB free\n"
        .. "i_bot.bmp  Decoded 156x162 in 11 bands / awaiting first draw\n",
    [path("gtd-a.sav")] = campaignFixture(byBot, 200),
}, {}, {}, {}
sceneReads = {}
beforeOpening = themeCues
local resumedArt = loadTool("GrandTheftDrone.lua", true)
showCover(resumedArt)
assertBands("boot_sd", 240, 160, 0, 0, 200)
assert(not sceneReads[path("boot_band_0.bmp")] and themeCues == beforeOpening+1)
finishOpeningCue(resumedArt)
enterGame(resumedArt)
tick(resumedArt, tx.EVT_VIRTUAL_ENTER)
tick(resumedArt, tx.EVT_VIRTUAL_ENTER)
for _ = 1, 145 do
    if labels["NEW CONTACT"] then break end
    tick(resumedArt)
end
assert(labels["NEW CONTACT"] and exactPortraitShown(disk[artLog], "i_bot"))
assert(not sceneReads[path("i_bot_band_0.bmp")])
assert(not bitmaps[path("p_bot0.png")])
print("PASS interrupted splash recovers with compact artwork and Botshredder still uses the original portrait")

for _, kib in ipairs({ 109, 150 }) do
    disk, labels, bitmaps, sceneReads, coldBudget = {}, {}, {}, {}, kib*1024
    beforeOpening = themeCues
    local lowMemory = loadTool("GrandTheftDrone.lua", true)
    showCover(lowMemory)
    assert(next(sceneReads) == nil, "Low heap must prevent firmware bitmap allocation")
    assert(string.find(disk[artLog], "boot%.gtr  [^\r\n]*[Rr]endered"), "Paint the illustrated splash at " .. kib .. " KiB")
    assert(not labels["Start game"] and themeCues == beforeOpening+1)
    finishOpeningCue(lowMemory)
    showCover(lowMemory)
    assert(labels["Start game"] and themeCues == beforeOpening+1)
    assert(string.find(disk[artLog], "rooftop_menu%.gtr  [^\r\n]*[Rr]endered"), "Paint the illustrated title at " .. kib .. " KiB")
    assert(next(sceneReads) == nil and next(bitmaps) == nil)
end
sceneReads, coldBudget = nil, 802*1024
print("PASS modern TX-15 keeps illustrated splash and title at 109 and 150 KiB without native bitmap opens")

do
    local memory = tx.getAvailableMemory
    tx.getAvailableMemory = function() return 1000 end
    radio, disk, labels, bitmaps, sceneReads = "tx15-simu", {}, {}, {}, {}
    local simulated = loadTool("GrandTheftDrone.lua", true)
    showCover(simulated)
    assertBands("boot", 480, 320, 0, 0, 100)
    finishOpeningCue(simulated)
    showCover(simulated)
    assert(bitmaps[path("rooftop_menu_band_0.bmp")], "Companion must render the menu artwork too")

    tx.getAvailableMemory = function() return 0 end
    radio, disk, labels, bitmaps, sceneReads = "tx15", {}, {}, {}, {}
    local emptyRadio = loadTool("GrandTheftDrone.lua", true)
    for _ = 1, 12 do tick(emptyRadio) end
    assert(next(sceneReads) == nil and labels["GRAND THEFT"],
        "Zero reported memory on physical hardware must block firmware bitmap allocation")
    tx.getAvailableMemory, sceneReads, bitmaps = memory, nil, nil
    print("PASS Companion placeholder memory is treated as unavailable and the radio zero guard remains active")
end

local archive = Save.defaults(downtown)
archive.story, archive.whoop, archive.inside, archive.recordsJob = 5, 1, 5, 1
archive.x, archive.y = table.unpack(downtown.recordsInterior.safe)
disk, values, labels, bitmaps = { [path("gtd-a.sav")] = campaignFixture(archive, 300) }, {}, {}, {}
local terminal = loadTool("GrandTheftDrone.lua")
enterGame(terminal)
tick(terminal, tx.EVT_VIRTUAL_ENTER)
assert(labels["ARCHIVE TERMINAL"] and labels["SA"] and labels["SD"])
values[ids.sc], values[ids.sd] = 1024, 1024
tick(terminal)
assert(not labels["LIPO CITY MAP"], "Archive switches must remain puzzle-only while the terminal is open")
labels = {}
tick(terminal, tx.EVT_VIRTUAL_EXIT)
assert(not labels["ARCHIVE TERMINAL"] and labels["RECORDS ANNEX"])
print("PASS packaged TX-15 puzzle inputs and map-switch isolation")

do
    local buyer = Save.defaults(downtown)
    buyer.story, buyer.whoop, buyer.cash, buyer.inside = 5, 1, 650, 1
    buyer.x, buyer.y = table.unpack(downtown.interior.talk)
    buyer.vehicleSeen = vehicles.whoop.bit | vehicles.cine.bit | vehicles.freestyle.bit | vehicles.mavix.bit
    disk, labels, values, bitmaps = { [path("gtd-a.sav")] = campaignFixture(buyer, 303) }, {}, {}, {}
    local shop = loadTool("GrandTheftDrone.lua")
    enterGame(shop)
    values[ids.sb] = 1024
    tick(shop)
    showCover(shop)
    assert(labels["DRONE BACKPACK"])
    for _ = 1, 3 do tick(shop, tx.EVT_VIRTUAL_NEXT) end
    assert(not labels["DJX Mavix 8K"] and not bitmaps[path("v_mavix_band_0.bmp")])
    values[ids.sb] = -1024
    tick(shop)
    tick(shop, tx.EVT_VIRTUAL_ENTER)
    assert(labels["JB'S FPV SHOP"] and labels["Buy drones"])
    tick(shop, tx.EVT_VIRTUAL_ENTER)
    assert(labels["DRONE SHOP"] and labels["DJX Mavix 8K"] and labels["$575"])
    for _ = 1, 2 do tick(shop, tx.EVT_VIRTUAL_NEXT) end
    assert(not bitmaps[path("v_mavix_band_0.bmp")] and saved().state.mavix == 0)
    tick(shop, tx.EVT_VIRTUAL_ENTER)
    showCover(shop)
    assertBands("v_mavix", 236, 210, 19, 42, 100)
    local purchased = saved().state
    assert(purchased.mavix == 1 and purchased.equipped == 4 and purchased.cash == 75)
    assert(purchased.vehicleSeen & vehicles.mavix.bit == 0, "Older preview bits must not consume a purchase reveal")
    print("PASS modeled TX-15 equipment-only backpack, JB shop purchase, and first acquisition art")
end

do
    local visitor = Save.defaults(downtown)
    visitor.story, visitor.whoop, visitor.pilotIntroSeen = 5, 1, 1
    visitor.x, visitor.y = table.unpack(downtown.mavixBroker)
    disk, labels, values, bitmaps = { [path("gtd-a.sav")] = campaignFixture(visitor, 304) }, {}, {}, {}
    local academy = loadTool("GrandTheftDrone.lua")
    enterGame(academy)
    local storefront = path("s_academy.png")
    for _ = 1, 8 do
        if bitmaps[storefront] then break end
        tick(academy)
    end
    assert(bitmaps[storefront] and bitmaps[storefront][3] == 100, "The academy storefront needs readable native art")
    bitmaps = {}
    checkNativeBoundary(academy, tx.EVT_VIRTUAL_ENTER, false)
    assert(saved().state.inside == 0)
    checkNativeBoundary(academy, nil, true)
    assert(saved().state.inside == 8)
    for _ = 1, 4 do tick(academy) end
    local centerTile = path("ac1_1.png")
    local _, tileHeight = imageSize(centerTile)
    assert(tileHeight == 96 and bitmaps[centerTile][3] >= 180, "The academy floor must use the packaged native tile")
    checkNativeBoundary(academy, tx.EVT_VIRTUAL_ENTER, false)
    assert(saved().state.inside == 8)
    checkNativeBoundary(academy, nil, true)
    assert(saved().state.inside == 0)
    print("PASS packaged academy storefront, staged authenticated entry and exit, and native room tile")
end

do
    local available, previousFirmware = coldBudget, firmware
    firmware = "2.12.6"
    for _, budget in ipairs({ 690, 69 }) do
        local examSave = Save.defaults(downtown)
        examSave.story, examSave.whoop, examSave.inside, examSave.faaCase = 5, 1, 3, 3
        examSave.x, examSave.y = table.unpack(import("data.airspace").room.examDesk)
        disk, labels, bitmaps = { [path("gtd-a.sav")] = campaignFixture(examSave, 310) }, {}, {}
        values = { [ids.sa] = -1024, [ids.sb] = -1024, [ids.sc] = -1024, [ids.sd] = -1024 }
        local licensed = loadTool("GrandTheftDrone.lua")
        enterGame(licensed)
        tick(licensed, tx.EVT_VIRTUAL_ENTER)
        showCover(licensed)
        assertBands("i_elliot", 156, 162, 24, 44, 100)
        assert(labels["ELLIOT BIXLEY"] and saved().state.elliotSeen == 0)
        checkNativeBoundary(licensed, tx.EVT_VIRTUAL_ENTER, true)
        tick(licensed)
        for _ = 1, #import("data.part107").intake do tick(licensed, tx.EVT_VIRTUAL_ENTER) end
        tick(licensed)
        assert(saved().state.elliotSeen == 1)
        assert(labels["FAA / PART 107"] and labels["Elliot Bixley"] and labels["C SC"] and labels["D SD"])
        labels = {}
        values[ids.sc] = 0
        tick(licensed)
        assert(not labels["CORRECT"] and not labels["INCORRECT"])
        local switches = { ids.sa, ids.sb, ids.sc, ids.sd }
        local liveExam = import("ui.part107").new({}, saved().state.examSeed, 0)
        for i, question in ipairs(liveExam.questions) do
            labels = {}
            local switch = switches[question.correct]
            values[switch] = values[switch] == 1024 and -1024 or 1024
            checkNativeBoundary(licensed, nil, true)
            tick(licensed)
            assert(labels["CORRECT"] and not labels["LIPO CITY MAP"] and not labels["DRONE"])
            if i < #liveExam.questions then
                assert((saved().state.examAnswers >> ((i-1)*3)) & 7 == question.correct)
            else
                coldBudget, bitmaps, texturePool = budget*1024, {}, { resident = 0, peak = 0 }
            end
            tapSF(licensed)
        end
        for _ = 1, fullSceneTicks+4 do tick(licensed) end
        assert((labels["CERTIFICATE ISSUED"] or labels["CERTIFICATE"] and labels["ISSUED"]) and labels["5/5 correct"])
        if budget == 690 then assertBands("faa_certificate", 480, 320, 0, 0, 100)
        else assert(compactShown(disk[path("gtd-image.log")], "faa_certificate")) end
        assert(texturePool.resident == 0, "The certificate should release its decoded artwork after first paint.")
        labels, bitmaps, rectangles = {}, {}, {}
        for _ = 1, 25 do assert(tick(licensed) == 0) end
        assert(next(labels) == nil and next(bitmaps) == nil and #rectangles == 0)
        if budget == 69 then tick(licensed, tx.EVT_VIRTUAL_EXIT) else tapSF(licensed) end
        assert(saved().state.partCert == 1 and not labels["5/5 correct"])
        coldBudget, texturePool, rectangles = available, nil, nil
    end
    firmware = previousFirmware
    print("PASS TX-15 exam switch ends, middle ignored, same switch reused, and SF feedback")
    print("PASS TX-15 award at 690 and 69 KiB holds its frame without keeping decoded artwork and dismisses by SF or RTN")
end

do
    local available, openBitmap, write = coldBudget, tx.Bitmap.open, tx.io.write
    local previousFirmware = firmware
    firmware = "2.12.6"
    local artLog, report = path("gtd-image.log"), path("GTD-support.txt")
do
    local state = Save.defaults(downtown)
    state.story, state.whoop, state.inside = 5, 1, 1
    state.x, state.y = table.unpack(downtown.interior.solderBench)
    disk, values, labels = { [path("gtd-a.sav")] = campaignFixture(state, 354) }, {}, {}
    local bench = loadTool("GrandTheftDrone.lua")
    enterGame(bench)
    tapSF(bench)
    tapSF(bench)
    tick(bench) -- The new work order is saved before the soldering view is painted.
    assert(labels["Solder the red wire"] and not labels["Left end"] and not labels["Right end"])
    assert(not labels["Aim for 5V"] and labels["5V"] and labels["RTN - Cancel order"])

    local triangle, text, fill = tx.lcd.drawFilledTriangle, tx.lcd.drawText, tx.lcd.drawFilledRectangle
    local padY, fcSide, uart = { {}, {} }, nil, nil
    local wirePrint, aimHint, repairMark
    tx.lcd.drawText = function(x, y, value, flags)
        if x >= 183 and x <= 290 and y >= 104 and y <= 235 then wirePrint = value end
        if y >= 109 and y <= 219 and (x < 130 or x >= 346) then
            local side = x < 130 and 1 or 2
            padY[side][value] = y+6
            local port = string.match(value, "^TX([1-6])$")
            if port then fcSide, uart = side, port end
        end
        text(x, y, value, flags)
    end
    tx.lcd.drawFilledRectangle = function(x, y, w, h, color, opacity)
        if y >= 88 and y < 244 then
            if color == 0x74e3c5 then aimHint = true end
            if color == 0xf17075 then repairMark = true end
        end
        fill(x, y, w, h, color, opacity)
    end
    tx.lcd.drawFilledTriangle = function(x, y, u, v, a, b, color)
        assert(math.min(x, u, a) >= 0 and math.max(x, u, a) < tx.LCD_W)
        assert(math.min(y, v, b) >= 0 and math.max(y, v, b) < tx.LCD_H)
        triangle(x, y, u, v, a, b, color)
    end
    local function step(event)
        rectangles, labels = {}, {}
        wirePrint, aimHint, repairMark = nil, false, false
        assert(tick(bench, event) == 0 and not labels["The game stopped."])
    end
    local function colorPrompt(color)
        assert(labels["Solder the " .. color .. " wire"] and not labels["Left end"] and not labels["Right end"],
            "Soldering should identify the wire by color and leave the board side open")
        assert(not wirePrint and not aimHint and not repairMark, "The receiver wire and pads must give no placement hints")
    end
    local function tip()
        -- The LCD rounds the fill's two endpoints, so a moving 5px tip can
        -- span four to six pixels. Identify it by its enclosing outline.
        for i = #rectangles, 2, -1 do
            local inner, outer = rectangles[i], rectangles[i-1]
            local x, y, w, h = table.unpack(inner)
            local left, top = x-outer[1], y-outer[2]
            local right, bottom = outer[3]-w-left, outer[4]-h-top
            if y >= 87 and y < 244 and math.abs(w-5) <= 1 and math.abs(h-5) <= 1
                and left >= 0 and left <= 2 and top >= 0 and top <= 2
                and right >= 0 and right <= 2 and bottom >= 0 and bottom <= 2
                and left+right >= 1 and top+bottom >= 1 then
                return x+(w-1)/2, y+(h-1)/2
            end
        end
    end
    local function aim(side, pad)
        local x, y = side == 1 and 130 or 346, assert(padY[side][pad], pad)
        for _ = 1, 280 do
            local atX, atY = tip()
            assert(atX and atY, "The live iron tip must be present at each end")
            local dx, dy = x-atX, y-atY
            local distance = math.sqrt(dx*dx+dy*dy)
            if distance <= 7 then return end
            local gap = math.max(8, distance)
            values[ids.ail], values[ids.ele] = dx/gap*1024, -dy/gap*1024
            step()
        end
        error("The iron must reach the pad with stick input")
    end
    local function action(useYaw)
        values[ids.ail], values[ids.ele] = 0, 0
        if useYaw then
            values[ids.rud] = 1024
            step()
            values[ids.rud] = 0
        else
            step(tx.EVT_VIRTUAL_ENTER)
        end
        if next(labels) == nil and #rectangles == 0 then step() end
    end
    step()
    assert(fcSide and uart and padY[fcSide]["RX" .. uart])
    local partSide = 3-fcSide
    local rx, txPad = "RX" .. uart, "TX" .. uart
    for i, wire in ipairs({ { "red", "5V", "5V" }, { "black", "GND", "GND" },
        { "yellow", "RX", rx }, { "white", "TX", txPad } }) do
        local first = i%2 == 1 and 2 or 1
        local second = 3-first
        colorPrompt(wire[1])
        aim(first, first == partSide and wire[2] or wire[3])
        colorPrompt(wire[1])
        action(i == 1)
        colorPrompt(wire[1])
        if i == 1 then
            aim(first, "GND")
            action()
            colorPrompt("red")
            assert(saved().state.workOrderFaults == 0, "Applying the iron twice on one side must leave the first joint intact")
        end
        aim(second, second == partSide and wire[2] or wire[3])
        colorPrompt(wire[1])
        action()
    end
    local pending = saved().state
    assert(labels["TEST BOARD"] and pending.cash == state.cash and pending.workOrderSeed > 0
        and pending.workOrderFaults == 1 and pending.workOrdersUsed == 0,
        "A committed rewire must preserve first-pass loss before the continuity test")
    action()
    local endLabel = fcSide == 1 and "Left end" or "Right end"
    assert(labels["CONTINUITY FAIL"] and saved().state.benchJobs == 0)
    action()
    assert(labels["Chuggy-FPV"] and labels["CONTINUITY FAIL"]
        and not labels[endLabel .. ": " .. rx .. " -> " .. txPad])
    action()
    assert(labels["Chuggy-FPV"] and labels["CONTINUITY FAIL"]
        and not labels[endLabel .. ": " .. txPad .. " -> " .. rx])
    action()
    assert(labels["CONTINUITY FAIL"] and labels["JB"])
    action()
    assert(labels["Desolder the yellow wire"] and labels[endLabel] and saved().state.benchJobs == 0)
    assert(wirePrint == "TX" and aimHint and repairMark, "Preserve the marked joint and repair guidance after testing")
    aim(fcSide, txPad); action()
    assert(labels["Desolder the yellow wire"], "An adjacent pad must not lift the marked joint")
    aim(fcSide, rx); action()
    assert(labels["Desolder the white wire"])
    aim(fcSide, txPad); action()
    colorPrompt("yellow")
    assert(not labels["Desolder the yellow wire"], "Keep the correct peripheral end soldered")
    aim(fcSide, txPad); action()
    aim(fcSide, rx); action()
    assert(labels["TEST BOARD"])
    tx.lcd.drawFilledTriangle, tx.lcd.drawText, tx.lcd.drawFilledRectangle, rectangles = triangle, text, fill, nil
    action()
    local result = saved().state
    assert(result.benchJobs == 1 and result.cash == state.cash+150 and result.subs == 0 and result.workOrderFaults == 0)
    rectangles = nil
    print("PASS packaged TX-15 color-only soldering on either side, drifting aim without pad hints, marked repair, and saved base pay")
end

local repairSave = Save.defaults(downtown)
    repairSave.story, repairSave.whoop, repairSave.inside = 5, 1, 1
    repairSave.x, repairSave.y = table.unpack(downtown.interior.solderBench)
    local resultRuns = {
        { budget = 420, dismissal = tx.EVT_VIRTUAL_ENTER },
        { budget = 69, dismissal = tx.EVT_VIRTUAL_EXIT },
        { budget = 50, dismissal = tx.EVT_VIRTUAL_EXIT },
        { budget = 420, dismissal = tx.EVT_VIRTUAL_EXIT, missingBand = path("result_receipt_band_32.bmp") },
    }
    for _, run in ipairs(resultRuns) do
        local budget = run.budget
        disk, values, labels, bitmaps = { [path("gtd-a.sav")] = campaignFixture(repairSave, 355) }, {}, {}, {}
        texturePool, coldBudget = { resident = 0, peak = 0 }, available
        local bandOpens, lastOpenAt, opensThisFrame, peakOpens = 0, nil, 0, 0
        local priorStripResident, missingBandSeen = false, false
        tx.Bitmap.open = function(filename)
            if string.find(filename, path("result_receipt"), 1, true) == 1 then
                if micros ~= lastOpenAt then lastOpenAt, opensThisFrame = micros, 0 end
                opensThisFrame, bandOpens = opensThisFrame+1, bandOpens+1
                peakOpens = math.max(peakOpens, opensThisFrame)
                if texturePool.resident ~= 0 then priorStripResident = true end
                if filename == run.missingBand then missingBandSeen = true; return nil end
            end
            return openBitmap(filename)
        end
        local workshop = loadTool("GrandTheftDrone.lua")
        enterGame(workshop)
        tapSF(workshop)
        assert(labels["JB'S WORK ORDERS"] and labels["Bench Queue"] and labels["Charge Queue"])
        tick(workshop, tx.EVT_VIRTUAL_NEXT)
        tapSF(workshop)
        tick(workshop) -- The charger ticket is saved before its first paint.
        assert(labels["HOLA D6 PRO CHARGER"] and labels["FIRE BOMB"] and labels["450 mAh"] and labels["0.1 A"])
        local beforeHaptic, beforeAudio = haptic, audio
        for i, steps in ipairs({ 3, 29, 7 }) do
            for _ = 1, steps do tick(workshop, tx.EVT_VIRTUAL_NEXT) end
            labels = {}
            tapSF(workshop)
            local brand = i == 2 and "SPICY PILLOW" or "FIRE BOMB"
            assert(labels[brand] and labels["Pack cleared for the pickup shelf."]
                and labels[({ "0.4 A", "3.0 A", "0.8 A" })[i]])
            if i == 3 then coldBudget, bitmaps = budget*1024, {} end
            tapSF(workshop)
        end
        local repairResult = saved().state
        assert(repairResult.chargeJobs == 1 and repairResult.cash == 165 and repairResult.subs == 0)
        assert(haptic == beforeHaptic+1 and audio >= beforeAudio+4)
        local overlayDuringPaint = false
        for _ = 1, 48 do
            tick(workshop)
            if bandOpens > 0 and bandOpens < 17 and labels["JOB COMPLETE"] then overlayDuringPaint = true end
        end
        tx.Bitmap.open = openBitmap
        assert(labels["JOB COMPLETE"] and string.find(disk[report], "\nlast_result_stage=retained\n", 1, true))
        assert(string.find(disk[report], "\nlast_result_free_kib=" .. budget .. "\n", 1, true))
        assert(not priorStripResident and peakOpens <= 1,
            "Release each decoded result band before requesting another")
        if run.missingBand then
            assert(missingBandSeen and string.find(disk[artLog], "Fallback result_receipt_sd rendered", 1, true))
            assertBands("result_receipt_sd", 100, 135, 280, 6, 200)
        elseif budget >= 69 then
            assertBands("result_receipt", 200, 270, 280, 6, 100)
            assert(bandOpens == 17 and overlayDuringPaint, "Keep the result overlay live while its 17 bands paint")
        else
            assert(string.find(disk[artLog], "result_receipt.gtr", 1, true) and next(bitmaps) == nil and bandOpens == 0)
        end
        assert(texturePool.resident == 0, "The result framebuffer should not keep decoded images resident")

        labels = {}
        if not run.missingBand then
            local opens, writes, sound = 0, 0, audio
            tx.Bitmap.open = function(...) opens = opens+1; return openBitmap(...) end
            tx.io.write = function(...) writes = writes+1; write(...) end
            bitmaps, rectangles = {}, {}
            for _ = 1, 1200*25 do assert(tick(workshop) == 0) end
            assert(opens == 0 and writes == 0 and audio == sound and texturePool.resident == 0
                and next(labels) == nil and next(bitmaps) == nil and #rectangles == 0,
                "A retained result must leave the LCD and SD card untouched while it waits")
            tx.Bitmap.open, tx.io.write, rectangles = openBitmap, write, nil
        end

        -- Release the modal at the constrained budget before restoring the normal test heap.
        tick(workshop, run.dismissal)
        assert(string.find(disk[report], "\nlast_result_stage=dismissed\n", 1, true))
        assert(not labels["JOB COMPLETE"] and saved().state.cash == 165)
        coldBudget, texturePool = available, nil
    end
    firmware = previousFirmware
    print("PASS packaged TX-15 work-order board, wheel charger dial, SF handoff, saved pay and tactile finish")
    print("PASS TX-15 result bands release between decodes and a missing band falls back with the result still usable")
    print("PASS 20-minute TX-15 result replays on EdgeTX 2.12.6 at 420, 69 and 50 KiB, zero repeat work, and OK/RTN dismissal")
end

do
    local available, previousFirmware = coldBudget, firmware
    local key = "screen.campaign-complete"
    local progress = import("engine.content_progress")
    local recordBit = import("data.campaign").bits.record
    local heading, actionHint = "CHAPTER 1 COMPLETE", "OK/SF / RTN - Continue"
    firmware = "2.12.6"
    for _, budget in ipairs({ 690, 69 }) do
        local state = Save.defaults(downtown)
        state.story, state.whoop, state.expDone, state.cash = 5, 1, recordBit, 1234
        state.x, state.y = table.unpack(downtown.recordDesk)
        disk, values, labels, bitmaps, rectangles = {}, {}, {}, {}, {}
        seedLegacy(state, 356)
        local tool = loadTool("GrandTheftDrone.lua")
        coldBudget, texturePool = budget*1024, { resident = 0, peak = 0 }
        enterGame(tool)
        assert(not labels[heading] and not progress.complete(saved().state, key))
        tick(tool) -- The first world paint runs before the next modal is selected.
        tick(tool, tx.EVT_VIRTUAL_ENTER)
        assert(not progress.complete(saved().state, key), "OK during artwork preparation must be consumed")
        for _ = 1, 75 do
            if labels[actionHint] then break end
            tick(tool)
        end
        assert((labels[heading] or labels["CHAPTER 1"] and labels["COMPLETE"]) and labels[actionHint],
            "The completed epilogue must show its title and continue prompt")
        tick(tool) -- Release the final artwork while retaining its LCD frame.
        if budget == 690 then
            assertBands("campaign_complete", 480, 320, 0, 0, 100)
        else
            assert(compactShown(disk[path("gtd-image.log")], "campaign_complete"))
        end
        local quietZone
        for _, box in ipairs(rectangles) do
            if box[2] >= 125 and box[3] == 123 and box[4] == 123 then quietZone = true; break end
        end
        assert(quietZone and texturePool.resident == 0,
            "The repository QR must keep 3-pixel modules and the completed scene must release its bitmaps")
        labels, bitmaps, rectangles = {}, {}, {}
        for _ = 1, 25 do assert(tick(tool) == 0) end
        assert(next(labels) == nil and next(bitmaps) == nil and #rectangles == 0)
        checkNativeBoundary(tool, budget == 690 and tx.EVT_VIRTUAL_ENTER or tx.EVT_VIRTUAL_EXIT, true)
        local current = saved().state
        assert(progress.complete(current, key) and current.cash == 1234 and not labels[heading])
        assert(tick(tool) == 0 and #rectangles > 0 and not labels[heading],
            "The campaign ending must hold through its checkpoint and return to the world on the next callback")
        coldBudget, texturePool, rectangles = available, nil, nil
        tool = loadTool("GrandTheftDrone.lua")
        labels = {}
        enterGame(tool)
        for _ = 1, fullSceneTicks do tick(tool) end
        assert(not labels[actionHint], "A completed epilogue may not reopen on the same slot")
    end
    firmware = previousFirmware
    print("PASS packaged TX-15 campaign epilogue uses full bands or constrained recovery art, holds its QR frame, and resumes with OK/RTN")
end

for _, screen in ipairs({ { 480, 320, 100 }, { 480, 272, 100 }, { 320, 240, 100 }, { 800, 480, 200 } }) do
    tx.LCD_W, tx.LCD_H = screen[1], screen[2]
    local adSave = Save.defaults(downtown)
    adSave.story, adSave.whoop, adSave.x, adSave.y = 5, 1, 581, 659
    disk, values, labels, bitmaps = { [path("gtd-a.sav")] = campaignFixture(adSave, 370) }, {}, {}, {}
    local advert = loadTool("GrandTheftDrone.lua")
    enterGame(advert)
    local bitmap
    -- The lettering stays live while the resumed world replenishes its bitmap cache.
    for _ = 1, 30 do
        tick(advert)
        bitmap = bitmaps[path("adbadge_kingmax.png")]
        if bitmap then break end
    end
    assert(labels.RADIOKING and labels.M and labels.A and labels.X and labels["SAME STICKS."] and labels["NOW WITH RGB."])
    if screen[2] == 320 then assert(bitmap and bitmap[3] == 100, "Fit the small emblem at its authored pixels")
    else assert(not bitmap, "Compact profiles should use the full space for lettering") end
    assert(not bitmaps[path("adbadge_tapes.png")], "Offscreen boards must not use a nearby emblem's cache slot")
end
print("PASS native text-first ads stay readable across display profiles and keep space for compact lettering")

tx.LCD_W, tx.LCD_H = 480, 320
local adSave = Save.defaults(downtown)
adSave.story, adSave.whoop, adSave.x, adSave.y = 5, 1, 581, 659
disk, values, labels, bitmaps = { [path("gtd-a.sav")] = campaignFixture(adSave, 370) }, {}, {}, {}
missingBitmaps[path("adbadge_kingmax.png")] = true
local noAdvert = loadTool("GrandTheftDrone.lua")
enterGame(noAdvert)
assert(not bitmaps[path("adbadge_kingmax.png")] and labels.RADIOKING and labels.M and labels.A and labels.X
    and labels["SAME STICKS."] and labels["NOW WITH RGB."])
adSave.x, adSave.y = 1210, 747
disk, values, labels, bitmaps = { [path("gtd-a.sav")] = campaignFixture(adSave, 380) }, {}, {}, {}
local noRoof = loadTool("GrandTheftDrone.lua")
enterGame(noRoof)
assert(not bitmaps[path("adbadge_jbkit.png")] and labels["JB + LUMINOUS"] and labels["BARGAIN $3,999"])
missingBitmaps = {}
print("PASS RadioKing lettering survives a missing emblem and JB rooftop copy needs no image")

do
    local memory = tx.getAvailableMemory
    tx.getAvailableMemory = function() return 109*1024 end
    local state = Save.defaults(downtown)
    state.story, state.whoop, state.x, state.y = 5, 1, 1210, 747
    disk, values, labels, bitmaps = { [path("gtd-a.sav")] = campaignFixture(state, 381) }, {}, {}, {}
    local compactAdvert = loadTool("GrandTheftDrone.lua")
    enterGame(compactAdvert)
    tx.getAvailableMemory = memory
    assert(labels["JB + LUMINOUS"] and labels["STARTER KIT"] and labels["BARGAIN $3,999"]
        and not bitmaps[path("adbadge_jbkit.png")], "Compact billboards must render under the texture reserve")
    print("PASS compact billboard has a readable first paint below the admitted texture budget")
end

do
    local state = Save.defaults(downtown)
    state.story, state.whoop, state.x, state.y = 5, 1, 581, 659
    disk, values, labels, bitmaps = { [path("gtd-a.sav")] = campaignFixture(state, 382) }, {}, {}, {}
    texturePool, coldBudget = { resident = 0, peak = 0 }, 350*1024
    local walking = loadTool("GrandTheftDrone.lua")
    enterGame(walking)
    local radioKing, shopSign = path("adbadge_kingmax.png"), path("s_shop.png")
    missingBitmaps[shopSign] = true
    local terrain = {}
    local bitmapOpen = tx.Bitmap.open
    tx.Bitmap.open = function(filename)
        if string.match(filename, "^/SCRIPTS/GTD/g%d+_%d+_sd%.png$") then terrain[filename] = true end
        return bitmapOpen(filename)
    end
    local function step(event)
        labels, bitmaps = {}, {}
        assert(tick(walking, event) == 0)
    end
    local function walk(axis, direction, frames)
        values[axis] = direction
        for _ = 1, frames do step() end
        values[axis] = 0
        for _ = 1, 20 do step() end
    end
    for _ = 1, 30 do step() end
    assert(labels["RADIOKING"] and bitmaps[radioKing], "The first billboard should settle with its texture.")
    walk(ids.ail, 1024, 154)
    assert(not labels["RADIOKING"] and labels["JB + LUMINOUS"] and labels["BARGAIN $3,999"],
        "Travel through enough terrain to pass the first sign and reveal a different billboard.")
    walk(ids.ele, -1024, 22)
    assert(labels["JB'S FPV"] and not bitmaps[shopSign],
        "The shop front must keep its name when the texture is unavailable.")

    values[ids.sc] = 1024
    step()
    assert(labels["LIPO CITY MAP"], "Open the full map between visits to the two billboards.")
    step(tx.EVT_VIRTUAL_NEXT)
    assert(labels["DISTRICT VIEW"], "Zoom in before panning the map.")
    values[ids.ail] = -1024
    for _ = 1, 20 do step() end
    values[ids.ail], values[ids.sc] = 0, -1024
    step()
    assert(not labels["LIPO CITY MAP"] and labels["JB'S FPV"],
        "Leave the map with the shop front still visible.")

    walk(ids.ele, 1024, 22)
    walk(ids.ail, -1024, 154)
    local sawTexture = false
    for _ = 1, 30 do
        step()
        if next(labels) then
            assert(labels.RADIOKING and labels.M and labels.A and labels.X and labels["SAME STICKS."] and labels["NOW WITH RGB."],
                "The visible billboard must keep its copy while the camera and bitmap cache settle.")
        end
        sawTexture = sawTexture or bitmaps[radioKing] ~= nil
    end
    local tiles = 0
    for _ in pairs(terrain) do tiles = tiles+1 end
    assert(tiles > 12 and sawTexture and texturePool.peak <= coldBudget,
        "Walking out and back should cycle the compact terrain cache and restore the billboard within budget.")
    tx.Bitmap.open, texturePool, coldBudget, bitmaps = bitmapOpen, nil, 802*1024, nil
    missingBitmaps[shopSign] = nil
    print("PASS native billboard paint and textures survive a long walk, map pan, and texture churn")
end

do
    local file = assert(io.open(dir .. "../GTD/gtd-runtime.lua", "r"))
    local source = file:read("*a")
    file:close()
    local adapterSource, count = string.gsub(source, 'return import%("entry%.edgetx"%)%s*$', "return import")
    assert(count == 1, "Expose the packaged adapter to exercise its billboard cache directly.")
    local nativeImport = assert(load(adapterSource, "native bitmap cache fixture", "t", tx))()
    local p = nativeImport("platform.edgetx").new(false, {})
    local first, second, third, nextBoard = "adbadge_kingmax", "adbadge_butta", "adbadge_lipo", "adbadge_hornet"
    p.beginFrame()
    assert(p.bitmap(first, 0, 0, 100) and p.bitmap(second, 192, 0, 100))
    for _ = 1, 8 do
        p.beginFrame()
        assert(p.bitmap(first, 0, 0, 100) and p.bitmap(second, 192, 0, 100))
        assert(p.bitmap(third, 220, 110, 100))
        assert(not p.bitmap(nextBoard, 0, 110, 100),
            "A new emblem must leave recently visible emblems in the cache.")
    end
    local admitted = false
    for _ = 1, 8 do
        p.beginFrame()
        if p.bitmap(nextBoard, 0, 110, 100) then admitted = true; break end
    end
    assert(admitted, "A deferred board must use the available cache space after older boards leave the scene.")
    print("PASS new billboards wait for stale textures instead of evicting visible boards")

    p = nativeImport("platform.edgetx").new(false, {})
    p.setFastVehicleActive(true)
    local bitmapOpen = tx.Bitmap.open
    local frame, lastOpen, firstSignAttempt, signAttempts = 0, -3, nil, 0
    local asset = "s_shop"
    failedBitmap = path(asset .. ".png")
    tx.Bitmap.open = function(filename)
        assert(frame-lastOpen >= 3, "Signage must use the paced flight texture decoder.")
        lastOpen = frame
        if filename == path(asset .. ".png") then
            firstSignAttempt = firstSignAttempt or frame
            signAttempts = signAttempts+1
        end
        return bitmapOpen(filename)
    end
    local recovered = false
    for i = 1, 24 do
        frame = i
        p.beginFrame()
        p.bitmap("g" .. i .. "_0", 0, 0, 100)
        if p.bitmap(asset, 150, 0, 100) then recovered = true; break end
    end
    tx.Bitmap.open = bitmapOpen
    assert(firstSignAttempt and firstSignAttempt <= 6 and recovered and signAttempts == 2,
        "A visible sign should retry one transient failure even with new terrain competing for every flight read.")
    print("PASS a transient sign decode in flight recovers with the three-frame pacing intact")

    local getMemory, budget, pool = tx.getAvailableMemory, coldBudget, texturePool
    for _, kib in ipairs({ 162, 170 }) do
        local probes, decodes, spritePaints = 0, 0, 0
        coldBudget, texturePool = kib*1024, { resident = 0, peak = 0 }
        tx.getAvailableMemory = function()
            probes = probes+1
            return getMemory()
        end
        tx.Bitmap.open = function(filename)
            decodes = decodes+1
            return bitmapOpen(filename)
        end
        p = nativeImport("platform.edgetx").new(false, {})
        p.prepareRoom(0)
        for i = 1, 150 do
            p.beginFrame()
            local pose = i%2 == 0 and "_s1" or "_s0"
            p.primeBitmap("ped0" .. pose)
            p.primeBitmap("g0_0")
            p.primeBitmap("g0_1")
            for id = 0, 11 do
                if p.bitmap("ped" .. id .. pose, id*17, 32, 100) then spritePaints = spritePaints+1 end
            end
            p.bitmap("tree", 24, 57, 100)
            p.bitmap("adbadge_butta", 68, 77, 100)
        end
        if kib == 162 then
            assert(decodes == 0 and probes <= 14, "Below the smallest decode budget, avoid per-object heap requests.")
        else
            assert(decodes <= 20 and probes <= 35 and spritePaints >= 1400,
                "Repeated actor poses should keep resident art and leave headroom for competing world requests.")
        end
    end
    tx.getAvailableMemory, tx.Bitmap.open, coldBudget, texturePool = getMemory, bitmapOpen, budget, pool
    print("PASS tight-memory active renders throttle failed admissions and keep resident sprites")

    do
        local collect = tx.collectgarbage
        local opens, collections, paints, totalCollections = 0, 0, 0, 0
        coldBudget, texturePool = 235*1024, { resident = 0, peak = 0 }
        tx.collectgarbage = function(operation, ...)
            if operation == "collect" then collections = collections+1 end
            return collect(operation, ...)
        end
        tx.Bitmap.open = function(name)
            opens = opens+1
            return bitmapOpen(name)
        end
        p = nativeImport("platform.edgetx").new(false, {})
        p.prepareRoom(0)
        for x = 0, 3 do
            for y = 0, 17 do
                opens, collections = 0, 0
                p.beginFrame()
                if p.bitmap(string.format("g%d_%d", x, y), 0, 0, 100) then paints = paints+1 end
                assert(collections == 0 or opens == 0,
                    "A native world callback must separate forced collection from bitmap decoding")
                totalCollections = totalCollections+collections
            end
        end
        assert(paints >= 30 and totalCollections > 0, "Texture collection must leave later frames able to decode")
        tx.collectgarbage, tx.Bitmap.open, coldBudget, texturePool = collect, bitmapOpen, budget, pool
        print("PASS native world texture pressure keeps forced collection and decoding on separate callbacks")
    end

    do
        local fill, text, memory = tx.lcd.drawFilledRectangle, tx.lcd.drawText, tx.getAvailableMemory
        local rectangles, body = {}, nil
        tx.getAvailableMemory = function() return 69*1024 end
        tx.lcd.drawFilledRectangle = function(x, y, w, h, color)
            rectangles[#rectangles+1] = { x, y, w, h }
            fill(x, y, w, h, color)
        end
        tx.lcd.drawText = function(x, y, value) body = { x, y, value } end
        local p = nativeImport("platform.edgetx").new(true, {})
        local phrase = "¡LiPos Calientes!"
        assert(p.canRenderText(phrase) and p.measure(phrase, "normal") == p.measure("!LiPos Calientes!", "normal"))
        p.text(40, 60, phrase, 0xffffff, "normal")
        tx.lcd.drawFilledRectangle, tx.lcd.drawText, tx.getAvailableMemory = fill, text, memory
        assert(#rectangles == 2 and rectangles[1][2] < rectangles[2][2] and rectangles[1][4] < rectangles[2][4])
        assert(body and body[1] > rectangles[1][1] and body[3] == "LiPos Calientes!")
        print("PASS the inverted billboard exclamation renders in English at 69 KiB without an atlas")
    end
end

local tileWidth, tileHeight = imageSize(path("g0_0.png"))
assert(tileWidth == 97 and tileHeight == 97, "Radio terrain should preserve room for story art.")
local compactWidth, compactHeight = imageSize(path("b0_0_sd.png"))
assert(compactWidth == 49 and compactHeight == 49, "Beer Goggles needs its compact authored floor tiles.")
local lobbyWidth, lobbyHeight = imageSize(path("dj0_0.png"))
assert(lobbyWidth == tileWidth and lobbyHeight == tileHeight, "DJX lobby tiles should use native terrain dimensions.")
local workshopWidth, workshopHeight = imageSize(path("sl0_0.png"))
assert(workshopWidth == tileWidth and workshopHeight == tileHeight, "Workshop tiles should use native terrain dimensions.")

local Signage, panels = import("engine.signage"), import("data.ad_panels")
assert(table.concat(panels.jb.lines, "|") == "JB'S FPV|FIX IT|LEARN SOMETHING TODAY")
assert(table.concat(panels.motor.lines, "|") == "G-MAXX MOTORS|SKY TURN VERY STRONG|SERVER TRANSLATE ERROR")
assert(table.concat(panels.charger.lines, "|") == "HOLA D6 PRO|100C+ Charger|Get Charged With Battery")
assert(table.concat(panels.firebomb.lines, "|") == "FIRE BOMB|EXPLOSIVE LIPO POWER|NOW WITH LESS PUFF")
assert(table.concat(panels.puff.lines, "|") == "SPICY PILLOW|¡LiPos Calientes!|FITS GREAT WHEN NEW")
assert(table.concat(panels.smoke.lines, "|") == "USE A SMOKE STOPPER|DON'T TEST BY SMELL|LIPO COUNTY RANGERS")
assert(table.concat(panels.iflying.lines, "|") == "IFLYING|YOLO 5|BUILT FOR BAD IDEAS")
assert(table.concat(panels.props.lines, "|") == "YeetFan|TRI-BLADE PROPS|NOW IN SIX LOUD COLORS")
assert(table.concat(panels.goggles.lines, "|") == "HOT BOX|FPV GOGGLES|FLY HIGHER")
assert(table.concat(panels.receiver.lines, "|") == "LAST PACKET|MICRO RECEIVER|I HEARD MOST OF THAT")
assert(table.concat(panels.beepmax.lines, "|") == "BEEPMAX|WHISPER 120|SILENCE SOLD SEPARATELY")
assert(table.concat(panels.shriek.lines, "|") == "BENT BELL|2207 MOTORS|BALANCED-ISH")
assert(table.concat(panels.jumpshark.lines, "|") == "JUMPSHARK|HALL GIMBALS|LEGACY OF FPV")
assert(table.concat(panels.wobbly.lines, "|") == "WOBBLY'S CUSTOM|3D PRINTED FRAMES|PID TUNE PERFECTION")
assert(table.concat(panels.dome.lines, "|") == "THUNDERDOME|TWO PILOTS ENTER.|ONE PILOT LEAVES.")
assert(table.concat(panels.jbkit.lines, "|") == "JB + LUMINOUS|STARTER KIT|BARGAIN $3,999")
assert(table.concat(panels.traxxon.lines, "|") == "TRAXXON|1:10 BASHER|STANDARD LIPOS?|WE FIXED THAT.")
assert(table.concat(panels.traxxon_crawler.lines, "|") == "TRAXXON|1:10 CRAWLER|NEW PLUG. NEW PACK.|NEW CHARGER, TOO.")
assert(table.concat(panels.mavix.lines, "|") == "DJX|MAVIX 8K|SCHARFENFREUDE OPTIK|IT FLIES ITSELF")
assert(table.concat(panels.hornet_quad.lines, "|") == "SPEEDYHORNET|SWARM 35|FIND YOUR BUZZLINE")
assert(table.concat(panels.kingelite.lines, "|") == "FATUBA|PIT KING ELITE|TUNE YOUR GYRO AGAIN")
assert(table.concat(panels.fatuba_car.lines, "|") == "FATUBA|1:10 SPRINT|EVERY MILLISECOND COUNTS")
assert(table.concat(panels.arrnold.lines, "|") == "ARRNOLD|PREDATOR|1:8 SCALE 6S BASHER|IT'S BACK!")
assert(table.concat(panels.rift_rotors.lines, "|") == "RIFT ROTORS|INVERT 700 3D HELI|BREAKS PHYSICS")
assert(not panels.pilotinvoice)
local camera = { scale = 100, point = function() return 240, 182 end,
    raisedPoint = function(_, _, _, z) return 240, 182-z*0.6 end }
local typeWidth = { adTall = 20, adDisplay = 16, heading = 10, adBold = 9, normal = 8, small = 7, tiny = 6, adTiny = 5 }
local typeHeight = { adTall = 44, adDisplay = 34, heading = 23, adBold = 17, normal = 16, small = 14, tiny = 11, adTiny = 8 }
local layouts = 0
local tallRows, boldRows = 0, 0
local mockRoof = { x = -90, y = -40, w = 180, d = 80, h = 24 }
for _, scale in ipairs({ 2/3, 0.85, 1, 1.5 }) do
    local physical = math.max(1, math.floor(scale+0.5))
    for _, mount in ipairs({ "roof", "poster", "roofCompact" }) do
        for id, panel in pairs(panels) do
            local rows, sizes, rgbLetters = {}, {}, {}
            local left, top, width, height, lastBottom, rowY, lastX
            local draws, colorIndex, coloredRuns = 0, 0, 0
            local function countDraw() draws = draws+1 end
            local paint = {
                native = true, adScale = physical/scale, bitmap = function() countDraw(); return false end,
                fill = countDraw, line = countDraw, tri = countDraw, shade = countDraw,
                measure = function(value, size) return #value*typeWidth[size]/scale end,
                text = function(x, y, value, ink, size)
                    if size == "adTall" then tallRows = tallRows+1 end
                    if size == "adBold" then boldRows = boldRows+1 end
                    local edge = x+#value*typeWidth[size]/scale
                    assert(x >= left and edge <= left+width and y+typeHeight[size] <= top+height,
                        id .. " " .. mount .. " cuts off or overlaps a billboard line")
                    if panel.letterColors then
                        colorIndex = y == rowY and colorIndex+1 or 1
                        assert(ink == panel.letterColors[colorIndex], "Letter colors must advance across each line")
                        coloredRuns = coloredRuns+1
                    end
                    if y == rowY then
                        assert((id == "kingmax" or panel.letterColors) and x+0.001 >= lastX
                            and typeWidth[size] == sizes[#sizes])
                        rows[#rows] = rows[#rows] .. value
                    else
                        assert(y >= (lastBottom or top), id .. " " .. mount .. " overlaps a billboard line")
                        rows[#rows+1], sizes[#sizes+1] = value, typeWidth[size]
                        rowY, lastBottom = y, y+typeHeight[size]
                    end
                    if id == "kingmax" and #value == 1 then
                        assert(not rgbLetters[ink], "Each MAX letter needs a distinct bright RGB color")
                        rgbLetters[ink] = true
                    end
                    lastX = edge
                    countDraw()
                end,
            }
            local ad = Signage.collect({ { id, 0, 0, mount } }, { mockRoof })[1]
            left, top, width, height = Signage.bounds(paint, camera, ad, ad.mount.compact)
            Signage.draw(paint, camera, ad, 0, ad.mount.compact)
            assert(draws <= (id == "kingmax" and 28 or 23), "Billboard primitive budget exceeded")
            assert(table.concat(rows, "|") == table.concat(panel.lines, "|"),
                id .. " " .. mount .. " wraps, joins, or drops authored copy")
            if panel.letterColors then assert(coloredRuns == #rows*#panel.letterColors) end
            if id == "kingmax" then assert(sizes[2] > sizes[1])
            else
                for i = 2, #sizes do
                    assert(sizes[i] <= sizes[i-1], id .. " " .. mount .. " puts larger type below smaller type")
                    if panel.fonts[i] == panel.fonts[i-1] then
                        assert(sizes[i] == sizes[i-1], id .. " " .. mount .. " splits one line group into different sizes")
                    end
                end
                if not ad.mount.compact then assert(sizes[1] > sizes[#sizes]) end
            end
            if mount == "roof" and id == "charger" then
                assert(sizes[1] >= typeWidth.adDisplay and sizes[2] == typeWidth.heading,
                    "The combined Hola title should use the larger fonts when the complete copy fits")
            elseif mount == "roofCompact" and id == "kingmax" then
                assert(sizes[2] == typeWidth.heading, "The compact MAX keeps its oversized headline")
            end
            layouts = layouts+1
        end
    end
end
assert(tallRows > 0 and boldRows > 0, "Billboards must use tall and bold faces where they fit")
print("PASS all " .. layouts .. " billboard layouts preserve authored lines, color hierarchy, and draw budgets")

do
    local plate = Signage.collect({ { "kingmax", 0, 0, "roof" } }, { mockRoof })[1]
    local anchorX, anchorY = 240, 182
    local edgeCamera = { scale = 100, point = function() return anchorX, anchorY end }
    local rows, paints, measurements = {}, 0, 0
    local function width(value, size)
        local pixels = #value*typeWidth[size]
        for glyph in string.gmatch(value, ".") do
            pixels = pixels+(glyph == "M" and 1 or glyph == "I" and -2 or glyph == " " and -3 or 0)
        end
        return pixels
    end
    local paint = {
        native = true, fill = nop, line = nop, tri = nop, shade = nop,
        measure = function(value, size) measurements = measurements+1; return width(value, size) end,
        bitmap = function() paints = paints+1; return false end,
        text = function(x, y, value, _, size)
            rows[#rows+1] = { x = x, y = y, text = value, size = size }
        end,
    }
    Signage.draw(paint, edgeCamera, plate, 0, false)
    local original = rows
    for _, x in ipairs({ 64, 35, 31, 29, 5, 416, 442, 449, 455, 479 }) do
        anchorX, rows = x, {}
        Signage.draw(paint, edgeCamera, plate, 0, false)
        local visible = 0
        for _, row in ipairs(original) do
            local left, first, last = row.x+x-240
            for index = 1, #row.text do
                local a = left+width(string.sub(row.text, 1, index-1), row.size)
                local b = left+width(string.sub(row.text, 1, index), row.size)
                if a >= 0 and b <= 480 then first, last = first or index, index end
            end
            if first then
                visible = visible+1
                local actual = rows[visible]
                local position = left+width(string.sub(row.text, 1, first-1), row.size)
                assert(actual and actual.x == position and actual.y == row.y and actual.size == row.size
                    and actual.text == string.sub(row.text, first, last),
                    "Edge clipping must retain the original position of each visible letter.")
            end
        end
        assert(#rows == visible, "Edge clipping must omit letters that are outside the screen.")
    end
    local measured = measurements
    rows = {}
    Signage.draw(paint, edgeCamera, plate, 0, false)
    assert(measurements == measured, "A stationary clipped board must reuse its measured cut points.")
    anchorX, rows, paints = -100, {}, 0
    Signage.draw(paint, edgeCamera, plate, 0, false)
    assert(#rows == 0 and paints == 0, "Offscreen boards must skip text and image requests.")

    paint.native, anchorX, anchorY, rows = false, 31, 122, {}
    Signage.draw(paint, edgeCamera, plate, 0, false)
    assert(rows[1] and rows[1].x == original[1].x+31-240 and rows[1].y == original[1].y+122-182
        and rows[1].text == original[1].text,
        "Desktop passes full anchored lettering to the canvas for horizontal pixel clipping.")
    anchorY, rows = 110, {}
    Signage.draw(paint, edgeCamera, plate, 0, false)
    for _, row in ipairs(rows) do
        assert(row.y >= 0 and row.y+typeHeight[row.size] <= 320,
            "A partly visible billboard must keep text inside the vertical viewport.")
    end

    local function measureUtf8(value) return assert(utf8.len(value))*7 end
    local unicode = { native = true, measure = measureUtf8, text = paint.text }
    rows = {}
    Signage.clippedText(unicode, -9, 480, 15, "ÉTÉ", "tiny", 0xffffff, 21)
    assert(rows[1] and rows[1].x == 5 and rows[1].text == "É", "Clipping preserves UTF-8 codepoint boundaries.")
    print("PASS billboard lettering stays anchored as the viewport crops it")
end

do
    -- Replay the packaged tool on the 32-bit Lua host with the free memory seen on the TX-15.
    -- LCD call counts, decoded pixel bytes and SD reads are deterministic workload measures.
    local open, drawBitmap = tx.Bitmap.open, tx.lcd.drawBitmap
    local lcd, counts = {}, nil
    local streetMemory, shopMemory, compactMemory = 141, 150, 235
    local frame, reads, draws, floorTiles, labelsSeen
    local textureDraws, colorsSeen, missedTile, flightRead, flightReads
    local walkLimit, paintLimit = 3, 520
    for _, name in ipairs({ "drawFilledRectangle", "drawFilledCircle", "drawText", "drawLine", "drawFilledTriangle" }) do
        lcd[name] = tx.lcd[name]
        tx.lcd[name] = function(...)
            if counts then draws = draws+1 end
            return lcd[name](...)
        end
    end
    local fill = tx.lcd.drawFilledRectangle
    tx.lcd.drawFilledRectangle = function(x, y, w, h, ink, ...)
        if counts then colorsSeen[ink] = true end
        return fill(x, y, w, h, ink, ...)
    end
    local tri = tx.lcd.drawFilledTriangle
    tx.lcd.drawFilledTriangle = function(x, y, u, v, a, b, ink)
        if counts then colorsSeen[ink] = true end
        return tri(x, y, u, v, a, b, ink)
    end
    tx.Bitmap.open = function(name)
        if counts then
            reads = reads+1
            local w, h = imageSize(name)
            if w > 0 and h > 0 and tx.getAvailableMemory() < 160*1024+w*h*6 then counts.unsafeOpen = name end
            if counts.rapidLoaner and string.match(name, "/g%d+_%d+") then
                counts.rapidTiles = counts.rapidTiles+1
                if not string.match(name, "_sd%.png$") then counts.fullLoanerTile = name end
            end
            if not missedTile and counts.faultPrefix and string.match(name, "/" .. counts.faultPrefix .. "%d+_%d+") then
                missedTile = string.match(name, "/([a-z]+%d+_%d+)")
                micros = micros+7 -- Model a 70 ms SD stall when this decode fails.
                return "failed"
            end
        end
        return open(name)
    end
    tx.lcd.drawBitmap = function(image, x, y, scale)
        if counts then
            local name = type(image) == "table" and image.filename or image
            local w, h = tx.Bitmap.getSize(image)
            local zoom = (scale or 100)/100
            draws = draws+1
            if x < tx.LCD_W and y < tx.LCD_H and x+w*zoom > 0 and y+h*zoom > 0 then
                textureDraws[name] = (textureDraws[name] or 0)+1
                if string.match(name, "/[gbjm]%d+_%d+") then floorTiles = floorTiles+1 end
            end
        end
        return drawBitmap(image, x, y, scale)
    end

    local function fixture(room, x, y, memory, faultPrefix, prepare)
        coldBudget, texturePool = 802*1024, { resident = 0, peak = 0 }
        disk, values, labels = {}, { [ids.thr] = -1024, [ids.sd] = -1024 }, {}
        local state = Save.defaults(downtown)
        state.story, state.whoop, state.controlCardsSeen = 5, 1, 1
        state.x, state.y, state.inside = x, y, room
        if prepare then prepare(state) end
        seedLegacy(state, 500)
        local tool = loadTool("GrandTheftDrone.lua")
        coldBudget = memory*1024
        enterGame(tool)
        frame, flightRead, flightReads = 0, -3, 0
        textureDraws, colorsSeen, labelsSeen, missedTile = {}, {}, {}, nil
        counts = { opens = 0, peakDraws = 0, faultPrefix = faultPrefix }
        -- Startup cards were handed over at a different budget. Count only this replay's allocations.
        texturePool.peak = texturePool.resident
        return tool
    end

    local function step(tool, paced, event)
        frame, reads, draws, floorTiles, labels = frame+1, 0, 0, 0, {}
        assert(tick(tool, event) == 0 and not labels["The game stopped."])
        counts.opens, counts.peakDraws = counts.opens+reads, math.max(counts.peakDraws, draws)
        assert(draws <= paintLimit, "The constrained view exceeded its LCD paint allowance.")
        if paced then
            if reads > 0 then
                assert(reads == 1 and frame-flightRead >= 3,
                    (counts.rapidLoaner or "Drone flight") .. " must space SD decodes (frame " .. frame .. ", reads " .. reads .. ")")
                flightRead, flightReads = frame, flightReads+1
            end
        else
            assert(reads <= walkLimit, "Walk-up detail exceeded its shared SD read ceiling.")
        end
        for label in pairs(labels) do labelsSeen[label] = true end
        assert(not counts.unsafeOpen, "A firmware decode was attempted below the safety reserve: " .. tostring(counts.unsafeOpen))
        assert(texturePool.peak <= coldBudget, "Bitmap allocations exceeded the modeled memory ceiling.")
    end

    local function walk(tool, duration, motionStart, motionEnd)
        for i = 1, duration do
            values[ids.ail] = i >= motionStart and i <= motionEnd and 1024 or 0
            step(tool)
        end
    end

    local outdoor = fixture(0, 581, 659, streetMemory)
    walk(outdoor, 180, 26, 150)
    assert(counts.opens == 0 and next(textureDraws) == nil, "141 KiB is below the firmware bitmap safety reserve.")
    assert(labelsSeen["DOWNTOWN"] and labelsSeen["JB'S FPV"] and colorsSeen[0xd7a972] and colorsSeen[0x527b66],
        "The low-memory street must keep its shop lettering, road paint and visible tree silhouettes.")
    local lowStreetDraws = counts.peakDraws
    counts = nil

    do
        local canyonX, canyonY = table.unpack(downtown.rcCrawler)
        local canyon = fixture(0, canyonX-65, canyonY, streetMemory, nil, function(state)
            state.rcCarBest = 1
        end)
        walk(canyon, 60, 16, 39)
        assert(counts.opens == 0 and labelsSeen["SCALE PITS"] and colorsSeen[0x8c765e] and colorsSeen[0xead196],
            "The Copper Canyon approach keeps its scale pits and setup mat without terrain decodes.")
        counts = nil
        local canyonStart = downtown.rcTracks.rcCrawler.start
        local canyonTrail = fixture(0, canyonStart[1]+115, canyonStart[2]+19, streetMemory)
        walk(canyonTrail, 45, 15, 24)
        assert(counts.opens == 0 and colorsSeen[0x89664f] and colorsSeen[0xba956d] and colorsSeen[0xbd8b64],
            "The Copper Canyon trail keeps its shoulder, driving line and sandstone ledges without terrain decodes.")
        print(string.format("PASS Copper Canyon pits and trail at %d KiB without bitmap decodes, %d peak trail LCD calls",
            streetMemory, counts.peakDraws))
        counts = nil
    end

    local shop = fixture(1, 389, 413, shopMemory)
    walk(shop, 90, 21, 67)
    assert(counts.opens == 0 and labelsSeen["WORK ORDERS"] and labelsSeen["JB'S FPV SHOP"],
        "JB's shop must keep its bench landmark when no background art can open.")
    local lowShopDraws = counts.peakDraws
    counts = nil

    local beer = fixture(6, 347, 465, streetMemory)
    walk(beer, 100, 21, 71)
    assert(counts.opens == 0 and labelsSeen["JUKEBOX"] and labelsSeen["FPV ARCADE"] and labelsSeen["Exit"],
        "Beer Goggles keeps its main landmarks and exit below the bitmap guard.")
    counts = nil

    local mall = fixture(2, 770, 770, shopMemory)
    walk(mall, 110, 20, 81)
    assert(counts.opens == 0 and labelsSeen["Exit"] and colorsSeen[0xe05a60] and colorsSeen[0xa3a8a8],
        "Red Tag keeps its exit, aisle paint and moving carts below the bitmap guard.")
    counts = nil

    do
        local dockX, dockY = table.unpack(downtown.sideDoor)
        local dockFilm = fixture(0, dockX, dockY, streetMemory, nil, function(state)
            state.mallWins, state.expAccepted, state.controlCardsSeen = 1, import("data.campaign").bits.sideDoor, 15
        end)
        step(dockFilm)
        values[ids.sd] = 1024
        step(dockFilm, true)
        step(dockFilm, true) -- The launch checkpoint holds the first flight frame until the next callback.
        assert(showingFlight() and labelsSeen["0 / 6 TAKES"], "The radio starts the accepted private film job using SD.")
        values[ids.rud] = 1024
        for _ = 1, 13 do step(dockFilm, true) end
        values[ids.rud], values[ids.ail], values[ids.ele] = 0, 610, 0
        for _ = 1, 55 do
            step(dockFilm, true)
            if labelsSeen["1 / 6 TAKES"] then break end
        end
        assert(labelsSeen["Recording the pass"] and labelsSeen["1 / 6 TAKES"],
            "The first dockside flyby records with live radio yaw and translational stick input.")
        local peak = counts.peakDraws
        values[ids.ail], values[ids.ele], values[ids.sd] = 0, 0, -1024
        for _ = 1, 180 do
            step(dockFilm, true)
            if not showingFlight() then break end
        end
        local fixtureSave = saved().state
        assert(not showingFlight() and counts.opens == 0 and fixtureSave.expDone == 0
            and fixtureSave.cash == import("config").startingCash,
            "An incomplete flyby returns without collecting a private job payout.")
        counts = nil
        print(string.format("PASS dockside flyby on modeled TX-15 at %d KiB, %d peak LCD calls through the first take",
            streetMemory, peak))
    end

    local onFoot = fixture(0, 581, 659, compactMemory, "g")
    walk(onFoot, 195, 26, 155)
    local carDraws, treeDraws, recoveredTile = 0, textureDraws[path("tree.png")] or 0, false
    for name, times in pairs(textureDraws) do
        if string.match(name, "/car%d+_") then carDraws = carDraws+times end
        if string.match(name, "/([a-z]+%d+_%d+)") == missedTile then recoveredTile = true end
    end
    assert(missedTile and recoveredTile, "A transient SD read loss must allow the affected tile to paint later.")
    assert(floorTiles >= 8 and carDraws > 0 and treeDraws > 0,
        "Once compact walking tiles settle, small resident traffic and tree art should still get load turns.")
    local streetTiles = floorTiles
    counts = nil

    local returnFlight = fixture(1, 270, 168, compactMemory, "j")
    step(returnFlight)
    values[ids.sd] = 1024
    step(returnFlight)
    assert(showingFlight(), "Launch inside JB's workshop through the normal switch input.")
    values[ids.ail] = 1024
    for _ = 1, 48 do step(returnFlight, true) end
    values[ids.ail], values[ids.sd] = 0, -1024
    for _ = 1, 120 do
        step(returnFlight, true)
        if not showingFlight() then break end
    end
    assert(not showingFlight(), "Return to the workshop floor through the normal switch input.")
    assert(flightReads > 0, "Exercise the flight decoder as the camera exposes new terrain.")
    walk(returnFlight, 90, 22, 55)
    assert(floorTiles >= 5 and labelsSeen["JB'S FPV SHOP"], "Walking detail returns after landing.")
    counts = nil

    assert(tick(returnFlight, tx.EVT_VIRTUAL_ENTER_LONG) == 0)
    local report = assert(disk[path("GTD-support.txt")])
    local function statistic(name)
        local value = tonumber(string.match(report, "\n" .. name .. "=(%d+)"))
        assert(value, "Missing radio report field: " .. name)
        return value
    end
    local attempts, loads = statistic("world_bitmap_reads"), statistic("world_bitmap_loaded")
    assert(attempts > 0 and loads > 0 and loads <= attempts,
        "The support report should distinguish attempted world loads from decoded bitmaps.")
    assert(statistic("world_bitmap_misses") > 0 and statistic("world_bitmap_deferred") > 0
        and statistic("world_min_free_kib") <= compactMemory)
    assert(statistic("walk_peak_draws") > 0 and statistic("flight_peak_draws") > 0,
        "The support report should record both walking and flying paint work.")
    assert(math.max(statistic("walk_max_gap_ms"), statistic("flight_max_gap_ms")) >= 100,
        "The support report should retain the injected SD stall.")

    local function loanerReady(state)
        state.rcBrief, state.rcPlaneBest, state.controlCardsSeen, state.vehicleSeen = 63, 1900, 31, vehicles.mask
    end
    -- This budget admits full walking tiles. Fast loaners should still request compact tiles.
    for _, run in ipairs({ { downtown.rcCar, "Bash & Break buggy", 620, 300, 0, 65 },
        { downtown.rcRidgePlane, "Suncrest airplane", 744, 0, -470, 65 } }) do
        local point, name, power, steer, pitch, frames = table.unpack(run)
        local tool = fixture(0, point[1], point[2], 640, nil, loanerReady)
        step(tool)
        counts.rapidLoaner, counts.rapidTiles = name, 0
        step(tool, true, tx.EVT_VIRTUAL_ENTER)
        step(tool, true) -- Draw the saved loaner handoff before reading the initial throttle.
        step(tool, true)
        assert(labelsSeen["ALT 0 ft / POWER 0%"] or labelsSeen["BRAKE"], name .. " must launch from its walk-up contact.")
        values[ids.thr], values[ids.ail], values[ids.ele] = power, steer, pitch
        for _ = 1, frames do step(tool, true) end
        assert(counts.rapidTiles > 0 and not counts.fullLoanerTile,
            name .. " should decode only compact terrain while the course is moving.")
        local peak, decodes = counts.peakDraws, flightReads
        values[ids.thr], values[ids.ail], values[ids.ele] = -1024, 0, 0
        counts.rapidLoaner = nil
        step(tool, false, tx.EVT_VIRTUAL_ENTER)
        step(tool)
        assert(labelsSeen["Loaner returned."], name .. " must return to the walk-up contact normally.")
        counts = nil
        print(string.format("PASS paced %s replay at 640 KiB, %d bitmap opens and %d peak LCD calls",
            name, decodes, peak))
    end

    for name, original in pairs(lcd) do tx.lcd[name] = original end
    tx.Bitmap.open, tx.lcd.drawBitmap = open, drawBitmap
    coldBudget, texturePool, disk, values, labels = 802*1024, nil, {}, {}, {}
    print(string.format("PASS constrained TX-15 replay, 141–235 KiB modeled memory, low-memory LCD peaks %d street / %d shop",
        lowStreetDraws, lowShopDraws))
    print(string.format("PASS at 235 KiB, %d settled street tiles and %d car / %d tree bitmap paints over 195 frames",
        streetTiles, carDraws, treeDraws))
end

do
    local open, readMemory, paint = tx.Bitmap.open, tx.getAvailableMemory, tx.lcd.drawFilledRectangle
    local play, write, drawBitmap = tx.playFile, tx.io.write, tx.lcd.drawBitmap
    local sample
    tx.Bitmap.open = function(name, ...)
        if sample then sample.opens = sample.opens+1 end
        if sample and sample.repair then
            local w, h = imageSize(name)
            if w > 0 and h > 0 then
                assert(readMemory() >= 168*1024+w*h*6, "Idle decode spent its heap reserve")
            end
            local attempts = sample.repair.attempts
            attempts[name] = (attempts[name] or 0)+1
            if string.match(name, "/g%d+_%d+_sd%.png$") then
                if not sample.repair.transient then
                    sample.repair.transient = name
                    return "failed"
                end
                if name ~= sample.repair.transient and not sample.repair.permanent then sample.repair.permanent = name end
                if name == sample.repair.permanent then return "failed" end
            end
        end
        return open(name, ...)
    end
    tx.lcd.drawBitmap = function(bitmap, ...)
        if sample and sample.repair and type(bitmap) == "table" then
            sample.repair.drawn[bitmap.filename] = true
        end
        return drawBitmap(bitmap, ...)
    end
    tx.getAvailableMemory = function()
        if sample then sample.memoryReads = sample.memoryReads+1 end
        return readMemory()
    end
    tx.lcd.drawFilledRectangle = function(x, y, w, h, ink, ...)
        if sample then
            sample.draws = sample.draws+1
            if sample.actorInks and sample.actorInks[ink] ~= nil then sample.actorInks[ink] = true end
        end
        return paint(x, y, w, h, ink, ...)
    end
    tx.playFile = function(...)
        if sample then sample.audio = sample.audio+1 end
        return play(...)
    end
    tx.io.write = function(name, data)
        if sample then
            if name == path("GTD-support.txt") then sample.reports = sample.reports+1 end
            if string.match(name, "%.sealed$") then sample.checkpoints = sample.checkpoints+1 end
        end
        return write(name, data)
    end

    local function seedOutdoor(point)
        disk, values, labels = {}, { [ids.thr] = -1024, [ids.sd] = -1024 }, {}
        local state = Save.defaults(downtown)
        state.story, state.whoop, state.controlCardsSeen = 5, 1, 1
        state.x, state.y = point and point[1]+18 or 581, point and point[2]+24 or 659
        seedLegacy(state, 500)
        return state
    end

    internal, external, coldBudget, texturePool = 0, 0, 109*1024, nil
    seedOutdoor()
    sample = { opens = 0, memoryReads = 0, draws = 0, audio = 0, reports = 0, checkpoints = 0 }
    local tool = loadTool("GrandTheftDrone.lua")
    assert(labels.Continue and compactShown(disk[path("gtd-image.log")], "rooftop_menu"))
    enterGame(tool)
    showCover(tool)
    assert(labels.DOWNTOWN, "Fallback must draw the walkable street at 109 KiB")
    assert(tick(tool, tx.EVT_VIRTUAL_ENTER_LONG) == 0 and saved(), "Fallback must allow saving progress")
    internal = 1
    for _ = 1, 24 do assert(tick(tool) == 0) end
    assert(labels["RF CHECK FAILED"] and compactShown(disk[path("gtd-image.log")], "rf_warning"),
        "Low-memory art must retain the RF gate")
    internal = 0
    assert(sample.opens == 0)

    coldBudget = 50*1024
    local start = seedOutdoor()
    start.x, start.y = 400, 990
    seedLegacy(start, 500)
    sample = { opens = 0, memoryReads = 0, draws = 0, audio = 0, reports = 0, checkpoints = 0 }
    local bike = loadTool("GrandTheftDrone.lua")
    enterGame(bike)
    tick(bike, tx.EVT_VIRTUAL_ENTER)
    for _ = 1, 48 do tick(bike) end
    assert(labels["LiPo City E-bike"] and compactShown(disk[path("gtd-image.log")], "v_ebike"),
        "The first e-bike card must retain its drawing at 50 KiB")
    assert(sample.opens == 0)
    disk, values, labels = {}, { [ids.thr] = -1024, [ids.sd] = -1024 }, {}
    local atBot = Save.defaults(downtown)
    atBot.x, atBot.y, atBot.pilotIntroSeen = downtown.dumpster[1], downtown.dumpster[2]+24, 1
    seedLegacy(atBot, 500)
    local bot = loadTool("GrandTheftDrone.lua")
    enterGame(bot)
    tick(bot, tx.EVT_VIRTUAL_ENTER)
    tick(bot, tx.EVT_VIRTUAL_ENTER)
    for _ = 1, 145 do
        if labels["NEW CONTACT"] then break end
        tick(bot)
    end
    assert(labels["NEW CONTACT"] and exactPortraitShown(disk[path("gtd-image.log")], "i_bot"),
        "Bot's character introduction must render at 50 KiB")
    coldBudget = 109*1024
    disk, labels = {}, {}
    local openSD, dropped = tx.io.open, false
    tx.io.open = function(name, mode)
        if name == path("preview_boot.gtr") and not dropped then dropped = true; return nil end
        return openSD(name, mode)
    end
    local recovery = loadTool("GrandTheftDrone.lua", true)
    for _ = 1, 12 do tick(recovery) end
    tx.io.open = openSD
    assert(dropped and compactShown(disk[path("gtd-image.log")], "boot"),
        "A transient SD read failure should retry the compact cover before starting the splash timer")
    disk, labels = {}, {}
    local exiting = startTool("GrandTheftDrone.lua")
    for _ = 1, 12 do
        assert(tick(exiting) == 0)
        if labels["Loading artwork..."] then break end
    end
    assert(labels["Loading artwork..."] and tick(exiting, tx.EVT_VIRTUAL_EXIT) == 1,
        "RTN must leave the game while the compact splash is loading")
    disk, labels = { [path("preview_boot.gtr")] = "GTR1truncated" }, {}
    loadTool("GrandTheftDrone.lua")
    assert(labels["GRAND THEFT"] and string.find(disk[path("gtd-image.log")], "boot.gtr  Illustration unavailable", 1, true),
        "An incomplete safe-art file should leave a playable startup with a diagnostic entry")
    assert(sample.opens == 0)
    sample = nil
    print("PASS packaged splash, title, RF and corrupt-file recovery at 109 KiB, and Bot and e-bike art at 50 KiB")

    do
        local fills, captions = {}, {}
        local fill, caption = tx.lcd.drawFilledRectangle, tx.lcd.drawText
        tx.lcd.drawFilledRectangle = function(x, y, width, height, color, ...)
            fills[#fills+1] = { y, width, height, color }
            fill(x, y, width, height, color, ...)
        end
        tx.lcd.drawText = function(x, y, line, flags)
            captions[line] = y
            caption(x, y, line, flags)
        end
        local function scene(x, y, setup)
            disk, values, labels = {}, { [ids.thr] = -1024 }, {}
            local state = Save.defaults(downtown)
            state.story, state.whoop, state.controlCardsSeen, state.pilotIntroSeen = 5, 1, 31, 1
            state.x, state.y = x, y
            if setup then setup(state) end
            seedLegacy(state, 400)
            local tool = loadTool("GrandTheftDrone.lua")
            enterGame(tool)
            fills, captions = {}, {}
            for _ = 1, 8 do tick(tool) end
            return tool
        end
        local function painted(color, width, height)
            for _, row in ipairs(fills) do
                if row[4] == color and (not width or math.abs(row[2]-width) <= 1)
                    and math.abs(row[3]-height) <= 1 then return row end
            end
        end

        scene(downtown.heatShrink[1], downtown.heatShrink[2])
        assert(captions["HEAT SHRINK"] and captions["WORLD OF TUBING"]
            and captions["HEAT SHRINK"]+12 <= captions["WORLD OF TUBING"], "Read both shop sign rows at the curb")
        local dollar = downtown.dollarStore
        for _, stop in ipairs({ { dollar[1]-65, dollar[2]-7 }, downtown.devAlley }) do
            scene(stop[1], stop[2])
            assert(captions["DOLLAR STORE"] and captions["EVERYDAY BINS"]
                and captions["DOLLAR STORE"]+12 <= captions["EVERYDAY BINS"],
                "Read both Dollar Store sign rows from the sidewalk and Patch Alley")
        end
        scene(table.unpack(downtown.pastaSupply))
        assert(captions["PASTA 3D"] and captions["BY JOSEPH PASTA"]
            and captions["PASTA 3D"]+12 <= captions["BY JOSEPH PASTA"], "Read the printer sign and byline at the curb")
        scene(table.unpack(downtown.benchPawn))
        assert(captions["BENCH TEST"] and captions["PAWN & REPAIR"]
            and captions["BENCH TEST"]+12 <= captions["PAWN & REPAIR"], "Read both Bench Test Pawn sign rows at the curb")
        local jb = downtown.interior.talk
        scene(jb[1]+65, jb[2]+22, function(s) s.inside = 1 end)
        assert(painted(0xffb35b, 25, 3), "Highlight an available JB before the action radius")
        scene(jb[1]+65, jb[2]+22, function(s) s.inside, s.workOrdersUsed = 1, 2 end)
        assert(not painted(0xffb35b, 25, 3), "Suppress JB's mission marker while the queue is locked")
        local chase = downtown.chase
        scene(chase[1]+54, chase[2]+22, function(s) s.track = 1 end)
        assert(painted(import("config").colors.gold, 2, 6) and not painted(0xffb35b, 25, 3),
            "Tracked Chase uses the gold frame instead of the ready marker")
        local blunte = downtown.interior.blunte
        scene(blunte[1], blunte[2]+18, function(s) s.inside = 1 end)
        assert(painted(import("ui.hud").talkPurple, 11, 11), "Keep Chuggy's chat cue")

        local mall = downtown.mallInterior
        local function mallState(s) s.inside, s.parkTalk, s.mallBrief = 2, 1, 1 end
        assert(#mall.ads == 1 and mall.ads[1][1] == "redtag")
        scene(mall.entry[1], mall.entry[2], mallState)
        assert(captions["PAY MORE, EXPECT ACTION"], "The one Red Tag banner should be legible at the entrance")
        local store = scene(mall.pad[1], mall.pad[2], mallState)
        values[ids.sd] = 1024
        local alert
        for _ = 1, 75 do
            fills, captions = {}, {}
            assert(tick(store) == 0)
            if captions["THE FAA IS WATCHING"] then
                alert = painted(0xff626b, nil, 19)
                break
            end
        end
        assert(alert and alert[1]+alert[3] < 64, "Place the first FAA alert in a compact strip near telemetry")
        tx.lcd.drawFilledRectangle, tx.lcd.drawText = fill, caption
        print("PASS readable storefront, mission and chat cues, sole Red Tag banner and compact FAA alert at 109 KiB")
    end

    for _, run in ipairs({ { "2.12.3", 109, 180 }, { "2.12.3", 235, 1200 },
        { "2.12.6", 69, 1200, downtown.redditPark } }) do
        local budget, seconds, location
        firmware, budget, seconds, location = table.unpack(run)
        local start = seedOutdoor(location)
        coldBudget, texturePool = 802*1024, { resident = 0, peak = 0 }
        local tool = loadTool("GrandTheftDrone.lua")
        coldBudget = budget*1024
        enterGame(tool)
        for _ = 1, 75 do assert(tick(tool) == 0 and not labels["The game stopped."]) end
        collectgarbage("collect")
        local heap = collectgarbage("count")
        local callbacks, renders, peak, held, longestHold = seconds*25, 0, 0, 0, 0
        sample = { opens = 0, memoryReads = 0, draws = 0, audio = 0, reports = 0, checkpoints = 0 }
        if location then
            -- The default player's hoodie plus the coats at the picnic, without bitmap decodes.
            sample.actorInks = { [0x81a6cb] = false, [0x78a29e] = false, [0xd0abda] = false }
        end
        for _ = 1, callbacks do
            labels, sample.draws = {}, 0
            local reports = sample.reports
            assert(tick(tool) == 0 and not labels["The game stopped."])
            if sample.draws > 0 then
                renders, peak, held = renders+1, math.max(peak, sample.draws), 0
            else
                held = held+1
                longestHold = math.max(longestHold, held)
            end
            assert(sample.reports == reports or sample.draws == 0,
                "Keep idle support writes off the world-paint callback")
        end
        collectgarbage("collect")
        local heapGrowth = collectgarbage("count")-heap
        assert(renders >= seconds*2 and renders <= seconds*4+75 and longestHold <= 9,
            "Parked world motion should refresh regularly at a lower rate than active play")
        assert(sample.opens == 0 and sample.audio == 0 and sample.checkpoints == 0 and sample.reports <= 1,
            "Stationary play must not churn asset reads, ambient sounds or unchanged writes")
        assert(sample.memoryReads <= seconds+1 and peak <= 520 and heapGrowth < 64,
            "Stationary play must bound memory checks, LCD work and retained Lua allocations")
        if location then
            for ink, painted in pairs(sample.actorInks) do
                assert(painted, string.format("Keep parked player and picnic sprites visible without bitmaps (missing %06x)", ink))
            end
        end
        sample.draws = 0
        values[ids.ail] = 1024
        assert(tick(tool) == 0 and sample.draws > 0, "Moving the stick must wake the next ground redraw")
        for _ = 1, 8 do assert(tick(tool) == 0) end
        values[ids.ail] = 0
        assert(tick(tool, tx.EVT_VIRTUAL_ENTER_LONG) == 0)
        assert(sample.checkpoints == 1 and saved().state.x > start.x+4, "An explicit save must record movement after waking")
        sample = nil
        print(string.format("PASS %d-minute parked TX-15 in %s on EdgeTX %s at %d KiB, %d paints, longest quiet gap %.2fs, peak %d LCD fills",
            seconds//60, location and "Reddit Park with visible character sprites" or "Downtown", firmware, budget, renders,
            longestHold/25, peak))
    end
    -- Stand still in a dense, initially procedural scene and give the heap room
    -- to recover. The transient texture should land without waking the gimbals.
    firmware = "2.12.6"
    local start = seedOutdoor(downtown.redditPark)
    coldBudget, texturePool = 802*1024, { resident = 0, peak = 0 }
    local parked = loadTool("GrandTheftDrone.lua")
    coldBudget = 109*1024
    enterGame(parked)
    for _ = 1, 90 do assert(tick(parked) == 0) end
    sample = { opens = 0, memoryReads = 0, draws = 0, audio = 0, reports = 0, checkpoints = 0,
        repair = { attempts = {}, drawn = {} } }
    coldBudget = 260*1024
    local previousOpen = -25
    for callback = 1, 3000 do
        local opens = sample.opens
        labels = {}
        assert(tick(parked) == 0 and not labels["The game stopped."])
        if sample.opens > opens then
            assert(sample.opens == opens+1 and callback-previousOpen >= 25,
                "Idle repair must space its decodes and never open two bitmaps in one callback.")
            previousOpen = callback
        end
    end
    local repair = sample.repair
    assert(repair.transient and repair.attempts[repair.transient] == 2 and repair.drawn[repair.transient],
        "A recoverable park tile must retry and become visible without stick input.")
    assert(repair.permanent and repair.attempts[repair.permanent] <= 2 and not repair.drawn[repair.permanent]
        and sample.opens <= 32 and sample.audio == 0 and sample.checkpoints == 0,
        "A broken park tile must stop retrying while idle without sound or save churn.")
    sample = nil
    assert(tick(parked, tx.EVT_VIRTUAL_ENTER_LONG) == 0)
    assert(math.abs(saved().state.x-start.x) < 1 and math.abs(saved().state.y-start.y) < 1)
    print("PASS stationary Reddit Park fills in after heap recovery, retries one failed texture, and abandons a broken texture")

    start = seedOutdoor(downtown.redditPark)
    coldBudget, texturePool = 802*1024, { resident = 0, peak = 0 }
    local autosave = loadTool("GrandTheftDrone.lua")
    coldBudget = 109*1024
    enterGame(autosave)
    values[ids.ail] = 1024
    for _ = 1, 15 do assert(tick(autosave) == 0) end
    values[ids.ail] = 0
    for _ = 1, 300 do assert(tick(autosave) == 0) end
    local collect, collections = tx.collectgarbage, 0
    tx.collectgarbage = function(operation, ...)
        if operation == "collect" then collections = collections+1 end
        return collect(operation, ...)
    end
    sample = { opens = 0, memoryReads = 0, draws = 0, audio = 0, reports = 0, checkpoints = 0 }
    local relieved = false
    for _ = 1, 1500 do
        sample.draws, collections = 0, 0
        assert(tick(autosave) == 0)
        if sample.checkpoints > 0 then
            assert(relieved and collections == 0 and sample.draws == 0,
                "A parked checkpoint must write after a separate heap-relief callback")
            break
        end
        relieved = relieved or collections > 0 and sample.draws == 0
    end
    assert(sample.checkpoints == 1 and saved().state.x > start.x+4)
    sample.draws = 0
    assert(tick(autosave) == 0 and sample.draws == 0, "A quiet save must preserve the held scene")
    sample = nil
    tx.collectgarbage = collect
    print("PASS parked TX-15 autosave separates heap relief, authenticated write, and LCD paint")

    tx.Bitmap.open, tx.getAvailableMemory, tx.lcd.drawFilledRectangle, tx.lcd.drawBitmap = open, readMemory, paint, drawBitmap
    tx.playFile, tx.io.write = play, write
    coldBudget, texturePool, disk, values, labels = 802*1024, nil, {}, {}, {}
    firmware = "2.12.3"
end

if cabinets[3].pack then
    local bar = downtown.beerInterior
    local pilot = Save.defaults(downtown)
    pilot.story, pilot.inside, pilot.music = 5, 6, 0
    pilot.x, pilot.y = bar.arcade[1]+32+2*bar.cabinetPitch, bar.arcade[2]+104
    local loadScript, memory, collect = tx.loadScript, tx.getAvailableMemory, tx.collectgarbage
    local paint, open = tx.lcd.drawFilledRectangle, tx.io.open
    local failures, pressure, work, recovered = 0, false, 0, 0
    tx.loadScript = function(name, access)
        if string.match(name, "/arcade/bad%-reflex%-") then
            failures = failures+1
            return nil, "Cabinet failed to load"
        end
        return loadScript(name, access)
    end
    tx.getAvailableMemory = function() return pressure and 4*1024 or memory() end
    tx.collectgarbage = function(mode, ...)
        if pressure and mode == "collect" then
            pressure, recovered = false, recovered+1
        end
        return collect(mode, ...)
    end
    tx.io.open = function(...)
        work = work+1
        return open(...)
    end
    tx.lcd.drawFilledRectangle = function(...)
        assert(not pressure, "Retain the bar frame while recovering from critically low heap")
        work = work+1
        return paint(...)
    end
    internal, external, firmware = 0, 0, "2.12.6"
    disk, values, labels = {}, { [ids.sd] = -1024, [ids.thr] = -1024 }, {}
    seedLegacy(pilot, 1)
    local tool = loadTool("GrandTheftDrone.lua")
    enterGame(tool)
    for _ = 1, 12 do assert(tick(tool) == 0) end
    assert(tick(tool, tx.EVT_VIRTUAL_ENTER) == 0)
    for _ = 1, 32 do assert(tick(tool) == 0) end
    if labels["RTN - Back to bar"] then assert(tick(tool, tx.EVT_VIRTUAL_EXIT) == 0) end
    labels = {}
    for _ = 1, 60 do assert(tick(tool) == 0) end
    assert(failures == 1 and (labels["OK/SF - Play Bad Reflex"] or labels["OK - Play Bad Reflex"]),
        "Reopen the bar after a cabinet load error")
    values[ids.ail] = -768
    pressure, work = true, 0
    assert(tick(tool) == 0 and recovered == 1 and work == 0, "Give memory relief its own callback")
    for _ = 1, 9 do assert(tick(tool) == 0) end
    values[ids.ail] = 0
    assert(tick(tool, tx.EVT_VIRTUAL_EXIT) == 0 and saved().state.x < pilot.x-4)
    tx.loadScript, tx.getAvailableMemory, tx.collectgarbage = loadScript, memory, collect
    tx.lcd.drawFilledRectangle, tx.io.open = paint, open
    print("PASS failed Bad Reflex load returns to the bar and reserves an isolated callback for a 4 KiB heap drop")
end
