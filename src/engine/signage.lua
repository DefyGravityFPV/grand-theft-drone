local panels = require("data.ad_panels")
local Signage = {}
local rgb = { 0xff86b8, 0x9ff4c9, 0x8ed7ff }
local lineHeight = { adTall = 44, adDisplay = 34, heading = 23, adBold = 17,
    normal = 16, small = 14, tiny = 11, adTiny = 8 }
local fontOrder = { "adTall", "adDisplay", "heading", "adBold", "normal", "small", "tiny", "adTiny" }
local fontRank = {}
for rank, size in ipairs(fontOrder) do fontRank[size] = rank end
local roleSize = { heading = fontRank.adTall, normal = fontRank.heading, tiny = fontRank.normal }
local compactWidth, compactHeight = 144, 58
local edgeWidths, edgeSlot = {}, 0
local utf8Character = "[%z\1-\127\194-\244][\128-\191]*"

local mounts = {
    roof = { width = 192, height = 100, raise = 17, posts = 2, roof = true },
    roofCompact = { width = 144, height = 58, raise = 17, posts = 2, roof = true, compact = true },
    roofPlaque = { width = 144, height = 58, raise = 1, posts = 0, roof = true, compact = true },
    poster = { width = 184, height = 94, raise = 13, posts = 1 },
    banner = { width = 184, height = 94, raise = 1, posts = 0 },
    workshop = { width = 144, height = 58, raise = 4, posts = 0, compact = true },
}

local function anchor(camera, ad)
    if ad.support then return camera:point(ad.x, ad.y, ad.support.h) end
    return camera:point(ad.x, ad.y)
end

function Signage.collect(placements, buildings)
    local ads = {}
    for _, ad in ipairs(placements or {}) do
        local x, y = ad[2], ad[3]
        local mount = mounts[ad[4]]
        local roof, postInset
        if mount.roof then
            for _, building in ipairs(buildings) do
                if not building.hidden and not building.feature and x > building.x and x < building.x+building.w
                    and y > building.y and y < building.y+building.d then
                    roof = building
                    postInset = math.min(x-building.x, building.x+building.w-x)-6
                    break
                end
            end
        end
        if not mount.roof or roof and postInset > 0 then
            ads[#ads+1] = { kind = "advertisement", x = x, y = y, id = ad[1], badge = "adbadge_" .. ad[1],
                mount = mount, support = roof, postInset = postInset, rgb = ad[1] == "kingmax", panel = panels[ad[1]] }
        end
    end
    return ads
end

local function mix(a, b, amount)
    local remain = 10-amount
    local r = ((a >> 16)*remain+(b >> 16)*amount)//10
    local g = ((a >> 8 & 255)*remain+(b >> 8 & 255)*amount)//10
    local b2 = ((a & 255)*remain+(b & 255)*amount)//10
    return r << 16 | g << 8 | b2
end

local function palette(panel)
    local style, face, trim, ink = panel.design or "tech", panel.base, panel.trim, panel.ink
    local accent = panel.accent or ink
    local colors = {
        style = style, face = face, accent = accent, brand = ink, product = accent, caption = ink,
        header = mix(face, trim, 6), footer = mix(face, 0x151a23, 5), detail = mix(face, trim, 4),
    }
    if style == "rgb" then
        colors.face, colors.header, colors.footer, colors.detail = 0x242338, 0x2c2b48, 0x171c30, 0x433b62
    elseif style == "retail" then
        colors.header, colors.brand, colors.product = accent, 0xfff4e3, ink
        colors.footer, colors.detail = mix(face, trim, 7), mix(face, 0xffffff, 6)
    elseif style == "paper" then
        colors.header, colors.footer = mix(face, 0xffffff, 3), mix(face, trim, 7)
        colors.product, colors.detail = mix(ink, accent, 4), mix(face, accent, 3)
    elseif style == "heat" then
        colors.header, colors.footer = mix(face, trim, 8), accent
        colors.detail, colors.caption = mix(colors.header, accent, 3), 0x30232e
    elseif style == "cinema" then
        colors.face, colors.header, colors.footer = 0x241d28, 0x403041, 0x151723
        colors.detail = mix(colors.header, accent, 3)
    elseif style == "neon" then
        colors.face, colors.footer = mix(face, 0x171824, 3), mix(face, 0x101426, 6)
        colors.detail = mix(colors.header, trim, 4)
    end
    return colors
end

local function splitRows(rows, index, fallback)
    local before, after = rows[index-1], rows[index]
    if not after then return fallback end
    return (before.y+before.height+after.y)/2
end

function Signage.localized(p, source, available)
    local translated = p.tr and p.tr(source) or source
    if source == translated then return source end
    if p.canRenderText and not p.canRenderText(translated) then return source, true end
    if available and p.measure(translated, "adTiny") > available then return source end
    return translated
end

local function fitGroups(p, groups, available, room, heights, headlineFirst)
    for _, group in ipairs(groups) do
        group.options = {}
        for rank = group.preferred, #fontOrder do
            local widths, size = {}, fontOrder[rank]
            for index, row in ipairs(group) do
                local width = p.measure(row.text, size)
                if width > available then break end
                widths[index] = width
            end
            if #widths == #group then group.options[rank] = widths end
        end
    end

    local ranks, best, last = {}, nil, #groups
    local function better()
        if not best then return true end
        if headlineFirst and ranks[1] ~= best[1] then return ranks[1] < best[1] end
        -- Preserve the smallest copy before spending space on the headline.
        if ranks[last] ~= best[last] then return ranks[last] < best[last] end
        for i = 1, last-1 do
            if ranks[i] ~= best[i] then return ranks[i] < best[i] end
        end
        return false
    end
    local function search(index, ceiling, remaining, strict)
        local group = groups[index]
        if not group then
            if better() then best = { table.unpack(ranks) } end
            return
        end
        for rank = group.preferred, #fontOrder do
            local size = fontOrder[rank]
            local height = heights[size] or lineHeight[size]
            if group.options[rank] and height*#group <= remaining
                and (height < ceiling or (not strict or group.allowTie) and height == ceiling) then
                ranks[index] = rank
                search(index+1, height, remaining-height*#group, strict)
            end
        end
    end
    search(1, math.huge, room, true)
    if not best then search(1, math.huge, room, false) end
    for index, group in ipairs(groups) do
        local rank = best and best[index] or #fontOrder
        local widths, size = group.options[rank], fontOrder[rank]
        for i, row in ipairs(group) do
            row.size, row.height = size, heights[size] or lineHeight[size]
            row.width = widths and widths[i] or p.measure(row.text, size)
        end
    end
end

local function coloredRuns(p, row, inks)
    local ends = {}
    for first, word in string.gmatch(row.text, "()(%S+)") do
        -- The Hindi atlas stores shaped words. Keep each word together when coloring it.
        if string.find(word, "\224[\164-\165]") then
            ends[#ends+1] = first+#word-1
        else
            for after in string.gmatch(word, utf8Character .. "()") do ends[#ends+1] = first+after-2 end
        end
    end
    local runs, start, offset = {}, 1, 0
    for index, ink in ipairs(inks) do
        local finish = index == #inks and #row.text or ends[math.floor(#ends*index/#inks+0.5)]
        if finish and finish >= start then
            local text = string.sub(row.text, start, finish)
            runs[#runs+1] = { text = text, width = p.measure(text, row.size), offset = offset, ink = ink }
            start = finish+1
            if start <= #row.text then offset = p.measure(string.sub(row.text, 1, finish), row.size) end
        end
    end
    return runs
end

local function layout(p, ad, width, height, compact)
    local panel = ad.panel
    local inset = (compact and not ad.rgb and 2 or 4)*(p.adScale or 1)
    local rows, groups, available = { language = p.language, inset = inset }, {}, width-inset*2
    local margin = compact and 2 or 6
    local heights = p.adTextHeight or lineHeight
    local group
    for index, source in ipairs(panel.lines) do
        local line = source
        if not ad.rgb or index ~= 2 then
            local needsFont
            line, needsFont = Signage.localized(p, source, available)
            rows.needsFont = rows.needsFont or needsFont
        end
        local row = { text = line }
        rows[index] = row
        if ad.rgb then
            if index == 2 then groups[1] = { row, preferred = compact and fontRank.heading or fontRank.adTall }
            elseif index == 1 then groups[2] = { row, preferred = compact and fontRank.tiny or fontRank.normal }
            else
                group = groups[3] or { preferred = compact and fontRank.tiny or fontRank.normal, allowTie = true }
                group[#group+1], groups[3] = row, group
            end
        else
            if not group or panel.fonts[index] ~= panel.fonts[index-1] then
                group = { preferred = roleSize[panel.fonts[index]] }
                groups[#groups+1] = group
            end
            group[#group+1] = row
        end
    end
    fitGroups(p, groups, available, height-2*margin-(compact and 1 or 2)*(#rows-1), heights, ad.rgb)
    local total = 0
    for _, row in ipairs(rows) do total = total+row.height end
    local gap = math.max(0, math.min(compact and 3 or 8, (height-2*margin-total)/math.max(1, #rows-1)))
    local y = (height-total-gap*(#rows-1))/2
    local colors = palette(panel)
    for index, row in ipairs(rows) do
        row.y = y
        row.ink = index == 1 and colors.brand or index == 2 and colors.product or colors.caption
        local inks = panel.letterColors or (ad.rgb and index == 2 and rgb)
        if inks then row.runs = coloredRuns(p, row, inks) end
        y = y+row.height+gap
    end
    rows.colors = colors
    rows.header = splitRows(rows, 2, height/2)
    rows.footer = splitRows(rows, 3, height-(compact and 4 or 7))
    if #rows == 2 and panel.fonts[2] == "tiny" then rows.footer = rows.header end
    return rows
end

local function clipWidths(p, text, size, width)
    for _, row in ipairs(edgeWidths) do
        if row.platform == p and row.text == text and row.size == size then return row end
    end
    edgeSlot = edgeSlot%8+1
    local row = { platform = p, text = text, size = size, [0] = 0, count = #text }
    if string.find(text, "[\128-\255]") then
        local ends = { [0] = 0 }
        for after in string.gmatch(text, utf8Character .. "()") do
            ends[#ends+1] = after-1
        end
        row.ends, row.count = ends, #ends
    end
    row[row.count] = width
    edgeWidths[edgeSlot] = row
    return row
end

local function prefixEnd(row, count)
    return row.ends and row.ends[count] or count
end

local function prefixWidth(row, count)
    if not row[count] then row[count] = row.platform.measure(string.sub(row.text, 1, prefixEnd(row, count)), row.size) end
    return row[count]
end

function Signage.clippedText(p, left, right, y, text, size, ink, textWidth, textHeight)
    local height = textHeight or lineHeight[size]
    local limit = math.min(480, right)
    if left >= limit or left+textWidth <= 0 or y < 0 or y+height > 320 then return end
    -- Once the row is vertically visible, let the desktop canvas clip horizontal glyph edges.
    if not p.native and left+textWidth <= right then
        p.text(left, y, text, ink, size)
        return
    end
    if left >= 0 and left+textWidth <= limit then
        p.text(left, y, text, ink, size)
        return
    end
    -- Keep each visible letter at its board-relative position. Only measure new cut points.
    local row = clipWidths(p, text, size, textWidth)
    local first, last = 0, row.count
    if left < 0 then
        local hi = last
        while first < hi do
            local middle = math.floor((first+hi)/2)
            if left+prefixWidth(row, middle) < 0 then first = middle+1 else hi = middle end
        end
    end
    if left+textWidth > limit then
        local lo = first
        while lo < last do
            local middle = math.ceil((lo+last)/2)
            if left+prefixWidth(row, middle) <= limit then lo = middle else last = middle-1 end
        end
    end
    if first < last then
        p.text(left+prefixWidth(row, first), y, string.sub(text, prefixEnd(row, first)+1, prefixEnd(row, last)), ink, size)
    end
end

local function badgeOffset(rows, width, height, size)
    local x = width-size-7
    for _, y in ipairs({ 6, height-size-7 }) do
        local fits = true
        for _, row in ipairs(rows) do
            if row.y < y+size and row.y+row.height > y and (width+row.width)/2+4 > x then
                fits = false
                break
            end
        end
        if fits then return x, y end
    end
end

local function paintBackground(p, left, top, width, height, rows, elapsed)
    local colors = rows.colors
    local style, accent = colors.style, colors.accent
    local right, bottom = left+width, top+height
    local head, foot = top+rows.header, top+rows.footer
    p.fill(left, top, width, height, colors.face)
    if style == "solid" then return end
    p.fill(left, top, width, rows.header, colors.header)
    p.fill(left, foot, width, bottom-foot, colors.footer)
    if style == "rgb" then
        local phase = math.floor(elapsed*3)
        for i, color in ipairs(rgb) do
            local x = left+(i-1)*width/3
            p.fill(x, top-2, width/3+1, 2, color)
            p.fill(x, bottom-2, width/3+1, 2, rgb[(i-1+phase)%3+1])
        end
    elseif style == "heat" then
        p.fill(left, top, width, 3, colors.detail)
        p.fill(left, head-2, width, 2, colors.detail)
        p.tri(right-23, foot, right, foot, right, head, colors.detail)
    elseif style == "race" then
        p.tri(right-31, top, right, top, right, foot, colors.detail)
        p.fill(left, top, width, 2, accent)
        p.fill(left, bottom-3, width*0.3, 3, accent)
    elseif style == "retail" then
        p.fill(left, top, width, 2, colors.detail)
        p.fill(left, head, width, 2, colors.detail)
        p.fill(left, bottom-2, width, 2, accent)
    elseif style == "paper" then
        p.fill(left+3, top+2, width-6, 1, colors.detail)
        p.fill(left+5, top+5, 3, 3, accent)
        p.fill(right-8, top+5, 3, 3, accent)
    elseif style == "cinema" then
        p.fill(left+3, top+2, width-6, 2, accent)
        p.fill(left+8, foot, width-16, 1, colors.detail)
        p.fill(left+3, bottom-3, width-6, 2, accent)
    elseif style == "neon" then
        p.fill(left, top, width*0.27, 2, accent)
        p.fill(left, top+2, 2, height*0.45, accent)
        p.tri(right-18, bottom, right, bottom, right, foot, colors.detail)
    else
        p.fill(left, top, width, 2, colors.detail)
        p.fill(right-28, head-2, 28, 2, accent)
        p.fill(left, bottom-2, 28, 2, accent)
    end
end

local function paintPanel(p, ad, left, top, width, height, compact, elapsed)
    if not ad.panel then return end
    local key = compact and "compactRows" or "rows"
    if not ad[key] or ad[key].language ~= p.language or ad[key].retryAt and elapsed >= ad[key].retryAt then
        local rows = layout(p, ad, width, height, compact)
        if rows.needsFont then rows.retryAt = elapsed+3 end
        ad[key] = rows
        if not compact then
            local scale = p.adScale or 1
            for _, pixels in ipairs({ 24, 16 }) do
                local x, y = badgeOffset(rows, width, height, pixels*scale)
                if x then
                    rows.badgeX, rows.badgeY, rows.badgeSize = x, y, pixels*scale
                    break
                end
            end
        end
    end
    local rows = ad[key]
    paintBackground(p, left, top, width, height, rows, elapsed)
    if rows.badgeX and p.bitmapProfile ~= "firmware_safe" then
        local x, y = left+rows.badgeX, top+rows.badgeY
        local size = rows.badgeSize
        if x >= 0 and x+size <= 480 and y >= 0 and y+size <= 320 then
            p.bitmap(ad.badge, x, y, size*100/24)
        end
    end
    for _, row in ipairs(rows) do
        local x = left+math.max(rows.inset, (width-row.width)/2)
        if row.runs then
            for _, run in ipairs(row.runs) do
                Signage.clippedText(p, x+run.offset, left+width-rows.inset, top+row.y, run.text, row.size, run.ink,
                    run.width, row.height)
            end
        else
            Signage.clippedText(p, x, left+width-rows.inset, top+row.y, row.text, row.size, row.ink, row.width, row.height)
        end
    end
end

local function visibleSize(left, top, width, height)
    return math.min(480, left+width)-math.max(0, left), math.min(320, top+height)-math.max(0, top)
end

local function centeredText(p, left, width, y, title, size, ink)
    local textWidth = p.measure(title, size)
    if textWidth > width-6 and size ~= "tiny" then size, textWidth = "tiny", p.measure(title, "tiny") end
    if textWidth > width-6 then size, textWidth = "adTiny", p.measure(title, "adTiny") end
    local x = left+math.max(3, (width-textWidth)/2)
    Signage.clippedText(p, x, left+width-3, y, title, size, ink, textWidth, (p.adTextHeight or lineHeight)[size])
end

function Signage.wordmark(p, asset, title, left, top, width, height, zoom, ink, subtitle)
    local shownWidth, shownHeight = visibleSize(left, top, width, height)
    if shownWidth <= 0 or shownHeight <= 0 then return end
    -- Scaled bitmap lettering loses strokes on the LCD. Keep the live lettering at native font sizes.
    local blit = zoom == 100 and (p.adScale or 1) == 1 and shownWidth >= width*0.55 and shownHeight >= height*0.5
    if not p.native and blit and p.bitmap(asset, left, top, zoom) then return end
    p.fill(left, top, width, height, 0x273246)
    p.fill(left, top, width, 1, ink)
    if subtitle then
        local split = height/2
        centeredText(p, left, width, top+3, title, split >= 16 and "normal" or "tiny", ink)
        centeredText(p, left, width, top+split, subtitle, "tiny", ink)
    else
        local size = height >= 19 and "normal" or "tiny"
        centeredText(p, left, width, top+math.max(1, (height-lineHeight[size])/2), title, size, ink)
    end
    if p.native and blit then p.bitmap(asset, left, top, zoom) end
end

function Signage.bounds(p, camera, ad, compact)
    local mount = ad.mount
    -- Keep every letter pixel intact on the physical LCD and at each camera zoom.
    local scale = p.adScale or 1
    local width = (compact and compactWidth or mount.width)*scale
    local height = (compact and compactHeight or mount.height)*scale
    local center, bottom
    if ad.support then
        center, bottom = anchor(camera, ad)
        bottom = bottom-mount.raise*camera.scale/100
    else
        center, bottom = camera:raisedPoint(ad.x, ad.y, mount.raise)
    end
    return center-width/2, bottom-height, width, height
end

function Signage.draw(p, camera, ad, elapsed, compact)
    local mount = ad.mount
    local x, y = anchor(camera, ad)
    local left, top, width, height = Signage.bounds(p, camera, ad, compact)
    local center, bottom = left+width/2, top+height
    local visibleWidth, visibleHeight = visibleSize(left, top, width, height)
    if visibleWidth <= 0 or visibleHeight <= 0 then return end
    if mount.posts > 0 then
        local halfSpacing = width*0.23
        if ad.postInset then
            local roofScale = camera.scale/100*(1+ad.support.h*0.0018)
            halfSpacing = math.min(halfSpacing, ad.postInset*roofScale)
        end
        for i = 1, mount.posts do
            local offset = (i*2-mount.posts-1)*halfSpacing
            p.shade(x+offset-5, y-1, 13, 5, 0x27323b, 42)
            p.fill(x+offset-4, y-2, 8, 4, 0x7c7976)
            p.line(center+offset-2, bottom-2, x+offset-2, y-1, 0x454754)
            p.line(center+offset, bottom-2, x+offset, y-1, 0x454754)
            p.line(center+offset-1, bottom, x+offset-1, y-1, 0x8b8990)
        end
    end
    p.fill(left+1, top+3, width+6, height+2, 0x232c39)
    p.fill(left-2, top-2, width+5, height+4, 0x5d6872)
    paintPanel(p, ad, left, top, width, height, compact, elapsed)
end

return Signage
