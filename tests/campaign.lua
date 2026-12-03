local app, import = assert(loadfile(gtd_bundle))()
local Game, Save = import("gameplay.game"), import("engine.save")
local Camera, map = import("engine.camera"), import("data.downtown")
local Campaign, Career = import("data.campaign"), import("gameplay.career")
local definitions, cfg = import("data.missions"), import("config")
local Course = import("gameplay.course")
local Flight = import("gameplay.flight")
local Route = import("world.route")
local clamp = import("engine.mathx").clamp
local testRoot = debug.getinfo(1, "S").source:sub(2):match("^(.*[/\\])")
local filmPilot = assert(loadfile(testRoot .. "film_pilot.lua"))()
local idle = { x = 0, y = 0, z = 0, yaw = 0 }
local disk = {}
local storage = {
    read = function(name) return disk[name] end,
    write = function(name, value) disk[name] = value; return true end,
}
local legacy = Save.encode({ story = 5, cash = 2800, cine = 1, freestyle = 1,
    expDone = 2 | 128, mallBrief = 1, mallWins = 1, wear = 19, battery = 1 }, 33, 10)
disk["gtd-a.sav"] = legacy
local save = Save.new(storage, map)
local s = assert(save.state)
assert(s.whoopBattery == 1 and s.cineBattery == 1 and s.freestyleBattery == 1)
assert(s.whoopWear == 19 and s.cineWear == 0 and s.freestyleWear == 0)
assert(s.stormVisit == 0 and s.recordsJob == 0)
s.stormVisit = 2
s.partCert = 1
local g = Game.new(map, save, app.p, s)
app.g = g
app:open("play")
local jobs = {}
for _, job in ipairs(Campaign.jobs) do jobs[job.place] = job end
for _, gates in ipairs({ map.interior.gates, map.mallInterior.gates, map.teamCourse.gates,
    map.expansionCourses.jbInvitational, map.rcTracks.rcCar.gates, map.rcTracks.rcSprint.gates }) do
    assert(gates.closed and gates.curves and next(gates.curves))
    for i, curve in pairs(gates.curves) do
        local gate = gates[i]
        local x, y = Course.curve(curve, 0.35)
        local u, v = Course.curve(curve, 0.65)
        assert((u-x)*gate[8]+(v-y)*gate[9] > math.sqrt((u-x)^2+(v-y)^2)*0.98,
            "A checkpoint faces across its own approach")
    end
end

do
    local gates = map.expansionCourses.jbInvitational
    local gate = gates[1]
    local x, y = gate[1], gate[2]
    local height = Course.height(gates, 1)
    local fence = g.space.rails[1]
    assert(gate[11] == "fence" and not gates.curves[1] and height < Course.height(gates, 2),
        "Invitational aim must drop into the bottom opening before returning to the race line")
    assert(gate[7]+2 <= fence.rails[1] and fence.cagePole > 0)
    assert(not g.space:blocked(x, y, height-2, 5) and not g.space:blocked(x, y, 2, 5),
        "There is no rail across the bottom opening")
    for _, rail in ipairs(fence.rails) do
        assert(g.space:blocked(x, y, rail-2, 5), "Both remaining rails should stop the quad")
    end
    assert(g.space:blocked(x, fence.y, height-2, 5), "The posts remain solid beside the opening")
    local flight = { drone = { lastX = x-8, lastY = y, x = x+8, y = y, z = height },
        note = function() end, sound = function() end }
    assert(Course.raceCrossed(flight, gate), "The assisted line must score the gap")
    flight.drone.z = 4
    assert(Course.raceCrossed(flight, gate), "Skimming grass through the bottom opening should score")
    flight.drone.z = 48
    assert(not Course.raceCrossed(flight, gate), "Flying over the fence must not score the gap")
    print("PASS Cedar Heights birdcage fence gap physically clears underneath and scores only in the opening")
end

do
    local driveway = map.jbYard.drive
    local road = map.horizontal[2]
    local target = map.jbHouse
    local turnoff = driveway[1]
    assert(g.rideSurface:contains(turnoff[1], turnoff[2]), "The dirt driveway meets the paved road")
    local ride = Route.ride(g.space, g.rideSurface, turnoff[1]-120, road[1], target[1], target[2])
    local curb = assert(ride)[#ride]
    assert(math.abs(curb.x-driveway[2][1]) < 14 and math.abs(curb.y-driveway[2][2]) < 8,
        "House Call and Parts Courier should dismount at the driveway entrance")
    assert(Route.segmentClear(map, curb, { x = target[1], y = target[2] }, 6),
        "The driveway leaves a clear walk to JB's handoff")
    local finish = map.expansionCourses.jbInvitational[#map.expansionCourses.jbInvitational]
    assert(finish[1] == driveway[2][1] and finish[2] == driveway[2][2], "The race finish is on the driveway")
end

local function go(key)
    local p, point = g.player, map[key]
    p.x, p.y, p.vx, p.vy = point[1], point[2], 0, 0
    g.camera = Camera.new(p.x, p.y, false)
    assert(g.space:floor(p.x, p.y, 9) == 0, key .. " blocked on foot")
end

local function shot(name)
    app:draw()
    host.snapshot(name .. ".png")
end

local function talk(job)
    if g:resultPending() then g:action() end
    go(job.place)
    local key, _, contact = g:primaryAction()
    assert(key == "expansion" and contact == job, job.title .. " contact not reachable")
    g:action()
    for _ = 1, 32 do
        if not g.dialogue then return end
        g:action()
    end
    error("Dialogue did not finish for " .. job.title)
end

local function launch(job)
    if g:resultPending() then g:action() end
    g:garage(job.drone or 1)
    if s.expDone & job.bit == 0 and s.expAccepted & job.bit == 0 then talk(job)
    else go(job.place) end
    g:action()
    local run = g.expansion.run
    assert(run and run.job == job and g.drone.active, job.title .. " didn't launch")
    if g.drone.spec.id == "whoop" and run.gates then
        for i, gate in ipairs(run.gates) do
            local distance = math.sqrt((gate[1]-g.player.x)^2+(gate[2]-g.player.y)^2)
            assert(1-distance/g.drone.range > Flight.linkCaution,
                string.format("%s has insufficient Tiny Whoop signal at gate %d", job.title, i))
        end
    end
    for _ = 1, 3 do
        if not (g.vehicleCard or app:controlMode()) then break end
        app:playEvent({ action = true })
    end
    return run
end

local function land()
    if g.drone.active and not g.drone.returning then g:action() end
    for _ = 1, 630 do
        if not g.drone.active then return end
        g:update(cfg.step, idle)
    end
    error("Auto-return did not land")
end

local function tick(input, frames)
    for _ = 1, frames do g:update(cfg.step, input) end
end

local function control(tx, ty, cameraX, cameraY, pace, braking)
    local d = g.drone
    local dx, dy = tx-d.x, ty-d.y
    local distance = math.max(braking or 44, math.sqrt(dx*dx+dy*dy))
    local yaw = 0
    if cameraX then
        local angle = math.atan(cameraY, cameraX)
        local difference = (angle-d.yaw+math.pi)%(2*math.pi)-math.pi
        yaw = clamp(difference*2.8, -1, 1)
    end
    pace = pace or 1
    g:update(cfg.step, { x = dx*pace/distance, y = dy*pace/distance, z = 0, yaw = yaw })
end

local function flyGaps(run, pace, last, braking)
    for lap = 1, run.laps do
        for i = 1, last or #run.gates do
            local gate = run.gates[i]
            for _ = 1, 460 do
                if run.gate > i or run.lap > lap then break end
                assert(g.drone.active and not g.drone.returning,
                    string.format("%s forced return at lap %d, gate %d, %.1fs (battery %.0f%%, link %.0f%%)",
                        run.job.title, lap, i, run.time, 100*g.drone.battery, 100*g.drone.signal))
                control(gate[1]+gate[8]*14, gate[2]+gate[9]*14,
                    run.job.freestyle and gate[8], gate[9], pace, braking)
                local frame = g.drone.spec.id
                if (frame == "whoop" or frame == "freestyle") and not run.job.rangeLevel then
                    assert(not g.drone.linkWarned, run.job.title .. " signaled weak link on the marked course.")
                end
            end
            assert(run.gate > i or run.lap > lap, string.format(
                "%s lap %d gap %d blocked at %.1f, %.1f, z %.1f, wear %d, t %.2f",
                run.job.title, lap, i, g.drone.x, g.drone.y, g.drone.z, g.drone.wear, run.time))
        end
    end
end

local function flyAndBank(job, photo, braking)
    local run = launch(job)
    flyGaps(run, nil, nil, braking)
    if photo then shot(photo) end
    land()
    assert(s.expDone & job.bit ~= 0, job.title .. " did not award completion")
    print(string.format("PASS %s, %d marks, %d lap(s), %.1fs, RAD %d",
        job.title, #run.gates, run.laps, run.time, g.reward.data.radness))
end

g:garage(2)
assert(s.wear == 0 and s.speed == 0)
s.speed, s.wear = 2, 39
g:garage(3)
assert(s.speed == 0 and s.wear == 0)
assert(Save.new(storage, map).state.cineSpeed == 2)
g:garage(2)
assert(s.speed == 2 and s.wear == 39)
s.speed, s.wear = 0, 0
g:garage(1)
s.wear, s.battery = 0, 0
assert(g.expansion:requirement(jobs.whoopJam) and g.expansion:requirement(jobs.domeFinal))

flyAndBank(jobs.parkAfterglow, "60-park-afterglow")
assert(g.reward.data.featured and g.reward.data.subscribers > 400)
assert(g.expansion:requirement(jobs.whoopJam) == jobs.whoopJam.subText)
assert(Career.contract(s, Campaign.sponsors[1]) == "LOCKED")

local skate, creek = jobs.skateReel, jobs.creekReel
local cashBefore, subsBefore = s.cash, s.subs
local shortTake = launch(skate)
shortTake.finished = true
g.clip.duration = 5
land()
assert(s.expDone & skate.bit == 0 and s.expAccepted & skate.bit ~= 0)
assert(s.cash == cashBefore and s.subs == subsBefore and g.notice.text:find("10 seconds", 1, true))
for _, job in ipairs({ skate, creek }) do
    local cash, subs = s.cash, s.subs
    local run = launch(job)
    flyGaps(run, 0.7)
    for _ = 1, 330 do
        if g.clip:publishable() then break end
        g:update(cfg.step, idle)
    end
    g:update(cfg.step, idle)
    assert(g:mission().text == "Return and land to post the video")
    land()
    assert(g.reward.data.featured and g.reward.data.published and s.subs > subs+400)
    assert(s.expDone & job.bit ~= 0 and s.cash == cash)
    assert(select(2, g.expansion:branch(job)) == "COMPLETE")
end
local restoredReels = assert(Save.new(storage, map).state)
assert(restoredReels.expDone & (skate.bit | creek.bit) == (skate.bit | creek.bit))
assert(restoredReels.cash == s.cash and restoredReels.subs == s.subs)

local gear = import("data.content").drones
local mall = import("data.mall")
local guaranteed = cfg.startingCash+definitions.food.reward.cash
local work = guaranteed+definitions.job.reward.cash+definitions.courier.expressReward.cash+definitions.bench.cash
assert(work < gear[2].price and work+jobs.sideDoor.cash >= gear[2].price)
assert(work+jobs.sideDoor.cash+definitions.courier.reward.cash >= gear[3].price)
assert(work+jobs.sideDoor.cash+definitions.courier.reward.cash < gear[2].price+gear[3].price)
s.subs = s.subs+300+mall.courses[1].subs -- Audience from the debate and first Red Tag clear.
assert(s.subs >= Campaign.audience.major)
print("PASS featured uploads grow the audience, while errands and gigs fund the airframe choice")

local paid, audience, clips = s.cash, s.subs, s.clips
local spy = launch(jobs.sideDoor)
assert(g.drone.manualCamera and g.clip.private and spy.subject == map.sideDoorSubject)
local firstMark = spy.gates[1]
for _ = 1, 225 do control(firstMark[1], firstMark[2], -1, 0) end
assert(spy.objective.text == "Yaw to frame the subject" and spy.recorded == 0,
    "Flying into a window while looking away must not record footage")
for _ = 1, 90 do control(firstMark[1], firstMark[2], spy.subject[1]-g.drone.x, spy.subject[2]-g.drone.y) end
assert(spy.objective.text == "Keep moving through the window" and spy.recorded == 0 and spy.gate == 1,
    "A stationary drone must not turn a flyby into a photo")
land()
assert(s.cash == paid and s.subs == audience and s.clips == clips and s.expDone & jobs.sideDoor.bit == 0)
spy = launch(jobs.sideDoor)
local showedFlyby = false
filmPilot.flyby(spy, g.drone, tick, function(run)
    if not showedFlyby and run.framing then
        shot("149-side-door-footage")
        showedFlyby = true
    end
end)
assert(spy.finished and g.clip.shots == 6 and spy.time >= 10 and showedFlyby)
land()
assert(s.cash == paid+jobs.sideDoor.cash and s.subs == audience and s.clips == clips)
assert(g.reward.data.report == "Private footage delivered." and not g.reward.data.published)
local privateSave = assert(Save.new(storage, map).state)
assert(privateSave.expDone & jobs.sideDoor.bit ~= 0 and privateSave.cash == s.cash)
print(string.format("PASS Side Door Footage records six moving takes at 5 Hz stick changes in %.1fs, rejects hover and wrong aim, and pays privately", spy.time))
go("whoopJam")
shot("61-lipo-whoop-jam")
flyAndBank(jobs.whoopJam, "62-whoop-jam-finish", 26)
flyAndBank(jobs.jbInvitational, "63-jb-invitational")
flyAndBank(jobs.orchardPad, "64-orchard-cut")
flyAndBank(jobs.foxRun, "95-fox-run-flight")
assert(s.golfBest > 0 and g.reward.data.record.place and g.reward.data.record.title == "Fox Run Open")
shot("96-fox-run-leaderboard")

local function film(job, photo)
    local run = launch(job)
    local car, d = g.expansion:vehicle(), g.drone
    tick(idle, 26)
    filmPilot.follow(run, d, car, tick, function(active)
        if active.shot == 2 and active.framing and not photo.taken then
            shot(photo.name)
            photo.taken = true
        end
    end)
    assert(run.captured and run.shot == job.shots and g.clip.shots == job.shots, job.title .. " shoot incomplete")
    land()
    assert(s.expDone & job.bit ~= 0)
    print(string.format("PASS %s frames %d takes at 5 Hz stick changes in %.1fs", job.title, job.shots, run.time))
end

film(jobs.creatorPad, { name = "65-creators-cut" })
flyAndBank(jobs.freightPad)
film(jobs.ghostVan, { name = "66-ghost-the-van" })
local alarm = launch(jobs.hotBench)
local cash = s.cash
for _ = 1, math.ceil(alarm.job.deadline/cfg.step)+4 do g:update(cfg.step, idle) end
assert(alarm.closed and s.cash == cash-180 and s.expDone & alarm.job.bit == 0)
land()
local hot = launch(jobs.hotBench)
local speed, motor = g.drone.speed, s.speed
flyGaps(hot, 1, 2)
assert(hot.cargo and g.drone.speed < speed)
flyGaps(hot)
land()
assert(s.expDone & hot.job.bit ~= 0 and s.speed == motor+1)
print("PASS Hot Bench timed theft, recovery fee, heavier return and motor upgrade")

local function stations(job)
    local run = launch(job)
    local imaged = false
    filmPilot.stations(run, g.drone, tick, function(i)
        if i == 1 and run.lock > 0.7 and not imaged then
            imaged = true
            shot(job.station == "relay" and "67-relay-stations" or "68-cold-pack-drop")
        end
    end)
    assert(run.finished and run.time >= 20 and imaged)
    land()
    assert(s.expDone & job.bit ~= 0)
    print(string.format("PASS %s reaches %d stations in %.1fs at 5 Hz stick changes and lands", job.title, #run.gates, run.time))
end

stations(jobs.relayDock)
stations(jobs.supplyPad)
talk(jobs.recordDesk)
assert(s.expDone & jobs.recordDesk.bit ~= 0)
do
    local Progress = import("engine.content_progress")
    local key = "screen.campaign-complete"
    local x, y, cash, subs = g.player.x, g.player.y, s.cash, s.subs
    assert(g:resultPending() and not Progress.complete(s, key))
    app:frame({}, cfg.step)
    assert(app.screen == "play", "The epilogue must wait for the final job result")
    app:frame({ action = true }, cfg.step)
    assert(app.screen == "campaignComplete" and app.campaignShown and not Progress.complete(s, key),
        "The key that clears the payout must leave the epilogue open")
    host.snapshot("campaign-complete.png")
    app:frame({ action = true }, cfg.step)
    assert(app.screen == "play" and Progress.complete(Save.new(storage, map).state, key))
    assert(x == g.player.x and y == g.player.y and cash == s.cash and subs == s.subs,
        "Continue must return the player to the same location and balance")
    print("PASS final On the Record result hands off to the saved once-per-slot epilogue and back to free roam")
end
g:trackExpansion(jobs.alderQualifier)
flyAndBank(jobs.alderQualifier, "68-alder-qualifier")
local budget, cup = s.cash, jobs.alderFinal
if import("data.arcade").crewGate then
    assert(g.expansion:requirement(cup) == "Earn both arcade marks at Beer Goggles")
    assert(s.track == 0, "Clearing the qualifier should leave no replay direction while the crew marks are pending")
    s.arcadeCred = 3 -- The cabinet replay earns and persists these marks in its own slot.
end
s.cash = cup.cashGoal-1
assert(g.expansion:requirement(cup) == cup.cashText)
s.cash = cup.cashGoal
assert(not g.expansion:requirement(cup))
talk(cup)
assert(s.cash == cup.cashGoal and s.expAccepted & cup.bit ~= 0, "The cash target should leave the balance intact")
s.cash = 0
assert(g.expansion:requirement(cup) == cup.cashText, "The entry budget must still be on hand at launch")
g:launch()
assert(not g.drone.active and not g.expansion.run and g.notice.text == cup.cashText)
s.cash = cup.cashGoal
assert(not g.expansion:requirement(cup) and s.expAccepted & cup.bit ~= 0)
s.cash = budget
flyAndBank(jobs.alderFinal, "69-last-pack-cup")

local heat = launch(jobs.domeHeat)
local first = heat.gates[1]
local dx, dy = first[8], first[9]
for _ = 1, 110 do
    control(first[1]+dx*13, first[2]+dy*13, -dx, -dy)
end
assert(heat.gate == 1 and g.clip.gateCount == 0, "Backward camera scored a Thunderdome gap")
assert(heat.rival.next > 1, "Opponent did not advance")
for _ = 1, 45 do control(first[1]-dx*46, first[2]-dy*46, dx, dy) end
flyGaps(heat)
assert(g.clip.gateCount == #heat.gates)
land()
assert(g.reward.data.duel.won and s.domeHeatBest > jobs.domeHeat.duel.score)
assert(s.track == definitions.expansionIndex[jobs.domeSemi])
print("PASS Thunderdome heat, simultaneous rival, wrong yaw rejection and next-round navigation")

local semi = launch(jobs.domeSemi)
flyGaps(semi, 0.27)
land()
assert(s.expDone & semi.job.bit == 0 and s.domeSemiBest > 0 and not g.reward.data.duel.won)
print("PASS a slow semifinal clears the gaps but loses on judged control")
flyAndBank(jobs.domeSemi, "70-thunderdome-semifinal")
local final = launch(jobs.domeFinal)
shot("71-thunderdome-finals")
flyGaps(final)
land()
assert(g.reward.data.duel.won and g.reward.data.duel.name == "FrankieFPV")
assert(s.careerFinalRad >= 82 and s.domeFinalBest == s.careerFinalRad)
shot("72-thunderdome-champion")
print("PASS Thunderdome Finals win and score persisted")

app:open("pause")
app:open("career")
app:open("sponsors")
assert(app.backTo == "career")
shot("73-sponsor-board")
assert(Career.styleCount(s) >= 4)
for _, sponsor in ipairs(Campaign.sponsors) do
    local before = s.cash
    assert(Career.contract(s, sponsor) == "OFFER", sponsor.name .. " did not unlock")
    Career.claim(g, sponsor)
    Career.claim(g, sponsor)
    assert(s.cash == before+sponsor.cash, "Contract paid more than once")
end
assert(s.subs >= Campaign.goal)
assert(Career.outfitStatus(s, Campaign.outfits[4], 4) == "OWNED")
Career.wearOutfit(g, 4)
assert(g.player.style == Campaign.outfits[4].style)
local restored = Save.new(storage, map).state
assert(restored.careerSponsors == 31 and restored.subs == s.subs and restored.outfit == 4)
assert(restored.expDone == s.expDone and restored.domeFinalBest == s.domeFinalBest)
assert(restored.whoopWear == s.whoopWear and restored.freestyleSpeed == s.freestyleSpeed)
print("PASS all five sponsor offers, one-million-sub career, championship outfit and save reload")
app:open("play")

-- These routes share the earned Paperwork Before Payday checkpoint. The opening,
-- RC trial and exam are driven by their own suites; each budget and skill below is earned.
local function newRoute()
    local files = {}
    storage = {
        read = function(name) return files[name] end,
        write = function(name, value) files[name] = value; return true end,
    }
    s = Save.defaults(map)
    s.story, s.whoop, s.mallWins, s.mallBrief = 5, 1, 1, 1
    s.foodPaid, s.devTalk, s.parkTalk = 1, 1, 1
    s.borrowedGear = import("data.rc").borrowedComplete
    s.expDone, s.faaCase, s.partCert = 16, 3, 1
    s.cash = cfg.startingCash+definitions.food.reward.cash
    s.subs = 300+mall.courses[1].subs+import("data.rc").borrowedSubs+definitions.food.reward.subscribers+200
    s.bikeLesson = 1
    g = Game.new(map, Save.new(storage, map), app.p, s)
    app.g = g
    app:open("play")
end

local function moveTo(point)
    g.player.x, g.player.y, g.player.vx, g.player.vy = point[1], point[2], 0, 0
    g.camera = Camera.new(point[1], point[2], g.room)
    assert(g.space:floor(point[1], point[2], 7) == 0)
    g:updateRoute()
end

local function finishDialogue()
    for _ = 1, 40 do
        if not g.dialogue then return end
        g:action()
    end
    error("Route dialogue did not finish")
end

local function enterShop()
    if g.room == map.interior then return end
    if g:resultPending() then g:action() end
    go("shop")
    assert(g:primaryAction() == "shop")
    g:action()
    assert(g.room == map.interior)
end

local function leaveShop()
    if g.vehicleCard then app:playEvent({ action = true }) end
    if g:resultPending() then g:action() end
    moveTo(map.interior.entry)
    assert(g:primaryAction() == "out")
    g:action()
end

local function shopCash(repairs, charges)
    enterShop()
    moveTo(map.interior.solderBench)
    local function selectOrder(index)
        if s.workOrdersUsed == definitions.workOrderCapacity then
            leaveShop()
            for _ = 1, 30/cfg.step do g:update(cfg.step, idle) end
            assert(s.workOrdersUsed == 0)
            enterShop()
            moveTo(map.interior.solderBench)
        end
        app:playEvent({ action = true })
        assert(app.screen == "workOrders" and not app.options[index].readOnly)
        app.selected = index
        app:menuEvent({ action = true }, cfg.step)
    end
    for _ = 1, repairs do
        selectOrder(1)
        local board = assert(app.solder)
        while board.joint <= #board.board.wires do
            local wire = board.board.wires[board.joint]
            local side = board.joint%2+1
            if board.joints[side][board.joint] then side = 3-side end
            local destination = side == board.partSide and wire.part or wire.fc
            local index
            for i, pad in ipairs(board.pads[side]) do if pad[3] == destination then index = i; break end end
            local pad = board.pads[side][assert(index)]
            for _ = 1, 260 do
                local target, hitSide = board:linedUp()
                if target == index and hitSide == side then break end
                local dx, dy = pad[1]-board.x, pad[2]-board.y
                local gap = math.max(8, math.sqrt(dx*dx+dy*dy))
                app:menuEvent({ x = dx/gap, y = dy/gap }, cfg.step)
            end
            local target, hitSide = board:linedUp()
            assert(target == index and hitSide == side)
            app:menuEvent({ action = true }, cfg.step)
        end
        app:menuEvent({ action = true }, cfg.step)
        assert(app.screen == "play" and g.reward.data.cash == definitions.bench.cash+definitions.bench.perfect)
        app:playEvent({ action = true })
    end
    for _ = 1, charges do
        selectOrder(2)
        local charger = assert(app.charger)
        for pack = 1, 3 do
            app:menuEvent({ nav = charger:target()-charger.dial, action = true }, cfg.step)
            assert(charger.result == "set" and charger.position == pack and charger.misses == 0)
            app:menuEvent({ action = true }, cfg.step)
        end
        assert(app.screen == "play" and g.reward.data.cash == definitions.charge.cash+definitions.charge.perfect)
        app:playEvent({ action = true })
    end
    leaveShop()
end

local function buy(index)
    enterShop()
    local spec = gear[index]
    local before = s.cash
    assert(g:garage(index) == spec.name .. " equipped.")
    assert(s[spec.id] == 1 and s.equipped == index and s.cash == before-spec.price)
    leaveShop()
end

local function upload(job)
    local run = launch(job)
    flyGaps(run, 0.7)
    for _ = 1, 330 do
        if g.clip:publishable() then break end
        g:update(cfg.step, idle)
    end
    local beforeCash, beforeSubs = s.cash, s.subs
    land()
    assert(g.reward.data.featured and g.reward.data.published and s.expDone & job.bit ~= 0)
    assert(s.cash == beforeCash and s.subs > beforeSubs+400)
    g:action()
end

local function cableCash()
    go("chase")
    g:action()
    finishDialogue()
    assert(s.job == 1)
    go("usb")
    g:action()
    assert(s.job == 2)
    go("chase")
    g:action()
    finishDialogue()
    if g:resultPending() then g:action() end
    assert(s.jobPaid == 1)
end

local roadPilot = assert(loadfile(testRoot .. "road_pilot.lua"))()
local function rideRoute(tolerance)
    roadPilot(g, tolerance, function(input) g:update(cfg.step, input) end)
end

local function courierCash()
    go("cncBros")
    assert(g:primaryAction() == "courier")
    g:action()
    finishDialogue()
    g:update(cfg.step, idle)
    rideRoute(3)
    assert(g:primaryAction() == "bike")
    g:action()
    if g.vehicleCard then app:playEvent({ action = true }) end
    assert(g:primaryAction() == "courierPicked")
    g:action()
    g:update(cfg.step, idle)
    rideRoute(8)
    assert(g.mounted and g:primaryAction() == "bike")
    g:action()
    if g:primaryAction() ~= "courierDropped" then rideRoute(8) end
    assert(g:primaryAction() == "courierDropped")
    local cash = s.cash
    g:action()
    finishDialogue()
    assert(s.courierPaid == 1 and s.cash > cash)
    print(string.format("PASS courier path follows the city route through a bridge and pays $%d", s.cash-cash))
    if g:resultPending() then g:action() end
end

local function sideDoorCash()
    local job = jobs.sideDoor
    local run = launch(job)
    filmPilot.flyby(run, g.drone, tick)
    local before, subs = s.cash, s.subs
    land()
    assert(s.cash == before+job.cash and s.subs == subs and not g.reward.data.published)
    g:action()
end

local jobByPlace = {}
for _, job in ipairs(import("data.expansion").jobs) do jobByPlace[job.place] = job end
local driveRC = assert(loadfile(testRoot .. "rc_pilot.lua"))().drive

local function driveCredential(place, tryAbort)
    local job = import("data.rc").byPlace[place]
    go(place)
    assert(g:primaryAction() == "rc")
    g:action()
    finishDialogue()
    if not g.rc.run then g:action() end
    if g.vehicleCard then app:playEvent({ action = true }) end
    local run = assert(g.rc.run)
    assert(not run.trial)
    if tryAbort then
        assert(not definitions.records.driving.complete(s))
        tick(idle, 20)
        g:action()
        assert(not g.rc.run and not definitions.records.driving.complete(s))
        assert(not definitions.records.driving.complete(Save.new(storage, map).state))
        g:action()
        run = assert(g.rc.run)
    end
    local adapter = { g = g, clamp = clamp, tick = function(_, input) tick(input, 1) end }
    driveRC(adapter, run, place == "rcCrawler" and 0.46 or 0.91)
    assert(not g.rc.run and g.reward.data.label == job.title and s[job.best] > 0)
    assert(definitions.records.driving.complete(Save.new(storage, map).state))
    g:action()
end

local function cashAndSignal(name, job, drivingEvent)
    assert(s.expDone & job.bit ~= 0)
    assert(s.subs < Campaign.audience.major, name .. " should still need audience growth")
    assert(select(3, g.missions:branch(definitions.recordsIndex)) == "Reach 2,500 subs")
    for _, reel in ipairs({ jobs.parkAfterglow, jobs.skateReel, jobs.creekReel }) do
        if s.subs >= Campaign.audience.major then break end
        upload(reel)
    end
    if s.cash < definitions.records.cashGoal then
        assert(select(3, g.missions:branch(definitions.recordsIndex)) == definitions.records.cashText)
        assert(not g:locationKnown("recordsDoor"))
        shopCash(2, 0)
    end
    assert(s.subs >= Campaign.audience.major and s.cash >= definitions.records.cashGoal)
    assert(definitions.records.workshop.complete(s))
    assert(s.courierPaid == 0 or not definitions.records.driving.complete(s), "Delivery is separate from RC driving")
    assert(select(3, g.missions:branch(definitions.recordsIndex)) == definitions.records.driving.text)
    driveCredential(drivingEvent, drivingEvent == "rcCar")
    assert(g.missions:branch(definitions.recordsIndex) == definitions.records)
    assert(g:locationKnown("recordsDoor") and not g:locationKnown("stormLab"))
    assert(g:checkpoint())
    local persisted = Save.new(storage, map).state
    assert(persisted.cash == s.cash and persisted.subs == s.subs and persisted.expDone & job.bit ~= 0)
    assert(definitions.records.driving.complete(persisted) and definitions.records.workshop.complete(persisted))
    print(string.format("PASS progression path %s: %s, $%d, %d subs, Off the Books available after reload",
        name, job.title, s.cash, s.subs))
end

local function finishMain(name)
    go("recordsDoor")
    assert(g:primaryAction() == "recordsBrief")
    g:action()
    finishDialogue()
    assert(g:primaryAction() == "recordsEnter")
    g:action()
    moveTo(map.recordsInterior.safe)
    app:playEvent({ action = true })
    local puzzle = assert(app.terminal)
    local stick = { { x = -1 }, { y = -1 }, { x = 1 }, { y = 1 } }
    for _ = 1, 3 do
        for _ = 1, 190 do
            if puzzle.phase == "echo" then break end
            app:menuEvent(idle, cfg.step)
        end
        assert(puzzle.phase == "echo")
        for i = 1, puzzle:length() do
            app:menuEvent(idle, cfg.step)
            app:menuEvent(stick[puzzle.sequence[i]], cfg.step)
        end
    end
    assert(puzzle.phase == "align")
    for _ = 1, 520 do
        if app.screen ~= "terminal" then break end
        app:menuEvent({ x = clamp((puzzle.ringX-puzzle.x)/32, -1, 1), y = clamp((puzzle.ringY-puzzle.y)/32, -1, 1),
            yaw = puzzle.trim > -90 and -0.85 or 0 }, cfg.step)
    end
    assert(s.recordsJob == 2)
    moveTo(map.recordsInterior.entry)
    g:action()
    assert(g:primaryAction() == "recordsHandoff")
    g:action()
    finishDialogue()
    assert(s.recordsJob == 3 and g:locationKnown("stormPad") and not g:locationKnown("stormLab"))
    flyAndBank(jobByPlace.stormPad)
    flyAndBank(jobByPlace.calderPad)
    talk(jobByPlace.manifestPier)
    assert(s.expEvidence == 2 and g:locationKnown("stormLab"))
    if g:resultPending() then g:action() end
    go("stormLab")
    assert(g:primaryAction() == "labEnter")
    g:action()
    finishDialogue()
    moveTo(map.stormInterior.mina)
    g:action()
    finishDialogue()
    assert(s.stormVisit == 2)
    moveTo(map.stormInterior.entry)
    g:action()
    assert(not g.inside)
    stations(jobs.relayDock)
    stations(jobs.supplyPad)
    talk(jobs.recordDesk)
    local persisted = Save.new(storage, map).state
    assert(persisted.expDone & jobs.recordDesk.bit ~= 0 and g.missions:nextMain() == nil)
    print("PASS " .. name .. " reaches the saved On the Record ending through the archive, workshop and flood drill")
end

newRoute()
assert(not g.missions:branch(definitions.recordsIndex))
shopCash(1, 5)
buy(2)
local rolling = jobByPlace.followPad
local run = launch(rolling)
filmPilot.follow(run, g.drone, g.expansion:vehicle(), tick)
assert(run.captured)
land()
cashAndSignal("workbench and waterfront filmmaker", rolling, "rcCar")
finishMain("Workbench filmmaker")

newRoute()
cableCash()
courierCash()
talk(jobByPlace.jbHouse)
shopCash(3, 0)
buy(3)
local meadow = jobByPlace.meadowArena
flyAndBank(meadow)
assert(s.cash < definitions.records.cashGoal)
cashAndSignal("neighborhood errands and Meadow racer", meadow, "rcCrawler")
finishMain("Neighborhood racer")

newRoute()
sideDoorCash()
talk(jobByPlace.jbHouse)
shopCash(0, 4)
shopCash(2, 0)
buy(3)
local slatewash = jobByPlace.freestyleTrail
flyAndBank(slatewash)
assert(s.cash >= definitions.records.cashGoal)
cashAndSignal("private shoot and Slatewash freestyle", slatewash, "rcCrawler")
finishMain("Slatewash freestyler")

newRoute()
driveCredential("rcCar")
local beforeReplay = s.cash
driveCredential("rcCar")
local replayed = Save.new(storage, map).state
assert(replayed.cash == beforeReplay+import("data.rc").byPlace.rcCar.practiceCash)
assert(definitions.records.driving.complete(replayed) and not definitions.records.flying.complete(replayed)
    and not definitions.records.workshop.complete(replayed))
print("PASS repeating paid RC work preserves earnings without substituting for flight or workshop qualifications")
