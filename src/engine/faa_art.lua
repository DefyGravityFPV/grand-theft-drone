local FAA = {}
local navy, blue, bill = 0x294f88, 0x426ba6, 0x1a3965
local gold = 0xffdc8d

local function initials(p, x, y, z)
    p.fill(x, y, z, 5*z, gold)
    p.fill(x+z, y, 2*z, z, gold)
    p.fill(x+z, y+2*z, z, z, gold)
    for offset = 4, 8, 4 do
        local left = x+offset*z
        p.fill(left+z, y, z, z, gold)
        p.fill(left, y+z, z, 4*z, gold)
        p.fill(left+2*z, y+z, z, 4*z, gold)
        p.fill(left+z, y+2*z, z, z, gold)
    end
end

function FAA.cap(p, x, y, z, facing)
    p.fill(x-5*z, y, 10*z, 2*z, blue)
    p.fill(x-7*z, y+2*z, 14*z, 6*z, navy)
    local brim = facing == "e" and 3 or facing == "w" and -3 or 0
    p.fill(x+(brim-7)*z, y+8*z, 14*z, 2*z, bill)
    if facing ~= "n" then initials(p, x-5*z, y+2*z, z) end
end

function FAA.uniform(p, x, y, z, supervisor, intern, step, facing, indoors)
    local back = facing == "n"
    step = step or 0
    p.shade(x-8*z, y-2*z, 16*z, 5*z, 0x0e1523, 45)
    p.fill(x-5*z, y-2*z+step*z, 3*z, 3*z, 0x1b2d49)
    p.fill(x+3*z, y-2*z-step*z, 3*z, 3*z, 0x1b2d49)
    p.fill(x-8*z, y-12*z, 16*z, 10*z, intern and 0x587bb1 or navy)
    p.fill(x-6*z, y-13*z, 12*z, 8*z, intern and 0x6c91c5 or blue)
    local face = supervisor and 0xb78668 or intern and 0xddab87 or 0xb49175
    p.fill(x-5*z, y-15*z, 10*z, 5*z, back and 0x303648 or face)
    if back then
        initials(p, x-5*z, y-9*z, z)
    else
        p.fill(x, y-10*z, z, 7*z, bill)
        p.fill(x+4*z, y-9*z, 2*z, 2*z, gold)
    end
    FAA.cap(p, x, y-24*z, z, facing)
    if indoors then
        p.fill(x+6*z, y-8*z, 5*z, 7*z, 0x243345)
        p.fill(x+7*z, y-7*z, 3*z, 5*z, 0xcec0a7)
    end
end

function FAA.seal(p, x, y, z)
    if x+16*z <= 0 or x-16*z >= 480 or y+13*z <= 0 or y-13*z >= 320 then return end
    p.fill(x-16*z, y-13*z, 32*z, 26*z, 0x5782b0)
    p.fill(x-14*z, y-11*z, 28*z, 22*z, 0x203452)
    p.tri(x, y-9*z, x-2*z, y-6*z, x+2*z, y-6*z, gold)
    p.fill(x-2*z, y-6*z, 4*z, 14*z, gold)
    p.tri(x, y-5*z, x-11*z, y+3*z, x, y+1*z, gold)
    p.tri(x, y-5*z, x+11*z, y+3*z, x, y+1*z, gold)
    p.fill(x-5*z, y+6*z, 10*z, 2*z, gold)
end

return FAA
