-- Sample controls at 5 Hz and hold them between observations. These runs exercise the
-- normal flight model without frame-perfect corrections or writing aircraft position.
local Pilot = {}
local sample = 6

local function clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

local function stick(value)
    return math.floor(clamp(value, -1, 1)*20+0.5)/20
end

local function input(drone, targetX, targetY, subjectX, subjectY, speed, brake)
    local dx, dy = targetX-drone.x, targetY-drone.y
    local distance = math.max(brake, math.sqrt(dx*dx+dy*dy))
    local yaw = 0
    if subjectX then
        local heading = math.atan(subjectY-drone.y, subjectX-drone.x)
        yaw = ((heading-drone.yaw+math.pi)%(2*math.pi)-math.pi)*2.1
    end
    local throttle = math.min(speed, drone.speed)/(distance*drone.speed)
    return { x = stick(dx*throttle), y = stick(dy*throttle), yaw = stick(yaw), z = 0 }
end

function Pilot.flyby(run, drone, tick, observe)
    for i, mark in ipairs(run.gates) do
        local lead = mark[5]+20
        local targetX, targetY = mark[1]+mark[8]*lead, mark[2]+mark[9]*lead
        for _ = 1, 45 do
            if run.gate > i then break end
            assert(drone.active and not drone.returning, run.job.title .. " returned before the next take")
            tick(input(drone, targetX, targetY, run.subject[1], run.subject[2], 66, 25), sample)
            if observe then observe(run) end
        end
        assert(run.gate > i, string.format("%s missed window %d at %.1f, %.1f (%s)",
            run.job.title, i, drone.x, drone.y, run.objective.text))
    end
end

function Pilot.follow(run, drone, car, tick, observe)
    -- Pursue the visible tail of the car without reading future route points.
    for _ = 1, 238 do
        if run.captured then return end
        assert(drone.active and not drone.returning and run.objective.point, run.job.title .. " lost its subject")
        local offset = car.reverse and -38 or 38
        local targetX, targetY = car.x-(car.vertical and 0 or offset), car.y-(car.vertical and offset or 0)
        tick(input(drone, targetX, targetY, car.x, car.y, 116, 36), sample)
        if observe then observe(run) end
    end
    assert(run.captured, run.job.title .. " did not bank every take")
end

function Pilot.stations(run, drone, tick, observe)
    for i in ipairs(run.gates) do
        for _ = 1, 120 do
            if run.gate > i then break end
            assert(drone.active and not drone.returning, run.job.title .. " returned before the next station")
            local center = run.stationPoint
            tick(input(drone, center[1]+run.stationVX*0.5, center[2]+run.stationVY*0.5, nil, nil, 100, 47), sample)
            if observe then observe(i, run) end
        end
        assert(run.gate > i, string.format("%s missed station %d at %.1f, %.1f (%s)",
            run.job.title, i, drone.x, drone.y, run.objective.text))
    end
end

function Pilot.mavix(run, drone, tick, shutter, observe)
    local glide = run.spec.kind == "sweep"
    for index, mark in ipairs(run.markers) do
        local targetX, targetY = mark.x, mark.y
        if glide then
            local dx, dy = mark.x-drone.x, mark.y-drone.y
            local arrival = math.max(1, math.sqrt(dx*dx+dy*dy))
            targetX, targetY = targetX+dx/arrival*38, targetY+dy/arrival*38
        end
        for _ = 1, 105 do
            if run.progress >= index then break end
            assert(drone.active and not drone.returning, run.spec.title .. " returned before the next take")
            tick(input(drone, targetX, targetY, mark.targetX, mark.targetY, glide and 62 or 92, 42), sample)
            if run.shutterReady then shutter() end
        end
        assert(run.progress == index, string.format("%s missed mark %d at %.1f, %.1f (%s)",
            run.spec.title, index, drone.x, drone.y, run:objective().text))
        if observe then observe(index, run) end
    end
end

return Pilot
