local App = require("app")
local desktop = require("platform.desktop")
local map = require("data.downtown")
local platform = desktop()
local app = App.new(platform, map)
local raw = {}

function gtd_tick(x, y, z, yaw, digital, springless, action, launch, mapButton, back, diagnostics, nav, tapX, tapY,
    device, usbButtons, menuX, menuY, dpadX, dpadY, missionsButton, backpackButton, radioButtons, arcadeLane)
    raw.x, raw.y, raw.z, raw.yaw, raw.digital = x, y, z, yaw, digital
    raw.springless = springless
    raw.action, raw.launch, raw.map, raw.back = action, launch, mapButton, back
    raw.diagnostics, raw.nav, raw.tapX, raw.tapY = diagnostics, nav, tapX, tapY
    raw.device, raw.usbButtons = device, usbButtons
    raw.menuX, raw.menuY = menuX, menuY
    raw.dpadX, raw.dpadY = dpadX, dpadY
    raw.missions, raw.backpack = missionsButton, backpackButton
    raw.arcadeLane = arcadeLane
    platform.readRadio(raw, radioButtons)
    return app:frame(raw)
end

function gtd_close()
    return app:close() and 1 or 0
end

return app
