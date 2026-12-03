local specs = require("data.mavix_jobs")
local mathx = require("engine.mathx")

local MavixJobs = { specs = specs }
MavixJobs.__index = MavixJobs

local listingViews = {
    { 115, 49 }, { 148, 54 }, { 189, 80 }, { 139, 61 }, { 124, 47 },
    { 162, 66 }, { 194, 82 }, { 149, 61 }, { 117, 50 }, { 153, 72 },
}
local surveyColumns, surveyRows, stepX, stepY = 7, 5, 66, 56
local surveyWidth, surveyHeight, surveyRadius = 106, 100, 19
local sweep = {
    { -310, 73, -272, -18 }, { -222, 94, -190, -22 }, { -130, 103, -106, -25 },
    { -35, 115, -7, -30 }, { 64, 109, 89, -23 }, { 159, 96, 179, -24 },
    { 254, 73, 260, -30 }, { 343, 41, 329, -43 }, { 420, 5, 398, -64 },
}

local function marker(x, y, radius, kind, targetX, targetY)
    return { x = x, y = y, radius = radius, kind = kind, targetX = targetX, targetY = targetY }
end

local function makeMarkers(spec, x, y)
    local points = {}
    local kind = spec.kind
    if kind == "orbit" then
        local count = spec.orbitCount or #listingViews
        for i = 0, count-1 do
            local angle = math.pi*0.85+i*math.pi*2/count
            local view = not spec.orbitRadius and listingViews[i+1]
            local radius = view and view[1] or spec.orbitRadius
            local point = marker(x+radius*math.cos(angle), y+radius*math.sin(angle), 26, kind, x, y)
            point.altitude = view and view[2] or spec.height
            points[#points+1] = point
        end
    elseif kind == "survey" then
        for row = 1, surveyRows do
            for column = 1, surveyColumns do
                local lane = (row%2 == 1 and column or surveyColumns+1-column)-(surveyColumns+1)/2
                local point = marker(x+lane*stepX, y+(row-(surveyRows+1)/2)*stepY, surveyRadius, kind)
                point.width, point.height = surveyWidth, surveyHeight
                points[#points+1] = point
            end
        end
    else
        for _, frame in ipairs(sweep) do
            points[#points+1] = marker(x+frame[1], y+frame[2], 31, kind, x+frame[3], y+frame[4])
        end
    end
    return points
end

local holdTime = { orbit = 0.9, survey = 0.48, sweep = 0.62 }
local cameraAngle = { orbit = math.cos(math.rad(34)), sweep = math.cos(math.rad(31)) }
local speedLimit = { orbit = 35, survey = 48, sweep = 76 }
local sweepMinSpeed = 16

function MavixJobs.new(index, region)
    local spec = assert(specs[index], "Unknown Mavix assignment")
    region = region or spec.subject
    local x, y = region.x or region[1], region.y or region[2]
    local points = makeMarkers(spec, x, y)
    local run = setmetatable({
        spec = spec, markers = points, targetCount = #points, holdTime = spec.hold or holdTime[spec.kind],
        status = { title = spec.title, point = {} },
    }, MavixJobs)
    run:reset()
    return run
end

function MavixJobs:current()
    return self.markers[self.progress+1]
end

function MavixJobs:reset()
    self.progress, self.held, self.completed = 0, 0, false
    self.shutterReady = false
    self:updateObjective(self.spec.instruction, false)
end

function MavixJobs:updateObjective(text, inFrame)
    local objective, point = self.status, self:current()
    objective.text, objective.inFrame = text, inFrame
    objective.completed, objective.total = self.progress, self.targetCount
    if point then
        objective.point = objective.point or {}
        objective.point[1], objective.point[2] = point.x, point.y
        objective.signal = "mavixShot"
        objective.shotMeter = self.held/self.holdTime
    else
        objective.point, objective.shotMeter = nil, nil
        objective.signal = "expansionLand"
    end
end

function MavixJobs:objective()
    return self.status
end

local function cameraInFrame(drone, point, kind)
    if kind == "survey" then return true end
    local dx, dy = point.targetX-drone.x, point.targetY-drone.y
    local angle = drone.yaw or 0
    return math.cos(angle)*dx+math.sin(angle)*dy >= math.sqrt(dx*dx+dy*dy)*cameraAngle[kind]
end

local function sampleQuality(drone, point, kind)
    local inZone = mathx.distance2(drone.x, drone.y, point.x, point.y) <= point.radius^2
    local inFrame = inZone and cameraInFrame(drone, point, kind)
    local speed2 = (drone.vx or 0)^2+(drone.vy or 0)^2
    local belowSweepSpeed = kind == "sweep" and speed2 < sweepMinSpeed^2
    local onLevel = not point.altitude or not drone.z or math.abs(drone.z-point.altitude) < 8
    return inZone, inFrame, onLevel and not belowSweepSpeed and speed2 <= speedLimit[kind]^2, belowSweepSpeed, onLevel
end

function MavixJobs:capture()
    self.progress, self.held, self.shutterReady = self.progress+1, 0, false
    self.completed = self.progress == self.targetCount
    self:updateObjective(self.completed and self.spec.landing or self.spec.instruction, false)
    return self.progress
end

function MavixJobs:shutter(drone)
    local point = self:current()
    if not point or not self.shutterReady or not drone.active or drone.returning then return end
    local _, inFrame, movingWell = sampleQuality(drone, point, self.spec.kind)
    if inFrame and movingWell then return self:capture() end
    self.held, self.shutterReady = 0, false
end

function MavixJobs:update(drone, dt)
    local point = self:current()
    if not point or not drone.active then return end
    if drone.returning then
        self.held, self.shutterReady = 0, false
        local objective = self.status
        objective.text, objective.inFrame = "Take incomplete. Return and try again.", false
        objective.point, objective.shotMeter, objective.signal = nil, nil, "expansionLand"
        return
    end
    local kind = self.spec.kind
    if point.altitude then drone.assistHeight = point.altitude end
    local inZone, inFrame, movingWell, belowSweepSpeed, onLevel = sampleQuality(drone, point, kind)
    if inFrame and movingWell then
        self.held = math.min(self.holdTime, self.held+mathx.clamp(dt, 0, 0.1))
        if self.held >= self.holdTime then
            if not self.spec.manualShutter then return self:capture() end
            self.shutterReady = true
            self:updateObjective("Press action to take the photo", true)
            return
        end
        local text = self.spec.manualShutter and "Hold the house in frame"
            or kind == "survey" and "Capturing sample" or "Recording the take"
        self:updateObjective(text, true)
    else
        self.held, self.shutterReady = 0, false
        local text = self.spec.instruction
        if inZone and not inFrame then text = "Yaw to frame the subject"
        elseif inZone and not onLevel then text = "Wait for the camera height to settle"
        elseif inZone and not movingWell then
            text = belowSweepSpeed and "Keep sliding through the shot" or "Ease off the right stick"
        end
        self:updateObjective(text, inFrame)
    end
end

return MavixJobs
