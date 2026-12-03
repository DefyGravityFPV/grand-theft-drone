local mathx = require("engine.mathx")

local AcademyActivity = {}
AcademyActivity.__index = AcademyActivity

local fullTurn = 2*math.pi
local cruiseSpeed = { 47, 54, 59 }
local height = { 36, 47, 54 }

local function turn(actor, wanted, dt)
    local gap = (wanted-actor.yaw+math.pi)%fullTurn-math.pi
    actor.yaw = (actor.yaw+mathx.clamp(gap, -dt*2.8, dt*2.8))%fullTurn
    return math.abs(gap) <= dt*2.8+0.10
end

-- Waypoints are {x, y, targetX, targetY, holdSeconds}. A first point without a
-- target is a charging pad. Routes that begin at an exhibit stay airborne.
function AcademyActivity.new(room)
    local self = setmetatable({ actors = {} }, AcademyActivity)
    for index, route in ipairs(room.demoRoutes or {}) do
        if #route >= 2 then
            self.actors[#self.actors+1] = {
                kind = "academyDrone", route = route, canDock = not route[1][3], baseHeight = height[index] or height[#height],
                cruiseSpeed = cruiseSpeed[index] or cruiseSpeed[#cruiseSpeed],
            }
        end
    end
    self:restart()
    return self
end

function AcademyActivity:restart()
    for index, actor in ipairs(self.actors) do
        local first, nextPoint = actor.route[1], actor.route[2]
        actor.x, actor.y, actor.z = first[1], first[2], actor.canDock and 6 or actor.baseHeight
        actor.yaw = math.atan(nextPoint[2]-first[2], nextPoint[1]-first[1])
        actor.phase, actor.nextPoint, actor.age = "travel", actor.canDock and 2 or 1, index*1.4
        actor.targetX, actor.targetY, actor.inspecting, actor.held = nil, nil, false, 0
    end
end

local function updateDrone(actor, dt)
    local point = actor.route[actor.nextPoint]
    local dx, dy = point[1]-actor.x, point[2]-actor.y
    local distance = math.sqrt(dx*dx+dy*dy)
    if distance > 0.01 then
        local speed = mathx.clamp(distance*2.3, 15, actor.cruiseSpeed)
        local moveTime = math.min(dt, distance/speed)
        turn(actor, math.atan(dy, dx), moveTime)
        local move = speed*moveTime
        actor.x, actor.y = actor.x+dx*move/distance, actor.y+dy*move/distance
        dt = dt-moveTime
        if distance-move > 0.01 then return end
    end
    actor.x, actor.y = point[1], point[2]
    if point[3] and point[4] then
        actor.targetX, actor.targetY = point[3], point[4]
        local aiming = turn(actor, math.atan(point[4]-actor.y, point[3]-actor.x), dt)
        actor.phase, actor.inspecting = aiming and "inspect" or "aim", aiming
        if not aiming then return end
        actor.held = actor.held+dt
        if actor.held < (point[5] or 1.4) then return end
    elseif actor.canDock and actor.nextPoint == 1 then
        actor.phase = "dock"
        actor.held = actor.held+dt
        if actor.held < 1.9 then return end
    end
    actor.nextPoint = actor.nextPoint%#actor.route+1
    actor.phase = actor.nextPoint == 1 and "return" or "travel"
    actor.targetX, actor.targetY, actor.inspecting, actor.held = nil, nil, false, 0
end

function AcademyActivity:update(dt)
    dt = mathx.clamp(dt, 0, 0.10)
    for _, actor in ipairs(self.actors) do
        actor.age = actor.age+dt
        updateDrone(actor, dt)
        local height = actor.phase == "dock" and 6 or actor.baseHeight+math.sin(actor.age*2.5)*1.6
        actor.z = mathx.approach(actor.z, height, 64*dt)
    end
end

return AcademyActivity
