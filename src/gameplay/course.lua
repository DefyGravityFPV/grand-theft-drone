local jobs = require("data.expansion").jobs
local mallCourses = require("data.mall").courses
local Route = require("world.route")
local Course = {}
local missedCheckpoint = "Missed the checkpoint. Loop back through it."

local function direction(a, b)
    local x, y = b[1]-a[1], b[2]-a[2]
    local length = math.sqrt(x*x+y*y)
    return x/math.max(1, length), y/math.max(1, length), length
end

function Course.curve(corner, t)
    local entry, middle, exit = corner[1], corner[2], corner[3]
    local u = 1-t
    return u*u*entry[1]+2*u*t*middle[1]+t*t*exit[1],
        u*u*entry[2]+2*u*t*middle[2]+t*t*exit[2]
end

local function roundCorners(gates)
    local curves = {}
    for i, gate in ipairs(gates) do
        local previous = gates[i-1] or gates[#gates]
        local nextGate = gates[i+1] or gates[1]
        local dx, dy, entryLength = direction(previous, gate)
        local nx, ny, exitLength = direction(gate, nextGate)
        local facing = dx*nx+dy*ny
        if gate[11] ~= "fence" and facing < 0.97 and facing > -0.89 then
            local trim = math.min(43, entryLength*0.29, exitLength*0.29, gate[4]*0.86)
            curves[i] = {
                { gate[1]-dx*trim, gate[2]-dy*trim },
                { gate[1], gate[2] },
                { gate[1]+nx*trim, gate[2]+ny*trim },
            }
        end
    end
    for i, curve in pairs(curves) do gates[i][1], gates[i][2] = Course.curve(curve, 0.5) end
    return curves
end

function Course.orient(gates, origin, closed)
    if gates.origin then return end
    gates.origin = origin
    gates.closed = closed or false
    if closed and not gates.natural then gates.curves = roundCorners(gates) end
    local previous = closed and gates[#gates] or origin
    local distance = 0
    for i, gate in ipairs(gates) do
        local dx, dy, length = direction(previous, gate)
        local curve = gates.curves and gates.curves[i]
        if curve then dx, dy = direction(curve[1], curve[3]) end
        local angle = math.atan(dy, dx)
        local step = math.floor(angle/(math.pi/4)+0.5)
        if step%2 ~= 0 and math.abs(angle-step*(math.pi/4)) < 0.17 then
            gate[8], gate[9] = math.cos(step*(math.pi/4)), math.sin(step*(math.pi/4))
        else
            gate[8], gate[9] = dx, dy
        end
        distance = distance+length
        previous = gate
    end
    gates.distance = distance
end

function Course.prepare(map)
    Course.orient(map.interior.gates, map.interior.jb, true)
    Course.orient(map.stormInterior.gates, map.stormInterior.pad, true)
    for _, course in ipairs(mallCourses) do
        local gates = map.mallInterior[course.gates]
        gates.laps = course.laps
        Course.orient(gates, map.mallInterior.pad, true)
    end
    local team = map.teamCourse.gates
    team.laps = 3
    Course.orient(team, map.voltBison, true)
    Course.orient(map.parkCourse, map.parkFlightPad, true)
    for _, job in ipairs(jobs) do
        local gates = map.expansionCourses[job.place]
        if gates then
            gates.laps = job.laps or (job.race and 3)
            gates.natural, gates.station, gates.flyby, gates.gap = job.freestyle, job.station, job.flyby, job.gap
            Course.orient(gates, map[job.place], (job.loop or job.race or job.freestyle) and job.loop ~= false)
        end
    end
end

function Course.newRun(gates)
    return { gates = gates, gate = 1, lap = 1, laps = gates.laps or 1, time = 0, lapStart = 0 }
end

function Course.advance(run)
    run.gate = run.gate+1
    if run.gate <= #run.gates then return false end
    run.split, run.lapStart = run.time-run.lapStart, run.time
    if run.lap < run.laps then run.lap, run.gate = run.lap+1, 1
    else run.finished = true end
    return true
end

function Course.lapSound(run, regular)
    if run.finished then return "finishFlag" end
    if run.lap == run.laps then return "lastLap" end
    return regular or "lap"
end

function Course.raceStatus(game)
    local run = game.mall.run or game.expansion.run or game.encounters.run
    if run and run.laps and run.laps > 1 then
        return run.lap, run.laps, run.time, run.split
    end
end

function Course.label(gates, index)
    return gates.closed and index == #gates and "FINISH" or string.char(64+index)
end

function Course.linkRange(gates, x, y, range, warningLevel)
    -- Checkpoint clearance includes room to set up the next turn past the gate.
    local multiplier = warningLevel and 1/(1-warningLevel) or 1.12
    for _, gate in ipairs(gates) do
        local distance = math.sqrt((gate[1]-x)^2+(gate[2]-y)^2)
        range = math.max(range, distance*multiplier+48)
    end
    return range
end

function Course.crossed(gate, drone, assisted)
    if not drone.lastX then return false end
    local dx, dy = gate[8], gate[9]
    local ax, ay = drone.lastX-gate[1], drone.lastY-gate[2]
    local bx, by = drone.x-gate[1], drone.y-gate[2]
    local before, after = ax*dx+ay*dy, bx*dx+by*dy
    if before > 0 or after <= 0 then return false end
    local t = -before/(after-before)
    local u, v = ax+(bx-ax)*t, ay+(by-ay)*t
    local offset = math.abs(u*dy-v*dx)
    local margin = 3
    if assisted then
        local angled = math.min(math.abs(dx), math.abs(dy)) >= 0.5
        margin = angled and 13 or 8
    end
    return offset <= gate[4]+margin, offset <= gate[4]+31, t
end

function Course.raceCrossed(game, gate)
    local fence = gate[11] == "fence"
    local crossed, near = Course.crossed(gate, game.drone, not fence)
    if crossed and fence then
        local z = game.drone.z
        crossed = z >= gate[6] and z <= gate[7]
    end
    if crossed then
        if game.notice and game.notice.text == missedCheckpoint then game.notice = nil end
    elseif near then
        game:note(missedCheckpoint)
        game:sound("select")
    end
    return crossed
end

function Course.cameraOnLine(gate, drone)
    return math.cos(drone.yaw)*gate[8]+math.sin(drone.yaw)*gate[9] >= 0.77
end

function Course.stationRadius(gate)
    return gate[4]-5
end

function Course.height(gates, index)
    if not gates then return end
    local gate = gates[index]
    if gate[11] == "fence" then return gate[3] end
    local low, high = -math.huge, math.huge
    for _, gate in ipairs(gates) do
        low, high = math.max(low, gate[6]), math.min(high, gate[7])
    end
    if high-low >= 8 then return (low+high)/2 end
    return (gate[6]+gate[7])/2
end

local function appendCurve(points, curve, first, last)
    for step = 1, 4 do
        local x, y = Course.curve(curve, first+(last-first)*step/4)
        points[#points+1] = { x = x, y = y }
    end
end

local function clearGuide(map, points, altitude)
    for i = 2, #points do
        if not Route.segmentClear(map, points[i-1], points[i], 10, altitude) then return false end
    end
    return true
end

function Course.guide(gates, index, map, altitude)
    local guides = gates.guides
    if not guides then guides = {}; gates.guides = guides end
    local saved = guides[index]
    if saved and saved.altitude == altitude then return saved.points end

    local gate = gates[index]
    local last = index > 1 and index-1 or gates.closed and #gates
    local prior = last and gates[last] or gates.origin
    local before = last and gates.curves and gates.curves[last]
    local after = gates.curves and gates.curves[index]
    local start, finish = { x = prior[1], y = prior[2] }, { x = gate[1], y = gate[2] }
    local points = { start }
    if before then appendCurve(points, before, 0.5, 1) end
    if after then
        points[#points+1] = { x = after[1][1], y = after[1][2] }
        appendCurve(points, after, 0, 0.5)
    else
        points[#points+1] = finish
    end
    if not clearGuide(map, points, altitude) then
        local approach = { x = gate[1]-gate[8]*32, y = gate[2]-gate[9]*32 }
        points = false
        if Route.segmentClear(map, approach, finish, 10, altitude) then
            points = Route.detour(map, start, approach, 15, altitude) or { approach }
            points[#points+1] = finish
        end
    end
    guides[index] = { altitude = altitude, points = points }
    return points
end

function Course.guideFor(game, gates, index)
    local run = game.rc.run
    local floorGuide = run and run.job.kind ~= "rcPlane" or game.room == game.map.interior
    local height = floorGuide and 0 or math.max(0, Course.height(gates, index)-4)
    local flight = game.mall.run or game.expansion.run or game.encounters.run
    local first = flight and flight.gates == gates and flight.gate == 1 and flight.lap == 1
    local lesson = game.room == game.map.interior and game.state.story == 4
    if index == 1 and game.drone.active and gates.closed and (first or lesson) then
        if game.takeoffGuide == nil then
            local p, gate = game.player, gates[1]
            local start, finish = { x = p.x, y = p.y }, { x = gate[1], y = gate[2] }
            local approach = { x = gate[1]-gate[8]*32, y = gate[2]-gate[9]*32 }
            local map = game.space.map
            local points = false
            if Route.segmentClear(map, approach, finish, 10, height) then
                points = Route.detour(map, start, approach, 12, height) or { approach }
                points[#points+1] = finish
            end
            game.takeoffGuide = points
        end
        if game.takeoffGuide then return game.takeoffGuide end
    end
    return Course.guide(gates, index, game.space.map, height)
end

function Course.contains(gate, x, y, z, padding)
    local margin = padding or 0
    return math.abs(x-gate[1]) <= gate[4]+margin
        and math.abs(y-gate[2]) <= gate[5]+margin
        and z >= gate[6]-margin and z <= gate[7]+margin
end

local function nearest(gates, x, y, gateStatus)
    local index, best = nil, 108*108
    for i, gate in ipairs(gates) do
        local dx, dy = x-gate[1], y-gate[2]
        local distance = dx*dx + dy*dy
        if distance < best and (not gateStatus or gateStatus[i] ~= "scored") then index, best = i, distance end
    end
    return index
end

function Course.forMission(g, mission)
    if g.drone.active and g.drone.spec and g.drone.spec.cameraOnly then return end
    if g.inside then
        local gates, d = g:courseGates(), g.drone
        local index = mission.gate
        if not index and d.active and not d.returning and g.state.story >= 5 then
            index = nearest(gates, d.x, d.y, g.clip and g.clip.gateStatus)
        end
        return gates, index
    end
    local expansion = g.expansion and g.expansion:gates()
    if expansion then return expansion, mission.gate end
    if g.clip and g.clip.gates == g.map.parkCourse then
        return g.map.parkCourse, nearest(g.map.parkCourse, g.drone.x, g.drone.y, g.clip.gateStatus)
    end
    if g.map.teamCourse then return g.map.teamCourse.gates, mission.gate end
end

return Course
