local Course = require("gameplay.course")
local mathx = require("engine.mathx")
local drones = require("data.content").drones
local uncutBit = require("data.expansion").bits.uncut
local missions = require("data.missions")

local Lab = {}
Lab.__index = Lab
Lab.tuning = { speed = 0, range = 0, battery = 0, wear = 0 }

local tour = {
    { "spider", "Chat, you're getting the replay for a minute. People left their names on the work orders in here." },
    { "mina", "The sims run the route we flew during the flood. We marked the spots where the calls cut out." },
    { "player", "I thought you fixed fishing radios. You mapped an entire blackout." },
    { "mina", "The first call the relay carried was to a clinic full of people sheltering from the flood. It gave them a way to ask for help." },
    { "player", "How'd Bot get mixed up in all this?" },
    { "mina", "A kid brought him a busted radio. He carried it here in the rain and kept bringing us radios after that. He knows who relies on this place." },
    { "mina", "For the drill, we'll act as if the towers and low roads are out. The boats and clinics will check in and keep their own logs for Holt." },
    { "mina", "Try a loaner here if you want. When you're ready, meet me outside by the slips for the live trial." },
}
Lab.dialogue = { tour = tour }

local Entrances = require("world.entrances")

local function near(actor, point, radius)
    return mathx.distance2(actor.x, actor.y, point[1], point[2]) <= radius^2
end

function Lab.unlocked(state)
    return state.expDone & uncutBit ~= 0
end

function Lab.new(room, state)
    local self = setmetatable({ room = room, state = state, selection = 1, operators = {} }, Lab)
    self.mina = { kind = "ped", style = 5, x = room.mina[1]+13, y = room.mina[2]-9, contact = "labMina" }
    local desks = {}
    for _, desk in ipairs(room.buildings) do
        if desk.simRow then desks[desk.simRow] = desk end
    end
    for i, point in ipairs(room.workstations) do
        self.operators[i] = { kind = "labOperator", index = i, x = point[1], y = point[2], support = desks[point[3]] }
    end
    return self
end

function Lab:interaction(game)
    if game.room == self.room then
        if near(game.player, self.room.mina, 29) then return "labTalk", "Talk to Mina Vale" end
        if near(game.player, self.room.bench, 26) then return "labSelect", "Change test drone" end
    elseif Entrances.at(game, "stormLab") then
        return "labEnter", "Enter Floodway Repair Co-op"
    end
end

function Lab:interact(game, action)
    if action == "labEnter" then
        game:useDoor(true, self.room)
    elseif action == "labSelect" then
        self.selection = self.selection % #drones+1
        game:note(string.format(game.platform.tr("Test loaner: %s"), game.platform.tr(self:spec().name)))
        game:sound("select")
    else
        game:talk(tour, function()
            if self.state.stormVisit ~= 2 then
                self.state.stormVisit = 2
                game:followMain(missions.labIndex)
                game:checkpoint()
            end
        end)
        game.dialogue.required = self.state.stormVisit < 2
    end
end

function Lab:spec()
    return drones[self.selection]
end

function Lab:onPad(player)
    return near(player, self.room.pad, 30)
end

function Lab:objective()
    if self.run then return self.run.objective end
    if self.state.stormVisit ~= 2 then
        return { title = "Inside the Workshop", text = "Talk to Mina Vale in the workshop", point = self.room.mina }
    end
end

function Lab:start()
    self.run = Course.newRun(self.room.gates)
    self.run.objective = { title = "Test flight", text = "Follow the test circuit", gate = 1 }
end

function Lab:update(game, dt)
    local run = self.run
    if not run or run.finished or not game.drone.active or game.drone.returning then return end
    run.time = run.time+dt
    if Course.raceCrossed(game, run.gates[run.gate]) then
        if Course.advance(run) then
            run.objective = { title = "Test flight", text = "Return to the test pad", signal = "labLand" }
            game:sound("lap", true)
        else
            run.objective.gate = run.gate
        end
    end
end

function Lab:finish(game, landed)
    local run = self.run
    self.run = nil
    if run and landed and run.finished then
        return { title = "Test flight", report = string.format(game.platform.tr("Test lap %.1f s"), run.time) }
    end
end

function Lab:renderActors(renderer, game)
    renderer:collect(self.mina, game.camera, 24)
    for _, operator in ipairs(self.operators) do renderer:collect(operator, game.camera, 42) end
end

function Lab:renderSprite(renderer, game, entry)
    if entry.actor.kind ~= "labOperator" then return false end
    local p, x, y, scale = renderer.p, entry.x, entry.y, game.camera.scale/100
    local function box(dx, dy, w, h, color) p.fill(x+dx*scale, y+dy*scale, w*scale, h*scale, color) end
    box(-16, -39, 32, 23, 0x202d34)
    box(-13, -36, 26, 16, 0x548799)
    box(-13, -28, 26, 8, 0x345843)
    box(-8, -24, 16, 2, 0x79bba4)
    local offset = math.sin(game.elapsed*2.1+entry.actor.index)*9
    box(offset-2, -30, 5, 2, 0xffcb71)
    box(-4, -16, 8, 3, 0x37474b)
    box(-10, -11, 20, 12, 0x484469)
    box(-9, -10, 4, 4, 0xf1a579)
    box(-5, -16, 10, 8, 0x82576e)
    box(-4, -9, 8, 2, 0xb79876)
    return true
end

return Lab
