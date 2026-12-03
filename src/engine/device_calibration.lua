local Calibration = {}
Calibration.__index = Calibration

local width, height, chunkSize = 480, 18, 8*1024
local fileSize = 54+width*height*3
local ioReserve, bitmapRequired = 40*1024, 160*1024+width*height*6
local transferBands, bitmapBands = { 0, 16, 32, 48 }, { 64, 80, 96 }
local transferJobs = #transferBands*(1+(fileSize+chunkSize-1)//chunkSize)
local smallJobs, smallBytes = 24, 64
local totalJobs = transferJobs+smallJobs+#bitmapBands*3
local metrics = { "sd_read", "sd_open_read_close", "bitmap_read_decode", "bitmap_release" }

local function band(root, top)
    return root .. string.format("venue_beer_band_%d.bmp", top)
end

local function openFile(path)
    local ok, file = pcall(io.open, path, "r")
    if ok then return file end
end

local function readFile(file, count)
    local ok, bytes = pcall(io.read, file, count)
    if ok and type(bytes) == "string" then return bytes end
end

local function validHeader(data)
    if not data or #data < 34 or string.sub(data, 1, 2) ~= "BM" then return false end
    local length = string.unpack("<I4", data, 3)
    local offset, dib, w, h, planes, depth, compression = string.unpack("<I4I4i4i4I2I2I4", data, 11)
    return length == fileSize and offset == 54 and dib == 40 and w == width and h == height
        and planes == 1 and depth == 24 and compression == 0
end

local function luaBytes()
    if type(collectgarbage) ~= "function" then return end
    local ok, kib = pcall(collectgarbage, "count")
    if ok and type(kib) == "number" then return math.floor(kib*1024+0.5) end
end

function Calibration.new(options)
    options = options or {}
    local data = { sd_read_bytes = 0, sd_open_read_close_bytes = 0, bitmap_read_decode_successes = 0,
        sd_read_status = "pending", sd_open_read_close_status = "pending", bitmap_read_decode_status = "pending" }
    for _, name in ipairs(metrics) do
        data[name .. "_operations"], data[name .. "_ticks"] = 0, 0
        data[name .. "_zero_ticks"], data[name .. "_max_ticks"] = 0, 0
    end
    return setmetatable({ root = options.root or "/SCRIPTS/GTD/", freeMemory = options.freeMemory or getAvailableMemory,
        phase = "sd_read", completed = 0, index = 1, offset = 0, data = data }, Calibration)
end

function Calibration:sampleHeap()
    if type(self.freeMemory) ~= "function" then return end
    local ok, free = pcall(self.freeMemory)
    if ok and type(free) == "number" and free >= 0 then
        self.data.heap_min_bytes = math.min(self.data.heap_min_bytes or free, free)
        return free
    end
end

function Calibration:sample(name, start)
    local ticks = math.max(0, getTime()-start)
    local data = self.data
    data[name .. "_operations"] = data[name .. "_operations"]+1
    data[name .. "_ticks"] = data[name .. "_ticks"]+ticks
    data[name .. "_max_ticks"] = math.max(data[name .. "_max_ticks"], ticks)
    if ticks == 0 then data[name .. "_zero_ticks"] = data[name .. "_zero_ticks"]+1 end
end

function Calibration:closeFile()
    if self.file then
        pcall(io.close, self.file)
        self.file = nil
    end
end

function Calibration:finish(phase)
    self:closeFile()
    self.data.heap_after_bytes, self.data.lua_heap_after_bytes = self:sampleHeap(), luaBytes()
    self.phase, self.completed = phase, phase == "complete" and totalJobs or self.completed
    return true
end

function Calibration:bulk(free)
    local problem
    if not free or free < ioReserve+chunkSize*2 then problem = "memory_guard"
    elseif not self.file then
        self.file = openFile(band(self.root, transferBands[self.index]))
        if not self.file then problem = "file_missing" end
    else
        local count = math.min(chunkSize, fileSize-self.offset)
        local start = getTime()
        local bytes = readFile(self.file, count)
        self:sample("sd_read", start)
        self.data.sd_read_bytes = self.data.sd_read_bytes+(bytes and #bytes or 0)
        if not bytes or #bytes ~= count then problem = "read_failed"
        elseif self.offset == 0 and not validHeader(bytes) then problem = "invalid_asset"
        else
            self.offset = self.offset+count
            if self.offset == fileSize then
                self:closeFile()
                self.index, self.offset = self.index+1, 0
            end
        end
    end
    if problem or self.index > #transferBands then
        self:closeFile()
        self.data.sd_read_status = problem or "ok"
        self.phase, self.completed, self.index = "sd_small", transferJobs, 1
    end
end

function Calibration:small(free)
    local problem
    if not free or free < ioReserve+smallBytes*2 then problem = "memory_guard"
    else
        local start = getTime()
        self.file = openFile(band(self.root, 112))
        local data = self.file and readFile(self.file, smallBytes)
        problem = not self.file and "file_missing" or (not data or #data ~= smallBytes) and "read_failed" or nil
        self:closeFile()
        self:sample("sd_open_read_close", start)
        self.data.sd_open_read_close_bytes = self.data.sd_open_read_close_bytes+(data and #data or 0)
    end
    if problem or self.index == smallJobs then
        self.data.sd_open_read_close_status = problem or "ok"
        self.phase, self.completed, self.index = "bitmap", transferJobs+smallJobs, 1
    else self.index = self.index+1 end
end

function Calibration:bitmapJob(free)
    local data = self.data
    if self.image then
        local start = getTime()
        self.image = nil
        local released = pcall(collectgarbage, "collect")
        self:sample("bitmap_release", start)
        if not released then data.bitmap_read_decode_status = "release_failed" end
        self.index, self.validated = self.index+1, nil
        if self.index > #bitmapBands then
            if data.bitmap_read_decode_status == "pending" then data.bitmap_read_decode_status = "ok" end
            return self:finish("complete")
        end
        return false
    end
    if not free or free < bitmapRequired then data.bitmap_read_decode_status = "memory_guard"
    elseif not Bitmap or type(Bitmap.open) ~= "function" or type(Bitmap.getSize) ~= "function"
        or type(io.seek) ~= "function" or type(collectgarbage) ~= "function" then
        data.bitmap_read_decode_status = "api_unavailable"
    else
        local path = band(self.root, bitmapBands[self.index])
        if not self.validated then
            self.file = openFile(path)
            if self.file then
                local header = readFile(self.file, 54)
                local ok, position = pcall(io.seek, self.file, fileSize-1)
                local tail = ok and position == 0 and readFile(self.file, 2)
                self.validated = validHeader(header) and tail and #tail == 1
                self:closeFile()
                if self.validated then return false end
                data.bitmap_read_decode_status = "invalid_asset"
            else data.bitmap_read_decode_status = "file_missing" end
        else
            local start = getTime()
            local ok, image = pcall(Bitmap.open, path)
            local measured, w, h
            if ok and image then measured, w, h = pcall(Bitmap.getSize, image) end
            self:sample("bitmap_read_decode", start)
            self:sampleHeap()
            self.image = ok and image or nil
            if measured and w == width and h == height then
                data.bitmap_read_decode_successes = data.bitmap_read_decode_successes+1
            else data.bitmap_read_decode_status = "decode_failed" end
            if self.image then return false end
        end
    end
    return self:finish("complete")
end

function Calibration:step()
    if self.phase == "complete" or self.phase == "stopped" then return true end
    local free = self:sampleHeap()
    if self.completed == 0 then
        self.data.heap_before_bytes, self.data.lua_heap_before_bytes = free, luaBytes()
        if type(getTime) ~= "function" or not io or type(io.open) ~= "function"
            or type(io.read) ~= "function" or type(io.close) ~= "function" then
            self.data.sd_read_status, self.data.sd_open_read_close_status = "api_unavailable", "api_unavailable"
            self.data.bitmap_read_decode_status = "api_unavailable"
            return self:finish("complete")
        end
    end
    self.completed = self.completed+1
    if self.phase == "sd_read" then self:bulk(free)
    elseif self.phase == "sd_small" then self:small(free)
    else return self:bitmapJob(free) end
    return false
end

function Calibration:status()
    return self.phase, self.completed, totalJobs
end

function Calibration:stop()
    if self.phase == "complete" or self.phase == "stopped" then return end
    if self.image then
        self.image = nil
        pcall(collectgarbage, "collect")
    end
    self:finish("stopped")
end

function Calibration:report()
    local data = self.data
    data.status, data.clock_tick_ms = self.phase, 10
    if data.sd_read_status == "ok" then
        -- A measured delta can undercount each operation by almost one tick.
        data.sd_read_lower_bound_bytes_per_second = data.sd_read_bytes*100//(data.sd_read_ticks+data.sd_read_operations)
        if data.sd_read_ticks > 0 then data.sd_read_bytes_per_second = data.sd_read_bytes*100//data.sd_read_ticks end
    end
    return data
end

return Calibration
