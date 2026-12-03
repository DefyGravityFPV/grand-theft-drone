local NativeText = {}
local heights = { adTiny = 8, tiny = 12, small = 14, normal = 17, adBold = 17,
    heading = 23, adDisplay = 34, adTall = 44 }
local sourceHeight = 20
local utf8Character = "[%z\1-\127\194-\244][\128-\191]*"
local sub, byte, find, gmatch = string.sub, string.byte, string.find, string.gmatch
local fontReserve, maxPackBytes = 92*1024, 96*1024
local fullRowLimit, fullMaskLimit = 12*1024, 24*1024
local retryTime = 250
-- EdgeTX MaskBitmap stores two little-endian 16-bit dimensions and 8-bit alpha.
-- Pass that format directly so the glyph path never opens a firmware bitmap.
local empty, ink = string.char(0), string.char(255)

local function readAtlas(root, language, free)
    local file = io.open(root .. string.format("gtd-font-%02d.bin", language), "r")
    if not file then return end
    local header = io.read(file, 10)
    if type(header) ~= "string" or #header ~= 10 or sub(header, 1, 4) ~= "GTF1" then
        io.close(file)
        return
    end
    local length, count = string.unpack("<I4I2", header, 5)
    if length < 1 or length > maxPackBytes or count < 1 or count > 4096 then
        io.close(file)
        return
    end
    local required = math.max(fontReserve, 80*1024+length*2+count*64)
    if free and free < required then
        io.close(file)
        return nil, required
    end
    local data = io.read(file, length)
    io.close(file)
    if type(data) ~= "string" or #data ~= length then return end
    local atlas, position = {}, 1
    for _ = 1, count do
        if position+2 > length then return end
        local keySize, glyphSize, start = string.unpack("<I1I2", data, position)
        local first = start+keySize
        position = first+glyphSize
        local width = byte(data, first)
        if keySize < 1 or not width or width < 1 or position > length+1
            or glyphSize ~= 1+sourceHeight*((width+7)//8) then return end
        atlas[sub(data, start, first-1)] = sub(data, first, position-1)
    end
    if position == length+1 and atlas["?"] and atlas[" "] then return atlas end
end

function NativeText.new(root, scale, freeMemory, mayOpen)
    local atlas
    local language, tryAfter, retryDelay, requiredMemory = 0, 0, retryTime, fontReserve
    local supported = type(lcd.drawBitmapPattern) == "function"
    local sizes, recent, rowBytes, maskBytes = {}, {}, 0, 0
    local rowLimit, maskLimit = fullRowLimit, fullMaskLimit
    local measured, measureOrder, measureSlot = {}, {}, 0
    local function setLanguage(value)
        if value == language then return end
        language, atlas, tryAfter = value, nil, 0
        retryDelay, requiredMemory = retryTime, fontReserve
        sizes, recent, rowBytes, maskBytes = {}, {}, 0, 0
        measured, measureOrder, measureSlot = {}, {}, 0
    end

    local function canDraw(value)
        if not supported or not find(value, "[\194-\244]") then return false end
        if atlas then return true end
        local now = getTime()
        if now < tryAfter or mayOpen and not mayOpen() then return false end
        local free = freeMemory and freeMemory()
        if type(free) ~= "number" then free = nil end
        tryAfter = now+retryTime
        if free and free < requiredMemory then return false end
        local required
        atlas, required = readAtlas(root, language, free)
        if atlas then
            local compact = free and free < 160*1024
            rowLimit, maskLimit = compact and 6*1024 or fullRowLimit, compact and 10*1024 or fullMaskLimit
            return true
        end
        if required then
            requiredMemory = required
        else
            tryAfter = now+retryDelay
            retryDelay = math.min(3000, retryDelay*2)
        end
        return false
    end

    local function tokens(value)
        local list, offset = {}, 1
        for start, word, after in gmatch(value, "()(%S+)()") do
            for _ = offset, start-1 do list[#list+1] = " " end
            if atlas[word] then list[#list+1] = word
            else
                for char in gmatch(word, utf8Character) do
                    list[#list+1] = atlas[char] and char or "?"
                end
            end
            offset = after
        end
        for _ = offset, #value do list[#list+1] = " " end
        return list
    end

    local function height(size)
        return math.max(8, math.floor(heights[size]*scale+0.5))
    end

    local function width(glyph, h)
        return math.max(1, math.floor(byte(glyph, 1)*h/sourceHeight+0.5))
    end

    local function scaledRows(key, h)
        local cache = sizes[h]
        if cache and cache[key] then return cache[key] end
        local glyph = atlas[key]
        local original, w = byte(glyph, 1), width(glyph, h)
        local stride = (original+7)//8
        local result, pixels, offsets, bits = {}, {}, {}, {}
        for x = 0, w-1 do
            local sx = math.min(original-1, math.floor((x+0.5)*original/w))
            offsets[x+1], bits[x+1] = sx//8+2, 128 >> (sx%8)
        end
        for y = 0, h-1 do
            local index = math.min(sourceHeight-1, math.floor((y+0.5)*sourceHeight/h))*stride
            for x = 1, w do
                pixels[x] = byte(glyph, index+offsets[x]) & bits[x] ~= 0 and ink or empty
            end
            result[y+1] = table.concat(pixels)
        end
        local bytes = (w+24)*h
        if rowBytes+bytes > rowLimit then sizes, cache, rowBytes = {}, nil, 0 end
        if bytes <= rowLimit then
            if not cache then cache = {}; sizes[h] = cache end
            cache[key], rowBytes = result, rowBytes+bytes
        end
        return result
    end

    local function measure(value, size)
        if not canDraw(value) then return end
        local h, w = height(size), 0
        local key = h .. ":" .. value
        if measured[key] then return measured[key] end
        for _, key in ipairs(tokens(value)) do w = w+width(atlas[key], h) end
        local slot = measureSlot%32+1
        if measureOrder[slot] then measured[measureOrder[slot]] = nil end
        measureOrder[slot], measured[key], measureSlot = key, w/scale, slot
        return measured[key]
    end

    local function draw(x, y, value, flags, size)
        if not canDraw(value) then return false end
        local h = height(size)
        local key = h .. ":" .. value
        local mask = recent[key]
        if not mask then
            local w, columns, data, row = 0, {}, {}, {}
            for i, glyph in ipairs(tokens(value)) do
                w = w+width(atlas[glyph], h)
                columns[i] = scaledRows(glyph, h)
            end
            if w <= 0 then return true end
            for j = 1, h do
                for i, column in ipairs(columns) do row[i] = column[j] end
                data[j] = table.concat(row)
            end
            mask = string.pack("<I2I2", w, h) .. table.concat(data)
            if #mask <= maskLimit then
                while #recent >= 12 or maskBytes+#mask > maskLimit do
                    local oldest = table.remove(recent, 1)
                    maskBytes, recent[oldest] = maskBytes-#recent[oldest], nil
                end
                recent[#recent+1], recent[key], maskBytes = key, mask, maskBytes+#mask
            end
        end
        lcd.drawBitmapPattern(mask, x, y, flags)
        return true
    end

    return { measure = measure, draw = draw, setLanguage = setLanguage, canDraw = canDraw }
end

return NativeText
