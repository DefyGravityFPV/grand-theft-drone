local cfg = require("config")
local HUD = require("ui.hud")
local CareerBoard = require("ui.career")
local Loadout = require("gameplay.loadout")
local content = require("data.content")
local cabinets = require("data.arcade")
local hardware = require("data.hardware")
local missions = require("data.missions")
local Units = require("engine.units")
local Silhouettes = require("engine.world_silhouettes")
local c = cfg.colors
local Screens = { mapX = 24, mapY = 64, mapWidth = 432, mapHeight = 189 }
local missionTabs = { { "main", "Main story" }, { "side", "Side jobs" }, { "history", "History" } }
local missionTabLeft, missionTabStep, missionTabWidth = 25, 145, 140
Screens.mapZoomLabels = { "CITY VIEW", "DISTRICT VIEW", "LOCAL VIEW" }
local grids = {
    title = { columns = 2, x = 259, y = 51, w = 100, h = 67, gap = 7 },
    pause = { columns = 2, x = 24, y = 82, w = 211, h = 36, gap = 5 },
    slots = { columns = 3, x = 24, y = 111, w = 140, h = 131, gap = 6 },
}
local radioPause = { columns = 2, x = 24, y = 77, w = 211, h = 30, gap = 3 }
function Screens.columns(screen)
    return grids[screen] and grids[screen].columns or 1
end

local headings = {
    pause = "Pause", map = "LiPo City map", garage = "Drone backpack", settings = "Settings",
    controls = "Controls", diagnostics = "Diagnostics", benchmarks = "Performance benchmark", missions = "Missions", confirm = "New game",
    conversations = "Conversations", language = "Language", slots = "Save slots",
    mapPlaces = "Map destinations", imageStatus = "Image Status", beerMenu = "Beer Goggles IPA taps", workOrders = "JB's work orders",
    loaners = "Choose an RC loaner", about = "About", jbShop = "JB's FPV Shop", droneShop = "Drone shop",
}
for screen, title in pairs(CareerBoard.headings) do headings[screen] = title end

local function detailed(screen)
    return screen == "missions" or screen == "conversations" or screen == "sponsors"
        or screen == "wardrobe" or screen == "thunderdome" or screen == "thunderdomeRound"
        or screen == "careerStats" or screen == "workOrders" or screen == "droneShop"
end

local function row(p, r, selected)
    local x, y, w, h = r.x, r.y, r.w, r.h
    if selected then
        p.fill(x, y, w, h, 0x344250)
        p.fill(x, y, 3, h, c.orange)
    else
        p.fill(x, y+h-1, w, 1, c.line)
    end
    HUD.wrap(p, x+10, y+4, r.label, r.labelWidth, 16, selected and c.paper or c.muted, "normal", r.labelRows)
    if r.side then
        local color = r.sideColor or (selected and c.gold or c.dim)
        if r.sideBelow then
            HUD.wrap(p, x+10, y+4+r.labelRows*16, r.side, w-20, 13, color, "small", r.sideRows)
        else
            p.text(x+w-r.sideWidth-9, y+5, r.side, color, "small")
        end
    end
    if r.detail then HUD.wrap(p, x+10, y+r.detailY, r.detail, w-20, 12, c.gold, "tiny", r.details) end
end

function Screens.bounds(screen)
    if screen == "title" then return 24, 167, 206, 23 end
    if screen == "garage" or screen == "drone" then return 25, 71, 208, 25 end
    if screen == "missions" then return 26, 99, 428, 32 end
    if screen == "diagnostics" then return 26, 158, 428, 25 end
    if screen == "about" then return 26, 221, 225, 25 end
    if detailed(screen) then return 26, 71, 428, 34 end
    return 26, 73, 428, 25
end

function Screens.rows(app)
    local gamepad = app.controls and app.controls.device == "gamepad"
    local grid = app.screen == "pause" and (app.p.native or gamepad) and radioPause or grids[app.screen]
    if grid then
        local rows = {}
        for i, option in ipairs(app.options) do
            if not (app.screen == "slots" and not option.slot) then
                local col, line = (i-1)%grid.columns, (i-1)//grid.columns
                rows[#rows+1] = { i = i, x = grid.x+col*(grid.w+grid.gap), y = grid.y+line*(grid.h+grid.gap),
                    w = grid.w, h = grid.h, label = app.p.tr(option[1]), side = option[3] and app.p.tr(option[3]()),
                    slot = option.slot }
            end
        end
        return rows
    end
    local p = app.p
    local x, y, w, minimum = Screens.bounds(app.screen)
    local available = (app.screen == "workOrders" and 192 or 281)-y
    if app.notice and app.screen ~= "title" and app.screen ~= "garage" and app.screen ~= "drone" and app.screen ~= "missions"
        and not CareerBoard.headings[app.screen] then
        available = available-8-13*HUD.lineCount(p, p.tr(app.notice), 424, "small")
    end
    local function measureRow(i)
        local option = app.options[i]
        local label = p.tr(option[1])
        if option.upgrade then
            local upgrade = option.upgrade
            local index = app.droneIndex
            label = string.format("%s +%d", p.tr(Loadout.upgradeName(content.drones[index], upgrade)),
                Loadout.value(app.g.state, index, upgrade.id))
        end
        local side, detail = option[3] and option[3](), option[4] and option[4]()
        if side then side = p.tr(side) end
        if detail then detail = p.tr(detail) end
        local sideWidth = side and p.measure(side, "small") or 0
        local sideBelow = side and p.measure(label, "normal")+sideWidth > w-30
        local labelWidth = w-20-(side and not sideBelow and sideWidth+9 or 0)
        local labelRows = HUD.lineCount(p, label, labelWidth, "normal")
        local sideRows = sideBelow and HUD.lineCount(p, side, w-20, "small") or 0
        local detailY = 5+labelRows*16+sideRows*13
        local details = detail and HUD.lineCount(p, detail, w-20, "tiny") or 0
        local h = math.max(minimum, detailY+details*12+4)
        return { i = i, x = x, w = w, h = h, label = label, labelWidth = labelWidth, labelRows = labelRows,
            side = side, sideWidth = sideWidth, sideBelow = sideBelow, sideRows = sideRows, sideColor = option.sideColor,
            detail = detail, detailY = detailY, details = details }
    end
    local visible = {}
    if #app.options == 0 then return visible end
    -- Only resolve status, details and wrapping for rows near the visible selection.
    local selected = math.min(app.selected, #app.options)
    local current = measureRow(selected)
    local measured, first, used = { [selected] = current }, selected, current.h
    for i = selected-1, 1, -1 do
        if used+minimum > available then break end
        local previous = measureRow(i)
        if used+previous.h > available then break end
        measured[i], first, used = previous, i, used+previous.h
    end
    local bottom = y+available
    for i = first, #app.options do
        if y+minimum > bottom and #visible > 0 then break end
        local r = measured[i] or measureRow(i)
        if y+r.h > bottom and #visible > 0 then break end
        r.y = y
        visible[#visible+1] = r
        y = y+r.h
    end
    return visible
end

local accents = { 0xf686ba, 0xf3aa7d, 0x7fe0d8, 0x98bdf7, 0xd9a2f1, 0xf4968e }
local pauseGlyphs = {
    { "10000", "11000", "11110", "11000", "10000" },
    { "01110", "11011", "11111", "01010", "10101" },
    { "11111", "10001", "11101", "10001", "11111" },
    { "01110", "10001", "11111", "11110", "01000" },
    { "11011", "10101", "11111", "10101", "11011" },
    { "00100", "11111", "01110", "01110", "01010" },
    { "01110", "10101", "10001", "10101", "01110" },
    { "10101", "01110", "11011", "01110", "10101" },
    { "00100", "01110", "11111", "10101", "10101" },
    { "00100", "00100", "10101", "01110", "00100" },
}

local function pauseIcon(p, index, x, y, tint)
    for row, pattern in ipairs(pauseGlyphs[index]) do
        for column = 1, #pattern do
            if string.byte(pattern, column) == 49 then
                p.fill(x+(column-1)*3, y+(row-1)*3, 3, 3, tint)
            end
        end
    end
end

local function slotPlaytime(p, slot, x, y, width, accent)
    if not slot.state or slot.newer or slot.integrityLocked then return end
    local seconds = slot.state.playDeciseconds//10
    local duration = string.format("%02d:%02d:%02d", seconds//3600, seconds//60%60, seconds%60)
    p.fill(x, y, width, 1, 0x685170)
    HUD.wrap(p, x, y+4, p.tr("Playtime"), width, 11, c.muted, "tiny", 1)
    p.text(x, y+15, duration, accent, "small")
end

local function cards(app)
    local p, screen = app.p, app.screen
    for _, card in ipairs(Screens.rows(app)) do
        local x, y, w, h = card.x, card.y, card.w, card.h
        local selected = card.i == app.selected
        local accent = accents[(card.i-1)%#accents+1]
        p.fill(x+2, y+3, w, h, 0x0f1225)
        p.fill(x, y, w, h, selected and 0x553c5b or 0x29243d)
        p.fill(x, y, w, selected and 3 or 1, accent)
        if selected then
            p.fill(x, y+3, 2, h-3, accent)
            p.fill(x+w-2, y, 2, h, accent)
            p.fill(x, y+h-2, w, 2, accent)
        end
        local labelX, labelY, maxWidth = x+12, y+9, w-24
        local sideY, sideColor = y+98, accent
        if screen == "pause" then
            local glyphTop = y+(h-27)//2
            p.fill(x+9, glyphTop, 28, 27, selected and 0x39233b or 0x181d32)
            pauseIcon(p, app.options[card.i][1] == "Return + land" and #pauseGlyphs or card.i, x+16, glyphTop+6, accent)
            labelX, maxWidth = x+48, w-56
            local rows = HUD.lineCount(p, card.label, maxWidth, "normal")
            labelY = y+(h-14*math.min(rows, 2))//2
            HUD.wrap(p, labelX, labelY, card.label, maxWidth, 14, selected and c.paper or c.muted, "normal", 2)
        elseif screen == "slots" then
            local size = p.measure(card.label, "heading") <= maxWidth and "heading" or "normal"
            labelY, sideY = y+14, y+54
            HUD.wrap(p, labelX, labelY, card.label, maxWidth, 16, c.paper, size, size == "heading" and 1 or 2)
            p.fill(labelX, y+46, maxWidth, 1, 0x685170)
            sideColor = (card.slot.newer or card.slot.integrityLocked) and c.gold
                or card.slot.state and c.paper or c.muted
            slotPlaytime(p, card.slot, labelX, y+92, maxWidth, accent)
        else
            p.line(x+12, y+13, x+26, y+13, accent)
            p.line(x+12, y+17, x+19, y+17, accent)
            labelY = y+25
        end
        if screen ~= "pause" and screen ~= "slots" then
            HUD.wrap(p, labelX, labelY, card.label, maxWidth, 15, selected and c.paper or c.muted, "small", 2)
        end
        if card.side then HUD.wrap(p, x+12, sideY, card.side, w-24, 12, sideColor, "tiny", 3) end
    end
end

function Screens.title(app)
    local p = app.p
    p.fill(0, 0, 480, 320, 0x10152d)
    if app.artReady == false or app.artAsset == false
        or not p.bitmap(app.artAsset or "rooftop_menu", 0, 0, 100) then
        p.tri(0, 0, 312, 0, 0, 225, 0x2c3155)
        p.tri(0, 207, 321, 320, 0, 320, 0x492d49)
    end
    p.fill(20, 24, 31, 3, 0xf895b7)
    p.text(21, 36, "GRAND THEFT", c.paper, "heading")
    p.text(21, 62, "DRONE", 0xffb88d, "heading")
    cards(app)
    p.fill(0, 284, 480, 36, 0x131a2a)
    p.fill(0, 284, 480, 1, 0x74536e)
    local nav = app.controls.menuMove or (p.native and "STICK / WHEEL" or "STICK / ARROWS")
    HUD.wrap(p, 20, 293, p.tr(nav), 220, 12, c.muted, "tiny", 2)
    HUD.wrap(p, 258, 293, HUD.actionPrompt(app.controls.action, p.tr("Select")), 151, 12, c.paper, "tiny", 2)
    local version = "v" .. cfg.version
    p.text(459-p.measure(version, "tiny"), 293, version, c.dim, "tiny")
    if app.notice then
        p.shade(16, 247, 231, 31, 0x111923, 80)
        HUD.wrap(p, 22, 252, p.tr(app.notice), 219, 12, c.gold, "tiny", 2)
    end
end

local function footer(app)
    local p, screen = app.p, app.screen
    p.fill(0, 284, 480, 36, 0x14172b)
    p.fill(14, 284, 452, 1, 0x7c5d7a)
    local nav = screen == "map" and (app.mapZoom == 1 and "Zoom in to pan" or app.controls.panMap or "Right stick - Pan")
        or screen == "pause" and p.native and "Right stick / wheel - Move"
        or screen == "missions" and (app.controls.missionTabs or (p.native and "STICK L/R  Tabs" or "A/D  Tabs"))
        or app.controls.menuMove or (p.native and "STICK / WHEEL" or "STICK / ARROWS")
    HUD.wrap(p, 25, 291, p.tr(nav), 141, 12, c.dim, "tiny", 2)
    local tracking = screen == "missions" or screen == "conversations"
    local selected = app.options[app.selected]
    local track = tracking and selected and not selected.readOnly and selected.branchIndex
    local alreadyTracking = track and app.g.state.track == track
    local action = screen == "map" and "Places" or screen == "imageStatus" and "Back"
        or screen == "benchmarks" and "Run benchmark"
        or screen == "garage" and selected and selected.droneIndex and "Details"
        or screen == "droneShop" and selected and selected.droneIndex and "Buy & equip"
        or screen == "workOrders" and app.selected <= 2 and "Take order"
        or track and (alreadyTracking and "Untrack" or selected.archived and "Replay" or "Track") or "Select"
    local binding = screen == "pause" and p.native and string.format(p.tr("Tap %s"), app.controls.action)
        or app.controls.action
    if not selected or not selected.readOnly then
        HUD.wrap(p, 169, 291, HUD.actionPrompt(binding, p.tr(action)), 133, 12, c.paper, "tiny", 2)
    end
    local inMap = screen == "map" or screen == "mapPlaces"
    local mapSwitch = inMap and app.controls.map
    local close = mapSwitch and app.controls.momentaryMap and (app.controls.mapExit or mapSwitch)
    local direct = app.switchShortcut and app.controls[app.switchShortcut]
    if direct then close = direct .. " UP" end
    local exit = app.controls.back or app.controls.hold or "Esc"
    local back = HUD.actionPrompt(close or exit, p.tr(inMap and "Close map" or screen == "pause" and "Resume" or "Back"))
    HUD.wrap(p, math.max(313, 454-p.measure(back, "tiny")), 291, back, 141, 12, c.orange, "tiny", 2)
end

function Screens.frame(app, streamed)
    local p, screen = app.p, app.screen
    local missions = screen == "missions"
    local backpack = screen == "garage"
    local background = missions and "mission_board" or backpack and "shortcut_backpack" or "menu"
    if not streamed then p.fill(0, 0, 480, 320, 0x211a33) end
    local illustrated = streamed or app.artAsset ~= false and p.bitmap(app.artAsset or background, 0, 0, 100)
    p.fill(0, 0, 480, 5, 0xf28fb8)
    if streamed then
        -- Cover every changing row so selection can redraw on the retained artwork.
        p.fill(14, 12, 452, 44, 0x161a2e)
        if missions then p.fill(14, 96, 452, 187, 0x141c2e)
        else p.fill(14, 61, 224, 222, 0x151c2d) end
    elseif missions then
        if not illustrated then
            p.tri(246, 6, 480, 6, 480, 146, 0x4d3151)
            p.tri(0, 66, 0, 276, 420, 276, 0x20324c)
        end
        p.shade(12, 12, 306, 44, 0x161a2e, 69)
        p.shade(14, 61, 452, 222, 0x141c2e, 75)
    elseif backpack and illustrated then
        p.shade(14, 61, 224, 222, 0x151c2d, 81)
    elseif not grids[screen] then
        p.fill(14, 61, 452, 222, 0x151c2d)
    end
    p.fill(14, 61, 452, 1, 0x7c5d7a)
    local heading = screen == "drone" and p.tr(content.drones[app.droneIndex].name)
        or p.tr(missions and app.missionGroup == "history" and "MISSION HISTORY" or string.upper(headings[screen]))
    local subtitle = app.g and string.format(p.tr("$%d    %d SUBS"), app.g.state.cash, app.g.state.subs) or "v" .. cfg.version
    local subtitleWidth = p.measure(subtitle, "small")
    local size = p.measure(heading, "heading") <= 428 and "heading" or "normal"
    local headingRows = HUD.lineCount(p, heading, 428, size)
    HUD.wrap(p, 24, 19, heading, 428, 17, c.paper, size, headingRows)
    if p.measure(heading, size)+subtitleWidth < 413 then
        if missions and not streamed then p.shade(448-subtitleWidth, 20, subtitleWidth+14, 23, 0x161a2e, 85) end
        p.text(454-subtitleWidth, 27, subtitle, c.mint, "small")
    end
    footer(app)
end

local function staticHeader(app, asset)
    local p = app.p
    if app.artReady == false or app.artAsset == false or p.native and not app.artAsset then return false end
    return p.bitmap(app.artAsset or asset, 0, 0, 100)
end

local function headerTitle(p, title, width)
    local size = p.measure(title, "heading") <= width and "heading" or "normal"
    HUD.wrap(p, 24, 18, title, width, 17, c.paper, size, 2)
end

function Screens.slots(app)
    local p = app.p
    p.fill(0, 0, 480, 320, 0x211a33)
    if staticHeader(app, "slot_header") then
        p.shade(15, 11, 264, 38, 0x141a2c, 76)
    else
        p.tri(0, 4, 480, 4, 0, 105, 0x38283f)
        p.tri(230, 105, 480, 24, 480, 105, 0x482b46)
        p.line(228, 104, 479, 41, 0xa05d87)
    end
    p.fill(0, 0, 480, 4, 0xf28fb8)
    p.fill(24, 103, 432, 1, 0x93577d)
    headerTitle(p, p.tr("SAVE SLOTS"), 250)
    local version = "v" .. cfg.version
    local width = p.measure(version, "small")
    p.fill(439-width, 19, width+17, 22, 0x20233a)
    p.text(448-width, 23, version, c.mint, "small")
    cards(app)
    local text = app.notice or (app.newSlot and "Choose a slot for a new game" or "Choose a save slot")
    HUD.wrap(p, 25, 250, p.tr(text), 430, 13, c.gold, "small", 2)
    footer(app)
end

function Screens.pause(app)
    local p, g = app.p, app.g
    p.fill(0, 0, 480, 320, 0x192137)
    if staticHeader(app, "pause_header") then
        p.shade(15, 11, 290, 62, 0x161c30, 74)
    else
        p.tri(154, 73, 480, 4, 480, 73, 0x4f2f54)
        for i = 0, 4 do p.fill(365-i*3, 30+i*6, 89+i*6, 3, 0x9b5678) end
        for i, height in ipairs({ 12, 21, 16, 29, 18, 26, 15 }) do
            local x = 316+(i-1)*22
            p.fill(x, 72-height, 21, height, 0x25213c)
            p.fill(x+4, 76-height, 3, 2, 0xc68c91)
        end
    end
    p.fill(0, 0, 480, 4, 0xec87bb)
    p.fill(24, 74, 432, 1, 0xd27fa6)
    local balance = string.format(p.tr("$%d    %d SUBS"), g.state.cash, g.state.subs)
    local width = math.min(200, p.measure(balance, "tiny"))+16
    headerTitle(p, p.tr("PAUSE"), math.min(270, 420-width))
    local mission = g:mission()
    local _, _, _, destination, kind = g:destination(mission)
    local title = p.tr(kind and kind ~= "mission" and destination or mission.text)
    HUD.wrap(p, 25, 48, title, 270, 12, c.muted, "tiny", 2)
    local rows = math.min(2, HUD.lineCount(p, balance, width-16, "tiny"))
    p.fill(456-width, 13, width, 8+12*rows, 0x252237)
    HUD.wrap(p, 464-width, 17, balance, width-16, 12, c.mint, "tiny", rows)
    for y = 83, 272, 17 do p.fill(18, y, 444, 1, 0x222841) end
    cards(app)
    local gamepad = app.controls.device == "gamepad"
    if p.native or gamepad then
        local map, close = HUD.mapControls(p, app.controls)
        local launch, land = HUD.flightControls(p, app.controls)
        if gamepad then launch, land = HUD.actionPrompt(app.controls.launchFlight, p.tr("Launch / auto return")), nil end
        p.fill(24, 241, 432, 42, 0x23253d)
        HUD.wrap(p, 30, 242, map, 200, 11, c.blue, "tiny", 2)
        if close then HUD.wrap(p, 30, 263, close, 200, 11, c.muted, "tiny", 2) end
        HUD.wrap(p, 250, 242, launch, 200, 11, c.mint, "tiny", 2)
        if land then HUD.wrap(p, 250, 263, land, 200, 11, c.muted, "tiny", 2) end
    end
    footer(app)
end

function Screens.missionTab(x, y)
    if y < 66 or y >= 92 then return end
    for i, tab in ipairs(missionTabs) do
        local left = missionTabLeft+(i-1)*missionTabStep
        if x >= left and x < left+missionTabWidth then return tab[1] end
    end
end

function Screens.stepMissionTab(group, direction)
    for i, tab in ipairs(missionTabs) do
        if tab[1] == group then
            return missionTabs[math.max(1, math.min(#missionTabs, i+direction))][1]
        end
    end
end

function Screens.list(app)
    local p = app.p
    if app.screen == "missions" then
        for i, tab in ipairs(missionTabs) do
            local x = missionTabLeft+(i-1)*missionTabStep
            local selected = app.missionGroup == tab[1]
            p.fill(x, 66, missionTabWidth, 26, selected and 0x4d3455 or 0x2c2a44)
            p.fill(x, 90, missionTabWidth, 2, selected and 0xf394c2 or 0x4f4961)
            local label = p.tr(tab[2])
            local size = p.measure(label, "small") <= missionTabWidth-12 and "small" or "tiny"
            local width = p.measure(label, size)
            p.text(x+(missionTabWidth-width)/2, 72, label, selected and c.paper or c.muted, size)
        end
    end
    local rows = Screens.rows(app)
    for _, entry in ipairs(rows) do row(p, entry, entry.i == app.selected) end
    if #app.options > #rows then
        local y = rows[1].y
        local h = (app.screen == "workOrders" and 192 or 281)-y
        p.fill(458, y, 3, h, c.line)
        p.fill(458, y+(rows[1].i-1)*h/#app.options, 3, #rows*h/#app.options, c.orange)
    end
    if app.screen == "confirm" then
        HUD.wrap(p, 36, 149, p.tr("Starting again replaces the saved campaign and equipment."), 384, 18, c.gold, "normal")
    end
    if app.notice and CareerBoard.headings[app.screen] then
        HUD.wrap(p, 25, 44, p.tr(app.notice), 428, 12, c.gold, "tiny", 1)
    elseif app.notice and app.screen ~= "missions" then
        local message = p.tr(app.notice)
        local count = HUD.lineCount(p, message, 424, "small")
        HUD.wrap(p, 27, 279-count*13, message, 424, 13, c.gold, "small", count)
    end
    if app.screen == "workOrders" then
        local state = app.g.state
        local restock = app.g.missions:workOrderRequirement()
        local open = missions.workOrderCapacity-state.workOrdersUsed
        local stock = string.format("%d/%d  %s", open, missions.workOrderCapacity, p.tr("AVAILABLE"))
        p.fill(25, 194, 429, 22, 0x23253d)
        HUD.wrap(p, 31, 198, restock and p.tr(restock) or stock, 417, 10, restock and c.red or c.mint, "tiny", 2)
    end
end

function Screens.garage(app, streamed)
    local p, g = app.p, app.g
    for _, entry in ipairs(Screens.rows(app)) do row(p, entry, entry.i == app.selected) end
    local detail = app.screen == "drone"
    if not detail then
        local option = app.options[app.selected]
        local spec = option and option.droneIndex and content.drones[option.droneIndex]
        local hint = p.tr(g:hasDrone() and "Visit JB to purchase a drone." or "Talk to JB to receive the Tiny Whoop.")
        if app.notice then hint = p.tr(app.notice)
        elseif spec then hint = p.tr(spec.purpose) .. " " .. hint end
        local lines = math.min(5, HUD.lineCount(p, hint, 194, "tiny"))
        local top = 278-(streamed and 5 or lines)*11-9
        local panel = streamed and p.fill or p.shade
        panel(247, top, 205, 278-top, 0x171a2e, 91)
        p.fill(247, top, 205, 1, 0x925c86)
        HUD.wrap(p, 253, top+5, hint, 194, 11, c.gold, "tiny", lines)
        return
    end
    local index = app.droneIndex
    local spec = content.drones[index]
    local controller = spec.cameraOnly and hardware.camera or hardware.radio
    p.fill(247, 72, 205, 170, 0x263442)
    p.fill(247, 72, 205, 3, spec.color)
    p.text(259, 83, p.tr(spec.class), spec.color, "tiny")
    local scale = spec.sprite and 144 or 180
    if not p.bitmap(spec.sprite or "drone" .. (index-1), 285, 105, scale) then
        Silhouettes.drone(p, 306, 119, 2, spec.color)
        for _, offset in ipairs({ -1, 1 }) do
            p.fill(302+offset*14, 105, 8, 6, 0x657085)
            p.fill(302+offset*14, 126, 8, 6, 0x657085)
        end
    end
    if not p.bitmap(controller.asset, 382, 110, 154) then
        p.fill(382, 111, 36, 21, 0x44546b)
        p.fill(384, 113, 9, 8, c.ink)
        p.fill(407, 113, 9, 8, c.ink)
        p.fill(388, 115, 2, 4, c.paper)
        p.fill(411, 115, 2, 4, c.paper)
        p.fill(395, 123, 10, 5, 0x7bd2c2)
    end
    p.text(441-p.measure(controller.name, "tiny"), 141, controller.name, c.muted, "tiny")
    local paint = g:paint(index).color
    if paint then p.fill(304, 122, 7, 8, paint) end
    local speedStep, rangeStep, packStep = Loadout.bonus(spec, "speed"), Loadout.bonus(spec, "range"), Loadout.bonus(spec, "battery")
    local speed = spec.speed+Loadout.value(g.state, index, "speed")*speedStep
    local range = spec.range+Loadout.value(g.state, index, "range")*rangeStep
    local pack = spec.battery+Loadout.value(g.state, index, "battery")*packStep
    HUD.wrap(p, 259, 173, string.format(p.tr("AGILITY %d  SPEED %s"), spec.accel, Units.speed(speed, g.state.units)), 184, 11, c.muted, "tiny", 1)
    HUD.wrap(p, 259, 187, string.format(p.tr("RANGE %s  PACK %ds"), Units.distance(range, g.state.units), pack), 184, 11, c.muted, "tiny", 1)
    p.text(259, 201, string.format(p.tr("CAMERA %d   PAYLOAD %d"), spec.camera, spec.payload), c.muted, "tiny")
    p.text(259, 213, string.format(p.tr("CONDITION %d%%"), 100-Loadout.value(g.state, index, "wear")), c.mint, "tiny")
    local levels = Loadout.summary(g.state, index, p.tr)
    HUD.wrap(p, 259, 152, p.tr(g.state.equipped == index and "Equipped" or "OWNED"),
        184, 11, c.paper, "small", 1)
    if levels then HUD.wrap(p, 259, 224, levels, 184, 11, c.gold, "tiny", 2) end
    if app.notice then HUD.wrap(p, 253, 247, p.tr(app.notice), 195, 12, c.gold, "tiny", 2) end
    if not app.notice then
        local option = app.options[app.selected]
        local stat = option.upgrade and option.upgrade.id
        local hint
        if app.selected == 1 then
            hint = p.tr(spec.purpose)
        elseif stat == "battery" then
            hint = string.format(p.tr("+%ds rated endurance per upgrade."), packStep)
            if spec.cameraOnly then hint = hint .. " " .. p.tr("+2 unlocks Breakwater Watch.") end
        elseif stat == "speed" then
            hint = string.format(p.tr("+%s top speed per upgrade."), Units.speed(speedStep, g.state.units))
        elseif stat == "range" then
            hint = string.format(p.tr("+%s before link-loss return."), Units.distance(rangeStep, g.state.units))
            if spec.id == "freestyle" then hint = hint .. " " .. p.tr("+2 unlocks Slatewash.") end
        elseif option.repair then hint = p.tr("Clear wear and restore impact tolerance.") end
        if stat then
            local price = g:servicePrice(option.upgradeIndex, index)
            local first = g.room ~= g.map.interior and p.tr("Service is available at JB's shop.")
                or price and g.state.cash < price
                and string.format(p.tr("Need $%d more."), price-g.state.cash) or p.tr("Permanent upgrade.")
            hint = first .. " " .. hint
        end
        if not hint then return end
        HUD.wrap(p, 253, 247, hint, 195, 11, c.gold, "tiny", 3)
    end
end

function Screens.about(app)
    local p = app.p
    local aboutQR = require("data.about_qr")
    local creator = "DefyGravityFPV"
    local size = p.measure(creator, "heading") <= 208 and "heading" or "normal"
    p.fill(35, 85, 32, 2, c.orange)
    p.text(35, 95, creator, c.paper, size)
    p.text(35, 126, "Variable Gravity", c.muted, "normal")
    local nextLine = 147
    for _, cabinet in ipairs(cabinets) do
        if cabinet.pack then
            p.text(35, nextLine, cabinet.title, c.paper, "small")
            nextLine = nextLine+14
        end
    end
    if nextLine == 147 then
        p.text(35, 160, "GitHub", c.gold, "normal")
        p.text(35, 181, "CONTRIBUTING.md", c.mint, "small")
    else
        p.text(35, nextLine+8, "GitHub", c.gold, "small")
        p.text(49+p.measure("GitHub", "small"), nextLine+8, "CONTRIBUTING.md", c.mint, "small")
    end
    for _, entry in ipairs(Screens.rows(app)) do row(p, entry, entry.i == app.selected) end
    p.fill(256, 67, 200, 194, 0x263442)
    HUD.drawQR(p, aboutQR.modules, 356, 164, 188)
    local url = string.sub(aboutQR.url, 9)
    p.text((480-p.measure(url, "tiny"))/2, 271, url, c.mint, "tiny")
end

function Screens.campaignComplete(app)
    local p = app.p
    local aboutQR = require("data.about_qr")
    p.fill(0, 0, 480, 320, 0x24152f)
    if not staticHeader(app, "campaign_complete") then
        p.tri(0, 0, 480, 0, 0, 201, 0x433358)
        p.tri(0, 320, 480, 127, 480, 320, 0x213b54)
    end
    p.shade(18, 124, 226, 147, 0x121323, 86)
    p.fill(18, 124, 226, 2, 0xf895b7)
    local x, y, width = 30, 134, 202
    local heading = p.tr("CHAPTER 1 COMPLETE")
    local size = HUD.lineCount(p, heading, width, "heading") <= 2 and "heading" or "normal"
    local lines = HUD.wrap(p, x, y, heading, width, 24, 0xffb9d4, size, 2)
    y = y+lines*24+7
    local detail = p.tr("Keep flying, take on side jobs, and chase your best times.")
    size = HUD.lineCount(p, detail, width, "small") <= 3 and "small" or "tiny"
    lines = HUD.wrap(p, x, y, detail, width, 14, c.paper, size, 3)
    HUD.wrap(p, x, y+lines*14+7, p.tr("Chapter 2 is coming. Scan for updates."), width, 14, c.mint, "small", 2)

    p.fill(282, 125, 155, 145, 0x263442)
    HUD.drawQR(p, aboutQR.modules, 359, 198, 140)
    p.fill(0, 274, 480, 46, 0x121323)
    local url = string.sub(aboutQR.url, 9)
    p.text((480-p.measure(url, "tiny"))/2, 277, url, c.mint, "tiny")
    local action = app.controls.action
    if app.controls.back then action = action .. " / " .. app.controls.back end
    local hint = HUD.actionPrompt(action, p.tr("Continue"))
    p.fill(16, 292, 448, 1, 0x433358)
    p.text((480-p.measure(hint, "small"))/2, 298, hint, c.paper, "small")
end

function Screens.map(app)
    local p, g = app.p, app.g
    app.mapCallouts = HUD.map(p, g, Screens.mapX, Screens.mapY, Screens.mapWidth, Screens.mapHeight, true, app.mapZoom, app.mapCenter)
    local target, _, _, destination = g:destination()
    p.fill(25, 51, 6, 6, c.orange)
    p.text(37, 47, p.tr("Mission"), c.muted, "tiny")
    HUD.talkPin(p, 108, 54, HUD.talkPurple)
    HUD.wrap(p, 117, 47, p.tr("Talk"), 56, 11, c.muted, "tiny", 1)
    HUD.doorPin(p, 181, 54, false)
    HUD.wrap(p, 191, 47, p.tr("Door"), 96, 11, HUD.doorColor, "tiny", 1)
    p.fill(341, 44, 115, 16, 0x344250)
    local scale = p.tr(Screens.mapZoomLabels[app.mapZoom])
    p.text(399-p.measure(scale, "tiny")/2, 46, scale, c.gold, "tiny")
    p.text(25, 255, p.tr("ROUTE TO"), HUD.routeBlue, "tiny")
    local goal = p.tr(target and destination or "Choose a destination")
    HUD.wrap(p, 25, 266, goal, 210, 11, c.paper, "tiny", HUD.lineCount(p, goal, 210, "tiny"))
    local centerX, centerY = Screens.mapX+Screens.mapWidth/2, Screens.mapY+Screens.mapHeight/2
    p.line(centerX-7, centerY, centerX+7, centerY, c.paper)
    p.line(centerX, centerY-7, centerX, centerY+7, c.paper)
    local zoom = app.controls.zoomMap or (p.native and "Left yaw / wheel - Zoom" or "Q/Z / ARROWS  Zoom")
    local zoomRows = HUD.wrap(p, 249, 255, p.tr(zoom),
        206, 11, c.gold, "tiny", 2)
    if not g.drone.active and not g.rc:focus() then
        local distance = HUD.travelDistances(p, g, g:mission())
        if distance then HUD.wrap(p, 249, 256+11*zoomRows, distance, 206, 11, c.muted, "tiny", 3-zoomRows) end
    end
end

function Screens.diagnostics(app)
    local p, axes = app.p, app.raw
    local resolution = p.resolution or "480x320"
    local info = resolution .. "  /  " .. p.version()
    if p.native then info = (app.safety == "off" and "RF OFF" or "RF CHECK") .. "  /  " .. info end
    HUD.wrap(p, 26, 71, info, 426, 12, c.gold, "small", 2)
    p.text(26, 97, string.format("X %+d   Y %+d   THR %+d   YAW %+d", axes.x*100//1, axes.y*100//1,
        axes.z*100//1, axes.yaw*100//1), c.paper, "small")
    p.text(26, 117, "GTD-support.txt", c.mint, "normal")
    local hint = p.native and "Connect in USB Storage mode. Attach this file from SCRIPTS/GTD."
        or "Attach this file from the game's save folder."
    HUD.wrap(p, 26, 137, p.tr(hint), 426, 11, c.muted, "tiny", 2)
    Screens.list(app)
end

local calibrationPhases = { sd_read = "Measuring SD throughput", sd_small = "Measuring small SD reads",
    bitmap = "Measuring bitmap load time" }

function Screens.deviceCalibration(app)
    local p, run = app.p, app.calibration
    local phase, count, total = run:status()
    p.fill(0, 0, 480, 320, c.ink)
    p.fill(0, 0, 480, 5, c.mint)
    HUD.wrap(p, 26, 26, p.tr("Measure radio performance"), 426, 26, c.paper, "heading", 2)
    if phase ~= "complete" then
        HUD.wrap(p, 26, 107, p.tr(calibrationPhases[phase]), 426, 17, c.paper, "normal", 2)
        p.text(26, 151, string.format("%d / %d", count, total), c.mint, "small")
    elseif app.calibrationStored == nil then
        p.text(26, 107, p.tr("Saving measurements..."), c.paper, "normal")
    elseif app.calibrationStored then
        p.text(26, 107, "GTD-calibration.txt", c.mint, "normal")
        HUD.wrap(p, 26, 139, p.tr("Connect in USB Storage mode. Attach this file from SCRIPTS/GTD."),
            426, 17, c.paper, "normal", 3)
    else
        p.text(26, 107, p.tr("Storage write or read failed."), c.gold, "normal")
    end
    HUD.wrap(p, 26, 286, HUD.actionPrompt(app.controls.back or "RTN", p.tr("Back")), 426, 13, c.muted, "small", 2)
end

function Screens.benchmarks(app)
    local p, stats, sample = app.p, app.stats, app.benchSample
    local safety = app.safety == "off" and "RF OFF" or app.safety == "desktop" and "DESKTOP" or "RF CHECK"
    p.text(28, 78, app.benchmark.name, c.paper, "normal")
    local interval = sample and sample.frames > 1 and sample.duration/(sample.frames-1) or 0
    p.text(28, 106, string.format("%.1f FPS   %.1f ms interval", interval > 0 and 1/interval or 0, interval*1000), c.mint, "normal")
    p.text(28, 129, string.format("Update + draw %.1f ms    Peak %.1f ms",
        (sample and sample.cost or 0)*1000, (sample and sample.peak or 0)*1000), c.muted, "small")
    p.text(28, 151, string.format("%d draws   %d entities   %d buildings", stats.draws, stats.entities, stats.buildings), c.muted, "small")
    if sample then
        local memory = sample.free and math.floor(sample.free/1024) .. " KB" or "--"
        local vm = sample.vm and sample.vm .. "%" or "--"
        p.text(28, 174, string.format("Peak Lua budget %s   Min free %s   Max gap %.0f ms",
            vm, memory, sample.maxInterval*1000), c.muted, "small")
        p.text(28, 196, sample.scene .. string.format("  /  %d frames", sample.frames), c.paper, "small")
    end
    p.text(28, 224, safety .. "   " .. p.version(), c.gold, "small")
    HUD.wrap(p, 28, 249, p.tr("Navigate to choose a benchmark. Select to run it."), 410, 13, c.dim, "small", 2)
end

local function blockedBackdrop(p, art, ink, red, cream)
    if art and p.bitmap(art, 0, 0, 100) then return end
    p.tri(229, 0, 480, 0, 480, 226, 0x321930)
    p.tri(360, 0, 480, 0, 480, 144, 0x542337)
    p.tri(292, 138, 480, 56, 480, 170, 0x28162b)
    p.tri(393, 23, 449, 79, 337, 79, red)
    p.tri(337, 79, 449, 79, 393, 135, red)
    p.tri(393, 28, 444, 79, 342, 79, 0x3d2238)
    p.tri(342, 79, 444, 79, 393, 130, 0x3d2238)
    p.tri(392, 71, 411, 108, 374, 108, cream)
    p.tri(392, 83, 402, 102, 383, 102, 0x3d2238)
    p.fill(390, 60, 5, 9, cream)
    p.line(380, 60, 375, 66, cream)
    p.line(375, 66, 380, 72, cream)
    p.line(405, 60, 410, 66, cream)
    p.line(410, 66, 405, 72, cream)
    p.tri(356, 58, 362, 52, 430, 99, ink)
    p.tri(362, 52, 430, 99, 437, 93, ink)
    p.tri(358, 55, 362, 51, 434, 96, red)
    p.tri(362, 51, 434, 96, 438, 92, red)
end

local function drawModelName(p, name, color)
    if p.measure(name, "heading") <= 402 then
        p.text(36, 179, name, color, "heading")
    elseif p.measure(name, "normal") <= 402 then
        p.text(36, 181, name, color, "normal")
    else
        local prefix = ""
        for char in string.gmatch(name, "[%z\1-\127\194-\244][\128-\191]*") do
            if p.measure(prefix .. char .. "...", "normal") > 402 then break end
            prefix = prefix .. char
        end
        p.text(36, 181, prefix .. "...", color, "normal")
    end
end

function Screens.blocked(app)
    local p, tr = app.p, app.p.tr
    local ink, red, cream, muted = 0x180f20, 0xff886e, 0xffe9df, 0xe6b7c6
    local model = app.safeModelName
    p.fill(0, 0, 480, 320, ink)
    local art = app.artAsset
    if not p.prepareArt then art = "rf_warning" end
    blockedBackdrop(p, art, ink, red, cream)
    p.fill(24, 22, 34, 3, red)

    local heading = tr("RF CHECK FAILED")
    local headingHeight = 32+23*math.min(1, HUD.lineCount(p, heading, 296, "heading")-1)
    p.shade(12, 34, 310, headingHeight, 0x3b192c, 88)
    p.fill(12, 34, 3, headingHeight, red)
    local rows = HUD.wrap(p, 24, 40, heading, 296, 23, red, "heading", 2)
    local reason = app.safety == "on" and "An RF module is enabled." or "Could not verify both RF modules are off."
    local reasonY = 50+23*rows
    p.shade(18, reasonY-3, 307, 35, ink, 70)
    HUD.wrap(p, 24, reasonY, tr(reason), 299, 16, cream, "normal", 2)

    p.shade(24, 148, 432, 102, 0x261a2b, 92)
    p.fill(24, 148, 3, 102, model and c.mint or red)
    if model then
        HUD.wrap(p, 36, 156, tr("Select this model in EdgeTX"), 402, 13, c.mint, "small", 2)
        drawModelName(p, model, cream)
    else
        rows = HUD.wrap(p, 36, 153, tr("Set both to OFF in Model Setup"), 406, 15, red, "normal", 2)
        local alternative = app.rfTemplate and "New Model > EdgeTX Games"
            or "Your USB Joystick model works with both modules off."
        HUD.wrap(p, 36, 156+15*rows, tr(alternative), 406, 13, cream, "small", 2)
    end

    local off = tr("OFF")
    local badge = math.max(35, p.measure(off, "tiny")+14)
    for i, label in ipairs({ "Internal RF", "External RF" }) do
        local x = 36 + (i-1)*207
        p.fill(x, 205, 199, 34, 0x43273d)
        local lines = HUD.lineCount(p, tr(label), 177-badge, "small")
        HUD.wrap(p, x+9, lines > 1 and 207 or 215, tr(label), 177-badge, 13, cream, "small", 2)
        p.fill(x+191-badge, 213, badge, 18, model and c.mint or red)
        p.text(x+198-badge, 216, off, ink, "tiny")
    end

    local reopen = model and "Reopen Grand Theft Drone with that model selected."
        or "Reopen Grand Theft Drone after switching both off."
    p.shade(18, 255, 444, 29, ink, 80)
    HUD.wrap(p, 24, 259, tr(reopen), 432, 13, muted, "small", 2)
    p.fill(0, 286, 480, 34, 0x211425)
    p.line(0, 286, 479, 286, 0x754458)
    p.fill(24, 293, 38, 20, red)
    p.text(30, 296, "RTN", ink, "small")
    p.text(72, 296, tr("Exit to EdgeTX"), cream, "small")
end

function Screens.imageStatus(app)
    local p = app.p
    local top = 75
    if p.bitmapProfile == "firmware_safe" then
        p.text(24, top, "COMPACT ART", c.gold, "normal")
        HUD.wrap(p, 24, 98, "Full-detail art requires EdgeTX 2.12.3 or newer.",
            424, 15, c.paper, "small", 3)
        top = 132
    end
    local events = p.artReport()
    HUD.wrap(p, 24, top, p.tr("Recent image loads"), 424, 15, c.mint, "normal", 2)
    if #events == 0 then
        HUD.wrap(p, 24, top+32, p.tr("No image loads recorded."), 424, 15, c.paper, "small", 3)
        return
    end
    for i = 1, math.min(top == 75 and 4 or 3, #events) do
        local y = top+26+(i-1)*36
        HUD.wrap(p, 24, y, events[i], 431, 12, c.paper, "small", 3)
    end
    p.text(24, 267, "GTD-support.txt", c.dim, "tiny")
end

function Screens.draw(app, streamed)
    if app.screen == "splash" then
        local p = app.p
        p.fill(0, 0, 480, 320, c.ink)
        if app.artAsset == false or not p.bitmap(app.artAsset or "boot", 0, 0, 100) then
            p.tri(0, 0, 480, 0, 0, 250, 0x34264a)
            p.tri(0, 320, 480, 143, 480, 320, 0x263957)
            p.fill(37, 110, 46, 3, 0xf895b7)
            p.text(37, 130, "GRAND THEFT", c.paper, "heading")
            p.text(37, 158, "DRONE", 0xffb88d, "heading")
        end
        return true
    end
    if app.screen == "title" then return Screens.title(app) end
    if app.screen == "pause" then return Screens.pause(app) end
    if app.screen == "slots" then return Screens.slots(app) end
    if app.screen == "campaignComplete" then return Screens.campaignComplete(app) end
    if app.screen == "blocked" then return Screens.blocked(app) end
    Screens.frame(app, streamed)
    if grids[app.screen] then
        cards(app)
        if app.notice then
            HUD.wrap(app.p, 25, 63, app.p.tr(app.notice), 430, 12, c.gold, "tiny", 1)
        end
    elseif app.screen == "garage" or app.screen == "drone" then Screens.garage(app, streamed)
    elseif app.screen == "map" then Screens.map(app)
    elseif app.screen == "diagnostics" then Screens.diagnostics(app)
    elseif app.screen == "benchmarks" then Screens.benchmarks(app)
    elseif app.screen == "imageStatus" then Screens.imageStatus(app)
    elseif app.screen == "about" then Screens.about(app)
    else Screens.list(app) end
end

return Screens
