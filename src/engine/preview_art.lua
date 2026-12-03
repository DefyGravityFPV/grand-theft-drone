local Preview = {}
local signature = "GTR1"
local header = 9
local maxColors, maxRects = 32, 1000
local byte = string.byte

-- Older firmware can fail inside the native bitmap decoder. These small
-- validated files use ordinary LCD fills and never allocate a native bitmap.
function Preview.read(root, name, rectangleLimit)
    rectangleLimit = rectangleLimit or maxRects
    local handle = io.open(root .. "preview_" .. name .. ".gtr", "r")
    if not handle then return nil, "file_missing" end
    local fileLimit = header+maxColors*3+rectangleLimit*5
    local read, data = pcall(io.read, handle, fileLimit+1)
    io.close(handle)
    if not read or type(data) ~= "string" or #data < header or string.sub(data, 1, 4) ~= signature then
        return nil, "decode_failed"
    end
    local width, height, colors, low, high = byte(data, 5, header)
    local count = low+high*256
    local start = header+colors*3+1
    if width < 1 or width > 240 or height < 1 or height > 160 or colors < 1 or colors > maxColors
        or count < 1 or count > rectangleLimit or #data ~= start-1+count*5 then
        return nil, "decode_failed"
    end
    for cursor = start, #data, 5 do
        local x, y, w, h, index = byte(data, cursor, cursor+4)
        if w < 1 or h < 1 or x+w > width or y+h > height or index < 1 or index > colors then
            return nil, "decode_failed"
        end
    end
    local palette = {}
    for i = 1, colors do
        local offset = header+1+(i-1)*3
        local r, g, b = byte(data, offset, offset+2)
        palette[i] = lcd.RGB((r << 16) | (g << 8) | b)
    end
    return { data = data, start = start, width = width, height = height, palette = palette, count = count }
end

function Preview.draw(art, left, top, width, height, xLimit, yLimit, rightLimit, bottomLimit, first, limit)
    local data, palette, draw, floor = art.data, art.palette, lcd.drawFilledRectangle, math.floor
    local scaleX, scaleY = width/art.width, height/art.height
    first = first or art.start
    local last = limit and math.min(#data, first+(limit-1)*5) or #data
    local rectangles = 0
    for cursor = first, last, 5 do
        local x, y, w, h, index = byte(data, cursor, cursor+4)
        local a, b = left+floor(x*scaleX+0.5), top+floor(y*scaleY+0.5)
        local u, v = left+floor((x+w)*scaleX+0.5), top+floor((y+h)*scaleY+0.5)
        if a < xLimit then a = xLimit end
        if b < yLimit then b = yLimit end
        if u > rightLimit then u = rightLimit end
        if v > bottomLimit then v = bottomLimit end
        if u > a and v > b then draw(a, b, u-a, v-b, palette[index]); rectangles = rectangles+1 end
    end
    return rectangles, last < #data-4 and last+5 or nil
end

return Preview
