local Course = require("gameplay.course")
local Spots = require("gameplay.flight_spots")
local Clips = {}
Clips.__index = Clips
Clips.minimumSeconds = 10
local gateShoutouts = {
    "Chat blinked at the turn and missed a gate.",
    "You were lining up the next gate before you cleared the last one.",
    "Watch the exit, chat. That's where all the speed is.",
}

local function inGate(gate, drone)
    return Course.contains(gate, drone.x, drone.y, drone.z)
end

function Clips.new(drone, gates)
    local self = setmetatable({
        gates = gates, gateStatus = {}, roofs = {}, pairs = {},
        gateCount = 0, skims = 0, gaps = 0, impacts = 0,
        moving = 0, maneuvering = 0, terrainSample = 0, shots = 0, framed = 0, duration = 0,
    }, Clips)
    if gates then
        for i, gate in ipairs(gates) do
            if inGate(gate, drone) then self.gateStatus[i] = "starting" end
        end
    end
    return self
end

function Clips:recordingSeconds()
    return self.recordedTicks and self.recordedTicks/100 or self.duration
end

function Clips:publishable(seconds)
    -- Accumulated fractions can be just below the exact threshold.
    return self:recordingSeconds() >= (seconds or Clips.minimumSeconds)-1e-6
end

function Clips:uploadSeconds()
    return self.cameraOnly and 18 or Clips.minimumSeconds
end

function Clips:qualifiedForUpload(ending, shortTake)
    if self.private then return false end
    if shortTake and ending == "landed" then return true end
    if not self:publishable(self:uploadSeconds()) then
        return false, self.cameraOnly and "Mavix clips need 18 seconds of piloted flight."
            or "Clip skipped. Fly 10 seconds before returning."
    end
    if self.cameraOnly and (ending ~= "landed" or self.impacts > 0 or self:score(ending) < 95) then
        return false, "Mavix clips need a clean landing and 95 RAD."
    end
    return true
end

function Clips:frameShot(duration)
    self.shots, self.framed = self.shots+1, self.framed+duration
end

function Clips:gate(index)
    if self.gateStatus[index] == "scored" then return false end
    self.gateStatus[index] = "scored"
    self.gateCount = self.gateCount+1
    return true
end

function Clips:impact()
    self.impacts = math.min(3, self.impacts+1)
end

function Clips:terrain(drone, space, speed)
    local x, y, z = drone.x, drone.y, drone.z
    local h, roof = space:floor(x, y, 0)
    if roof then
        if z >= h+2 and z <= h+12 and not self.roofs[roof] then
            self.skims = self.skims+1
            self.roofs[roof] = true
        end
        return
    end

    -- Sample across the actual direction of travel to find the two faces of an alley.
    local acrossX, acrossY = drone.vy*28/speed, -drone.vx*28/speed
    local leftHeight, left = space:floor(x+acrossX, y+acrossY, 5)
    local rightHeight, right = space:floor(x-acrossX, y-acrossY, 5)
    if not left or not right or left == right or z >= math.min(leftHeight, rightHeight) then return end
    local fromLeft, fromRight = self.pairs[left], self.pairs[right]
    if fromLeft and fromLeft[right] or fromRight and fromRight[left] then return end
    if not fromLeft then fromLeft = {}; self.pairs[left] = fromLeft end
    fromLeft[right] = true
    self.gaps = self.gaps+1
end

function Clips:sample(drone, space, dt)
    if drone.returning then return false end
    local speed2 = drone.vx*drone.vx + drone.vy*drone.vy
    if speed2 >= (drone.speed*0.35)^2 then
        self.moving = math.min(10, self.moving+dt)
        local maneuvering
        if drone.assistHeight then maneuvering = speed2 >= (drone.speed*0.7)^2
        else maneuvering = math.abs(drone.yawRate) >= 0.9 or math.abs(drone.vz) >= 12 end
        if maneuvering then
            self.maneuvering = math.min(4, self.maneuvering+dt)
        end
        if self.freeFlight then
            self.pilotedDistance = (self.pilotedDistance or 0)+math.sqrt(speed2)*dt
            self.spotSample = (self.spotSample or 0)-dt
            if self.flightSpots and self.spotSample <= 0 then
                self.spotSample = 0.16
                Spots.sample(self.flightSpots, drone)
            end
        end
        if not self.gates and self.gateCount+self.skims+self.gaps < 3 then
            self.terrainSample = self.terrainSample-dt
            if self.terrainSample <= 0 then
                self.terrainSample = 0.16
                self:terrain(drone, space, math.sqrt(speed2))
            end
        end
    end

    local newGate = false
    if self.gates and not (self.gates.natural or self.gates.station or self.gates.flyby) then
        for i, gate in ipairs(self.gates) do
            local status = self.gateStatus[i]
            if status ~= "scored" then
                if gate[8] and drone.assistHeight and drone.lastX then
                    if Course.crossed(gate, drone, true) then newGate = self:gate(i) or newGate end
                elseif not inGate(gate, drone) then
                    self.gateStatus[i] = nil
                elseif status ~= "starting" then
                    newGate = self:gate(i) or newGate
                end
            end
        end
    end
    return newGate
end

function Clips:score(ending)
    local features = self.gateCount+self.gaps+self.skims+self.shots
    local _, landmarks = Spots.best(self.flightSpots)
    features = math.max(features, landmarks or 0)
    local line = 15*math.min(3, features)
    local control = math.min(40, math.floor(self.moving*2.5 + self.maneuvering*3.75 + self.framed*1.6))
    local scoredLanding = ending == "landed" and (features > 0 or self.moving >= 1)
    local landing = scoredLanding and (self.impacts > 0 and 7 or 15) or 0
    local penalty = self.impacts*9 + (ending == "crashed" and 18 or 0)
    return math.max(0, line+control+landing-penalty), line, control, landing, penalty
end

function Clips:audience(state, data, ending, authored)
    if authored then return true end
    local spot = Spots.best(self.flightSpots)
    data.flightSpot = spot and spot.title
    local features = self.gateCount+self.gaps+self.skims
    local audienceHint
    if self.freeFlight then
        if ending ~= "landed" or self.impacts > 0 then
            audienceHint = "Fly and land without hits to earn subs."
        elseif (self.pilotedDistance or 0) < 210 or self.moving < 3 then
            audienceHint = "Fly a longer line to earn subs."
        elseif not spot and features < 2 then
            audienceHint = "Film 3 landmarks at one spot or clear 2 gates, gaps, or roof skims."
        end
    end
    local subscribers = data.subscribers
    data.subscribers = 0
    if not self.freeFlight or audienceHint then
        data.views = 8+data.radness//2
        data.audienceHint = audienceHint
        return false
    end

    local field, reach = "clipCityBest", 100
    if spot then field, reach = spot.field, spot.reach end
    local value = subscribers*reach//100
    local previous = state[field] or 0
    -- Pay only the improvement in reach, so switching locations, airframes, or save sessions cannot reset it.
    if value > previous then
        state[field] = value
        data.views = data.views*reach//100
        data.subscribers = value-previous
    else
        data.views = 8+data.views//4
        data.repeatSpot = spot ~= nil
        data.audienceHint = spot and "You've flown here. Beat your best or move on."
            or "Try a new spot or beat your best line."
    end
    return data.subscribers > 0, true
end

function Clips:result(ending)
    local radness, line, control, landing, penalty = self:score(ending)
    local label = "Practice flight"
    if ending == "crashed" then label = "Crash reel"
    elseif ending == "interrupted" then label = "Cut short"
    elseif self.gateCount > 0 then label = "Gate run"
    elseif self.gaps > 0 then label = "Alley gap"
    elseif self.skims > 0 then label = "Rooftop skim" end
    return {
        label = label, radness = radness, line = line, control = control, landing = landing, penalty = penalty,
        views = 8 + radness*2 + math.floor(radness*radness/25),
        subscribers = math.floor(radness/8 + radness*radness/160),
    }
end

function Clips:shoutout(clipCount)
    if self.shots >= 2 then return "Two angles, one pack. That's the cut I wanted." end
    if self.shots > 0 then return "Stayed right on the subject through the turn. I'm replaying that." end
    if self.gaps > 0 then return "That gap looked too small until you went through it." end
    if self.skims > 0 then return "The roof skim had my chat checking its insurance." end
    if self.gateCount >= 3 then
        if self.gates and self.gates.gap then return "The approach, the vents, the exit. Chat, run that one back." end
        return gateShoutouts[(clipCount or 0)%#gateShoutouts+1]
    end
    return "Smooth sticks, clean landing. That one's staying on the channel."
end

return Clips
