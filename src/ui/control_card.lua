local HUD = require("ui.hud")
local Controls = {}

local ink = 0xf3e8db
local muted = 0xb4c4d5
local blue = 0x85e1df
local peach = 0xffb278
local pink = 0xff96b3
local gold = 0xf2c779
local plate = 0x17243a
local chassis = 0x405570
local bezel = 0x20334b
local dark = 0x111b2d
local rgb = { 0xff799e, 0xffc477, 0x9eeaab, 0x77d8ff, 0xd9a6ff }
local radioArt = {
    tx15 = "controls_radioking", tx16smk3 = "controls_radioking_mk3",
    t15pro = "controls_jumpshark", t15h7 = "controls_jumpshark",
}
local modelNames = { tx15 = "TX-15 / Mode 2", tx16smk3 = "TX16S MK3", gx15 = "GX15", gx10 = "GX10",
    t15pro = "T15 Pro", t15h7 = "T15-H7", t18h7 = "T18-H7", t22 = "T22", pa01 = "PA01", st16 = "ST16",
    c14 = "Commando 14" }
local callouts = {
    controls_radioking = {
        switches = {
            { "SA", 50, 70, 56, 98 }, { "SB", 84, 69, 78, 95 },
            { "SC", 183, 67, 192, 95 }, { "SD", 214, 72, 208, 100 },
            { "SF", 227, 112, 228, 132 },
        },
        ok = { 225, 248, 209, 234 }, left = { 84, 175 }, right = { 188, 158 },
    },
    controls_radioking_mk3 = {
        switches = {
            { "SA", 97, 73, 101, 109 }, { "SB", 119, 63, 114, 96 },
            { "SC", 187, 62, 200, 95 }, { "SD", 208, 78, 213, 109 },
            { "SE", 68, 75, 84, 101 }, { "SF", 81, 55, 97, 102 },
            { "SG", 236, 80, 230, 101 }, { "SH", 233, 56, 217, 102 },
        },
        ok = { 235, 247, 229, 229 }, left = { 110, 175 }, right = { 204, 154 },
    },
    controls_jumpshark = {
        -- Shoulder positions are consistent across both cases. The face-lever
        -- lettering can vary, so the binding rows supply those switch names.
        switches = { { "SE", 53, 63, 62, 88 }, { "SF", 226, 62, 221, 89 } },
        ok = { 231, 245, 215, 234 }, left = { 92, 175 }, right = { 195, 149 },
    },
}

local function arrow(p, x, y, tipX, tipY, color, bold)
    local dx, dy = tipX-x, tipY-y
    local length = math.sqrt(dx*dx+dy*dy)
    if length == 0 then return end
    local ux, uy = dx/length, dy/length
    p.line(x, y, tipX, tipY, color)
    if bold then
        p.line(x-uy, y+ux, tipX-uy, tipY+ux, color)
        p.line(x+uy, y-ux, tipX+uy, tipY-ux, color)
    end
    local head, halfWidth = bold and 9 or 6, bold and 5 or 3
    p.tri(tipX, tipY, tipX-ux*head-uy*halfWidth, tipY-uy*head+ux*halfWidth,
        tipX-ux*head+uy*halfWidth, tipY-uy*head-ux*halfWidth, color)
end

local function dot(p, x, y, radius, color)
    local inset = math.floor(radius*0.4)
    p.fill(x-inset, y-radius, 2*inset+1, 2*radius+1, color)
    p.fill(x-radius, y-inset, 2*radius+1, 2*inset+1, color)
    p.tri(x-radius, y-inset, x-inset, y-radius, x-inset, y-inset, color)
    p.tri(x+radius, y-inset, x+inset, y-radius, x+inset, y-inset, color)
    p.tri(x-radius, y+inset, x-inset, y+radius, x-inset, y+inset, color)
    p.tri(x+radius, y+inset, x+inset, y+radius, x+inset, y+inset, color)
end

local function stick(p, x, y, color, horizontal, vertical, raised)
    dot(p, x, y, 24, 0x7490a6)
    dot(p, x, y, 22, dark)
    p.line(x-19, y, x+19, y, 0x476279)
    p.line(x, y-19, x, y+19, 0x476279)
    if horizontal then
        arrow(p, x-5, y, x-19, y, color)
        arrow(p, x+5, y, x+19, y, color)
    end
    if vertical then
        arrow(p, x, y-5, x, y-19, color)
        arrow(p, x, y+5, x, y+19, color)
    end
    if raised then dot(p, x, y+raised, 2, peach) end
    dot(p, x, y, 5, color)
    p.fill(x-2, y-2, 4, 2, ink)
end

local function centered(p, x, y, value, color, size)
    p.text(x-p.measure(value, size)/2, y, value, color, size)
end

function Controls.radioBrand(p, bindings, x, y)
    local name = bindings.radioBrand
    if not name then return false end
    p.text(x, y, name, blue, "small")
    if bindings.radioMax then
        local labelX = x+p.measure(name, "small")+5
        local width = p.measure("MAX", "small")
        p.fill(labelX-2, y-1, width+4, 15, 0x423150)
        p.text(labelX, y, "MAX", gold, "small")
        local stripe = width/#rgb
        for i, color in ipairs(rgb) do
            p.line(labelX+(i-1)*stripe, y+13, labelX+i*stripe, y+13, color)
        end
    end
    return true
end

function Controls.artwork(bindings, state)
    if bindings.device == "keyboard" then return "controls_keyboard" end
    if bindings.device == "gamepad" then return "controls_xbox" end
    -- Illustrations depict a Mode 2 throttle at its lower stop.
    if state.invertZ ~= 1 then return radioArt[bindings.radioModel] end
end

local function callout(p, label, x, y, tipX, tipY, color)
    local width = p.measure(label, "tiny")+8
    p.fill(x-width/2, y, width, 15, 0x14182a)
    centered(p, x, y+1, label, color, "tiny")
    arrow(p, x, tipY > y and y+16 or y-2, tipX, tipY, color)
end

local function hardwareCallouts(p, mode, bindings)
    local car, quickGuide = mode == "car", mode == "radio"
    if bindings.device == "gamepad" then
        callout(p, "LT", 62, 73, 65, 102, blue)
        callout(p, "RT", 173, 73, 179, 102, pink)
        if not car then callout(p, "Y", 217, 109, 187, 130, pink) end
        if car then arrow(p, 60, 172, 65, 150, peach, true)
        else arrow(p, 32, 132, 59, 142, mode == "drone" and blue or peach, true) end
        arrow(p, 174, 199, 157, 182, blue, true)
        return
    end
    local layout = callouts[radioArt[bindings.radioModel]]
    if not layout then return end
    for _, role in ipairs(layout.switches) do
        local name = role[1]
        if name == bindings.actionSwitch or name == bindings.actionAlias or name == bindings.launchSwitch and not car
            or quickGuide and (name == bindings.map or name == bindings.missions or name == bindings.backpack) then
            callout(p, name, role[2], role[3], role[4], role[5], pink)
        end
    end
    if bindings.device ~= "usb" then
        local ok = layout.ok
        callout(p, "OK", ok[1], ok[2], ok[3], ok[4], pink)
    end
    local lx, ly = table.unpack(layout.left)
    local rx, ry = table.unpack(layout.right)
    if car then arrow(p, lx, ly-23, lx, ly-6, peach, true)
    elseif not quickGuide then arrow(p, lx-39, ly+9, lx-7, ly, peach, true) end
    arrow(p, rx+29, ry+14, rx+8, ry+4, blue, true)
end

local function rgbGimbal(p, x, y)
    p.line(x-23, y-10, x-14, y-21, rgb[1])
    p.line(x-10, y-24, x+10, y-24, rgb[2])
    p.line(x+14, y-21, x+23, y-10, rgb[3])
    p.line(x+23, y+10, x+14, y+21, rgb[4])
    p.line(x+10, y+24, x-10, y+24, rgb[5])
end

local function key(p, x, y, w, h, label, color)
    p.fill(x, y+3, w, h, dark)
    p.fill(x, y, w, h, bezel)
    p.fill(x, y, w, 1, color)
    p.fill(x, y+h-2, w, 2, color)
    centered(p, x+w/2, y+math.floor((h-12)/2), label, ink, "small")
end

local switches = { { "SA", 58 }, { "SB", 79 }, { "SC", 177 }, { "SD", 198 } }
local shoulders = { { "SE", 35, 23 }, { "SF", 222, 228 } }

local function radio(p, car, bindings, inverted, usb)
    local tx15 = bindings.radioModel == "tx15"
    p.fill(119, 73, 19, 31, bezel)
    p.fill(113, 72, 31, 6, chassis)
    p.fill(38, 106, 182, 116, chassis)
    p.tri(30, 117, 38, 106, 38, 143, chassis)
    p.tri(220, 106, 228, 117, 220, 143, chassis)
    p.fill(30, 117, 8, 84, bezel)
    p.fill(220, 117, 8, 84, bezel)
    p.fill(39, 107, 180, 3, 0x8299ac)
    if bindings.radioMax then
        for i, color in ipairs(rgb) do p.fill(39+(i-1)*36, 107, 36, 2, color) end
    end
    p.fill(42, 210, 173, 8, bezel)
    p.fill(92, 175, 76, 32, dark)
    p.fill(97, 179, 66, 23, 0x29405a)
    p.line(100, 196, 158, 196, 0x577793)
    p.fill(111, 192, 6, 3, blue)
    p.fill(116, 188, 5, 7, blue)
    p.fill(121, 185, 10, 3, blue)
    p.fill(129, 184, 12, 3, blue)
    p.fill(133, 183, 3, 6, blue)
    for y = 125, 147, 6 do p.line(123, y, 134, y, bezel) end

    if tx15 then
        for _, entry in ipairs(switches) do
            local name, x = entry[1], entry[2]
            local launch = not car and bindings.launchSwitch == name
            local action = bindings.actionSwitch == name
            local color = (launch or action) and pink or muted
            p.fill(x-4, 102, 9, 5, dark)
            p.line(x-2, 105, x+2, 95, color)
            if launch or action then
                arrow(p, x, 80, x, 94, color)
                centered(p, x, 65, name, color, "small")
            else
                centered(p, x, 83, name, color, "tiny")
            end
        end
        for _, entry in ipairs(shoulders) do
            local name, x, labelX = entry[1], entry[2], entry[3]
            if (not car and bindings.launchSwitch == name) or bindings.actionSwitch == name or bindings.actionAlias == name then
                p.fill(x-6, 101, 13, 5, pink)
                arrow(p, labelX, 84, x, 101, pink)
                centered(p, labelX, 65, name, pink, "small")
            end
        end
        if not usb then
            for y = 182, 198, 4 do p.fill(204, y, 9, 2, pink) end
            arrow(p, 229, 207, 211, 194, pink)
            centered(p, 217, 221, "OK", pink, "tiny")
        end
    else
        p.fill(50, 96, 10, 11, muted)
        p.fill(197, 96, 10, 11, muted)
    end

    stick(p, 78, 145, peach, not car, car, car and (inverted and -15 or 15))
    stick(p, 178, 145, blue, true, not car)
    if bindings.radioMax then
        rgbGimbal(p, 78, 145)
        rgbGimbal(p, 178, 145)
    end
    p.line(45, 168, 58, 168, peach)
    arrow(p, 58, 168, 68, 158, peach, true)
    p.line(211, 168, 198, 168, blue)
    arrow(p, 198, 168, 188, 158, blue, true)
    if usb then
        p.line(121, 73, 121, 63, muted)
        p.fill(116, 61, 10, 5, peach)
    end
end

local function keyboard(p, mode)
    local car, plane = mode == "car", mode == "plane"
    local t = p.tr
    p.shade(22, 73, 211, 183, 0x111b2d, 84)
    p.fill(22, 73, 211, 2, blue)
    centered(p, 78, 84, t(car and "Drive" or plane and "Bank + pitch" or "Fly"), blue, "small")
    key(p, 63, 108, 31, 26, "W", car and peach or blue)
    key(p, 28, 139, 31, 26, "A", blue)
    if not car then key(p, 63, 139, 31, 26, "S", blue) end
    key(p, 98, 139, 31, 26, "D", blue)
    if not car then
        centered(p, 183, 84, t(plane and "Throttle" or "Aim"), peach, "small")
        key(p, 146, 123, 33, 26, plane and "R" or "<", peach)
        key(p, 185, 123, 33, 26, plane and "V" or ">", peach)
    end
    p.line(33, 184, 222, 184, 0x526180)
    key(p, 37, 200, 35, 25, "E", pink)
    if not car and not plane then key(p, 88, 200, 35, 25, "F", pink) end
    key(p, 155, 200, 61, 25, "Esc", muted)
    centered(p, 54, 233, t("Action"), muted, "tiny")
    if not car and not plane then centered(p, 105, 233, t("Flight"), muted, "tiny") end
    centered(p, 185, 233, t("Pause"), muted, "tiny")
end

local function gamepad(p, mode)
    local car, eitherStick = mode == "car", mode == "drone"
    p.tri(27, 210, 42, 122, 83, 141, chassis)
    p.tri(236, 210, 218, 122, 177, 141, chassis)
    p.fill(42, 111, 176, 76, chassis)
    p.fill(54, 103, 150, 11, chassis)
    key(p, 56, 80, 34, 17, "LT", blue)
    key(p, 169, 80, 34, 17, "RT", pink)
    p.line(72, 97, 72, 111, blue)
    p.line(185, 97, 185, 111, pink)
    p.fill(82, 126, 96, 47, bezel)
    dot(p, 130, 118, 7, dark)
    p.fill(97, 145, 15, 4, muted)
    p.fill(103, 140, 4, 14, muted)
    stick(p, 72, 135, eitherStick and blue or peach, not car, car or eitherStick)
    stick(p, 163, 165, blue, true, not car)
    dot(p, 196, 118, 9, car and muted or pink)
    dot(p, 196, 143, 9, pink)
    centered(p, 196, 112, "Y", dark, "tiny")
    centered(p, 196, 137, "A", dark, "tiny")
    if not car then arrow(p, 223, 118, 208, 118, pink) end
    arrow(p, 223, 149, 208, 145, pink)
end

local function instructions(p, mode, bindings, state)
    local t = p.tr
    local car, device = mode == "car", bindings.device
    local keyboardInput, pad = device == "keyboard", device == "gamepad"
    local inverted = state.invertZ == 1
    local action = bindings.action or "OK"
    if mode == "plane" then
        local power = keyboardInput and "Hold R to add power. Hold V to reduce it."
            or inverted and not pad and "Start with left throttle fully up. Move it down to add power."
            or "Left throttle up adds power."
        local steer = keyboardInput and "A / D bank. S lifts the nose. W lowers it."
            or "Right stick left and right banks. Pull back to climb, push forward to descend."
        return {
            { peach, "Power", t(power) },
            { blue, "Bank + pitch", t(steer) },
            { gold, "Landing", t("After the last arch, follow the runway arrow. Slow down and gently lower the nose.") },
            { pink, "End run", string.format(t("Press %s to end the run."), action) },
        }
    end
    if car then
        local power, brake
        if keyboardInput then
            power, brake = "Hold W to add power.", "Release W to brake."
        elseif pad then
            power, brake = "Left stick up adds power.", "Center or lower the left stick to brake."
        else
            power = inverted and "Left throttle down adds power." or "Left throttle up adds power."
            brake = inverted and "Start with throttle fully up. Zero power brakes."
                or "Start with throttle fully down. Zero power brakes."
        end
        return {
            { peach, "Power", t(power) .. " " .. t(brake) },
            { blue, "Steer", t(keyboardInput and "A / D steer left and right." or "Right stick left / right steers.") },
            { pink, "Start / end run", string.format(t("Use %s at the loaner. Press it again to end the run."),
                action) },
        }
    end

    local fly = keyboardInput and "WASD moves the drone. Height is automatic."
        or pad and mode == "drone" and "Either stick moves the drone. Height is automatic."
        or "Right stick moves the drone. Height is automatic."
    local launch, returning = bindings.launchFlight or action, bindings.returnFlight or action
    local takeoff = launch == action and string.format(t("%s at a marked launch point."), action)
        or string.format(t("%s to launch, or %s at a marked pad."), launch, action)
    local land = returning == action and string.format(t("%s returns to you and lands."), action)
        or string.format(t("%s or %s returns to you and lands."), returning, action)
    local frame = keyboardInput and "Left / Right arrows frame the subject. Hold the shot steady."
        or pad and "Use the left stick sideways to frame the subject."
        or "Left yaw frames the subject. Hold the shot steady."
    if mode == "cine" then
        return {
            { blue, "Fly", t(fly) },
            { peach, "Frame the shot", t(frame) },
            { pink, "Take off", takeoff },
            { pink, "Return + land", land },
        }
    elseif mode == "mavix" then
        local move = keyboardInput and "WASD moves the drone." or "Right stick moves the drone."
        local stable = string.format(t("%s takes off at the pad."), launch) .. " " .. t(move)
        local photo = string.format(t("Listings: %s takes a photo when the frame is ready."), action)
            .. " " .. t("Surveys record automatically.")
        local returnHome = returning ~= action and string.format(t("%s returns to you and lands."), returning)
            or bindings.hold and string.format(t("%s, then choose Return + land."), bindings.hold)
            or t("Open Pause and choose Return + land.")
        return {
            { blue, "Fly", stable },
            { peach, "Frame the shot", t(frame) },
            { gold, "Shutter", photo },
            { pink, "Return + land", returnHome },
        }
    end

    local aim = keyboardInput and "Left / Right arrows aim the camera on filming and freestyle runs."
        or pad and "Filming and freestyle: right stick to fly, left stick sideways to aim."
        or "Left stick sideways aims the camera on filming and freestyle runs."
    return {
        { blue, "Fly", t(fly) },
        { peach, "Aim", t(aim) },
        { pink, "Take off", takeoff },
        { pink, "Return + land", land },
    }
end

local deviceNames = { keyboard = "Keyboard", gamepad = "Xbox controller", usb = "USB transmitter" }
local heading = { car = "RC car controls", drone = "Drone controls", cine = "Cinewhoop controls",
    mavix = "Mavix controls", plane = "Fixed-wing controls" }
local diagrams = { car = "Power + steering", drone = "Flight + camera", cine = "Fly + frame",
    mavix = "Fly + frame + shutter", plane = "Throttle + flight surfaces" }

local function radioGuide(p, bindings, artwork)
    local t = p.tr
    local tap = string.format(t("Tap %s"), bindings.action)
    local openMap, closeMap = HUD.mapControls(p, bindings)
    local launch, land = HUD.flightControls(p, bindings)
    local missions = bindings.missions and HUD.actionPrompt(bindings.missions .. " DOWN", t("Missions"))
        or t("Open Missions from Pause.")
    local backpack = bindings.backpack and HUD.actionPrompt(bindings.backpack .. " DOWN", t("Drone backpack"))
        or t("Open Drone backpack from Pause.")
    local cards = {
        { "Walking and flight", blue, t("Right stick - Move"), bindings.device ~= "usb" and t("Right stick / wheel - Move") },
        { "Action and Pause", pink, HUD.actionPrompt(tap, t("Act or select")),
            HUD.actionPrompt(bindings.hold, t("Pause")), HUD.actionPrompt(bindings.back or "RTN", t("Back")) },
        { "City map", blue, openMap, closeMap, missions },
        { "Drone controls", peach, launch, land, backpack },
    }
    local fits = true
    for _, card in ipairs(cards) do
        if HUD.lineCount(p, t(card[1]), 202, "small") > 1 then fits = false end
        for j = 3, 6 do
            if card[j] and HUD.lineCount(p, card[j], 202, "tiny") > 1 then fits = false end
        end
    end
    local illustrated = fits and artwork and p.bitmap(artwork, 0, 0, 100)
    if not illustrated then
        p.fill(0, 0, 480, 320, dark)
        p.tri(0, 0, 326, 0, 105, 320, 0x1c2941)
    else
        p.shade(0, 5, 480, 47, dark, 84)
        hardwareCallouts(p, "radio", bindings)
    end
    p.fill(0, 0, 480, 5, blue)
    local branded = Controls.radioBrand(p, bindings, 345, 24)
    HUD.wrap(p, 20, 17, t("Radio quick guide"), branded and 309 or 442, 22, ink, "heading", 2)
    for i, card in ipairs(cards) do
        local x = illustrated and 245 or 16+(i-1)%2*226
        local y = illustrated and 53+(i-1)*54 or 54+(i-1)//2*108
        local color = card[2]
        p.fill(x, y, 222, illustrated and 52 or 103, plate)
        p.fill(x, y, 222, 2, color)
        local title = t(card[1])
        local titleSize = HUD.lineCount(p, title, 202, "normal") > 1 and "small" or "normal"
        if illustrated then titleSize = "small" end
        local step = illustrated and 11 or 12
        local row = y+5+HUD.wrap(p, x+9, y+5, title, 202, 13, color, titleSize, 2)*13+1
        for j = 3, 6 do
            if card[j] then
                row = row+HUD.wrap(p, x+9, row, card[j], 202, step, ink, "tiny", illustrated and 1 or 2)*step
            end
        end
    end
    p.fill(0, 273, 480, 47, 0x0d1728)
    p.line(0, 273, 480, 273, 0x4a6982)
    HUD.wrap(p, 20, 289, HUD.actionPrompt(tap, t("Continue")), 430, 13, blue, "small", 2)
end

function Controls.render(p, mode, bindings, state, artwork)
    if artwork == nil then artwork = Controls.artwork(bindings, state) end
    if mode == "radio" then return radioGuide(p, bindings, artwork) end
    local t = p.tr
    local car = mode == "car"
    local accent = car and peach or mode == "mavix" and gold or blue
    local device = bindings.device or (p.native and "radio" or "keyboard")
    local label = modelNames[bindings.radioModel] or deviceNames[device] or "Mode 2 radio"
    local illustrated = artwork and p.bitmap(artwork, 0, 0, 100)
    if not illustrated then
        p.fill(0, 0, 480, 320, dark)
        p.tri(0, 0, 322, 0, 110, 320, 0x1c2941)
        p.tri(480, 44, 390, 320, 480, 320, 0x222944)
        p.fill(15, 55, 226, 207, plate)
        p.line(15, 55, 241, 55, 0x4a6982)
    else
        p.shade(0, 5, 480, 46, dark, 84)
    end
    p.fill(0, 0, 480, 5, accent)
    HUD.wrap(p, 20, 18, t(heading[mode]), 298, 22, ink, "heading", 2)
    local branded = Controls.radioBrand(p, bindings, 352, 23)
    HUD.wrap(p, 352, branded and 40 or 23, t(label), 114, 13, muted, "small", branded and 1 or 2)
    if illustrated then p.shade(248, 55, 217, 207, plate, 64)
    else p.fill(248, 55, 217, 207, plate) end
    p.line(248, 55, 465, 55, 0x4a6982)
    if device == "keyboard" then keyboard(p, mode)
    elseif illustrated then hardwareCallouts(p, mode, bindings)
    elseif device == "gamepad" then gamepad(p, mode)
    else radio(p, car, bindings, state.invertZ == 1, device == "usb") end
    if not illustrated and device ~= "keyboard" then centered(p, 128, 242, t(diagrams[mode]), muted, "small") end

    local rows = instructions(p, mode, bindings, state)
    local y, size, step = 63, "small", 12
    local lineCount = 0
    for _, row in ipairs(rows) do lineCount = lineCount+HUD.lineCount(p, row[3], 189, size) end
    if lineCount*step+#rows*19 > 196 then size, step = "tiny", 10 end
    for _, row in ipairs(rows) do
        local color, headline, detail = row[1], t(row[2]), row[3]
        local headingRows = HUD.lineCount(p, headline, 189, "small")
        local descriptionRows = HUD.lineCount(p, detail, 189, size)
        p.fill(256, y+1, 2, 12, color)
        HUD.wrap(p, 266, y, headline, 189, 13, color, "small", headingRows)
        y = y+headingRows*13
        HUD.wrap(p, 266, y, detail, 189, step, ink, size, descriptionRows)
        y = y+descriptionRows*step+6
    end

    p.fill(0, 273, 480, 47, 0x0d1728)
    p.line(0, 273, 480, 273, 0x4a6982)
    local button = bindings.action or "[E]"
    local width = p.measure(button, "small")+18
    key(p, 20, 285, width, 22, button, accent)
    HUD.wrap(p, 30+width, 288, t("Continue"), 179-width, 13, ink, "small", 2)
    local pause = bindings.hold
    if pause then
        HUD.wrap(p, 295, 288, string.format(t("%s to pause"), pause), 165, 13, muted, "small", 2)
    end
end

return Controls
