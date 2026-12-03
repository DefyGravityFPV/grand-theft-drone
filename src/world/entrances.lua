local distance2 = require("engine.mathx").distance2
local Entrances = {}

Entrances.sites = {
    { place = "shop", name = "JB's FPV Shop", radius = 28, action = "shop",
        available = function(g) return g.state.story >= 3 end },
    { place = "megaMall", name = "Red Tag Superstore", doorName = "Red Tag", radius = 29, action = "mall",
        available = function(g) return g.state.story >= 5 end },
    { place = "faaHq", name = "FAA headquarters", doorName = "FAA HQ", radius = 29, action = "faa", role = "enter", dismount = true,
        available = function(g) return g.state.story >= 5 and (g.state.mallWins > 0 or g.state.faaCase >= 2) end },
    { place = "recordsDoor", name = "Records annex", radius = 31, action = "recordsEnter", dismount = true,
        available = function(g) return g.state.recordsJob == 1 end },
    { place = "stormLab", name = "Floodway Repair Co-op", radius = 29, action = "labEnter", dismount = true,
        available = function(g) return g:locationKnown("stormLab") end },
    { place = "beerGoggles", name = "Beer Goggles", radius = 28, action = "beerEnter",
        available = function() return true end },
    { place = "djxHq", name = "DJX Headquarters", doorName = "DJX HQ", radius = 29, action = "djxEnter",
        available = function() return true end },
    { place = "mavixBroker", name = "Reverneau Aerial Academy", doorName = "Aerial Academy", radius = 29, action = "academyEnter", labelBelow = true,
        available = function() return true end },
}

local byPlace = {}
for _, entry in ipairs(Entrances.sites) do byPlace[entry.place] = entry end

function Entrances.at(g, place)
    local entry, point = byPlace[place], g.map[place]
    return not g.inside and (not entry.dismount or not g.mounted) and entry.available(g)
        and distance2(g.player.x, g.player.y, point[1], point[2]) <= entry.radius^2
end

function Entrances.exit(g)
    if not g.room or g.room == g.map.faaInterior and g.state.faaCase == 2 then return end
    return g.room.entry, g.room == g.map.faaInterior and 35 or 28
end

function Entrances.atExit(g)
    local exit, radius = Entrances.exit(g)
    return exit and distance2(g.player.x, g.player.y, exit[1], exit[2]) <= radius^2
end

function Entrances.match(g, x, y)
    if g.inside then
        local exit = Entrances.exit(g)
        if exit and exit[1] == x and exit[2] == y then return "exit" end
    else
        for _, entry in ipairs(Entrances.sites) do
            local point = g.map[entry.place]
            if point[1] == x and point[2] == y and entry.available(g) then return "enter" end
        end
    end
end

return Entrances
