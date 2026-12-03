local Locale = { names = require("data.languages") }
local registry = require("data.locale_registry")
local radioLanguages = {}
for index, language in ipairs(registry) do
    for _, alias in ipairs(language.radio) do radioLanguages[alias] = index-1 end
end

local function unchanged(text)
    return text
end

local chunkSize, maxRow, catalogReserve = 4096, 1536, 24*1024
local function findPackedRow(rows, key)
    local prefix = key .. "\t"
    local low, high = 1, #rows
    while low <= high do
        local middle = (low+high)//2
        local row = rows[middle]
        if string.find(row, prefix, 1, true) == 1 then return string.sub(row, #prefix+1) end
        if row < prefix then low = middle+1 else high = middle-1 end
    end
end

local function packedPhrases(rows)
    table.sort(rows)
    local previous
    for _, row in ipairs(rows) do
        local key = string.sub(row, 1, string.find(row, "\t", 1, true)-1)
        if key == previous then return end
        previous = key
    end
    return setmetatable(rows, { __index = findPackedRow })
end

local function readRows(file, code, available)
    local chunk = io.read(file, chunkSize)
    if not chunk then return end
    local catalog, size, count, first = string.match(chunk, "^GTD LOCALE 1\t([a-z0-9_]+)\t(%d+)\t(%d+)\n()")
    if catalog ~= code then return end
    size, count = tonumber(size), tonumber(count)
    if size > 96*1024 or count > 1024 then return end
    -- Leave the same headroom for the game. Under pressure keep one string
    -- and an array slot per row in place of two strings and a hash node.
    local packed = type(available) == "number" and available < size+count*96+catalogReserve
    if packed and available < size+count*64+catalogReserve then return end

    local phrases, received, entries = {}, #chunk-first+1, 0
    local start = first
    while true do
        if received > size or string.find(chunk, "[%z\1-\8\11-\31]") then return end
        local stop = string.find(chunk, "\n", start, true)
        while stop do
            if stop-start+1 > maxRow then return end
            local split = string.find(chunk, "\t", start, true)
            if not split or split <= start or split >= stop-1 or entries == count then return end
            local extra = string.find(chunk, "\t", split+1, true)
            if extra and extra < stop then return end
            entries = entries+1
            if packed then
                phrases[entries] = string.sub(chunk, start, stop-1)
            else
                local key = string.sub(chunk, start, split-1)
                if phrases[key] then return end
                phrases[key] = string.sub(chunk, split+1, stop-1)
            end
            start = stop+1
            stop = string.find(chunk, "\n", start, true)
        end
        local tail = string.sub(chunk, start)
        if received == size then
            local excess = io.read(file, 1)
            if #tail ~= 0 or entries ~= count or excess and #excess > 0 then return end
            if packed then return packedPhrases(phrases) end
            return phrases
        end
        if #tail >= maxRow then return end
        chunk = nil
        if type(available) == "number" and available < 160*1024 then collectgarbage("step", 16) end
        local nextChunk = io.read(file, chunkSize)
        if not nextChunk or #nextChunk == 0 then return end
        received, chunk, start = received+#nextChunk, tail .. nextChunk, 1
    end
end

local function radioCatalog(language, code, platform)
    local available = platform.freeMemory and platform.freeMemory()
    if type(available) == "number" and available < catalogReserve then return end
    local file = io.open(string.format("/SCRIPTS/GTD/gtd-locale-%02d.tsv", language), "r")
    if not file then return end
    local ok, phrases = pcall(readRows, file, code, available)
    io.close(file)
    if ok then return phrases end
end

function Locale.translator(language, platform)
    local entry = registry[language+1]
    if language == 0 or not entry then return unchanged end
    local phrases
    if platform and platform.native then
        phrases = radioCatalog(language, entry.code, platform)
    else
        phrases = require("data.locale_" .. entry.code)
    end
    local story = entry.code == "es" and require("data.spanish") or entry.code == "uk" and require("data.uk_story")
    if not phrases and not story then return unchanged end
    return function(text) return (story and story[text]) or (phrases and phrases[string.lower(text)]) or text end
end

function Locale.radioLanguage(code)
    if type(code) ~= "string" then return end
    local normalized = string.gsub(string.lower(code), "-", "_")
    return radioLanguages[normalized] or radioLanguages[string.match(normalized, "^[a-z]+")]
end

return Locale
