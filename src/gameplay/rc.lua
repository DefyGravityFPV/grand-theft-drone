local data = require("data.rc")
local missions = require("data.missions")
local deckBit = require("data.expansion").bits.deck
local vehicles = require("data.vehicles")
local Course = require("gameplay.course")
local mathx = require("engine.mathx")
local cfg = require("config")
local clamp, approach = mathx.clamp, mathx.approach
local TrackRecords = require("gameplay.track_records")
local RC = {}
RC.__index = RC

local turn = 2*math.pi
local talkDistance = 36
local takeoffSpeed, landingSpeed = 86, 125
local noContacts = {}
local brakeZone = 0.045

local function text(game, key, ...)
    local tr = game.platform.tr
    return string.format(tr and tr(key) or key, ...)
end

local function near(x, y, layout)
    local bounds = layout.bounds
    return x >= bounds[1] and x <= bounds[3] and y >= bounds[2] and y <= bounds[4]
end

function RC.new(map, state)
    local contacts, launchObjectives = {}, {}
    for _, job in ipairs(data.jobs) do
        local track = map.rcTracks[job.place]
        local checkIn = track.checkIn
        local position = checkIn and checkIn.host or map[job.place]
        if checkIn then launchObjectives[job] = setmetatable({ text = job.start }, { __index = job }) end
        track.gates.laps = track.laps
        Course.orient(track.gates, track.start, track.closed ~= false)
        contacts[#contacts+1] = {
            x = position[1], y = position[2], kind = "ped",
            style = job.style, frame = 0, id = job.person, contact = job.place, job = job,
            mat = checkIn and checkIn.mat,
        }
    end
    return setmetatable({ state = state, map = map, contacts = contacts, visibleContacts = {},
        launchObjectives = launchObjectives }, RC)
end

function RC:briefed(job)
    return (self.state.rcBrief or 0) & job.bit ~= 0
end

function RC:requirement(job)
    return data.requirement(self.state, job)
end

function RC:branch(job)
    local requirement = self:requirement(job)
    if requirement then return nil, "LOCKED", requirement end
    local briefed = self:briefed(job)
    local objective = briefed and self.launchObjectives[job] or job
    if (self.state[job.best] or 0) > 0 then
        local medal = job.medal and data.medals[self.state[job.medal] or 0].name
        return objective, medal or "REPLAY"
    end
    return objective, briefed and "ACTIVE" or "AVAILABLE"
end

function RC:loanerHost()
    local s = self.state
    return s.story >= 5 and s.foodPaid == 1 and s.devTalk == 1
        and s.borrowedGear < data.borrowedComplete and (s.expDone | s.expAccepted) & deckBit == 0 and s.faaCase == 0
end

function RC:loanerBranch()
    local s = self.state
    if s.borrowedGear >= data.borrowedComplete or (s.expDone | s.expAccepted) & deckBit ~= 0 or s.faaCase > 0 then
        return nil, "COMPLETE"
    end
    if not self:loanerHost() then return nil, "LOCKED", "Finish Leftovers in Patch Alley" end
    local trial = data.borrowedTrials[s.borrowedGear-data.borrowedSelected+1]
    if trial and self.readyTrial == trial and self.map.rcTracks[trial.place].checkIn then
        return trial.launchObjective, "ACTIVE"
    end
    if trial then return trial.objective, "ACTIVE" end
    return missions.borrowed, s.borrowedGear == 1 and "ACTIVE" or "AVAILABLE"
end

function RC:loanerMenu(game)
    if self.state.borrowedGear > 0 then game.menuRequest = "loaners"; return end
    game:talk(data.borrowedDialogue, function()
        self.state.borrowedGear = 1
        game.menuRequest = "loaners"
        game:checkpoint()
    end)
end

function RC:chooseLoaner(game, index)
    if not self:loanerHost() or self.state.borrowedGear == 0 or not data.borrowedTrials[index]
        or self:loanerRequirement(index) then return false end
    self.state.borrowedGear = data.borrowedSelected+index-1
    self.readyTrial = nil
    game:trackMission(missions.borrowedIndex)
    game:checkpoint()
    return true
end

function RC:loanerRequirement(index)
    if self.state.borrowedGear == data.borrowedSelected+index-1 then return end
    return self:requirement(data.byPlace[data.borrowedTrials[index].place])
end

function RC:loanerTrial(job)
    if self.state.track == missions.rcIndex[job] then return end
    local trial = data.borrowedTrials[self.state.borrowedGear-data.borrowedSelected+1]
    if trial and trial.place == job.place then return trial end
end

function RC:readyToDrive(job, trial)
    if trial then return self.readyTrial == trial end
    return self:briefed(job)
end

function RC:interaction(game)
    if game.inside or game.state.story < 5 or game.drone.active then return end
    local pilot = game.player
    for _, contact in ipairs(self.contacts) do
        local job, mat = contact.job, contact.mat
        local nearHost = mathx.distance2(pilot.x, pilot.y, contact.x, contact.y) <= talkDistance*talkDistance
        local onMat
        if mat then
            local x, y, width, height = table.unpack(mat)
            onMat = pilot.x >= x and pilot.x < x+width and pilot.y >= y and pilot.y < y+height
        end
        if nearHost or onMat then
            local trial = self:loanerTrial(job)
            local ready = self:readyToDrive(job, trial)
            if not mat or ready and onMat or not ready and nearHost then
                if trial then return job, ready and trial.launch or trial.text end
                if not self:requirement(job) then return job, ready and job.start or job.talk end
            end
        end
    end
end

function RC:windAt(place, elapsed)
    local track = self.map.rcTracks[place]
    local x, y = track.wind[1], track.wind[2]
    if track.gust then
        x = x+track.gust[1]*math.sin(elapsed*0.41+0.7)
        y = y+track.gust[2]*math.sin(elapsed*0.29+2.4)
    end
    return x, y
end

function RC:refreshObjective(game)
    local run = self.run
    local objective = run.objective
    if run.landing then
        objective.text, objective.point = "Rolling out on the runway", nil
    elseif run.finished then
        local x, y, w, h = table.unpack(run.runway)
        local direction = run.gates[#run.gates][8] < 0 and -1 or 1
        local threshold = direction > 0 and x or x+w
        local startX = threshold+direction*20
        local endX = threshold+direction*math.min(w/2, 480)
        run.approach = { startX = startX, endX = endX, y = y+h/2, direction = direction, maxSpeed = landingSpeed }
        objective.text, objective.point = "Line up, reduce power, and land on the runway", { endX, y+h/2 }
    else
        local gate = run.layout.gates[run.gate]
        local label = text(game, Course.label(run.layout.gates, run.gate))
        if run.job.kind == "rcCrawler" then
            objective.text = text(game, "Crawl checkpoint %d/%d", run.gate, #run.layout.gates)
        else
            objective.text = text(game, "Lap %d/%d - checkpoint %s", run.lap, run.laps, label)
        end
        objective.point = { gate[1], gate[2], gate[3] }
    end
end

function RC:start(game, job, trial)
    local layout = self.map.rcTracks[job.place]
    if trial and trial.gateCount then
        local gates = { table.unpack(layout.gates, 1, trial.gateCount) }
        Course.orient(gates, layout.start, false)
        layout = setmetatable({ gates = gates }, { __index = layout })
    end
    local run = Course.newRun(layout.gates)
    if trial then run.laps = trial.laps or 1 end
    run.job, run.layout, run.trial = job, layout, trial
    run.objective = { title = trial and missions.borrowed.title or job.title }
    run.runway = layout.runway or self.map.outer.runway
    run.vehicle = {
        x = layout.start[1], y = layout.start[2], z = 0,
        vx = 0, vy = 0, vz = 0, yaw = layout.heading, speed = 0, kind = job.kind, sprint = job.sprint,
        throttle = 0, bank = 0, pitch = 0, grip = 1,
    }
    run.impactCooldown = 0
    run.clean, run.offTrack = true, 0
    if job.kind ~= "rcPlane" then run.throttleReady = false end
    if layout.wind then run.windX, run.windY = self:windAt(job.place, game.elapsed) end
    self.run = run
    game.mounted = false
    game:checkpoint()
    game.reward, game.notice = nil, nil
    self:refreshObjective(game)
    game:sound(job.kind == "rcPlane" and "rcProp" or "rcIgnition", true)
    game:showVehicle(vehicles.loaners[job.place])
end

function RC:interact(game, job)
    local trial = self:loanerTrial(job)
    if trial then
        if self.readyTrial == trial then
            self:start(game, job, trial)
        else
            game:talk(trial.briefing, function()
                self.readyTrial = trial
                game:note(trial.launch)
            end)
        end
        return
    end
    local requirement = self:requirement(job)
    if requirement then game:note(requirement); return end
    if self:briefed(job) then
        self:start(game, job)
        return
    end
    local briefing = job.briefing
    if job.requiredBrief and self.state.clubTalk == 0 then
        briefing = { table.unpack(data.clubTalk) }
        table.move(job.briefing, 1, #job.briefing, #briefing+1, briefing)
    end
    game:talk(briefing, function()
        self.state.rcBrief = (self.state.rcBrief or 0) | job.bit
        if job.requiredBrief then
            self.state.clubTalk = 1
            game.missions:heardConversation("rcClubTalk")
        end
        if game.trackRc then game:trackRc(job) end
        game:setWaypoint()
        game:checkpoint()
        game:note(self.map.rcTracks[job.place].checkIn and job.start or "Loaner ready. Use action to start.")
    end)
    game.dialogue.required, game.dialogue.optional = job.requiredBrief, not job.requiredBrief
end

function RC:focus()
    local run = self.run
    if run then return run.vehicle, run.job.kind end
end

function RC:actors()
    if self.state.story < 5 then return noContacts end
    local visible, count = self.visibleContacts, 0
    for _, contact in ipairs(self.contacts) do
        local trial = self:loanerTrial(contact.job)
        if (trial or not self:requirement(contact.job)) and not (contact.mat and self:readyToDrive(contact.job, trial)) then
            count = count+1
            visible[count] = contact
        end
    end
    for i = #visible, count+1, -1 do visible[i] = nil end
    return visible
end

function RC:gates()
    local run = self.run
    if run and not run.finished then return run.layout.gates, run.gate end
end

function RC:objective()
    if self.run then return self.run.objective end
end

function RC:actionLabel()
    return self.run.landing and "Rolling out on the runway" or "Return loaner"
end

function RC:finish(game)
    local run, state = self.run, self.state
    self.run = nil
    if run.trial then
        state.borrowedGear = state.borrowedGear + data.borrowedComplete - data.borrowedSelected
        state.clips = math.min(100000000, state.clips+1)
        state.qualifyingClips = math.min(100000000, state.qualifyingClips+1)
        game:followMain(missions.borrowedIndex)
        game:updateRoute()
        game.bus:emit("reward", { label = missions.borrowed.title, featured = true, published = true, event = true,
            views = data.borrowedSubs*8, subscribers = data.borrowedSubs, report = "Spider posted your loaner feature." })
        game:checkpoint()
        return
    end
    local job = run.job
    local elapsed = math.floor(run.time/cfg.step+0.5)
    local previous = state[job.best] or 0
    local best = previous == 0 or elapsed < previous
    if best then state[job.best] = elapsed end
    local nextJob = previous == 0 and data.followup[job.place]
    local result = text(game, best and "New course best %.1f s" or "Run finished in %.1f s", elapsed*cfg.step)
    local cash, subs = previous == 0 and job.cash or job.practiceCash or 0, previous == 0 and job.subs or 0
    if job.medal then
        local times, rank = run.layout.medalSeconds, 1
        if run.clean and run.time <= times[2] then rank = 3
        elseif run.clean and run.time <= times[1] then rank = 2 end
        local medal, held = data.medals[rank], state[job.medal] or 0
        if rank > held then
            local former = data.medals[held]
            state[job.medal] = rank
            subs = subs+medal.subs-former.subs
        end
        result = text(game, "%s medal  %.1f s", text(game, medal.name), elapsed*cfg.step)
    end
    game.missions:markStoryActivity()
    game.bus:emit("reward", { label = job.title, cash = cash, subscribers = subs, report = result,
        record = TrackRecords.snapshot(state, job.best, run.time) })
    if nextJob and not game.waypoint and game.missions:followSide(missions.rcIndex[job], missions.rcIndex[nextJob]) then
        game:updateRoute()
    end
    game:checkpoint()
end

function RC:stop(game, recovery)
    self.run = nil
    game:note(recovery and "The marshal recovered the loaner. Try another run." or "Loaner returned.")
    game:sound(recovery and "impact" or "select", recovery)
end

function RC:action(game)
    if not self.run.landing then self:stop(game) end
end

local function onDirt(layout, x, y)
    local gates = layout.gates
    local previous = gates[#gates]
    for _, gate in ipairs(gates) do
        local dx, dy = gate[1]-previous[1], gate[2]-previous[2]
        local rx, ry = x-previous[1], y-previous[2]
        local t = clamp((rx*dx+ry*dy)/(dx*dx+dy*dy), 0, 1)
        if (rx-dx*t)^2+(ry-dy*t)^2 <= (layout.gripWidth or 66)^2 then return true end
        previous = gate
    end
    return false
end

function RC.surface(layout, x, y)
    local height, grip = 0, 1
    for _, patch in ipairs(layout.surfaces) do
        local a = patch.area
        local inset = math.min(x-a[1], a[1]+a[3]-x, y-a[2], a[2]+a[4]-y)
        if inset >= 0 then
            height = math.max(height, patch.height*clamp(inset/patch.ramp, 0, 1))
            grip = math.min(grip, patch.grip)
        end
    end
    return height, grip
end

local function drive(space, run, dt, input)
    local car = run.vehicle
    local crawler = run.job.kind == "rcCrawler"
    local onTrack = not crawler and onDirt(run.layout, car.x, car.y)
    local power = input.throttlePosition or 0
    local braking = power <= brakeZone
    local maximum = run.job.sprint and 283 or 218
    local grip = onTrack and 1 or (crawler and car.grip or 0.57)
    if run.job.medal then
        if not onTrack then
            run.offTrack = run.offTrack+dt
            if run.offTrack > 1.5 then run.clean = false end
        else
            for _, patch in ipairs(run.layout.gravel) do
                if car.x >= patch[1] and car.x <= patch[1]+patch[3] and car.y >= patch[2] and car.y <= patch[2]+patch[4] then
                    grip = 0.68
                    break
                end
            end
        end
    end
    local speed = crawler and 61*(0.55+grip*0.45) or maximum*(0.37+grip*0.63)
    if not crawler then car.grip = grip end
    car.throttle, car.braking = power, braking
    local targetSpeed = braking and 0 or power*speed
    local accel = braking and (crawler and 210 or 375) or (crawler and 100 or 205)
    car.speed = approach(car.speed, targetSpeed, accel*dt)
    local turnRate = crawler and 2.6 or 2.9-car.speed*0.0034
    turnRate = turnRate * math.min(1, car.speed/(crawler and 15 or 36))
    car.yaw = (car.yaw+input.x*turnRate*dt)%turn
    local blend = math.min(1, dt*(braking and 20 or crawler and 19 or 3.2+grip*4.5))
    car.vx = car.vx+(math.cos(car.yaw)*car.speed-car.vx)*blend
    car.vy = car.vy+(math.sin(car.yaw)*car.speed-car.vy)*blend
    local x, y, hitX, hitY = space:move(car.x, car.y, car.vx*dt, car.vy*dt, 0, 7)
    if not near(x, y, run.layout) then return true end
    if crawler then
        local height, nextGrip = RC.surface(run.layout, x, y)
        local distance = math.sqrt((x-car.x)^2+(y-car.y)^2)
        if height-car.z > distance*0.38 and math.abs(car.speed) > 25*nextGrip+10 then
            car.lastX, car.lastY = car.x, car.y
            car.speed, car.vx, car.vy, car.slip = car.speed*0.38, car.vx*0.35, car.vy*0.35, true
            return
        end
        car.z, car.grip, car.slip = height, nextGrip, false
    end
    car.lastX, car.lastY, car.x, car.y = car.x, car.y, x, y
    if hitX or hitY then
        run.clean = false
        car.speed = car.speed*0.30
        if hitX then car.vx = 0 end
        if hitY then car.vy = 0 end
        return false, true
    end
end

local function onRunway(run, x, y, margin)
    local left, top, width, height = table.unpack(run.runway)
    return x > left+margin and x < left+width-margin and y > top+margin and y < top+height-margin
end

local function fly(space, run, dt, input)
    local plane = run.vehicle
    local airborne = plane.airborne
    local lastHeight = plane.z
    local ax, ay = input.x, input.y
    if run.landing then
        plane.throttle = 0
        plane.speed = approach(plane.speed, 0, 150*dt)
    else
        plane.throttle = input.throttlePosition or clamp(plane.throttle+(input.z or 0)*dt*0.62, 0, 1)
        plane.pitch = approach(plane.pitch, ay*0.43, 1.7*dt)
        plane.bank = approach(plane.bank, airborne and ax*1.02 or 0, 2.9*dt)
        if airborne then
            local cruise = 52+plane.throttle*150-plane.pitch*33-math.abs(plane.bank)*13
            plane.speed = approach(plane.speed, cruise, 75*dt)
            local stallAt = 63+math.abs(plane.bank)*22+math.max(0, plane.pitch)*27
            plane.stall = plane.speed < stallAt or (plane.stall and (plane.speed < stallAt+8 or plane.pitch > 0.14))
            local turnRate = math.tan(plane.bank)*142/math.max(plane.speed, 60)
            if plane.stall then turnRate = turnRate*0.55 end
            plane.yaw = (plane.yaw+turnRate*dt)%turn
            local climb = math.sin(plane.pitch)*plane.speed+(plane.speed-120)*0.055-math.abs(plane.bank)*5
            if plane.stall then climb = math.min(-36, climb-29) end
            plane.vz = approach(plane.vz, climb, 112*dt)
            plane.z = clamp(plane.z+plane.vz*dt, 0, run.layout.ceiling)
        else
            plane.speed = approach(plane.speed, plane.throttle*194, 101*dt)
            plane.yaw = (plane.yaw+ax*1.2*math.min(plane.speed/45,1)*dt)%turn
            if plane.speed >= takeoffSpeed and plane.pitch > 0.11 and onRunway(run, plane.x, plane.y, 6) then
                plane.airborne, plane.stall, plane.z, plane.vz = true, false, 0.5, 8
            end
        end
    end
    plane.vx = math.cos(plane.yaw)*plane.speed+(plane.airborne and run.windX or 0)
    plane.vy = math.sin(plane.yaw)*plane.speed+(plane.airborne and run.windY or 0)
    local x, y, hitX, hitY = space:move(plane.x, plane.y, plane.vx*dt, plane.vy*dt, math.max(0, plane.z-3), 8)
    if hitX or hitY or not near(x, y, run.layout) then return true end
    plane.lastX, plane.lastY, plane.lastZ, plane.x, plane.y = plane.x, plane.y, lastHeight, x, y
    if (run.landing or not plane.airborne) and not onRunway(run, x, y, 0) then return true end
    if airborne and plane.z <= 0 then
        local aligned = math.abs(math.sin(plane.yaw)) <= 0.26 and math.abs(plane.vy) <= 34
        local gentle = plane.vz >= -32 and not plane.stall and math.abs(plane.bank) <= 0.38
        if not (onRunway(run, x, y, 6) and aligned and gentle and plane.speed <= landingSpeed) then
            return true
        end
        plane.airborne, plane.vz = false, 0
        if run.finished then
            local left, _, width = table.unpack(run.runway)
            local east = math.cos(plane.yaw) > 0
            local remaining = east and left+width-x or x-left
            if remaining < plane.speed^2/300+12 then return true end
            plane.yaw = east and 0 or math.pi
            run.landing = true
        end
        return false, false, true
    end
end

function RC:update(game, dt, input)
    local run = self.run
    local plane = run.job.kind == "rcPlane"
    if run.throttleReady == false then
        run.throttleReady = (input.throttlePosition or 0) <= brakeZone
        if not run.throttleReady then return end
    end
    if plane then run.windX, run.windY = self:windAt(run.job.place, game.elapsed) end
    local move = plane and fly or drive
    local recovery, hit, touched = move(game.space, run, dt, input)
    if recovery then self:stop(game, true); return end
    local vehicle = run.vehicle
    if touched then
        game:sound("rcRollout", true)
        self:refreshObjective(game)
    end
    run.impactCooldown = math.max(0, run.impactCooldown-dt)
    if (hit or vehicle.slip or vehicle.stall) and run.impactCooldown <= 0 then
        game:sound(hit and "impact" or vehicle.stall and "rcStall" or "rcSlip", true)
        if vehicle.slip then game:note("Tires slipping. Ease off the power on the ramp.") end
        if vehicle.stall then game:note("Stall. Ease the nose down and add power.") end
        run.impactCooldown = 0.65
    end
    if run.landing then
        if run.vehicle.z <= 0.2 and run.vehicle.speed <= 1 then self:finish(game) end
        return
    end
    if run.finished then return end
    run.time = run.time+dt
    local gate = run.layout.gates[run.gate]
    local crossed, _, fraction = Course.crossed(gate, vehicle)
    if not crossed then return end
    if plane then
        local height = vehicle.lastZ+(vehicle.z-vehicle.lastZ)*fraction
        if not vehicle.airborne or height < gate[6] or height > gate[7] then
            game:note("Missed the arch height. Circle back for it.")
            game:sound("select")
            return
        end
    elseif run.job.kind == "rcCrawler" and vehicle.z < gate[6] then
        game:note("Climb onto the marked slab before crossing.")
        game:sound("select")
        return
    end
    local lap = Course.advance(run)
    if lap then
        game:sound(Course.lapSound(run, "rcLap"), true)
    else
        game:sound("gate")
    end
    if run.finished and not plane then self:finish(game); return end
    self:refreshObjective(game)
end

return RC
