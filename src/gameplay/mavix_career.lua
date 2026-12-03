local definitions = require("data.missions")
local broker = require("data.mavix_broker")
local jobs = require("gameplay.mavix_jobs")
local Loadout = require("gameplay.loadout")
local mathx = require("engine.mathx")

local Career = {}
Career.__index = Career
local briefInterval = 1200 -- Deciseconds of active play.

function Career.new(map, state)
    local point = map.academyInterior.academyHost
    return setmetatable({
        map = map, state = state,
        actor = { kind = "ped", style = 5, x = point[1], y = point[2], contact = "mavixBroker" },
        padObjective = {},
    }, Career)
end

function Career:requirement(spec)
    local state = self.state
    if state.story < 5 then return "Finish First Flight" end
    if state.partCert ~= 1 and state.mavix ~= 1 then return "Requires Part 107 and a DJX Mavix from JB." end
    if state.partCert ~= 1 then return "Pass Part 107 at FAA headquarters." end
    if state.mavix ~= 1 then return "Save for the DJX Mavix at JB's FPV Shop." end
    if spec and spec.batteryLevel and Loadout.value(state, 4, "battery") < spec.batteryLevel then
        return "Upgrade the Mavix to Plus Battery +2 at JB's FPV Shop."
    end
end

function Career:waitSeconds()
    return math.max(0, math.ceil((self.state.mavixReadyAt-self.state.playDeciseconds)/10))
end

function Career:branch(index)
    local state = self.state
    if index <= state.mavixCompleted then return nil, "COMPLETE" end
    local contact = definitions.branches[definitions.mavixTracks[index]]
    if index ~= state.mavixCompleted+1 or state.story < 5 then return nil, "LOCKED", "Finish First Flight" end
    local spec = jobs.specs[index]
    if state.mavixAccepted == 1 then
        local objective = self.padObjective
        objective.title, objective.place = spec.title, spec.place
        objective.text = state.equipped == 4 and "Take the Mavix to the marked launch pad" or "Equip your DJX Mavix"
        return objective, "ACTIVE", state.equipped ~= 4 and objective.text or nil
    end
    local requirement = self:requirement(spec)
    if requirement then return contact, "LOCKED", requirement end
    local wait = self:waitSeconds()
    if wait > 0 then
        if wait ~= self.lastWait then
            self.lastWait, self.waitText = wait, string.format("Next client ready in %ds of play.", wait)
        end
        return contact, "WAITING", self.waitText
    end
    return contact, "AVAILABLE"
end

function Career:onPad(game)
    if game.inside or self.state.mavixAccepted ~= 1 then return end
    local spec = jobs.specs[self.state.mavixCompleted+1]
    local point = spec and self.map[spec.place]
    if point and mathx.distance2(game.player.x, game.player.y, point[1], point[2]) <= 27^2 then return spec end
end

function Career:brief(game)
    local state = self.state
    local index = state.mavixCompleted+1
    local job = broker.jobs[index]
    game:talk(job.briefing, function()
        state.mavixAccepted = 1
        game:trackMission(definitions.mavixTracks[index])
        game:sound("progress")
        game:checkpoint()
    end)
    game.dialogue.optional = true
end

function Career:interact(game)
    local state = self.state
    local wait = self:waitSeconds()
    local spec = jobs.specs[state.mavixCompleted+1]
    if state.grahamSeen ~= 1 then
        game:talk(broker.meet, function()
            if spec and not self:requirement(spec) and wait == 0 then self:brief(game) end
        end)
    elseif state.mavixDebrief < state.mavixCompleted then
        local paid = state.mavixCompleted
        game:talk(broker.jobs[paid].success, function()
            state.mavixDebrief = paid
            game:checkpoint()
            if spec and not self:requirement(spec) and self:waitSeconds() == 0 then self:brief(game) end
        end)
    elseif state.mavixCompleted == #jobs.specs then
        game:talk(broker.finished)
    elseif state.partCert ~= 1 then
        game:talk(broker.locked.license)
    elseif state.mavix ~= 1 then
        game:talk(broker.locked.aircraft)
    elseif self:requirement(spec) then
        game:talk(broker.locked.endurance)
    elseif wait > 0 then
        game:talk(broker.locked.wait, function() game:note(string.format("Next client ready in %ds of play.", self:waitSeconds())) end)
    else
        self:brief(game)
    end
end

function Career:start()
    self.run = jobs.new(self.state.mavixCompleted+1)
end

function Career:finish(game, landed)
    local run = self.run
    if not run then return end
    self.run = nil
    if not landed then return end
    if not run.completed then
        local retry = broker.jobs[self.state.mavixCompleted+1].retry
        game:note(retry[1][2])
        return
    end
    if run.spec.landingReserve and game.drone.battery < run.spec.landingReserve then
        game:note("Contract needs 55% charge at landing. Take a fresh pack and try again.")
        return
    end
    local state = self.state
    state.mavixCompleted, state.mavixAccepted = state.mavixCompleted+1, 0
    state.mavixReadyAt = state.mavixCompleted < #jobs.specs and math.min(100000000, state.playDeciseconds+briefInterval) or 0
    return { title = run.spec.title, cash = run.spec.cash, report = run.spec.report }
end

return Career
