local app, import = assert(loadfile(gtd_bundle))()
local Clips = import("gameplay.clips")
local Game = import("gameplay.game")
local Save = import("engine.save")
local Space = import("engine.collision")
local map = import("data.downtown")
local step = import("config").step
local idle = { x = 0, y = 0, z = 0, yaw = 0 }

local files = {}
local storage = {
    read = function(name) return files[name] end,
    write = function(name, payload) files[name] = payload; return true end,
}
local platform = { play = function() end, haptic = function() end }

local legacy = Save.encode({ story = 4, inside = 1, x = 123, y = 146, subs = 7 }, 20, 2)
files["gtd-a.sav"] = legacy
local save = Save.new(storage, map)
local g = Game.new(map, save, platform, assert(save.state))
assert(g.state.clips == 0 and g.state.bestRadness == 0)

-- An accidental takeoff returns a full pack without a video. The lesson still needs the gates.
g:launch()
g:returnDrone()
for _ = 1, 90 do g:update(step, idle) end
assert(not g.drone.active and g.state.clips == 0 and g.state.subs == 7 and not g.reward)
assert(g.drone.battery == 1 and g.state.story == 4)

g:launch()
for _ = 1, 299 do g:update(step, idle) end
assert(g.clip.duration < 10 and not g.clip:publishable())
g:returnDrone()
for _ = 1, 90 do g:update(step, idle) end
assert(not g.drone.active and g.state.clips == 0 and not g.reward, "Auto-return does not pad the footage time.")

-- Repeated team gate signals only score once per gate, and a crash pays once.
g.state.story = 5
g:transition(false)
g:launch()
for _ = 1, 300 do g:update(step, idle) end
assert(g.clip:publishable(), "Exactly ten seconds can publish.")
g.bus:emit("teamGate", 1)
g.bus:emit("teamGate", 1)
g.bus:emit("teamGate", 2)
assert(g.clip.gateCount == 2)
g.bus:emit("impact", 13)
g.drone.battery = 0.000001
g:update(step, idle)
assert(not g.drone.active and g.state.clips == 1 and g.reward.data.label == "Crash reel")
assert(g.state.cash == 38 and g.reward.data.repair == 12 and g.reward.data.radness == 3)
assert(not g:publishClip("crashed") and g.state.clips == 1)
local recovered = assert(Save.new(storage, map).state)
assert(recovered.clips == 1 and recovered.qualifyingClips == 0 and recovered.bestRadness == 0 and recovered.subs == 7)

-- Closing through the regular app path publishes and saves the interrupted clip.
app.g = g
g:launch()
for _ = 1, 300 do g:update(step, idle) end
g.bus:emit("teamGate", 1)
g.bus:emit("teamGate", 2)
g.bus:emit("teamGate", 3)
app:close()
assert(not g.drone.active and not g:finishFlight())
local closed = assert(Save.new(storage, map).state)
assert(closed.clips == 2 and closed.qualifyingClips == 0 and closed.bestRadness == 0 and closed.subs == recovered.subs)
assert(g.reward.data.label == "Cut short" and g.reward.data.landing == 0)
print("PASS 10-second video threshold, auto-return excluded, eligible crash and exit clips persist")

do
    local disk = {}
    local io = { read = function(name) return disk[name] end,
        write = function(name, value) disk[name] = value; return true end }
    local state = Save.defaults(map)
    state.story, state.whoop, state.inside, state.mallBrief = 5, 1, 2, 1
    state.x, state.y = table.unpack(map.mallInterior.entry)
    local save = Save.new(io, map)
    assert(save:write(state))
    local race = Game.new(map, save, platform, state)
    race.player.x, race.player.y = table.unpack(map.mallInterior.pad)
    race:launch()
    assert(race.mall.run and race.drone.active)
    race.mall.run.gate, race.mall.run.time, race.clip.duration = 3, 12, 12

    -- Simulate switching off without invoking the app, then powering back up.
    local checkpoint = Save.new(io, map)
    local restarted = Game.new(map, checkpoint, platform, assert(checkpoint.state))
    assert(not restarted.drone.active and not restarted.mall.run and restarted.state.mallBrief == 1)
    assert(restarted.player.x == map.mallInterior.pad[1] and restarted.player.y == map.mallInterior.pad[2])
    restarted:launch()
    assert(restarted.mall.run.gate == 1 and restarted.mall.run.time == 0 and restarted.drone.battery == 1)

    race:finishFlight()
    assert(not race.mall.run and not race.clip and not race.reward and state.clips == 0 and state.mallWins == 0)
    assert(race:checkpoint())
    assert(Save.new(io, map).state.clips == 0)
    print("PASS interrupted timed flights restart at the grounded launch checkpoint without an unfinished reward")
end

-- The same accepted gate volume scores in free practice, without awarding the spawn volume.
local gate = map.interior.gates[1]
local drone = { x = gate[1], y = gate[2], z = gate[3], vx = 70, vy = 0,
    vz = 0, yawRate = 0, speed = 124 }
local clip = Clips.new(drone, map.interior.gates)
local inside = Space.new(map.interior)
assert(not clip:sample(drone, inside, step))
drone.x = gate[1]-gate[4]-10
assert(not clip:sample(drone, inside, step))
drone.x = gate[1]
assert(clip:sample(drone, inside, step))
assert(not clip:sample(drone, inside, step) and clip.gateCount == 1)
assert(clip:result("landed").radness > clip:result("interrupted").radness)
print("PASS indoor free-flight gate volume and once-per-flight scoring")

-- Ordinary flight is worth less than qualifying shots around different scenery.
local outside = Space.new(map)
local leftWall, rightWall = map.buildings[1], map.buildings[2]
drone.x, drone.y, drone.z, drone.vx, drone.vy = (leftWall.x+leftWall.w+rightWall.x)*0.5, rightWall.y+120, 25, 0, -70
local streets = Clips.new(drone)
for _ = 1, 20 do streets:sample(drone, outside, step) end
drone.vy = 70
for _ = 1, 20 do streets:sample(drone, outside, step) end
assert(streets.gaps == 1 and streets.skims == 0)
drone.x, drone.z = rightWall.x+36, rightWall.h+5
for _ = 1, 20 do streets:sample(drone, outside, step) end
assert(streets.gaps == 1 and streets.skims == 1)
local polished = streets:result("landed")
assert(polished.line == 30 and polished.landing == 15)
assert(polished.subscribers > clip:result("landed").subscribers)
print("PASS flight scores reward clean, distinct gaps and roof skims")

g:launch()
for i = 1, 3 do g.bus:emit("teamGate", i) end
for _ = 1, 300 do g:update(step, idle) end
for _ = 1, 60 do g:update(step, { x = 0.75, y = 0, z = 0.1, yaw = 0.38 }) end
g:returnDrone()
for _ = 1, 300 do
    if not g.drone.active then break end
    g:update(step, idle)
end
assert(g.state.clips == 3 and g.reward.data.label == "Gate run" and g.reward.data.landing == 15)
assert(g.reward.data.radness > 0 and g.reward.data.subscribers == 0 and g.state.qualifyingClips == 0)

do
    local standings = {}
    local disk = {
        read = function(name) return standings[name] end,
        write = function(name, value) standings[name] = value; return true end,
        saveEntropy = function() return string.rep("ba", 32) end,
    }
    local pilot = Save.defaults(map)
    pilot.story, pilot.whoop, pilot.x, pilot.y = 5, 1, 400, 400
    assert(Save.new(disk, map):write(pilot))
    local function reopen()
        local loaded = Save.new(disk, map)
        return Game.new(map, loaded, platform, assert(loaded.state))
    end
    local function land(game)
        game:returnDrone()
        for _ = 1, 360 do
            if not game.drone.active then break end
            game:update(step, idle)
        end
        assert(not game.drone.active and game.reward and game.reward.data.published)
        return game.reward.data
    end
    local function film(game, point, gates, sequence)
        game.player.x, game.player.y = point[1], point[2]
        game:launch()
        assert(game.drone.active and game.clip.freeFlight and game.clip.flightSpots)
        for _, index in ipairs(sequence) do
            local mark = gates[index]
            for _ = 1, 130 do
                local dx, dy = mark[1]-game.drone.x, mark[2]-game.drone.y
                local distance = math.sqrt(dx*dx+dy*dy)
                if distance < 9 then break end
                local scale = math.max(18, distance)
                game:update(step, { x = dx/scale, y = dy/scale, z = 0, yaw = 0 })
            end
        end
        assert(game.clip.impacts == 0 and game.clip:publishable() and not game.drone.returning)
        return land(game)
    end

    local roaming = reopen()
    roaming:launch()
    assert(roaming.drone.active and roaming.clip.freeFlight)
    for _ = 1, 299 do roaming:update(step, idle) end
    roaming:returnDrone()
    for _ = 1, 90 do
        if not roaming.drone.active then break end
        roaming:update(step, idle)
    end
    assert(not roaming.drone.active and not roaming.reward and roaming.state.clips == 0)
    assert(roaming.notice.text == "Clip skipped. Fly 10 seconds before returning.")

    roaming:launch()
    for _ = 1, 299 do roaming:update(step, idle) end
    local emergencyClip, seconds = roaming.clip, roaming.clip.duration
    roaming.drone.battery = 0.11
    roaming:update(step, idle)
    assert(roaming.drone.returning and emergencyClip.duration == seconds,
        "The step that begins battery auto-return does not count as piloted time.")
    for _ = 1, 90 do
        if not roaming.drone.active then break end
        roaming:update(step, idle)
    end
    assert(not roaming.drone.active and not roaming.reward and roaming.state.clips == 0)
    assert(roaming.notice.text == "Clip skipped. Fly 10 seconds before returning.")

    local crashed = Game.new(map, Save.new(disk, map, 2), platform, pilot)
    crashed:launch()
    crashed.drone.battery = 0.000001
    crashed:update(step, idle)
    assert(not crashed.drone.active and not crashed.reward and crashed.state.clips == 0)
    assert(string.find(crashed.notice.text, "-$12", 1, true)
        and crashed.notice.detail == "Clip skipped. Fly 10 seconds before returning.",
        "An unpublished crash explains the short clip and preserves the repair fee.")
    assert(crashed.state.cash == 38 and Save.new(disk, map, 2).state.cash == 38)

    roaming:launch()
    for tick = 1, 420 do
        roaming:update(step, { x = tick//45%2 == 0 and -1 or 1, y = 0, z = 0, yaw = 0 })
    end
    roaming.bus:emit("flightLink", false)
    assert(roaming.notice and roaming.notice.flightStatus)
    local practice = land(roaming)
    assert(practice.subscribers == 0 and roaming.state.qualifyingClips == 0 and not practice.flightSpot)
    assert(not roaming.notice and roaming.state.clips == 1,
        "A stale link warning must leave room for the posted-video result on landing.")
    assert(practice.audienceHint == "Film 3 landmarks at one spot or clear 2 gates, gaps, or roof skims.")

    local park = { 1, 2, 3, 4, 5, 6, 1, 2, 3, 4, 5, 6, 1 }
    local skate = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 2, 3, 4 }
    local harbor = { 1, 2, 3, 8, 9, 1, 2, 3, 8, 9 }
    local parkPost = film(roaming, map.parkFlightPad, map.parkCourse, park)
    assert(parkPost.flightSpot == "Park Practice Field" and parkPost.subscribers > 0 and parkPost.views > practice.views)
    assert(roaming.state.qualifyingClips == 1 and roaming.state.clipParkBest == parkPost.subscribers)
    local skatePost = film(roaming, map.skatePark, map.expansionCourses.skateReel, skate)
    assert(skatePost.flightSpot == "East Ridge Skate Plaza" and skatePost.subscribers > 0)
    local harborPost = film(roaming, { 3240, 2395 }, map.expansionCourses.creekReel, harbor)
    assert(harborPost.flightSpot == "Breakwater Overlook" and harborPost.subscribers > 0)

    local before = roaming.state.subs
    roaming = reopen()
    local replay = film(roaming, map.parkFlightPad, map.parkCourse, park)
    assert(replay.subscribers == 0 and replay.views < parkPost.views and replay.repeatSpot)
    assert(replay.audienceHint == "You've flown here. Beat your best or move on.")
    assert(roaming.state.subs == before and roaming.state.qualifyingClips == 3)
    assert(roaming.state.clipSkateBest == skatePost.subscribers and roaming.state.clipHarborBest == harborPost.subscribers)
    assert(roaming.state.cash == 50, "Free-flight footage never pays cash.")
    local jokes = import("data.content").spiderRepeatClips
    local queued = assert(roaming.clipShoutout)
    local wait = queued.at-roaming.elapsed
    assert(queued.repeatSpot and queued.text == jokes[1] and wait >= 10 and wait <= 30)
    for _ = 1, math.ceil(wait/step)+2 do roaming:update(step, idle) end
    assert(roaming.stream and roaming.stream.shoutout and roaming.stream.text == jokes[1] and not roaming:resultPending())
    assert(film(roaming, map.parkFlightPad, map.parkCourse, park).repeatSpot and not roaming.clipShoutout)
    for _ = 1, math.ceil(90/step) do roaming:update(step, idle) end
    assert(film(roaming, map.parkFlightPad, map.parkCourse, park).repeatSpot)
    assert(roaming.clipShoutout and roaming.clipShoutout.text == jokes[2])
    local fresh = Clips.new(roaming.drone)
    roaming:queueClipShoutout(fresh, { radness = 95 }, true)
    assert(roaming.clipShoutout.text == fresh:shoutout() and not roaming.clipShoutout.repeatSpot)
    print("PASS three real filming spots, saved repeat notice, and paced Spider jokes that yield to a standout clip")
end

do
    local state = Save.defaults(map)
    state.story, state.whoop, state.x, state.y, state.density = 3, 1, 400, 990, 0
    local bulletin = Game.new(map, nil, platform, state)
    local topics = import("data.content").spiderVideoNews
    local function wait(seconds)
        for _ = 1, math.floor(seconds/step+0.5) do bulletin:update(step, idle) end
    end
    wait(56)
    assert(not bulletin.stream and bulletin.spiderVideoRemaining == 55,
        "Spider's video announcements begin after the first drone handoff.")

    state.story = 5
    wait(54)
    assert(not bulletin.stream)
    bulletin:note("Mission status")
    wait(2)
    assert(bulletin.notice and not bulletin.stream)
    bulletin.notice = nil
    bulletin.clipShoutout = { at = bulletin.elapsed+0.5, text = "Clip shout-out" }
    wait(2)
    assert(bulletin.stream.text == "Clip shout-out")
    wait(4.1)
    assert(not bulletin.stream)
    bulletin.reward = { modal = false, left = 2 }
    wait(1)
    assert(bulletin.reward and not bulletin.stream)
    wait(3)
    assert(bulletin.stream and bulletin.stream.shoutout and bulletin.stream.text == topics[1])
    assert(state.clips == 0 and state.subs == 0 and state.cash == 50,
        "The bulletin must stay separate from the player's uploads and rewards.")

    wait(118)
    assert(not bulletin.stream, "Give Spider a quiet stretch before another upload announcement.")
    wait(7)
    assert(bulletin.stream and bulletin.stream.text == topics[2])

    local seen = { [topics[1]] = true, [topics[2]] = true }
    assert(topics[1] ~= topics[2])
    local function nextTopic()
        bulletin.stream = nil
        bulletin:tickSpiderVideoNews(120)
        assert(bulletin.stream and bulletin.stream.shoutout)
        return bulletin.stream.text
    end
    for i = 3, #topics do
        local topic = nextTopic()
        assert(topic == topics[i] and not seen[topic], "The bulletin should cycle through every video before repeating.")
        seen[topic] = true
    end
    local workshop, pilots = 0, 0
    for topic in pairs(seen) do
        if topic:find("JB", 1, true) then workshop = workshop+1 else pilots = pilots+1 end
    end
    assert(workshop >= 4 and pilots >= 2, "The bulletin should cover JB's workshop and other pilots' flying.")
    assert(nextTopic() == topics[1], "The bulletin should loop after covering all videos.")
    print("PASS Spider toasts follow JB's handoff, yield to player clips and rewards, and rotate all videos")
end
