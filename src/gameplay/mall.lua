local content = require("data.mall")
local mallTracks = require("data.missions").mallTracks
local step = require("config").step
local Course = require("gameplay.course")
local mathx = require("engine.mathx")
local distance2, contactTime = mathx.distance2, mathx.circleContact
local Mall = {}
Mall.__index = Mall
local shopperHeight = 31

local function shopper(spec, phase)
    local stops, legs, duration = spec.route, {}, 0
    local speed = spec.cart and 21 or 27
    for i, stop in ipairs(stops) do
        local nextStop = stops[i % #stops+1]
        local dx, dy = nextStop[1]-stop[1], nextStop[2]-stop[2]
        local move = math.sqrt(dx*dx+dy*dy)/speed
        local leave = duration+(stop[3] or 0)
        duration = leave+move
        legs[i] = { x = stop[1], y = stop[2], dx = dx, dy = dy, leave = leave, finish = duration,
            facing = mathx.facing(dx, dy), time = move }
    end
    return { kind = "ped", shopper = true, x = stops[1][1], y = stops[1][2], style = spec.style,
        cart = spec.cart, staff = spec.staff, legs = legs, duration = duration, phase = phase, facing = legs[1].facing }
end

function Mall.new(state, room)
    local shoppers = {}
    for i, spec in ipairs(room.shoppers) do shoppers[i] = shopper(spec, i*2.67) end
    return setmetatable({ state = state, room = room, shoppers = shoppers, hazard = {} }, Mall)
end

function Mall:shopperCount()
    local count = self.state.density == 0 and 6 or self.state.density == 1 and 12 or #self.shoppers
    return math.min(count, #self.shoppers)
end

function Mall:flightSpeed(stock)
    return math.min(stock, self.run.number == 1 and 116 or 126)
end

local chatter = {
    "Is the checkout line moving?",
    "My cart's right behind you.",
    "Was that a toy up there?",
    "Did you find the batteries?",
    "Can you see anything in those goggles?",
    "Are those aisle signs still in the right order?",
}

local speech = {
    walking = chatter,
    nearDrone = { "Is that a drone?", "Watch the cart!", "Where's the pilot?" },
    staffNear = "No drones in the store.",
    bump = "Security! Help!",
    staffBump = "Security to the aisle!",
}
Mall.speech = speech
Mall.replayDialogue = { { "vega", "The mat's yours. Run it again if you've got another line in mind." } }

function Mall:react(game, shopper, text, alarm)
    game.bubble = { actor = shopper, text = text, mallAlert = true, alarm = alarm, untilTime = game.elapsed+2.6 }
    self.nextSpeech = game.elapsed+2.8
end

local function position(actor, elapsed)
    local phase = (elapsed+actor.phase)%actor.duration
    for _, leg in ipairs(actor.legs) do
        if phase < leg.finish then
            local portion = phase > leg.leave and (phase-leg.leave)/leg.time or 0
            return leg.x+leg.dx*portion, leg.y+leg.dy*portion, leg.facing, portion > 0
        end
    end
    return actor.x, actor.y, actor.facing, false
end

local function approaches(drone, x, y, distance, cart)
    if distance < 40^2 then return true end
    if distance > 115^2 then return false end
    local speed = drone.vx*drone.vx+drone.vy*drone.vy
    if speed < 16^2 then return distance < 53^2 end
    local forward = (x-drone.x)*drone.vx+(y-drone.y)*drone.vy
    local corridor = cart and 34 or 27
    return forward > 0 and distance-forward*forward/speed < corridor*corridor
end

function Mall:updateShoppers(game, dt)
    local focus = game:focus()
    local d = game.drone
    local flying = d.active and not d.returning
    local collidable = flying and d.z < shopperHeight
    local startX, startY = d.lastX or d.x, d.lastY or d.y
    local nearest, nearDistance, close = nil, (flying and 55 or 58)^2, false
    local hazard, hazardDistance = self.hazard, math.huge
    local continuous = self.lastCrowdStep and game.elapsed-self.lastCrowdStep <= dt*1.5
    self.lastCrowdStep, hazard.x = game.elapsed, nil
    local contact, impactTime = nil, 2
    for i = 1, self:shopperCount() do
        local actor = self.shoppers[i]
        local x, y, facing, moving = position(actor, game.elapsed)
        local oldX, oldY = continuous and actor.x or x, continuous and actor.y or y
        local cart = actor.cart and content.cartOffsets[facing]
        local oldCart = actor.cart and content.cartOffsets[continuous and actor.facing or facing]
        actor.x, actor.y, actor.facing = x, y, facing
        actor.frame = moving and math.floor(game.elapsed*6+i)%2 or 0
        local cartX, cartY = cart and x+cart[1], cart and y+cart[2]
        local bodyDistance = distance2(x, y, focus.x, focus.y)
        local cartDistance = cart and distance2(cartX, cartY, focus.x, focus.y)
        local distance = cart and math.min(bodyDistance, cartDistance) or bodyDistance
        if distance < nearDistance then nearest, nearDistance = actor, distance end
        close = close or distance <= 22^2
        if collidable then
            if bodyDistance < hazardDistance and approaches(d, x, y, bodyDistance) then
                hazard.x, hazard.y, hazard.cart, hazardDistance = x, y, false, bodyDistance
            end
            if cart and cartDistance < hazardDistance and approaches(d, cartX, cartY, cartDistance, true) then
                hazard.x, hazard.y, hazard.cart, hazardDistance = cartX, cartY, true, cartDistance
            end
            local hit = contactTime(startX-oldX, startY-oldY, d.x-x, d.y-y, 11)
            if hit and hit < impactTime then contact, impactTime = actor, hit end
            if cart then
                hit = contactTime(startX-oldX-oldCart[1], startY-oldY-oldCart[2], d.x-cartX, d.y-cartY, 12)
                if hit and hit < impactTime then contact, impactTime = actor, hit end
            end
        end
    end

    if game.bubble and game.bubble.untilTime and game.elapsed >= game.bubble.untilTime then game.bubble = nil end
    if contact then
        local time = math.max(0, impactTime-0.025)
        d.x, d.y = startX+(d.x-startX)*time, startY+(d.y-startY)*time
        d.vx, d.vy = 0, 0
        -- A clipped movement never takes a checkpoint from behind a shopper.
        d.lastX, d.lastY = d.x, d.y
        if game.elapsed >= (self.nextBump or 0) then
            self.nextBump = game.elapsed+1.3
            self:react(game, contact, contact.staff and speech.staffBump or speech.bump, true)
            game:sound("shopBump", true)
            if game.clip then game.clip:impact() end
        end
    elseif flying and collidable and nearest and game.elapsed >= (self.nextSpeech or 0) then
        if game.elapsed >= (nearest.nextReaction or 0) then
            self.reaction = (self.reaction or 0)%#speech.nearDrone+1
            self:react(game, nearest, nearest.staff and speech.staffNear or speech.nearDrone[self.reaction])
            nearest.nextReaction = game.elapsed+8
        end
    elseif not d.active and game.elapsed >= (self.nextSpeech or 0) then
        game.bubble = nearest and { actor = nearest, text = chatter[math.floor(game.elapsed)%#chatter+1] }
        self.nextSpeech = game.elapsed+3.8
    end

    if not self.run or not flying then return end
    local run = self.run
    run.closeTime = math.max(0, (run.closeTime or 0)+(close and collidable and dt or -dt))
    if (not contact and run.closeTime < 0.58) or game.elapsed < (run.nextWarning or 0) then return end
    run.closeTime, run.nextWarning = 0, game.elapsed+4.2
    run.warnings = (run.warnings or 0)+1
    if not contact then
        if game.clip then game.clip:impact() end
        game:sound("storeRadio", true)
    end
    if run.warnings >= 3 then
        game:note("Store security called it. Return to the mat.")
        game:returnDrone()
    else
        game:note(contact and "Back off and take a clear aisle." or "Give shoppers room. Store security is watching.")
    end
end

function Mall:nextCourse()
    local number = math.min(self.state.mallWins+1, #content.courses)
    for i = 1, self.state.mallWins do
        if self.state.track == mallTracks[i] then number = i; break end
    end
    local requirement = content.requirement(self.state, number)
    if requirement then return nil, number, requirement end
    return content.courses[number], number
end

function Mall:gates()
    local course = self.run and self.run.course or self:nextCourse()
    return course and self.room[course.gates]
end

function Mall:objective()
    if self.run then
        local course, gate = self.run.course, self.run.gate
        return self.room[course.gates][gate] and course.steps[gate] or course.land
    end
    local course, number = self:nextCourse()
    if not course then return end
    return self.state.mallBrief >= number and course.pad or course.contact
end

function Mall:talk(game)
    local course, number, requirement = self:nextCourse()
    if not course then
        local lines = requirement == content.parkRequirement and { { "vega", requirement } }
            or requirement == content.batteryRequirement and content.checkoutBattery
            or self.state.foodPaid == 0 and self.state.foodJob == 0 and content.pizzaLead or content.checkoutWait
        game:talk(lines)
        game.dialogue.optional = true
        return
    end
    if self.state.mallBrief >= number then
        game:talk(Mall.replayDialogue)
        return
    end
    game:talk(course.briefing, function()
        self.state.mallBrief = number
        game.missions:setTrack(2+number)
        game.waypoint = nil
        game:checkpoint()
        game:note("Course ready. Launch from the mat.")
        game:sound("progress")
    end)
    game.dialogue.optional = true
end

function Mall:canLaunch(game)
    local _, number, requirement = self:nextCourse()
    if requirement then return requirement end
    if self.state.mallBrief < number then return "Talk to Vega before launching." end
    if self.state.equipped ~= 1 then return "Equip the Tiny Whoop for this course." end
    local pad, pilot = self.room.pad, game.player
    if distance2(pad[1], pad[2], pilot.x, pilot.y) > 24^2 then return "Stand on the launch mat." end
end

function Mall:start(game)
    local course, number = self:nextCourse()
    self.run = Course.newRun(self.room[course.gates])
    self.run.course, self.run.number = course, number
    self.nextSpeech, self.nextBump, self.reaction = 0, 0, 0
    for _, shopper in ipairs(self.shoppers) do shopper.nextReaction = nil end
    game.bubble = nil
end

function Mall:update(game, dt)
    local run, drone = self.run, game.drone
    if not run or run.finished or not drone.active or drone.returning then return end
    run.time = run.time+dt
    if Course.raceCrossed(game, run.gates[run.gate]) then
        local repeated = run.lap > 1
        if Course.advance(run) then game:sound(Course.lapSound(run), true)
        elseif repeated then game:sound("gate") end
    end
end

function Mall:finish(game, landed)
    local run = self.run
    self.run = nil
    if not run or not landed then return end
    if not run.finished then
        game:note("Course incomplete. Relaunch from the mat.")
        return
    end
    local course, state = run.course, self.state
    local ticks = math.max(1, math.floor(run.time/step+0.5))
    if state[course.best] == 0 or ticks < state[course.best] then state[course.best] = ticks end
    local result = { title = course.title, recordKey = course.best, raceTime = run.time }
    if state.mallWins >= run.number then return result end
    self.state.mallWins = run.number
    if run.number == 1 then
        game:note("Aisles cleared. Spider has a lead at Beer Goggles.")
    else
        if state.track == mallTracks[run.number] then state.track = 0 end
        game:note("Food court cleared.")
    end
    result.subs = course.subs
    return result
end

return Mall
