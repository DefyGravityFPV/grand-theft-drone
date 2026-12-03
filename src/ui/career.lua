local content = require("data.campaign")
local mall = require("data.mall")
local Career = require("gameplay.career")
local missions = require("data.missions")
local Records = require("gameplay.track_records")
local Board = {}
local function noop() end

Board.freeFlightTip = "Draw more free-flight viewers at the Park Practice Field gates, the East Ridge Skate Plaza ramps, or the Breakwater Overlook shoreline."

Board.headings = {
    career = "Pilot career", sponsors = "Sponsor offers", rivals = "LiPo City channels",
    wardrobe = "Wardrobe", thunderdome = "Thunderdome bracket",
    trackBoards = "Track records", trackBoard = "Leaderboard", careerStats = "Career overview",
    thunderdomeRound = "Thunderdome matchup",
}

local trackMissions = {}
for index, branch in ipairs(missions.branches) do
    local record = branch.best or branch.rc and branch.rc.best or branch.wins and mall.courses[branch.wins+1].best
    if record then trackMissions[record] = index end
end

local function trackOption(app, index, verb)
    local game = app.g
    local objective, status, requirement = game.missions:branch(index)
    local mission = missions.branches[index]
    if not objective then return { "Entry requirements", noop, function() return status end,
        function() return requirement end } end
    return { verb, function()
        game:trackMission(index)
        app:checkpoint()
        app:open("play")
    end, function() return game.state.track == index and "TRACKING" or status end,
        function() return objective.text or mission.text end }
end

function Board.options(app, screen)
    local game, p = app.g, app.p
    local state = game.state
    local options = {}
    if screen == "career" then
        return {
            { Career.chapter(state), function() app:open("careerStats") end, function()
                return state.subs >= Career.goal and "GOAL REACHED"
                    or string.format(p.tr("%d / 1M SUBS"), state.subs)
            end },
            { "Sponsors", function() app:open("sponsors") end },
            { "Channel standings", function() app:open("rivals") end },
            { "Wardrobe", function() app:open("wardrobe") end },
            { "Thunderdome bracket", function() app:open("thunderdome") end },
            { "Track records", function() app:open("trackBoards") end },
        }
    elseif screen == "careerStats" then
        local records, sponsors = 0, 0
        for _, track in ipairs(Records.tracks) do if state[track.key] > 0 then records = records+1 end end
        for _, sponsor in ipairs(content.sponsors) do
            if state.careerSponsors & sponsor.bit ~= 0 then sponsors = sponsors+1 end
        end
        local rounds, wins = 0, 0
        for _, job in ipairs(content.jobs) do
            if job.duel then
                rounds = rounds+1
                if state.expDone & job.bit ~= 0 then wins = wins+1 end
            end
        end
        local stats = {
            { "Subscribers", noop, function() return string.format(p.tr("%d / 1M SUBS"), state.subs) end },
            { "Videos posted", noop, function()
                    return string.format(p.tr("%d TOTAL / %d QUALIFYING"), state.clips, state.qualifyingClips)
                end,
                function() return Board.freeFlightTip end },
            { "Best video", noop, function() return string.format(p.tr("%d RAD"), state.bestRadness) end },
            { "Track records", function() app:open("trackBoards") end, function()
                return string.format("%d / %d", records, #Records.tracks)
            end },
            { "Sponsors", function() app:open("sponsors") end, function()
                return string.format("%d / %d", sponsors, #content.sponsors)
            end },
            { "Thunderdome bracket", function() app:open("thunderdome") end, function()
                return string.format("%d / %d", wins, rounds)
            end },
        }
        if state.partCert == 1 then
            table.insert(stats, 1, { "Part 107", noop, function() return "CERTIFICATE ISSUED" end })
        end
        return stats
    elseif screen == "trackBoards" then
        for _, track in ipairs(Records.tracks) do
            options[#options+1] = { track.title, function()
                app.recordTrack = track.key
                app:open("trackBoard")
            end, function()
                local board = Records.snapshot(state, track.key)
                return board.place and string.format("#%d  %s", board.place, Records.time(board.time)) or "--"
            end, recordKey = track.key }
        end
    elseif screen == "trackBoard" then
        local key = app.recordTrack or Records.tracks[1].key
        local board = Records.snapshot(state, key)
        app.notice = board.title
        for place, entry in ipairs(board.rows) do
            local label = string.format("%d. %s", place, p.tr(entry.name))
            options[#options+1] = { label, noop, function() return Records.time(entry.time) end }
        end
        local index = trackMissions[key]
        if index then options[#options+1] = trackOption(app, index, "Track this event") end
    elseif screen == "sponsors" then
        for _, sponsor in ipairs(content.sponsors) do
            options[#options+1] = { sponsor.name, function() app.notice = Career.claim(game, sponsor) end,
                function() return Career.contract(state, sponsor) end,
                function()
                    return Career.contract(state, sponsor) == "LOCKED" and sponsor.need
                        or string.format(p.tr("+$%d   +%d SUBS"), sponsor.cash, sponsor.subs)
                end }
        end
    elseif screen == "rivals" then
        local ranks = { { name = "Your channel", subs = state.subs } }
        for _, rival in ipairs(content.rivals) do
            ranks[#ranks+1] = { name = rival.name, subs = Career.rivalSubs(state, rival) }
        end
        table.sort(ranks, function(a, b) return a.subs == b.subs and a.name < b.name or a.subs > b.subs end)
        for _, rank in ipairs(ranks) do
            options[#options+1] = { rank.name, noop, function() return string.format(p.tr("%d SUBS"), rank.subs) end }
        end
    elseif screen == "wardrobe" then
        for i, outfit in ipairs(content.outfits) do
            options[i] = { outfit.name, function() app.notice = Career.wearOutfit(game, i) end,
                function() return Career.outfitStatus(state, outfit, i) end,
                function()
                    if outfit.cleared then return "Win the Thunderdome Finals" end
                    if outfit.sponsor == 2 then return "Sign with Cutaway Collective" end
                    if outfit.sponsor == 4 then return "Sign with the Relay Fund" end
                end }
        end
    elseif screen == "thunderdome" then
        for _, job in ipairs(content.jobs) do
            if job.duel then
                local index = missions.expansionIndex[job]
                options[#options+1] = { job.title, function()
                    app.domeMatch = job
                    app:open("thunderdomeRound")
                end, function()
                    if state.expDone & job.bit ~= 0 then return "WON" end
                    local _, status = game.missions:branch(index)
                    return status
                end, function()
                    return string.format(p.tr("%s %d RAD / Your best %d"), job.duel.opponent,
                        job.duel.score, state[job.best])
                end, match = job }
            end
        end
    elseif screen == "thunderdomeRound" then
        local job = app.domeMatch
        if not job then return options end
        local location = missions.places[job.place]
        return {
            { job.title, noop, function() return state.expDone & job.bit ~= 0 and "WON" or nil end,
                function() return location end },
            { job.duel.opponent, noop, function() return string.format(p.tr("%d RAD"), job.duel.score) end },
            { "Your best", noop, function()
                return state[job.best] > 0 and string.format(p.tr("%d RAD"), state[job.best]) or "--"
            end },
            trackOption(app, missions.expansionIndex[job], "Track this round"),
        }
    end
    return options
end

return Board
