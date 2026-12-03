local content = require("data.missions")
local distance2 = require("engine.mathx").distance2
local Entrances = require("world.entrances")
local Records = {}
Records.__index = Records

local briefing = {
    { "bot", "When the river went over the seawall, the low roads flooded. So did the street repeaters that carry harbor radio calls." },
    { "bot", "The repair co-op put a repeater on a drone. The fire station and the clinics could hear each other again." },
    { "bot", "This week the FAA took that repeater and the spare radios. The receipt leaves out where the crate went." },
    { "player", "You want me on this? Holt just sat me down over one pass behind Red Tag." },
    { "bot", "You've finished jobs in the air, on the ground, and at JB's bench. The freight clerks know my face. I'll get you in." },
    { "bot", "You've got enough people watching now that they'll ask questions if the proof goes missing." },
    { "player", "What kind of proof am I bringing back?" },
    { "bot", "The signed freight ledger. Find the safe in this annex, open its terminal and bring me the ledger. Leave the rest alone." },
    { "spider", "My stream's on a replay. Chat can spend twenty minutes telling me what my rates should've been." },
}

local handoff = {
    { "bot", "FAA release number and a DJX receiving stamp, on the same page. I'll keep a copy. Take the original to Mina at the west-side test pad." },
    { "player", "DJX has the crate. Does Mina have anything left she can fly?" },
    { "bot", "Ask her. That co-op kept my radio going on a budget of about twelve bucks. I want those people to get their gear back." },
}
Records.dialogue = { briefing = briefing, handoff = handoff }

function Records.new(map)
    return setmetatable({ room = map.recordsInterior, door = map.recordsDoor,
        bot = { kind = "ped", style = 5, id = "bot", x = map.recordsDoor[1]-19, y = map.recordsDoor[2]+4,
            contact = "recordsDoor" } }, Records)
end

local function nearby(game, point, radius)
    return distance2(game.player.x, game.player.y, point[1], point[2]) <= radius^2
end

function Records:visible(game)
    return not game.inside and game.missions:branch(content.recordsIndex) ~= nil
end

function Records:interaction(game)
    local stage = game.state.recordsJob
    if game.room == self.room then
        if stage == 1 and nearby(game, self.room.safe, 30) then return "recordsTerminal", "Open safe terminal" end
    elseif Entrances.at(game, "recordsDoor") then
        return "recordsEnter", "Break into the records annex"
    elseif not game.mounted and nearby(game, self.door, 31) and self:visible(game) then
        if stage == 0 then return "recordsBrief", "Hear Bot's plan" end
        if stage == 2 then return "recordsHandoff", "Hand the ledger to Bot" end
    end
end

function Records:action(game, key)
    if key == "recordsBrief" then
        game:talk(briefing, function()
            game.state.recordsJob = 1
            game:trackMission(content.recordsIndex)
            game:checkpoint()
        end)
    elseif key == "recordsEnter" then
        game:useDoor(true, self.room)
    elseif key == "recordsTerminal" then
        game.menuRequest = "terminal"
    elseif key == "recordsHandoff" then
        game:talk(handoff, function()
            game.state.recordsJob = 3
            game:followMain(content.recordsIndex)
            game.bus:emit("reward", { label = content.records.title, cash = 200 })
            game:checkpoint()
        end)
    end
end

function Records:objective(game)
    if game.room == self.room and game.state.recordsJob < 3 then
        return game.state.recordsJob == 2 and content.records.exit or content.records.inside
    end
end

function Records:openSafe(game)
    if game.room ~= self.room or game.state.recordsJob ~= 1 then return end
    game.state.recordsJob = 2
    game:note("Ledger recovered. Bring it to Bot.")
    game:sound("faaLatch", true)
    game:updateRoute()
    game:checkpoint()
end

return Records
