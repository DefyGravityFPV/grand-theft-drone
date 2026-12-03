local Progress = { maxBytes = 2048, maxKeyLength = 48 }

local accepted, completed = 1, 2

function Progress.valid(key)
    return type(key) == "string" and #key <= Progress.maxKeyLength
        and string.match(key, "^[a-z][a-z0-9_.%-]*$") ~= nil
end

function Progress.accepted(state, key)
    return state.contentProgress and state.contentProgress[key] == accepted
end

function Progress.complete(state, key)
    return state.contentProgress and state.contentProgress[key] == completed
end

function Progress.canRecord(state, key)
    if not Progress.valid(key) then return false end
    local entries = state.contentProgress or {}
    if entries[key] ~= nil then return true end
    local bytes = #key+2
    for existing in pairs(entries) do bytes = bytes+#existing+3 end
    return bytes <= Progress.maxBytes
end

local function mark(state, key, status)
    if not Progress.canRecord(state, key) then return false end
    local entries = state.contentProgress or {}
    entries[key] = math.max(entries[key] or 0, status)
    state.contentProgress = entries
    return true
end

function Progress.accept(state, key)
    return mark(state, key, accepted)
end

function Progress.finish(state, key)
    return mark(state, key, completed)
end

function Progress.encode(entries)
    local tokens = {}
    for key, status in pairs(entries or {}) do
        if not Progress.valid(key) or (status ~= accepted and status ~= completed) then return nil end
        tokens[#tokens+1] = key .. ":" .. status
    end
    table.sort(tokens)
    local encoded = table.concat(tokens, ",")
    if #encoded <= Progress.maxBytes then return encoded end
end

function Progress.decode(encoded)
    if type(encoded) ~= "string" or #encoded > Progress.maxBytes then return nil end
    local entries, bytes = {}, 0
    for token in string.gmatch(encoded, "[^,]+") do
        local key, status = string.match(token, "^([^:]+):([12])$")
        if not Progress.valid(key) or entries[key] then return nil end
        entries[key] = tonumber(status)
        bytes = bytes+#token+1
    end
    if #encoded == 0 or bytes == #encoded+1 then return entries end
end

return Progress
