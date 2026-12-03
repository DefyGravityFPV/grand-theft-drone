local app, import = assert(loadfile(gtd_bundle))()
local Game, Save, map = import("gameplay.game"), import("engine.save"), import("data.downtown")
local jobs = import("data.expansion").jobs
local definitions = import("data.missions")
local cfg = import("config")
local Camera = import("engine.camera")
local clamp = import("engine.mathx").clamp
local Course = import("gameplay.course")
local Route = import("world.route")
local idle = { x = 0, y = 0, z = 0, yaw = 0 }

local files = { ["gtd-a.sav"] = Save.encode({ story = 5, mallWins = 1, mallBrief = 1, cash = 1500 }, 2, 4) }
local storage = {
    read = function(name) return files[name] end,
    write = function(name, payload) files[name] = payload; return true end,
}

local save = Save.new(storage, map)
local g = Game.new(map, save, app.p, assert(save.state))
g.state.partCert = 1
app.g = g
app:open("play")

local function at(point)
    g.player.x, g.player.y = point[1], point[2]
    g.player.vx, g.player.vy = 0, 0
    g.camera = Camera.new(point[1], point[2], false)
end

local function accept(job)
    if g:resultPending() then g:action() end
    at(map[job.place])
    assert(g:interaction() == "expansion", job.title .. " contact is inaccessible")
    g:action()
    assert(g.dialogue, job.title .. " has no briefing")
    for _ = 1, 24 do
        if not g.dialogue then break end
        g:action()
    end
    assert(not g.dialogue, job.title .. " briefing did not end")
    if job.gates or job.follow then
        assert(g.state.expAccepted & job.bit ~= 0 and g.state.track == definitions.expansionIndex[job])
    else
        assert(g.state.expDone & job.bit ~= 0)
    end
end

local function launch(job)
    if g:resultPending() then g:action() end
    local action = g:primaryAction()
    g:action()
    assert(g.drone.active and g.expansion.run and g.expansion.run.job == job,
        job.title .. " failed to launch: " .. tostring(action) .. " / " .. (g.notice and g.notice.text or "no notice"))
    assert(g.drone.assistHeight)
    if g.vehicleCard then app:playEvent({ action = true }) end
    if app:controlMode() then app:playEvent({ action = true }) end
    assert(g.drone.manualCamera == (job.follow == true or job.freestyle == true))
end

local function aim(dx, dy)
    local angle = math.atan(dy, dx)
    local error = (angle-g.drone.yaw+math.pi)%(2*math.pi)-math.pi
    return clamp(error*2.2, -1, 1)
end

local function flyGates(job, count)
    local gates = map.expansionCourses[job.place]
    local run, d = g.expansion.run, g.drone
    for lap = 1, run.laps do
        for i = 1, count or #gates do
            local gate = gates[i]
            local lead = job.gap and 43 or 12
            local tx, ty = gate[1]+gate[8]*lead, gate[2]+gate[9]*lead
            for _ = 1, 250 do
                if run.lap > lap or run.gate > i then break end
                local yaw = job.freestyle and aim(gate[8], gate[9]) or 0
                local dx, dy = tx-d.x, ty-d.y
                local distance = math.max(48, math.sqrt(dx*dx+dy*dy))
                g:update(cfg.step, { x = dx/distance, y = dy/distance, yaw = yaw })
            end
            assert(run.lap > lap or run.gate > i, job.title .. " L" .. lap .. " checkpoint " .. i .. " could not be flown")
        end
    end
end

local function land()
    g:action()
    for _ = 1, 420 do
        if not g.drone.active then return end
        g:update(cfg.step, idle)
    end
    error("Drone did not return and land")
end

local function shot(name)
    app:draw()
    host.snapshot(name .. ".png")
end

local backHall, house, meadow, follow, pressure, research, betrayal, evidence, freestyle = table.unpack(jobs)
assert(g.state.expAccepted == 0 and g.state.expDone == 0 and g.state.expEvidence == 0)
local _, status, requirement = g.missions:branch(definitions.expansionIndex[meadow])
assert(status == "LOCKED" and requirement == "Five-inch required. $950 at JB's")
g.state.freestyle = 1
assert(g.expansion:requirement(meadow) == "Equip the Five-inch")
assert(g.expansion:district({ x = map.jbHouse[1], y = map.jbHouse[2] }) == "CEDAR HEIGHTS")
assert(g.expansion:district({ x = map.orchardPad[1], y = map.orchardPad[2] }) == "WINDBREAK ORCHARD")
assert(definitions.places.orchardPad == "Windbreak Orchard")
assert(g.expansion:district({ x = map.meadowArena[1], y = map.meadowArena[2] }) == "MEADOW PARK")
assert(g.expansion:district({ x = map.followPad[1], y = map.followPad[2] }) == "FLOODWAY HARBOR")
for _, job in ipairs(jobs) do
    assert(g.space:floor(map[job.place][1], map[job.place][2], 9) == 0, job.title .. " pad is obstructed")
end

accept(house)
assert(g.state.cash == 1600)
shot("25-cedar-heights")
local _, backStatus, backRequirement = g.missions:branch(definitions.expansionIndex[backHall])
assert(backStatus == "LOCKED" and backRequirement == "Finish Leftovers in Patch Alley")
assert(g.expansion:requirement(pressure) == "Finish Leftovers in Patch Alley")
local acceptedBeforeUpdate = assert(Save.decode(Save.encode({
    story = 5, mallWins = 1, mallBrief = 1, expAccepted = backHall.bit,
}, 3, 20), map))
local previousGame = Game.new(map, save, app.p, acceptedBeforeUpdate)
assert(select(2, previousGame.expansion:branch(backHall)) == "ACTIVE", "Legacy briefed runs stay available.")
g.state.foodPaid, g.state.devTalk = 1, 1
accept(backHall)
launch(backHall)
do
    local gates = g.expansion:gates()
    assert(gates.closed and gates.distance > 1200 and g.expansion.run.laps == 2)
    for index in ipairs(gates) do
        local guide = assert(Course.guideFor(g, gates, index), "Every checkpoint must have a readable line.")
        for j = 2, #guide do
            assert(Route.segmentClear(map, guide[j-1], guide[j], 10, g.drone.assistHeight-4),
                "The Back Hall guide must clear the store and garden obstacles.")
        end
    end
end
flyGates(backHall, 4)
shot("red-tag-back-line")
flyGates(backHall)
assert(g.expansion.run.finished and g:mission().signal == "expansionLand" and not g.drone.linkWarned)
land()
assert(g.state.expDone & backHall.bit ~= 0 and not g.reward.data.cash and g.reward.data.bonusSubs == 100
    and g.reward.data.published)
print("PASS Vega's Leftovers unlock, legacy accepted job, wide exterior loop and full clip")
g.state.equipped = 3
accept(meadow)
assert(g.state.range == 0)
launch(meadow)
shot("26-meadow-field")
flyGates(meadow)
assert(g.expansion.run.laps == 3 and g.expansion.run.finished)
assert(not g.drone.linkWarned, "Stock Five-inch should have clean reception on the Meadow course.")
land()
assert(g.state.expDone & meadow.bit ~= 0 and not g.reward.data.cash and g.state.meadowBest > 0)
assert(select(2, g.expansion:branch(meadow)) == "REPLAY")
print("PASS expansions, JB's house, guerrilla whoop and three-lap Five-inch Meadow race")

g.state.cine, g.state.equipped = 1, 2
accept(follow)
launch(follow)
local d, car, firstX, firstY = g.drone, g.expansion:vehicle(), g.expansion.car.x, g.expansion.car.y
local function pursue(yaw)
    g:update(cfg.step, { x = clamp((car.x-31-d.x)/42, -1, 1), y = clamp((car.y-d.y)/42, -1, 1), yaw = yaw })
end
d.yaw = math.pi
for _ = 1, 50 do pursue(0) end
assert(not g.expansion.run.captured and g.expansion.run.framed < 1)
local surveyX, surveyY = d.x, d.y
d.x, d.y = car.x, car.y
g.expansion:updateFollow(g, g.expansion.run, cfg.step)
assert(d.active and g.expansion.run.objective.text == "Back off to fit the car in frame.",
    "Flying over the car breaks framing without a collision")
d.x, d.y = surveyX, surveyY
local testRoot = debug.getinfo(1, "S").source:sub(2):match("^(.*[/\\])")
local filmPilot = assert(loadfile(testRoot .. "film_pilot.lua"))()
local showingFollow = false
filmPilot.follow(g.expansion.run, d, car, function(input, frames)
    for _ = 1, frames do g:update(cfg.step, input) end
end, function(run)
    if not showingFollow and run.framed >= 0.8 then
        showingFollow = true
        shot("27-waterfront-follow-shot")
    end
end)
assert(car.x ~= firstX or car.y ~= firstY)
assert(g.expansion.run.captured and g.expansion.run.objective.completed == 3 and g.expansion.run.time >= 25,
    "Moving follow must sustain three takes through the quay turns")
local rollingTime = g.expansion.run.time
assert(showingFollow)
land()
assert(g.state.expDone & follow.bit ~= 0 and g.reward.data.cash == 430)
print(string.format("PASS Rolling Take frames 3 takes at 5 Hz stick changes in %.1fs and pays on landing", rollingTime))

g.state.equipped = 1
local loaner = import("data.rc")
assert(g.expansion:requirement(pressure) == "Finish Borrowed Gear with Spider")
g.state.borrowedGear = loaner.borrowedComplete
accept(pressure)
local function rejectEntry(input, hint)
    launch(pressure)
    local run, drone = g.expansion.run, g.drone
    local entry = run.gates[1]
    for _ = 1, 140 do
        local dx, dy = entry[1]+entry[8]*43-drone.x, entry[2]+entry[9]*43-drone.y
        local left = (entry[1]-drone.x)*entry[8]+(entry[2]-drone.y)*entry[9]
        local divisor = math.max(48, math.sqrt(dx*dx+dy*dy))
        local pace, yaw = input(left)
        g:update(cfg.step, { x = pace*dx/divisor, y = pace*dy/divisor, yaw = yaw or aim(entry[8], entry[9]) })
        if run.gapRetry then break end
    end
    assert(run.gapRetry and run.gate == 1 and not run.gapOpened and not run.riskTime
        and run.objective.point == run.gapSetup and run.objective.text == hint, run.objective.text)
    land()
    assert(g.state.expDone & pressure.bit == 0)
end

rejectEntry(function() return 0.45 end, "Too slow. Back up and build speed.")
rejectEntry(function(left) return left > 27 and 0.45 or 1 end, "Run-up too short. Back up to the mark.")
rejectEntry(function() return 1, -1 end, "Camera off line. Aim through the opening.")
print("PASS One More Take rejects slow, last-second and off-camera approaches without starting FAA pressure")
launch(pressure)
flyGates(pressure, 1)
assert(g.expansion:status() == 1)
shot("parking-deck-gap")
for _ = 1, 430 do g:update(cfg.step, idle) end
local heat, caption = g.expansion:status()
assert(heat == 4 and caption == "LAND ORDER" and g:mission().gate == nil)
land()
assert(g.state.expDone & pressure.bit == 0, "A parked quad after the first mark cannot bank the gap.")
launch(pressure)
flyGates(pressure)
assert(g.expansion.run.finished and not g.clip:publishable(), "The mission clip must exercise the short-take rule.")
land()
assert(g.state.expDone & pressure.bit ~= 0 and not g.reward.data.cash and g.reward.data.bonusSubs == 360
    and g.reward.data.published)
print("PASS FAA stop order rejects a stalled gap take and publishes a completed filmed pass under ten seconds")

assert(g.expansion:requirement(research) == "Finish Off the Books")
g.state.recordsJob = 3
accept(research)
launch(research)
assert(g.drone.endurance > g:spec().battery)
flyGates(research)
land()
assert(g.state.expDone & research.bit ~= 0)
accept(betrayal)
launch(betrayal)
flyGates(betrayal)
heat, caption = g.expansion:status()
assert(heat == 5 and caption == "AIRSPACE CLOSED")
land()
assert(g.state.expEvidence == 2 and g.state.expDone & betrayal.bit ~= 0)
accept(evidence)
shot("28-floodway-harbor")
local restored = assert(Save.new(storage, map).state)
assert(restored.expDone == 255 and restored.expAccepted == 0 and restored.expEvidence == 2)
assert(g.reward.data.cash == 650 and g.state.introduced >= 524288)
print("PASS Mina's prototype, Calder's closure, recorded accusation and persistent ending payout")

g.state.equipped = 3
accept(freestyle)
launch(freestyle)
local run, drone = g.expansion.run, g.drone
local feature = run.gates[1]
assert(run.gates.natural and g:mission().text == "Clear the split timbers")
drone.yaw = math.atan(-feature[9], -feature[8])
for _ = 1, 190 do
    local tx, ty = feature[1]+feature[8]*12, feature[2]+feature[9]*12
    g:update(cfg.step, { x = clamp((tx-drone.x)/32, -1, 1), y = clamp((ty-drone.y)/32, -1, 1), yaw = 0 })
    if g:mission().text == "Aim down the gap. Loop back for another pass." then break end
end
assert(run.gate == 1 and g:mission().text == "Aim down the gap. Loop back for another pass.")
assert(g.clip.gateCount == 0, "A badly framed feature must not score in the clip.")
for _ = 1, 70 do
    local tx, ty = feature[1]-feature[8]*45, feature[2]-feature[9]*45
    g:update(cfg.step, { x = clamp((tx-drone.x)/32, -1, 1), y = clamp((ty-drone.y)/32, -1, 1),
        yaw = aim(feature[8], feature[9]) })
end
shot("39-slatewash-freestyle")
flyGates(freestyle)
assert(g.clip.gateCount == #run.gates)
land()
assert(g.state.expDone & freestyle.bit ~= 0 and not g.reward.data.cash and g.reward.data.bonusSubs == 290)
assert(Save.new(storage, map).state.expDone & freestyle.bit ~= 0)
print("PASS natural Five-inch freestyle, wrong-heading rejection, successful retry and persisted completion")

local ridge = definitions.branches[definitions.expansionByPlace.ridgeSurf].expansion
g.state.range = 1
assert(g.expansion:requirement(ridge):find("VTX +2", 1, true))
g.state.range = 2
accept(ridge)
launch(ridge)
local link = g.drone.range
assert(link == 640 and g.expansion.run.gates.natural)
local far = map.expansionCourses.ridgeSurf[5]
local dx, dy = far[1]-g.player.x, far[2]-g.player.y
local distance = math.sqrt(dx*dx+dy*dy)
assert(distance > 0.93*(link-55) and distance < 0.93*link)
flyGates(ridge)
land()
assert(g.state.expDone & ridge.bit ~= 0 and g.reward.data.bonusSubs == 440)
assert(Save.new(storage, map).state.expDone & ridge.bit ~= 0)
print("PASS Slatewash Ridge Surf gates the real Five-inch VTX range and saves a full camera-aligned run")

-- Load a second copy of the Windows package with unpublished jobs and map points
-- injected before the normal data registry, course setup, and save loader run.
local input = assert(io.open(gtd_bundle, "rb"))
local packaged = input:read("*a")
input:close()
local fixture = [=[
local loadCampaign, loadMap = factories["data.campaign"], factories["data.downtown"]
factories["data.campaign"] = function(require)
    local campaign = loadCampaign(require)
    local function add(id, title, gates)
        local place = "test." .. id
        local job = { id = id, place = place, title = title, person = "kitmarin", style = 3,
            briefing = { { "kitmarin", "Your next job is ready." } }, contact = title,
            action = "Talk to Kit", gates = gates, cash = 40 }
        campaign.places[#campaign.places+1] = { place, title }
        campaign.jobs[#campaign.jobs+1] = job
        return job
    end
    add("harbor.brief", "Survey briefing").prerequisite = campaign.bits.golf
    add("harbor.guide", "Find the harbor guide")
    add("harbor.scout", "Scout the slipway")
    local trial = add("harbor.trial", "Harbor trial", true)
    trial.sealed, trial.drone = true, 1
    trial.requiresIds, trial.unlockText = { "harbor.brief" }, "Finish the survey briefing"
    trial.anyIds, trial.anyText = { "harbor.guide", "harbor.scout" }, "Find the guide or scout the slipway"
    trial.race, trial.best, trial.goldSeconds = true, "golfBest", 90
    return campaign
end
factories["data.downtown"] = function(require)
    local map = loadMap(require)
    map["test.harbor.brief"], map["test.harbor.guide"], map["test.harbor.scout"] =
        map.spawn, map.lipoPlus, map.pastaSupply
    local x, y = map.meadowArena[1]+240, map.meadowArena[2]-90
    map["test.harbor.trial"] = { x, y }
    map.expansionCourses["test.harbor.trial"] = {
        { x+40, y-30, 26, 22, 15, 13, 42 }, { x+77, y+4, 26, 22, 15, 13, 42 },
        { x+32, y+49, 26, 22, 15, 13, 42 }, { x-10, y+12, 26, 22, 15, 13, 42 },
    }
    return map
end
return import("entry.desktop"), import
]=]
local suffix = 'return import%("entry%.desktop"%), import%s*$'
local withFixture, replaced = packaged:gsub(suffix, function() return fixture end)
assert(replaced == 1, "Expansion fixture requires the packaged Windows bundle")
local draftApp, draftImport = assert(load(withFixture, "@expansion-fixture", "t", setmetatable({}, { __index = _G })))()
local originalBranches = #definitions.branches
local originalMask = import("data.expansion").jobMask
app, import, g = draftApp, draftImport, nil
Game, Save, map = import("gameplay.game"), import("engine.save"), import("data.downtown")
definitions = import("data.missions")
local drafts = import("data.expansion")
local Progress = import("engine.content_progress")
local History = import("gameplay.mission_history")
local brief, guide, trial = drafts.byId["harbor.brief"], drafts.byId["harbor.guide"], drafts.byId["harbor.trial"]
local trialIndex = definitions.expansionById[trial.id]
assert(drafts.jobMask == originalMask and trialIndex == originalBranches+4)
for _, id in ipairs({ "harbor.brief", "harbor.guide", "harbor.scout", "harbor.trial" }) do
    assert(not drafts.byId[id].bit and definitions.expansionById[id] > originalBranches)
end

local legacyBit = import("data.campaign").bits.golf
files = { ["gtd-a.sav"] = Save.encode({ story = 5, whoop = 1, cash = 300 }, 2, 4) }
local function resume()
    local loaded = Save.new(storage, map)
    g = Game.new(map, loaded, app.p, assert(loaded.state))
    app.g = g
    app:open("play")
end

local function briefing(job)
    if g:resultPending() then g:action() end
    at(map[job.place])
    local key, _, contact = g:interaction()
    assert(key == "expansion" and contact == job, "Expected contact for " .. job.title)
    g:action()
    for _ = 1, 24 do
        if not g.dialogue then break end
        g:action()
    end
    assert(not g.dialogue, "Unfinished briefing for " .. job.title)
end

resume()
assert(g.expansion:requirement(brief) and not g:locationKnown(trial.place))
g.state.expDone = legacyBit
assert(select(3, g.missions:branch(trialIndex)) == trial.unlockText)
for i = 1, 36 do assert(Progress.finish(g.state, "fixture.clear" .. i)) end
briefing(brief)
assert(select(3, g.missions:branch(trialIndex)) == trial.anyText and not g:locationKnown(trial.place))
briefing(guide)
assert(g:locationKnown(trial.place) and select(2, g.missions:branch(trialIndex)) == "AVAILABLE")

-- A full store prevents new payout-bearing jobs or flights from starting.
local beforeFill = g.state.contentProgress
g.state.contentProgress = {}
for key, status in pairs(beforeFill) do g.state.contentProgress[key] = status end
for i = 1, 100 do
    if not Progress.finish(g.state, "fixture.fill" .. string.rep("x", 34) .. i) then break end
end
for i = 1, 100 do
    if not Progress.finish(g.state, "t" .. i) then break end
end
assert(not Progress.canRecord(g.state, trial.progressKey))
assert(select(2, g.missions:branch(trialIndex)) == "LOCKED" and not g:locationKnown(trial.place))
g.state.contentProgress = beforeFill

briefing(trial)
assert(g.state.track == trialIndex and Progress.accepted(g.state, trial.progressKey))
local wallet = g.state.cash
resume()
assert(g.state.track == trialIndex and Progress.accepted(g.state, trial.progressKey))
assert(Progress.complete(g.state, "fixture.clear36") and g.state.expDone == legacyBit)
at(map[trial.place])
launch(trial)
flyGates(trial)
land()
assert(g.state.cash == wallet+trial.cash and Progress.complete(g.state, trial.progressKey))
assert(not Progress.accepted(g.state, trial.progressKey) and g.state.expAccepted == 0 and g.state.expDone == legacyBit)
assert(History.completed(g.state, History.idForBranch(trialIndex)))
resume()
assert(g.state.cash == wallet+trial.cash and Progress.complete(g.state, trial.progressKey))
assert(select(2, g.missions:branch(trialIndex)) == "REPLAY")
at(map[trial.place])
launch(trial)
flyGates(trial)
land()
assert(g.state.cash == wallet+trial.cash and g.state.expDone == legacyBit)
print("PASS keyed expansion requires earned leads, survives reload beyond 32 entries, and pays only the first clear")
