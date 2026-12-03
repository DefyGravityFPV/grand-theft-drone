local PortraitPixels = {}
local headerBytes = 6
local dialogueWidth, dialogueHeight = 64, 66
local maxWidth, maxHeight = 156, 162
local dialogueFills, staticFills, maxRows = 112, 192, 4
local byte, floor, min, max = string.byte, math.floor, math.min, math.max

local function seek(handle, offset)
    local ok, result = pcall(io.seek, handle, offset)
    return ok and result == 0
end

local function read(handle, count)
    local ok, data = pcall(io.read, handle, count)
    if ok and type(data) == "string" and #data == count then return data end
end

function PortraitPixels.close(stream)
    if stream and stream.handle then
        pcall(io.close, stream.handle)
        stream.handle, stream.slab = nil, nil
    end
end

function PortraitPixels.open(root, name, width, height)
    width, height = width or dialogueWidth, height or dialogueHeight
    if type(width) ~= "number" or width < 1 or width > maxWidth or width ~= floor(width)
        or type(height) ~= "number" or height < 1 or height > maxHeight or height ~= floor(height) then
        return nil, "decode_failed"
    end
    local ok, handle = pcall(io.open, root .. "preview_" .. name .. "_pixels.gtr", "r")
    if not ok or not handle then return nil, "file_missing" end

    local header = read(handle, headerBytes)
    local valid = header and string.sub(header, 1, 4) == "GTP1"
        and byte(header, 5) == width and byte(header, 6) == height
    if valid and type(io.seek) == "function" then
        -- Reading across EOF checks the exact size before the frame starts painting.
        local lastByte = headerBytes+width*height*2-1
        valid = seek(handle, lastByte)
        if valid then
            local readTail, tail = pcall(io.read, handle, 2)
            valid = readTail and type(tail) == "string" and #tail == 1 and seek(handle, headerBytes)
        end
    end
    if not valid then
        pcall(io.close, handle)
        return nil, "decode_failed"
    end
    return { handle = handle, x = 0, y = 0, width = width, height = height }
end

-- Keep the previous pixels in the LCD framebuffer while advancing at most
-- four source rows with one bounded SD read. Static art can request up to 192 fills.
function PortraitPixels.paint(stream, left, top, width, height, xLimit, yLimit, rightLimit, bottomLimit, drawLimit)
    if not stream or not stream.handle then return nil, false end
    local sourceWidth, sourceHeight = stream.width, stream.height
    local maxFills = (sourceWidth > dialogueWidth or sourceHeight > dialogueHeight) and staticFills or dialogueFills
    local stop = max(1, min(floor(drawLimit or dialogueFills), maxFills))
    local halfWidth, halfHeight = sourceWidth//2, sourceHeight//2
    local rowBytes = sourceWidth*2
    local draw, rgb = lcd.drawFilledRectangle, lcd.RGB
    local fills, rows, loaded = 0, 0, false
    while stream.y < sourceHeight and fills < stop and rows < maxRows do
        if not stream.slab then
            if loaded then break end
            local slabRows = min(maxRows, sourceHeight-stream.y)
            stream.slab = read(stream.handle, rowBytes*slabRows)
            if not stream.slab then
                PortraitPixels.close(stream)
                return nil, false
            end
            stream.slabStart, stream.slabEnd = stream.y, stream.y+slabRows
            loaded = true
        end

        -- Round the shared boundary once per edge so adjacent runs cover every target pixel.
        local y = max(yLimit, top+(stream.y*height+halfHeight)//sourceHeight)
        local bottom = min(bottomLimit, top+((stream.y+1)*height+halfHeight)//sourceHeight)
        local slab, x = stream.slab, stream.x
        local rowOffset = (stream.y-stream.slabStart)*rowBytes
        if bottom > y then
            while x < sourceWidth and fills < stop do
                local lo, hi = byte(slab, rowOffset+2*x+1, rowOffset+2*x+2)
                local last = x+1
                while last < sourceWidth do
                    local nextLo, nextHi = byte(slab, rowOffset+2*last+1, rowOffset+2*last+2)
                    if nextLo ~= lo or nextHi ~= hi then break end
                    last = last+1
                end
                local runLeft = max(xLimit, left+(x*width+halfWidth)//sourceWidth)
                local runRight = min(rightLimit, left+(last*width+halfWidth)//sourceWidth)
                if runRight > runLeft then
                    local color = lo | (hi << 8)
                    local red, green, blue = color >> 11, (color >> 5) & 63, color & 31
                    local red8 = (red << 3) | (red >> 2)
                    local green8 = (green << 2) | (green >> 4)
                    local blue8 = (blue << 3) | (blue >> 2)
                    draw(runLeft, y, runRight-runLeft, bottom-y, rgb((red8 << 16) | (green8 << 8) | blue8))
                    fills = fills+1
                end
                x = last
            end
        else
            x = sourceWidth
        end

        if x == sourceWidth then
            stream.x, stream.y = 0, stream.y+1
            if stream.y == stream.slabEnd then stream.slab = nil end
            rows = rows+1
        else
            stream.x = x
        end
    end

    local complete = stream.y == sourceHeight
    if complete then PortraitPixels.close(stream) end
    return fills, complete
end

return PortraitPixels
