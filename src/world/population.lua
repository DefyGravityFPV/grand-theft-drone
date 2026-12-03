local mathx = require("engine.mathx")
local distance2 = mathx.distance2
local remarks = require("data.pedestrians")
local Traffic = require("world.traffic")
local Population = {}
Population.__index = Population

local attitudes = { "hostile", "annoyed", "concerned" }
local idleStep = 0.09 -- Poses sample absolute time every third 30 Hz step when the player is idle.
local footContactRadius = 8 -- The player and pedestrian each occupy four units around their feet.

function Population.new(map)
    local self = setmetatable({ map = map, people = {}, traffic = Traffic.new(map), speechTurns = {} }, Population)
    self.vehicles = self.traffic.vehicles
    for i, path in ipairs(map.pedestrians) do
        local attitude = attitudes[(i-1)%#attitudes+1]
        self.people[i] = { x = path[1], y = path[2], style = path[5], kind = "ped", index = i, streetJob = path[6],
            attitude = attitude, speakAt = 0, lightCrowd = path[6] ~= nil or i <= 10 or i%3 == 0 }
    end
    return self
end

function Population:update(time, focus, dt, state, quiet, riding, roadUser)
    self.traffic:update(time, dt or 0, state, quiet, roadUser, riding)
    self.faaPresent = state and ((state.mallWins or 0) > 0 or (state.faaCase or 0) >= 2)
    self.tick = (self.tick or 0)+1
    local density = state and state.density or 2
    local refresh = self.density ~= density or self.quiet and not quiet
    self.quiet, self.density = quiet, density
    if density == 0 or quiet and not refresh and time < self.nextPose then return end
    self.nextPose = time+idleStep
    for i, actor in ipairs(self.people) do
        local visible = density == 2 or actor.lightCrowd
        if visible and (refresh or not focus or (self.tick+i)%6 == 0 or distance2(focus.x, focus.y, actor.x, actor.y) < 385^2) then
            local p = self.map.pedestrians[i]
            local speed = 0.29+i%4*0.05
            local t = (1 + math.sin(time*speed + i*2.34))*0.5
            local x, y = p[1] + (p[3]-p[1])*t, p[2] + (p[4]-p[2])*t
            if distance2(x, y, actor.x, actor.y) > 0.2 then actor.facing = mathx.facing(x-actor.x, y-actor.y) end
            if riding then actor.previousX, actor.previousY = actor.x, actor.y end
            actor.x, actor.y = x, y
            actor.frame = math.floor(time*6 + i)%2
        end
    end
end

function Population:bikeImpact(fromX, fromY, x, y, density, moving, occupied)
    local first, nx, ny, driver = self.traffic:impact(fromX, fromY, x, y, 7, moving, occupied)
    first = first or 2
    if density > 0 then
        for _, person in ipairs(self.people) do
            if (density == 2 or person.lightCrowd) and distance2(fromX, fromY, person.x, person.y) < 30^2 then
                local ax = fromX-(moving and person.previousX or person.x)
                local ay = fromY-(moving and person.previousY or person.y)
                local bx, by = x-person.x, y-person.y
                local hit = mathx.circleContact(ax, ay, bx, by, 13, occupied)
                if hit and hit < first then
                    first, nx, ny, driver = hit, ax+(bx-ax)*hit, ay+(by-ay)*hit, nil
                end
            end
        end
    end
    if first <= 1 then return first, nx, ny, driver end
end

function Population:walkImpact(fromX, fromY, x, y, density)
    if density == 0 or fromX == x and fromY == y then return end
    local dx, dy = x-fromX, y-fromY
    local reach = footContactRadius+math.max(math.abs(dx), math.abs(dy))
    local first, nx, ny = 2
    for _, person in ipairs(self.people) do
        if density == 2 or person.lightCrowd then
            local ax, ay = fromX-person.x, fromY-person.y
            if math.abs(ax) < reach and math.abs(ay) < reach then
                local hit = mathx.circleContact(ax, ay, ax+dx, ay+dy, footContactRadius)
                if hit and hit < first then first, nx, ny = hit, ax+dx*hit, ay+dy*hit end
            end
        end
    end
    if first <= 1 then return first, nx, ny end
end

function Population:nearby(x, y, radius, density, now)
    if density == 0 then return end
    local best, max = nil, radius*radius
    for _, person in ipairs(self.people) do
        if density == 2 or person.lightCrowd then
            local d = distance2(x, y, person.x, person.y)
            if d < max and (not now or now >= person.speakAt) then best, max = person, d end
        end
    end
    return best
end

function Population:speech(actor, context, now, random)
    actor.speakAt = now+12
    local job = remarks.streetJobs[actor.streetJob]
    if job and (context == "foot" or context == "night") then
        local index = self.speechTurns[job] or (actor.index-1) % #job+1
        self.speechTurns[job] = index % #job+1
        return job[index]
    end
    if actor.reply and actor.context == context and now <= actor.replyUntil then
        local reply = actor.reply
        actor.reply = nil
        return reply
    end

    local topics = remarks[actor.attitude][context]
    local index = self.speechTurns[topics] or random(#topics)
    self.speechTurns[topics] = index % #topics+1
    if self.faaPresent and context == "foot" and index == #topics then
        topics, index = remarks[actor.attitude].faa, 1
    end
    local topic = topics[index]
    actor.reply, actor.context, actor.replyUntil = topic[2], context, now+26
    return topic[1]
end

return Population
