local _, import = assert(loadfile(gtd_bundle))()
local Arcade, Save = import("gameplay.arcade"), import("engine.save")
local map = import("data.downtown")
local step = 1/60
local disk, failWrites = {}
local io = {
    authenticatedSaves = true,
    saveEntropy = function() return string.rep("a", 64) end,
    read = function(name) return disk[name] end,
    write = function(name, value)
        if failWrites then return false end
        disk[name] = value
        return true
    end,
}
local function reload() return assert(Save.new(io, map).state) end

local function noop() end
local observations, displayed, opens = {}, {}, {}
local event, released, entry = nil, 0
local platform = {
    fill = noop, line = noop, tri = noop, play = noop, now = function() return 1 end,
    text = function(_, _, value) displayed[value] = true end,
    measure = function(value) return #value * 7 end,
    releaseArcadeMedia = function() released = released+1 end,
    arcadeSignals = function(raw, dead, signal)
        assert(signal and dead == 0.08)
        return raw.spareX, raw.spareY, raw.lane, { "J", "I", "K", "L" }
    end,
}
local function module(file)
    return { api = 1, id = "bad-reflex", new = function(host, seed, checkpoint)
        local chapter = checkpoint and checkpoint.chapter or 1
        assert(file == (chapter == 1 and "main" or "encore"))
        local boss, bank = checkpoint and checkpoint.boss or 1, checkpoint and checkpoint.score or 0
        entry = { chapter = chapter, boss = boss, seed = seed, score = bank, checkpoint = checkpoint ~= nil }
        local level = (chapter-1)*9 + boss-1
        return { draw = noop, step = function(_, dt, input)
            assert(dt == step)
            observations[#observations+1] = { input.x, input.y, input.auxX, input.auxY, input.lane,
                host.signalLabels and host.signalLabels() }
            local command = event
            event = nil
            if command == "lose" then return level, bank, true end
            if command == "temporary" then return level, bank+1, false end
            if command == "win" then level, bank = level+1, bank+100 end
            return level, bank, command == "end"
        end }
    end }
end
platform.loadArcade = function(file)
    opens[#opens+1] = file
    return function() return module(file) end
end
local pack = { file = "main", size = 125, bitmaps = {}, sounds = {},
    segments = { encore = { file = "encore", size = 125 } } }
local cabinet = { id = "bad-reflex", title = "Bad Reflex", color = 0x93dcff, record = "arcadeReflex",
    direct = true, pack = pack }
local state, save = Save.defaults(map), Save.new(io, map)
state.arcadeReflex = 1650
local game = { state = state, platform = platform,
    checkpoint = function(self) return save:write(self.state) end }
local session
local function enter()
    session = assert(Arcade.open(game, cabinet, 1))
    session:start()
end
local function advance(raw, dt)
    session:advance(raw or { x = 0, y = 0, z = 0 }, dt or step, 0.08, false)
end
local function win()
    event = "win"
    advance()
end
local function endChapter()
    event = "end"
    advance()
end
local function reopenFromDisk()
    save = Save.new(io, map)
    game.state = assert(save.state)
    enter()
end

local injected = { arcadeReflex = 2000, arcadeReflexCleared = 27, arcadeReflexSeed = 1, arcadeReflexBank = 2700 }
for _, version in ipairs({ 1, 35 }) do
    local plain = assert(Save.decode(Save.encode(injected, 1, version), map))
    assert(plain.arcadeReflex == 2000 and plain.arcadeReflexCleared == 0,
        "An unsealed record must not grant cabinet chapter access.")
end
enter()
assert(#opens == 1 and entry.chapter == 1 and entry.boss == 1)
local seed = entry.seed
assert(reload().arcadeReflexSeed == seed)
win()
assert(reload().arcadeReflexCleared == 1 and reload().arcadeReflexBank == 100)
reopenFromDisk()
assert(entry.chapter == 1 and entry.boss == 2 and entry.seed == seed and entry.score == 100)
failWrites = true
win()
assert(session.unsaved and reload().arcadeReflexCleared == 1)
failWrites = false
session:bank()
assert(not session.unsaved and reload().arcadeReflexCleared == 2)
for _ = 3, 9 do win() end
endChapter()
assert(session.phase == "intermission" and not session.run and not session.module and #opens == 2 and released >= 3)
session:draw(platform, { action = "SF", back = "RTN" })
assert(displayed["9 of 27 bosses cleared"] and displayed["SF - Next chapter"])
session:start()
assert(opens[3] == "encore" and entry.chapter == 2 and entry.boss == 1 and entry.seed == seed and entry.score == 900)
advance({ device = "gamepad", x = 0, y = 0, z = 0, dpadX = 1, spareX = -0.8, spareY = 0.5, lane = 1 }, 2*step)
local first, second = observations[#observations-1], observations[#observations]
assert(first[1] == 0 and first[2] == 0 and first[3] == -0.8 and first[4] == 0.5 and first[5] == 1 and not second[5])
assert(first[6][1] == "J")
for _ = 10, 13 do win() end
local scoreBeforeFailure = reload().arcadeReflexBank
event = "temporary"
advance()
assert(session.score == scoreBeforeFailure+1 and reload().arcadeReflexBank == scoreBeforeFailure)
event = "lose"
advance()
assert(session.phase == "result" and session.score == scoreBeforeFailure and reload().arcadeReflexBank == scoreBeforeFailure)
session:start()
assert(entry.chapter == 2 and entry.boss == 5 and entry.seed == seed and entry.score == scoreBeforeFailure)
for _ = 14, 18 do win() end
endChapter()
assert(session.phase == "intermission")
reopenFromDisk()
assert(entry.chapter == 3 and entry.boss == 1 and entry.seed == seed and entry.score == 1800)
for _ = 19, 27 do win() end
assert(reload().arcadeReflexCleared == 26, "The final chapter ending earns the completed run.")
endChapter()
assert(session.phase == "complete" and not session.module and reload().arcadeReflexCleared == 27)
assert(reload().arcadeReflex == 2700 and reload().arcadeCred == 0)
local before = #opens
reopenFromDisk()
assert(session.phase == "complete" and #opens == before and reload().arcadeReflexCleared == 27)
session:draw(platform, { action = "SF", back = "RTN" })
assert(displayed["27 of 27 bosses cleared"] and displayed["SF - Replay from Chapter 1"])

print("PASS Bad Reflex host reads legacy full-campaign packages and migrates only authenticated progress")

pack.segments = nil
pack.reflexCheckpoint = true
local controls = { action = "SF", back = "RTN" }
local action = { x = 0, y = 0, z = 0, action = true }
before = #opens
reopenFromDisk()
assert(session.phase == "chapterClear" and #opens == before and not session.module)
session:draw(platform, controls)
assert(displayed["THE CABINET GOES DARK"] and displayed["SF - Continue"])
advance(action)
assert(session.phase == "standalone" and #opens == before)
session:draw(platform, controls)
assert(displayed["github.com/DefyGravityFPV/bad-reflex"] and displayed["SF - Replay"] and displayed["RTN - Back to bar"])
advance(action)
assert(session.phase == "run" and entry.chapter == 1 and entry.boss == 1 and entry.score == 0 and #opens == before+1)
win()
session:bank()
assert(reload().arcadeReflexCleared == 27 and reload().arcadeReflexBank == 2700,
    "A replay must preserve a completed save from the full cabinet")

for _, checkpoint in ipairs({ false, true }) do
    disk = {}
    save, game.state = Save.new(io, map), Save.defaults(map)
    pack.reflexCheckpoint = checkpoint
    enter()
    assert(session.phase == "run" and entry.checkpoint == checkpoint)
    if checkpoint then
        win()
        reopenFromDisk()
        assert(entry.boss == 2 and entry.score == 100)
    end
    for _ = entry.boss, 9 do win() end
    local held = Save.new(io, map).state
    assert((held and held.arcadeReflexCleared or 0) == (checkpoint and 8 or 0),
        "The cabinet finale must play before its clear is saved")
    before = #opens
    endChapter()
    assert(session.phase == "chapterClear" and session.level == 9 and not session.run and not session.module)
    assert(reload().arcadeReflexCleared == 9 and reload().arcadeReflexBank == 900 and reload().arcadeReflex == 900)
    advance()
    assert(session.phase == "chapterClear" and #opens == before)
    advance(action)
    assert(session.phase == "standalone" and #opens == before)
    reopenFromDisk()
    assert(session.phase == "chapterClear" and #opens == before, "Reopening a completed cabinet must recover the handoff")
end
print("PASS both Bad Reflex exporter generations save Chapter 1, show the two-card handoff, and replay safely")

do
    local now, busyUntil, complete, work = 0, 0, 0, {}
    local native = {
        native = true,
        now = function() return now end,
        arcadeAudioBusy = function() return now < busyUntil end,
        arcadeBackdrop = function()
            assert(now >= busyUntil, "A new backdrop must wait for cabinet audio")
            work[#work+1] = "art"
            return true, true
        end,
        play = function(key, seconds)
            assert(now >= busyUntil, "A new cabinet cue must wait for the previous one")
            work[#work+1], busyUntil = key, now+seconds
        end,
        loadArcade = function()
            return function()
                return { api = 1, id = "bad-reflex", new = function(host)
                    return {
                        step = function()
                            if complete == 0 then
                                complete = 1
                                host.play("clear")
                                host.play("scene-clerk")
                            end
                            return complete, 100*complete, false
                        end,
                        draw = function() host.backdrop("story-clerk") end,
                    }
                end }
            end
        end,
    }
    local fixture = {
        id = "bad-reflex", title = "Bad Reflex", record = "arcadeReflex",
        pack = { file = "main", size = 125, reflexCheckpoint = true, bitmaps = {},
            backdrops = { ["story-clerk"] = "clerk-image" },
            sounds = { clear = "clear-audio", ["scene-clerk"] = "clerk-audio" },
            soundSeconds = { clear = 0.613, ["scene-clerk"] = 1.30 } },
    }
    local pilot = Save.defaults(map)
    local run = assert(Arcade.open({
        state = pilot,
        platform = native,
        checkpoint = function()
            assert(now >= busyUntil, "The previous cue must finish before an authenticated checkpoint")
            work[#work+1] = "save"
            return true
        end,
    }, fixture, 1))
    local neutral = { x = 0, y = 0, z = 0 }
    run:start(true)
    run:advance(neutral, step, 0.08, false)
    assert(table.concat(work, ",") == "save")
    work = {}
    busyUntil = 0.25
    run:advance(neutral, step, 0.08, false)
    run:draw(native, controls)
    assert(pilot.arcadeReflexCleared == 1 and #work == 0)
    now = 0.25
    run:advance(neutral, step, 0.08, false)
    assert(table.concat(work, ",") == "save")
    run:draw(native, controls)
    run:advance(neutral, step, 0.08, false)
    run:draw(native, controls)
    assert(table.concat(work, ",") == "save,clear-audio")
    now = busyUntil
    run:draw(native, controls)
    run:advance(neutral, step, 0.08, false)
    assert(table.concat(work, ",") == "save,clear-audio,art,clerk-audio")
    print("PASS Bad Reflex waits for the previous effect, saves the win, plays clear, paints the next card, then narrates")
end
