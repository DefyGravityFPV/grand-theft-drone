local Events = require("engine.events")
local mathx = require("engine.mathx")
local dialogue = require("data.content").dialogue
local chapter = require("data.missions").story[3]

local JBDemo = {}
JBDemo.__index = JBDemo

local loaners = {
    { name = "Low Expectations", glyph = "whoop", speed = 88, accel = 145, brake = 125, climb = 44, battery = 110, range = 300 },
    { name = "Bench Special", glyph = "bench", speed = 104, accel = 230, brake = 240, climb = 48, battery = 110, range = 300 },
}
local stock = { speed = 0, range = 0, battery = 0, wear = 0 }
local silent = Events.new()
local steeringTime, faultTime, burstTime = 0.28, 1.55, 1.45
local crackleTime = 0.36
local revealTime, gaspTime, titleTime = 6.3, 3.2, 4.55
local cueTime, liftTime, sweepTime = 0.6, 0.65, 1.65
local title = chapter.title
local briefing = { title = title, text = "Talk to JB at the workbench", signal = "loanerBrief" }
local launch = {
    { title = title, text = "Launch Low Expectations", signal = "loanerLaunch" },
    { title = title, text = "Launch the Bench Special", signal = "loanerLaunch" },
}
local steer = { title = title, text = "Nudge the loaner left or right", signal = "loanerMove" }
local land = { title = title, text = "It's drifting. Bring it back.", signal = "loanerReturn" }
local sputter = { title = title, text = "The motor is sputtering", signal = "loanerFault" }
local aftermath = { title = title, text = "There goes the bench special", signal = "loanerBurst" }

function JBDemo.new(state)
    return setmetatable({ state = state, input = {} }, JBDemo)
end

function JBDemo:objective()
    if self.burst then return self.burst.delay > 0 and sputter or aftermath end
    local trial, step = self.trial, self.state.jbDemo
    if trial then
        if trial.fault then return sputter end
        if trial.steerTime >= steeringTime then return land end
        return steer
    end
    if step == 1 then return launch[1] end
    if step == 3 then return launch[2] end
    return briefing
end

function JBDemo:talk(game)
    local state, step = self.state, self.state.jbDemo
    if step == 0 then
        game:talk(dialogue.shop, function()
            state.jbDemo = 1
            game:checkpoint()
        end)
    elseif step == 2 then
        game:talk(dialogue.shopSecond, function()
            state.jbDemo = 3
            game:checkpoint()
        end)
    elseif step == 4 then
        game:talk(dialogue.shopBeforeReveal, function()
            local camera = game.camera
            self.reveal = { age = 0, duration = revealTime, x = camera.x, y = camera.y, zoom = camera.zoom }
        end)
        game.dialogue.required = true
    else
        game:talk(dialogue.shopReady)
    end
end

function JBDemo:launch(game)
    local step = self.state.jbDemo
    if self.burst or self.reveal then return true end
    if step ~= 1 and step ~= 3 then return false end
    if game.space:floor(game.player.x, game.player.y, 6) > 0 then return true end
    local index = step == 1 and 1 or 2
    self.trial = { index = index, age = 0, steerTime = 0 }
    game.notice = nil
    game.drone.battery = 1
    game.drone:launch(game.player, loaners[index], stock, 19)
    game:sound("launch")
    game:showVehicle(index == 1 and "expectations" or "bench")
    return true
end

function JBDemo:cancel(game)
    if not self.trial then return false end
    self.trial = nil
    local drone = game.drone
    drone.active, drone.returning, drone.battery, drone.wear = false, false, 1, 0
    return true
end

local function detonate(game)
    game.state.jbDemo = 4
    game:checkpoint()
    game:sound("impact", true)
end

function JBDemo:updateFlight(game, dt, input)
    local trial, drone = self.trial, game.drone
    if not trial then return false end
    trial.age = trial.age+dt
    if not drone.returning and math.max(math.abs(input.x), math.abs(input.y)) >= 0.26 then
        trial.steerTime = trial.steerTime+dt
    end
    if trial.index == 1 then
        local rough = self.input
        rough.x = mathx.clamp(input.x*0.8+math.sin(trial.age*5)*0.28, -1, 1)
        rough.y, rough.z = input.y*0.75-0.14, input.z
        rough.yaw = mathx.clamp(input.yaw+0.25+math.sin(trial.age*8)*0.22, -1, 1)
        drone:update(dt, rough, game.player, game.space, silent)
    else
        if not trial.fault and trial.steerTime >= steeringTime then
            trial.fault = faultTime
            game:sound("wobble")
        elseif trial.fault then
            trial.fault = trial.fault-dt
        end
        drone:update(dt, input, game.player, game.space, silent)
    end
    if trial.fault and (trial.fault <= 0 or not drone.active) then
        local delay = math.max(0, trial.fault)
        self.burst = { x = drone.x, y = drone.y, z = drone.z, age = 0, delay = delay, duration = burstTime }
        self:cancel(game)
        if delay <= 0 then detonate(game) end
    elseif not drone.active then
        self:cancel(game)
        if trial.index == 1 and trial.steerTime >= steeringTime then
            self.state.jbDemo = 2
            game:checkpoint()
            game:sound("land")
            self:talk(game)
        else
            game:note("Give the loaner some stick before you bring it back.")
        end
    end
    return true
end

local function ease(t)
    t = mathx.clamp(t, 0, 1)
    return t*t*(3-2*t)
end

function JBDemo:revealPose(bench, pilot, age)
    local lift = ease((age-liftTime)/1.36)
    local drift = ease((age-sweepTime)/(gaspTime-sweepTime))
    local dx, dy = pilot.x-bench[1], pilot.y-bench[2]
    local distance = math.max(1, math.sqrt(dx*dx+dy*dy))
    local reach, sweep = drift*0.88, math.sin(drift*math.pi*2)*33
    local height = 18+60*lift-47*drift+math.sin(age*5.8)*2.6*lift
    return bench[1]+dx*reach-dy/distance*sweep, bench[2]+dy*reach+dx/distance*sweep, height, lift, drift
end

function JBDemo:updateScene(game, dt)
    local burst = self.burst
    if burst then
        if burst.delay > 0 then
            burst.delay = burst.delay-dt
            if burst.delay > 0 then return true end
            dt, burst.delay = -burst.delay, 0
            detonate(game)
        end
        local previous = burst.age
        burst.age = previous+dt
        if previous < crackleTime and burst.age >= crackleTime then game:sound("spark") end
        if burst.age >= burst.duration then
            self.burst = nil
            self:talk(game)
        end
        return true
    end
    local reveal = self.reveal
    if not reveal then return false end

    local previous = reveal.age
    reveal.age = reveal.age+dt
    if previous < cueTime and reveal.age >= cueTime then
        reveal.music = game.state.music == 1
        if reveal.music then
            game.platform.play(game.state.sound == 1 and "revealMix" or "revealMusic")
            if game.state.haptic == 1 then game.platform.haptic("glow") end
        else
            game:sound("glow", true)
        end
    end
    if previous < gaspTime and reveal.age >= gaspTime then
        reveal.gasp = true
        if not reveal.music then game:sound("gasp") end
    end
    if reveal.age >= titleTime then reveal.title = chapter.revealTitle end
    local camera, bench, pilot = game.camera, game.room.bench, game.player
    local t = ease(reveal.age/0.85) * ease((revealTime-reveal.age)/0.7)
    local x, y, _, _, drift = self:revealPose(bench, pilot, reveal.age)
    local centerX = (bench[1]+pilot.x)*0.32+x*0.36
    local centerY = (bench[2]+pilot.y)*0.32+y*0.36-17
    local push = math.sin(drift*math.pi)*0.06
    camera.x = reveal.x+(centerX-reveal.x)*t
    camera.y = reveal.y+(centerY-reveal.y)*t
    camera.zoom = reveal.zoom+(1.16+push-reveal.zoom)*t
    camera.scale = math.floor(camera.zoom*100+0.5)
    if reveal.age >= revealTime then
        self.reveal = nil
        game:talk(dialogue.shopReveal, function()
            self.state.whoop, self.state.equipped = 1, 1
            game:objective("firstDrone")
            game:showVehicle("whoop")
            game:sound("publish", true)
        end)
    end
    return true
end

return JBDemo
