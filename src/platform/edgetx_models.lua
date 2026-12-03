local Models = {}

local directory = "/MODELS"
local chunkSize = 4096
local maxModelSize = 128*1024
local maxEntries = 300
local maxBytes = 1024*1024

local modelFields = { timers = true, mixData = true, expoData = true, flightModeData = true,
    usbJoystickIfMode = true, screenData = true, rfAlarms = true }

local function modelName(value)
    if #value == 0 or #value > 96 then return end
    local first = string.sub(value, 1, 1)
    if first == '"' then
        if #value < 2 or string.sub(value, -1) ~= '"' then return end
        local chars, index = {}, 2
        while index < #value do
            local ch = string.sub(value, index, index)
            if ch == '"' then return end
            if ch == "\\" then
                index = index+1
                ch = string.sub(value, index, index)
                if ch ~= '"' and ch ~= "\\" or index == #value then return end
            end
            chars[#chars+1] = ch
            index = index+1
        end
        value = table.concat(chars)
    elseif first == "'" then
        local quoted = string.match(value, "^'(.*)'$")
        if not quoted or string.find(string.gsub(quoted, "''", ""), "'", 1, true) then return end
        value = string.gsub(quoted, "''", "'")
    elseif string.find("[{&*!>|?#@`", first, 1, true) or string.find(value, " #", 1, true) then
        return
    end
    if #value <= 60 and string.find(value, "%S") and not string.find(value, "%c") then return value end
end

local function consume(scan, line)
    line = string.gsub(line, "\r$", "")
    if string.match(line, "^ *$") or string.match(line, "^ *#") then return true end
    -- Other sections use arrays and board-specific representations. Only the
    -- header and RF blocks need their child fields interpreted by this reader.
    if string.sub(line, 1, 1) == " " and scan.section ~= "header" and scan.section ~= "moduleData" then
        return scan.version == true and scan.value == "" and not string.find(line, "%c")
    end
    local indent, key, value = string.match(line, "^( *)([%w_]+): *(.-) *$")
    if not key then return false end
    local depth = #indent
    if depth == 0 then
        if key == "semver" then
            if scan.version or not string.match(value, "^[23]%.%d+%.%d+$") then return false end
            scan.version = true
        elseif not scan.version then
            return false
        elseif key == "header" then
            if scan.header or value ~= "" then return false end
            scan.header = true
        elseif key == "moduleData" then
            if scan.modules or value ~= "" then return false end
            scan.modules = {}
        end
        scan.section = key
        scan.recognized = scan.recognized or modelFields[key]
    else
        local step = scan.indent or depth
        if (step ~= 2 and step ~= 3) or depth % step ~= 0
            or (depth > scan.depth and (depth ~= scan.depth+step or scan.value ~= "")) then return false end
        scan.indent = step
        if scan.section == "header" and depth == step and key == "name" then
            if scan.name then return false end
            scan.name = modelName(value)
            if not scan.name then return false end
        elseif scan.section == "moduleData" then
            if depth == step then
                local slot = key == "0" and 1 or key == "1" and 2
                if not slot or scan.modules[slot] ~= nil or value ~= "" then return false end
                scan.module, scan.modules[slot] = slot, false
            elseif depth == 2*step and key == "type" then
                if scan.modules[scan.module] ~= false or value ~= "TYPE_NONE" then return false end
                scan.modules[scan.module] = true
            end
        end
    end
    scan.depth, scan.value = depth, value
    return true
end

local function readChunk(files, path, offset, count)
    local ok, file = pcall(files.open, path, "r")
    if not ok or not file then return end
    local positioned, status = true, 0
    if offset > 0 then positioned, status = pcall(files.seek, file, offset) end
    local read, data
    if positioned and status == 0 then read, data = pcall(files.read, file, count) end
    local closed = pcall(files.close, file)
    if closed and read and type(data) == "string" and #data == count then return data end
end

-- The radio stores model###.yml under /MODELS. Its loader clears model memory
-- before reading YAML, so a complete model with no moduleData uses both defaults.
-- This preview never changes the active model or replaces the live RF check.
function Models.scanner(list, stat, files)
    local supported = type(list) == "function" and type(stat) == "function" and files
        and files.open and files.read and files.close and files.seek
    local iterator, scan, done, suggested
    local entries, bytes = 0, 0
    return function()
        if done or not supported then return suggested, false end
        if not iterator then
            local ok, entries = pcall(list, directory)
            if not ok or type(entries) ~= "function" then done = true; return nil, false end
            iterator = entries
        end
        if not scan then
            local ok, file = pcall(iterator)
            entries = entries+1
            if not ok or type(file) ~= "string" or entries > maxEntries or bytes >= maxBytes then
                done, iterator = true, nil
                return nil, false
            end
            if string.match(string.lower(file), "^model%d+%.yml$") then
                local path = directory .. "/" .. file
                local readable, info = pcall(stat, path)
                if readable and type(info) == "table" and type(info.attrib) == "number" and (info.attrib & 16) == 0
                    and type(info.size) == "number" and info.size > 0 and info.size <= maxModelSize
                    and info.size <= maxBytes-bytes then
                    scan = { path = path, size = info.size, offset = 0, tail = "", depth = 0 }
                end
            end
            return nil, true
        end

        local count = math.min(chunkSize, scan.size-scan.offset)
        local data = readChunk(files, scan.path, scan.offset, count)
        bytes = bytes+count
        if not data then scan = nil; return nil, true end
        scan.offset = scan.offset+count
        data = scan.tail .. data
        local start = 1
        while true do
            local newline = string.find(data, "\n", start, true)
            if not newline then break end
            if not consume(scan, string.sub(data, start, newline-1)) then scan = nil; return nil, true end
            start = newline+1
        end
        scan.tail = string.sub(data, start)
        if #scan.tail > 1024 then scan = nil; return nil, true end
        if scan.offset == scan.size then
            local complete = scan.tail == "" or consume(scan, scan.tail)
            local modules = scan.modules
            if complete and scan.recognized and scan.name and (not modules
                or (modules[1] or modules[2]) and modules[1] ~= false and modules[2] ~= false) then
                suggested, done, iterator = scan.name, true, nil
            end
            scan = nil
        end
        return suggested, not done
    end
end

return Models
