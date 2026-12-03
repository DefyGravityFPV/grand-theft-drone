local Config = require("config")
local Native = require("platform.edgetx")
local p, frame, initial, nextSample, elapsed, peak, fps
local labels = {}
local report = "Press wheel to test storage and feedback."
local bindings = { mapping = 1, launchMapping = 2, mapMapping = 3 }
local load = 1

local function init()
    p = Native.new()
    p.labels(labels, bindings)
    frame, initial, peak, fps = 0, p.now(), 0, 0
    nextSample = initial + 1
end

local function run(event, touchState)
    local start = p.now()
    local raw = p.input(event, touchState, bindings)
    if raw.back then return 1 end
    if not p.supported then
        lcd.clear()
        lcd.drawText(3, 12, "GTD requires a supported color LCD.", 0)
        return 0
    end
    if raw.nav then load = (load-1+raw.nav)%4+1 end
    if raw.action or raw.tapX then
        local probe = "Grand Theft Drone I/O test\n"
        local ok, stored = pcall(function()
            return p.write("diagnostic.txt", probe) and p.read("diagnostic.txt") == probe
        end)
        report = ok and stored and "SD write + read passed." or "SD I/O failed."
        if p.audioAvailable("publish") then p.play("publish") end
        p.haptic("publish")
    end
    p.beginFrame()
    p.fill(0, 0, 480, 320, 0x151f30)
    p.fill(0, 0, 480, 7, 0xff6a32)
    p.text(16, 25, "GTD LAUNCH CHECK", 0xfff1d6, "heading")
    p.text(17, 58, "GTD " .. Config.version .. "  /  " .. p.version() .. "  /  RF " .. string.upper(p.safe()),
        0x74e3c5, "small")
    p.text(17, 80, p.resolution .. "  /  " .. _VERSION, 0xfff1d6, "small")
    p.text(17, 107, string.format("X %+d   Y %+d   ALT %+d   YAW %+d",
        (raw.x*100)//1, (raw.y*100)//1, (raw.z*100)//1, (raw.yaw*100)//1), 0xfff1d6, "normal")
    p.text(17, 133, string.format("%d/4 axes   %s act   %s launch   %s map",
        p.sourceCount, labels.action, labels.launch, labels.map or "none"), 0xb8bec1, "small")
    p.text(17, 151, string.format("Action %s   Launch %s   Map %s", tostring(raw.action),
        tostring(raw.launch or raw.switchLaunch), tostring(raw.map)), 0xb8bec1, "small")
    local bitmap = p.bitmap("p_spider0", 396, 46, 100)
    local picture = bitmap and "Portrait OK" or "Portrait unavailable"
    p.text(17, 178, picture .. "   Lua " .. p.heap() ..
        " KB   " .. p.freeHeap() .. "   VM " .. p.usage(), 0xfff1d6, "small")
    for i = 1, load*21 do
        local x = 20+(i-1)*5
        p.tri(x, 227, x+5, 203, x+10, 227, i%2 == 1 and 0xff6a32 or 0x74e3c5)
    end
    frame = frame+1
    if start >= nextSample then
        fps = frame/math.max(0.01, start-initial)
        initial, frame, nextSample = start, 0, start+1
    end
    elapsed = (p.now()-start)*1000
    peak = math.max(peak, elapsed)
    p.text(17, 239, string.format("%.1f Hz   %.0f ms   Peak %.0f ms   Load %d",
        fps, elapsed, peak, load), 0x74e3c5, "normal")
    p.text(17, 266, report, 0xffc366, "small")
    p.text(17, 291, "WHEEL  Load / test          RTN  Exit", 0xb8bec1, "small")
    p.endFrame()
    return 0
end

return { init = init, run = run }
