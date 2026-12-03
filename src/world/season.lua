local Season = {}
local monthLengths = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }
local monthOffsets = { 0, 3, 2, 5, 0, 3, 5, 1, 4, 6, 2, 4 }
local floor = math.floor

local function integerIn(value, min, max)
    return type(value) == "number" and value >= min and value <= max and value == floor(value)
end

local function daysInMonth(year, month)
    local leap = year % 4 == 0 and (year % 100 ~= 0 or year % 400 == 0)
    return monthLengths[month] + (month == 2 and leap and 1 or 0)
end

local function dayOfWeek(year, month, day)
    if month < 3 then year = year - 1 end
    return (year + floor(year/4) - floor(year/100) + floor(year/400) + monthOffsets[month] + day) % 7
end

-- Gregorian Easter (Meeus/Jones/Butcher).
local function easterOrdinal(year)
    local a = year % 19
    local b, c = floor(year/100), year % 100
    local d, e = floor(b/4), b % 4
    local g = floor((b - floor((b+8)/25) + 1)/3)
    local h = (19*a + b - d - g + 15) % 30
    local l = (32 + 2*e + 2*floor(c/4) - h - c%4) % 7
    local m = floor((a + 11*h + 22*l)/451)
    local result = h + l - 7*m + 114
    local month, day = floor(result/31), result % 31 + 1
    return month == 3 and day or 31+day
end

function Season.forDate(date)
    if type(date) ~= "table" then return nil end
    local year, month, day = date.year, date.mon, date.day
    -- Ignore reset clocks and wildly out-of-range dates.
    if not integerIn(year, 2025, 2099) or not integerIn(month, 1, 12)
        or not integerIn(day, 1, daysInMonth(year, month)) then return nil end
    if month == 12 then return day <= 25 and "christmas" or "new_year" end
    if month == 1 and day <= 3 then return "new_year" end
    if month == 10 then return "halloween" end
    if month == 7 and day <= 7 then return "independence_day" end
    if month == 11 then
        local fourthThursday = 22 + (4 - dayOfWeek(year, 11, 22)) % 7
        if math.abs(day-fourthThursday) <= 3 then return "thanksgiving" end
    end
    if month == 3 or month == 4 then
        local daysFromEaster = day + (month == 4 and 31 or 0) - easterOrdinal(year)
        if daysFromEaster >= -2 and daysFromEaster <= 1 then return "easter" end
    end
end

function Season.read(platform)
    if not platform.clockDate then return nil end
    local ok, date = pcall(platform.clockDate)
    if ok then return Season.forDate(date) end
end

return Season
