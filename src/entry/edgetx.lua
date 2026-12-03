local App = require("app")
local Native = require("platform.edgetx")
local Support = require("engine.edgetx_support")
local map = require("data.downtown")
local nativeArt = require("data.native_art")
local version = require("config").version
local app, platform, support

local function init(package)
    support = Support.new(version, package)
    platform = Native.new(true, nativeArt)
    app = App.new(platform, map)
end

local function run(event, touchState)
    if not platform.supported then
        support:running(app, platform)
        lcd.clear()
        lcd.drawText(3, 12, "GTD requires a supported color LCD.", 0)
        return EVT_VIRTUAL_EXIT and event == EVT_VIRTUAL_EXIT and 1 or 0
    end
    local previousRender = app.lastRender
    local result, heapOnly = app:frame(platform.input(event, touchState, app:state()))
    local idleWork = app.nativeIdle and (app.lastRender ~= previousRender or app.resumeNativePaint)
    if not heapOnly and not app:openingAudioActive() and (not idleWork or result == 1) then
        support:running(app, platform, result == 1)
    end
    return result
end

local function supportFault(stage, reason, detail)
    assert(support)
    local screen = app and app.screen
    local artwork = platform and platform.artIssue()
    local world = platform and platform.worldArtStats and platform.worldArtStats()
    local stats = app and app.stats
    app, platform = nil, nil
    collectgarbage("collect")
    support:sampleWorld(world, stats)
    support:fault(stage, reason, detail, screen, artwork)
end

return { init = init, run = run, supportFault = supportFault, version = version }
