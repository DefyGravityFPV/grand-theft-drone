local names = require("config").radioSwitches
local Switches = {}
Switches.__index = Switches
local puzzleSlots = { [4] = 1, [5] = 2, [3] = 3, [2] = 4 }
local sfRadios = { tx15 = true, t15 = true, t15pro = true, t15h7 = true, pa01 = true }
local shRadios = { tx16s = true, tx16smk3 = true, gx15 = true, gx10 = true, t16 = true, t18 = true, t18h7 = true,
    x10 = true, x10express = true, x12s = true, el18 = true, nv14 = true, pl18 = true, pl18u = true }
local legacyButtons = { nv14 = { SC = true, SE = true }, pa01 = { SD = true, SE = true } }
-- Factory switch layouts for the identified radios. Keep custom button banks
-- and optional hardware out of the fallback when the firmware cannot identify them.
local compactSwitches = { SA = 3, SB = 3, SC = 3, SD = 3, SE = 2, SF = 1 }
local fullSwitches = { SA = 3, SB = 3, SC = 3, SD = 3, SE = 3, SF = 2, SG = 3, SH = 1 }
local factorySwitches = {
    tx15 = compactSwitches, t15 = compactSwitches, t15pro = compactSwitches, t15h7 = compactSwitches,
    tx16smk3 = fullSwitches, gx15 = fullSwitches,
    gx10 = { SA = 1, SB = 3, SC = 3, SD = 1, SE = 3, SF = 3, SG = 1, SH = 1 },
}

local function findType(index, name, legacyMomentary, radio, earlyMetadata, canonical)
    if getSourceName and not getSourceName(index) then return end
    local factory = factorySwitches[radio]
    if getSwitchInfo then
        if earlyMetadata and not canonical then return end
        local info = getSwitchInfo(index)
        if info then
            if info.isCustomisableSwitch then return end
            local kind = info.type
            if kind == 1 or kind == 2 or kind == 3 then return kind, kind == 1 end
            return
        end
        -- EdgeTX 2.12.0–2.12.4 can mistake a valid source for a switch position.
        -- Only a known factory switch with a physical source ID can fill that gap.
        if earlyMetadata and factory then return factory[name] end
        return
    end
    -- EdgeTX 2.11 can resolve a source but cannot report its switch type.
    if factory then return factory[name] end
    if radio == "pa01" and name > "SF" then return end
    local extraButtons = legacyButtons[radio]
    return (name == legacyMomentary or extraButtons and extraButtons[name]) and 1 or 2
end

function Switches.new(source, read, radio, earlyMetadata)
    local legacyMomentary = sfRadios[radio] and "SF" or shRadios[radio] and "SH" or nil
    local self = setmetatable({ pads = {}, read = read, binding = {} }, Switches)
    local seen = {}
    for i = 2, #names do
        local name = names[i]
        local index, canonical = source(name)
        local kind, reportedMomentary
        if index and not seen[index] then
            kind, reportedMomentary = findType(index, name, legacyMomentary, radio, earlyMetadata, canonical)
        end
        if kind and read and type(read(index)) == "number" then
            -- Some stock boards report their spring switch as 2POS.
            local stockMomentary = kind == 2 and (radio == "tx16smk3" and name == "SH"
                or (radio == "t15" or radio == "t15pro") and name == "SF")
            if stockMomentary then kind = 1 end
            local pad = { name = name, index = index, momentary = kind == 1 }
            if not pad.momentary then pad.puzzle = puzzleSlots[i] end
            self.pads[i], seen[index] = pad, true
            if pad.momentary then
                local rank = (reportedMomentary and 2 or 0)+(name == legacyMomentary and 1 or 0)
                if not self.momentaryRank or rank > self.momentaryRank then
                    self.momentary, self.momentaryRank = pad, rank
                end
            end
        end
    end
    self.puzzleAvailable = true
    for i = 2, 5 do
        if not self.pads[i] or not self.pads[i].puzzle then self.puzzleAvailable = false; break end
    end
    local cabinetPads = {}
    for _, pad in pairs(self.pads) do
        if not pad.momentary then cabinetPads[#cabinetPads+1] = pad end
    end
    for _, name in ipairs({ "SK", "SL" }) do
        if #cabinetPads >= 4 then break end
        local index, canonical = source(name)
        if index and not seen[index] and read then
            local kind = findType(index, name, legacyMomentary, radio, earlyMetadata, canonical)
            if (kind == 2 or kind == 3) and type(read(index)) == "number" then
                cabinetPads[#cabinetPads+1], seen[index] = { name = name, index = index, extra = true }, true
            end
        end
    end
    if #cabinetPads >= 4 then
        table.sort(cabinetPads, function(a, b) return a.name < b.name end)
        self.cabinetPads, self.cabinetLabels = cabinetPads, { downOnly = true }
        for i = 1, 4 do self.cabinetLabels[i] = cabinetPads[i].name end
    end
    return self
end

function Switches:pad(index)
    if index == 1 then return self.momentary end
    return self.pads[index]
end

function Switches:spare(first, second, third, fourth)
    for i = 2, #names do
        local pad = self.pads[i]
        if pad and not pad.momentary and pad ~= first and pad ~= second and pad ~= third and pad ~= fourth then return pad end
    end
end

function Switches:bindings(state)
    local b = self.binding
    if b.actionIndex == state.mapping and b.launchIndex == state.launchMapping and b.mapIndex == state.mapMapping then
        return b
    end
    b.actionIndex, b.launchIndex, b.mapIndex = state.mapping, state.launchMapping, state.mapMapping
    local action = state.mapping ~= 1 and self:pad(state.mapping) or nil
    local launch, map = self:pad(state.launchMapping), self:pad(state.mapMapping)
    if launch == action then launch = nil end
    if map == action or map == launch then map = nil end
    if state.launchMapping == 2 and launch and launch.momentary then
        launch = self:spare(action, map) or launch
    end
    launch = launch or self:spare(action, map)
    map = map or self:spare(action, launch)
    local momentary = self.momentary
    if momentary == launch or momentary == map then momentary = nil end
    b.launch, b.map, b.downAt = launch, map, nil
    b.action = action and not action.momentary and action or nil
    b.momentary = action and action.momentary and action or momentary
    local missions, backpack = self.pads[4], self.pads[5]
    if missions and (missions.momentary or missions == action or missions == launch or missions == map) then missions = nil end
    if backpack and (backpack.momentary or backpack == action or backpack == launch or backpack == map) then backpack = nil end
    b.missions = missions or self:spare(action, launch, map, backpack)
    b.backpack = backpack or self:spare(action, launch, map, b.missions)
    return b
end

function Switches:nextMapping(index, other, third)
    local a, b = self:pad(other), self:pad(third)
    local candidate = index
    for _ = 1, #names do
        candidate = candidate%#names+1
        local pad = self:pad(candidate)
        if (pad and pad ~= a and pad ~= b) or (candidate == 1 and not pad) then return candidate end
    end
    return index
end

function Switches:poll(raw)
    for _, pad in pairs(self.pads) do
        local value = self.read(pad.index)
        local level = type(value) == "number" and value/1024 or nil
        pad.level = level
        if raw.puzzleSwitches and pad.puzzle then raw.puzzleSwitches[pad.puzzle] = level end
        local on = pad.on
        -- A three-position switch keeps its last end state while passing through center.
        if not level then on = nil
        elseif level > 0.55 then on = true
        elseif level and (level < -0.55 or pad.momentary) then on = false end
        pad.pressed, pad.released = on == true and pad.on == false, on == false and pad.on == true
        pad.on = on
    end
    if raw.arcadeLevers then
        for i = 1, 4 do
            local pad = self.cabinetPads[i]
            local level = pad.level
            if pad.extra then
                local value = self.read(pad.index)
                level = type(value) == "number" and value/1024 or nil
            end
            raw.arcadeLevers[i] = level
        end
    end
end

return Switches
