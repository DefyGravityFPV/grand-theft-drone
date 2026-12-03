local mathx = require("engine.mathx")
local Traffic = {}
Traffic.__index = Traffic

local cruise = { 112, 92, 100, 104, 83, 108, 91 }
local transit = {
    bus = { speed = 80, halfLength = 24, asset = "city_bus" },
    shuttle = { speed = 89, halfLength = 21, asset = "county_shuttle" },
    ebike = { speed = 65, halfLength = 12, bike = true },
}
local riderStyles = { 0, 1, 2, 3, 13, 15, 16, 17, 20, 21, 22, 23, 24, 25, 27 }
local go, amber, stop = 1, 2, 3
local acceleration, braking = 61, 165
local idleStep = 0.09 -- Three 30 Hz motion steps, except at a signal or density change.
local min, max, sqrt, abs = math.min, math.max, math.sqrt, math.abs

local function sign(value)
    return value == 0 and 0 or value > 0 and 1 or -1
end

local function phase(time)
    local position = time%20
    if position < 7.5 then return go end
    if position < 8.5 then return amber end
    return stop
end

local function makeRoute(map, spec, signals, lanes)
    local left, right = map.vertical[spec.columns[1]][1], map.vertical[spec.columns[2]][1]
    local top, bottom = map.horizontal[spec.rows[1]][1], map.horizontal[spec.rows[2]][1]
    local corners = { { left, top }, { right, top }, { right, bottom }, { left, bottom } }
    if spec.counterclockwise then corners[2], corners[4] = corners[4], corners[2] end
    local laneOffset, points = map.trafficLane, {}
    for i, point in ipairs(corners) do
        local before, after = corners[(i-2)%4+1], corners[i%4+1]
        local dx = sign(point[1]-before[1])+sign(after[1]-point[1])
        local dy = sign(point[2]-before[2])+sign(after[2]-point[2])
        points[i] = { point[1]-dy*laneOffset, point[2]+dx*laneOffset }
    end
    local route = { legs = {}, length = 0 }
    for i, a in ipairs(points) do
        local b = points[i%4+1]
        local dx, dy = sign(b[1]-a[1]), sign(b[2]-a[2])
        local length = math.abs(b[1]-a[1])+math.abs(b[2]-a[2])
        local vertical = dy ~= 0
        local street = vertical and a[1]+dy*laneOffset or a[2]-dx*laneOffset
        local key = (vertical and "v" or "h") .. (dx+dy) .. ":" .. street
        local lane = lanes[key] or { count = 0 }
        lanes[key] = lane
        local leg = { x = a[1], y = a[2], dx = dx, dy = dy, length = length,
            start = route.length, finish = route.length+length, direction = dx+dy,
            laneStart = a[1]*dx+a[2]*dy, vertical = vertical, lane = lane, stops = {} }
        for _, signal in ipairs(signals) do
            if (vertical and signal.x or not vertical and signal.y) == street then
                local margin = (vertical and signal.halfHeight or signal.halfWidth)+map.stopBarInset+21
                local distance = (signal.x-a[1])*dx+(signal.y-a[2])*dy-margin
                if distance >= 0 and distance < length then
                    leg.stops[#leg.stops+1] = { at = leg.start+distance, signal = signal }
                end
            end
        end
        route.legs[i], route.length = leg, route.length+length
    end
    for i, leg in ipairs(route.legs) do leg.next = route.legs[i%4+1] end
    return route
end

local function place(car)
    local leg = car.leg or car.route.legs[1]
    while car.distance < leg.start or car.distance >= leg.finish do leg = leg.next end
    local position = car.distance-leg.start
    car.x, car.y = leg.x+leg.dx*position, leg.y+leg.dy*position
    car.laneDistance = (leg.vertical and car.y or car.x)*leg.direction
    if leg ~= car.leg then
        car.leg = leg
        car.vertical, car.reverse = leg.vertical, leg.direction < 0
    end
end

function Traffic.new(map)
    local self = setmetatable({ vehicles = {}, active = {}, signals = {}, heads = {}, lanes = {},
        parked = map.parked or {}, pending = 0 }, Traffic)
    for i, data in ipairs(map.trafficSignals or {}) do
        local column, row = map.vertical[data[1]], map.horizontal[data[2]]
        local signal = { x = column[1], y = row[1], halfWidth = column[2]/2, halfHeight = row[2]/2,
            offset = data[3] }
        self.signals[i] = signal
        self.heads[#self.heads+1] = { kind = "trafficSignal", signal = signal, vertical = true,
            x = signal.x+signal.halfWidth+9, y = signal.y-signal.halfHeight-11 }
        self.heads[#self.heads+1] = { kind = "trafficSignal", signal = signal,
            x = signal.x-signal.halfWidth-9, y = signal.y+signal.halfHeight+11 }
    end
    for i, spec in ipairs(map.traffic) do
        local route = makeRoute(map, spec, self.signals, self.lanes)
        for j, model in ipairs(spec.vehicles) do
            local police = model == "faa"
            local special = transit[model]
            local style = police and 3 or special and riderStyles[(i+j*3)%#riderStyles+1] or model
            local car = { kind = "car", route = route, style = style, faaCruiser = police,
                distance = ((j-1)*route.length/#spec.vehicles+i*167)%route.length, speed = 0,
                cruise = special and special.speed or cruise[style+1], asset = special and special.asset,
                bike = special and special.bike, halfLength = special and special.halfLength or 16 }
            place(car)
            self.vehicles[#self.vehicles+1] = car
        end
    end
    return self
end

function Traffic:selectVehicles(density, patrols)
    local active, count = self.active, 0
    for i, car in ipairs(self.vehicles) do
        car.active = car.faaCruiser and patrols or not car.faaCruiser and (density == 2 or density == 1 and i%2 == 1)
        if car.active then
            count = count+1
            active[count] = car
        end
    end
    for i = #active, count+1, -1 do active[i] = nil end
    self.density, self.patrols = density, patrols
end

local function brakeForPlayer(car, player, riding)
    if not player then return end
    local leg = car.leg
    local x, y = player.x-car.x, player.y-car.y
    local reach = car.halfLength+(riding and 36 or 95)
    if abs(x) > reach or abs(y) > reach then return end
    local forward = x*leg.dx+y*leg.dy
    if forward <= 0 or forward > reach then return end
    local side = x*leg.dy-y*leg.dx
    local sideSpeed = player.vx*leg.dy-player.vy*leg.dx
    local margin = car.asset and 16 or car.bike and 10 or 15
    local ahead = mathx.clamp((forward-car.halfLength)/max(car.speed, 50), 0, riding and 0.34 or 0.80)
    local predicted = side+sideSpeed*ahead
    if abs(side) > margin and (abs(predicted) > margin or side*sideSpeed >= 0) then return end
    return max(0, forward-car.halfLength-(riding and 16 or 14)), forward
end

function Traffic:advance(dt)
    local active = self.active
    if #active == 0 then return end
    for _, lane in pairs(self.lanes) do lane.count = 0 end
    for _, car in ipairs(active) do
        local lane = car.leg.lane
        lane.count = lane.count+1
        lane[lane.count] = car
    end
    for _, car in ipairs(active) do
        local leg, clearance = car.leg, math.huge
        local carGap = car.halfLength+13
        local nose = max(0, car.halfLength-16)
        for _, line in ipairs(leg.stops) do
            local color = leg.vertical and line.signal.vertical or line.signal.horizontal
            local gap = line.at-car.distance-nose
            if color ~= go and gap >= -0.001 then clearance = min(clearance, max(0, gap)) end
        end
        local lane = leg.lane
        for i = 1, lane.count do
            local lead = lane[i]
            local gap = lead.laneDistance-car.laneDistance
            if gap > 0 then clearance = min(clearance, max(0, gap-(carGap+lead.halfLength))) end
        end
        local toTurn = leg.finish-car.distance
        if toTurn < car.halfLength+37 then
            local nextLeg = leg.next
            for i = 1, nextLeg.lane.count do
                local lead = nextLeg.lane[i]
                local gap = lead.laneDistance-nextLeg.laneStart
                if gap >= 0 then
                    local needed = carGap+lead.halfLength
                    if toTurn+gap < needed then clearance = min(clearance, max(0, toTurn+gap-needed)) end
                end
            end
        end
        local speed = min(car.cruise, sqrt(2*braking*clearance))
        if toTurn < 32 then speed = min(speed, 56+toTurn) end
        local playerGap, distance = brakeForPlayer(car, self.roadUser, self.riding)
        local rate = braking
        if playerGap then
            rate = self.riding and braking or 215
            speed = min(speed, sqrt(2*rate*playerGap))
            if not car.bike and distance < self.warningDistance and car.speed > 20 then
                self.warning, self.warningDistance = car, distance
            end
        end
        car.speed = mathx.approach(car.speed, speed, (speed < car.speed and rate or acceleration)*dt)
        car.advance = min(car.speed*dt, clearance)
        car.waiting = clearance <= 0.05
        car.braking = car.waiting or car.speed > speed+1
    end
    for _, car in ipairs(active) do
        if self.roadUser and car.moveCycle ~= self.moveCycle then
            car.previousX, car.previousY, car.previousDistance = car.x, car.y, car.distance
            car.moveCycle = self.moveCycle
        end
        car.distance = (car.distance+car.advance)%car.route.length
        place(car)
    end
end

function Traffic:flush()
    if self.pending > 0 then
        self:advance(self.pending)
        self.pending = 0
    end
end

function Traffic:update(time, dt, state, quiet, player, riding)
    self.roadUser, self.riding = player, riding
    self.warning, self.warningDistance = nil, riding and 52 or 48
    self.moveCycle = (self.moveCycle or 0)+1
    local changed = false
    for _, signal in ipairs(self.signals) do
        local offset = time+signal.offset
        local horizontal, vertical = phase(offset), phase(offset+10)
        if horizontal ~= signal.horizontal or vertical ~= signal.vertical then
            -- Advance only the ticks that occurred under the old signal before changing its lights.
            self:flush()
            signal.horizontal, signal.vertical = horizontal, vertical
            changed = true
        end
    end
    local density = state and state.density or 2
    local patrols = state and (state.mallWins > 0 or state.faaCase >= 2) or false
    if density ~= self.density or patrols ~= self.patrols then
        self:flush()
        self:selectVehicles(density, patrols)
        changed = true
    end
    if quiet and not changed then
        self.pending = self.pending+dt
        if self.pending >= idleStep then self:flush() end
    else
        self:flush()
        self:advance(dt)
    end
    self.roadUser = nil
end

local function carContact(fromX, fromY, x, y, carX, carY, oldX, oldY, vertical, halfLength, halfWidth, playerRadius, occupied, first)
    -- Three overlapping circles follow the vehicle's long axis and leave its corners clear for steering.
    local length, normalX, normalY = halfLength-halfWidth
    for part = -1, 1 do
        local ox, oy = (vertical and 0 or length)*part, (vertical and length or 0)*part
        local ax, ay = fromX-oldX-ox, fromY-oldY-oy
        local bx, by = x-carX-ox, y-carY-oy
        local hit = mathx.circleContact(ax, ay, bx, by, halfWidth+playerRadius, occupied)
        if hit and hit < first then
            first, normalX, normalY = hit, ax+(bx-ax)*hit, ay+(by-ay)*hit
        end
    end
    return first, normalX, normalY
end

function Traffic:impact(fromX, fromY, x, y, radius, moving, occupied)
    local first, nx, ny, driver = 2
    for _, car in ipairs(self.active) do
        if abs(car.x-fromX) < 45 and abs(car.y-fromY) < 45 then
            local swept = moving and (not car.moveCycle or car.moveCycle == self.moveCycle)
            local t, tx, ty = carContact(fromX, fromY, x, y, car.x, car.y,
                swept and car.previousX or car.x, swept and car.previousY or car.y,
                car.vertical, car.halfLength, car.bike and 4 or car.asset and 9 or 8, radius, occupied, first)
            if t < first then first, nx, ny, driver = t, tx, ty, car end
        end
    end
    for _, car in ipairs(self.parked) do
        local cx, cy = car[1], car[2]
        if abs(cx-fromX) < 45 and abs(cy-fromY) < 45 then
            local t, tx, ty = carContact(fromX, fromY, x, y, cx, cy, cx, cy, car[3] == 1, 16, 8, radius, occupied, first)
            if t < first then first, nx, ny, driver = t, tx, ty, nil end
        end
    end
    if first <= 1 then return first, nx, ny, driver end
end

function Traffic:stopAtImpact(car, time)
    if car.moveCycle == self.moveCycle then
        local routeLength = car.route.length
        local moved = (car.distance-car.previousDistance)%routeLength
        car.distance = (car.previousDistance+moved*max(0, time-0.02))%routeLength
        place(car)
    end
    car.speed, car.braking, car.waiting = 0, true, true
end

function Traffic:streetSound(focus)
    local passing
    for _, car in ipairs(self.active) do
        if not car.bike then
            local dx, dy = focus.x-car.x, focus.y-car.y
            local leg = car.leg
            if car.waiting and dx*leg.dx+dy*leg.dy > 8 and dx*dx+dy*dy < 63^2
                and math.abs(dx*leg.dy-dy*leg.dx) < 18 then return "trafficHorn" end
            if car.speed > 46 and dx*dx+dy*dy < 150^2 then passing = "streetPass" end
        end
    end
    return passing
end

return Traffic
