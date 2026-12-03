local distance2 = require("engine.mathx").distance2

local Spots = {
    entries = {
        { title = "Park Practice Field", place = "parkFlightPad", field = "clipParkBest",
            course = "parkCourse", reach = 180 },
        { title = "East Ridge Skate Plaza", place = "skatePark", field = "clipSkateBest",
            course = "skateReel", reach = 220 },
        { title = "Breakwater Overlook", place = "creekReel", field = "clipHarborBest",
            course = "creekReel", reach = 250 },
    },
}
local margin, separation = 8, 35^2
local layouts = setmetatable({}, { __mode = "k" })

local function prepare(map)
    local layout = {}
    for _, entry in ipairs(Spots.entries) do
        local gates = map.expansionCourses and map.expansionCourses[entry.course] or map[entry.course]
        if gates then
            local left, top, right, bottom = math.huge, math.huge, -math.huge, -math.huge
            for _, gate in ipairs(gates) do
                left, right = math.min(left, gate[1]-gate[4]-margin), math.max(right, gate[1]+gate[4]+margin)
                top, bottom = math.min(top, gate[2]-gate[5]-margin), math.max(bottom, gate[2]+gate[5]+margin)
            end
            layout[#layout+1] = { entry = entry, gates = gates, left = left, top = top, right = right, bottom = bottom }
        end
    end
    layouts[map] = layout
    return layout
end

function Spots.new(map, drone)
    local layout = layouts[map] or prepare(map)
    local visited = {}
    for i in ipairs(layout) do
        visited[i] = { mask = 0, count = 0, x = drone.x, y = drone.y }
    end
    return { layout = layout, visited = visited, launchX = drone.x, launchY = drone.y }
end

local function inMark(gate, x, y)
    return math.abs(x-gate[1]) <= gate[4]+margin and math.abs(y-gate[2]) <= gate[5]+margin
end

function Spots.sample(flight, drone)
    local x, y, z = drone.x, drone.y, drone.z
    if distance2(x, y, flight.launchX, flight.launchY) < separation then return end
    for i, spot in ipairs(flight.layout) do
        local marks = flight.visited[i]
        if x >= spot.left and x <= spot.right and y >= spot.top and y <= spot.bottom
            and distance2(x, y, marks.x, marks.y) >= separation then
            -- These are spots to film in any order. A takeoff in a mark does not count as footage of it.
            for index, gate in ipairs(spot.gates) do
                local bit = 1 << (index-1)
                if marks.mask & bit == 0 and z >= gate[6]-margin and z <= gate[7]+margin
                    and inMark(gate, x, y) and not inMark(gate, flight.launchX, flight.launchY) then
                    marks.mask, marks.count, marks.x, marks.y = marks.mask | bit, marks.count+1, x, y
                    break
                end
            end
        end
    end
end

function Spots.best(flight)
    if not flight then return end
    local entry, count = nil, 2
    for i, spot in ipairs(flight.layout) do
        local marks = flight.visited[i].count
        if marks > count or entry and marks == count and spot.entry.reach > entry.reach then
            entry, count = spot.entry, marks
        end
    end
    if entry then return entry, count end
end

return Spots
