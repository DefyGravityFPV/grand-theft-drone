local content = require("data.encounters")
local missions = require("data.missions")
local Course = require("gameplay.course")
local Progress = require("engine.content_progress")
local distance2 = require("engine.mathx").distance2
local Encounters = {}
Encounters.__index = Encounters

local function format(game, key, value)
    local translate = game.platform.tr
    return string.format(translate and translate(key) or key, value)
end

local function showParkKarma(game)
    local total = 0
    for _, discussion in pairs(content.discussions) do
        if discussion.parkKarma and game.state[discussion.save] == 1 then total = total+1 end
    end
    local message = total == 1 and "+1 Reddit Karma. %d total. Mod material. Someday." or "+1 Reddit Karma. %d total."
    game:note(format(game, message, total))
end

function Encounters.new(map, state)
    local pad = map.parkFlightPad
    local self = setmetatable({ actors = {}, map = map, state = state, raceSteps = {}, cameraDrones = {}, parkDrones = {
        { kind = "parkDrone", x = pad[1]-65, y = pad[2]-61, z = 20, style = 0 },
        { kind = "parkDrone", x = pad[1]+65, y = pad[2]-61, z = 26, style = 0 },
    } }, Encounters)
    for i = 1, #map.teamCourse.gates do
        local prompt = i == #map.teamCourse.gates and "Cross the finish stripe"
            or "Fly through the next gate"
        self.raceSteps[i] = { title = content.team.launch.title, text = prompt, gate = i }
    end
    for _, person in ipairs(content.cast) do
        local point = map[person.district]
        if point then
            local actor = { id = person.id, district = person.district, kind = "ped", style = person.style,
                x = point[1]+person.x, y = point[2]+person.y, facing = person.facing, controller = person.controller }
            self.actors[#self.actors+1] = actor
            if actor.controller then
                self.cameraDrones[#self.cameraDrones+1] = { kind = "cameraDrone", pilot = actor,
                    x = actor.x-35, y = actor.y-25, z = 29 }
            end
        end
    end
    return self
end

function Encounters:inPark(actor)
    local area = self.map.redditGrounds
    return actor.x >= area[1] and actor.x <= area[1]+area[3]
        and actor.y >= area[2] and actor.y <= area[2]+area[4]
end

function Encounters:district(focus)
    local pad, alley = self.map.voltBison, self.map.devAlley
    if self:inPark(focus) then return "/r/fpv PARK" end
    if distance2(focus.x, focus.y, self.map.skatePark[1], self.map.skatePark[2]) < 155^2 then return "EAST RIDGE SKATE PLAZA" end
    if pad and distance2(focus.x, focus.y, pad[1], pad[2]) < 380^2 then return "BLUE BEAST" end
    if alley and distance2(focus.x, focus.y, alley[1], alley[2]) < 80^2 then return "PATCH ALLEY" end
end

function Encounters:updatePark(time, focus)
    local pad = self.map.parkFlightPad
    if distance2(focus.x, focus.y, pad[1], pad[2]) > 530^2 then return end
    for i, drone in ipairs(self.parkDrones) do
        local phase = time*(0.8+i*0.13)+i*2.7
        drone.x = pad[1]-9+math.sin(phase)*(126-i*9)
        drone.y = pad[2]-85+math.cos(phase)*(36-i*3)
        drone.z = 18+i*4+math.cos(phase)*3
    end
end

function Encounters:updateCameraDrones(time, focus)
    for i, drone in ipairs(self.cameraDrones) do
        local pilot = drone.pilot
        if distance2(focus.x, focus.y, pilot.x, pilot.y) < 560^2 then
            drone.x = pilot.x-35+math.sin(time*0.37+i)*14
            drone.y = pilot.y-25+math.cos(time*0.3+i)*6
            drone.z = 29+math.sin(time*1.2+i)*2
        end
    end
end

function Encounters:actorVisible(actor)
    if content.arenaGuests[actor.id] and self.state.story < 5 then return false end
    return actor.district == "devAlley" or not content.discussionRequirement(self.state, actor.district)
end

function Encounters:localSpeech(focus)
    local inPark = self:inPark(focus)
    local linesByPilot = inPark and content.parkSpeech or content.cameraSpeech
    local nearest, best = nil, 83^2
    for _, actor in ipairs(self.actors) do
        if linesByPilot[actor.id] and (inPark or actor.controller) and self:actorVisible(actor) then
            local distance = distance2(focus.x, focus.y, actor.x, actor.y)
            if distance < best then nearest, best = actor, distance end
        end
    end
    if nearest then
        local lines = linesByPilot[nearest.id]
        nearest.speech = (nearest.speech or 0)%#lines+1
        return nearest, lines[nearest.speech]
    end
end

function Encounters:interaction(game)
    local pilot, nearest, best = game.player, nil, 31^2
    for _, actor in ipairs(self.actors) do
        local distance = distance2(pilot.x, pilot.y, actor.x, actor.y)
        if distance < best and self:actorVisible(actor) and not content.discussionRequirement(game.state, actor.district) then
            nearest, best = actor, distance
        end
    end
    if not nearest then return end

    local discussion = content.discussions[nearest.district]
    if discussion then
        return nearest.district, self:discussionPrompt(game.state, nearest.district)
    end
    if nearest.id == "shaggs" and game.state.story >= 5 then
        if self.run then return "cancelTeam", "Cancel Blue Beast run" end
        return "shaggs", content.team.requirement(game.state) or "Try the Blue Beast line"
    end
    return nearest.id, format(game, "Talk to %s", content.people[nearest.id].name)
end

function Encounters:discussionPrompt(state, key)
    local discussion = content.discussions[key]
    return discussion.save and state[discussion.save] == 1 and discussion.revisit or discussion.start
end

function Encounters:beerClip(game)
    if game.state.beerTalk ~= 1 then return end
    for _, clip in ipairs(content.beerClips) do
        if not Progress.complete(game.state, clip.id) and Progress.canRecord(game.state, clip.id) then return clip end
    end
end

function Encounters:boothPrompt(game)
    local clip = self:beerClip(game)
    if clip then return game.elapsed < (self.beerClipAt or 0) and "Wait for the next booth replay" or clip.title end
    return self:discussionPrompt(game.state, "beerGoggles")
end

function Encounters:boothGuest(game)
    if game.elapsed >= (self.beerClipAt or 0) then return self:beerClip(game) end
end

local function boothDialogue(game, lines)
    if game:barSpiderAvailable() then return lines end
    local hosted = {}
    for i, line in ipairs(lines) do
        hosted[i] = line[1] == "spider" and { "bot", line.withBot or line[2], line[3] } or line
    end
    return hosted
end

function Encounters:interact(game, key, finish)
    local discussion = content.discussions[key]
    if discussion then
        local debate = key == "redditPark"
        if content.discussionRequirement(game.state, key) then return end
        if discussion.room and game.room ~= game.map[discussion.room] then return end
        local clip = key == "beerGoggles" and self:beerClip(game)
        if clip then
            if game.elapsed < (self.beerClipAt or 0) then game:note("Give us a minute to cue the next clip."); return end
            game:talk(boothDialogue(game, clip.lines), function()
                Progress.finish(game.state, clip.id)
                self.beerClipAt = game.elapsed+45
                game:checkpoint()
            end)
            game.dialogue.optional = true
            return
        end
        if not discussion.save then
            local lines = discussion.lines
            if discussion.replies then
                self.replyTurns = self.replyTurns or {}
                local turn = self.replyTurns[key] or 0
                if turn > 0 then lines = discussion.replies[turn] end
                self.replyTurns[key] = (turn+1)%(#discussion.replies+1)
            end
            game:talk(lines, finish)
            game.dialogue.optional = true
            return
        end
        local required = debate and game.state.parkTalk == 0
        local lines = game.state[discussion.save] == 1 and discussion.revisitLines or discussion.lines
        if key == "beerGoggles" then lines = boothDialogue(game, lines) end
        game:talk(lines, function()
            game.missions:heardConversation(key)
            local firstVisit = game.state[discussion.save] ~= 1
            if firstVisit then
                game.state[discussion.save] = 1
                if key == "beerGoggles" then self.beerClipAt = game.elapsed+45 end
                if debate then
                    game:followMain(missions.parkIndex)
                    game.missions:clearCompletedTrack()
                else
                    if key == "devAlley" and game.state.foodPaid == 1 then game:followMain(missions.food.trackIndex) end
                    if not discussion.parkKarma then game:note(discussion.complete) end
                    game:sound("progress")
                end
            end
            if debate and game.state.parkPaid == 0 then
                game.state.parkPaid = 1
                game.bus:emit("reward", discussion.reward)
            end
            if firstVisit and discussion.parkKarma then showParkKarma(game) end
            game:checkpoint()
        end)
        game.dialogue.required, game.dialogue.optional = required, not required
    elseif key == "cancelTeam" then
        self.run = nil
        game:note("Blue Beast run cancelled.")
    elseif key == "shaggs" and game.state.story >= 5 then
        local requirement = content.team.requirement(game.state)
        if requirement then
            game:talk({ { "shaggs", requirement } })
            return
        end
        game:talk(content.dialogue.team, function()
            if content.team.requirement(game.state) then return end
            self.run = { gate = 0, time = 0 }
            game:note("Blue Beast line ready.")
            game:sound("progress")
        end)
        game.dialogue.optional = true
    elseif content.arenaGuests[key] then
        if game.state.story < 5 then return end
        local place = content.arenaGuests[key]
        game:talk(content.dialogue[key], function()
            game.missions:heardConversation(place)
            game:checkpoint()
        end)
        game.dialogue.optional = true
    else
        game:talk(content.dialogue[key == "shaggs" and "teamLocked" or key])
        if key == "lane" or key == "glen" then game.dialogue.optional = true end
    end
end

function Encounters:objective(game)
    local run = self.run
    if game.inside or not run or content.team.requirement(game.state) then return end
    if run.gate == 0 then
        if not game.drone.active then return content.team.launch end
        return
    end
    return self.raceSteps[run.gate] or content.team.land
end

function Encounters:canLaunch(game)
    if game.inside or not self.run or self.run.gate ~= 0 then return end
    local pad, pilot = self.map.voltBison, game.player
    if distance2(pilot.x, pilot.y, pad[1], pad[2]) >= self.map.teamCourse.padRadius^2 then return end
    local requirement = content.team.requirement(game.state)
    if requirement then return requirement end
    if game.mounted then return "Dismount on the launch pad." end
    return nil, true
end

function Encounters:startFlight(game)
    local _, ready = self:canLaunch(game)
    if not ready then return end
    local gates = self.map.teamCourse.gates
    self.run = Course.newRun(gates)
    self.run.wearAtStart = game.state.wear
    return gates
end

function Encounters:updateFlight(game, dt)
    local run, d = self.run, game.drone
    if game.inside or not d.active or d.returning or not run or run.gate == 0 or run.finished then return end
    run.time = run.time + dt
    if Course.raceCrossed(game, run.gates[run.gate]) then
        local repeated = run.lap > 1
        game.bus:emit("teamGate", run.gate)
        if Course.advance(run) then game:sound(Course.lapSound(run), true)
        elseif repeated then game:sound("gate") end
    end
end

function Encounters:finishFlight(game, landed)
    local run = self.run
    if not run or run.gate == 0 then return end
    self.run = nil
    if not landed then return end
    if not run.finished then
        game:note("Run incomplete. Try another launch.")
        return
    end
    local time = math.max(1, math.ceil(run.time))
    local previous = game.state.teamCircuitBest or 0
    local report = format(game, "Blue Beast cleared in %ds", time)
    if previous == 0 or time < previous then
        game.state.teamCircuitBest = time
        report = format(game, "New Blue Beast circuit best %ds", time)
    end
    if previous == 0 then
        local gold = run.time < self.map.teamCourse.goldSeconds and game.drone.wear == run.wearAtStart
        if gold then report = format(game, "Blue Beast gold in %ds", time) end
        return { title = "Blue Beast Flight Line", subs = gold and 450 or 350, report = report,
            recordKey = "teamCircuitBest", raceTime = time }
    end
    return { title = "Blue Beast Flight Line", report = report, recordKey = "teamCircuitBest", raceTime = time }
end

return Encounters
