local content = require("data.campaign")
local Career = { goal = content.goal }

function Career.chapter(s)
    local bits = content.bits
    if s.expDone & (bits.domeFinal | bits.final) ~= 0 then return content.chapters[6] end
    if s.expDone & (bits.record | bits.domeSemi | bits.qualifier) ~= 0 then return content.chapters[5] end
    if s.expDone & (32 | 64 | 128) ~= 0 then return content.chapters[4] end
    if s.expDone & (bits.creator | bits.freight | bits.whoopJam) ~= 0 then return content.chapters[3] end
    return content.chapters[s.story >= 5 and 2 or 1]
end

function Career.styleCount(state)
    local count = 0
    for _, style in pairs(content.styles) do
        if state.reelMask & style ~= 0 then count = count+1 end
    end
    return count
end

function Career.contract(state, sponsor)
    if state.careerSponsors & sponsor.bit ~= 0 then return "SIGNED" end
    if state.story < 5 or (state.qualifyingClips or 0) < (sponsor.clips or 0) or state.bestRadness < (sponsor.rad or 0)
        or state.subs < (sponsor.subGoal or 0)
        or state.careerFinalRad < (sponsor.finalRad or 0)
        or (sponsor.any and state.expDone & sponsor.any == 0)
        or (sponsor.all and state.expDone & sponsor.all ~= sponsor.all)
        or (sponsor.styles and Career.styleCount(state) < sponsor.styles) then return "LOCKED" end
    return "OFFER"
end

function Career.claim(game, sponsor)
    local status = Career.contract(game.state, sponsor)
    if status == "LOCKED" then return sponsor.need end
    if status == "SIGNED" then return "Contract already signed." end
    game.state.careerSponsors = game.state.careerSponsors | sponsor.bit
    game.bus:emit("reward", { label = sponsor.name, cash = sponsor.cash, subscribers = sponsor.subs })
    game:checkpoint()
    return "Contract signed. Clean reels earn a sponsor boost."
end

function Career.publish(state, data, ending, reel)
    if ending ~= "landed" or data.radness < 50 then return end
    local style = content.styles[reel]
    if not style then return end
    state.reelMask = state.reelMask | style
    if state.careerSponsors ~= 0 then
        local sponsors = state.careerSponsors
        local promoted = data.radness >= 75
        local multiplier = 1+(promoted and 2 or 1)*((sponsors & 16 ~= 0) and 3 or 1)
        data.views = data.views*multiplier
        data.subscribers = data.subscribers*multiplier
    end
end

function Career.rivalSubs(state, rival)
    return rival.subs + math.min(160, state.clips)*rival.pace
end

function Career.outfitStatus(state, outfit, index)
    if outfit.sponsor and state.careerSponsors & outfit.sponsor == 0
        or outfit.cleared and state.expDone & outfit.cleared == 0 then return "LOCKED" end
    return state.outfit == index and "EQUIPPED" or "OWNED"
end

function Career.wearOutfit(game, index)
    local outfit = content.outfits[index]
    if Career.outfitStatus(game.state, outfit, index) == "LOCKED" then return "Locked. See the unlock requirement." end
    game.state.outfit, game.player.style = index, outfit.style
    game:checkpoint()
    return "Outfit equipped."
end

function Career.style(state)
    return content.outfits[state.outfit].style
end

return Career
