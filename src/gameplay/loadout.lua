local content = require("data.content")
local clamp = require("engine.mathx").clamp
local Loadout = { fields = {} }
local stats = { "battery", "speed", "range", "wear" }
local suffixes = { "Battery", "Speed", "Range", "Wear" }
local keys, positions = {}, {}
local bonuses = {}
for _, upgrade in ipairs(content.upgrades) do bonuses[upgrade.id] = upgrade.bonus end
for i, stat in ipairs(stats) do positions[stat] = i end

for i, drone in ipairs(content.drones) do
    keys[i] = {}
    for j, suffix in ipairs(suffixes) do
        local key = drone.id .. suffix
        keys[i][j] = key
        Loadout.fields[#Loadout.fields+1] = key
    end
end

function Loadout.capture(state)
    for i, stat in ipairs(stats) do state[keys[state.equipped][i]] = state[stat] end
end

function Loadout.equip(state, index)
    if state.equipped == index then return end
    Loadout.capture(state)
    state.equipped = index
    for i, stat in ipairs(stats) do state[stat] = state[keys[index][i]] end
end

function Loadout.value(state, index, stat)
    if index == state.equipped then return state[stat] end
    return state[keys[index][positions[stat]]]
end

function Loadout.set(state, index, stat, value)
    state[keys[index][positions[stat]]] = value
    if index == state.equipped then state[stat] = value end
end

function Loadout.bonus(spec, stat)
    return spec.upgradeBonus and spec.upgradeBonus[stat] or bonuses[stat]
end

function Loadout.upgradeName(spec, item)
    return spec.upgradeNames and spec.upgradeNames[item.id] or item.name
end

function Loadout.summary(state, index, tr)
    local spec, installed = content.drones[index], {}
    if state[spec.id] ~= 1 then return end
    for _, item in ipairs(content.upgrades) do
        local level = Loadout.value(state, index, item.id)
        if level > 0 then
            local name = spec.upgradeNames and spec.upgradeNames[item.id] or item.shortName or item.name
            installed[#installed+1] = string.format("%s +%d", tr(name), level)
        end
    end
    if #installed > 0 then return table.concat(installed, " · ") end
end

function Loadout.restore(state, migrate)
    for i, frame in ipairs(keys) do
        for j, key in ipairs(frame) do
            local stat = stats[j]
            local value = state[key] or 0
            -- Only the original three models shared tuning in the legacy schema.
            if i == state.equipped or (migrate and i <= 3 and stat ~= "wear") then value = state[stat] end
            state[key] = clamp(value, 0, stat == "wear" and 99 or 3)
            if i == state.equipped then state[stat] = state[key] end
        end
    end
end

return Loadout
