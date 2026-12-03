local Camera = require("engine.camera")
local cfg = require("config")
local HUD = require("ui.hud")
local art = require("data.venue_art")
local Venue = {}

function Venue.art(card)
    if art[card.asset] then return card.asset, card.asset .. "_sd" end
end

function Venue.camera(g, card)
    local x, y = g.player.x, g.player.y
    if card.view then x, y = table.unpack(card.view)
    elseif card.point then x, y = table.unpack(g.map[card.point])
    elseif card.area then
        local area = g.map[card.area]
        local left, top, width, height = table.unpack(area.bounds or area)
        x, y = left+width/2, top+height/2
    end
    local camera = Camera.new(x, y)
    camera.scale, camera.zoom = 85, 0.85
    return camera
end

function Venue.draw(p, card, controls)
    local title, copy, accent = p.tr(card[2]), p.tr(card[3]), card[4]
    local titleSize = not card.compactCaption and p.measure(title, "heading") <= 430 and "heading" or "normal"
    local titleHeight = titleSize == "heading" and 26 or 18
    local titleLines = HUD.lineCount(p, title, 430, titleSize)
    local lines = HUD.lineCount(p, copy, 430, "small")
    local promptY = card.compactCaption and 306 or 293
    local padding = card.compactCaption and 6 or 9
    local top = promptY-titleLines*titleHeight-lines*14-padding-(card.compactCaption and 2 or 13)
    p.shade(0, top, 480, 320-top, 0x171824, 94)
    p.fill(0, top, 480, 2, accent)
    HUD.wrap(p, 23, top+padding, title, 430, titleHeight, 0xffe8d7, titleSize, titleLines)
    HUD.wrap(p, 24, top+padding+titleLines*titleHeight, copy, 430, 14, cfg.colors.paper, "small", lines)
    local prompt = HUD.actionPrompt(controls.action, p.tr("Continue"))
    p.text(456-p.measure(prompt, "small"), promptY, prompt, accent, "small")
end

return Venue
