local packs = require("data.arcade_packs")

local arcade = {
    { id = "ultra-dot", title = "Ultra Dot", marquee = { "ULTRA", "DOT" }, color = 0xffa7ce, art = "arcade_ultra_dot",
        record = "arcadeUltra", goal = 7, cred = 1, standings = {
            { "Capt Vanny", 30 }, { "Botshredder", 18 }, { "Spider Streamer", 16 },
            { "FrankieFPV", 14 }, { "Infinity FPV", 12 },
        } },
    { id = "flappy-drone", title = "Flappy Drone", marquee = { "FLAPPY", "DRONE" }, color = 0xb5edac, art = "arcade_flappy_drone",
        record = "arcadeFlappy", goal = 10, cred = 2, standings = {
            { "Capt Vanny", 90 }, { "Botshredder", 34 }, { "Spider Streamer", 32 },
            { "Infinity FPV", 24 }, { "Chuggy-FPV", 19 },
        } },
    { id = "bad-reflex", title = "Bad Reflex", marquee = { "BAD", "REFLEX" }, color = 0x93dcff,
        record = "arcadeReflex", direct = true },
}

for _, cabinet in ipairs(arcade) do cabinet.pack = packs[cabinet.id] end

arcade.crewGate = arcade[1].pack ~= nil and arcade[2].pack ~= nil
arcade.houseLevel = 30

function arcade.requirement(state)
    if not arcade.crewGate then return end
    local cred = state.arcadeCred
    if cred == 0 then return "Earn both arcade marks at Beer Goggles" end
    if cred & 1 == 0 then return "Earn Vanny's Ultra Dot mark at Beer Goggles" end
    if cred & 2 == 0 then return "Earn the Flappy Drone mark at Beer Goggles" end
end

function arcade.cabinetAt(room, x, y)
    local left, top = table.unpack(room.arcade)
    if y < top+80 or y > top+115 then return end
    for i, cabinet in ipairs(arcade) do
        if math.abs(x-(left+32+(i-1)*room.cabinetPitch)) <= 39 then return cabinet end
    end
end

arcade.rivalsBrief = {
    { "bot", "I left thirty-four gaps on the board." },
    { "spider", "Mine was thirty-two with commentary. Try doing both." },
    { "bot", "You hit a pipe while you were thanking a subscriber." },
    { "spider", "Fine. Pilot, pull up a stool. Get the crew mark and you're in the rematch." },
}

arcade.rivalsClear = {
    { "bot", "Nice line. You move for the next pipe before this one's even gone." },
    { "spider", "We have a three-way rematch. This time I'm muting my own chat." },
}

arcade.rivalsSolo = {
    { "bot", "Spider's over there. He's trying to explain why live commentary costs two gaps." },
    { "bot", "Take a turn at Flappy Drone. Get the crew mark and you can settle our rematch." },
}

arcade.rivalsSoloClear = {
    { "bot", "Nice line. I'll tell Spider we're making room for a third." },
}

arcade.vannyBrief = {
    { "vanny", "My crew has a standing rule. Put both arcade marks on this board and we'll spot for you at Propstock." },
    { "player", "Is dodging an alien ship part of qualifying now?" },
    { "vanny", "Keeping your thumb steady when the screen fills up is. The crew knows what that looks like." },
}

arcade.vannyClear = {
    { "vanny", "Both marks are up. My crew's in. We'll see you at the Propstock flight line once you qualify." },
}

return arcade
