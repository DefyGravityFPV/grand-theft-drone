local NativeText = require("engine.native_text")
local Preview = require("engine.preview_art")
local PortraitPixels = require("engine.portrait_pixels")
local Switches = require("platform.edgetx_switches")
local Models = require("platform.edgetx_models")
local ArcadeSignals = require("gameplay.arcade_signals")
local Native = {}
local ROOT = "/SCRIPTS/GTD/"
local layouts = { ["320x240"] = true, ["320x480"] = true, ["480x272"] = true,
    ["480x320"] = true, ["800x480"] = true }
-- Pixel upper bounds for ordinary packaged bitmaps. Prepared scene bands pass exact sizes.
local bitmapPixels = { tile = 97*97, portrait = 66*68, advert = 24*24,
    sprite = 108*77, backdrop = 512*320 }
-- Generated sprite families share a maximum pixel area across poses.
local spritePixels = { backpack = 18*19, bike = 28*28, bin = 35*29, car = 38*22,
    city = 56*24, county = 56*24, djx = 30*30, drone = 24*24, faa = 38*22,
    ped = 17*23, radio = 24*16, rc = 40*40, red = 49*36, s = 160*36, tree = 44*49 }
local directions = { "s", "e", "w", "n" }
local radioBrands = {
    tx15 = "RadioKing", gx15 = "RadioKing", gx10 = "RadioKing", tx16s = "RadioKing",
    tx16smk2 = "RadioKing", tx16smk3 = "RadioKing",
    t15 = "JumpShark", t15pro = "JumpShark", t15h7 = "JumpShark", t16 = "JumpShark",
    t18 = "JumpShark", t18h7 = "JumpShark", t22 = "JumpShark",
    nv14 = "FlyGuy", el18 = "FlyGuy", pa01 = "FlyGuy", pl18 = "FlyGuy",
    pl18ev = "FlyGuy", pl18u = "FlyGuy", st16 = "FlyGuy",
    x10 = "FarSky", x10express = "FarSky", x12s = "FarSky",
    c14 = "iFlying", v12 = "HelloSkyline", v15 = "HelloSkyline", v16 = "HelloSkyline",
    h17 = "SenderWing",
}
local compactTilePixels = 49*49
local bitmapReserve = 160*1024
-- A streamed card retains one checked strip long enough to paint it. World
-- sprites and menu art can retain several images and keep the larger reserve.
local streamedBitmapReserve = 40*1024
local previewPaintLimit = 96
local minimumWorldDecode = bitmapReserve + spritePixels.backpack*6
-- Idle paints run at a reduced cadence. Admit at most one visible repair per
-- eight paints and retain spare heap for input, simulation, and firmware.
local idleDecodeSpacing, idleDecodeLimit, idleExtraReserve = 8, 32, 8*1024
local worldHeadroom, criticalWorldHeadroom = 96*1024, 48*1024
local floor = math.floor
local function round(v) return floor(v+0.5) end
local function noop() end
local function eventIs(event, code) return code ~= nil and event == code end

local function source(name)
    local hardwareIndex = _ENV["MIXSRC_" .. name]
    if type(hardwareIndex) == "number" and hardwareIndex > 0 then return hardwareIndex, true end
    local physicalSwitch = string.match(name, "^S([A-Z])$")
    if getFieldInfo then
        local info = getFieldInfo(string.lower(name)) or getFieldInfo(name)
        local index = info and info.id
        local canonical = physicalSwitch and info and info.desc == "Switch " .. physicalSwitch
        if type(index) == "number" and index > 0 and (not physicalSwitch or info.desc and info.desc ~= "") then
            return index, canonical
        end
        -- The legacy field lookup describes hardware sources. A menu alias can refer
        -- to a different switch or to telemetry, and older firmware cannot verify its type.
        if physicalSwitch and not getSwitchInfo then return end
    end
    if getSourceIndex then
        local index = getSourceIndex(name)
        if type(index) == "number" and index > 0 then return index end
    end
end

local function flag(color, cache)
    local value = cache[color]
    if not value then value = lcd.RGB(color); cache[color] = value end
    return value
end

local function invertedExclamationTail(value)
    if string.byte(value, 1) == 0xc2 and string.byte(value, 2) == 0xa1
        and not string.find(value, "[\128-\255]", 3) then
        return string.sub(value, 3)
    end
end

local function fontsFor(scale)
    local fonts = { tiny = SMLSIZE or 0, small = SMLSIZE or 0, normal = 0,
        heading = MIDSIZE or 0, adTiny = TINSIZE or SMLSIZE or 0, adBold = BOLD or 0,
        adDisplay = DBLSIZE or MIDSIZE or 0, adTall = XLSIZE or XXLSIZE or DBLSIZE or MIDSIZE or 0 }
    -- The 480x272 model has room for the regular LCD fonts even with a shorter viewport.
    if (scale >= 0.8 and scale <= 1.0) or not lcd.sizeText then return fonts end

    local targets = { tiny = 10, small = 12, normal = 15, heading = 21, adDisplay = 32, adTall = 42 }
    local candidates = { TINSIZE or SMLSIZE or 0, SMLSIZE or 0, 0, MIDSIZE or 0, DBLSIZE or 0 }
    if XLSIZE then candidates[#candidates+1] = XLSIZE end
    if XXLSIZE then candidates[#candidates+1] = XXLSIZE end
    for size, height in pairs(targets) do
        local error = math.huge
        for _, candidate in ipairs(candidates) do
            local _, measured = lcd.sizeText("Mg", candidate)
            local distance = measured and math.abs(measured - scale*height)
            if distance and distance < error then
                error, fonts[size] = distance, candidate
            end
        end
    end
    return fonts
end

function Native.new(withLocalizedText, sceneImages)
    sceneImages = sceneImages or {}
    local width, height = LCD_W or 480, LCD_H or 320
    local resolution = string.format("%dx%d", width, height)
    local scale = math.min(width/480, height/320)
    local viewWidth, viewHeight = round(480*scale), round(320*scale)
    local offsetX, offsetY = (width-viewWidth)//2, (height-viewHeight)//2
    local function sx(x) return offsetX+round(x*scale) end
    local function sy(y) return offsetY+round(y*scale) end
    local p = { native = true, axisLabels = "MODE 2 GIMBALS",
        axisHelp = "Move with the right stick. Left yaw strafes on foot. Flight height is automatic.",
        resolution = resolution, pixelScale = scale, supported = layouts[resolution] and type(lcd.RGB) == "function",
        adScale = math.max(1, round(scale))/scale, compactAds = scale < 0.94 or scale > 1.2 }
    local cache, images, retries = {}, {}, {}
    local color = function(value) return flag(value, cache) end
    local fonts = fontsFor(scale)
    if lcd.sizeText then
        local adHeights = {}
        for _, size in ipairs({ "heading", "normal", "small", "tiny", "adTiny", "adBold", "adDisplay", "adTall" }) do
            local _, pixels = lcd.sizeText("Mg", fonts[size])
            if pixels and pixels > 0 then adHeights[size] = pixels/scale end
        end
        if adHeights.heading and adHeights.normal and adHeights.tiny and adHeights.adTiny then p.adTextHeight = adHeights end
    end
    local nativeText, fastVehicleActive, worldIdle, worldSettled
    local get = getSourceValue or getValue
    local ail, ele, thr, rud = source("ail"), source("ele"), source("thr"), source("rud")
    local firmware, radio
    if getVersion then firmware, radio = getVersion() end
    local simulator = type(radio) == "string" and string.sub(radio, -5) == "-simu"
    local major, minor, patch
    if type(firmware) == "string" then major, minor, patch = string.match(firmware, "^(%d+)%.(%d+)%.(%d+)") end
    major, minor, patch = tonumber(major), tonumber(minor), tonumber(patch)
    -- EdgeTX #7509 fixed a native SD bitmap allocation crash in 2.12.3.
    local bitmapFixed = major and (major > 2 or major == 2 and (minor > 12 or minor == 12 and patch >= 3))
    local firmwareSafe = not simulator and not bitmapFixed
    p.bitmapProfile = firmwareSafe and "firmware_safe" or "full"
    function p.freeMemory()
        -- EdgeTX supplies a placeholder heap size in simulator builds.
        if not simulator and getAvailableMemory then return getAvailableMemory() end
    end
    if withLocalizedText then
        nativeText = NativeText.new(ROOT, scale, p.freeMemory, function()
            return not fastVehicleActive and not worldIdle
        end)
        p.setLanguage = nativeText.setLanguage
        function p.canRenderText(value)
            return lcd.sizeText and invertedExclamationTail(value) ~= nil
                or not string.find(value, "[\194-\244]") or nativeText.canDraw(value)
        end
    end
    function p.radioSettings()
        if getGeneralSettings then
            local ok, settings = pcall(getGeneralSettings)
            if ok and type(settings) == "table" then return settings end
        end
    end
    if getValue and getGeneralSettings and not simulator then
        local batteryMin, batterySpan, lastReading, level
        function p.radioBatteryLevel()
            local now = getTime()
            if lastReading and now-lastReading < 100 then return level end
            if not lastReading then
                local settings = p.radioSettings()
                if settings then
                    local low, high = settings.battMin, settings.battMax
                    if type(low) == "number" and type(high) == "number" and low > 0 and high > low and high < math.huge then
                        batteryMin, batterySpan = low, high-low
                    end
                end
            end
            lastReading, level = now, nil
            if batterySpan then
                local ok, volts = pcall(getValue, "tx-voltage")
                if ok and type(volts) == "number" and volts > 0 and volts < math.huge then
                    level = math.max(0, math.min(1, (volts-batteryMin)/batterySpan))
                end
            end
            return level
        end
    end
    local radioId = string.gsub(string.lower(tostring(radio)), "%-simu$", "")
    -- The stock firmware reports a target, shared by base and MAX editions.
    local maxTarget = string.match(radioId, "^(.-)%-?max$")
    local radioMax = maxTarget and radioBrands[maxTarget] == "RadioKing"
    if radioMax then radioId = maxTarget end
    local tx15 = radioId == "tx15"
    p.deviceCalibration = tx15 and not simulator and not firmwareSafe
    local earlySwitchMetadata = major == 2 and minor == 12 and patch < 5
    local switches = Switches.new(source, get, radioId, earlySwitchMetadata)
    local raw = { x = 0, y = 0, z = 0, yaw = 0, springless = true,
        puzzleSwitches = switches.puzzleAvailable and {} or nil, arcadeLevers = switches.cabinetLabels and {} or nil }
    local missingAxes, puzzleSwitchesReady
    local function inputSupport()
        return not get and "input_unavailable" or (missingAxes and missingAxes ~= 0 or not (ail and ele and thr and rud))
            and "axes_missing" or not puzzleSwitchesReady and "switches_missing" or "available"
    end
    puzzleSwitchesReady = switches.puzzleAvailable
    p.inputSupport = inputSupport()
    local skipEnterRelease = false
    local count, age, worldReads, tileReads, adReads = 0, 0, 0, 0, 0
    local nextWorldDecode, recoveryUntil, lastCollection = 0, 0, -10
    local nextWorldMemoryProbe, frameMemoryGuard = 0, nil
    local nextIdleDecode, idleDecodes, idleProbe, idleFree = 0, 0, -1, nil
    local idleFailures = {}
    local recoveryFirstRead = false
    local signWaitingAt, nextSignTurn = -2, 0
    local lastCheckpointRelief = -1
    local nextWorldHeapProbe, relievedFree = 0, nil
    local bitmapLimits = { tile = 16, portrait = 5, backdrop = 1, advert = 3, sprite = 72 }
    local bitmapCounts = { tile = 0, portrait = 0, backdrop = 0, advert = 0, sprite = 0 }
    local cachedBytes = { tile = 0, portrait = 0, backdrop = 0, advert = 0, sprite = 0 }
    local byteLimits = { tile = 12*bitmapPixels.tile*2, sprite = 64*1024, portrait = 64*1024 }
    local worldArt = { attempts = 0, loaded = 0, misses = 0, guards = 0, deferred = 0 }
    local discardedBytes = 0
    local art, artEvents, interrupted, lastArtIssue, worldRoom, compactTiles, purgedRoomArt
    local function closePortraitArt()
        if art and art.portraitStream then PortraitPixels.close(art.portraitStream) end
    end
    local dialoguePreview, dialoguePreviewName, dialoguePreviewRetry
    local artLog = "gtd-image.log"
    local artHeader = "GTD ART 1\n"

    function p.worldArtStats() return worldArt end

    local function observeWorldMemory(free)
        if type(free) == "number" and (not worldArt.minFree or free < worldArt.minFree) then
            worldArt.minFree = free
        end
    end

    local function channel(index)
        local value = index and get and get(index)
        if type(value) == "number" then return value/1024, true end
        return 0, false
    end

    function p.arcadeAxes(raw)
        local mode = getStickMode and getStickMode()
        -- Cabinet controls describe physical sticks. The city uses logical flight axes.
        local rightX = (mode == 3 or mode == 4) and raw.yaw or raw.x
        if mode == 1 or mode == 3 then return rightX, -raw.z, -raw.y end
        return rightX, raw.y, raw.z
    end

    function p.arcadeSignals(raw, dead, state)
        return ArcadeSignals.sample(raw, dead, state, "radio", nil, nil, raw.arcadeLevers, switches.cabinetLabels)
    end

    function p.input(event, touch, bindings)
        local x, haveAil = channel(ail)
        local y, haveEle = channel(ele)
        local z, haveThr = channel(thr)
        local yaw, haveRud = channel(rud)
        raw.x, raw.y, raw.z, raw.yaw = x, -y, z, yaw
        missingAxes = (haveAil and 0 or 1) | (haveEle and 0 or 2) | (haveThr and 0 or 4) | (haveRud and 0 or 8)
        switches:poll(raw)
        local levels = raw.puzzleSwitches
        puzzleSwitchesReady = levels and levels[1] and levels[2] and levels[3] and levels[4] ~= nil
        p.inputSupport = inputSupport()
        local mapped = switches:bindings(bindings)
        local launch, momentaryAction = mapped.launch, mapped.momentary
        if momentaryAction and momentaryAction.pressed then mapped.downAt = getTime() end
        local longSwitch = mapped.downAt and getTime()-mapped.downAt >= 65
        local shortSwitch = mapped.downAt and momentaryAction.released and not longSwitch
        if longSwitch or shortSwitch then mapped.downAt = nil end
        local enter = eventIs(event, EVT_VIRTUAL_ENTER)
        local longKey = eventIs(event, EVT_VIRTUAL_ENTER_LONG) or eventIs(event, EVT_ENTER_LONG)
            or eventIs(event, EVT_ROT_LONG)
        if longKey then
            if killEvents then killEvents(event) else skipEnterRelease = true end
        elseif enter and skipEnterRelease then
            enter, skipEnterRelease = false, false
        elseif eventIs(event, EVT_ENTER_FIRST) or eventIs(event, EVT_ROT_FIRST) then
            skipEnterRelease = false
        end
        raw.pause = longKey or longSwitch
        raw.action = not raw.pause and (mapped.action and mapped.action.pressed or shortSwitch or enter)
        raw.launch = launch and launch.momentary and launch.pressed
        raw.switchLaunch = launch and not launch.momentary and launch.pressed
        raw.switchReturn = launch and not launch.momentary and launch.released
        raw.flightSelected = launch and not launch.momentary and launch.on
        local map = mapped.map
        raw.map = map and map.pressed
        raw.mapHeld = map and not map.momentary and map.on
        raw.mapClose = map and not map.momentary and map.released
        local missions, backpack = mapped.missions, mapped.backpack
        raw.missions = missions and missions.pressed
        raw.missionsHeld, raw.missionsClose = missions and missions.on, missions and missions.released
        raw.backpack = backpack and backpack.pressed
        raw.backpackHeld, raw.backpackClose = backpack and backpack.on, backpack and backpack.released
        raw.nav = nil
        if eventIs(event, EVT_VIRTUAL_NEXT) or eventIs(event, EVT_VIRTUAL_NEXT_REPT) then raw.nav = 1 end
        if eventIs(event, EVT_VIRTUAL_PREV) or eventIs(event, EVT_VIRTUAL_PREV_REPT) then raw.nav = -1 end
        raw.back = eventIs(event, EVT_VIRTUAL_EXIT) or eventIs(event, EVT_EXIT_BREAK)
        raw.system = eventIs(event, EVT_SYS_BREAK)
        raw.tapX, raw.tapY = nil, nil
        if touch and eventIs(event, EVT_TOUCH_TAP) then
            local x, y = (touch.x-offsetX)/scale, (touch.y-offsetY)/scale
            if x >= 0 and x < 480 and y >= 0 and y < 320 then raw.tapX, raw.tapY = x, y end
        end
        return raw
    end

    function p.controlReport()
        local mapped = switches.binding
        local launch = mapped.launch
        return EVT_VIRTUAL_ENTER and "ok" or "unavailable", mapped.action and mapped.action.name,
            mapped.momentary and mapped.momentary.name, launch and launch.name,
            launch and (launch.momentary and "momentary" or "maintained") or "action",
            mapped.map and mapped.map.name, puzzleSwitchesReady and "sa_sd_ends" or "right_stick_action", missingAxes,
            mapped.missions and mapped.missions.name, mapped.backpack and mapped.backpack.name
    end

    function p.controlBindings(state)
        local mapped = switches:bindings(state)
        local launch, map = mapped.launch, mapped.map
        local actionSwitch = mapped.action and mapped.action.name
        local actionAlias = mapped.momentary and mapped.momentary.name
        local launchSwitch = launch and launch.name
        local action = "OK" .. (actionAlias and ("/" .. actionAlias) or "")
            .. (actionSwitch and ("/" .. actionSwitch) or "")
        return {
            device = "radio", radioModel = radioId,
            radioBrand = radioBrands[radioId], radioMax = radioMax,
            action = action, actionSwitch = actionSwitch, actionAlias = actionAlias,
            hold = "Hold OK" .. (actionAlias and ("/" .. actionAlias) or ""),
            launchSwitch = launchSwitch, momentaryFlight = not launch or launch.momentary,
            launchFlight = launchSwitch and (launchSwitch .. (launch.momentary and "" or " DOWN")) or action,
            returnFlight = launchSwitch and (launchSwitch .. (launch.momentary and "" or " UP")) or action,
            map = map and map.name, momentaryMap = map and map.momentary,
            missions = mapped.missions and mapped.missions.name,
            backpack = mapped.backpack and mapped.backpack.name,
        }
    end

    function p.labels(labels, state)
        local binding = p.controlBindings(state)
        labels.action, labels.hold = binding.action, binding.hold
        labels.actionSwitch = binding.actionSwitch or binding.actionAlias or "OK"
        labels.launch, labels.map = binding.launchSwitch or binding.action, binding.map
        labels.launchFlight, labels.returnFlight = binding.launchFlight, binding.returnFlight
        labels.launchSwitch, labels.momentaryMap = binding.launchSwitch, binding.momentaryMap
        labels.missions, labels.backpack = binding.missions, binding.backpack
        labels.back, labels.maintainedMenus = "RTN", true
    end

    function p.nextSwitchMapping(index, other, third)
        return switches:nextMapping(index, other, third)
    end

    function p.safe()
        if not p.supported or not model or not model.getModule then return "unknown" end
        for i = 0, 1 do
            local ok, rf = pcall(model.getModule, i)
            if not ok or type(rf) ~= "table" or type(rf.Type) ~= "number" then return "unknown" end
            if rf.Type ~= 0 then return "on" end
        end
        return "off"
    end

    p.rfModelSuggestion = Models.scanner(dir, fstat, io)
    function p.rfTemplateAvailable()
        if not tx15 or not fstat then return false end
        local modeKnown, mode = pcall(getStickMode)
        if not modeKnown or mode ~= 2 then return false end
        local ok, entry = pcall(fstat, "/TEMPLATES/EdgeTX Games/EdgeTX Games.yml")
        return ok and type(entry) == "table" and type(entry.size) == "number" and entry.size > 0
            and type(entry.attrib) == "number" and (entry.attrib & 16) == 0
    end

    p.authenticatedSaves = true
    function p.saveEntropyContext()
        local clock = getDateTime and getDateTime() or {}
        return table.concat({ tostring(getTime()), clock.year or 0, clock.mon or 0, clock.day or 0,
            clock.hour or 0, clock.min or 0, clock.sec or 0, tostring(raw.x), tostring(raw.y),
            tostring(raw.z), tostring(raw.yaw) }, ":")
    end

    function p.read(name)
        local f = io.open(ROOT .. name, "r")
        if not f then return nil end
        local maxBytes = string.match(name, "%.sealed$") and 8273 or string.match(name, "%.sav$") and 6145 or 4097
        local result = io.read(f, maxBytes)
        io.close(f)
        return result
    end

    function p.write(name, payload)
        local f = io.open(ROOT .. name, "w")
        if not f then return false end
        io.write(f, payload)
        io.close(f)
        return true
    end

    function p.fill(x, y, w, h, rgb)
        local a, b = sx(math.max(0, x)), sy(math.max(0, y))
        local u, v = sx(math.min(480, x+w)), sy(math.min(320, y+h))
        if u <= a or v <= b then return end
        count = count+1
        lcd.drawFilledRectangle(a, b, u-a, v-b, color(rgb))
    end

    function p.shade(x, y, w, h, rgb, percent)
        local a, b = sx(math.max(0, x)), sy(math.max(0, y))
        local u, v = sx(math.min(480, x+w)), sy(math.min(320, y+h))
        if u <= a or v <= b then return end
        count = count+1
        lcd.drawFilledRectangle(a, b, u-a, v-b, color(rgb), 15-round(percent*0.15))
    end

    function p.line(x, y, u, v, rgb)
        if math.max(x, u) < 0 or math.max(y, v) < 0 or math.min(x, u) > 479 or math.min(y, v) > 319 then return end
        count = count+1
        lcd.drawLine(sx(x), sy(y), sx(u), sy(v), SOLID or 0, color(rgb))
    end

    function p.tri(x, y, u, v, a, b, rgb)
        if math.max(x, u, a) < 0 or math.max(y, v, b) < 0
            or math.min(x, u, a) > 479 or math.min(y, v, b) > 319 then return end
        count = count+1
        lcd.drawFilledTriangle(sx(x), sy(y), sx(u), sy(v), sx(a), sy(b), color(rgb))
    end

    function p.text(x, y, value, rgb, size)
        count = count+1
        local px, py, flags = sx(x), sy(y), color(rgb)
        local tail = lcd.sizeText and invertedExclamationTail(value)
        if tail then
            -- The firmware font has no inverted exclamation. Draw it without loading an atlas.
            local advance, height = lcd.sizeText("!", fonts[size])
            local stroke = math.max(1, height//9)
            local left = px+(advance-stroke)//2
            local top = py+height//4
            lcd.drawFilledRectangle(left, top, stroke, stroke, flags)
            lcd.drawFilledRectangle(left, top+2*stroke, stroke, math.max(1, height//2), flags)
            lcd.drawText(px+advance, py, tail, flags+fonts[size])
            count = count+2
            return
        end
        if not nativeText or not nativeText.draw(px, py, value, flags, size) then
            lcd.drawText(px, py, value, flags+fonts[size])
        end
    end

    function p.measure(value, size)
        local tail = lcd.sizeText and invertedExclamationTail(value)
        if tail then return (lcd.sizeText("!", fonts[size])+lcd.sizeText(tail, fonts[size]))/scale end
        local localized = nativeText and nativeText.measure(value, size)
        if localized then return localized end
        if lcd.sizeText then return lcd.sizeText(value, fonts[size])/scale end
        return #value*(size == "adTall" and 20 or size == "adDisplay" and 16
            or size == "heading" and 10 or size == "adBold" and 8 or size == "adTiny" and 5 or 7)
    end

    local function pacedWorld()
        return fastVehicleActive or age < recoveryUntil
    end

    local function worldDecodeReady(sign)
        if firmwareSafe or age < nextWorldMemoryProbe or worldReads >= 3 or lastCollection == age then return false end
        local paced = pacedWorld()
        if paced and age < nextWorldDecode then return false end
        if worldIdle then
            return not fastVehicleActive and idleDecodes < idleDecodeLimit and age >= nextIdleDecode
                and (idleProbe == age or age-idleProbe >= idleDecodeSpacing)
        end
        -- Signs follow terrain and many sprites in paint order. Give a visible,
        -- uncached sign the last walking read or an occasional paced flight read.
        return sign or age-signWaitingAt > 1 or age < nextSignTurn or (not paced and worldReads < 2)
    end

    local function collectionDue()
        return age-lastCollection >= (pacedWorld() and 10 or 2)
    end

    local function collectImages(force, world)
        if world and worldReads > 0 then return end
        if not force and not collectionDue() then return end
        if collectgarbage and pcall(collectgarbage, "collect") then
            discardedBytes, lastCollection = 0, age
            frameMemoryGuard = nil
            return true
        end
    end

    local function evictBitmap(key, image)
        bitmapCounts[image.category] = bitmapCounts[image.category]-1
        cachedBytes[image.category] = cachedBytes[image.category]-image.bytes
        discardedBytes = discardedBytes+image.bytes
        images[key] = nil
    end

    local function oldestImage(category, spareFrame)
        local key, oldest = nil, math.huge
        for name, entry in pairs(images) do
            local held = entry.category == "sprite" and 3 or 1
            if (not category or entry.category == category) and entry.age < oldest
                and (not spareFrame or entry.age < age-held and entry.category ~= "backdrop") then
                key, oldest = name, entry.age
            end
        end
        return key
    end

    local function cacheImage(name, entry, category)
        local bytes = (entry.rows or entry.height)*entry.width*2
        local limit = byteLimits[category]
        while limit and cachedBytes[category]+bytes > limit do
            local key = oldestImage(category)
            if not key then break end
            evictBitmap(key, images[key])
        end
        entry.category, entry.age, entry.bytes = category, age, bytes
        images[name] = entry
        bitmapCounts[category] = bitmapCounts[category]+1
        cachedBytes[category] = cachedBytes[category]+bytes
        return entry
    end

    local function releaseSceneBitmaps(keep)
        for key, image in pairs(images) do
            if key ~= keep then evictBitmap(key, image) end
        end
        return collectImages(true)
    end

    function p.prepareWorldHeap(now, idle, waking)
        if simulator or not getAvailableMemory or (not waking and now < nextWorldHeapProbe) then return end
        nextWorldHeapProbe = now+(idle and 2 or 0.125)
        local free = p.freeMemory()
        observeWorldMemory(free)
        if type(free) ~= "number" or free >= worldHeadroom then
            relievedFree = nil
            return
        end
        -- Fixed low budgets can last for an entire scene. Collect again only
        -- after headroom returns or drops materially below the last recovery.
        if relievedFree and free+16*1024 >= relievedFree then return end
        while free+discardedBytes < worldHeadroom do
            local key = oldestImage(nil, true)
            if not key and free < criticalWorldHeadroom then key = oldestImage() end
            if not key then break end
            evictBitmap(key, images[key])
        end
        local collected = collectImages(true)
        relievedFree = p.freeMemory() or free
        if collected then nextWorldDecode = math.max(nextWorldDecode, age+3) end
        return collected
    end

    local function recoverWorld()
        retries = {}
        recoveryUntil = age+12
        nextWorldDecode = math.max(nextWorldDecode, age+3)
        nextWorldMemoryProbe, signWaitingAt = 0, -2
        recoveryFirstRead = true
    end

    function p.beginRoomTransition()
        closePortraitArt()
        art, dialoguePreview, dialoguePreviewName, dialoguePreviewRetry = nil, nil, nil, nil
        purgedRoomArt = releaseSceneBitmaps()
        recoverWorld()
        if purgedRoomArt then lastCheckpointRelief = age end
    end

    local function refreshTerrainTier()
        local free = p.freeMemory()
        observeWorldMemory(free)
        -- Leave room for signs and people after filling a complete native view.
        local fullBudget = bitmapReserve + bitmapPixels.tile*6 + byteLimits.tile + 80*1024
        compactTiles = type(free) == "number" and free < fullBudget
        return free
    end

    function p.resumeWorld()
        local free = refreshTerrainTier()
        if type(free) == "number" then
            worldArt.resumeCount = (worldArt.resumeCount or 0)+1
            worldArt.firstResumeFree = worldArt.firstResumeFree or free
            worldArt.lastResumeFree = free
        end
        recoverWorld()
    end

    function p.setFastVehicleActive(active)
        if fastVehicleActive and not active then recoverWorld() end
        fastVehicleActive = active
    end

    function p.setWorldIdle(idle, settled)
        if idle and (not worldIdle or worldSettled and not settled) then
            nextIdleDecode, idleDecodes = age+idleDecodeSpacing, 0
            idleFailures = {}
        end
        worldIdle, worldSettled = idle, idle and settled
    end

    local function prepareCheckpointHeap()
        if lastCheckpointRelief == age then return end
        local free = p.freeMemory()
        if type(free) == "number" and free < bitmapReserve+64*1024 then
            lastCheckpointRelief = age
            releaseSceneBitmaps(art and art.asset)
            refreshTerrainTier()
            return true
        end
    end
    p.prepareParkedAutosave = prepareCheckpointHeap

    function p.beforeCheckpoint(fastVehicle)
        p.checkpointSerial = (p.checkpointSerial or 0)+1
        if fastVehicleActive and not fastVehicle then recoverWorld() end
        prepareCheckpointHeap()
    end

    function p.prepareRoom(room)
        if room == worldRoom then return end
        dialoguePreview, dialoguePreviewName = nil, nil
        local closedArt = art ~= nil
        closePortraitArt()
        worldRoom, art, retries, purgedRoomArt = room, nil, {}, nil
        signWaitingAt = -2
        if closedArt then releaseSceneBitmaps()
        else
            -- Doors change the tile grid. Small shared actors and inexpensive
            -- compact tiles are useful when walking back through the same door.
            for key, entry in pairs(images) do
                local retain = entry.category == "sprite" and entry.bytes <= 4*1024
                    or entry.category == "tile" and entry.scale == 4
                if not retain then evictBitmap(key, entry) end
            end
            if discardedBytes > 0 then collectImages(true) end
        end
        refreshTerrainTier()
        if closedArt then recoverWorld() end
    end

    local function reclaimForBitmap(pixels, category, free, world)
        if free == nil then free = p.freeMemory() end
        observeWorldMemory(free)
        local needed = bitmapReserve + pixels*6
        if type(free) ~= "number" or free >= needed then return free end
        if world and worldReads > 0 or not collectionDue() then return free end
        -- Reclaim stale textures together. Keep recently visible terrain and boards stable.
        for _ = 1, 6 do
            if free + discardedBytes >= needed then break end
            local key = category == "tile" and oldestImage("tile", true) or nil
            key = key or oldestImage(nil, true)
            if not key then break end
            evictBitmap(key, images[key])
        end
        if discardedBytes > 0 then
            collectImages()
            free = p.freeMemory()
        end
        return free
    end

    local function openBitmap(file, pixels, free, world, reserve)
        if firmwareSafe or not Bitmap or not Bitmap.open or not Bitmap.getSize then return end
        -- A frame that just reclaimed textures has already spent its budget on heap work.
        if world and lastCollection == age then
            worldArt.deferred = worldArt.deferred+1
            return nil, nil, nil, "collection"
        end
        -- The older color LCD loader can fault on allocation failure. Leave space for
        -- the four-byte decode buffer and the two-byte retained bitmap before entering it.
        if free == nil then free = p.freeMemory() end
        local needed = (reserve or bitmapReserve) + pixels*6
        if world then observeWorldMemory(free) end
        if type(free) == "number" and free < needed then
            if world then
                worldArt.guards = worldArt.guards+1
                frameMemoryGuard = free
                -- No bitmap can fit below the smallest decode budget. Refresh the heap
                -- estimate once after the cooldown instead of for each object.
                if free < minimumWorldDecode then nextWorldMemoryProbe = age+15 end
            end
            return nil, nil, nil, "memory guard"
        end
        if world then
            frameMemoryGuard, recoveryFirstRead = nil, false
            worldReads = worldReads+1
            worldArt.attempts = worldArt.attempts+1
            if pacedWorld() then nextWorldDecode = age+3 end
            if worldIdle then
                idleDecodes = idleDecodes+1
                nextIdleDecode = age+idleDecodeSpacing
            end
        end
        local ok, bmp = pcall(Bitmap.open, ROOT .. file)
        if not ok or not bmp then return end
        local measured, w, h = pcall(Bitmap.getSize, bmp)
        if not measured then return end
        if w and h and w > 0 and h > 0 then
            if world then worldArt.loaded = worldArt.loaded+1 end
            return bmp, w, h
        end
    end

    local function loadBitmap(name, preparing)
        if images[name] then return images[name] end
        -- Settled ambient repaints may use resident art without admitting a decode or reclaiming textures.
        if worldSettled and not preparing then return end
        if sceneImages[name] then return end
        if not preparing and retries[name] and age < retries[name] then return end
        local advert = string.sub(name, 1, 8) == "adbadge_"
        if advert and fastVehicleActive then return end
        local sign = advert or string.sub(name, 1, 2) == "s_" or string.sub(name, 1, 6) == "brand_"
        if not preparing and not worldDecodeReady(sign) then
            -- Terrain gets the first read after closing art or landing; signs
            -- can reserve subsequent turns once the recovery decoder runs.
            if sign and not advert and not recoveryFirstRead then signWaitingAt = age end
            worldArt.deferred = worldArt.deferred+1
            return
        end
        local tile = string.match(name, "^[bgjm]%d") or string.match(name, "^ac%d") or string.match(name, "^dj%d")
            or string.match(name, "^sl%d") or string.match(name, "^rx%d")
        local category = tile and "tile" or string.match(name, "^[pi]_") and "portrait"
            or advert and "advert"
            or (name == "cover" or name == "boot" or name == "logo" or name == "menu" or name == "faa_room"
                or name == "rooftop_menu" or name == "rf_warning"
                or string.sub(name, 1, 2) == "v_") and "backdrop" or "sprite"
        if category == "tile" and tileReads >= 2 or category == "advert" and adReads >= 2 then
            worldArt.deferred = worldArt.deferred+1
            return
        end
        local world = not preparing
        local parked = worldIdle and world
        local free
        if parked then
            if category == "portrait" or category == "backdrop" or (idleFailures[name] or 0) >= 2 then return end
            if idleProbe ~= age then
                idleProbe, idleFree = age, p.freeMemory()
                observeWorldMemory(idleFree)
                if type(idleFree) == "number" and idleFree < minimumWorldDecode+idleExtraReserve then
                    nextIdleDecode = age+idleDecodeSpacing*2
                end
            end
            free = idleFree
            if not simulator and (type(free) ~= "number" or free < minimumWorldDecode+idleExtraReserve) then return end
        end
        if advert then
            if not parked then free = p.freeMemory() end
            if type(free) == "number" and free < bitmapReserve+20*1024 then
                -- The live text is already visible. Leave this memory for scene art and moving actors.
                retries[name] = age+30
                return
            end
        end
        local paced = pacedWorld()
        if sign and not preparing then
            signWaitingAt = -2
            nextSignTurn = age+(paced and 6 or 3)
        end
        local compact = category == "tile" and (compactTiles or fastVehicleActive)
        if category == "tile" and not compact then
            if not parked then free = p.freeMemory() end
            if type(free) == "number" and free < bitmapReserve + bitmapPixels.tile*6 + 20*1024 then
                compact, compactTiles = true, true
            end
        end
        local pixels = compact and compactTilePixels or bitmapPixels[category]
        if category == "sprite" then
            pixels = spritePixels[string.match(name, "^[a-z]+") or ""] or pixels
        end
        if category == "portrait" and string.sub(name, 1, 2) == "i_" then pixels = 156*162 end
        if parked and type(free) == "number" and free < bitmapReserve+pixels*6+idleExtraReserve then return end
        -- A failed guard can defer other large requests this frame. Smaller
        -- art still gets a turn, with a fresh memory check before decoding.
        if not preparing and frameMemoryGuard and frameMemoryGuard < bitmapReserve + pixels*6 then
            worldArt.deferred = worldArt.deferred+1
            return
        end
        local screenArt = advert or category == "tile"
        while bitmapCounts[category] >= bitmapLimits[category]
            or category == "tile" and cachedBytes[category]+pixels*2 > byteLimits.tile do
            local key = oldestImage(category, screenArt or parked)
            if not key then
                worldArt.deferred = worldArt.deferred+1
                return
            end
            evictBitmap(key, images[key])
            if not parked then free = nil end
            if category == "backdrop" then collectImages(false, world) end
        end
        if not parked and discardedBytes >= 64*1024 and collectImages(false, world) then
            free = nil
        end
        local suffix = compact and "_sd.png" or ".png"
        if category == "tile" then tileReads = tileReads+1 end
        if category == "advert" then adReads = adReads+1 end
        if not parked then free = reclaimForBitmap(pixels, category, free, world) end
        local bmp, w, h, cause = openBitmap(name .. suffix, pixels, free, world)
        if category == "tile" and not compact and not bmp and cause ~= "collection" then
            if not preparing and (tileReads >= 2 or not worldDecodeReady()) then
                -- A decoder already ran in this frame. Use compact tiles on the next attempt.
                compactTiles = true
                return
            end
            compact = true
            tileReads = tileReads+1
            bmp, w, h, cause = openBitmap(name .. "_sd.png", compactTilePixels,
                reclaimForBitmap(compactTilePixels, category, nil, world), world)
        end
        if not bmp then
            if cause == "collection" then return end
            if parked and cause ~= "memory guard" then
                idleFailures[name] = (idleFailures[name] or 0)+1
                retries[name] = age+24
            elseif sign and cause ~= "memory guard" and not retries[name] then
                retries[name] = age+(paced and 12 or 5)
            elseif paced then
                retries[name] = age+(cause == "memory guard" and 24 or 75)
            else
                retries[name] = age+(cause == "memory guard" and 4 or retries[name] and 75 or 5)
            end
            return
        end
        retries[name] = nil
        return cacheImage(name, { bmp = bmp, width = w, height = h, scale = compact and 4 or nil }, category)
    end

    function p.primeBitmap(name)
        local entry = name and loadBitmap(name)
        if not entry then return false end
        entry.age = age
        return true
    end

    function p.hasBitmap(name) return images[name] ~= nil end

    local function drawBitmap(bmp, x, y, percent)
        count = count+1
        if percent == 100 then lcd.drawBitmap(bmp, x, y) else lcd.drawBitmap(bmp, x, y, percent) end
    end

    local arcadeBitmap, arcadeBitmapName, arcadeDecodeFrame, arcadeBackdrop
    local arcadeBitmapAttempts, arcadeBitmapRetry, arcadeBitmapZoom
    local arcadeBitmapReserve = 56*1024
    local arcadeAudioUntil = 0
    function p.arcadeAudioBusy()
        return getTime()/100 < arcadeAudioUntil
    end
    function p.loadArcade(file, size, prepared)
        if not prepared and not p.releaseArt() then releaseSceneBitmaps() end
        local free = p.freeMemory()
        if type(free) == "number" and free < 48*1024+size*2 then return end
        return loadScript(ROOT .. file, simulator and "tx" or "bt")
    end
    local function cachedArcadeBitmap(name, w, h, oneAttempt, compact)
        if (not arcadeBitmap or name ~= arcadeBitmapName) and p.arcadeAudioBusy() then return end
        if name ~= arcadeBitmapName then
            if arcadeDecodeFrame == age then return end
            arcadeBitmapName, arcadeBitmapAttempts, arcadeBitmapRetry = name, 0, age
            if arcadeBitmap then
                arcadeBitmap, arcadeBitmapZoom = nil, nil
                collectImages(true)
                arcadeDecodeFrame = age
                return
            end
        end
        if not arcadeBitmap and arcadeDecodeFrame ~= age and age >= arcadeBitmapRetry
            and arcadeBitmapAttempts < (oneAttempt and 1 or 2) then
            arcadeDecodeFrame, arcadeBitmapRetry = age, age+15
            arcadeBitmapAttempts = arcadeBitmapAttempts+1
            local free, zoom
            if compact then
                free = p.freeMemory()
                -- Fight headers keep their viewport size when the smaller image is used.
                if arcadeBitmapAttempts > 1 or type(free) == "number" and free < arcadeBitmapReserve+w*h*6 then
                    name, w, h, zoom = table.unpack(compact)
                end
            end
            local bmp, width, height = openBitmap(name .. ".bmp", w*h, free, false, arcadeBitmapReserve)
            if width == w and height == h then arcadeBitmap, arcadeBitmapZoom = bmp, zoom end
        end
        return arcadeBitmap, arcadeBitmapZoom
    end
    function p.prepareArcadeBitmap(name, w, h)
        return cachedArcadeBitmap(name, w, h, true) ~= nil
    end
    function p.arcadeBitmap(name, x, y, w, h, zoom, compact)
        local bmp, compactZoom = cachedArcadeBitmap(name, w, h, zoom ~= nil, compact)
        if not bmp then return false end
        drawBitmap(bmp, sx(x), sy(y), round(scale*(compactZoom or zoom or 100)))
        return true
    end
    function p.releaseArcadeMedia(releaseWorld)
        arcadeBitmap, arcadeBitmapName, arcadeDecodeFrame = nil, nil, nil
        arcadeBitmapAttempts, arcadeBitmapRetry, arcadeBitmapZoom = nil, nil, nil
        arcadeBackdrop = nil
        if releaseWorld then
            if not p.releaseArt() then releaseSceneBitmaps() end
        else
            collectImages(true)
        end
    end
    p.stopArcadeAudio = flushAudio

    local function sceneBand(name, scene, top, reserve)
        local height = math.min(18, scene.height-top)
        local file = name .. "_band_" .. top .. ".bmp"
        local bmp, w, h, cause = openBitmap(file, scene.width*height, nil, false, reserve)
        if not bmp or w ~= scene.width or h ~= height then return nil, file, cause end
        return bmp, height
    end

    local function drawBand(bmp, top, height, x, y, percent)
        local bottom = floor((top+height)*percent/100)
        drawBitmap(bmp, x, y+bottom-floor(height*percent/100), percent)
    end

    local function validBackdropBand(file, width, height)
        local handle = io.open(ROOT .. file, "r")
        if not handle then return false end
        local header = io.read(handle, 34)
        local valid = type(header) == "string" and #header == 34 and string.sub(header, 1, 2) == "BM"
        if valid then
            local length = string.unpack("<I4", header, 3)
            local offset, dib, w, h, planes, depth, compression = string.unpack("<I4I4i4i4I2I2I4", header, 11)
            valid = offset >= 54 and dib == 40 and w == width and h == height and planes == 1
                and depth == 24 and compression == 0 and length == offset+width*height*3
            if valid and io.seek then
                local last = io.seek(handle, length-1) == 0 and io.read(handle, 1)
                valid = type(last) == "string" and #last == 1
            end
        end
        io.close(handle)
        return valid
    end

    local fullBackdropReserve = 64*1024
    local fullBackdropBytes = fullBackdropReserve+480*18*6
    local compactBackdropBytes = streamedBitmapReserve+240*18*6

    function p.arcadeBackdrop(name)
        if firmwareSafe then return false end
        local scene = arcadeBackdrop
        if p.arcadeAudioBusy() and (not scene or scene.name ~= name or age > scene.age+1
            or scene.collect or not scene.failed and scene.top < (scene.compact and 160 or 320)) then
            return true, false
        end
        -- A frame drawn without this backdrop may have replaced the retained pixels.
        if not scene or scene.name ~= name or age > scene.age+1 then
            p.releaseArcadeMedia(not scene)
            local free = p.freeMemory()
            scene = { name = name, top = 0, age = age,
                compact = type(free) == "number" and free < fullBackdropBytes }
            arcadeBackdrop = scene
            p.fill(0, 0, 480, 320, 0x111321)
            return true, false
        end
        local compact = scene.compact
        local width, height, zoom = compact and 240 or 480, compact and 160 or 320, compact and 2 or 1
        if scene.age == age then
            if scene.failed and not scene.collect then return false end
            return true, scene.top >= height and not scene.collect
        end
        scene.age = age
        if scene.collect then
            -- Keep collection off the decode callback; keep the painted pixels.
            collectImages(true)
            scene.collect = nil
            return true, not scene.failed and scene.top >= height
        end
        if scene.failed then return false end
        if scene.top >= height then return true, true end
        local reserve = compact and streamedBitmapReserve or fullBackdropReserve
        local top = scene.top
        local rows = math.min(18, height-top)
        local free = p.freeMemory()
        if type(free) ~= "number" or free >= reserve+width*rows*6 then
            local file = string.format("%s%s_%03d.bmp", name, compact and "_sd" or "", top)
            if validBackdropBand(file, width, rows) then
                local bmp, w, h = openBitmap(file, width*rows, free, false, reserve)
                scene.collect = true
                if bmp and w == width and h == rows then
                    drawBand(bmp, top, rows, sx(0), sy(0), round(100*scale*zoom))
                    scene.top, scene.retry = top+16, nil
                    return true, false
                end
            end
            if not scene.retry then
                scene.retry = true
                return true, false
            end
        end
        if not compact and (type(free) ~= "number" or free >= compactBackdropBytes) then
            scene.compact, scene.top, scene.retry = true, 0, nil
            p.fill(0, 0, 480, 320, 0x111321)
            return true, false
        end
        scene.failed = true
        if scene.collect then return true, false end
        return false
    end

    local function paintSceneFrame(drawFrame, subject)
        if drawFrame then drawFrame(p, subject)
        else p.fill(0, 0, 480, 320, 0x0d1420) end
    end

    local function paintSceneBand(name, scene, x, y, drawFrame, subject)
        if art.painting ~= name then art.painting, art.nextBand = name, 0 end
        local top = art.nextBand
        local bmp, height, cause = sceneBand(name, scene, top, streamedBitmapReserve)
        if not bmp then return nil, height, cause end
        if top == 0 then paintSceneFrame(drawFrame, subject) end
        drawBand(bmp, top, height, sx(x), sy(y), round(100*scale*scene.scale))
        -- The LCD keeps the pixels. Collect the strip before admitting the next decoder.
        bmp = nil
        collectImages(true)
        art.nextBand = top+16
        if art.nextBand < scene.height then return end
        art.drawn, art.streamed = true, true
        return scene
    end

    local function prepareBitmap(name)
        if images[name] then return images[name] end
        local scene = sceneImages[name]
        if not scene then
            local entry = loadBitmap(name, true)
            return entry, not entry and name .. ".png" or nil
        end

        local bands = art.bands or {}
        art.bands = bands
        local index = #bands+1
        if index == 1 then
            local free = p.freeMemory()
            if type(free) == "number" and free < bitmapReserve+scene.peak then
                return nil, name .. "_band_0.bmp", "memory guard"
            end
        end
        -- The build validates the 16-row stride and two overlapping rows.
        local top = (index-1)*16
        local bmp, height, cause = sceneBand(name, scene, top)
        if not bmp then
            art.bands = nil
            return nil, height, cause
        end
        bands[index] = { bmp = bmp, top = top, height = height }
        if index*16 < scene.height then return end

        local category = string.sub(name, 1, 2) == "i_" and "portrait" or "backdrop"
        local rows = 0
        for _, band in ipairs(bands) do rows = rows+band.height end
        art.bands = nil
        return cacheImage(name, { bands = bands, width = scene.width, height = scene.height,
            rows = rows, scale = scene.scale }, category)
    end

    function p.artReport()
        if not artEvents then
            artEvents = {}
            local stored = p.read(artLog) or ""
            local current = string.sub(stored, 1, #artHeader) == artHeader
            for line in string.gmatch(stored, "[^\r\n]+") do
                if current then
                    if line ~= "GTD ART 1" and #line <= 180 then artEvents[#artEvents+1] = line end
                else
                    local asset, stage = string.match(line, "^([%w_]+)%.bmp  (%w+)")
                    if sceneImages[asset] and (stage == "Preparing" or stage == "Decoded") then
                        artEvents[#artEvents+1] = asset .. ".bmp  " .. stage .. " / previous session"
                    end
                end
                if #artEvents == 12 then break end
            end
        end
        return artEvents
    end

    local function reportArt(outcome)
        local events = p.artReport()
        local prefix = art.primary .. "."
        for i, line in ipairs(events) do
            if string.sub(line, 1, #prefix) == prefix then table.remove(events, i); break end
        end
        local extension = (firmwareSafe or art.preview or art.previewPending or art.exactPortrait) and "gtr"
            or sceneImages[art.primary] and "bmp" or "png"
        table.insert(events, 1, prefix .. extension .. "  " .. outcome .. (art.firstFailure and " / " .. art.firstFailure or ""))
        events[13] = nil
        pcall(p.write, artLog, artHeader .. table.concat(events, "\n") .. "\n")
    end

    local function interruptedArt(name)
        if not interrupted then
            interrupted = {}
            for _, line in ipairs(p.artReport()) do
                local asset, status = string.match(line, "^([%w_]+)%.bmp  (%w+)")
                if asset and (status == "Preparing" or status == "Decoded") then interrupted[asset] = status end
            end
        end
        local stage = interrupted[name]
        interrupted[name] = nil
        return stage
    end

    local function preparePreview(streamed)
        local preview, reason = Preview.read(ROOT, art.primary)
        if not preview then
            art.firstFailure = art.firstFailure or reason
            if not art.previewRetried then
                art.previewRetried = true
                art.attempts = art.attempts+1
                return false
            end
            art.asset, art.done = false, true
            lastArtIssue = reason
            reportArt("Illustration unavailable")
            art.previewPending = false
            return true, false
        end
        art.previewPending, art.done = false, not streamed
        art.preview, art.asset = preview, art.primary
        art.details = string.format("%dx%d illustration, %d blocks", preview.width, preview.height, preview.count)
        -- Keep validating the asset and painting its first frame in separate callbacks.
        return false
    end

    local function paintScenePreview(x, y, drawFrame, subject)
        local preview, scene = art.preview, sceneImages[art.primary]
        if not art.previewCursor then paintSceneFrame(drawFrame, subject) end
        local drawn, nextCursor = Preview.draw(preview, sx(x), sy(y),
            sx(x+scene.width*scene.scale)-sx(x), sy(y+scene.height*scene.scale)-sy(y),
            offsetX, offsetY, offsetX+viewWidth, offsetY+viewHeight, art.previewCursor, previewPaintLimit)
        count = count+drawn
        art.previewCursor = nextCursor
        if nextCursor then return false, nil, true end
        art.drawn, art.streamed, art.done = true, true, true
        return true, art.asset, true
    end

    local function paintExactPortrait(scene, x, y, drawFrame, subject)
        art.exactPortrait = true
        if not art.portraitStream then
            local free = p.freeMemory()
            local stream, reason
            if type(free) ~= "number" or free >= 12*1024 then
                stream, reason = PortraitPixels.open(ROOT, art.primary, scene.width, scene.height)
            end
            if not stream then
                art.asset, art.done = false, true
                lastArtIssue = reason or "memory_guard"
                reportArt("Illustration unavailable")
                return true, false
            end
            art.portraitStream = stream
            return false, nil, true
        end
        if not art.portraitPainting then
            paintSceneFrame(drawFrame, subject)
            art.portraitPainting = true
        end
        local px, py = sx(x), sy(y)
        local drawn, done = PortraitPixels.paint(art.portraitStream, px, py,
            sx(x+scene.width)-px, sy(y+scene.height)-py,
            offsetX, offsetY, offsetX+viewWidth, offsetY+viewHeight, 192)
        count = count+(drawn or 0)
        if drawn and not done then return false, nil, true end
        closePortraitArt()
        art.portraitStream = nil
        if not drawn then
            art.asset, art.done = false, true
            lastArtIssue = "decode_failed"
            reportArt("Illustration unavailable")
            return true, false
        end
        art.drawn, art.streamed, art.done, art.asset = true, true, true, art.primary
        art.details = string.format("%dx%d portrait pixels", scene.width, scene.height)
        return true, art.asset, true
    end

    function p.releaseArt()
        if not art then return false end
        closePortraitArt()
        art = nil
        releaseSceneBitmaps()
        return true
    end

    function p.prepareArt(primary, fallback, x, y, drawFrame, subject)
        if not primary then
            if p.releaseArt() and worldRoom then p.resumeWorld() end
            return true
        end
        local portraitScene = drawFrame and string.sub(primary, 1, 2) == "i_" and sceneImages[primary]
        -- A new surface can use the same image with different controls painted over it.
        if not art or art.primary ~= primary or art.subject ~= subject then
            local needsRelease = not purgedRoomArt or art or next(images) or discardedBytes > 0
            closePortraitArt()
            art = nil
            purgedRoomArt = nil
            if needsRelease then releaseSceneBitmaps() end
            local interrupted = not firmwareSafe and fallback and interruptedArt(primary)
            art = { primary = primary, subject = subject, attempts = interrupted and 4 or 1,
                previewPending = firmwareSafe and not portraitScene }
            if interrupted then art.firstFailure = "previous session ended during " .. interrupted end
            if not firmwareSafe then reportArt("Preparing / " .. p.freeHeap()) end
        end
        if art.done then return true, art.asset, art.streamed end
        if portraitScene and (firmwareSafe or art.attempts >= 4) then
            return paintExactPortrait(portraitScene, x or 24, y or 44, drawFrame, subject)
        end
        if art.previewPending then
            if not sceneImages[primary] then art = nil; return true, false end
            return preparePreview(x ~= nil)
        end
        if art.preview and x then return paintScenePreview(x, y, drawFrame, subject) end
        local candidate = art.attempts <= 3 and primary or fallback
        local entry, failed, cause
        local scene = x and sceneImages[candidate]
        if scene then
            -- Static cards can take longer. One strip keeps storage and decode work bounded.
            entry, failed, cause = paintSceneBand(candidate, scene, x, y, drawFrame, subject)
        else entry, failed, cause = prepareBitmap(candidate) end
        if entry then
            art.done, art.asset = true, candidate
            local size = string.format("%dx%d", entry.width, entry.height)
            local bands = art.streamed and (entry.height+15)//16 or entry.bands and #entry.bands
            art.details = size .. (bands and " in " .. bands .. " bands" or "")
            -- A completed stream is already painted. presentArt records that frame directly.
            if not art.streamed then reportArt("Decoded " .. art.details .. " / awaiting first draw") end
            return true, candidate, art.streamed
        end
        local painting = art.nextBand and art.nextBand > 0
        if not failed then return false, nil, painting end
        if not art.firstFailure then
            local file = io.open(ROOT .. failed, "r")
            if file then io.close(file) end
            lastArtIssue = cause == "memory guard" and "memory_guard" or file and "decode_failed" or "file_missing"
            art.firstFailure = (cause and cause .. ": " or file and "first decode failed: " or "first SD open failed: ")
                .. failed .. ", " .. p.freeHeap()
            reportArt("Retrying")
        end
        if portraitScene and (cause == "memory guard" or art.attempts >= 3) then
            art.attempts = 4
        elseif cause == "memory guard" and fallback and candidate == primary then
            art.attempts = 4
        elseif cause == "memory guard" or art.attempts >= (fallback and 5 or 3) then
            art.bands = nil
            collectImages(true)
            local free = p.freeMemory()
            if sceneImages[primary] and (not free or free >= 48*1024) then
                art.previewPending = true
                return false
            end
            art.done, art.asset = true, false
            reportArt("Unavailable after " .. art.attempts .. " tries")
            return true, false
        else
            art.attempts = art.attempts+1
        end
        art.bands = nil
        collectImages(true)
        return false, nil, painting
    end

    local function cachedSpritePose(name, sameFacingOnly)
        if bitmapCounts.sprite == 0 then return end
        local base, facing, pose = string.match(name, "^(ped%d+_)([nesw])([01])$")
        if base then
            local alternate = images[base .. facing .. (pose == "0" and "1" or "0")]
            if alternate or sameFacingOnly then return alternate end
            for _, direction in ipairs(directions) do
                local entry = images[base .. direction .. "0"] or images[base .. direction .. "1"]
                if entry then return entry end
            end
        elseif not sameFacingOnly and string.match(name, "^bike_[nesw]$") then
            for _, direction in ipairs(directions) do
                local entry = images["bike_" .. direction]
                if entry then return entry end
            end
        end
    end

    local function drawPreview(preview, x, y, w, h)
        local drawn = Preview.draw(preview, sx(x), sy(y), sx(x+w)-sx(x), sy(y+h)-sy(y),
            offsetX, offsetY, offsetX+viewWidth, offsetY+viewHeight)
        count = count+drawn
        return drawn > 0
    end

    local function drawDialoguePreview(name, x, y, zoom)
        local prefix = string.sub(name, 1, -2)
        if prefix ~= dialoguePreviewName or not dialoguePreview and age >= dialoguePreviewRetry then
            dialoguePreviewName, dialoguePreviewRetry = prefix, age+15
            local free = p.freeMemory()
            dialoguePreview = (not free or free >= 24*1024) and Preview.read(ROOT, prefix .. "0", 140) or nil
        end
        if not dialoguePreview then return false end
        local w, h = dialoguePreview.width*zoom/100, dialoguePreview.height*zoom/100
        return drawPreview(dialoguePreview, x, y, w, h)
    end

    function p.releaseDialogueImages()
        dialoguePreview, dialoguePreviewName, dialoguePreviewRetry = nil, nil, nil
        local free = p.freeMemory()
        -- Use the same headroom as a checkpoint to keep the room warm between chats.
        if type(free) ~= "number" or free < bitmapReserve+64*1024 then releaseSceneBitmaps() end
    end

    function p.drawRetainedPortrait(frame, name, x, y)
        local px, py = sx(x), sy(y)
        if not frame.portraitStarted then
            frame.portraitStarted = true
            if not name then return true end
            local free = p.freeMemory()
            if type(free) == "number" and free < 12*1024 then return true end
            if not firmwareSafe and (not free or free >= bitmapReserve+bitmapPixels.portrait*6) then
                local bmp, w, h = openBitmap(name .. ".png", bitmapPixels.portrait, free)
                if w == 64 and h == 66 then drawBitmap(bmp, px, py, round(87*scale)) end
                if bmp then
                    bmp = nil
                    collectImages(true)
                    if w == 64 and h == 66 then return true end
                end
            end
            frame.portraitStream = PortraitPixels.open(ROOT, name)
            return not frame.portraitStream
        end
        local stream = frame.portraitStream
        local drawn, done = PortraitPixels.paint(stream, px, py, sx(x+56)-px, sy(y+57)-py,
            offsetX, offsetY, offsetX+viewWidth, offsetY+viewHeight)
        count = count+(drawn or 0)
        if done or not drawn then
            PortraitPixels.close(stream)
            frame.portraitStream = nil
            if not drawn then p.fill(x, y, 56, 57, 0x182533) end
            return true
        end
        return false
    end

    function p.closeRetainedPortrait(frame)
        if frame.portraitStream then PortraitPixels.close(frame.portraitStream) end
        frame.portraitStream, frame.portraitStarted, frame.portraitDone = nil, nil, nil
    end

    function p.bitmap(name, x, y, zoom, cachedOnly)
        if art and art.preview and art.asset == name then
            local scene = sceneImages[name]
            local w, h = scene.width*scene.scale*zoom/100, scene.height*scene.scale*zoom/100
            art.drawn = drawPreview(art.preview, x, y, w, h)
            return art.drawn
        end
        local dialoguePortrait = string.sub(name, 1, 2) == "p_"
        if firmwareSafe and dialoguePortrait then return drawDialoguePreview(name, x, y, zoom) end
        local entry = images[name]
        if not entry and not cachedOnly then
            if worldIdle then entry = cachedSpritePose(name)
            elseif compactTiles then entry = cachedSpritePose(name, true) end
            entry = entry or loadBitmap(name) or cachedSpritePose(name)
        end
        if not entry then
            if cachedOnly or worldRoom and not art then worldArt.misses = worldArt.misses+1 end
            if dialoguePortrait and not cachedOnly and not worldIdle then return drawDialoguePreview(name, x, y, zoom) end
            return false
        end
        entry.age = age
        local percent = round(zoom*scale*(entry.scale or (entry.category == "tile" and 2 or 1)))
        local px, py = sx(x), sy(y)
        if entry.bands then
            for _, band in ipairs(entry.bands) do
                drawBand(band.bmp, band.top, band.height, px, py, percent)
            end
        else
            drawBitmap(entry.bmp, px, py, percent)
        end
        if art and art.asset == name then art.drawn = true end
        return true
    end

    function p.presentArt()
        if not art or not art.drawn or art.presented then return end
        art.presented = true
        local outcome = "Rendered "
        if art.asset ~= art.primary then outcome = "Fallback " .. art.asset .. " rendered on try " .. art.attempts .. " / "
        elseif art.firstFailure then outcome = "Recovered on try " .. art.attempts .. " and rendered " end
        reportArt(outcome .. art.details .. " / " .. p.version())
    end

    function p.previewActive() return art and (art.preview or art.previewPending) end

    function p.beginFrame()
        age, count, worldReads, tileReads, adReads = age+1, 0, 0, 0, 0
        frameMemoryGuard = nil
        if age%15 == 0 and lcd.resetBacklightTimeout then lcd.resetBacklightTimeout() end
    end
    p.keepBacklight = lcd.resetBacklightTimeout
    function p.endFrame()
        local blank = color(0x080e15)
        if width > viewWidth then
            lcd.drawFilledRectangle(0, 0, offsetX, height, blank)
            local edge = offsetX+viewWidth
            lcd.drawFilledRectangle(edge, 0, width-edge, height, blank)
        elseif height > viewHeight then
            lcd.drawFilledRectangle(0, 0, width, offsetY, blank)
            local edge = offsetY+viewHeight
            lcd.drawFilledRectangle(0, edge, width, height-edge, blank)
        end
    end
    function p.drawCount() return count end
    p.timeTicks = getTime
    function p.now() return getTime()/100 end
    p.clockDate = getDateTime
    function p.heap()
        if not collectgarbage then return 0 end
        local ok, kb = pcall(collectgarbage, "count")
        return ok and type(kb) == "number" and floor(kb) or 0
    end
    function p.usagePercent() return getUsage and getUsage() end
    function p.usage()
        local used = p.usagePercent()
        return type(used) == "number" and tostring(used) .. "%" or "--"
    end
    function p.freeHeap()
        local bytes = p.freeMemory()
        return type(bytes) == "number" and (floor(bytes/1024) .. " KB free") or "-- free"
    end
    function p.version()
        local number = type(firmware) == "string" and string.match(firmware, "^(%d%d?%.%d%d?%.%d%d?)$")
        return (tx15 and "TX-15" or "EdgeTX") .. (number and " " .. number or "")
    end
    function p.artIssue() return lastArtIssue end
    function p.audioAvailable(effect)
        if not playFile then return false end
        local file = io.open(ROOT .. effect .. ".wav", "r")
        if not file then return false end
        local header = io.read(file, 46)
        io.close(file)
        return type(header) == "string" and #header == 46 and string.sub(header, 1, 4) == "RIFF"
            and string.sub(header, 9, 16) == "WAVEfmt " and string.sub(header, 37, 40) == "data"
    end
    function p.play(effect, seconds)
        if not playFile then return end
        playFile(ROOT .. effect .. ".wav")
        -- The firmware keeps playing an active WAV after flushAudio.
        if seconds then arcadeAudioUntil = getTime()/100+seconds+0.10 end
    end
    local haptics = { impact = 115, faaSiren = 120, faaCustody = 145, publish = 100,
        lap = 76, land = 47, rcIgnition = 85, rcProp = 85, rcSlip = 60, rcStall = 105,
        rcRollout = 75, shopBump = 105, storeRadio = 80, benchFault = 85, benchClear = 95,
        lastLap = 70, finishFlag = 110, podium = 135 }
    function p.haptic(effect)
        if playHaptic then playHaptic(haptics[effect] or 65, 0) end
    end
    p.exit = noop
    p.sourceCount = (ail and 1 or 0)+(ele and 1 or 0)+(thr and 1 or 0)+(rud and 1 or 0)
    return p
end

return Native
