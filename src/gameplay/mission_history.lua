local definitions = require("data.missions")
local borrowedComplete = require("data.rc").borrowedComplete
local ContentProgress = require("engine.content_progress")

local History = { VERSION = 30, maxBytes = 1024, recentLimit = 3, items = {} }
local order, idsByBranch = {}, {}

-- Existing indexed branches are append-only. New expansion jobs name their history entries.
local legacyBranches = 70
local opening = { { 253, 1, 2 }, { 254, 3, 3 }, { 255, 4, 4 } }
for _, chapter in ipairs(opening) do
    local id, stage, finish = table.unpack(chapter)
    History.items[id] = { chapter = definitions.story[stage], finish = finish, group = "main" }
    order[#order+1] = id
end

local function register(index, group)
    local branch = definitions.branches[index]
    local job = branch.expansion
    local id
    if job and not job.bit then
        id = job.id
    else
        assert(index <= legacyBranches, "New history entry needs a stable mission ID: " .. branch.title)
        id = index
    end
    assert(id and not History.items[id], "Duplicate or missing mission history ID: " .. branch.title)
    idsByBranch[index] = id
    History.items[id] = { branch = branch, index = index, group = group }
    order[#order+1] = id
end

register(definitions.parkIndex, "main")
for _, index in ipairs(definitions.mainPath) do register(index, "main") end
for index, branch in ipairs(definitions.branches) do
    if not branch.conversation and not idsByBranch[index] then register(index, "side") end
end

function History.idForBranch(index)
    return idsByBranch[index]
end

function History.completed(state, id)
    if type(id) == "string" then return ContentProgress.complete(state, "mission." .. id) end
    local item = History.items[id]
    if not item then return false end
    if item.chapter then return state.story > item.finish end
    local branch = item.branch
    if branch.expansion then return state.expDone & branch.expansion.bit ~= 0 end
    if branch.rc then return state[branch.rc.best] > 0 end
    if branch.mavix then return state.mavixCompleted >= branch.mavix end
    if branch.airspace then return state.faaCase == 3 end
    if branch.exam then return state.partCert == 1 end
    if branch.records then return state.recordsJob == 3 end
    if branch.lab then return state.stormVisit == 2 end
    if branch.borrowed then return state.borrowedGear >= borrowedComplete end
    if branch.wins then return state.mallWins > branch.wins end
    if branch.job then
        return state[branch.job.complete] == 1 and (not branch.job.after or state.devTalk == 1)
    end
    local field = branch.complete or branch.completions or branch.best
    return field ~= nil and state[field] > 0
end

local function tokenFor(id)
    if type(id) == "string" then return "@" .. id end
    return string.format("%02x", id)
end

local function tokenId(token)
    if string.match(token, "^[0-9a-f][0-9a-f]$") then return tonumber(token, 16) end
    local id = string.match(token, "^@(.+)$")
    if id and ContentProgress.valid("mission." .. id) then return id end
end

function History.valid(journal, version)
    if type(journal) ~= "string" or #journal > History.maxBytes then return false end
    if journal == "" then return true end
    if version and version < History.VERSION then
        return #journal%2 == 0 and string.match(journal, "^[0-9a-f]+$") ~= nil
    end
    local expected = 1
    for first, token, after in string.gmatch(journal, "()([^,]+)()") do
        if first ~= expected or not tokenId(token) then return false end
        expected = after+1
    end
    return expected == #journal+2
end

function History.observed(state)
    local seen = {}
    for _, id in ipairs(order) do
        if History.completed(state, id) then seen[id] = true end
    end
    return seen
end

function History.record(state, observed)
    local journal = state.missionHistory
    local added
    for _, id in ipairs(order) do
        if not observed[id] and History.completed(state, id) then
            if not added then added = journal ~= "" and { journal } or {} end
            added[#added+1] = tokenFor(id)
            observed[id] = true
        end
    end
    if not added then return end
    journal = table.concat(added, ",")
    if #journal > History.maxBytes then
        local separator = string.find(journal, ",", #journal-History.maxBytes, true)
        journal = separator and string.sub(journal, separator+1) or ""
    end
    state.missionHistory = journal
end

function History.clean(state, journal, version)
    if not History.valid(journal, version) then return "" end
    local pattern = version and version < History.VERSION and ".." or "[^,]+"
    local clean, seen = {}, {}
    for token in string.gmatch(journal, pattern) do
        local id = tokenId(token)
        if id and not seen[id] and History.completed(state, id) then
            clean[#clean+1], seen[id] = token, true
        end
    end
    return table.concat(clean, ",")
end

function History.list(state, limit)
    local items, seen = {}, {}
    local journal = {}
    for token in string.gmatch(state.missionHistory, "[^,]+") do journal[#journal+1] = tokenId(token) end
    for at = #journal, 1, -1 do
        local id = journal[at]
        if History.items[id] and not seen[id] and History.completed(state, id) then
            items[#items+1], seen[id] = id, true
            if #items == limit then return items end
        end
    end
    if not limit then
        for _, id in ipairs(order) do
            if not seen[id] and History.completed(state, id) then items[#items+1] = id end
        end
    end
    return items
end

return History
