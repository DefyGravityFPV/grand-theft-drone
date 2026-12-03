local root = "/SCRIPTS/GTD/"
local version = "@GTD_VERSION@"
-- BEGIN SOURCE ONLY
local sourceParts = tonumber("@GTD_SOURCE_PARTS@") or 0
-- END SOURCE ONLY
local logPath, previousPath = root .. "gtd-boot.log", root .. "gtd-boot-prev.log"
local supportPath = root .. "GTD-support.txt"
local header = "GTD SUPPORT 1\nplatform=edgetx\nbuild=" .. version .. "\n"
local bootHeader = "GTD BOOT 1\n"
local stage, started, entries, chunk, game, failure
local fault, faultDetail, report, faultAt
local factories, piece, simulator, upgrade, requirement
local targetPatch = { t15h7 = 5, t18h7 = 5, v15 = 5, h17 = 5, gx10 = 6 }

local function write(path, contents)
    local file = io.open(path, "w")
    if not file then return end
    io.write(file, contents)
    io.close(file)
end

local function rotateLog()
    local file = io.open(logPath, "r")
    if not file then return end
    local previous = io.read(file, 1024)
    io.close(file)
    if not previous or previous == "" then return end
    if string.sub(previous, 1, #bootHeader) ~= bootHeader then previous = bootHeader .. "Legacy trace omitted.\n" end
    write(previousPath, previous)
end

local function record(message)
    entries[#entries+1] = string.format("%d ms  %s", (getTime()-started)*10, message)
    pcall(write, logPath, bootHeader .. table.concat(entries, "\n") .. "\n")
end

local function screen(detail, detected)
    lcd.clear()
    local left, title, status, exit, text, hint = 12, 2, 38, 54, 0, 0
    if not failure and _VERSION == "Lua 5.3" and lcd.RGB and lcd.drawFilledCircle and lcd.drawFilledRectangle
        and (LCD_W or 0) >= 320 and (LCD_H or 0) >= 240 then
        local w, h, fill, rgb = LCD_W, LCD_H, lcd.drawFilledRectangle, lcd.RGB
        local floor = math.floor
        local horizon, width = floor(h*5/8), w-32
        local ink = rgb(0x1a102b)
        fill(0, 0, w, h, ink)
        local band = floor(h/6)
        fill(16, band, width, horizon-band, rgb(0x70417c))
        fill(16, 2*band, width, horizon-2*band, rgb(0xd46c85))

        local x, y = floor(w*7/10), floor(h*2/5)
        local u = floor(h/100)
        lcd.drawFilledCircle(x, y, 15*u, rgb(0xffb477))

        local city = rgb(0x271737)
        for i = 0, 7 do
            local height = (5+i*7%11)*u
            fill(16+floor(i*width/9), horizon-height, floor(width/10), height, city)
        end
        fill(16, horizon, width, band, city)
        y = y-4*u
        fill(x-16*u, y, 32*u, 3*u, ink)
        fill(x-16*u, y-3*u, 8*u, u, ink)
        fill(x+8*u, y-3*u, 8*u, u, ink)
        fill(x-4*u, y-3*u, 8*u, 8*u, ink)
        fill(x-u, y+2*u, 2*u, u, rgb(0x71e0e0))

        left, title, status, exit = 16, 12, h-67, h-29
        text, hint = rgb(0xffe9ea), rgb(0x8cd9df)
    end
    lcd.drawText(left, title, "Grand Theft Drone", (MIDSIZE or 0) + text)
    if detected then lcd.drawText(left, status-17, "Detected: " .. detected, hint) end
    lcd.drawText(left, status, detail, text)
    lcd.drawText(left, exit, "RTN  Exit", (SMLSIZE or 0) + hint)
    if failure then lcd.drawText(12, 89, "Report: GTD-support.txt", SMLSIZE or 0) end
    return 0
end

local function fail(detail, reason, raw)
    fault, faultDetail, faultAt = reason, raw, getTime()
    report = game and game.supportFault
    failure, chunk, game, factories = detail, nil, nil, nil
    return screen(failure)
end

local function versionPart(value)
    return type(value) == "number" and value >= 0 and value < 100 and value % 1 == 0
end

local function init()
    stage, started, entries = "show", getTime(), {}
    chunk, game, factories, failure, report, fault, faultDetail = nil, nil, nil, nil, nil, nil, nil
    local _, _, radio, major, minor, patch, os = pcall(getVersion)
    radio = type(radio) == "string" and string.lower(radio) or ""
    simulator = string.sub(radio, -5) == "-simu"
    if simulator then radio = string.sub(radio, 1, -6) end
    local target = string.match(radio, "^[%w+_-]+$")
    local minimum = targetPatch[string.gsub(radio, "%-?max$", "")] or 3

    -- The EdgeTX API supplies the release numbers separately from its build label.
    upgrade = "unknown"
    if target and os == "EdgeTX" and versionPart(major) and versionPart(minor) and versionPart(patch) then
        upgrade = string.format("%d.%d.%d", major, minor, patch)
        if _VERSION == "Lua 5.3" and 10000*major+100*minor+patch >= 21200+minimum then upgrade = nil end
    end
    requirement = upgrade and "Requires EdgeTX 2.12." .. minimum .. "+"
end

local function open(path, mode)
    local ok, loaded, reason = pcall(loadScript, root .. path, mode)
    if ok and type(loaded) == "function" then return loaded end
    return nil, ok and reason or loaded
end

-- BEGIN SOURCE ONLY
local function bindSource()
    local loaded = {}
    local function import(name)
        if not loaded[name] then
            local factory = assert(factories[name], "Missing GTD module: " .. name)
            loaded[name] = factory(import)
            factories[name] = nil
        end
        return loaded[name]
    end
    return import("entry.edgetx")
end
-- END SOURCE ONLY

local function run(event, touch)
    if not failure and stage == "running" then
        local ok, result = pcall(game.run, event, touch)
        if not ok then return fail("The game stopped.", "runtime_error", result) end
        return result
    end
    if event and (event == EVT_VIRTUAL_EXIT or event == EVT_EXIT_BREAK) then return 1 end
    if upgrade then return screen(requirement, upgrade) end
    if failure then
        if fault and getTime()-faultAt >= 100 then
            local send, reason, raw = report, fault, faultDetail
            report, fault, faultDetail = nil, nil, nil
            if not (send and pcall(send, stage, reason, raw)) then
                pcall(write, supportPath, header .. "status=failed\nstage=" .. stage .. "\nreason=" .. reason .. "\n")
            end
            if entries then
                pcall(record, "Error: " .. reason)
            end
        end
        return screen(failure)
    elseif stage == "show" then
        stage = "load"
    elseif stage == "load" then
        pcall(rotateLog)
        record("GTD " .. version)
        -- BEGIN SOURCE ONLY
        if sourceParts > 0 then
            factories, piece, stage = {}, 1, "source"
            record("Opening source-only game in " .. sourceParts .. " parts")
            collectgarbage("collect")
            screen("Loading game source...")
            return 0
        end
        -- END SOURCE ONLY
        local format = simulator and "source" or "bytecode"
        record("Opening game " .. format)
        collectgarbage("collect")
        local loaded, reason = open("gtd-runtime", simulator and "tx" or "bx")
        if not loaded then return fail("Check the game files on the SD card.", "package_load", reason) end
        chunk, stage = loaded, "bind"
        record("Loaded game " .. format)
    -- BEGIN SOURCE ONLY
    elseif stage == "source" then
        local path = string.format("source-%s/part%02d", version, piece)
        record("Opening source part " .. piece)
        local loaded, message = open(path, simulator and "tx" or "bt")
        if not loaded then return fail("Check the source files on the SD card.", "source_load", message) end
        local bound, reason = pcall(loaded, factories)
        if not bound then return fail("Could not prepare the source.", "source_bind", reason) end
        screen(string.format("Loading game source... %d/%d", piece, sourceParts))
        piece = piece+1
        if piece > sourceParts then chunk, stage = bindSource, "bind" end
        return 0
    -- END SOURCE ONLY
    elseif stage == "bind" then
        record("Loading game modules")
        local ok, loaded = pcall(chunk)
        chunk = nil
        if not ok then return fail("Could not prepare the game.", "module_bind", loaded) end
        if type(loaded) ~= "table" or loaded.version ~= version or type(loaded.init) ~= "function"
            or type(loaded.run) ~= "function" then
            return fail("Install the complete game package.", "runtime_mismatch")
        end
        game, stage = loaded, "init"
    elseif stage == "init" then
        record("Starting game")
        collectgarbage("collect")
        local package = "standard"
        -- BEGIN SOURCE ONLY
        package = "source-only"
        -- END SOURCE ONLY
        local ok, error = pcall(game.init, package)
        if not ok then return fail("Could not start the game.", "init_error", error) end
        stage = "first"
    elseif stage == "first" then
        record("Drawing first game frame")
        local ok, result = pcall(game.run, 0)
        if not ok then return fail("Could not draw the game.", "first_frame_error", result) end
        record("First game frame complete")
        entries, stage = nil, "running"
        return result
    end
    return screen(stage == "load" and "Loading game files..." or "Preparing the game...")
end

return { init = init, run = run }
