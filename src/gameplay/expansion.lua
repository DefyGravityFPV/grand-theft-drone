local content = require("data.expansion")
local arcade = require("data.arcade")
local borrowedComplete = require("data.rc").borrowedComplete
local campaign = require("data.campaign")
local licensing = require("data.part107")
local drones = require("data.content").drones
local Loadout = require("gameplay.loadout")
local Course = require("gameplay.course")
local Duel = require("gameplay.duel")
local ContentProgress = require("engine.content_progress")
local distance2 = require("engine.mathx").distance2
local Expansion = {}
Expansion.__index = Expansion

local shotDuration, cameraFacing = 4.2, 0.86
local flybyMinSpeed, flybyMaxSpeed = 24, 82
local gapRunupDistance, gapSetupDistance = 42, 68
local gapEntrySpeed, gapCarrySpeed = 78, 54
local gapBuild = "Build speed toward gate A"
local progressFull = "This save has reached its campaign progress limit."
local dronePrompts = {
    { "Get a Tiny Whoop from JB", "Equip the Tiny Whoop" },
    { "Cinewhoop required. $750 at JB's", "Equip the Cinewhoop" },
    { "Five-inch required. $950 at JB's", "Equip the Five-inch" },
}

local function format(game, key, ...)
    local translate = game.platform.tr
    return string.format(translate and translate(key) or key, ...)
end

function Expansion.completed(state, job)
    if job.bit then return state.expDone & job.bit ~= 0 end
    return ContentProgress.complete(state, job.progressKey)
end

local function accepted(state, job)
    if job.bit then return state.expAccepted & job.bit ~= 0 end
    return ContentProgress.accepted(state, job.progressKey)
end

local function started(state, job)
    return Expansion.completed(state, job) or accepted(state, job)
end

local function accept(state, job)
    if not job.bit then return ContentProgress.accept(state, job.progressKey) end
    state.expAccepted = state.expAccepted | job.bit
    return true
end

local function finish(state, job)
    if not job.bit then return ContentProgress.finish(state, job.progressKey) end
    state.expDone = state.expDone | job.bit
    state.expAccepted = state.expAccepted & ~job.bit
    return true
end

local function unmetRequirement(state, job)
    if job.requiresIds then
        for _, id in ipairs(job.requiresIds) do
            if not Expansion.completed(state, content.byId[id]) then return job.unlockText end
        end
    end
    if job.anyIds then
        for _, id in ipairs(job.anyIds) do
            if Expansion.completed(state, content.byId[id]) then return end
        end
        return job.anyText
    end
end

local function onPad(game, point, radius)
    return distance2(game.player.x, game.player.y, point[1], point[2]) <= radius^2
end

local function flightJob(job)
    return job.gates or job.follow
end

local function replayable(job)
    return job.race or job.duel
end

local function setLanding(run, text)
    local objective = run.objective
    objective.gate, objective.point, objective.signal = nil, nil, "expansionLand"
    objective.shotMeter, objective.inFrame = nil, false
    objective.text = text or (run.job.featured and "Return and land to post the video" or "Return to your pilot and land")
end

local function setGate(run)
    if run.finished then
        setLanding(run)
    else
        run.objective.gate = run.gate
        local gate = run.gates[run.gate]
        local fallback = run.job.race and "Fly through the next gate" or "Fly through the next checkpoint"
        run.objective.text = gate[10] or (run.gates.closed and run.gate == #run.gates and "Cross the finish stripe"
            or fallback)
    end
end

local function stationPosition(run, gate)
    local point, drift = run.stationPoint, gate[12]
    if drift then
        local phase = run.time*0.42+run.gate*1.4
        local offset = math.sin(phase)
        point[1], point[2] = gate[1]+drift.x*offset, gate[2]+drift.y*offset
        local speed = 0.42*math.cos(phase)
        run.stationVX, run.stationVY = drift.x*speed, drift.y*speed
    else
        point[1], point[2] = gate[1], gate[2]
        run.stationVX, run.stationVY = 0, 0
    end
    run.objective.point = point
end

function Expansion.new(map, state)
    local self = setmetatable({ map = map, state = state, actors = {}, spectators = {}, steps = {} }, Expansion)
    local origin = map.followRoute[1]
    self.car = { kind = "car", style = 3, x = origin[1], y = origin[2], vertical = true }
    for _, job in ipairs(content.jobs) do
        local point = map[job.place]
        local officer = job.person == "calder" or job.person == "holt"
        self.actors[#self.actors+1] = { kind = officer and "faaOfficer" or "ped", style = job.style,
            x = point[1]+16, y = point[2]-7, id = job.person, job = job, supervisor = job.person == "holt" }
        self.steps[job] = {
            contact = { title = job.title, place = job.place, text = job.contact },
            launch = { title = job.title, place = job.place, text = "Launch from the marked pad" },
        }
    end
    for i, spectator in ipairs(campaign.spectators) do
        self.spectators[i] = { kind = "ped", x = spectator[1], y = spectator[2], style = spectator[3],
            facing = (i%2 == 0) and "e" or "w", frame = i%2, chatter = spectator, nextLine = 4 }
    end
    local garage = map.garageDeck
    self.inspector = { kind = "fenceInspector", x = garage[1]+110, y = garage[2]-28 }
    return self
end

function Expansion:speech(focus)
    if self.state.story < 5 then return end
    local nearest, best = nil, 72^2
    for _, actor in ipairs(self.spectators) do
        local gap = distance2(focus.x, focus.y, actor.x, actor.y)
        if gap < best then nearest, best = actor, gap end
    end
    if nearest then
        local line = nearest.chatter[nearest.nextLine]
        nearest.nextLine = nearest.nextLine >= #nearest.chatter and 4 or nearest.nextLine+1
        return nearest, line
    end
end

function Expansion:district(actor)
    for _, district in ipairs(self.map.neighborhoods) do
        local area = district.area
        if actor.x >= area[1] and actor.x < area[1]+area[3]
            and actor.y >= area[2] and actor.y < area[2]+area[4] then return district.name end
    end
end

function Expansion:progressRequirement(job)
    local state = self.state
    if state.story < 5 then return "Finish JB's first flight lesson" end
    if not started(state, job) then
        if job.partCert and state.partCert == 0 then return licensing.requirement end
        if job.mallWins and state.mallWins < job.mallWins then return "Complete Guerilla Whooping at Red Tag" end
        if job.food and (state.foodPaid == 0 or state.devTalk == 0) then return "Finish Leftovers in Patch Alley" end
        if job.borrowed and state.borrowedGear < borrowedComplete then return "Finish Borrowed Gear with Spider" end
        if job.prerequisite and state.expDone & job.prerequisite ~= job.prerequisite then
            return job.unlockText or (job.betrayal and "Complete Special Research" or "Complete Cleared to Fly")
        end
        if job.arcadeCrew then
            local arcadeNeed = arcade.requirement(state)
            if arcadeNeed then return arcadeNeed end
        end
        if job.records and state.recordsJob ~= 3 then return "Finish Off the Books" end
        if job.workshop and state.stormVisit ~= 2 then return "Visit Floodway Repair Co-op" end
        if job.any and state.expDone & job.any == 0 then return job.anyText end
        if job.subGoal and state.subs < job.subGoal then return job.subText end
        local unmet = unmetRequirement(state, job)
        if unmet then return unmet end
        if job.progressKey and not ContentProgress.canRecord(state, job.progressKey) then return progressFull end
    end
end

function Expansion:requirement(job, ignoreEquipment)
    local progression = self:progressRequirement(job)
    if progression then return progression end
    local state = self.state
    if job.drone then
        local prompts = dronePrompts[job.drone]
        local alternate = job.alternateDrone and state[drones[job.alternateDrone].id] == 1
        if state[drones[job.drone].id] ~= 1 and not alternate then return prompts[1] end
        if not ignoreEquipment and state.equipped ~= job.drone and not (alternate and state.equipped == job.alternateDrone) then
            return alternate and "Equip a Tiny Whoop or Cinewhoop" or prompts[2]
        end
        if job.rangeLevel and Loadout.value(state, job.drone, "range") < job.rangeLevel then
            return "Upgrade the Five-inch to VTX +2 at JB's FPV Shop."
        end
    end
    if job.cashGoal and state.cash < job.cashGoal and not Expansion.completed(state, job) then
        return job.cashText
    end
end

function Expansion:branch(job, ignoreEquipment)
    local cleared = Expansion.completed(self.state, job)
    if cleared and not replayable(job) then return nil, "COMPLETE" end
    if self:requirement(job, ignoreEquipment) then return nil, "LOCKED" end
    local steps = self.steps[job]
    if cleared then return steps.launch, "REPLAY" end
    if accepted(self.state, job) then return steps.launch, "ACTIVE" end
    return steps.contact, "AVAILABLE"
end

function Expansion:contactKnown(job)
    if job.sealed then return self:requirement(job) == nil end
    return self:progressRequirement(job) == nil
end

function Expansion:interaction(game)
    if game.inside or game.mounted or self.state.story < 5 then return end
    for _, job in ipairs(content.jobs) do
        if (replayable(job) or not Expansion.completed(self.state, job)) and onPad(game, self.map[job.place], 29)
            and self:contactKnown(job) then
            return job, job.action
        end
    end
end

function Expansion:actorVisible(actor)
    local job = actor.job
    if not self:contactKnown(job) then return false end
    return job.resident or replayable(job) or not Expansion.completed(self.state, job)
end

function Expansion:vehicle()
    if (self.run and self.run.job.follow) or self.state.story >= 5
        and self.state.expDone & content.bits.rolling == 0 then return self.car end
end

function Expansion:interact(game, job)
    local unmet = self:requirement(job)
    if unmet then game:note(unmet); return end
    if (replayable(job) and Expansion.completed(self.state, job)) or accepted(self.state, job) then
        if game.trackExpansion then game:trackExpansion(job) end
        game:note("Stand on the launch pad and take off.")
        return
    end
    local lines = job.briefing
    if job.place == "manifestPier" and self.state.expEvidence >= 2 then
        lines = { table.unpack(lines) }
        table.insert(lines, 3, content.extraEvidence)
    end
    game:talk(lines, function()
        if started(self.state, job) then return end
        if flightJob(job) then
            if not accept(self.state, job) then game:note(progressFull); return end
            if game.trackExpansion then game:trackExpansion(job) end
            game:note("Stand on the launch pad and take off.")
        else
            if not finish(self.state, job) then game:note(progressFull); return end
            game:followExpansion(job)
            local cash = job.cash
            if job.place == "manifestPier" then
                if self.state.expEvidence >= 2 then cash = cash+150 end
                game:note("Holt has the evidence. The board put the vote on hold.")
            end
            game.bus:emit("reward", { label = job.title, cash = cash, subscribers = job.subs })
        end
        game:checkpoint()
    end)
    game.dialogue.optional, game.dialogue.required = not job.reveal, job.reveal
end

function Expansion:canLaunch(game)
    if game.inside or self.state.story < 5 then return end
    for _, job in ipairs(content.jobs) do
        local cleared = Expansion.completed(self.state, job)
        if flightJob(job) and (replayable(job) or not cleared) and onPad(game, self.map[job.place], 25)
            and self:contactKnown(job) then
            local unmet = self:requirement(job)
            if not unmet then
                if not cleared and not accepted(self.state, job) then return "Talk to the contact before launching." end
                if game.mounted then return "Dismount on the launch pad." end
                return nil, job
            elseif not job.sealed then return unmet end
        end
    end
end

function Expansion:start(job)
    local gates = self.map.expansionCourses[job.place]
    local run = gates and Course.newRun(gates) or { time = 0 }
    run.job, run.objective, run.heat, run.wearAtStart = job, { title = job.title }, 0, self.state.wear
    if job.follow then
        run.route = self.map.followRoutes[job.place] or self.map.followRoute
        local origin, car = run.route[1], self.car
        car.x, car.y, car.vertical, car.reverse = origin[1], origin[2], true, false
        run.next, run.framed, run.shot = 2, 0, 1
        run.objective.point = { car.x, car.y }
        run.objective.text = "Follow the car. Keep it in frame."
        run.objective.signal = "followShot"
        run.objective.total, run.objective.completed, run.objective.shotMeter = job.shots or 1, 0, 0
    else
        if job.cameraTarget then run.subject = self.map[job.cameraTarget] end
        setGate(run)
        if job.station then
            run.lock, run.stationPoint = 0, {}
            run.objective.total, run.objective.completed, run.objective.shotMeter = #gates, 0, 0
            stationPosition(run, gates[1])
        end
        if job.flyby then
            run.recorded = 0
            run.objective.total, run.objective.completed, run.objective.shotMeter = #gates, 0, 0
        end
        if job.gap then
            local entry = gates[1]
            run.gapSetup = { entry[1]-entry[8]*gapSetupDistance, entry[2]-entry[9]*gapSetupDistance, entry[3] }
            run.gapRunup = 0
            run.objective.text, run.objective.shotMeter = gapBuild, 0
        end
    end
    if job.duel then Duel.start(run) end
    if job.deadline then run.alarm = 0 end
    self.run = run
end

function Expansion:objective()
    return self.run and self.run.objective
end

function Expansion:gates()
    return self.run and self.run.gates
end

function Expansion:flightSpec(base)
    local run = self.run
    if not run or not (run.job.prototype or run.job.shots) then return base end
    local spec = {}
    for key, value in pairs(base) do spec[key] = value end
    if run.job.prototype then
        spec.glyph = "relay"
        spec.battery = spec.battery+22
        spec.range = spec.range+65
        spec.brake = spec.brake+80
    else
        spec.battery = math.max(65, spec.battery)
        spec.range = Course.linkRange(run.route, self.map[run.job.place][1], self.map[run.job.place][2], spec.range)
    end
    return spec
end

function Expansion:status()
    local run = self.run
    if not run then return end
    if run.job.pressure then return run.heat, run.closed and "LAND ORDER" or "FAA HEAT" end
    if run.alarm then return run.heat, run.closed and "DEPOT ALARM" or "DEPOT WATCH" end
    if run.job.betrayal then return run.heat, run.closed and "AIRSPACE CLOSED" or "TEST WINDOW OPEN" end
end

local function cameraOnSubject(drone, dx, dy, distance, limit)
    return math.cos(drone.yaw)*dx + math.sin(drone.yaw)*dy >= distance*limit
end

function Expansion:updateFollow(game, run, dt)
    local car, route, d = self.car, run.route, game.drone
    local destination = route[run.next]
    if destination then
        local dx, dy = destination[1]-car.x, destination[2]-car.y
        local distance = math.sqrt(dx*dx+dy*dy)
        car.vertical = math.abs(dy) > math.abs(dx)
        car.reverse = (car.vertical and dy or dx) < 0
        local speed = run.job.followSpeed or 38
        if distance <= speed*dt then
            car.x, car.y, run.next = destination[1], destination[2], run.next+1
        else
            car.x, car.y = car.x+dx/distance*speed*dt, car.y+dy/distance*speed*dt
        end
    end
    local point = run.objective.point
    if not point or d.returning then return end
    point[1], point[2] = car.x, car.y
    if not destination then
        setLanding(run, "Car gone. Return and retry the take.")
        return
    end
    local dx, dy = car.x-d.x, car.y-d.y
    local distance = math.sqrt(dx*dx+dy*dy)
    local upperRange = run.job.shots and 135 or 150
    local fast, offHeight = d.vx*d.vx+d.vy*d.vy > 130^2, d.z < 13 or d.z > 68
    run.framing = not fast and not offHeight and distance >= 20 and distance <= upperRange
        and cameraOnSubject(d, dx, dy, distance, run.job.shots and cameraFacing or 0.81)
    local objective = run.objective
    objective.inFrame = run.framing
    local leg = run.job.shotLegs and run.job.shotLegs[run.shot]
    if run.shot > 1 and (leg and run.next < leg or not leg and run.next == run.firstLeg) then
        objective.text, objective.inFrame = "Follow the subject around the turn", false
        objective.shotMeter = 0
        return
    end
    if distance < 20 then objective.text = "Back off to fit the car in frame."
    elseif distance > upperRange then objective.text = "Move closer to the car."
    elseif fast then objective.text = "Ease off the right stick"
    elseif offHeight and d.z > 68 then objective.text = "Move clear of the roofline."
    elseif not run.framing then objective.text = "Aim the camera at the car."
    else objective.text = "In frame. Keep the shot steady." end
    if run.framing then
        run.framed = run.framed+dt
        local duration = run.job.shotSeconds or shotDuration
        if run.framed >= duration and run.shot < (run.job.shots or 1) then
            game.clip:frameShot(duration)
            run.shot, run.framed, run.firstLeg = run.shot+1, 0, run.next
            objective.completed = run.shot-1
            objective.text = "Take secured. Set up the next angle."
            game:sound("progress", true)
        elseif run.framed >= duration then
            if run.job.shots then game.clip:frameShot(duration) end
            run.captured = true
            objective.completed = objective.total
            setLanding(run, run.job.featured and "Return and land to post the video" or "Shot secured. Return and land.")
            game:sound("progress", true)
        end
    else
        run.framed = math.max(0, run.framed-dt*0.65)
    end
    if not run.captured then objective.shotMeter = math.min(1, run.framed/(run.job.shotSeconds or shotDuration)) end
end

local function updateAlarm(game, run, dt)
    if run.closed then return end
    run.alarm = run.alarm+dt
    local remaining = run.job.deadline-run.alarm
    if remaining <= 0 then
        run.closed, run.heat = true, 4
        local fee = math.min(180, game.state.cash)
        game.state.cash = game.state.cash-fee
        setLanding(run, "Depot alarm. Prototype seized.")
        game:note(format(game, "Depot alarm. Recovery fee $%d.", fee))
        game:sound("faaSiren", true)
        game:returnDrone()
        game:checkpoint()
    elseif remaining <= 8 and run.heat < 3 then
        run.heat = 3
        game:note("Depot alarm nearly full. Bring it home.")
        game:sound("faaRadio", true)
    end
end

local function updatePressure(game, run, dt)
    if not run.riskTime then return end
    run.riskTime = run.riskTime+dt
    local warning = run.job.risk and run.job.risk[1] or 6
    local close = run.job.risk and run.job.risk[2] or 14
    local recovery = run.job.risk and run.job.risk[3] or 22
    if run.riskTime >= recovery and run.heat < 5 then
        run.heat = 5
        local fee = math.min(60, game.state.cash)
        game.state.cash = game.state.cash-fee
        game:note("FAA fined you and ended the run.")
        game:returnDrone()
        game:checkpoint()
    elseif run.riskTime >= close and not run.closed then
        run.heat, run.closed = 4, true
        if run.job.gap then
            setLanding(run, "FAA stop order. Land and relaunch.")
            game:note("FAA: The take is over. Set it down.")
        else
            setLanding(run, "Stop order. Land and try the gap again.")
            game:note("Calder: Set it down. The window is closed.")
        end
        game:sound("impact")
    elseif run.riskTime >= warning and run.heat < 3 then
        run.heat = 3
        game:note("FAA warning. Finish the gap or head back.")
    end
end

local function resetGap(game, run, hint)
    run.gate, run.gapOpened = 1, nil
    run.gapRunup, run.gapRetry = 0, true
    setGate(run)
    run.objective.text, run.objective.point, run.objective.shotMeter = hint, run.gapSetup, nil
    run.objective.inFrame = false
    game:sound("select")
end

local function buildRunup(run, d, gate, along, side, forward)
    if not d.lastX then return end
    local before = (d.lastX-gate[1])*gate[8]+(d.lastY-gate[2])*gate[9]
    local advance = math.min(0, along)-before
    if before >= -100 and advance > 0 and side <= gate[4]+12 and forward >= gapEntrySpeed then
        run.gapRunup = math.min(gapRunupDistance, run.gapRunup+advance)
    else
        run.gapRunup = 0
    end
    run.objective.shotMeter = run.gapRunup/gapRunupDistance
    run.objective.text = run.gapRunup >= gapRunupDistance and "Carry your speed through gate A" or gapBuild
end

local function updateGap(game, run, dt)
    local d, gate = game.drone, run.gates[run.gate]
    local dx, dy = d.x-gate[1], d.y-gate[2]
    local along = dx*gate[8]+dy*gate[9]
    local forward = d.vx*gate[8]+d.vy*gate[9]
    run.framing = Course.cameraOnLine(gate, d)
    if run.gapRetry then
        if along > -gapSetupDistance then return end
        run.gapRetry, run.objective.point = nil, nil
    end

    if run.gapOpened then
        local stall = forward < gapCarrySpeed and (run.gapStall+dt) or 0
        run.gapStall = stall
        local failure = d.wear ~= run.gapWear and "Hit a vent. Return to the run-up mark."
            or stall >= 0.22 and "Lost speed mid-pass. Return to the run-up mark."
            or run.time-run.gapOpened > 3.6 and "Take ran long. Return to the run-up mark."
        if failure then resetGap(game, run, failure); return end
    else
        buildRunup(run, d, gate, along, math.abs(dx*gate[9]-dy*gate[8]), forward)
    end
    local ready = run.gapRunup >= gapRunupDistance
    if run.gapOpened then ready = forward >= gapCarrySpeed end
    run.objective.inFrame = run.framing and ready

    local crossed, near = Course.crossed(gate, d, false)
    if not crossed then
        if near or along > 24 then resetGap(game, run, "Missed the opening. Return to the run-up mark.") end
        return
    end
    local speed = math.sqrt(d.vx*d.vx+d.vy*d.vy)
    local minimum = run.gapOpened and gapCarrySpeed or gapEntrySpeed
    local failure = (d.z < gate[6] or d.z > gate[7]) and "Off the roof height. Back up and let the quad settle."
        or forward < minimum and "Too slow. Back up and build speed."
        or forward < speed*0.72 and "Approach straight. Return to the run-up mark."
        or not run.framing and "Camera off line. Aim through the opening."
        or not run.gapOpened and run.gapRunup < gapRunupDistance and "Run-up too short. Back up to the mark."
    if failure then resetGap(game, run, failure); return end

    if not run.gapOpened then
        run.gapOpened, run.gapWear, run.gapStall = run.time, d.wear, 0
        run.objective.shotMeter = nil
        if not run.riskTime then run.riskTime, run.heat = 0, 1 end
    end
    Course.advance(run)
    setGate(run)
    if run.finished then
        for i = 1, #run.gates do game.clip:gate(i) end
        setLanding(run, "Full take secured. Land to post it.")
    end
    game:sound(run.finished and "finishFlag" or "progress", true)
end

local function updateFlyby(game, run, dt)
    local d, mark, objective = game.drone, run.gates[run.gate], run.objective
    local dx, dy = d.x-mark[1], d.y-mark[2]
    local inWindow = math.abs(dx*mark[8]+dy*mark[9]) <= mark[5]
        and math.abs(dx*mark[9]-dy*mark[8]) <= mark[4] and d.z >= mark[6] and d.z <= mark[7]
    objective.text = mark[10]
    run.framing = false
    if inWindow then
        local sx, sy = run.subject[1]-d.x, run.subject[2]-d.y
        local speed2 = d.vx*d.vx+d.vy*d.vy
        if not cameraOnSubject(d, sx, sy, math.sqrt(sx*sx+sy*sy), cameraFacing) then
            objective.text = "Yaw to frame the subject"
        elseif speed2 < flybyMinSpeed^2 then
            objective.text = "Keep moving through the window"
        elseif speed2 > flybyMaxSpeed^2 then
            objective.text = "Ease off the right stick"
        else
            run.framing = true
            objective.text = "Recording the pass"
            run.recorded = run.recorded+math.sqrt(speed2)*dt
        end
    end
    -- Slow or briefly drift off aim to recover inside a window. A new pass starts outside it.
    if not inWindow then run.recorded = 0
    elseif not run.framing then run.recorded = math.max(0, run.recorded-46*dt) end
    local distance = run.job.flybyDistance
    objective.inFrame, objective.shotMeter = run.framing, math.min(1, run.recorded/distance)
    if run.recorded < distance then return end

    game.clip:gate(run.gate)
    game.clip:frameShot(0.5)
    objective.completed = run.gate
    Course.advance(run)
    run.recorded, run.framing, objective.shotMeter, objective.inFrame = 0, false, 0, false
    game:sound("progress", true)
    setGate(run)
    if run.finished then setLanding(run, "Return to deliver the recording") end
end

local function updateStation(game, run, dt)
    local d, gate = game.drone, run.gates[run.gate]
    stationPosition(run, gate)
    local target, objective = run.stationPoint, run.objective
    local vx, vy = d.vx-run.stationVX, d.vy-run.stationVY
    local steady = distance2(d.x, d.y, target[1], target[2]) < Course.stationRadius(gate)^2
        and vx*vx+vy*vy < 28^2 and d.z >= gate[6] and d.z <= gate[7]
    run.lock = steady and run.lock+dt or math.max(0, run.lock-dt*1.8)
    objective.inFrame = steady
    objective.shotMeter = math.min(1, run.lock/run.job.hold)
    objective.text = steady and (gate[12] and "Match the relay boat's drift" or "Hold while the pack drops") or gate[10]
    if run.lock < run.job.hold then return end
    if game.clip then game.clip:gate(run.gate) end
    objective.completed = run.gate
    Course.advance(run)
    game:sound("progress", true)
    game:note(run.job.station == "relay" and "Relay check-in recorded" or "Exercise pack delivered")
    run.lock, objective.shotMeter, objective.inFrame = 0, 0, false
    setGate(run)
    if not run.finished then stationPosition(run, run.gates[run.gate]) end
end

local function closeTestWindow(game, run)
    if run.closed or run.time < 5 and run.gate < 2 then return end
    run.closed, run.heat = true, 4
    game:note("Calder reports the test rig stolen.")
    game:live("Flight window closed. Ground team responding.")
    game:sound("impact")
end

function Expansion:update(game, dt)
    local run, d = self.run, game.drone
    if not run or not d.active then return end
    if run.job.featured and (run.finished or run.captured) then
        if game.clip:publishable() then
            setLanding(run)
        else
            run.objective.signal = nil
            run.objective.text = "Keep flying to record 10 seconds"
        end
        return
    end
    if run.rival then Duel.update(run, dt) end
    if run.alarm then updateAlarm(game, run, dt) end
    if run.finished or run.alarm and run.closed then return end
    run.time = run.time+dt
    if run.job.follow then self:updateFollow(game, run, dt); return end
    if d.returning then return end
    if run.job.flyby then updateFlyby(game, run, dt); return end
    if run.job.station then updateStation(game, run, dt); return end
    if run.job.pressure then
        updatePressure(game, run, dt)
        if run.closed then return end
    elseif run.job.betrayal then
        closeTestWindow(game, run)
    end
    if run.job.gap then updateGap(game, run, dt); return end
    local gate = run.gates[run.gate]
    if gate and run.job.freestyle then run.framing = Course.cameraOnLine(gate, d) end
    if not gate or not Course.raceCrossed(game, gate) then return end
    if run.job.freestyle and not run.framing then
        run.objective.text = "Aim down the gap. Loop back for another pass."
        game:sound("select")
        return
    end
    if run.job.freestyle and game.clip and game.clip:gate(run.gate) then game:sound("gate") end
    if run.job.carry == run.gate then
        run.cargo, run.heat = true, 2
        d.speed = d.speed*0.83
        game:note("Prototype aboard. The load is slowing you down.")
        game:sound("progress", true)
    end
    local repeated = run.lap > 1
    local lap = Course.advance(run)
    if run.laps > 1 and lap then game:sound(Course.lapSound(run), true)
    elseif repeated then game:sound("gate") end
    setGate(run)
    if run.job.betrayal then
        closeTestWindow(game, run)
        if run.gate > #run.gates then
            run.heat = 5
            setLanding(run, "Full recording secured. Return and land.")
        else
            run.objective.text = "Keep recording or return and land"
        end
    end
end

function Expansion:finish(game, landed)
    local run = self.run
    self.run = nil
    if not run then return end
    if run.job.follow then
        local origin = self.map.followRoute[1]
        self.car.x, self.car.y, self.car.vertical, self.car.reverse = origin[1], origin[2], true, false
    end
    if not landed then return end
    local job = run.job
    local cash, subs = job.cash, job.subs
    local cleared = run.finished
    if job.follow then
        cleared = run.captured
    elseif job.carry then
        cleared = cleared and run.cargo and not run.closed
    elseif job.betrayal then
        if run.closed then
            self.state.expEvidence = cleared and 2 or 1
        end
        cleared = run.closed
    end
    if not cleared then
        if not run.closed or not job.carry then game:note("Take incomplete. Try another launch.") end
        return
    end
    if job.featured and (not game.clip or not game.clip:publishable()) then
        game:note("The upload needs 10 seconds of piloted footage. Try another take.")
        return
    end
    local finishNote = job.private and "Private footage delivered." or "Mission complete."
    if job.duel then
        local score, opponent = game.clip:score("landed"), job.duel.score
        local won = score > opponent
        game.clip.duel = { name = job.duel.opponent, score = opponent, won = won }
        self.state[job.best] = math.max(self.state[job.best], score)
        if not won then
            game:note(format(game, "Judges %d to %d. Retry the round.", score, opponent))
            return
        end
        finishNote = format(game, "Judges %d to %d. You win!", score, opponent)
        if job.final then game:live("SPIDER: LIPO CITY, MEET YOUR THUNDERDOME CHAMPION!") end
        if Expansion.completed(self.state, job) then
            game:note(finishNote)
            return { title = job.title, domeFinal = job.final, report = finishNote }
        end
    end
    if job.race then
        local time = math.max(1, math.ceil(run.time))
        local key = job.best or "meadowBest"
        local previous = self.state[key] or 0
        if previous == 0 or time < previous then
            self.state[key] = time
            finishNote = format(game, job.best and "New race best %ds" or "New Meadow best %ds", time)
        else
            finishNote = format(game, job.best and "Race cleared in %ds" or "Meadow cleared in %ds", time)
        end
        if job.qualify and run.time > job.qualify then
            return { title = job.title, report = format(game, "Qualifying time is %ds. Try another launch.", job.qualify),
                recordKey = key, raceTime = time }
        end
        if Expansion.completed(self.state, job) then
            return { title = job.title, report = finishNote, recordKey = key, raceTime = time }
        end
        if run.time < job.goldSeconds and run.wearAtStart == game.drone.wear then
            finishNote = format(game, job.best and "Gold pace in %ds" or "Meadow Open gold in %ds", time)
        end
    end
    if not finish(self.state, job) then game:note(progressFull); return end
    if job.gap and game.clip then game.clip.private = false end
    if job.duel and job.final and game:mission().title == job.title then self.state.track = 0 end
    game:followExpansion(job)
    if job.carry then
        self.state.speed = math.min(3, self.state.speed+1)
        game:note("Prototype delivered. Bot installs a motor upgrade.")
        game:live("CUTLINE: Hey, that's our frame in the thumbnail.")
    elseif job.betrayal then
        game:note(self.state.expEvidence == 2 and "FAA citation. Full recording saved for Kit."
            or "Recording saved. Take it to Kit.")
    else
        game:note(finishNote)
    end
    return { title = job.title, cash = cash, subs = subs, featured = job.featured, shortTake = job.gap,
        domeFinal = job.duel and job.final, report = finishNote,
        recordKey = job.race and (job.best or "meadowBest"), raceTime = job.race and math.max(1, math.ceil(run.time)) }
end

return Expansion
