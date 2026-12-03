local Route = {}
local Surface = require("world.ride_surface")
local min, max, abs = math.min, math.max, math.abs

local function interval(origin, delta, low, high)
    if delta == 0 then
        if origin < low or origin > high then return 1, 0 end
        return -math.huge, math.huge
    end
    local a, b = (low-origin)/delta, (high-origin)/delta
    return math.min(a, b), math.max(a, b)
end

local function blocksAtHeight(wall, altitude, ground)
    return wall.h > altitude or (ground and wall.rails)
end

local function clearIndexed(space, ax, ay, bx, by, radius, altitude, ground)
    radius = radius-0.05
    local left, top = min(ax, bx)-radius, min(ay, by)-radius
    local right, bottom = max(ax, bx)+radius, max(ay, by)+radius
    local x1, y1 = space:cell(left, top)
    local x2, y2 = space:cell(right, bottom)
    local dx, dy = bx-ax, by-ay
    for cy = y1, y2 do
        for cx = x1, x2 do
            local cell = space.cells[cy*space.stride+cx]
            if cell then
                for _, wall in ipairs(cell) do
                    if blocksAtHeight(wall, altitude, ground) and right >= wall.x and left <= wall.x+wall.w
                        and bottom >= wall.y and top <= wall.y+wall.d then
                        local a, b = interval(ax, dx, wall.x-radius, wall.x+wall.w+radius)
                        local c, d = interval(ay, dy, wall.y-radius, wall.y+wall.d+radius)
                        if max(0, a, c) <= min(1, b, d) then return false end
                    end
                end
            end
        end
    end
    return true
end

local function segmentClear(map, a, b, radius, altitude, space, ground)
    altitude = altitude or 0
    if space then return clearIndexed(space, a.x, a.y, b.x, b.y, radius, altitude, ground) end
    -- Walking can leave the player touching an obstacle without penetrating it.
    radius = radius-0.05
    local dx, dy = b.x-a.x, b.y-a.y
    local left, top = math.min(a.x,b.x)-radius, math.min(a.y,b.y)-radius
    local right, bottom = math.max(a.x,b.x)+radius, math.max(a.y,b.y)+radius
    for _, wall in ipairs(map.buildings) do
        if blocksAtHeight(wall, altitude, ground) and right >= wall.x and left <= wall.x+wall.w and
            bottom >= wall.y and top <= wall.y+wall.d then
            local x1, x2 = interval(a.x, dx, wall.x-radius, wall.x+wall.w+radius)
            local y1, y2 = interval(a.y, dy, wall.y-radius, wall.y+wall.d+radius)
            if math.max(0, x1, y1) <= math.min(1, x2, y2) then return false end
        end
    end
    return true
end

Route.segmentClear = segmentClear

local function clear(map, a, b, radius, space)
    return segmentClear(map, a, b, radius, 0, space, true)
end

local function link(nodes, a, b, weight)
    local first, second = nodes[a], nodes[b]
    local dx, dy = first.x-second.x, first.y-second.y
    local cost = math.sqrt(dx*dx+dy*dy)*weight
    first.links[b], second.links[a] = cost, cost
end

local function path(nodes, previous, goal)
    local reversed, route, cursor = {}, {}, goal
    while cursor do
        local p = nodes[cursor]
        local tail = reversed[#reversed]
        if not tail or p.x ~= tail.x or p.y ~= tail.y then reversed[#reversed+1] = { x = p.x, y = p.y } end
        cursor = previous[cursor]
    end
    for i = #reversed, 1, -1 do route[#route+1] = reversed[i] end
    return route
end

local function streetRoute(map, x, y, tx, ty, radius, walking, space)
    local columnsAt, rowsAt = map.roads.vertical, map.roads.horizontal
    if walking and map.outer and math.max(x, tx) < map.outer.creek[1] and math.max(y, ty) < 1903 then
        local function curb(roads, origin, target)
            local lanes = {}
            for _, road in ipairs(roads) do
                local side = origin+target < road[1]*2 and -1 or 1
                if road[5] > road[3] then
                    lanes[#lanes+1] = { road[1]+side*(road[2]/2+17), road[2], road[3], road[5] }
                end
            end
            return lanes
        end
        columnsAt, rowsAt = curb(columnsAt, x, tx), curb(rowsAt, y, ty)
    end
    local function point(ax, ay) return { x = ax, y = ay, links = {} } end
    local nodes = { point(x, y), point(tx, ty) }
    local function add(ax, ay)
        nodes[#nodes+1] = point(ax, ay)
        return #nodes
    end
    local columns, rows = {}, {}
    for i in ipairs(rowsAt) do rows[i] = {} end
    for i, column in ipairs(columnsAt) do
        columns[i] = {}
        for j, row in ipairs(rowsAt) do
            if column[3] <= row[1] and row[1] <= column[4] and row[3] <= column[1] and column[1] <= row[4] then
                local node = add(column[1], row[1])
                columns[i][#columns[i]+1], rows[j][#rows[j]+1] = node, node
            end
        end
    end

    local function connect(endpoint, lists, roads, axis)
        local p = nodes[endpoint]
        for i, road in ipairs(roads) do
            local ax, ay
            if axis == "x" then ax, ay = road[1], max(road[3], min(road[4], p.y))
            else ax, ay = max(road[3], min(road[4], p.x)), road[1] end
            if clear(map, p, { x = ax, y = ay }, radius, space) then
                local node = add(ax, ay)
                lists[i][#lists[i]+1] = node
                link(nodes, endpoint, node, 2)
            end
        end
    end
    for endpoint = 1, 2 do
        connect(endpoint, columns, columnsAt, "x")
        connect(endpoint, rows, rowsAt, "y")
    end
    local function connectStreet(lists, axis)
        for _, street in ipairs(lists) do
            table.sort(street, function(a, b) return nodes[a][axis] < nodes[b][axis] end)
            for i = 2, #street do
                local a, b = street[i-1], street[i]
                if clear(map, nodes[a], nodes[b], radius, space) then link(nodes, a, b, 1) end
            end
        end
    end
    connectStreet(columns, "y")
    connectStreet(rows, "x")
    if not walking and clear(map, nodes[1], nodes[2], radius, space) then link(nodes, 1, 2, 2.2) end

    local distance, previous, visited = { 0 }, {}, {}
    for _ = 1, #nodes do
        local nextNode, best = nil, math.huge
        for i = 1, #nodes do
            if not visited[i] and distance[i] and distance[i] < best then nextNode, best = i, distance[i] end
        end
        if not nextNode or nextNode == 2 then break end
        visited[nextNode] = true
        for neighbor, cost in pairs(nodes[nextNode].links) do
            local total = best+cost
            if not distance[neighbor] or total < distance[neighbor] then
                distance[neighbor], previous[neighbor] = total, nextNode
            end
        end
    end
    if previous[2] then return path(nodes, previous, 2) end
end

local function distance(a, b)
    return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)
end

local function inBounds(map, p, radius)
    return p.x >= map.left+radius and p.x <= map.right-radius and
        p.y >= map.top+radius and p.y <= map.bottom-radius
end

local function closestApproach(map, target, radius, space)
    local function clamp(value, min, max) return math.max(min, math.min(value, max)) end
    target.x = clamp(target.x, map.left+radius, map.right-radius)
    target.y = clamp(target.y, map.top+radius, map.bottom-radius)
    if clear(map, target, target, radius, space) then return target end
    local nearest, best = nil, math.huge
    local margin = radius+2
    for _, b in ipairs(map.buildings) do
        if b.x-radius <= target.x and b.x+b.w+radius >= target.x and
            b.y-radius <= target.y and b.y+b.d+radius >= target.y then
            local edges = {
                { x = b.x-margin, y = target.y }, { x = b.x+b.w+margin, y = target.y },
                { x = target.x, y = b.y-margin }, { x = target.x, y = b.y+b.d+margin },
                { x = b.x-margin, y = b.y-margin }, { x = b.x+b.w+margin, y = b.y-margin },
                { x = b.x-margin, y = b.y+b.d+margin }, { x = b.x+b.w+margin, y = b.y+b.d+margin },
            }
            for _, p in ipairs(edges) do
                local gap = distance(p, target)
                if gap < best and inBounds(map, p, radius) and clear(map, p, p, radius, space) then
                    nearest, best = p, gap
                end
            end
        end
    end
    return nearest
end

local function cornerRoute(map, start, goal, radius, space)
    if clear(map, start, goal, radius, space) then return { start, goal } end
    local nodes, margin = { start, goal }, radius+2
    -- A blocked road connection can still reach the destination around building corners.
    for _, b in ipairs(map.buildings) do
        for _, x in ipairs({ b.x-margin, b.x+b.w+margin }) do
            for _, y in ipairs({ b.y-margin, b.y+b.d+margin }) do
                local p = { x = x, y = y }
                if inBounds(map, p, radius) and clear(map, p, p, radius, space) then nodes[#nodes+1] = p end
            end
        end
    end
    local cost, previous, visited = { 0 }, {}, {}
    local closest, closestDistance = 1, distance(start, goal)
    for _ = 1, math.min(48, #nodes) do
        local current, best = nil, math.huge
        for index, value in pairs(cost) do
            local total = value+distance(nodes[index], goal)
            if not visited[index] and total < best then current, best = index, total end
        end
        if not current then break end
        if current == 2 then return path(nodes, previous, 2) end
        visited[current] = true
        local a = nodes[current]
        local remaining = distance(a, goal)
        if remaining < closestDistance then closest, closestDistance = current, remaining end
        for i = 2, #nodes do
            local b = nodes[i]
            local nextCost = cost[current]+distance(a, b)
            if not visited[i] and (not cost[i] or nextCost < cost[i]) and clear(map, a, b, radius, space) then
                cost[i], previous[i] = nextCost, current
            end
        end
    end
    if closest ~= 1 then return path(nodes, previous, closest) end
end

function Route.detour(map, start, goal, radius, altitude)
    local padding = 170
    local left = math.max(map.left, math.min(start.x, goal.x)-padding)
    local right = math.min(map.right, math.max(start.x, goal.x)+padding)
    local top = math.max(map.top, math.min(start.y, goal.y)-padding)
    local bottom = math.min(map.bottom, math.max(start.y, goal.y)+padding)
    local walls = {}
    for _, b in ipairs(map.buildings) do
        if b.h > altitude and b.x <= right and b.x+b.w >= left and b.y <= bottom and b.y+b.d >= top then
            walls[#walls+1] = b
        end
    end
    local localMap = { left = left, right = right, top = top, bottom = bottom, buildings = walls }
    local route = cornerRoute(localMap, start, goal, radius)
    local last = route and route[#route]
    if last and last.x == goal.x and last.y == goal.y then return route end
end

local function elbow(map, start, goal, radius, space)
    if start.x == goal.x or start.y == goal.y then
        if clear(map, start, goal, radius, space) then return { start, goal } end
        return
    end
    local horizontal = { x = goal.x, y = start.y }
    local vertical = { x = start.x, y = goal.y }
    if math.abs(goal.y-start.y) > math.abs(goal.x-start.x) then
        horizontal, vertical = vertical, horizontal
    end
    for _, corner in ipairs({ horizontal, vertical }) do
        if clear(map, start, corner, radius, space) and clear(map, corner, goal, radius, space) then
            return { start, corner, goal }
        end
    end
end

function Route.find(map, x, y, tx, ty, radius, walking, space)
    radius = radius or 9
    local start = { x = x, y = y }
    local goal = closestApproach(map, { x = tx, y = ty }, radius, space)
    if not goal then return end
    if walking then
        local access = elbow(map, start, goal, radius, space)
        if access then return access end
    end
    if map.roads then
        local route = streetRoute(map, x, y, goal.x, goal.y, radius, walking, space)
        if route then return route end
    end
    local route = cornerRoute(map, start, goal, radius, space)
    if not walking or not route then return route end
    local turns = { route[1] }
    for i = 2, #route do
        local access = elbow(map, route[i-1], route[i], radius, space)
        if access and #access == 3 then turns[#turns+1] = access[2] end
        turns[#turns+1] = route[i]
    end
    return turns
end

local rideRadius = 9

local function rideClear(space, ax, ay, bx, by)
    return clearIndexed(space, ax, ay, bx, by, rideRadius, 0, true)
end

local function rideMiddle(space, vertical, center, ax, ay, bx, by)
    local ux, uy, vx, vy = ax, ay, bx, by
    if vertical then ux, vx = center, center
    else uy, vy = center, center end
    if rideClear(space, ax, ay, ux, uy) and rideClear(space, ux, uy, vx, vy)
        and rideClear(space, vx, vy, bx, by) then return true, ux, uy, vx, vy end
end

local function rideLegs(space, strip, ax, ay, bx, by)
    local vertical = strip.vertical
    local low, high, from, to = strip[2], strip[4], ay, by
    local length = abs(bx-ax)
    if vertical then low, high, from, to, length = strip[1], strip[3], ax, bx, abs(by-ay) end
    local half = (high-low)*0.5
    local center = low+half
    local fromOffset, toOffset = abs(from-center), abs(to-center)
    -- A long leg along the lip of two intersecting roads leaves no room to steer.
    local nearEdge = length > 2*rideRadius and half-min(fromOffset, toOffset) < rideRadius+4
    if nearEdge then
        local clear, ux, uy, vx, vy = rideMiddle(space, vertical, center, ax, ay, bx, by)
        if clear then return clear, ux, uy, vx, vy end
    end
    if ax == bx or ay == by then
        if rideClear(space, ax, ay, bx, by) then return true end
    else
        -- Use the turn that keeps the long leg closer to the middle of the strip.
        local ux, uy, vx, vy = bx, ay, ax, by
        if (vertical and fromOffset < toOffset) or (not vertical and toOffset < fromOffset) then
            ux, uy, vx, vy = vx, vy, ux, uy
        end
        if rideClear(space, ax, ay, ux, uy) and rideClear(space, ux, uy, bx, by) then return true, ux, uy end
        if rideClear(space, ax, ay, vx, vy) and rideClear(space, vx, vy, bx, by) then return true, vx, vy end
    end
    -- Pass a blocked curb by following the center of the strip.
    if not nearEdge then return rideMiddle(space, vertical, center, ax, ay, bx, by) end
end

local function appendRidePoint(route, x, y)
    local last = route[#route]
    if last and last.x == x and last.y == y then return end
    local prior = route[#route-1]
    if prior and ((prior.x == x and last.x == x and (last.y-prior.y)*(y-last.y) > 0)
        or (prior.y == y and last.y == y and (last.x-prior.x)*(x-last.x) > 0)) then
        last.x, last.y = x, y
    else
        route[#route+1] = { x = x, y = y }
    end
end

local function followsPavement(surface, ax, ay, bx, by)
    local x, y = surface:move(ax, ay, bx, by)
    return x == bx and y == by
end

local function straightenRide(space, surface, route)
    local current, straight = 1, { route[1] }
    local localDistance = 600
    while current < #route do
        local a = route[current]
        local nextPoint = current+1
        -- Overlapping strips can add turns at a curb even when the through street is clear.
        for i = #route, nextPoint+1, -1 do
            local b = route[i]
            if (a.x == b.x or a.y == b.y) and abs(b.x-a.x)+abs(b.y-a.y) <= localDistance then
                local dx, dy = a.x == b.x and rideRadius or 0, a.y == b.y and rideRadius or 0
                if followsPavement(surface, a.x, a.y, b.x, b.y)
                    and followsPavement(surface, a.x-dx, a.y-dy, b.x-dx, b.y-dy)
                    and followsPavement(surface, a.x+dx, a.y+dy, b.x+dx, b.y+dy)
                    and rideClear(space, a.x, a.y, b.x, b.y) then
                    nextPoint = i
                    break
                end
            end
        end
        straight[#straight+1] = route[nextPoint]
        current = nextPoint
    end
    return straight
end

local function curbPoint(space, strip, tx, ty)
    local map, inset = space.map, 4
    local left, top = max(map.left+rideRadius, strip[1]+inset), max(map.top+rideRadius, strip[2]+inset)
    local right, bottom = min(map.right-rideRadius, strip[3]-inset), min(map.bottom-rideRadius, strip[4]-inset)
    local x, y = max(left, min(right, tx)), max(top, min(bottom, ty))
    if not space:blocked(x, y, 0, rideRadius) then return x, y end
    -- Try nearby building edges without allocating a second map or candidate list.
    local x1, y1 = space:cell(x-rideRadius, y-rideRadius)
    local x2, y2 = space:cell(x+rideRadius, y+rideRadius)
    local best, bestX, bestY = math.huge, nil, nil
    local margin = rideRadius+2
    for cy = y1, y2 do
        for cx = x1, x2 do
            local cell = space.cells[cy*space.stride+cx]
            if cell then
                for _, wall in ipairs(cell) do
                    if blocksAtHeight(wall, 0, true) and wall.x <= x+rideRadius and x-rideRadius <= wall.x+wall.w
                        and wall.y <= y+rideRadius and y-rideRadius <= wall.y+wall.d then
                        for side = -1, 1 do
                            local ax = side < 0 and wall.x-margin or side > 0 and wall.x+wall.w+margin or x
                            if ax >= left and ax <= right then
                                for edge = -1, 1 do
                                    local ay = edge < 0 and wall.y-margin or edge > 0 and wall.y+wall.d+margin or y
                                    if ay >= top and ay <= bottom then
                                        local gap = (ax-tx)^2+(ay-ty)^2
                                    if gap < best and not space:blocked(ax, ay, 0, rideRadius) then
                                            best, bestX, bestY = gap, ax, ay
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return bestX, bestY
end

-- Strip intersections form a temporary compact graph. Prefer the reachable curb closest to the real goal.
function Route.ride(space, surface, x, y, tx, ty)
    local map, strips = space.map, surface.strips
    local exact = tx >= map.left+rideRadius and tx <= map.right-rideRadius and ty >= map.top+rideRadius
        and ty <= map.bottom-rideRadius and not space:blocked(tx, ty, 0, rideRadius)
    local curbX, curbY, walkGap = {}, {}, {}
    local nearest, direct, directGap = math.huge, nil, math.huge
    for i, strip in ipairs(strips) do
        local a, b
        if exact and Surface.on(strip, tx, ty) then a, b = tx, ty
        else a, b = curbPoint(space, strip, tx, ty) end
        if a then
            local gap = (a-tx)^2+(b-ty)^2
            curbX[i], curbY[i], walkGap[i], nearest = a, b, gap, min(nearest, gap)
            if gap < directGap and Surface.on(strip, x, y) then
                local clear, ux, uy, vx, vy = rideLegs(space, strip, x, y, a, b)
                if clear then
                    direct, directGap = { { x = x, y = y } }, gap
                    if ux then appendRidePoint(direct, ux, uy) end
                    if vx then appendRidePoint(direct, vx, vy) end
                    appendRidePoint(direct, a, b)
                end
            end
        end
    end
    if direct and directGap == nearest then return direct end

    local xs, ys, lanes, targets = { x }, { y }, {}, {}
    local function add(ax, ay)
        local n = #xs+1
        xs[n], ys[n] = ax, ay
        return n
    end
    local function join(lane, other, ax, ay)
        if not space:blocked(ax, ay, 0, rideRadius) then
            local n = add(ax, ay)
            lane[#lane+1], other[#other+1] = n, n
        end
    end
    for i, strip in ipairs(strips) do
        local lane = {}
        lanes[i] = lane
        for j = 1, i-1 do
            local other = strips[j]
            local loX, hiX = max(strip[1], other[1]), min(strip[3], other[3])
            local loY, hiY = max(strip[2], other[2]), min(strip[4], other[4])
            if loX <= hiX and loY <= hiY then
                local ax, ay = (loX+hiX)*0.5, (loY+hiY)*0.5
                join(lane, lanes[j], ax, ay)
                -- At a curb running alongside a road, cross near the handoff as well as at the midpoint.
                if strip.vertical == other.vertical then
                    local px, py = ax, ay
                    if strip.vertical then py = max(loY, min(hiY, ty))
                    else px = max(loX, min(hiX, tx)) end
                    if px ~= ax or py ~= ay then join(lane, lanes[j], px, py) end
                end
            end
        end
    end

    local head, nextEdge, to, weights = {}, {}, {}, {}
    local function edge(a, b, weight)
        local n = #to+1
        to[n], weights[n], nextEdge[n], head[a] = b, weight, head[a] or 0, n
    end
    local function linkBoth(a, b)
        local gap = abs(xs[a]-xs[b])+abs(ys[a]-ys[b])
        edge(a, b, gap)
        edge(b, a, gap)
    end
    local function addBend(node, ax, ay)
        if not ax or (ax == xs[node] and ay == ys[node]) then return node end
        local bend = add(ax, ay)
        linkBoth(node, bend)
        return bend
    end
    local function connect(a, b, strip)
        local clear, ux, uy, vx, vy = rideLegs(space, strip, xs[a], ys[a], xs[b], ys[b])
        if not clear then return end
        local first = addBend(a, ux, uy)
        local last = addBend(first, vx, vy)
        linkBoth(last, b)
    end
    local function attachToLane(node, lane, axis, strip)
        local nextNode = 1
        while lane[nextNode] and axis[lane[nextNode]] < axis[node] do nextNode = nextNode+1 end
        local before, after = lane[nextNode-1], lane[nextNode]
        if before then connect(before, node, strip) end
        if after then connect(after, node, strip) end
    end
    for i, lane in ipairs(lanes) do
        local strip = strips[i]
        local axis = strip.vertical and ys or xs
        table.sort(lane, function(a, b) return axis[a] < axis[b] end)
        for j = 2, #lane do connect(lane[j-1], lane[j], strip) end
        -- Keep through links independent of the rider and curb candidates near walls.
        local startsHere = Surface.on(strip, x, y)
        if startsHere then attachToLane(1, lane, axis, strip) end
        if curbX[i] and (#lane > 0 or startsHere) then
            local target = add(curbX[i], curbY[i])
            targets[target] = walkGap[i]
            attachToLane(target, lane, axis, strip)
            if startsHere then connect(1, target, strip) end
        end
    end

    local costs, previous, visited = { 0 }, {}, {}
    local arrival, shortestWalk = nil, math.huge
    for _ = 1, #xs do
        local current, best = nil, math.huge
        for index, cost in pairs(costs) do
            if not visited[index] and cost < best then current, best = index, cost end
        end
        if not current then break end
        visited[current] = true
        local walk = targets[current]
        if walk and walk < shortestWalk then
            arrival, shortestWalk = current, walk
            if walk == nearest then break end
        end
        local n = head[current] or 0
        while n > 0 do
            local neighbor, total = to[n], best+weights[n]
            if not costs[neighbor] or total < costs[neighbor] then
                costs[neighbor], previous[neighbor] = total, current
            end
            n = nextEdge[n]
        end
    end
    if not arrival then return end
    local route, n = {}, arrival
    while n do
        appendRidePoint(route, xs[n], ys[n])
        n = previous[n]
    end
    for i = 1, #route//2 do
        local j = #route+1-i
        route[i], route[j] = route[j], route[i]
    end
    return straightenRide(space, surface, route)
end

function Route.progress(route, x, y)
    if #route == 1 then
        local point = route[1]
        return (x-point.x)^2+(y-point.y)^2, 2, point.x, point.y
    end
    local best = math.huge
    local nextPoint = 2
    local px, py = route[1].x, route[1].y
    for i = 2, #route do
        local a, b = route[i-1], route[i]
        local dx, dy = b.x-a.x, b.y-a.y
        local t = ((x-a.x)*dx+(y-a.y)*dy)/(dx*dx+dy*dy)
        t = math.max(0, math.min(1, t))
        local ox, oy = x-a.x-t*dx, y-a.y-t*dy
        local distance = ox*ox+oy*oy
        if distance <= best then best, nextPoint, px, py = distance, i, x-ox, y-oy end
    end
    return best, nextPoint, px, py
end

return Route
