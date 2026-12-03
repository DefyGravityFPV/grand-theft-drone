local app, import = assert(loadfile(gtd_bundle))()
local Save, Game, Camera = import("engine.save"), import("gameplay.game"), import("engine.camera")
local cfg, map, cabinets = import("config"), import("data.downtown"), import("data.arcade")
local campaign, cup = import("data.campaign")
for _, job in ipairs(campaign.jobs) do
    if job.bit == campaign.bits.final then cup = job; break end
end
assert(cup)
local platform, room, disk = app.p, map.beerInterior, {}
local drawText, drawnScores = platform.text, {}
platform.text = function(x, y, value, rgb, size)
    drawnScores[value] = { x, y }
    drawText(x, y, value, rgb, size)
end
local bitmap = platform.bitmap
local illustrationDrawn = {}
platform.bitmap = function(name, ...)
    local drawn = bitmap(name, ...)
    if name == "arcade_ultra_dot_hero" or name == "arcade_flappy_drone_hero"
        or name == "arcade_ultra_dot_top_score" or name == "arcade_flappy_drone_top_score" then
        assert(drawn, name .. " must render from the Windows package")
        illustrationDrawn[name] = true
    end
    return drawn
end
local storage = {
    authenticatedSaves = true,
    saveEntropy = function() return string.rep("a", 64) end,
    read = function(name) return disk[name] end,
    write = function(name, value) disk[name] = value; return true end,
}
local state = Save.defaults(map)
state.x, state.y = table.unpack(map.beerGoggles)
state.story, state.pilotIntroSeen, state.venueSeen, state.venueSeenMore, state.venueSeenMissions = 5, 1, 65535, 65535, 16777215
state.cash, state.music = 0, 1
local save = Save.new(storage, map)
local g = Game.new(map, save, platform, state)
app.g = g
app:open("play")
app:labels()

local function frame(raw)
    raw = raw or {}
    raw.device = raw.device or "keyboard"
    if raw.device == "keyboard" then raw.digital = true end
    app:frame(raw, cfg.step)
end

local function place(x, y)
    g.player.x, g.player.y, g.player.vx, g.player.vy = x, y, 0, 0
    g.camera = Camera.new(x, y, g.room)
end

assert(g:primaryAction() == "beerEnter")
frame({ action = true })
assert(g.room == room)
local jukeboxX, jukeboxY, jukeboxWidth, jukeboxDepth = table.unpack(room.jukebox)
place(jukeboxX+jukeboxWidth//2, jukeboxY+jukeboxDepth+20)
local play, tracks = platform.play, 0
platform.play = function(cue)
    if cue == "jukeboxReggae" then tracks = tracks+1 end
end
assert(select(2, g:primaryAction()) == "Play jukebox")
frame()
host.snapshot("beer-jukebox-approach.png")
frame({ action = true })
assert(tracks == 1 and state.cash == 0 and app.screen == "play")
platform.play = play

local function approach(i)
    local x, y = room.arcade[1]+32+(i-1)*room.cabinetPitch, room.arcade[2]+104
    place(x, y)
    local action, label, cabinet = g:primaryAction()
    assert(action == "beerArcade" and cabinet == cabinets[i] and g.space:floor(x, y, 7) == 0)
    assert(label == (cabinet.pack and "Play " .. cabinet.title or "Cabinet unavailable."))
    return x, y
end

for i, cabinet in ipairs(cabinets) do
    local x, y = approach(i)
    frame()
    host.snapshot("beer-approach-" .. cabinet.id .. ".png")
    local world = g.elapsed
    frame({ action = true })
    if cabinet.pack then
        assert(app.screen == "arcade" and app.arcade.phase == (cabinet.direct and "run" or "ready"))
        if not cabinet.direct then
            assert(illustrationDrawn[cabinet.art .. "_hero"])
            assert(drawnScores["House scores"] and #cabinet.standings == 5)
            assert(cabinet.standings[1][1] == "Capt Vanny"
                and cabinet.standings[1][2] == (i == 2 and 90 or 30))
            for _, standing in ipairs(cabinet.standings) do
                local name, score = drawnScores[standing[1]], drawnScores[tostring(standing[2])]
                assert(name and score and name[2] == score[2] and name[1] < score[1],
                    "The name and score must appear together on the house board")
            end
            host.snapshot("beer-ready-" .. cabinet.id .. ".png")
            frame({ action = true })
        end
        frame({ x = 0.5, y = -1 })
        assert(app.arcade.input.x > 0.3 and app.arcade.input.y < -0.8)
        assert(app.arcade.input.throttle > 0.5, "W must raise the virtual throttle")
        frame({ device = "usb", springless = true, x = -0.45, z = -0.4 })
        assert(app.arcade.input.x < -0.3 and math.abs(app.arcade.input.throttle-0.3) < 0.001,
            "Mapped USB axes must reach the cabinet independently")
        for _ = 1, 30 do frame({ device = "gamepad", z = 0.10 }) end
        assert(app.arcade.phase == "run", cabinet.title .. " must step and draw using its real package")
        host.snapshot("beer-run-" .. cabinet.id .. ".png")
        frame({ back = true, x = 1 })
        assert(g.elapsed == world and g.player.x == x and g.player.y == y)
    end
    assert(app.screen == "play" and state.cash == 0 and state.subs == 0)
    drawnScores = {}
end
host.snapshot("beer-arcade-approach.png")
print("PASS Beer Goggles opens each staged cabinet through its live approach, pauses world time, and returns to the same tile for free")

if cabinets[3].pack and not cabinets[3].pack.segments then
    local x, y = approach(3)
    local world, drawBackdrop = g.elapsed, platform.arcadeBackdrop
    local backdrops = cabinets[3].pack.backdrops
    local drawn
    platform.arcadeBackdrop = function(name)
        local ok = drawBackdrop(name)
        if ok then drawn = name end
        return ok
    end
    state.arcadeReflexCleared, state.arcadeReflexSeed, state.arcadeReflexBank = 9, 431, 900
    frame({ action = true })
    assert(app.arcade.phase == "chapterClear" and drawn == assert(backdrops["cabinet-last-fuse"]))
    host.snapshot("bad-reflex-chapter-1-complete.png")
    frame({ device = "gamepad", action = true })
    assert(app.arcade.phase == "standalone" and drawn == assert(backdrops["cabinet-standalone"]))
    assert(drawnScores["RT - Replay"] and drawnScores["github.com/DefyGravityFPV/bad-reflex"])
    host.snapshot("bad-reflex-standalone.png")
    frame({ back = true })
    assert(app.screen == "play" and g.elapsed == world and g.player.x == x and g.player.y == y)
    platform.arcadeBackdrop = drawBackdrop
    print("PASS packaged Bad Reflex handoff renders both full-screen cards and returns to the bar")
end

if cabinets[2].pack then
    local x, y = approach(2)
    local world, best, marks = g.elapsed, state.arcadeFlappy, state.arcadeCred
    local fill, markerY = platform.fill, nil
    platform.fill = function(px, py, width, height, color)
        if px == 444 and width == 8 and height == 5 and color == cabinets[2].color then markerY = py end
        fill(px, py, width, height, color)
    end
    frame({ action = true })
    local practice = app.arcade
    assert(drawnScores["Throttle check"] and markerY, "The Flappy Drone hero must show the live throttle check")
    local midpoint, initialMarkerY = practice.keysThrottle, markerY
    markerY = nil
    frame({ y = -1 })
    local raised, higherMarkerY = practice.keysThrottle, markerY
    assert(raised > midpoint and higherMarkerY and higherMarkerY < initialMarkerY,
        "W must raise the Flappy Drone preview marker")
    markerY = nil
    frame({ y = 1 })
    assert(practice.keysThrottle < raised and markerY and markerY > higherMarkerY,
        "S must lower the Flappy Drone preview marker")
    platform.fill = fill

    frame({ device = "gamepad", z = 0.6 })
    assert(math.abs(practice.keysThrottle-0.8) < 0.001, "Xbox stick height must reach the preview")
    frame({ device = "gamepad", dpadY = 1 })
    local dpadHeight = practice.keysThrottle
    assert(dpadHeight < 0.8, "Down on the Xbox D-pad must lower the preview")
    frame({ device = "gamepad" })
    assert(practice.keysThrottle == dpadHeight, "Releasing the D-pad must hold the preview height")
    assert(practice.phase == "ready" and not practice.run and state.arcadeFlappy == best and state.arcadeCred == marks,
        "Practice must wait for Start before opening a scored run")
    host.snapshot("beer-throttle-check-flappy-drone.png")
    frame({ device = "gamepad", action = true })
    frame({ device = "gamepad" })
    assert(practice.phase == "run" and practice.input.throttle == dpadHeight,
        "A flight must begin at the practiced D-pad height")
    local field = cabinets[2].pack.bitmaps.playfield
    if field then
        assert(field[2] == 480 and field[3] == 232)
        local paintField, drawBitmap = false, platform.arcadeBitmap
        platform.arcadeBitmap = function(name, x, y, ...)
            local drawn = drawBitmap(name, x, y, ...)
            if name == field[1] then
                assert(x == 0 and y == 48 and drawn, "Use the full skyline behind the active flight")
                paintField = true
            end
            return drawn
        end
        frame({ device = "gamepad" })
        platform.arcadeBitmap = drawBitmap
        assert(paintField)
        host.snapshot("beer-flappy-drone-skyline.png")
    end
    frame({ back = true })
    assert(app.screen == "play" and g.elapsed == world and g.player.x == x and g.player.y == y)

    frame({ action = true })
    practice = app.arcade
    frame({ device = "usb", springless = true, z = -0.4 })
    assert(math.abs(practice.keysThrottle-0.3) < 0.001, "USB throttle must reach the preview")
    local invert = state.invertZ
    state.invertZ = 1
    app:labels()
    frame({ device = "usb", springless = true, z = -0.4 })
    assert(math.abs(practice.keysThrottle-0.7) < 0.001, "The preview must honor throttle inversion")
    state.invertZ = invert
    app:labels()
    frame({ back = true })
    assert(app.screen == "play" and g.elapsed == world and g.player.x == x and g.player.y == y
        and state.arcadeFlappy == best and state.arcadeCred == marks,
        "Exiting the preview must return to the cabinet without scoring")

    frame({ action = true })
    practice = app.arcade
    frame({ y = -1 })
    raised = practice.keysThrottle
    frame({ action = true })
    frame()
    assert(practice.phase == "run" and practice.input.throttle == raised,
        "A flight must begin at the practiced keyboard height")
    frame({ back = true })
    print("PASS Flappy Drone hero previews keyboard, Xbox and USB throttle before starting a scored run")
end

if not cabinets.crewGate then return end
local loadArcade = platform.loadArcade
local reported, badReport, actionEdges = 0, false, 0
local active
platform.loadArcade = function()
    return function()
        return { api = 1, id = active.id, new = function()
            return { draw = function() end, step = function(_, dt, input)
                assert(dt == 1/60 and type(input.action) == "boolean" and input.throttle >= 0 and input.throttle <= 1)
                if input.action then actionEdges = actionEdges+1 end
                if badReport then return math.huge, 50, true end
                return reported, reported, true
            end }
        end }
    end
end

local function report(i, level, invalid, newBest, screenshot)
    active, reported, badReport = cabinets[i], level, invalid
    approach(i)
    frame({ action = true })
    frame({ action = true })
    frame({ action = true })
    assert(app.arcade.phase == (invalid and "fault" or "result"))
    assert(app.arcade.newBest == newBest)
    if screenshot then host.snapshot(screenshot) end
    frame({ back = true })
    assert(app.screen == "play")
end

state.expDone, state.freestyle, state.equipped = campaign.bits.record | campaign.bits.qualifier, 1, 3
state.cash = cup.cashGoal
g.campaignDismissed = true
assert(g.expansion:requirement(cup) == "Earn both arcade marks at Beer Goggles")
report(1, 1000000, true)
report(1, cabinets[1].goal-1, false, true)
report(1, cabinets[1].goal-1, false, false)
assert(state.arcadeCred == 0)
report(2, cabinets[2].goal, false, true)
assert(state.arcadeCred == 2 and g.expansion:requirement(cup) == "Earn Vanny's Ultra Dot mark at Beer Goggles")
report(1, cabinets[1].goal, false, true)
assert(state.arcadeCred == 3 and not g.expansion:requirement(cup) and actionEdges == 5)
local restored = Save.new(storage, map).state
assert(restored.arcadeCred == 3 and restored.arcadeUltra == cabinets[1].goal and restored.arcadeFlappy == cabinets[2].goal)
assert(restored.cash == cup.cashGoal and restored.subs == 0 and restored.inside == 6)
assert(Save.new(storage, map, 2).state == nil, "An earned arcade mark stays in its slot")
state.arcadeCred, state.expAccepted = 0, cup.bit
assert(not g.expansion:requirement(cup), "An in-progress Last Pack Cup can resume from a pre-arcade save")
report(1, 31, false, true, "beer-top-score-ultra-dot.png")
report(2, 35, false, true, "beer-top-score-flappy-drone.png")
report(2, 11, false, false, "beer-result-flappy-drone.png")
assert(illustrationDrawn.arcade_ultra_dot_top_score and illustrationDrawn.arcade_flappy_drone_top_score)
platform.loadArcade = loadArcade
print("PASS both earned marks are required for the Cup, persist per slot, and stay independent of cash, subs, retries and corrupt results")
