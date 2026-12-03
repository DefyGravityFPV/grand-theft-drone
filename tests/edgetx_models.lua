local Models = assert(loadfile(assert(arg[1])))()

local function fixture(entries, data, attributes, sizes)
    local counters = { calls = 0, opens = 0, reads = 0, seeks = 0, closed = 0 }
    local files = {
        open = function(path, mode)
            assert(mode == "r" and string.match(path, "^/MODELS/[%w]+%.[Yy][Mm][Ll]$"))
            counters.opens = counters.opens+1
            local contents = data[path]
            if contents then return { bytes = contents, offset = 0 } end
        end,
        seek = function(file, offset)
            counters.seeks = counters.seeks+1
            file.offset = offset
            return 0
        end,
        read = function(file, count)
            assert(count <= 4096)
            counters.reads = counters.reads+1
            return string.sub(file.bytes, file.offset+1, file.offset+count)
        end,
        close = function() counters.closed = counters.closed+1 end,
    }
    local function list(path)
        assert(path == "/MODELS")
        counters.calls = counters.calls+1
        local nextIndex = 0
        return function()
            nextIndex = nextIndex+1
            return entries[nextIndex]
        end
    end
    local function stat(path)
        if data[path] then return { size = sizes[path] or #data[path], attrib = attributes[path] or 32 } end
    end
    return Models.scanner(list, stat, files), counters
end

local function run(advance, counters)
    for _ = 1, 100 do
        local prior = counters.reads
        local name, busy = advance()
        assert(counters.reads <= prior+1 and counters.opens == counters.closed)
        if not busy then return name end
    end
    error("RF model scan did not complete")
end

local function legacy(name, modules)
    return 'semver: 2.12.0\r\nheader: \r\n   name: "' .. name .. '"\r\ntimers: \r\n   0:\r\n'
        .. '      start: 0\r\n' .. (modules or '') .. 'usbJoystickIfMode: JOYSTICK\r\n'
end

local modelFile = "/MODELS/MODEL6.YML"
local longBody = string.rep("   - destCh: 0\n     srcRaw: Rud\n", 180)
local advance, counters = fixture({ "labels.yml", "model80.yml", "model1.yml", "model2.yml", "model3.yml",
    "model4.yml", "model5.yml", "MODEL6.YML", "model7.yml" }, {
    ["/MODELS/model80.yml"] = legacy("Directory"),
    ["/MODELS/model1.yml"] = legacy("Internal CRSF", "moduleData: \r\n   0:\r\n      type: TYPE_CROSSFIRE\r\n"),
    ["/MODELS/model2.yml"] = legacy("External MULTI", "moduleData: \r\n   1:\r\n      type: TYPE_MULTIMODULE\r\n"),
    ["/MODELS/model3.yml"] = legacy("Incomplete", "moduleData: \r\n   0:\r\n      channelsCount: 8\r\n"),
    ["/MODELS/model4.yml"] = legacy("File read ends early"),
    ["/MODELS/model5.yml"] = legacy("Unsupported RF", "moduleData: {other: TYPE_FUTURE}\r\n"),
    [modelFile] = "semver: 3.0.0\nheader:\n  name: USB Joystick\nmixData:\n" .. longBody .. "usbJoystickIfMode: JOYSTICK",
    ["/MODELS/model7.yml"] = legacy("Later Safe Model"),
}, { ["/MODELS/model80.yml"] = 16 }, { ["/MODELS/model4.yml"] = 4096 })
assert(counters.calls == 0 and counters.opens == 0, "The file scan must be lazy")
assert(run(advance, counters) == "USB Joystick" and counters.seeks > 0)
local reads = counters.reads
assert(advance() == "USB Joystick" and counters.reads == reads, "A completed scan should keep its suggestion")

advance, counters = fixture({ "model1.yml", "model2.yml", "model3.yml" }, {
    ["/MODELS/model1.yml"] = legacy("Truncated structure", "moduleData: \r\n"),
    ["/MODELS/model2.yml"] = 'semver: 2.12.0\nheader:\n   name: "Only header"\n',
    ["/MODELS/model3.yml"] = legacy("Sim Trainer", "moduleData: \r\n   0:\r\n      type: TYPE_NONE\r\n"
        .. "   1:\r\n      type: TYPE_NONE\r\n"),
}, {}, {})
assert(run(advance, counters) == "Sim Trainer")
advance, counters = fixture({ "model1.yml" }, {
    ["/MODELS/model1.yml"] = 'semver: 2.12.0\nheader:\n   name: "Partial"\nmoduleDat',
}, {}, {})
assert(run(advance, counters) == nil)
local unavailable, busy = Models.scanner(nil, nil, nil)()
assert(unavailable == nil and not busy)
print("PASS RF model scan yields, skips unsafe or incomplete files, and keeps the first valid model name")
