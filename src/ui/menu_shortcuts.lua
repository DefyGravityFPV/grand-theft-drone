local HUD = require("ui.hud")
local Controls = require("ui.control_card")

local Shortcuts = {}
local map = { key = "map", screen = "map", bit = 1, title = "City map", open = "Open city map", ink = 0x81c9fc,
    copy = "JB is expecting you. Open the city map to see your route and find places across LiPo City." }
local backpack = { key = "backpack", screen = "garage", bit = 2, title = "Drone backpack", open = "Open drone backpack", ink = 0xf5a0ca,
    copy = "The new Tiny Whoop is yours. Open your backpack to find it. Later, this is where you equip and upgrade each drone." }
local missions = { key = "missions", screen = "missions", bit = 4, title = "Mission board", open = "Open Missions", ink = 0x9ee4b1,
    copy = "Your next story stop is /r/fpv Park. Open Missions to see that lead or find side jobs for cash and subs." }

Shortcuts.ordered = { map, backpack, missions }
Shortcuts.byScreen = { map = map, garage = backpack, missions = missions }
Shortcuts.stage = { [3] = map, [4] = backpack, [5] = missions }
for _, lesson in ipairs(Shortcuts.ordered) do
    lesson.asset = "shortcut_" .. lesson.key
    lesson.held = lesson.key .. "Held"
    lesson.release = lesson.key .. "Close"
end

function Shortcuts.next(pending)
    for _, lesson in ipairs(Shortcuts.ordered) do
        if pending & lesson.bit ~= 0 then return lesson end
    end
end

function Shortcuts.binding(controls, lesson)
    local key = controls[lesson.key]
    local maintained = lesson == map and not controls.momentaryMap or lesson ~= map and controls.maintainedMenus
    return key and (maintained and key .. " DOWN" or key), key and maintained and key .. " UP" or controls.back
end

local function drawIcon(p, lesson, ink)
    if lesson == map then
        p.line(62, 151, 103, 142, 0x50728e)
        p.line(103, 142, 103, 200, 0x50728e)
        p.line(103, 200, 141, 190, 0x50728e)
        p.line(141, 190, 141, 138, 0x50728e)
        p.line(141, 138, 100, 152, 0x50728e)
        p.line(72, 188, 101, 172, ink)
        p.line(101, 172, 128, 170, ink)
        p.fill(68, 185, 7, 7, 0xf3c884)
        p.fill(125, 167, 7, 7, ink)
    elseif lesson == backpack then
        p.fill(85, 139, 34, 10, 0x53627d)
        p.fill(70, 148, 64, 53, 0x3c405f)
        p.fill(74, 155, 56, 2, ink)
        p.fill(84, 168, 13, 13, ink)
        p.fill(107, 168, 13, 13, ink)
        p.fill(84, 182, 13, 13, ink)
        p.fill(107, 182, 13, 13, ink)
        p.fill(95, 177, 15, 9, 0x3c405f)
        p.fill(100, 178, 5, 6, 0xffe8d7)
    else
        p.fill(69, 139, 65, 62, 0x416278)
        for i = 0, 2 do
            p.fill(77, 150+i*16, 11, 8, i == 0 and ink or 0x6f8593)
            p.fill(94, 152+i*16, 29, 3, i == 0 and 0xd6edd2 or 0x769399)
        end
    end
end

function Shortcuts.draw(p, lesson, controls, bindings, replay, asset, streamed)
    local tr, ink = p.tr, lesson.ink
    local panel = streamed and p.fill or p.shade
    if not streamed then p.fill(0, 0, 480, 320, 0x111b2d) end
    local illustrated = streamed or asset ~= false and p.bitmap(asset or lesson.asset, 0, 0, 100)
    if illustrated then
        panel(15, 13, 327, 51, 0x141b31, 74)
    else
        p.tri(0, 0, 315, 0, 152, 320, 0x253252)
        p.tri(333, 8, 478, 8, 475, 150, 0x452b4c)
    end
    p.fill(0, 0, 480, 5, ink)
    HUD.wrap(p, 23, 21, tr(lesson.title), 320, 24, 0xffe8d7, "heading", 2)
    Controls.radioBrand(p, bindings, 352, 27)
    local left, width = 35, 202
    if illustrated then
        panel(22, 93, 226, 162, 0x111b2d, 83)
    else
        p.shade(22, 93, 159, 162, 0x152137, 68)
        p.shade(190, 93, 267, 162, 0x111b2d, 86)
        drawIcon(p, lesson, ink)
        left, width = 205, 236
    end
    p.line(22, 90, 457, 90, ink)
    HUD.wrap(p, left, 106, tr(lesson.copy), width, 15, 0xffe8d7, "small", 6)
    local binding, back = Shortcuts.binding(controls, lesson)
    if binding then
        HUD.wrap(p, left, 198, HUD.actionPrompt(binding, tr(lesson.open)), width, 12, ink, "small", 2)
    end
    if back then
        HUD.wrap(p, left, 226, HUD.actionPrompt(back, tr("Back")), width, 12, 0xa3b4ca, "small", 2)
    end
    panel(0, 270, 480, 50, 0x14172b, 90)
    p.line(22, 271, 457, 271, 0x50728e)
    HUD.wrap(p, 24, 287, HUD.actionPrompt(controls.action, tr(replay and "Continue" or lesson.open)),
        433, 13, ink, "small", 2)
end

return Shortcuts
