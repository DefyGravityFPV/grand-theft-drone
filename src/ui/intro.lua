local cfg = require("config")
local HUD = require("ui.hud")
local c = cfg.colors
local Intro = {}
local propShades = { 0x775195, 0x9365ad, 0xaf7cc5, 0xce99dc, 0xe7b9ee }
Intro.openingScenes = {
    { asset = "opening_city", accent = 0xf69c6e, title = "Welcome to LiPo City", caption = "Find a spot. Make a name." },
    { asset = "opening_street", accent = 0xfd84bd, title = "Every block has a line." },
    { asset = "opening_pilots", accent = 0x80dfd6, title = "Find your crew.", caption = "A good clip gets around." },
    { asset = "opening_drones", accent = 0xfab679 },
}

function Intro.portraitAssets(character)
    return "i_" .. character.portrait, "p_" .. character.portrait .. "0"
end

function Intro.vehicleAssets(vehicle)
    return "v_" .. vehicle.id, "v_" .. vehicle.id .. "_sd"
end

function Intro.loading(p)
    local x, y = 36, 159
    local phase = (p.now()*1.5%1)*2*math.pi/3
    p.fill(0, 0, 480, 320, 0x181b2e)
    for blade = 0, 2 do
        local angle = phase+blade*2*math.pi/3
        local dx, dy = math.cos(angle), math.sin(angle)
        -- Keep the light in the upper left as the prop rotates through it.
        local shade = propShades[3-math.floor((dx+dy)*1.6+0.5)]
        local tipX, tipY = x+12*dx-dy, y+12*dy+dx
        p.tri(x, y, x+5*dx+3*dy, y+5*dy-3*dx, tipX, tipY, shade)
        p.tri(x, y, tipX, tipY, x+9*dx-3*dy, y+9*dy+3*dx, shade)
    end
    p.fill(x-2, y-2, 4, 4, propShades[3])
    p.fill(x-2, y-2, 2, 2, propShades[5])
    HUD.wrap(p, 60, 152, p.tr("Loading artwork..."), 395, 17, c.paper, "normal", 2)
end

function Intro.opening(p, index, controls, artwork, loading)
    local scene = Intro.openingScenes[index]
    if loading then
        Intro.loading(p)
    else
        p.fill(0, 0, 480, 320, 0x161827)
        local painted = artwork ~= false and p.bitmap(artwork or scene.asset, 0, 0, 100)
        if not painted then
            p.tri(0, 242, 381, 0, 480, 320, 0x352542)
            p.fill(0, 184, 480, 2, scene.accent)
            for i = 0, 13 do
                local height = 18+(i*17+index*11)%49
                p.fill(i*36, 184-height, 30, height, 0x222134)
                p.fill(i*36+3, 188-height, 4, 2, scene.accent)
            end
            p.fill(0, 186, 480, 5, 0x10131f)
            for i = 1, 5 do p.fill(0, 192+2*i*i, 480, 1, 0x65435e) end
        end
        local title = scene.title and p.tr(scene.title) or not painted and "Grand Theft Drone"
        local caption = scene.caption and p.tr(scene.caption) or not scene.title and p.tr("Presented by Variable Gravity")
        local size = title and p.measure(title, "heading") <= 438 and "heading" or "normal"
        local width = math.max(title and p.measure(title, size) or 0, caption and p.measure(caption, "small") or 0)
        local top = title and (caption and 248 or 270) or 278
        p.shade(0, top, width+38, 320-top, 0x151421, 88)
        p.fill(0, top, 3, 320-top, scene.accent)
        if title then p.text(19, top+7, title, 0xffe8d7, size) end
        if caption then p.text(20, 286, caption, 0xa0f2e5, "small") end
    end
    local skip = controls.action .. " - " .. p.tr("Skip opening")
    local width = p.measure(skip, "tiny")
    p.shade(467-width-12, 10, width+16, 18, 0x151421, 88)
    p.text(467-width-4, 12, skip, c.paper, "tiny")
end

function Intro.portraitFrame(p, character)
    local accent = character.color
    p.fill(0, 0, 480, 320, 0x131b2a)
    p.tri(0, 0, 294, 0, 170, 320, 0x24283a)
    p.tri(0, 0, 217, 0, 128, 320, 0x332f40)
    p.tri(0, 139, 176, 24, 179, 235, 0x3e394a)
    p.fill(0, 0, 480, 6, accent)
    p.fill(20, 40, 161, 170, accent)
    p.fill(24, 44, 156, 162, c.black)
end

function Intro.render(p, character, controls, artwork, streamed)
    local t, accent = p.tr, character.color
    if not streamed then
        Intro.portraitFrame(p, character)
        local primary, fallback = Intro.portraitAssets(character)
        local drawn = artwork == fallback and p.bitmap(fallback, 24, 44, 240)
            or (artwork ~= false and artwork ~= fallback and p.bitmap(primary, 24, 44, 100))
        if not drawn and artwork == nil then drawn = p.bitmap(fallback, 24, 44, 240) end
        if not drawn and not p.native then
            p.tri(24, 44, 180, 44, 24, 189, 0x252f43)
            p.tri(43, 206, 160, 206, 109, 153, 0x454258)
            p.fill(79, 94, 48, 63, 0x35354b)
            p.fill(72, 98, 61, 20, 0x20273b)
            p.fill(76, 103, 23, 4, accent)
            p.fill(106, 103, 23, 4, accent)
        end
    end
    p.fill(19, 216, 162, 4, accent)

    p.text(208, 47, t(character.introLabel or "NEW CONTACT"), accent, "small")
    local name = character.goal and t("PILOT") or character.preserveCase and character.name or string.upper(character.name)
    local count = HUD.lineCount(p, name, 248, "heading")
    local nameSize, nameStep = count <= 2 and "heading" or "normal", count <= 2 and 25 or 17
    count = HUD.wrap(p, 208, 69, name, 248, nameStep, c.paper, nameSize,
        HUD.lineCount(p, name, 248, nameSize))
    local y = 76+count*nameStep
    local line = t(character.tagline)
    local tagline = HUD.wrap(p, 208, y, line, 248, 14, accent, "small", HUD.lineCount(p, line, 248, "small"))
    local quote = '"' .. t(character.quote) .. '"'
    local quoteTop = y+tagline*14+16
    local quoteSize, quoteStep = "normal", 17
    local goal = character.goal and t(character.goal)
    local goalRows = goal and HUD.lineCount(p, goal, 240, "small") or 0
    local goalTop = 251-goalRows*14
    local quoteBottom = goal and goalTop-18 or 263
    if quoteTop+HUD.lineCount(p, quote, 248, quoteSize)*quoteStep > quoteBottom then quoteSize, quoteStep = "small", 13 end
    p.fill(208, quoteTop-7, 29, 2, accent)
    HUD.wrap(p, 208, quoteTop, quote, 248, quoteStep, c.paper, quoteSize, HUD.lineCount(p, quote, 248, quoteSize))
    if goal then
        p.fill(203, goalTop-19, 259, 29+goalRows*14, 0x1e2b3a)
        p.fill(203, goalTop-19, 2, 29+goalRows*14, accent)
        p.text(214, goalTop-14, t("FIRST OBJECTIVE"), accent, "tiny")
        HUD.wrap(p, 214, goalTop+2, goal, 240, 14, c.paper, "small", goalRows)
    end

    p.fill(0, 269, 480, 51, c.black)
    p.fill(0, 269, 480, 1, 0x41475a)
    if goal then
        local movement = controls.device == "gamepad" and "Either stick - Move"
            or controls.device == "keyboard" and "WASD - Move" or "Right stick - Move"
        HUD.wrap(p, 22, 218, t(movement), 162, 11, c.paper, "tiny", 2)
        HUD.wrap(p, 22, 242, HUD.actionPrompt(controls.hold, t("Pause")), 162, 11, c.paper, "tiny", 2)
        local tap = string.format(t("Tap %s"), controls.action)
        HUD.wrap(p, 24, 289, HUD.actionPrompt(tap, t("Continue")), 181, 13, accent, "small", 2)
        HUD.wrap(p, 210, 289, t("Follow the blue route."), 246, 12, c.muted, "tiny", 2)
    else
        p.fill(26, 286, 24+p.measure(controls.action, "normal"), 24, accent)
        p.text(38, 290, controls.action, c.black, "normal")
        p.text(60+p.measure(controls.action, "normal"), 290, t("Continue"), c.paper, "normal")
    end
end

local function bikeFallback(p, accent)
    local dark = 0x182434
    p.fill(19, 42, 236, 210, dark)
    p.tri(19, 42, 255, 42, 19, 202, 0x2b3049)
    p.fill(35, 219, 205, 2, 0x365163)
    for _, x in ipairs({ 67, 201 }) do
        p.fill(x-20, 169, 40, 51, 0x0d1923)
        p.fill(x-26, 176, 52, 37, 0x0d1923)
        p.fill(x-16, 176, 32, 37, 0x526675)
        p.fill(x-20, 182, 40, 25, 0x526675)
        p.fill(x-11, 181, 22, 27, dark)
        p.fill(x-15, 186, 30, 17, dark)
    end
    p.tri(64, 195, 109, 153, 137, 198, accent)
    p.tri(77, 191, 107, 164, 129, 191, dark)
    p.tri(107, 153, 178, 155, 138, 199, accent)
    p.tri(118, 160, 164, 162, 139, 187, dark)
    p.tri(173, 138, 207, 198, 198, 198, accent)
    p.fill(91, 145, 33, 6, 0x9db7c7)
    p.fill(167, 131, 24, 5, 0x9db7c7)
    p.fill(41, 136, 45, 24, 0x5d7e76)
    p.fill(41, 136, 45, 3, 0xa4d2b1)
    p.fill(122, 175, 20, 12, 0x546675)
end

local function vehicleFallback(p, vehicle)
    local id, accent = vehicle.id, vehicle.color
    if id == "ebike" then bikeFallback(p, accent); return end
    p.fill(19, 42, 236, 210, 0x192433)
    p.tri(19, 42, 255, 42, 19, 225, 0x32354c)
    p.line(32, 221, 240, 221, 0x495c6b)
    p.shade(63, 188, 150, 25, 0x0e1421, 55)
    if id == "trainer" or id == "suncrest" then
        p.tri(42, 161, 142, 120, 228, 166, accent)
        p.tri(114, 184, 136, 90, 157, 160, 0x9cafbf)
        p.tri(122, 179, 137, 103, 146, 164, 0x526783)
        p.fill(129, 112, 15, 17, 0x273345)
    elseif id == "dirt" or id == "sprint" or id == "crawler" then
        p.fill(65, 151, 148, 41, 0x263144)
        p.tri(77, 154, 114, 118, 163, 154, accent)
        p.tri(115, 128, 155, 128, 154, 152, 0x344256)
        p.fill(67, 159, 142, 17, accent)
        for x = 77, 191, 114 do
            p.fill(x-16, 174, 31, 28, 0x121927)
            p.fill(x-8, 179, 15, 17, 0x768899)
        end
    else
        for _, rotor in ipairs({ { 77, 116 }, { 194, 116 }, { 71, 176 }, { 200, 176 } }) do
            local x, y = rotor[1], rotor[2]
            p.line(x, y, 136, 148, accent)
            p.fill(x-23, y-13, 46, 28, 0x131b29)
            p.fill(x-20, y-10, 40, 22, accent)
            p.fill(x-15, y-6, 30, 14, 0x283444)
            p.line(x-12, y, x+12, y+2, 0xacbfcb)
        end
        p.fill(108, 126, 55, 42, 0x53657a)
        p.fill(116, 131, 38, 22, accent)
        p.fill(123, 152, 24, 19, 0x161d2d)
        p.fill(131, 157, 8, 8, 0x97dce5)
    end
end

function Intro.vehicleFrame(p, vehicle)
    local accent = vehicle.color
    p.fill(0, 0, 480, 320, 0x181c2f)
    p.tri(0, 0, 480, 0, 110, 320, 0x2c2841)
    p.tri(0, 320, 465, 320, 480, 151, 0x33263c)
    p.fill(0, 0, 480, 6, accent)
    p.fill(16, 39, 242, 216, accent)
end

function Intro.vehicle(p, vehicle, controls, artwork, streamed)
    local tr, accent = p.tr, vehicle.color
    if not streamed then
        Intro.vehicleFrame(p, vehicle)
        local primary, fallback = Intro.vehicleAssets(vehicle)
        if p.native or artwork == false then vehicleFallback(p, vehicle) end
        if artwork == fallback then
            p.bitmap(fallback, 19, 42, 100)
        elseif artwork ~= false and not p.bitmap(primary, 19, 42, 100) and not p.native then
            vehicleFallback(p, vehicle)
        end
    end
    local x, w = 271, 190
    local title = tr(vehicle.name)
    local size = HUD.lineCount(p, title, w, "heading") <= 3 and "heading" or "normal"
    local step = size == "heading" and 25 or 17
    local rows = HUD.lineCount(p, title, w, size)
    local y = 57+rows*step+15
    HUD.wrap(p, x, 57, title, w, step, c.paper, size, rows)
    p.fill(x, y-8, 30, 2, accent)
    local detail = tr(vehicle.text)
    local body, line = "normal", 17
    if y+HUD.lineCount(p, detail, w, body)*line > 261 then body, line = "small", 13 end
    HUD.wrap(p, x, y, detail, w, line, c.paper, body, HUD.lineCount(p, detail, w, body))
    p.fill(0, 277, 480, 43, c.black)
    if vehicle.id == "ebike" then
        HUD.wrap(p, 23, 285, HUD.actionPrompt(controls.action, tr("Start ride")), 208, 14, accent, "normal", 2)
        HUD.wrap(p, 249, 285, HUD.bikeTrialHint(p, controls), 209, 13, c.paper, "small", 2)
    else
        p.text(23, 287, controls.action .. "  " .. tr("Continue"), accent, "normal")
    end
end

return Intro
