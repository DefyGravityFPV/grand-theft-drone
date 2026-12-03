local cfg = require("config")
local arcade = require("data.arcade")
local Entrances = require("world.entrances")
local mathx = require("engine.mathx")
local Camera = require("engine.camera")
local Space = require("engine.collision")
local Events = require("engine.events")
local Save = require("engine.save")
local Progress = require("engine.content_progress")
local redTagNews = "news.red-tag-faa"
local Flight = require("gameplay.flight")
local Course = require("gameplay.course")
local Clips = require("gameplay.clips")
local Spots = require("gameplay.flight_spots")
local Career = require("gameplay.career")
local Mavix = require("gameplay.mavix_career")
local Loadout = require("gameplay.loadout")
local Missions = require("gameplay.missions")
local MissionHistory = require("gameplay.mission_history")
local Mall = require("gameplay.mall")
local JBDemo = require("gameplay.jb_demo")
local Encounters = require("gameplay.encounters")
local Expansion = require("gameplay.expansion")
local RC = require("gameplay.rc")
local TrackActivity = require("world.track_activity")
local Lab = require("gameplay.storm_lab")
local Records = require("gameplay.records")
local TrackRecords = require("gameplay.track_records")
local vehicles = require("data.vehicles")
local Airspace = require("gameplay.airspace")
local Population = require("world.population")
local AcademyActivity = require("world.academy_activity")
local Route = require("world.route")
local RideSurface = require("world.ride_surface")
local Season = require("world.season")
local content = require("data.content")
local djx = require("data.djx")
local definitions = require("data.missions")
local Game = {}
Game.__index = Game
local jukeboxTracks = {
    { cue = "jukeboxReggae", title = "Seawall Dub", seconds = 12 },
    { cue = "jukebox", title = "Patio Circuit", seconds = 6 },
    { cue = "jukeboxHipHop", title = "Dusk on the Block", seconds = 11 },
}
local bikeHintAfter = 18
local bikeRideHint = "Long walk? Press Action to ride your e-bike."
local bikeLessonDistance = 32
local bikeMountHint = "Walk to a street or sidewalk to ride."
local bikePavingHint = "E-bikes stay on streets and sidewalks."
local bikeDismountHint = "Dismount here and continue on foot."
local waitSaveInterval = 150 -- Deciseconds between grounded wait checkpoints.
local repeatClipCooldown = 90

for _, module in ipairs({ "data.expansion", "data.rc", "data.airspace", "data.djx", "data.mavix_broker" }) do
    for id, person in pairs(require(module).people) do content.people[id] = person end
end

local function unseenIntroduction(state, line)
    local character = content.people[line[1]]
    if character.introId then
        local key = "intro." .. character.introId
        if not Progress.complete(state, key) and Progress.canRecord(state, key) then return character end
        return
    end
    if character.introBit and (state.introduced & character.introBit) == 0 then return character end
    if character.introField and state[character.introField] ~= 1 then return character end
end

local function localizedFormat(platform, key, ...)
    local tr = platform.tr
    return string.format(tr and tr(key) or key, ...)
end

function Game.new(map, save, platform, state, seed)
    Airspace.prepare(map)
    Course.prepare(map)
    local restartCourier = state.courier == 2
    if restartCourier then
        state.courier, state.courierTicks = 1, 0
        -- Preserve another task's position if the pilot had already changed jobs.
        if state.track == definitions.courier.trackIndex and state.faaCase ~= 2 then
            state.x, state.y = map.courierPickup[1], map.courierPickup[2]
            state.inside, state.mounted = 0, 1
        end
    end
    local room
    if state.inside == 1 and state.story >= 3 then room = map.interior
    elseif state.inside == 2 and state.story >= 5 then room = map.mallInterior
    elseif state.inside == 3 and state.story >= 5 then room = map.faaInterior end
    if state.inside == 4 and state.story >= 5 and Lab.unlocked(state) then room = map.stormInterior end
    if state.inside == 5 and (state.recordsJob == 1 or state.recordsJob == 2) then room = map.recordsInterior end
    if state.inside == 6 then room = map.beerInterior end
    if state.inside == 7 then room = map.djxInterior end
    if state.inside == 8 then room = map.academyInterior end
    local inside = room ~= nil
    local bounds = room or map
    local player = {
        kind = "player", style = Career.style(state), x = mathx.clamp(state.x, bounds.left+8, bounds.right-8),
        y = mathx.clamp(state.y, bounds.top+8, bounds.bottom-8), vx = 0, vy = 0, frame = 0, facing = "s",
    }
    local space = Space.new(bounds)
    if space:floor(player.x, player.y, 7) > 0 then
        local spawn = inside and room.entry or map.spawn
        player.x, player.y = spawn[1], spawn[2]
    end
    local rideSurface = RideSurface.new(map)
    local wasMounted = state.mounted == 1 and not inside
    local mounted = wasMounted and rideSurface:contains(player.x, player.y)
    local self = setmetatable({
        map = map, room = room, inside = inside, player = player, space = space,
        outsideSpace = inside and Space.new(map) or space,
        indoorSpaces = {}, rideSurface = rideSurface,
        mounted = mounted, walkRideHint = 0, drone = Flight.new(),
        time = state.time, elapsed = 0, playRemainder = 0, ambientTimer = 2, sceneSoundAt = 3,
        savedPlayDeciseconds = state.playDeciseconds, savedWorkOrdersAway = state.workOrdersAway,
        publicTheme = Season.read(platform), nextSeasonCheck = 60,
        spiderVideoRemaining = 55, spiderVideoIndex = 0,
        redTagNewsRemaining = Progress.accepted(state, redTagNews) and 18 or nil,
        state = state, save = save, platform = platform, bus = Events.new(),
        random = mathx.random(seed or 1947), camera = Camera.new(player.x, player.y, room),
        population = Population.new(map),
    }, Game)
    if inside then self.indoorSpaces[room] = space end
    self.expansion = Expansion.new(map, state)
    self.rc = RC.new(map, state)
    self.activity = TrackActivity.new(map)
    self.airspace = Airspace.new(map, state)
    self.mavix = Mavix.new(map, state)
    self.academyDemo = AcademyActivity.new(map.academyInterior)
    self.djxDemo = AcademyActivity.new(map.djxInterior)
    self.missions = Missions.new(state, self.bus, self.expansion, self.rc, self.airspace, self.mavix)
    self.missionHistoryObserved = MissionHistory.observed(state)
    self.mall = Mall.new(state, map.mallInterior)
    self.lab = Lab.new(map.stormInterior, state)
    self.records = Records.new(map)
    self.jbDemo = JBDemo.new(state)
    self:wireEvents()
    self.encounters = Encounters.new(map, state)
    self.activity:update(self, self.player)
    self.population:update(0, nil, 0, state)
    if room == map.stormInterior then self.lab:arrival(self) end
    if restartCourier and state.track == definitions.courier.trackIndex and state.faaCase ~= 2 then
        self:note("Rush Delivery interrupted. Pick up the parts to restart.")
    elseif wasMounted and not mounted then self:note(bikeMountHint) end
    return self
end

function Game:wireEvents()
    local bus = self.bus
    bus:on("checkpoint", function() self:checkpoint() end)
    bus:on("progress", function() self:sound("progress") end)
    bus:on("reward", function(reward)
        local previous = self.state.subs
        self.state.cash = math.min(100000000, self.state.cash+(reward.cash or 0))
        self.state.subs = math.min(100000000, self.state.subs+(reward.subscribers or 0)+(reward.bonusSubs or 0))
        if previous < Career.goal and self.state.subs >= Career.goal then
            self:live("One million subs! LiPo City is watching.")
        end
        if reward.shoutout then
            self.notice, self.reward = nil, nil
            self:live(localizedFormat(self.platform, reward.shoutout, reward.subscribers), true)
        else
            self.reward = { data = reward, modal = reward.event or not reward.published, left = 5 }
        end
        local medal = reward.record and reward.record.place and reward.record.place <= 3
        self:sound(reward.sound or (reward.champion and "arenaWin" or medal and "podium" or
            reward.published and "publish" or "progress"), true)
    end)
    bus:on("battery", function(level)
        self:note(level == 2 and "Critical battery. Auto-return engaged." or "Battery low. Return to pilot.", true)
        self:sound("battery", true)
    end)
    bus:on("flightLink", function(returning)
        self:note(returning and "Flight signal lost. Auto-return engaged."
            or "Weak flight signal. Fly back toward your pilot.", true)
        self:sound("battery", true)
    end)
    bus:on("impact", function(wear)
        if not self.lab.run then self.state.wear = math.min(99, wear) end
        if self.clip then self.clip:impact() end
        self:sound("impact", true)
    end)
    bus:on("teamGate", function(index)
        if self.clip and self.clip:gate(index) then self:sound("gate") end
    end)
    bus:on("land", function()
        self.drone.returning = false
        self:sound("land", true)
        local previousMallWins = self.state.mallWins
        local bonus = self.mall:finish(self, true)
        if previousMallWins == 0 and self.state.mallWins > 0 then
            self.state.faaCard = 1
            self:followMain(definitions.mallTracks[1])
            if Progress.accept(self.state, redTagNews) then self.redTagNewsRemaining = 18 end
        end
        bonus = self.expansion:finish(self, true) or bonus
        local teamResult = self.encounters:finishFlight(self, true)
        if teamResult then self.missions:markStoryActivity(); bonus = teamResult end
        bonus = self.lab:finish(self, true) or bonus
        local mavixResult = self.mavix:finish(self, true)
        if mavixResult then self.missions:markStoryActivity(); bonus = mavixResult end
        self.drone.battery = 1
        local story = self.state.story
        self:objective("dock")
        local lesson = self.state.story > story
        if lesson then bonus = { title = "First Flight", report = "First flight logged. Check Missions.", firstClear = true } end
        local published = self:publishClip("landed", nil, nil, bonus)
        if published or bonus or self.reward and self.reward.data.duel then
            self:checkpoint()
        end
        self.airspace:finish(self)
    end)
    bus:on("crash", function(reason)
        local testFlight = self.lab.run ~= nil
        local fee = testFlight and 0 or math.min(self.state.cash, self:spec().repair)
        self.state.cash = self.state.cash - fee
        if not testFlight then self.state.wear = 0 end
        self.drone.battery, self.drone.returning = 1, false
        self.missions:resetFlight()
        local tr = self.platform.tr
        self:note((tr and tr(reason) or reason) .. "  -$" .. fee)
        local reaction = content.reactions.crash[self.random(#content.reactions.crash)]
        self:live(reaction)
        self:sound("impact", true)
        self.mall:finish(self, false)
        self.expansion:finish(self, false)
        self.encounters:finishFlight(self, false)
        self.lab:finish(self, false)
        self.mavix:finish(self, false)
        self:publishClip("crashed", fee, reaction)
        self:checkpoint()
        self.airspace:finish(self)
    end)
end

function Game:objective(signal)
    self.missions:signal(signal, self.waypoint)
end

function Game:trackExpansion(job)
    self:trackMission(definitions.expansionIndex[job])
end

function Game:followMain(previous)
    if self.missions:beginStoryBreak(previous) then return end
    if self.waypoint then return end
    local nextIndex = definitions.mainNext[previous]
    if previous == definitions.parkIndex then nextIndex = self.missions:nextMain() end
    if nextIndex == definitions.recordsIndex and self.state.parkTalk == 0 then nextIndex = definitions.parkIndex end
    return self.missions:follow(previous, nextIndex)
end

function Game:followExpansion(job)
    local previous = definitions.expansionIndex[job]
    if not definitions.mainStage[previous] then self.missions:markStoryActivity() end
    if self.waypoint then return end
    local nextPlace = definitions.followup[job.place]
    if definitions.mainNext[previous] then self:followMain(previous); return end
    if nextPlace and self.missions:followSide(previous, definitions.expansionByPlace[nextPlace]) then return end
    if job.place == "recordDesk" then
        self.missions:follow(previous, definitions.expansionByPlace.alderQualifier)
    elseif job.place == "alderQualifier" and self.state.track == previous and arcade.requirement(self.state) then
        self.state.track = 0
    end
end

function Game:trackRc(job)
    self:trackMission(definitions.rcIndex[job])
end

function Game:trackFAA()
    self:trackMission(definitions.airspaceIndex)
end

function Game:trackMission(index)
    if self.missions:setTrack(index) then self:setWaypoint() end
end

function Game:updateStoryBreak()
    if self.state.storyBreak == 0 or self.waypoint or self.drone.active or self.rc:focus() or self:resultPending()
        or self.elapsed < (self.nextStoryBreakCheck or 0) then return end
    self.nextStoryBreakCheck = self.elapsed+0.5
    if self.missions:resumeStory() then
        self:note("New main story lead. Check Missions.")
        self:checkpoint()
    end
end

function Game:sound(effect, tactile)
    if self.state.sound == 1 then self.platform.play(effect) end
    if self.state.haptic == 1 and tactile then self.platform.haptic(effect) end
end

function Game:checkpoint()
    if self.platform.beforeCheckpoint then self.platform.beforeCheckpoint(self:fastVehicleActive()) end
    local state = self.state
    MissionHistory.record(state, self.missionHistoryObserved)
    self.missions:clearCompletedTrack()
    self.missions:checkUnlocks(true)
    Loadout.capture(state)
    state.x, state.y = self.player.x, self.player.y
    state.inside = self.inside and (self.room == self.map.academyInterior and 8 or self.room == self.map.djxInterior and 7 or self.room == self.map.beerInterior and 6
        or self.room == self.map.recordsInterior and 5 or self.room == self.map.stormInterior and 4
        or self.room == self.map.faaInterior and 3 or self.room == self.map.mallInterior and 2 or 1) or 0
    state.mounted = self.mounted and 1 or 0
    state.time = self.time
    self.saved = self.save:write(state)
    if self.saved then
        self.savedPlayDeciseconds, self.savedWorkOrdersAway = state.playDeciseconds, state.workOrdersAway
        self.workOrdersRefilled = nil
    end
    return self.saved
end

function Game:needsAutosave()
    local state, p = self.state, self.player
    return self.saved == false or mathx.distance2(p.x, p.y, state.x, state.y) >= 16
        or state.mounted ~= (self.mounted and 1 or 0)
end

function Game:checkpointWaitingTime()
    local state, saved = self.state, self.savedPlayDeciseconds
    local storyDeadline = state.storyBreak ~= 0 and state.storyBreakUntil or 0
    local workOrdersWait = state.workOrdersAway-self.savedWorkOrdersAway >= waitSaveInterval or self.workOrdersRefilled
    if not workOrdersWait and storyDeadline <= saved and state.mavixReadyAt <= saved then return end
    local deadline = math.min(storyDeadline > saved and storyDeadline or math.huge,
        state.mavixReadyAt > saved and state.mavixReadyAt or math.huge, saved+waitSaveInterval)
    if (not workOrdersWait and state.playDeciseconds < deadline) or self.drone.active or self.rc:focus() or state.courier == 2
        or self:resultPending() or self.elapsed < (self.nextWaitSave or 0) then return end
    self.nextWaitSave = self.elapsed+5
    self:checkpoint()
end

function Game:spec()
    return content.drones[self.state.equipped]
end

function Game:hasDrone()
    return self.state[self:spec().id] == 1
end

function Game:paint(index)
    local spec = content.drones[index or self.state.equipped]
    return content.paint[self.state[spec.id .. "Color"]+1]
end

function Game:changePaint(index)
    index = index or self.state.equipped
    local id = content.drones[index].id
    if self.state[id] ~= 1 then return "Get a drone to change its paint." end
    if self.drone.active then return "Land before changing equipment." end
    local key = id .. "Color"
    self.state[key] = (self.state[key]+1)%#content.paint
    self:checkpoint()
    local name, tr = self:paint(index).name, self.platform.tr
    return localizedFormat(self.platform, "%s paint applied.", tr and tr(name) or name)
end

function Game:note(text, flightStatus)
    self.notice = { text = text, left = 3.5, flightStatus = flightStatus }
end

function Game:announceUnlock()
    if self.notice or self.reward or self.stream or self.drone.active or self.rc:focus() or self.state.courier == 2
        or self.bikeTrialRemaining then return end
    local title = self.missions:nextUnlock()
    if title then
        local tr = self.platform.tr
        self:note(localizedFormat(self.platform, "Now open: %s", tr and tr(title) or title))
    elseif self.workOrdersNotice then
        self.workOrdersNotice = nil
        self:note("JB has fresh work orders.")
    end
end

function Game:live(text, shoutout)
    self.stream = { text = text, left = 5.5, shoutout = shoutout }
end

function Game:queueClipShoutout(clip, data, ranked)
    local pending = self.clipShoutout
    local text, radness
    if ranked and data.radness >= 85 and (not pending or data.radness > pending.radness) then
        text, radness = clip:shoutout(self.state.clips), data.radness
    elseif data.repeatSpot and not pending and self.elapsed >= (self.nextRepeatClipAt or 0) then
        local jokes = content.spiderRepeatClips
        local index = (self.repeatClipIndex or 0) % #jokes+1
        text, radness = jokes[index], 0
    else
        return
    end
    self.clipShoutout = { at = self.elapsed+10+(self.random(201)-1)/10, radness = radness, text = text,
        repeatSpot = data.repeatSpot }
end

function Game:tickSpiderVideoNews(dt)
    if self.state.story < 4 or self.state.courier == 2 or self.bikeTrialRemaining
        or self.drone.active or self.rc:focus() or self.notice or self.reward
        or self.stream or self.clipShoutout then return end
    if self.redTagNewsRemaining then
        self.redTagNewsRemaining = self.redTagNewsRemaining-dt
        if self.redTagNewsRemaining <= 0 then
            self.redTagNewsRemaining = nil
            if Progress.finish(self.state, redTagNews) then
                self:live(content.spiderRedTagTip, true)
                self:checkpoint()
                return
            end
        end
    end
    self.spiderVideoRemaining = self.spiderVideoRemaining-dt
    if self.spiderVideoRemaining > 0 then return end
    local videos = content.spiderVideoNews
    self.spiderVideoIndex = self.spiderVideoIndex % #videos+1
    self.spiderVideoRemaining = 120
    self:live(videos[self.spiderVideoIndex], true)
end

function Game:resultPending()
    return self.reward and self.reward.modal and not self.dialogue and not self.drone.active
        and not self.rc:focus() and self.state.faaCase ~= 2
end

function Game:faaIntro()
    if self.state.faaCard == 1 and not self:resultPending() then return self.airspace.intro end
end

function Game:showVehicle(id, alreadySaved)
    local vehicle = vehicles[id]
    local seen = self.state.vehicleSeen | (self.vehicleFallbacks or 0)
    if not vehicle or seen & vehicle.bit ~= 0 then return false end
    self.vehicleCard = vehicle
    if not alreadySaved then self:checkpoint() end
    self:sound("intro")
    return true
end

function Game:dismissVehicle(artwork)
    local vehicle = self.vehicleCard
    self.vehicleCard = nil
    if vehicle == vehicles.ebike and self.mounted and self.state.bikeLesson ~= 1 then
        self.bikeTrialRemaining = bikeLessonDistance
        self.bikeTrialArtwork = artwork ~= false
        return
    end
    if artwork == false then
        self.vehicleFallbacks = (self.vehicleFallbacks or 0) | vehicle.bit
    else
        self.state.vehicleSeen = self.state.vehicleSeen | vehicle.bit
        self:checkpoint()
    end
end

function Game:rideLesson(distance)
    self.bikeTrialRemaining = self.bikeTrialRemaining-distance
    if self.bikeTrialRemaining > 0 then return end
    if self.bikeTrialArtwork then
        self.state.vehicleSeen = self.state.vehicleSeen | vehicles.ebike.bit
    else
        self.vehicleFallbacks = (self.vehicleFallbacks or 0) | vehicles.ebike.bit
    end
    self.bikeTrialRemaining, self.bikeTrialArtwork = nil, nil
    self.state.bikeLesson = 1
    self:checkpoint()
    self:sound("progress")
end

function Game:talk(lines, finish, firstLine)
    firstLine = firstLine or 1
    self.dialogue = { lines = lines, line = firstLine, finish = finish, age = 0 }
    self.intro = unseenIntroduction(self.state, lines[firstLine])
    self:sound(self.intro and "intro" or "select")
end

function Game:advanceDialogue(skip)
    local talk = self.dialogue
    if skip and talk.required then return end
    if self.intro then
        if skip then return end
        if self.intro.introId then
            Progress.finish(self.state, "intro." .. self.intro.introId)
        elseif self.intro.introField then
            self.state[self.intro.introField] = 1
        else
            self.state.introduced = self.state.introduced | self.intro.introBit
        end
        self.intro = nil
        self:checkpoint()
        local cue = talk.lines[talk.line][3]
        self:sound(cue or "select")
        return
    elseif skip and talk.optional then
        self.dialogue = nil
        return
    elseif skip then
        for i = talk.line+1, #talk.lines do
            local card = unseenIntroduction(self.state, talk.lines[i])
            if card then
                talk.line, talk.age, self.intro = i, 0, card
                self:sound("intro")
                return
            end
        end
    end
    if talk.line == #talk.lines or skip then
        self.dialogue = nil
        if talk.finish then talk.finish() end
        return
    end
    local signal = talk.lines[talk.line].signal
    if signal then self:objective(signal) end
    talk.line, talk.age = talk.line+1, 0
    local line = talk.lines[talk.line]
    self.intro = unseenIntroduction(self.state, line)
    local cue = self.intro and "intro" or line[3]
    self:sound(cue or "select")
end

function Game:useDoor(inside, destination)
    if self.platform.beginRoomTransition then
        self.platform.beginRoomTransition()
        self.pendingRoomEntry = { inside = inside, destination = destination }
        self:sound("select")
    else
        self:transition(inside, destination)
    end
end

function Game:transition(inside, destination, silent)
    if inside then
        self.mounted = false
        self.bikeTrialRemaining, self.bikeTrialArtwork = nil, nil
    end
    self.walkRideHint = 0
    if self.notice and self.notice.text == bikeRideHint then self.notice = nil end
    local previous, room = self.room, inside and (destination or self.map.interior) or nil
    self.inside, self.room = inside, room
    if room and room == self.map.stormInterior and self.state.stormVisit == 0 then self.state.stormVisit = 1 end
    if room and not self.indoorSpaces[room] then self.indoorSpaces[room] = Space.new(room) end
    self.space = room and self.indoorSpaces[room] or self.outsideSpace
    local point = room and room.entry or self.map[previous and previous.door or "shop"]
    self.player.x, self.player.y, self.player.vx, self.player.vy = point[1], point[2], 0, 0
    self.camera = Camera.new(point[1], point[2], room)
    self.bubble = nil
    self.activity:update(self, self.player)
    self:updateRoute()
    self:checkpoint()
    if not silent then self:sound("select") end
end

function Game:focus()
    local rc, mode = self.rc:focus()
    if rc then return rc, mode end
    if self.drone.active then return self.drone, "drone" end
    return self.player, self.mounted and "bike" or "foot"
end

function Game:fastVehicleActive()
    if self.drone.active then return true end
    local _, mode = self.rc:focus()
    return mode == "rcCar" or mode == "rcPlane"
end

function Game:mission()
    if self.mavix.run then return self.mavix.run:objective() end
    local activity = self.airspace:objective(self) or self.rc:objective() or self.records:objective(self)
    if activity then return activity end
    if self.room == self.map.stormInterior then
        local lab = self.lab:objective()
        if lab then return lab end
    end
    if self.room == self.map.interior and self.state.story == 3 then return self.jbDemo:objective() end
    local track = self.state.track
    local order = definitions.branches[track]
    if self.room == self.map.interior and order and order.completions
        and self.state.workOrdersUsed < definitions.workOrderCapacity then return order.inside end
    if self.room == self.map.mallInterior and (self.mall.run or track == 0 or track == 3 or track == 4) then
        local course = self.mall:objective()
        if course then return course end
    end
    return self.expansion:objective() or self.encounters:objective(self) or self.missions:objective(self.inside)
end

function Game:locationKnown(key)
    if key == "stormLab" then return Lab.unlocked(self.state) end
    if key == "recordsDoor" then return self.state.recordsJob > 0 or self.missions:branch(definitions.recordsIndex) ~= nil end
    if key == "faaStaging" then return self.state.faaCase > 0 or self.missions:branch(definitions.airspaceIndex) ~= nil end
    if key == "faaCorner" then return self.state.mallWins > 0 end
    local index = definitions.expansionByPlace[key]
    local job = index and definitions.branches[index].expansion
    return not job or (not job.sealed and not job.contactAfterAisles) or self.expansion:contactKnown(job)
end

function Game:courseGates()
    if self.drone.active and self.drone.spec.cameraOnly then return end
    local rc = self.rc:gates()
    if rc then return rc end
    local gates = self.expansion:gates()
    if gates then return gates end
    if self.room == self.map.mallInterior then return self.mall:gates() end
    if self.room then return self.room.gates end
    if self.encounters:inPark(self.player) then return self.map.parkCourse end
end

function Game:target(mission)
    mission = mission or self:mission()
    if mission.point then return mission.point[1], mission.point[2], mission.point[3] end
    if mission.gate then
        local gates = self:courseGates() or self.map.teamCourse.gates
        local gate = gates[mission.gate]
        return gate[1], gate[2], gate[3]
    end
    if mission.signal == "teamLand" or mission.signal == "mallLand" or mission.signal == "expansionLand"
        or mission.signal == "faaLand" or mission.signal == "labLand" then
        return self.player.x, self.player.y
    end
    if self.inside then
        local point = self:roomMissionPoint(mission)
        if point then return point[1], point[2] end
        if self.room == self.map.interior and mission.place == "solderBench" then
            return self.room.solderBench[1], self.room.solderBench[2]
        end
        if (self.room == self.map.mallInterior or self.room == self.map.recordsInterior or self.room == self.map.faaInterior)
            and mission.place then
            local point = self.room[mission.place]
            if point then return point[1], point[2] end
        end
        if self.room == self.map.interior and self.state.story == 3 then
            if mission.signal == "loanerBrief" then return self.room.talk[1], self.room.talk[2] end
            return
        end
        if self.state.story == 4 and mission.signal == "dock" then
            return self.player.x, self.player.y
        end
        if self.map[mission.place] then return self.room.entry[1], self.room.entry[2] end
        return
    end
    local point = self.map[mission.place]
    if point then return point[1], point[2] end
end

function Game:roomMissionPoint(mission)
    if self.inside and mission.roomPoint and self.room.door == mission.place then
        return self.room[mission.roomPoint]
    end
end

function Game:acrossBridge(x)
    local outer = self.map.outer
    return outer and (x >= outer.crossingX) ~= (self.player.x >= outer.crossingX)
end

function Game:walkwayEnd(x)
    local p, outer = self.player, self.map.outer
    local west, east = outer.creek[1], outer.creek[1]+outer.creek[3]
    if p.x < outer.crossingX and x >= west and x > p.x then return math.max(p.x, west-0.5) end
    if p.x >= outer.crossingX and x <= east and x < p.x then return math.min(p.x, east+0.5) end
end

function Game:destination(mission)
    mission = mission or self:mission()
    if not self.drone.active and not self.rc:focus() then
        if self.inside and self.waypoint then
            local exit = Entrances.exit(self)
            if exit then return exit[1], exit[2], nil, "Exit to LiPo City", "waypoint" end
        end
        if not self.inside and self.waypoint then
            return self.waypoint[1], self.waypoint[2], nil, self.waypoint.name or "Waypoint", "waypoint"
        end
        local talk = self.missions:conversation()
        if talk then
            local meetup = talk.roomPoint and self.room and self.room.door == talk.place and self.room[talk.roomPoint]
            local point = meetup or self.inside and self.room.entry or self.map[talk.place]
            return point[1], point[2], nil, self.inside and not meetup and "Exit to LiPo City" or talk.title, "talk"
        end
    end
    local x, y, z = self:target(mission)
    local name = definitions.places[mission.place] or mission.text
    if self:roomMissionPoint(mission) then
        name = mission.text
    elseif self.inside and self.map[mission.place] then
        name = "Exit to LiPo City"
    end
    return x, y, z, name, "mission"
end

function Game:setWaypoint(point, name)
    self.waypoint = point and { point[1], point[2], name = name } or nil
    self:updateRoute()
end

function Game:updateRoute()
    if self.drone.active or self.rc:focus() then
        self.route, self.routeCheck, self.rideApproach = nil, nil, nil
        return
    end
    local mission = self:mission()
    local x, y, _, _, kind = self:destination(mission)
    local p = self.player
    local stop
    if self.mounted then
        if kind == "mission" and mission.place == "courierPickup" then stop = "pickup"
        elseif kind == "waypoint" then stop = "waypoint"
        else stop = "dismount" end
    end
    if not x or stop ~= "dismount" and mathx.distance2(x, y, p.x, p.y) <= 12^2 then
        self.route, self.routeCheck, self.rideApproach = nil, nil, nil
        return
    end
    local space = self.space.map
    local changed = x ~= self.routeX or y ~= self.routeY or space ~= self.routeSpace or self.mounted ~= self.routeMounted
        or stop ~= self.routeStop
    if changed or not self.routeCheck or self.elapsed >= self.routeCheck then
        local distance = self.route and Route.progress(self.route, p.x, p.y)
        local moved = not self.routeStartX or mathx.distance2(p.x, p.y, self.routeStartX, self.routeStartY) > 21^2
        local tolerance = self.mounted and 27 or 15
        if changed or not self.routeCheck or (distance and distance > tolerance^2) or (not self.route and moved) then
            if self.mounted then
                self.route = Route.ride(self.space, self.rideSurface, p.x, p.y, x, y)
                local last = self.route and self.route[#self.route]
                self.rideApproach = last and stop ~= "pickup"
                    and (stop == "dismount" or mathx.distance2(last.x, last.y, x, y) > 5^2) and last or nil
            else
                local crossesBridge = not self.inside and self:acrossBridge(x)
                self.route = Route.find(space, p.x, p.y, x, y, crossesBridge and 9 or 6, not crossesBridge, self.space)
                self.rideApproach = nil
            end
            if changed then self.rideApproachPrompted = nil end
            self.routeX, self.routeY, self.routeSpace, self.routeMounted, self.routeStop = x, y, space, self.mounted, stop
            self.routeStartX, self.routeStartY = p.x, p.y
        end
        self.routeCheck = self.elapsed+(self.mounted and 0.35 or 0.22)
    end
    local curb = self.rideApproach
    if curb and not self.rideApproachPrompted and (not self.notice or self.notice.text == bikePavingHint)
        and not self.reward and not self.bikeTrialRemaining
        and mathx.distance2(curb.x, curb.y, p.x, p.y) <= 14^2 then
        self.rideApproachPrompted = true
        self:note(bikeDismountHint)
    end
end

function Game:canRideHere()
    if self.inside then return false end
    local x, y = self.player.x, self.player.y
    if x ~= self.rideCheckX or y ~= self.rideCheckY then
        self.rideCheckX, self.rideCheckY = x, y
        self.rideCheck = self.rideSurface:contains(x, y)
    end
    return self.rideCheck
end

function Game:bikeMountAction()
    if self:canRideHere() then return "bike", "Ride e-bike" end
    return "bikeUnavailable"
end

function Game:warnBike(text)
    local previous = self.bikeWarningAt
    self.bikeWarningAt = self.elapsed
    if self.bikeWarningText == text and previous and self.elapsed-previous < 0.28 then return end
    self.bikeWarningText = text
    self:note(text)
    if self.elapsed >= (self.bikeWarningSoundAt or 0) then
        self.bikeWarningSoundAt = self.elapsed+1.2
        self:sound("bikeBlocked")
    end
end

function Game:playJukebox()
    local state, p = self.state, self.platform
    if state.music ~= 1 then self:note("Music is off in Settings."); return end
    if p.arcadeAudioBusy and p.arcadeAudioBusy() then return end
    local index = self.jukeboxTrack or 1
    local track = jukeboxTracks[index]
    -- EdgeTX queues audio without reporting a playback result.
    if p.audioAvailable and not p.audioAvailable(track.cue) then
        self:note("Jukebox track unavailable.")
        return
    end
    self.jukeboxTrack = index%#jukeboxTracks+1
    self.jukeboxReadyAt = self.elapsed+track.seconds
    self.sceneSoundAt = math.max(self.sceneSoundAt, self.jukeboxReadyAt)
    p.play(track.cue, track.seconds)
    self:note(localizedFormat(p, "Now playing: %s", track.title))
end

function Game:chasePlace()
    local lines = self.dialogue and self.dialogue.lines
    if lines == content.dialogue.chaseDelivered or lines == content.dialogue.chaseDeliveredAfterPark then
        return "chase"
    end
    return self.missions:chasePlace()
end

function Game:interaction()
    if self.drone.active or self.jbDemo.burst or self.rc:focus() then return nil end
    local p, state, map = self.player, self.state, self.map
    local faa, prompt, role = self.airspace:interaction(self)
    if faa then return faa, prompt, role end
    local lab, labPrompt = self.lab:interaction(self)
    if lab then return lab, labPrompt end
    local records, recordsPrompt = self.records:interaction(self)
    if records then return records, recordsPrompt end
    local function near(point, radius)
        return mathx.distance2(p.x, p.y, point[1], point[2]) <= radius*radius
    end
    if self.inside then
        if Entrances.atExit(self) then return "out", "Exit to LiPo City" end
        if self.room == map.djxInterior then
            if near(self.room.desk, 31) then return "djxDesk", "Talk to the DJX receptionist", "djxDesk" end
            if near(self.room.demoConsole, 32) then return "djxAutopilot", "Run the DJX autopilot demo" end
            return
        end
        if self.room == map.academyInterior then
            if near(self.room.academyDesk, 31) then
                return "mavixBroker", localizedFormat(self.platform, "Talk to %s", content.people.graham.name)
            end
            return
        end
        if self.room == map.beerInterior then
            if self:leftoversReady() and near(self.room.food, 32) then return "foodPickup", "Pick up Spider's pizza" end
            if near(self.room.counter, 34) then
                return "beerMenu", state.tessSeen == 1 and "Order an IPA from Tess" or "Meet Tess Tapline", "tess"
            end
            if near(self.room.regulars, 34) then
                return "encounter", self.encounters:discussionPrompt(state, "beerRegulars"), "beerRegulars"
            end
            if self.rc:loanerHost() and near(self.room.loaners, 29) then
                return "borrowedGear", state.borrowedGear == 0 and "Ask Spider about JB's loaners" or "Choose an RC loaner"
            end
            if state.story >= 5 and near(self.room.meet, 36) then
                return "encounter", self.encounters:boothPrompt(self), "beerGoggles"
            end
            if near(self.room.chuggy, 26) then
                return "encounter", self.encounters:discussionPrompt(state, "beerChuggy"), "beerChuggy"
            end
            if near(self.room.headroom, 26) then
                return "encounter", self.encounters:discussionPrompt(state, "beerHeadroom"), "beerHeadroom"
            end
            if self.elapsed >= (self.jukeboxReadyAt or 0) then
                local x, y, width, depth = table.unpack(self.room.jukebox)
                local closestX = mathx.clamp(p.x, x, x+width)
                local closestY = mathx.clamp(p.y, y, y+depth)
                if mathx.distance2(p.x, p.y, closestX, closestY) <= 36^2 then
                    return "beerJukebox", "Play jukebox"
                end
            end
            local cabinet = arcade.cabinetAt(self.room, p.x, p.y)
            if cabinet then
                return "beerArcade", cabinet.pack and localizedFormat(self.platform, "Play %s", cabinet.title)
                    or "Cabinet unavailable.", cabinet
            end
            if state.story >= 5 and arcade[2].pack and near(self.room.arcadeRivals, 22) then
                return "arcadeRivals", self:barSpiderAvailable() and "Talk to Bot and Spider" or "Talk to Bot", "arcadeRivals"
            end
            if state.story >= 5 and arcade.crewGate and near(self.room.arcadeCaptain, 22) then
                return "arcadeCaptain", "Talk to Capt Vanny", "arcadeCaptain"
            end
            return
        end
        if self.room == map.mallInterior and near(self.room.vega, 31) then return "vega", "Talk to Vega FPV" end
        if self.room == map.interior then
            if state.story >= 5 and near(self.room.solderBench, 25) then return "workOrders", "View JB's work orders" end
            if near(self.room.blunte, 28) then
                return "blunte", localizedFormat(self.platform, "Talk to %s", content.people.blunte.name)
            end
            if near(self.room.jb, 31) or near(self.room.talk, 23) then
                if state.story == 3 then return "jb", "Talk to JB" end
                if state.story >= 5 then return "jbShop", "Talk to JB", "jb" end
            end
        end
        return nil
    end
    if near(map.dumpster, 30) then
        if state.story == 1 then return "dumpster", "Check the rattling dumpster" end
        if state.story == 2 then return "dumpster", "Talk to Botshredder" end
        return "bot", "Talk to Botshredder"
    end
    if Entrances.at(self, "shop") then return "shop", "Enter JB's FPV Shop" end
    if Entrances.at(self, "beerGoggles") then return "beerEnter", "Enter Beer Goggles" end
    if Entrances.at(self, "djxHq") then return "djxEnter", "Enter DJX Headquarters" end
    if Entrances.at(self, "mavixBroker") then return "academyEnter", "Enter Reverneau Aerial Academy" end
    if state.story >= 5 then
        if Entrances.at(self, "megaMall") then return "mall", "Enter Red Tag" end
        if not self.mounted and state.foodJob == 1 and near(map.devAlley, 33) then return "foodDropped", "Hand over the food" end
        if state.packJob == 1 and not self.mounted then
            local clue = self.missions:packSearch()
            if clue and near(map[clue.place], 26) then return "packClue", "Review Spider's outtake" end
            if not clue and near(map.backpack, 22) then return "packFound", "Pick up Bot's backpack" end
        end
        if state.job == 1 and near(map.usb, 34) then return "cable", "Pick up Chase's cable" end
        if state.courier == 2 and near(map.jbHouse, 32) then return "courierDropped", "Hand parts to JB" end
        local chasePlace = self:chasePlace()
        if near(map[chasePlace], 34) then
            if state.job == 2 then return "delivered", "Deliver cable" end
            if self.missions:courierReady() and (state.courierPaid == 0 or state.courier > 0
                or state.track == definitions.courier.trackIndex) then
                if state.courier == 1 then
                    if not self.mounted then return self:bikeMountAction() end
                    return "courierPicked", "Pick up parts and start timer"
                end
                if state.courier == 0 then return "courier", "Ask Chase about a rush delivery" end
            end
            return "chase", "Talk to Chase Mojo"
        end
        local job, label = self.expansion:interaction(self)
        if job then return "expansion", label, job end
        local activity, activityLabel = self.rc:interaction(self)
        if activity then return "rc", activityLabel, activity end
    end
    if self.mounted then return "bike", "Dismount e-bike" end
    local encounter, label = self.encounters:interaction(self)
    if encounter then return "encounter", label, encounter end
    local npc = self.population:nearby(p.x, p.y, 27, state.density)
    if npc then return "ped", state.story == 1 and "Ask about Bot" or "Talk to pedestrian", npc end
end

function Game:launchPrompt(spec)
    local tr = self.platform.tr
    local name = (spec or self:spec()).name
    return localizedFormat(self.platform, "Launch %s", tr and tr(name) or name)
end

function Game:photoMode()
    local run = self.mavix.run
    return self.drone.active and not self.drone.returning and run and run.spec.manualShutter and not run.completed
end

function Game:canFreeLaunch()
    local p = self.player
    return not self.inside and not self.mounted and self.state.story >= 5 and self:hasDrone()
        and not self.airspace:launchDenied(self) and self.space:floor(p.x, p.y, 6) == 0
end

function Game:primaryAction()
    if self.bikeTrialRemaining then return end
    if self:photoMode() then return "mavixShutter", "Take photo" end
    if self.drone.active then return "flightReturn", "Return + land" end
    if self.rc:focus() then return "rcAction", self.rc:actionLabel() end
    local key, label, actor = self:interaction()
    if self.mounted and key ~= "courierPicked" then return "bike", "Dismount e-bike" end
    if self.room == self.map.faaInterior or self.room == self.map.beerInterior or self.room == self.map.djxInterior
        or self.room == self.map.academyInterior then
        return key, label, actor
    end
    local mission = self:mission()
    if key == "out" or key == "workOrders" or key == "jbShop" or key == "blunte" then return key, label, actor end
    if self.mavix:onPad(self) and not self.mounted then
        return "flightLaunch", self.state.equipped == 4 and self:launchPrompt() or "Equip your DJX Mavix"
    end
    if self.room == self.map.stormInterior then
        if self.lab:onPad(self.player) then return "flightLaunch", self:launchPrompt(self.lab:spec()) end
        return key, label, actor
    end
    if self.room == self.map.recordsInterior then return key, label, actor end
    local reason, ready = self.encounters:canLaunch(self)
    if ready and not reason then return "flightLaunch", self:launchPrompt() end
    if mission.signal == "loanerLaunch" then return "flightLaunch", mission.text end
    if self.state.story == 4 and self.room == self.map.interior then
        return "flightLaunch", self:launchPrompt()
    end
    local mall = self.room == self.map.mallInterior and self.mall:objective()
    if mall and mall.place == "pad" then
        local p, pad = self.player, self.room.pad
        if mathx.distance2(p.x, p.y, pad[1], pad[2]) <= 24^2 then
            return "flightLaunch", self:launchPrompt()
        end
    end
    if key == "expansion" then
        local reason, job = self.expansion:canLaunch(self)
        if job and not reason then return "flightLaunch", self:launchPrompt() end
    end
    if key then return key, label, actor end
    if self.room == self.map.mallInterior then return end
    if not self.inside then return self:bikeMountAction() end
    if self:hasDrone() then return "flightLaunch", self:launchPrompt() end
end

local contactActions = {
    bot = "dumpster", jb = "jb", vega = "vega", blunte = "blunte",
    chase = "chase", delivered = "chase", courier = "chase", courierPicked = "chase",
    courierDropped = "jbHouse",
    foodPickup = "foodPickup", foodDropped = "devAlley", djxDesk = "djxDesk", beerMenu = "tess", mavixBroker = "mavixBroker",
}

function Game:leftoversReady()
    local state = self.state
    return state.story >= 5 and state.mallWins >= 1 and state.foodJob == 0 and state.foodPaid == 0
end

function Game:barSpiderAvailable()
    return not self:leftoversReady() and not self.rc:loanerHost()
end

function Game:characterCue()
    local key, _, actor = self:primaryAction()
    if key == "arcadeRivals" or key == "arcadeCaptain" then return actor, "talk" end
    if key == "ped" then return actor, "local" end
    if key == "encounter" then
        if actor == "shaggs" or actor == "cancelTeam" then return "shaggs", "mission" end
        if actor == "redditPark" and self.state.parkTalk == 0 then return actor, "mission" end
        return actor, "talk"
    end
    if key == "jbShop" and self.missions:contactPreview("jb") == "mission" then return "jb", "mission" end
    if key == "borrowedGear" then return key, "mission" end
    if key == "expansion" or key == "rc" then
        local role = actor.place
        local ready = self.missions:trackedContact() == role or self.missions:contactPreview(role) == "mission"
        return role, ready and "mission" or "talk"
    end
    if key == "labTalk" then return "labMina", "mission" end
    if key == "recordsBrief" or key == "recordsEnter" or key == "recordsHandoff" then return "recordsDoor", "mission" end
    if key == "faa" then
        if actor == "tip" then return "faaStaging", "mission" end
        if actor == "visitor" then return "holt", "talk" end
        if actor == "question" then return "holt", "mission" end
        if actor == "examIssued" then return "examDesk", "talk" end
        if actor == "exam" then return "examDesk", "mission" end
        if actor == "examWait" then return "examDesk", "talk" end
    end
    local contact = contactActions[key]
    if not contact then return end
    local talk = key == "blunte" or key == "djxDesk" or key == "beerMenu"
        or key == "vega" and self.missions:trackedContact() ~= "vega" and self.missions:contactPreview("vega") ~= "mission"
        or key == "chase" and self.state.jobPaid == 1 or key == "bot" and self.state.packPaid == 1
    return contact == "chase" and self:chasePlace() or contact, talk and "talk" or "mission"
end

function Game:missionContact()
    local mission = self:mission()
    if self:roomMissionPoint(mission) then return mission.roomContact end
    if self.room == self.map.interior and mission.signal == "loanerBrief" then return "jb", true end
    if self.room == self.map.faaInterior and self.state.faaCase == 2 then return "holt", true end
    if self.room == self.map.stormInterior and self.state.stormVisit < 2 and not self.drone.active then return "labMina", true end
    if mission.signal == "dumpster" or mission.gate or mission.point then return end
    return mission.place
end

function Game:talkToBartender()
    self.encounters:interact(self, "beerBartender", function() self.menuRequest = "beerMenu" end)
end

function Game:action()
    if self:faaIntro() then
        self.state.faaCard = 0
        self:checkpoint()
        return
    end
    if self.dialogue then self:advanceDialogue(false); return end
    if self.jbDemo.burst or self.jbDemo.reveal then return end
    if self:resultPending() then self.reward = nil; self:announceUnlock(); return end
    local key, _, encounter = self:primaryAction()
    if key == "flightLaunch" then
        self:launch()
    elseif key == "flightReturn" then
        self:returnDrone(true)
    elseif key == "mavixShutter" then
        if self.mavix.run:shutter(self.drone) then self:sound("photo", true)
        else self:note("Hold the camera steady in frame.") end
    elseif key == "rc" then
        self.rc:interact(self, encounter)
    elseif key == "rcAction" then
        self.rc:action(self)
    elseif key == "faa" then
        self.airspace:interact(self, encounter)
    elseif key == "labEnter" or key == "labTalk" or key == "labSelect" then
        self.lab:interact(self, key)
    elseif key == "recordsBrief" or key == "recordsEnter" or key == "recordsTerminal" or key == "recordsHandoff" then
        self.records:action(self, key)
    elseif key == "dumpster" then
        local lines = content.dialogue.dumpster
        local resumeAt = self.state.story == 2 and lines.resumeAt or nil
        self:talk(lines, function() self:objective("subscribed") end, resumeAt)
        self.dialogue.required = true
    elseif key == "bot" then
        if self.state.story >= 5 and self.state.packPaid == 0 then
            if self.state.packJob == 0 then
                self:talk(content.dialogue.botPack, function() self:objective("packAccepted") end)
                self.dialogue.optional = true
            elseif self.state.packJob == 2 then
                self:objective("packReturned")
                self:talk(content.dialogue.botReturned)
            else
                self:talk(content.dialogue.botWaiting)
            end
        else
            self:talk(content.dialogue.botAfter)
        end
    elseif key == "shop" or key == "out" then
        self:useDoor(key == "shop")
    elseif key == "mall" then
        self:useDoor(true, self.map.mallInterior)
    elseif key == "beerEnter" then
        self:useDoor(true, self.map.beerInterior)
    elseif key == "beerJukebox" then
        self:playJukebox()
    elseif key == "beerArcade" then
        self.arcadeRequest = encounter
    elseif key == "arcadeRivals" then
        local clear = self.state.arcadeCred & 2 ~= 0
        local lines = self:barSpiderAvailable() and (clear and arcade.rivalsClear or arcade.rivalsBrief)
            or (clear and arcade.rivalsSoloClear or arcade.rivalsSolo)
        self:talk(lines)
        self.dialogue.optional = true
    elseif key == "arcadeCaptain" then
        self:talk(self.state.arcadeCred == 3 and arcade.vannyClear or arcade.vannyBrief)
        self.dialogue.optional = true
    elseif key == "djxEnter" then
        self:useDoor(true, self.map.djxInterior)
    elseif key == "academyEnter" then
        local door = self.map.mavixBroker
        if self.waypoint and self.waypoint[1] == door[1] and self.waypoint[2] == door[2] then self.waypoint = nil end
        self:useDoor(true, self.map.academyInterior)
    elseif key == "djxAutopilot" then
        self.djxDemo:restart()
        self:note("Autopilot live. Watch the demo drones.")
        self:sound("progress")
    elseif key == "djxDesk" then
        self:talk(djx.firstVisit)
        self.dialogue.optional = true
    elseif key == "mavixBroker" then
        self.mavix:interact(self)
    elseif key == "blunte" then
        self:talk(self.state.story >= 4 and content.dialogue.blunteAfter or content.dialogue.blunteBench)
        self.dialogue.optional = true
    elseif key == "vega" then
        self.mall:talk(self)
    elseif key == "expansion" then
        self.expansion:interact(self, encounter)
    elseif key == "packClue" then
        self:talk(content.dialogue.botPackClue, function()
            if Progress.finish(self.state, definitions.backpack.clue.id) then
                self:updateRoute()
                self:checkpoint()
            end
        end)
    elseif key == "packFound" then
        self:objective(key)
        self:note("Backpack found. Bring it to Bot.")
        self:sound("progress")
    elseif key == "jb" then
        self.jbDemo:talk(self)
    elseif key == "chase" then
        if self.state.courier == 2 then
            self:talk(content.dialogue.courierInTransit)
        elseif self.state.jobPaid == 1 then
            self:talk(content.dialogue[self.missions:courierReady() and "courierAfter" or "chaseAfter"])
        elseif self.state.job == 1 then
            self:talk(content.dialogue.chaseWaiting)
        else
            self:talk(content.dialogue.chase, function()
                self.waypoint = nil
                self:objective("jobAccepted")
                self:note("Follow the blue route to the Print Shop.")
            end)
        end
    elseif key == "cable" or key == "delivered" then
        self:objective(key)
        if key == "cable" then self:note("Cable picked up. Return to Chase at Mojo Lofts.") end
        self:sound("progress")
        if key == "delivered" then
            local handoff = self.missions:courierReady() and "chaseDeliveredAfterPark" or "chaseDelivered"
            self:talk(content.dialogue[handoff])
        end
    elseif key == "courier" then
        self:talk(content.dialogue.courier, function()
            self.waypoint = nil
            self:objective("courierAccepted")
        end)
        self.dialogue.optional = true
    elseif key == "courierPicked" then
        if not self.mounted then self:note("Get on your e-bike before picking up the parts."); return end
        self.waypoint = nil
        self:objective(key)
        self:sound("progress")
    elseif key == "courierDropped" then
        self:objective(key)
        self:talk(content.dialogue.courierDelivered)
    elseif key == "foodPickup" then
        self:talk(content.dialogue.food, function()
            self:setWaypoint()
            self:objective("foodAccepted")
        end)
    elseif key == "foodDropped" then
        self:objective(key)
        self.encounters:interact(self, "devAlley")
    elseif key == "borrowedGear" then
        self.rc:loanerMenu(self)
    elseif key == "beerMenu" and self.state.tessSeen ~= 1 then
        self:talkToBartender()
    elseif key == "beerMenu" or key == "workOrders" or key == "jbShop" then
        self.menuRequest = key
    elseif key == "bikeUnavailable" then
        self:warnBike(bikeMountHint)
    elseif key == "bike" then
        if self.inside then return end
        if not self.mounted then
            local x, y = self.player.x, self.player.y
            if not self:canRideHere() then self:warnBike(bikeMountHint); return end
            if self.space:floor(x, y, 9) > 0 or self.population:bikeImpact(x, y, x, y, self.state.density, false, true) then
                self:warnBike("Move into the open to ride.")
                return
            end
        end
        self.mounted = not self.mounted
        self.walkRideHint = 0
        if self.notice and (self.notice.text == bikeRideHint or self.notice.text == bikeMountHint
            or self.notice.text == bikePavingHint or self.notice.text == bikeDismountHint
            or self.notice.text == "Move into the open to ride.") then self.notice = nil end
        self:updateRoute()
        self:sound(self.mounted and "bikeMount" or "bikePark")
        if self.mounted then self:showVehicle("ebike") end
    elseif key == "encounter" then
        self.encounters:interact(self, encounter)
    elseif key == "ped" then
        local remark
        if self.state.story == 1 then
            remark = content.hints[self.random(#content.hints)]
        else
            remark = self.population:speech(encounter, self:pedestrianContext(), self.elapsed, self.random)
        end
        self.bubble = nil
        self:talk({ { "local1", remark } })
    end
end

function Game:workOrderRandom(order)
    local state = self.state
    if state.workOrderSeed == 0 then
        local now = self.platform.now and math.floor(self.platform.now()*100) or 0
        state.workOrderSeed = (self.random(99999989)+now%99999989+state.playDeciseconds)%99999989+1
        self:checkpoint()
    end
    -- Counts are bounded by the save schema. This seed stays in the signed 32-bit range.
    return mathx.random(state.workOrderSeed+17*state[order.completions]+104729*order.faultBit)
end

function Game:workOrderClean(order)
    return self.state.workOrderFaults & order.faultBit == 0
end

function Game:recordWorkOrderFault(order)
    if not self:workOrderClean(order) then return end
    self.state.workOrderFaults = self.state.workOrderFaults | order.faultBit
    self:checkpoint()
end

function Game:completeWorkOrder(order, misses, report)
    local state, count = self.state, order.completions
    if state.workOrdersUsed >= definitions.workOrderCapacity then return end
    state.workOrdersUsed = state.workOrdersUsed+1
    state[count] = math.min(100000000, state[count]+1)
    if state.track == order.trackIndex then state.track = 0 end
    local cash = order.cash+(misses == 0 and self:workOrderClean(order) and order.perfect or 0)
    state.workOrderFaults = state.workOrderFaults & ~order.faultBit
    self.missions:markStoryActivity()
    self.bus:emit("reward", { label = order.title, cash = cash, report = report, sound = "benchClear" })
    self:checkpoint()
end

function Game:updateWorkOrderRestock(dt)
    local state = self.state
    if self.room == self.map.interior or state.workOrdersUsed < definitions.workOrderCapacity then return end
    local elapsed = (self.workOrdersRemainder or 0)+dt*10
    local deciseconds = math.floor(elapsed)
    self.workOrdersRemainder = elapsed-deciseconds
    state.workOrdersAway = state.workOrdersAway+deciseconds
    if state.workOrdersAway >= definitions.workOrderRestock then
        state.workOrdersUsed, state.workOrdersAway, self.workOrdersRemainder = 0, 0, 0
        self.workOrdersRefilled, self.workOrdersNotice = true, true
    end
end

function Game:launch()
    if self.dialogue or self.drone.active or self.rc:focus() or self.vehicleCard or self.bikeTrialRemaining then return end
    if self.mounted then self:note("Dismount your e-bike to launch."); return end
    if self.room == self.map.beerInterior then self:note("Props stay off at Beer Goggles."); return end
    if self.room == self.map.djxInterior then self:note("DJX demo fleet only. Keep your drone packed."); return end
    if self.room == self.map.academyInterior then self:note("Academy demo fleet only. Keep your drone packed."); return end
    if self.room == self.map.interior and self.state.story == 3 and self.jbDemo:launch(self) then return end
    if self.room == self.map.recordsInterior then self:note("Keep the drone packed in the archive."); return end
    local denied = self.airspace:launchDenied(self)
    if denied then self:note(denied); return end
    if not self:hasDrone() then self:note("Visit JB to get your first drone."); return end
    if self.state.story == 4 and not self.inside then
        self:note("JB set up your first flight inside the shop.")
        return
    end
    if self.space:floor(self.player.x, self.player.y, 6) > 0 then return end
    local testFlight = self.room == self.map.stormInterior
    if testFlight and not self.lab:onPad(self.player) then self:note("Launch from the workshop test pad."); return end
    local cameraDrone = not testFlight and self:spec().cameraOnly
    local cameraJob = self.mavix:onPad(self)
    if cameraJob then
        local requirement = self.mavix:requirement(cameraJob)
        if requirement then self:note(requirement); return end
        if not cameraDrone then self:note("Equip your DJX Mavix"); return end
    end
    local teamReason, teamReady = self.encounters:canLaunch(self)
    if teamReason then self:note(teamReason); return end
    local reason, expansionJob = self.expansion:canLaunch(self)
    if reason then self:note(reason); return end
    if cameraDrone and (self.inside or teamReady or expansionJob) then
        self:note("The Mavix is for outdoor camera work. Equip an FPV drone for this event.")
        return
    end
    local mallFlight = self.room == self.map.mallInterior
    if mallFlight then
        local message = self.mall:canLaunch(self)
        if message then self:note(message); return end
    end
    if self.state.story == 4 or mallFlight or teamReady or expansionJob or cameraJob or testFlight
        or self.airspace:launchesCase(self) then self:checkpoint() end
    if mallFlight then self.mall:start(self) end
    self.notice = nil
    self.reward = nil
    if expansionJob then self.expansion:start(expansionJob) end
    if testFlight then self.lab:start() end
    if cameraJob then self.mavix:start() end
    local course
    if not cameraDrone then
        if expansionJob then course = self.expansion:gates()
        elseif self.state.story == 4 or self.mall.run then course = self:courseGates()
        else course = self.encounters:startFlight(self) or self:courseGates() end
    end
    local height = cameraJob and cameraJob.height or Course.height(course, 1) or (self.inside and 24 or 35)
    local spec = testFlight and self.lab:spec() or self.expansion:flightSpec(self:spec())
    self.takeoffGuide = nil
    self.drone:launch(self.player, spec, testFlight and Lab.tuning or self.state, height)
    self.drone.manualCamera = cameraDrone or (spec.id == "cine" and not course) or expansionJob
        and (expansionJob.follow or expansionJob.freestyle or expansionJob.cameraTarget ~= nil) or false
    if self.mall.run then self.drone.speed = self.mall:flightSpeed(self.drone.speed) end
    if course and not (expansionJob and expansionJob.rangeLevel) then
        -- The marked line should stay inside the clear link, even on a stock frame.
        -- Range-gated flights use the equipped VTX's actual range and skip this allowance.
        local linkMargin = (spec.id == "whoop" or spec.id == "freestyle") and Flight.linkCaution or nil
        self.drone.range = Course.linkRange(course, self.player.x, self.player.y, self.drone.range, linkMargin)
    end
    self.clip = Clips.new(self.drone, self:courseGates())
    if cameraDrone then
        self.clip.cameraOnly, self.clip.private, self.clip.reel = true, cameraJob ~= nil, "film"
    end
    if expansionJob then
        self.clip.private = expansionJob.private or expansionJob.gap
        self.clip.reel = expansionJob.reel or (expansionJob.follow and "film" or
            expansionJob.race and "race" or expansionJob.freestyle and "freestyle" or "street")
    elseif self.mall.run then self.clip.reel = "street"
    elseif teamReady then self.clip.reel = "race" end
    self.airspace:onLaunch(self, cameraJob or expansionJob)
    self.clip.freeFlight = self.state.story >= 5 and not (cameraJob or expansionJob or teamReady
        or testFlight or self.mall.run or self.airspace.case)
    if self.clip.freeFlight and not self.inside then self.clip.flightSpots = Spots.new(self.map, self.drone) end
    self:objective("launch")
    self:sound("launch")
    if expansionJob and expansionJob.prototype then self:showVehicle("relay") end
end

function Game:returnDrone(pilotCommand)
    local drone = self.drone
    if not drone.active or drone.returning then return end
    drone.returning = true
    drone.fastReturn = pilotCommand and self.clip and self.clip.freeFlight and not self.inside
end

function Game:publishClip(ending, repair, comment, bonus)
    local clip = self.clip
    if not clip then return false end
    self.clip = nil
    local posted, issue = clip:qualifiedForUpload(ending, bonus and bonus.shortTake)
    if clip.freeFlight and ending == "landed" and self.notice and self.notice.flightStatus then self.notice = nil end
    if not posted and not bonus and not clip.duel then
        if clip.freeFlight and issue then
            if ending == "landed" then self:note(issue)
            elseif ending == "crashed" and self.notice then self.notice.detail = issue end
        end
        return false
    end
    local data = clip.private and {} or clip:result(ending)
    data.repair, data.comment, data.duel = repair, comment, clip.duel
    data.published, data.event = posted, bonus ~= nil or clip.duel ~= nil
    if bonus then
        data.label, data.cash, data.bonusSubs = bonus.title, bonus.cash, bonus.subs
        data.champion, data.report = bonus.domeFinal, bonus.report
        if bonus.recordKey then data.record = TrackRecords.snapshot(self.state, bonus.recordKey, bonus.raceTime) end
    end
    local state = self.state
    if data.champion then state.careerFinalRad = math.max(state.careerFinalRad, data.radness) end
    if posted then
        local authored = ending == "landed" and bonus and (bonus.firstClear
            or (bonus.subs or 0) > 0 or (bonus.featured or 0) > 0 or (bonus.cash or 0) > 0)
        local ranked, goodFreeFlight = clip:audience(state, data, ending, authored)
        if goodFreeFlight then self.missions:markStoryActivity() end
        if bonus and bonus.featured then
            local lift = bonus.featured*(50+data.radness)//150
            data.featured = true
            data.subscribers, data.views = data.subscribers+lift, data.views+lift*8
        end
        if ranked then Career.publish(state, data, ending, clip.reel) end
        self:queueClipShoutout(clip, data, ranked)
        state.clips = math.min(100000000, state.clips+1)
        if ranked then
            state.qualifyingClips = math.min(100000000, state.qualifyingClips+1)
            data.newBest = data.radness > state.bestRadness
            state.bestRadness = math.max(state.bestRadness, data.radness)
        end
    else
        data.views, data.subscribers = nil, nil
    end
    self.bus:emit("reward", data)
    return posted
end

function Game:finishFlight()
    if not self.drone.active then return false end
    if self.jbDemo:cancel(self) then return false end
    local timed = self.state.story == 4 or self.mall.run or self.expansion.run or self.lab.run or self.mavix.run
        or self.airspace.case or self.encounters.run and self.encounters.run.gate > 0
    self.drone.active, self.drone.returning, self.drone.battery = false, false, 1
    self.mall:finish(self, false)
    self.expansion:finish(self, false)
    self.encounters:finishFlight(self, false)
    self.lab:finish(self, false)
    self.mavix:finish(self, false)
    self.airspace:cancelFlight()
    if timed then
        self.clip = nil
        self.missions:resetFlight()
        return false
    end
    return self:publishClip("interrupted")
end

function Game:garage(index)
    local spec = content.drones[index]
    local state = self.state
    if self.drone.active then return "Land before changing equipment." end
    local buying = state[spec.id] ~= 1
    local previous, seen = state.equipped, state.vehicleSeen
    local seenJobs, pendingJobs = self.missions.unlockSeen, self.missions.unlockPending
    if buying then
        if self.room ~= self.map.interior then return "Visit JB to purchase a drone." end
        if spec.price == 0 then return "Talk to JB to receive the Tiny Whoop." end
        if state.cash < spec.price then return localizedFormat(self.platform, "You need $%d.", spec.price) end
        state.cash, state[spec.id] = state.cash-spec.price, 1
        -- Older saves may have acknowledged a shop preview before buying the frame.
        state.vehicleSeen = state.vehicleSeen & ~vehicles[spec.id].bit
    end
    Loadout.equip(state, index)
    if not self:checkpoint() then
        Loadout.equip(state, previous)
        if buying then
            state.cash, state[spec.id], state.vehicleSeen = state.cash+spec.price, 0, seen
        end
        self.missions.unlockSeen, self.missions.unlockPending = seenJobs, pendingJobs
        return "SAVE WRITE FAILED"
    end
    if previous ~= index or buying then self.drone.battery = 1 end
    if buying then
        self:showVehicle(spec.id, true)
        if spec.cameraOnly then self:live("Rumors say the new guy is flying Mavix now. Weak sauce !!! Is he flying angle mode next?", true) end
    end
    self:sound("progress")
    return localizedFormat(self.platform, "%s equipped.", spec.name)
end

function Game:servicePrice(index, frame)
    frame = frame or self.state.equipped
    local upgrade = content.upgrades[index]
    if upgrade then
        local level = Loadout.value(self.state, frame, upgrade.id)
        if level < 3 then return upgrade.price*(level+1) end
    else
        local wear = Loadout.value(self.state, frame, "wear")
        if wear > 0 then return math.max(1, math.ceil(content.drones[frame].repair*wear/100)) end
    end
end

function Game:service(index, frame)
    frame = frame or self.state.equipped
    local spec = content.drones[frame]
    if self.room ~= self.map.interior or self.state[spec.id] ~= 1 or self.drone.active then
        return "Service is available at JB's shop."
    end
    local state, upgrade = self.state, content.upgrades[index]
    local price = self:servicePrice(index, frame)
    if not price then return upgrade and "Maximum level installed." or "Everything is in working order." end
    if state.cash < price then return localizedFormat(self.platform, "You need $%d.", price) end
    local stat = upgrade and upgrade.id or "wear"
    local previous = Loadout.value(state, frame, stat)
    Loadout.set(state, frame, stat, upgrade and previous+1 or 0)
    state.cash = state.cash-price
    if not self:checkpoint() then
        Loadout.set(state, frame, stat, previous)
        state.cash = state.cash+price
        return "SAVE WRITE FAILED"
    end
    self:sound("progress")
    if not upgrade then return "Drone repaired." end
    local tr = self.platform.tr
    local name = Loadout.upgradeName(spec, upgrade)
    return localizedFormat(self.platform, "%s installed.", tr and tr(name) or name)
end

function Game:moveBike(x, y, dx, dy)
    local targetX, targetY = x+dx, y+dy
    local nextX, nextY = self.rideSurface:move(x, y, targetX, targetY)
    local nx, ny, hitX, hitY = self.space:move(x, y, nextX-x, nextY-y, 0, 9)
    if hitX or hitY then nx, ny = self.rideSurface:move(x, y, nx, ny) end
    return nx, ny, nx ~= targetX, ny ~= targetY, nextX ~= targetX or nextY ~= targetY
end

local function streetImpact(game, fromX, fromY, x, y, moving)
    if game.mounted then
        return game.population:bikeImpact(fromX, fromY, x, y, game.state.density, moving)
    end
    local impact, nx, ny, driver = game.population.traffic:impact(fromX, fromY, x, y, 6, moving)
    local footHit, footX, footY = game.population:walkImpact(fromX, fromY, x, y, game.state.density)
    if footHit and (not impact or footHit < impact) then return footHit, footX, footY, nil, true end
    return impact, nx, ny, driver
end

function Game:trafficHorn(driver)
    local elapsed = self.elapsed
    if not driver or driver.bike or elapsed < (driver.honkAfter or 0)
        or elapsed < (self.trafficHornAfter or 0) then return false end
    driver.honkAfter, self.trafficHornAfter = elapsed+5, elapsed+2.5
    self.sceneSoundAt = math.max(self.sceneSoundAt, elapsed+3)
    if self.mounted then
        self.angryHorn = not self.angryHorn
        self:sound(self.angryHorn and "trafficHornDouble" or "trafficHornLong")
    else self:sound("trafficHorn") end
    return true
end

function Game:streetContact(x, y)
    local p, traffic = self.player, self.population.traffic
    local impact, nx, ny, driver, footContact = streetImpact(self, p.x, p.y, x, y, true)
    if not impact then return x, y end
    if driver then traffic:stopAtImpact(driver, impact) end
    if footContact then
        if not self.pedContactAt or self.elapsed-self.pedContactAt >= 0.75 then
            self:sound("pedGrumble")
            self.sceneSoundAt = math.max(self.sceneSoundAt, self.elapsed+0.65)
        end
        self.pedContactAt = self.elapsed
    else
        if not self.streetContactAt or self.elapsed-self.streetContactAt >= 0.65 then
            if not self:trafficHorn(driver) then self:sound("impact", true)
            elseif self.state.haptic == 1 then self.platform.haptic("impact") end
        end
        self.streetContactAt = self.elapsed
    end
    local safe = math.max(0, impact-0.02)
    local rx, ry = p.x+(x-p.x)*safe, p.y+(y-p.y)*safe
    if self.mounted then rx, ry = self.rideSurface:move(p.x, p.y, rx, ry) end
    local normal = math.sqrt(nx*nx+ny*ny)
    if normal < 0.001 then
        p.vx, p.vy = 0, 0
        return rx, ry
    end
    nx, ny = nx/normal, ny/normal
    local push = math.min(0, p.vx*nx+p.vy*ny)
    p.vx, p.vy = (p.vx-push*nx)*0.6, (p.vy-push*ny)*0.6
    -- Spend the rest of the movement along the surface, checking both traffic and scenery.
    local dx, dy = x-rx, y-ry
    push = math.min(0, dx*nx+dy*ny)
    dx, dy = (dx-push*nx)*0.6, (dy-push*ny)*0.6
    if footContact then
        -- A bump can slow walking. It must not steer into an axis the pilot did not move.
        if x == p.x then p.vx, dx = 0, 0 end
        if y == p.y then p.vy, dy = 0, 0 end
    end
    local tx, ty, hitX, hitY
    if self.mounted then tx, ty, hitX, hitY = self:moveBike(rx, ry, dx, dy)
    else tx, ty, hitX, hitY = self.space:move(rx, ry, dx, dy, 0, 6) end
    if hitX then p.vx = 0 end
    if hitY then p.vy = 0 end
    local nextImpact = streetImpact(self, rx, ry, tx, ty, false)
    local slide = nextImpact and math.max(0, nextImpact-0.02) or 1
    tx, ty = rx+(tx-rx)*slide, ry+(ty-ry)*slide
    if self.mounted then return self.rideSurface:move(rx, ry, tx, ty) end
    return tx, ty
end

function Game:update(dt, input)
    self.elapsed = self.elapsed+dt
    if self.elapsed >= self.nextSeasonCheck and not self.inside and not self.drone.active then
        self.publicTheme = Season.read(self.platform)
        self.nextSeasonCheck = self.elapsed + 60
    end
    if self.room == self.map.academyInterior then self.academyDemo:update(dt)
    elseif self.room == self.map.djxInterior then self.djxDemo:update(dt) end
    if self.dialogue then
        self.dialogue.age = self.dialogue.age+dt
        return
    end
    if self.jbDemo:updateScene(self, dt) then return end
    if self.airspace:update(self, dt) then return end
    self:updateWorkOrderRestock(dt)
    self.missions:tickCourier()
    self.time = (self.time + dt*1440/cfg.dayLength) % 1440
    if self.notice then
        self.notice.left = self.notice.left-dt
        if self.notice.left <= 0 then self.notice = nil end
    end
    if self.stream and not self.notice and not self.reward then
        self.stream.left = self.stream.left-dt
        if self.stream.left <= 0 then self.stream = nil end
    end
    if self.clipShoutout and self.elapsed >= self.clipShoutout.at and not self.stream and not self.notice then
        local shoutout = self.clipShoutout
        if shoutout.repeatSpot then
            self.nextRepeatClipAt = self.elapsed+repeatClipCooldown
            self.repeatClipIndex = (self.repeatClipIndex or 0) % #content.spiderRepeatClips+1
        end
        self:live(shoutout.text, true)
        self.clipShoutout = nil
    end
    if self.reward and not self.reward.modal and not self.notice then
        self.reward.left = self.reward.left-dt
        if self.reward.left <= 0 then self.reward = nil end
    end
    local inStore = self.room == self.map.mallInterior
    local populationMoved
    if self.rc:focus() then
        self.rc:update(self, dt, input)
    elseif self.drone.active then
        if not self.jbDemo:updateFlight(self, dt, input) then
            if self.drone.assistHeight and not self.drone.returning then
                local index = self:mission().gate
                if index then
                    local gates = self:courseGates() or self.map.teamCourse.gates
                    self.drone.assistHeight = Course.height(gates, index)
                end
            end
            self.drone:update(dt, input, self.player, self.space, self.bus, self.clip)
            if inStore then self.mall:updateShoppers(self, dt) end
            if self.clip and self.clip:sample(self.drone, self.space, dt) then self:sound("gate") end
            if self.mavix.run and self.mavix.run:update(self.drone, dt) then self:sound("photo", true) end
            if self.inside then self.missions:updateFlight(self.drone, self.room) end
            self.mall:update(self, dt)
            self.encounters:updateFlight(self, dt)
            self.expansion:update(self, dt)
        end
    else
        local p = self.player
        local previousX, previousY = p.x, p.y
        local speed, accel = self.mounted and 182 or 94, self.mounted and 390 or 635
        p.vx = mathx.approach(p.vx, input.x*speed, accel*dt)
        p.vy = mathx.approach(p.vy, input.y*speed, accel*dt)
        local x, y, hitX, hitY, leftPaving
        if self.mounted then x, y, hitX, hitY, leftPaving = self:moveBike(p.x, p.y, p.vx*dt, p.vy*dt)
        else x, y, hitX, hitY = self.space:move(p.x, p.y, p.vx*dt, p.vy*dt, 0, 6) end
        if hitX then p.vx = 0 end
        if hitY then p.vy = 0 end
        if leftPaving then
            local curb = self.rideApproach
            local atDismount = curb and mathx.distance2(curb.x, curb.y, x, y) <= 14^2
            if atDismount then self.rideApproachPrompted = true end
            self:warnBike(atDismount and bikeDismountHint or bikePavingHint)
        end
        if not self.inside then
            if not self.mounted then
                local endOfWalk = self:walkwayEnd(x)
                if endOfWalk then
                    x, p.vx = endOfWalk, 0
                    if not self.notice then self:note("Sidewalk ends. Ride your e-bike across.") end
                end
            end
            self.population:update(self.elapsed, p, dt, self.state, self.idleQuiet, self.mounted, p)
            populationMoved = true
            x, y = self:streetContact(x, y)
            if not self.idleQuiet then self:trafficHorn(self.population.traffic.warning) end
        end
        p.x, p.y = x, y
        p.frame = (math.abs(p.vx)+math.abs(p.vy) > 8) and math.floor(self.elapsed*8)%2 or 0
        if p.vx*p.vx+p.vy*p.vy > 25 then p.facing = mathx.facing(p.vx, p.vy) end
        local moved = mathx.distance2(previousX, previousY, x, y)
        if self.bikeTrialRemaining then
            self:rideLesson(math.sqrt(moved))
        elseif self.walkRideHint and not self.inside and not self.mounted and moved > (16*dt)^2 then
            self.walkRideHint = math.min(bikeHintAfter, self.walkRideHint+dt)
            if self.walkRideHint >= bikeHintAfter and not self.notice and not self.reward and not self.stream
                and self:primaryAction() == "bike" and self:canRideHere() and self.space:floor(x, y, 9) == 0 then
                self:note(bikeRideHint)
                self.walkRideHint = nil
            end
        end
        if inStore then self.mall:updateShoppers(self, dt) end
    end
    if self.room == self.map.stormInterior then self.lab:update(self, dt) end
    local focus, mode = self:focus()
    self.activity:update(self, focus)
    self:updateSceneSound(focus)
    self:updateStoryBreak()
    self:checkpointWaitingTime()
    self:updateRoute()
    self.camera:follow(focus, mode, self.inside, dt, self.state.wide == 1)
    if not self.inside then
        if not populationMoved then self.population:update(self.elapsed, focus, dt, self.state, self.idleQuiet) end
        self.encounters:updatePark(self.elapsed, focus)
        self.encounters:updateCameraDrones(self.elapsed, focus)
        self:updateAmbient(dt, focus)
    end
    self:announceUnlock()
    self:tickSpiderVideoNews(dt)
end

function Game:pedestrianContext()
    if self.drone.active then return "flight" end
    if self.mounted then return "bike" end
    return (self.time > 1220 or self.time < 330) and "night" or "foot"
end

function Game:updateSceneSound(focus)
    if self.idleQuiet or self.drone.active or self.rc:focus() or self.notice or self.reward
        or self.elapsed < self.sceneSoundAt then return end
    local bar = self.room == self.map.beerInterior
    if self.state.sound == 0 then return end
    local cue = self.activity:soundNear(focus)
    if not cue then
        if self.room == self.map.mallInterior then cue = "cartRoll"
        elseif bar then cue = "barMurmur"
        elseif not self.inside then cue = self.population.traffic:streetSound(focus) end
    end
    self.sceneSoundAt = self.elapsed+(cue and 10+self.elapsed%7 or 1.5)
    if cue then self:sound(cue) end
end

function Game:updateAmbient(dt, focus)
    if self.parkedOnRadio then
        self.bubble = nil
        return
    end
    self.ambientTimer = self.ambientTimer-dt
    if self.bubble and self.ambientTimer < 4.5 then self.bubble = nil end
    if self.ambientTimer > 0 then return end
    self.ambientTimer = 1
    if self.drone.active and focus.z > 48 then return end

    local radius = self.drone.active and 78 or 62
    local actor, scripted = self.encounters:localSpeech(focus)
    if not actor and not self.drone.active then actor, scripted = self.airspace:speech(focus) end
    if not actor and self.state.density > 0 then actor, scripted = self.expansion:speech(focus) end
    actor = actor or self.population:nearby(focus.x, focus.y, radius, self.state.density, self.elapsed)
    if not actor then return end
    self.ambientTimer = 7.5
    self.bubble = { actor = actor,
        text = scripted or self.population:speech(actor, self:pedestrianContext(), self.elapsed, self.random) }
end

return Game
