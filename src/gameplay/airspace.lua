local content = require("data.airspace")
local missions = require("data.missions")
local licensing = require("data.part107")
local Entrances = require("world.entrances")
local FAAArt = require("engine.faa_art")
local step = require("config").step
local deckBit = require("data.expansion").bits.deck
local mathx = require("engine.mathx")
local distance2 = mathx.distance2

local Airspace = {}
Airspace.__index = Airspace
Airspace.room = content.room
Airspace.intro = content.intro

local function near(actor, point, radius)
    return point and distance2(actor.x, actor.y, point[1], point[2]) <= radius^2
end

local function contactAvailable(state)
    return state.story >= 5 and (state.faaCase == 1 or (state.mallWins >= 1 and state.expDone & deckBit ~= 0))
end

local function streetStage(state)
    if state.faaCase >= 2 then return 3 end
    if state.mallWins < 1 then return 0 end
    return state.expDone & deckBit ~= 0 and 2 or 1
end

function Airspace.prepare(map)
    map.faaInterior = content.room
    map.faaHq = map.faaHq or { 2718, 603 }
    map.faaStaging = map.faaStaging or { 2461, 785 }
    map.faaShot = map.faaShot or { 2420, 743 }
end

function Airspace.new(map, state)
    Airspace.prepare(map)
    state.faaCase = state.faaCase or 0
    local self = setmetatable({ map = map, state = state, officers = {}, custodyTime = 0 }, Airspace)
    for i, point in ipairs(map.faaPatrol or {}) do
        self.officers[i] = { kind = "faaOfficer", x = point[1], y = point[2],
            path = point, phase = i*0.29, line = i%#content.patrolTalk }
    end
    self.holt = { kind = "faaOfficer", x = 256, y = 105, supervisor = true, id = "holt" }
    self.clerk = { kind = "faaOfficer", x = 401, y = 147, intern = true, id = "examDesk" }
    local tip = map.faaStaging
    self.vega = { kind = "ped", style = 10, x = tip[1]-15, y = tip[2]+6, contact = "faaStaging", id = "vega" }
    self.shutter = { kind = "faaShutter", x = map.faaShot[1], y = map.faaShot[2]-8, closed = 0 }
    self.peek = { kind = "faaPeek", x = 0, y = 0, heat = 0 }
    self.cruiser = { kind = "car", x = map.faaParking[1], y = map.faaParking[2], faaCruiser = true }
    self.response = { kind = "car", x = map.faaStaging[1]+54, y = map.faaStaging[2]-48,
        vertical = true, faaCruiser = true }
    self.stopper = { kind = "faaOfficer", x = map.faaCorner[1]+32, y = map.faaCorner[2]-24, contact = "faaCorner" }
    return self
end

function Airspace:branch()
    local phase = self.state.faaCase
    if phase == 3 then return nil, "COMPLETE" end
    if phase == 2 then return content.steps.custody, "ACTIVE" end
    if phase == 1 then return content.steps.launch, "ACTIVE" end
    if not contactAvailable(self.state) then
        local requirement = self.state.story < 5 and "Finish First Flight" or "Finish One More Take"
        return nil, "LOCKED", requirement
    end
    return content.steps.contact, "AVAILABLE"
end

function Airspace:stagingReady()
    return self.state.faaCase < 2 and contactAvailable(self.state)
end

function Airspace:examBranch()
    if self.state.partCert == 1 then return nil, "COMPLETE" end
    if self.state.faaCase < 3 then return nil, "LOCKED", "Finish Unauthorized Upload" end
    return licensing.branch, "AVAILABLE"
end

function Airspace:examResult(game, score)
    if game.room ~= self.map.faaInterior or not self:examBranch() or self.state.examRetry > 0 then return end
    local state = self.state
    state.examAnswers = 0
    if score >= licensing.pass then
        state.partCert, state.examSeed = 1, 0
        game:followMain(missions.examIndex)
    else
        state.examSeed = (state.examSeed-1+game.random(99999999))%100000000+1
        state.examRetry = math.floor(licensing.retrySeconds/step+0.5)
    end
    game:checkpoint()
end

function Airspace:objective(game)
    if self.state.faaCase == 2 then return content.steps.custody end
    if game and game.room == self.map.faaInterior and self:examBranch() then return licensing.desk end
    if not self.case then return end
    if self.case.captured then return content.steps.returnFlight end
    if self.case.missed then return content.steps.retry end
    return content.steps.shot
end

function Airspace:speech(focus)
    if streetStage(self.state) == 0 then return end
    for _, officer in ipairs(self.officers) do
        if distance2(focus.x, focus.y, officer.x, officer.y) < 65^2 then
            officer.line = officer.line%#content.patrolTalk+1
            return officer, content.patrolTalk[officer.line]
        end
    end
end

function Airspace:approachSidewalk(game, dt)
    local corner, officer = self.map.faaCorner, self.stopper
    if self.state.sidewalkStop == 1 or game.drone.active or game.mounted or game:resultPending()
        or not near(game.player, corner, 64) then
        self.approaching = false
        officer.x, officer.y = corner[1]+32, corner[2]-24
        return
    end
    self.approaching = true
    local dx, dy = game.player.x-officer.x, game.player.y-officer.y
    officer.facing = mathx.facing(dx, dy)
    local distance = math.sqrt(dx*dx+dy*dy)
    if distance > 24 then
        local step = math.min(distance-20, 112*dt)/distance
        officer.x, officer.y = officer.x+dx*step, officer.y+dy*step
        return
    end
    game:talk(content.sidewalk, function()
        self.state.sidewalkStop, self.approaching = 1, false
        game.missions:heardConversation("faaCorner")
        game:note("Sidewalk Stop complete.")
        game:checkpoint()
    end)
    game:sound("faaRadio")
    game.dialogue.optional = true
    return true
end

function Airspace:interaction(game)
    if game.room == self.map.faaInterior then
        if self.state.faaCase == 2 then return "faa", "Continue the interview", "question" end
        if Entrances.atExit(game) then return "faa", "Exit FAA headquarters", "leave" end
        if near(game.player, self.map.faaInterior.examDesk, 30) then
            if self.state.partCert == 1 then return "faa", "Check your Part 107 certificate", "examIssued" end
            if self:examBranch() then
                if self.state.examRetry > 0 then
                    local tr = game.platform.tr or function(s) return s end
                    return "faa", string.format(tr("Retake in %ds"), math.ceil(self.state.examRetry*step)), "examWait"
                end
                return "faa", "Take the Part 107 test", "exam"
            end
        end
        if distance2(game.player.x, game.player.y, self.holt.x, self.holt.y) <= 39^2 then
            return "faa", "Talk to Deputy Holt", "visitor"
        end
        return
    end
    if game.inside or game.mounted or self.state.story < 5 then return end
    if Entrances.at(game, "faaHq") then return "faa", "Enter FAA headquarters", "enter" end
    if not near(game.player, self.map.faaStaging, 29) or not self:stagingReady() then return end
    if self.state.faaCase == 0 then return "faa", "Hear Vega's tip about the loading door", "tip" end
    if self.state.faaCase == 1 then
        return "flightLaunch", "Launch"
    end
end

function Airspace:interact(game, action)
    if action == "tip" then
        game:talk(content.briefing, function()
            self.state.faaCase = 1
            if game.trackFAA then game:trackFAA() end
            game:note("Ready to film the loading door. Launch from the fence.")
            game:checkpoint()
        end)
        game.dialogue.optional = true
    elseif action == "question" then
        if self.custodyTime >= 1.1 then self:question(game) end
    elseif action == "enter" then
        game:useDoor(true, self.map.faaInterior)
    elseif action == "leave" then
        game:useDoor(false)
    elseif action == "visitor" then
        game:talk(content.visitor)
    elseif action == "exam" or action == "examIssued" then
        local function finish()
            if action == "exam" then game.menuRequest = "partExam"
            else game:note("Part 107 on file. Paid filming jobs are open.") end
        end
        if self.state.elliotSeen ~= 1 then game:talk(licensing.intake, finish)
        else finish() end
    elseif action == "examWait" then
        game:note("The terminal is cooling down. Try again in a moment.")
    end
end

function Airspace:launchDenied(game)
    if game.room == self.map.faaInterior then return "Flying is prohibited inside headquarters." end
    if game.inside or not near(game.player, self.map.faaStaging, 29) then return end
    if self.state.faaCase == 1 and game.mounted then return "Dismount at the service fence." end
    if self.state.faaCase == 0 and contactAvailable(self.state) then return "Hear Vega's tip before launching." end
end

function Airspace:launchesCase(game)
    return not game.inside and self.state.faaCase == 1 and near(game.player, self.map.faaStaging, 29)
end

function Airspace:onLaunch(game, job)
    self.watch, self.case = nil, nil
    if self.state.story < 5 then return end
    if game.room == self.map.interior or game.room == self.map.faaInterior then return end

    local player, map = game.player, self.map
    local profile
    if self:launchesCase(game) then
        self.case, profile = {}, "case"
        self.shutter.closed = 0
    elseif game.room == map.mallInterior or job and (job.place == "mallService" or job.suspect) then
        profile = "watch"
    elseif job and (job.pressure or job.betrayal or job.carry) then
        profile = "story"
    elseif job and (job.permit or job.place == "meadowArena" or job.place == "followPad" or job.place == "stormPad")
        or game.encounters.run and near(player, map.voltBison, 43)
        or near(player, map.parkFlightPad, 147) then
        profile = "permit"
    elseif not game.inside and streetStage(self.state) > 0 then
        profile = "street"
    end
    if not profile then return end
    self.watch = { profile = profile, room = game.room, heat = 0, exposure = 0, stage = streetStage(self.state) }
    local peek = self.peek
    peek.x, peek.y, peek.heat = player.x+63, player.y+32, 0
    if profile == "case" then
        peek.x, peek.y = map.faaShot[1]+28, map.faaShot[2]+21
    end
end

function Airspace:status(now)
    local watch = self.watch
    if not watch then return end
    if watch.heat == 0 then return end
    if watch.heat >= 4 then return watch.heat, "FAA LAND ORDER" end
    if watch.profile == "watch" or watch.heat < 3 then
        return watch.heat, "FAA WATCHING", now and watch.warningUntil and now < watch.warningUntil
    end
    return watch.heat, "FAA WARNING"
end

local function streetExposure(game, watch, dt)
    local d, map = game.drone, game.map
    local monitored = near(d, map.garageDeck, 300) or near(d, map.faaStaging, 325)
        or near(d, map.faaHq, 270) or near(d, map.floodwayHarbor, 291)
    local roof = game.space:floor(d.x, d.y, 16)
    local closePass = roof > 0 and math.abs(roof-d.z) <= 14
    local rate = (monitored and 0.77 or 0) + (closePass and 0.62 or 0)
    watch.exposure = math.max(0, watch.exposure+(rate > 0 and rate or -0.38)*dt)
end

function Airspace:setHeat(game, heat)
    local watch = self.watch
    if heat <= watch.heat then return end
    watch.heat, self.peek.heat = heat, heat
    if heat == 1 then
        watch.warningUntil = game.elapsed+3.4
        game:sound("faaRadio")
    elseif heat == 2 and watch.profile == "watch" then
        game:sound("faaRadio")
    elseif heat == 3 and watch.profile == "street" then
        game:note("FAA warning. Return and land.")
        game:sound("faaRadio", true)
    elseif heat >= 4 then
        game:sound("faaSiren", true)
    end
end

function Airspace:updateWatch(game, dt)
    local watch = self.watch
    if watch.profile == "permit" then return end
    if watch.profile == "street" then streetExposure(game, watch, dt)
    else watch.exposure = watch.exposure+dt end

    local age = watch.exposure
    if watch.profile == "watch" then
        if age >= 16 then self:setHeat(game, 2)
        elseif age >= 2.5 then self:setHeat(game, 1) end
    elseif watch.profile == "story" then
        local scripted = game.expansion:status()
        self:setHeat(game, math.max(scripted or 0, age >= 2.5 and 1 or 0))
    elseif watch.profile == "case" then
        if age >= 2 then self:setHeat(game, 1) end
    elseif watch.stage == 1 then
        if age >= 16 then self:setHeat(game, 2)
        elseif age >= 5 then self:setHeat(game, 1) end
    elseif age >= (watch.stage == 3 and 24 or 32) then
        self:setHeat(game, 4)
        game:note("FAA land order. Flight ended.")
        game:returnDrone()
    elseif age >= (watch.stage == 3 and 10 or 15) then
        self:setHeat(game, 3)
    elseif age >= 5 then
        self:setHeat(game, 1)
    end
end

function Airspace:update(game, dt)
    if self.state.examRetry > 0 then
        self.state.examRetry = math.max(0, self.state.examRetry-1)
        if self.state.examRetry == 0 then game:checkpoint() end
    end
    if self.state.faaCase == 2 and game.room == self.map.faaInterior then
        self.custodyTime = self.custodyTime+dt
        if self.custodyTime >= 1.1 and not game.dialogue then self:question(game) end
        return true
    end
    local d = game.drone
    if not game.inside and streetStage(self.state) > 0 then
        local focus = d.active and d or game.player
        for _, actor in ipairs(self.officers) do
            local path = actor.path
            if near(focus, path, 750) then
                local phase = (game.elapsed*0.16+actor.phase)%2
                local along = 1-math.abs(phase-1)
                local dx, dy = path[3]-path[1], path[4]-path[2]
                local direction = phase < 1 and 1 or -1
                actor.facing = mathx.facing(direction*dx, direction*dy)
                actor.x, actor.y = path[1]+dx*along, path[2]+dy*along
            end
        end
        if self.state.mallWins > 0 and self:approachSidewalk(game, dt) then return true end
    end
    if not d.active or d.returning or not self.watch then return false end
    self:updateWatch(game, dt)
    local case = self.case
    if not case then return false end
    local shot = self.map.faaShot
    local moving = d.vx*d.vx+d.vy*d.vy >= 22^2
    if not case.shutterTime and moving and near(d, shot, 68) then
        case.shutterTime = 0
        game:sound("faaShutter")
    end
    if not case.shutterTime then return false end
    case.shutterTime = case.shutterTime+dt
    self.shutter.closed = math.min(1, case.shutterTime/3.2)
    if case.shutterTime >= 3.2 then
        case.missed = true
        game:returnDrone()
    elseif near(d, shot, 29) and moving then
        case.captured = true
        if game.clip then game.clip.gaps = math.max(game.clip.gaps, 1) end
        self:setHeat(game, 4)
        game:note("Loading door filmed. An FAA officer is taking you in.")
        game:returnDrone()
    end
    return false
end

function Airspace:finish(game)
    local captured = self.case and self.case.captured
    self:cancelFlight()
    if not captured or self.state.faaCase ~= 1 then return end
    self.state.faaCase, self.custodyTime = 2, 0
    game.waypoint, game.stream, game.notice = nil, nil, nil
    game:transition(true, self.map.faaInterior)
    game:sound("faaCustody", true)
end

function Airspace:cancelFlight()
    self.watch, self.case = nil, nil
end

function Airspace:question(game)
    if game.dialogue then return end
    game:talk(content.interview, function()
        self.state.faaCase = 3
        game:followMain(missions.airspaceIndex)
        game.missions:clearCompletedTrack()
        game:transition(false)
        game:note("Released with a warning.")
        game:sound("faaLatch", true)
        if self.state.partCert == 0 then
            game:talk(licensing.advice)
            game.dialogue.optional = true
        end
    end)
    game.dialogue.required = true
    if not game.intro then game:sound("faaInterview") end
end

function Airspace:renderActors(renderer, game)
    if game.room == self.map.faaInterior then
        renderer:collect(self.holt, game.camera, 29)
        if self.state.faaCase == 3 then renderer:collect(self.clerk, game.camera, 29) end
        return
    end
    if not game.inside and streetStage(self.state) > 0 then
        for _, actor in ipairs(self.officers) do renderer:collect(actor, game.camera, 29) end
        renderer:collect(self.cruiser, game.camera, 36)
        if self.approaching then renderer:collect(self.stopper, game.camera, 29) end
        local watch = self.watch
        if self.state.faaCase == 1 or watch and watch.heat >= 3 then
            self.response.flash = watch and watch.heat >= 3
            if watch and watch.profile == "story" then
                self.response.x, self.response.y = game.player.x+89, game.player.y+65
            else
                self.response.x, self.response.y = self.map.faaStaging[1]+54, self.map.faaStaging[2]-48
            end
            renderer:collect(self.response, game.camera, 36)
        end
        if self:stagingReady() then
            renderer:collect(self.vega, game.camera, 26)
            renderer:collect(self.shutter, game.camera, 53)
        end
    end
    local watch = self.watch
    if watch and watch.heat > 0 and watch.room == game.room then renderer:collect(self.peek, game.camera, 46) end
end

function Airspace:renderSprite(renderer, game, entry)
    local p, a = renderer.p, entry.actor
    if a.kind ~= "faaPeek" and a.kind ~= "faaOfficer" and a.kind ~= "faaShutter" then return false end
    local x, y, z = entry.x, entry.y, game.camera.scale/100
    if a.kind == "faaOfficer" then
        FAAArt.uniform(p, x, y, z, a.supervisor, a.intern, a.step, a.facing, a.indoors)
        return true
    end
    if a.kind == "faaShutter" then
        p.shade(x-29*z, y-4*z, 58*z, 13*z, 0x202b3d, 64)
        p.fill(x-29*z, y-29*z, 58*z, 25*z, 0x262f3f)
        p.fill(x-24*z, y-27*z, 48*z, 23*z, 0x141c2b)
        p.fill(x-23*z, y-28*z, 46*z, 5*z, 0x5d626f)
        local rows = math.floor(a.closed*6)
        for i = 1, rows do
            p.fill(x-22*z, y+(-26+i*3)*z, 44*z, 2*z, i%2 == 0 and 0x9c9290 or 0x746d72)
        end
        p.fill(x-10*z, y-31*z, 20*z, 3*z, 0xaa856d)
        p.fill(x+25*z, y-15*z, 2*z, 4*z, 0xe48369)
        return true
    end
    local lean = math.sin(game.elapsed*2.1)*3*z
    x = x+lean
    p.fill(x-10*z, y-26*z, 20*z, 15*z, 0x294f88)
    p.fill(x-7*z, y-33*z, 14*z, 14*z, 0xb78a68)
    FAAArt.cap(p, x, y-40*z, z*1.25, "s")
    p.fill(x-6*z, y-26*z, 12*z, 3*z, 0x1a2334)
    p.fill(x-18*z, y-17*z, 5*z, 6*z, 0xbd9777)
    p.fill(x+13*z, y-17*z, 5*z, 6*z, 0xbd9777)
    for i = -3, 3 do
        p.fill(x+i*10*z-4*z, y-14*z, 8*z, 18*z, (i%2 == 0) and 0x625660 or 0x716064)
    end
    p.fill(x-38*z, y-14*z, 76*z, 3*z, 0x938076)
    p.fill(x-38*z, y+1*z, 76*z, 2*z, 0x302e40)
    if a.heat >= 2 then
        p.fill(x+16*z, y-24*z, 8*z, 9*z, 0x242d38)
        p.line(x+21*z, y-24*z, x+23*z, y-30*z, 0x999fae)
        if math.floor(game.elapsed*4)%2 == 0 then
            p.fill(x+19*z, y-23*z, 2*z, 2*z, a.heat >= 4 and 0xf27b6c or 0x8ddbc2)
        end
    end
    return true
end

function Airspace:renderScene(game)
    if game.room ~= self.map.faaInterior or self.state.faaCase ~= 2 then return false end
    local p, translate = game.platform, game.platform.tr or function(value) return value end
    p.fill(0, 0, 480, 320, 0x101523)
    p.fill(0, 36, 480, 126, 0x17232e)
    p.fill(20, 41, 440, 83, 0x111824)
    p.fill(25, 46, 430, 73, 0x283a46)
    for x = 34, 447, 12 do p.fill(x, 48, 3, 67, 0x243541) end
    p.fill(0, 124, 480, 5, 0x0b111c)
    p.fill(0, 162, 480, 158, 0x182337)
    p.tri(196, 26, 284, 26, 378, 267, 0x374451)
    p.tri(196, 26, 378, 267, 100, 267, 0x374451)
    p.fill(190, 18, 100, 10, 0x0b1019)
    p.fill(195, 24, 90, 4, 0xe3d7b9)
    p.fill(164, 149, 152, 62, 0x172232)
    p.fill(160, 143, 160, 44, 0x495261)
    p.fill(164, 144, 152, 2, 0x85919a)
    FAAArt.uniform(p, 239, 151, 2.15, true)
    FAAArt.seal(p, 240, 76, 1)
    p.fill(249, 151, 36, 13, 0x1e293b)
    p.fill(251, 152, 31, 7, 0x303e4e)
    p.fill(275, 154, 3, 3, 0xe47173)
    p.fill(196, 164, 23, 13, 0xc9bd9c)
    p.fill(198, 167, 18, 1, 0x827f71)
    p.fill(198, 171, 12, 1, 0x827f71)
    p.fill(220, 188, 38, 30, 0x181e31)
    p.fill(227, 184, 24, 11, 0x272c3d)
    p.fill(14, 133, 107, 29, 0x101826)
    p.fill(19, 141, 4, 4, 0xdf6b75)
    p.text(29, 138, translate("INTERVIEW 02"), 0xc4b5a9, "tiny")
    p.text(29, 150, translate("RECORDING"), 0x9a8f97, "tiny")
    if self.custodyTime < 1.1 then
        p.shade(0, 0, 480, 320, 0x030811, 44*(1-self.custodyTime/1.1))
        p.text(158, 248, translate("FAA HEADQUARTERS"), 0xf2d7a3, "normal")
        p.text(170, 273, translate("DETENTION INTAKE"), 0xbdb2ac, "tiny")
    end
    return true
end

return Airspace
