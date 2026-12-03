local colors = require("config").colors
local clamp = require("engine.mathx").clamp
local Paint = {}

-- Match the skin and jacket colors of the authored character styles.
local skin = { [0] = 0xd59873, 0xe0ae99, 0xad725d, 0xd2a17c, 0xd99b71, 0xbd875e,
    0xc18a64, 0xdfae8a, 0xd3a285, 0xd59e80, 0x8b4a32, 0xb77a51, 0xdcba9e, 0xd8ab80,
    0xc18b70, 0xd99b71, 0xd99b71, 0xd99b71, 0xd6a178, 0xdba478, 0xeab189, 0xa96951,
    0xbd876c, 0xdf9c81, 0xe4ac87, 0xab7758, 0xd59670, 0xe2ab82, 0xd8a07e, 0xd4a080 }
local jackets = { [0] = 0xb68067, 0x9a6383, 0x396a6d, 0x8d7eb1, 0x3d547b, 0x515751,
    0x965740, 0x567e80, 0x3d587e, 0x684777, 0x4c6451, 0xba7262, 0x4c6884, 0x736341,
    0x4e756e, 0x446e61, 0x787340, 0x744459, 0x2c4262, 0x303748, 0xa5537a, 0x64508d,
    0x4f7b70, 0x345570, 0x3a766d, 0xa66a3c, 0x255854, 0x5a72a6, 0x45424e, 0xb67b38 }
local hair = { [0] = 0x60434b, 0x79595e, 0x292b3e, 0x41364e, 0x413044, 0x352c2b,
    0x5c382e, 0xdfae8a, 0x70504a, 0x553846, 0x30282b, 0xaa6854, 0xe3d4b5, 0x93845f,
    0x392d41, 0x413044, 0x413044, 0x413044, 0x754b38, 0x2a5ac0, 0xbd7a52, 0x2e2533,
    0x492e2d, 0x382b40, 0x3a766d, 0x292936, 0x292034, 0x26334d, 0x493439, 0x7a3c4c }
local trim = { [0] = 0xd69c83, 0xc596b0, 0x78a29e, 0xd0abda, 0x81a6cb, 0x888566,
    0xf1b691, 0x8fd7c1, 0x8bb7e0, 0xceaff2, 0x93cf9f, 0xecb293, 0xa0bbb6, 0xdbc27b,
    0x82d7d7, 0x92d8bb, 0xf2bf76, 0xfaa1ba, 0x7798bd, 0x3d7ddd, 0xe58aa7, 0xa97ec3,
    0x9bdbca, 0xa5edf3, 0x98dfc1, 0xedbf73, 0x66ae9e, 0x9cb8d5, 0x706c7c, 0xe8a85c }
local eyewear = { [4] = 0x81a6cb, [7] = 0x363140, [8] = 0x8bb7e0, [19] = 0xc9dcf2,
    [25] = 0xa699f1, [27] = 0xb6d7db, [28] = 0xa9ccd3 }

function Paint.person(p, x, head, z, style, facing, fast, frame)
    local face = skin[style] or skin[0]
    local body = jackets[style] or jackets[0]
    local crown = hair[style] or hair[0]
    local rear = facing == "n"
    local side = facing == "w" and -1 or facing == "e" and 1 or 0
    local outline = 0x252b3a
    p.fill(x-6*z, head+8*z, 12*z, 8*z, outline)
    p.fill(x-5*z, head+9*z, 10*z, 6*z, body)
    p.fill(x-4*z, head, 8*z, 8*z, crown)
    if not rear then p.fill(x+(side-3)*z, head+3*z, 6*z, 5*z, face) end
    if fast then
        p.fill(x-3*z, head+16*z, 6*z, 4*z, outline)
        return
    end

    p.fill(x-4*z, head+9*z, 8*z, 2*z, trim[style] or trim[0])
    local stride = frame == 1 and 2 or 0
    p.fill(x-4*z, head+16*z, 3*z, (5-stride)*z, outline)
    p.fill(x+z, head+16*z, 3*z, (3+stride)*z, outline)
    if style == 6 then
        p.fill(x-5*z, head, 10*z, 2*z, 0xc17352)
        p.fill(x-5*z, head+4*z, 2*z, (rear and 7 or 5)*z, crown)
    elseif style == 26 then
        p.fill(x+z, head, 3*z, 2*z, 0xcb4e8a)
    end
    if not rear then
        local lens = eyewear[style]
        if lens then
            p.fill(x+(side-4)*z, head+(style == 19 and 2 or 4)*z, (side == 0 and 8 or 6)*z, 2*z, lens)
        end
        if style == 5 or style == 28 or style == 7 then
            p.fill(x+(side-3)*z, head+6*z, 6*z, (style == 28 and 4 or 2)*z,
                style == 7 and 0x9b6b57 or crown)
        end
    end
end

local clubJackets = {
    bash = { 0x9d714b, 0x846052, 0xbe8055 },
    crawl = { 0x637f62, 0x8f4f4b, 0x746145 },
    sprint = { 0x2d6687, 0x305775, 0x38779d },
    wing = { 0x8c765c, 0x768c7e, 0x8d6970 },
}

function Paint.clubPilot(p, x, y, z, style, facing, club, fast)
    local head = y-19*z
    Paint.person(p, x, head, z, style, facing, fast)
    local jacket = clubJackets[club][1+style%3]
    local rear = facing == "n"
    local sleeve = club == "sprint" and 0x63dbeb or club == "crawl" and 0xbda884 or 0xcbbd9b
    p.fill(x-6*z, head+9*z, 12*z, 7*z, jacket)
    p.line(x-4*z, head+10*z, x+4*z, head+10*z, sleeve)
    if club == "wing" then
        local hair = style%2 == 0 and 0xe1dac5 or 0xbac2bd
        p.fill(x-4*z, head+z, 8*z, (rear and 7 or 2)*z, hair)
        if style%2 == 0 then
            p.fill(x-5*z, head, 9*z, 2*z, 0x5f7065)
            p.fill(x-3*z, head+2*z, 8*z, z, 0x8eab91)
        end
        if not rear then
            p.fill(x-4*z, head+6*z, 8*z, z, 0x645954)
            p.fill(x-3*z, head+8*z, 6*z, z, hair)
        end
        p.fill(x-5*z, head+11*z, z, 5*z, 0xcaba95)
        p.fill(x+4*z, head+11*z, z, 5*z, 0xcaba95)
        p.fill(x-4*z, head+11*z, 8*z, 4*z, 0x303842)
        p.fill(x-3*z, head+12*z, 2*z, z, 0xc8cabb)
        p.fill(x+z, head+12*z, 2*z, z, 0xc8cabb)
        return
    elseif club == "sprint" and style == 3 then
        p.fill(x-4*z, head, 8*z, 3*z, 0x272631)
        p.fill(x-5*z, head+2*z, 2*z, 6*z, 0x272631)
        p.fill(x+3*z, head+2*z, 2*z, 5*z, 0x272631)
    elseif club ~= "crawl" or style%2 == 0 then
        local crown = club == "sprint" and 0x335e80 or 0xb18b63
        local rim = club == "sprint" and 0x8edce6 or 0xddbb8f
        p.fill(x-4*z, head+z, 8*z, 3*z, crown)
        p.fill(x-(rear and 4 or 5)*z, head+3*z, (rear and 8 or 10)*z, z, rim)
    end
    if club == "crawl" then
        p.line(x-4*z, head+11*z, x-4*z, head+15*z, 0xa78e6f)
        p.line(x+4*z, head+11*z, x+4*z, head+15*z, 0xa78e6f)
        p.fill(x-4*z, y-z, 4*z, 2*z, 0x514034)
        p.fill(x+z, y-z, 4*z, 2*z, 0x514034)
    elseif club == "sprint" then
        p.fill(x-6*z, head+10*z, 3*z, 4*z, sleeve)
        p.fill(x+3*z, head+10*z, 3*z, 4*z, sleeve)
    end
end

function Paint.pistolRadio(p, x, y, z, facing, style)
    local side = facing == "s" and -1 or 1
    local wheelX, gripX = x+side*4*z, x-side*2*z
    local shell, rim, face = 0x253141, 0x19232d, skin[style] or skin[0]
    p.fill(x-4*z, y-3*z, 8*z, 4*z, shell)
    p.fill(x-2*z, y-3*z, 3*z, z, 0x75a9a3)
    p.fill(gripX-z, y, 3*z, 5*z, shell)
    p.fill(gripX-z, y+4*z, 4*z, z, 0x5c6d73)
    p.fill(wheelX-z, y-2*z, 3*z, 4*z, rim)
    p.fill(wheelX-2*z, y-z, 5*z, 2*z, rim)
    p.fill(wheelX, y-z, z, z, 0x647477)
    p.fill(wheelX+side*z, y-2*z, z, 2*z, face)
    p.fill(gripX-z, y+2*z, 3*z, 2*z, face)
end

function Paint.practiceProp(p, x, y, z, actor)
    if actor.prop == "walker" then
        local metal, ball = 0xb2bfbb, 0xd5e866
        p.line(x-6*z,y-6*z,x-8*z,y+4*z,metal)
        p.line(x+6*z,y-6*z,x+8*z,y+4*z,metal)
        p.line(x-6*z,y-6*z,x-5*z,y,metal)
        p.line(x+6*z,y-6*z,x+5*z,y,metal)
        p.line(x-6*z,y-6*z,x+6*z,y-6*z,0x687675)
        p.line(x-7*z,y+z,x+7*z,y+z,metal)
        p.fill(x-9*z,y+3*z,3*z,3*z,ball)
        p.fill(x+7*z,y+3*z,3*z,3*z,ball)
        p.fill(x-6*z,y-z,3*z,3*z,ball)
        p.fill(x+4*z,y-z,3*z,3*z,ball)
    elseif actor.prop == "dog" then
        p.shade(x-19*z,y-z,38*z,7*z,0x2f3738,76)
        p.fill(x-13*z,y-8*z,19*z,11*z,0xa48164)
        p.fill(x-9*z,y-10*z,13*z,9*z,0xb7936f)
        p.fill(x+4*z,y-5*z,12*z,8*z,0xc8a682)
        p.fill(x+12*z,y-z,6*z,4*z,0xd6c6a9)
        p.fill(x+17*z,y-z,2*z,2*z,0x463d3b)
        p.fill(x+5*z,y-7*z,5*z,7*z,0x795d4d)
        p.fill(x+12*z,y-3*z,3*z,z,0x4f443d)
        p.fill(x-9*z,y+2*z,6*z,3*z,0xc5a581)
        p.fill(x+3*z,y+2*z,7*z,3*z,0xc5a581)
        p.line(x-20*z,y+z,x-13*z,y-z,0x927257)
    else
        local sprint, crawl = actor.club == "sprint", actor.club == "crawl"
        local case = sprint and 0x55859b or crawl and 0x737e62 or 0x957052
        p.shade(x-13*z,y-2*z,26*z,7*z,0x29343a,60)
        p.fill(x-11*z,y-8*z,22*z,11*z,0x3f4445)
        p.fill(x-10*z,y-7*z,20*z,8*z,case)
        p.fill(x-4*z,y-11*z,8*z,3*z,case)
        if sprint then
            for i = -1, 1 do
                p.fill(x+(5*i-2)*z,y-5*z,4*z,4*z,0xb1d6dc)
            end
        elseif crawl then
            p.fill(x-7*z,y-6*z,12*z,6*z,0xab8755)
            p.fill(x+5*z,y-5*z,4*z,4*z,0xc9514d)
        else
            p.line(x-7*z,y-7*z,x+7*z,y-2*z,0xbe9c76)
            p.fill(x-4*z,y-4*z,8*z,2*z,0x55483f)
        end
    end
end

function Paint.streetWorker(p, x, y, z, actor)
    local face = skin[actor.style] or skin[0]
    local facing, job = actor.facing or "s", actor.streetJob
    local side = facing == "e" or facing == "w"
    local direction = facing == "w" and -z or z
    local hardHat = job == "dockCart" or job == "dockCrew"
    if job == "dockCart" then
        local cx, cy = x+direction*10, y+z
        p.fill(cx-4*z, cy-2*z, 8*z, 4*z, 0x202b34)
        p.fill(cx-5*z, cy-10*z, 10*z, 8*z, 0xa67951)
        p.fill(cx-4*z, cy-9*z, 8*z, 2*z, 0xdbb07c)
        p.fill(cx-z, cy-9*z, 2*z, 7*z, 0xead9a5)
        p.line(x+2*direction, y-8*z, cx-3*direction, cy-1*z, 0x78929c)
    end
    Paint.person(p, x, y-19*z, z, actor.style, facing, false)
    if hardHat then
        local cloth = job == "dockCart" and 0xe87932 or 0xd4c939
        p.fill(x-4*z, y-10*z, 8*z, 7*z, cloth)
        p.fill(x-4*z, y-6*z, 8*z, z, 0xffedb2)
        p.fill(x-4*z, y-20*z, 8*z, 4*z, 0xffcc59)
        p.fill(x-5*z+(side and direction or 0), y-17*z, 10*z, 2*z, 0xffe7a3)
        if job == "dockCrew" then p.fill(x+3*direction-z, y-9*z, 3*z, 5*z, 0x625b53) end
    elseif job == "groundskeeper" then
        p.fill(x-6*z, y-18*z, 12*z, 2*z, 0xcfb485)
        p.fill(x-4*z, y-20*z, 8*z, 3*z, 0x9a805d)
        p.fill(x-4*z, y-10*z, 8*z, 6*z, 0x4f7750)
        p.fill(x+6*direction-2*z, y-5*z, 4*z, 4*z, 0x6cb7ae)
    else
        local cx = x+4*direction
        p.fill(cx-2*z, y-13*z, 5*z, 4*z, 0x222a40)
        p.fill(cx, y-12*z, 2*z, 2*z, 0x8ebdc9)
        p.fill(cx-3*direction, y-10*z, 2*z, 2*z, face)
    end
end

function Paint.bike(p, x, y, z, facing)
    local across = facing == "e" or facing == "w"
    local dx, dy = (across and 8 or 0)*z, (across and 0 or 8)*z
    p.fill(x-dx-3*z, y-dy-3*z, 6*z, 6*z, 0x182331)
    p.fill(x+dx-3*z, y+dy-3*z, 6*z, 6*z, 0x182331)
    p.line(x-dx, y-dy, x+dx, y+dy, colors.mint)
    p.fill(x-2*z, y-2*z, 4*z, 4*z, 0x3d636b)
end

local function tire(p, x, y, z)
    p.fill(x-4*z, y-3*z, 8*z, 7*z, 0x172030)
    p.fill(x-2*z, y-2*z, 4*z, 5*z, 0x4d6575)
    p.fill(x-z, y, 2*z, 2*z, 0xb7c5c0)
end

function Paint.rider(p, x, y, z, style, facing)
    local jacket, face = jackets[style] or jackets[19], skin[style] or skin[19]
    local side = facing == "e" or facing == "w"
    local mint, dark = 0x79e3c0, 0x242b40
    p.shade(x-13*z, y-2*z, 26*z, 8*z, 0x1b2637, 42)
    if side then
        local d = facing == "w" and -z or z
        local rear, front, seat = x-9*d, x+9*d, x-3*d
        tire(p, rear, y, z)
        tire(p, front, y, z)
        p.line(rear, y, seat, y-6*z, mint)
        p.line(seat, y-6*z, front, y, mint)
        p.line(rear, y, x+3*d, y, 0x457e86)
        p.line(front, y, x+6*d, y-10*z, 0xa9cdd1)
        p.fill(x-3*z, y-4*z, 8*z, 3*z, 0x416c79)
        p.fill(seat-3*z, y-8*z, 6*z, 2*z, dark)
        p.tri(seat-2*d, y-10*z, x-2*d, y-15*z, x+2*d, y-9*z, jacket)
        p.tri(seat-2*d, y-10*z, seat+z, y-6*z, x+2*d, y-9*z, jacket)
        p.line(seat, y-7*z, x+2*d, y-2*z, dark)
        p.line(x+2*d, y-2*z, x-d, y, dark)
        p.line(x, y-13*z, x+7*d, y-10*z, face)
        p.fill(x+2*d-3*z, y-20*z, 6*z, 7*z, face)
        p.fill(x+2*d-4*z, y-21*z, 8*z, 3*z, 0x3e6db2)
        p.fill(front-z, y-10*z, 2*z, 2*z, 0xffdfa0)
    else
        local north = facing == "n"
        tire(p, x, y+3*z, z)
        p.fill(x-4*z, y-8*z, 8*z, 10*z, 0x416c79)
        p.fill(x-2*z, y-7*z, 4*z, 8*z, mint)
        p.fill(x-7*z, y-10*z, 14*z, 2*z, 0xa9cdd1)
        p.fill(x-5*z, y-13*z, 10*z, 7*z, jacket)
        p.fill(x-4*z, y-20*z, 8*z, 7*z, north and 0x334e89 or face)
        p.fill(x-4*z, y-22*z, 8*z, 3*z, 0x3e6db2)
        p.fill(x-7*z, y-11*z, 3*z, 3*z, face)
        p.fill(x+4*z, y-11*z, 3*z, 3*z, face)
        p.fill(x-5*z, y-5*z, 3*z, 4*z, dark)
        p.fill(x+2*z, y-5*z, 3*z, 4*z, dark)
        p.fill(x-2*z, y+2*z, 4*z, 2*z, north and 0xef757a or 0xffdfa0)
    end
end

local carColors = { [0] = 0xa95b63, 0x4d9098, 0xc4915c, 0x65769a, 0xd4c9b2, 0xdca237, 0x6e8c6f }

local function carPanel(p, vertical, x, y, z, along, across, w, h, ink)
    if vertical then p.fill(x+across*z, y+along*z, h*z, w*z, ink)
    else p.fill(x+along*z, y+across*z, w*z, h*z, ink) end
end

function Paint.skater(p, x, y, z, a, u, v)
    local pose, progress = a.pose or "roll", a.trick or 0
    local airborne, pushing = pose == "air", pose == "push"
    local low = pose == "crouch" or pose == "land" or pose == "grind"
    local tuck = airborne and math.sin(progress*math.pi) or 0
    local roll = airborne and math.cos(progress*2*math.pi) or 1
    local yaw = a.yaw + (pose == "grind" and 0.65 or 0.22*tuck)
    local forward, across = math.cos(yaw), math.sin(yaw)
    local dir = forward < 0 and -z or z
    local tx, ty = forward*10*z, across*6*z
    local width = (1.1+1.5*math.abs(roll))*z
    local nx, ny = -across*width, forward*width
    local orange = a.style%2 == 1
    local deck = orange and 0xffba68 or 0x75e7d2
    local shirt = orange and 0xd46687 or 0x58a0cd
    local face = orange and 0xd89f77 or 0xb57758
    local shoes, jeans = 0xe9e0c6, 0x28253b

    p.shade(x-11*z, y-3*z, 22*z, 7*z, 0x293243, airborne and 32 or 48)
    p.fill(u-tx*0.65-z, v-ty*0.65, 3*z, 2*z, 0x252838)
    p.fill(u+tx*0.65-z, v+ty*0.65, 3*z, 2*z, 0x252838)
    local tailX, tailY = u-tx, v-ty-2*z*tuck
    local noseX, noseY = u+tx, v+ty+2*z*tuck
    local top = roll < 0 and deck or 0x343745
    p.tri(tailX-nx, tailY-ny, noseX-nx, noseY-ny, tailX+nx, tailY+ny, top)
    p.tri(noseX-nx, noseY-ny, noseX+nx, noseY+ny, tailX+nx, tailY+ny, top)
    p.line(tailX, tailY-z, noseX, noseY-z, roll < 0 and 0xfff0b8 or deck)

    local raisedFeet = (1+6*tuck)*z
    local hipX = u-(low and 2.5 or 1)*dir
    local hipY = v-(low and 6 or 9)*z-raisedFeet
    local shoulderX = hipX+(pushing and 4 or low and 3 or 1.5)*dir
    local shoulderY = hipY-(low and 5 or 6)*z
    local headX, headY = shoulderX+dir, shoulderY-4*z
    local frontX, frontY = u+tx*0.5, v+ty*0.5-raisedFeet
    local rearX, rearY = u-tx*0.4, v-ty*0.4-raisedFeet
    if pushing then
        local extension = 1+0.4*math.sin(progress*math.pi)
        rearX, rearY = u-dir*10*extension, v+z
    end
    local kneeY = hipY+(low and 1 or 3)*z
    local rearKnee, frontKnee = hipX-3*dir, frontX+(low and 3 or 1.5)*dir
    p.tri(hipX-3*z, hipY-2*z, hipX+z, hipY, rearKnee, kneeY, jeans)
    p.tri(rearKnee-1.4*z, kneeY, rearKnee+1.4*z, kneeY, rearX, rearY, jeans)
    p.tri(hipX, hipY-2*z, hipX+4*z, hipY, frontKnee, kneeY, 0x47435b)
    p.tri(frontKnee-1.4*z, kneeY, frontKnee+1.4*z, kneeY, frontX, frontY, 0x47435b)
    p.fill(rearX-2*z, rearY-z, 4*z, 2*z, shoes)
    p.fill(frontX-2*z, frontY-z, 4*z, 2*z, shoes)

    p.tri(shoulderX-4*z, shoulderY, shoulderX+4*z, shoulderY, hipX-3*z, hipY, shirt)
    p.tri(shoulderX+4*z, shoulderY, hipX+3*z, hipY, hipX-3*z, hipY, shirt)
    local reach = (airborne and 10 or pose == "grind" and 9 or 7)*dir
    local leadHand = shoulderY+(pushing and 3 or low and 1 or -1)*z
    local tailHand = shoulderY+(airborne and -3 or low and 2 or 3)*z
    p.tri(shoulderX, shoulderY, shoulderX+reach, leadHand, shoulderX, shoulderY+3*z, shirt)
    p.tri(shoulderX, shoulderY+z, shoulderX-reach, tailHand, shoulderX, shoulderY+4*z, shirt)
    p.fill(shoulderX+reach-z, leadHand-z, 2*z, 2*z, face)
    p.fill(shoulderX-reach-z, tailHand-z, 2*z, 2*z, face)
    p.fill(headX-3*z, headY-2*z, 6*z, 6*z, face)
    p.fill(headX-4*z+dir*0.5, headY-4*z, 8*z, 3*z, orange and 0x97474c or 0x477787)
    if pose == "grind" and math.floor(progress*18)%3 == 1 then
        p.line(u, v+z, u-6*dir, v+3*z, 0xffca6e)
        p.line(u, v+z, u-4*dir, v+5*z, 0xffeea9)
    end
end

function Paint.traffic(p, x, y, z, actor)
    local vertical, length = actor.vertical, actor.asset and actor.halfLength or 15
    local body = carColors[actor.style] or carColors[1]
    if actor.faaCruiser then body = 0x303c56
    elseif actor.asset == "city_bus" then body = 0x358389
    elseif actor.asset == "county_shuttle" then body = 0x945874 end
    carPanel(p, vertical, x, y, z, -length, -6, 2*length, 13, 0x232a38)
    carPanel(p, vertical, x, y, z, -length+2, -5, 2*length-4, 10, body)
    local cabin = actor.asset and length-6 or 6
    carPanel(p, vertical, x, y, z, -cabin, -3, cabin*2, 7, 0x33475c)
    local front = actor.reverse and -length+1 or length-3
    carPanel(p, vertical, x, y, z, front, -4, 2, 9, 0xeadaa0)
end

function Paint.drone(p, x, y, z, ink, arms)
    p.line(x-7*z, y-5*z, x+7*z, y+5*z, arms or 0x303744)
    p.line(x-7*z, y+5*z, x+7*z, y-5*z, arms or 0x303744)
    p.fill(x-3*z, y-3*z, 6*z, 6*z, ink)
end

local airframes = {
    whoop = { asset = "drone0", color = 0xfb885c, size = 1, spanX = 5.5, spanY = 5.5 },
    cine = { asset = "drone1", color = 0x70d0bf, size = 1.1, spanX = 6.5, spanY = 5.5, camera = true },
    freestyle = { asset = "drone2", color = 0xf17075, size = 1.2, open = true },
    bench = { asset = "drone2", color = 0xe4c982, size = 1.1, open = true },
    relay = { asset = "drone1", color = 0x8dd9b4, size = 1.1, spanX = 6.5, spanY = 5.5, camera = true },
}

function Paint.fpv(p, x, y, z, frame, paint)
    local model = airframes[frame] or airframes.whoop
    z = z*model.size
    local ink = paint or model.color
    if p.bitmap(model.asset, x-12*z, y-12*z, z*100) then
        if paint or frame == "bench" or frame == "relay" then p.fill(x-2*z, y-2*z, 4*z, 4*z, ink) end
        return
    end
    if model.open then
        local span = 8*z
        for i = -1, 1, 2 do
            p.line(x-span, y-i*span, x+span, y+i*span, 0x24283a)
            p.line(x-span, y-i*span+z, x+span, y+i*span+z, 0xa4afc2)
        end
        for side = -1, 1, 2 do
            for endSide = -1, 1, 2 do
                local u, v = x+side*span, y+endSide*span
                local sweep = side*endSide
                p.line(u-3.8*z, v+sweep*1.8*z, u+3.8*z, v-sweep*1.8*z, 0xbfc6d3)
                p.fill(u-1.4*z, v-1.4*z, 2.8*z, 2.8*z, 0x333950)
            end
        end
        p.fill(x-3.5*z, y-6*z, 7*z, 12*z, 0x25283b)
        p.fill(x-2.5*z, y-2*z, 5*z, 6*z, ink)
        p.fill(x-z, y-5*z, 2*z, 2*z, 0xffe5b2)
        return
    end

    for side = -1, 1, 2 do
        for endSide = -1, 1, 2 do
            local u, v = x+side*model.spanX*z, y+endSide*model.spanY*z
            p.fill(u-4.5*z, v-3*z, 9*z, 6*z, 0x2a2c40)
            p.fill(u-3*z, v-4.5*z, 6*z, 9*z, 0x2a2c40)
            p.fill(u-3.5*z, v-3.5*z, 7*z, 7*z, ink)
            p.fill(u-2.5*z, v-2.5*z, 5*z, 5*z, 0x344453)
            p.line(u-2*z, v, u+2*z, v, 0xbcc8be)
        end
    end
    p.fill(x-3.5*z, y-7*z, 7*z, 14*z, 0x25283a)
    p.fill(x-2.5*z, y-2*z, 5*z, 7*z, ink)
    if model.camera then
        p.fill(x-3*z, y-8*z, 6*z, 4*z, 0x22273a)
        p.fill(x-z, y-7*z, 2*z, 2*z, 0xbbf5ee)
    else p.fill(x-z, y-5*z, 2*z, 2*z, 0xffe9af) end
end

function Paint.helicopter(p, x, y, z, actor)
    local dx, dy = math.cos(actor.lean)*z, math.sin(actor.lean)*z
    local hubX, hubY = x+dy*5, y-dx*5
    p.line(x, y, x-dx*14, y-dy*14, 0x2e384b)
    p.line(x-dx*14-dy*2, y-dy*14+dx*2, x-dx*14+dy*3, y-dy*14-dx*3, 0xf6aa68)
    p.tri(x+dx*8, y+dy*8, x-dx*4+dy*4, y-dy*4-dx*4, x-dx*2-dy*4, y-dy*2+dx*4, 0xf0a56d)
    p.line(x+dx*2+dy*2, y+dy*2-dx*2, x+dx*7, y+dy*7, 0x366e82)
    p.line(hubX, hubY, x, y, 0x303849)
    local phase = actor.rotor
    local passes = phase == 0 and 1 or 6
    for i = 1, passes do
        local angle = phase+i*math.pi/passes
        local halfWidth = passes == 1 and 4 or 7
        local a, b = math.cos(angle)*20, math.sin(angle)*halfWidth
        local u, v = dx*a-dy*b, dy*a+dx*b
        local tint = i == passes and 0xffddb3 or i%2 == 0 and 0xa4b3a5 or 0x778d8d
        p.line(hubX-u, hubY-v, hubX+u, hubY+v, tint)
    end
end

function Paint.rc(p, x, y, z, yaw, plane, ink, sprint)
    local dx, dy = math.cos(yaw)*z, math.sin(yaw)*z
    if plane then
        p.tri(x+13*dx, y+13*dy, x-11*dx+2*dy, y-11*dy-2*dx,
            x-11*dx-2*dy, y-11*dy+2*dx, ink)
        p.tri(x+4*dx, y+4*dy, x-3*dx+12*dy, y-3*dy-12*dx,
            x-3*dx-12*dy, y-3*dy+12*dx, ink)
        p.line(x-9*dx+5*dy, y-9*dy-5*dx, x-9*dx-5*dy, y-9*dy+5*dx, ink)
        p.line(x+2*dx, y+2*dy, x+7*dx, y+7*dy, 0x394757)
    elseif sprint then
        p.tri(x-11*dx+6*dy, y-11*dy-6*dx, x+12*dx+5*dy, y+12*dy-5*dx,
            x-11*dx-6*dy, y-11*dy+6*dx, ink)
        p.tri(x-11*dx-6*dy, y-11*dy+6*dx, x+12*dx+5*dy, y+12*dy-5*dx,
            x+12*dx-5*dy, y+12*dy+5*dx, ink)
        p.line(x-4*dx, y-4*dy, x+6*dx, y+6*dy, 0x394757, 5)
        p.line(x+10*dx+3*dy, y+10*dy-3*dx, x+10*dx-3*dy, y+10*dy+3*dx, 0xe4edda, 2)
    else
        for endOfCar = -1, 1, 2 do
            for side = -1, 1, 2 do
                local u, v = x+endOfCar*6*dx+side*5*dy, y+endOfCar*6*dy-side*5*dx
                p.fill(u-2*z, v-2*z, 4*z, 4*z, 0x202a34)
            end
        end
        p.tri(x-8*dx+4*dy, y-8*dy-4*dx, x+8*dx+4*dy, y+8*dy-4*dx, x-8*dx-4*dy, y-8*dy+4*dx, ink)
        p.tri(x+8*dx+4*dy, y+8*dy-4*dx, x+8*dx-4*dy, y+8*dy+4*dx, x-8*dx-4*dy, y-8*dy+4*dx, ink)
        p.line(x-dx, y-dy, x+4*dx, y+4*dy, 0x394757)
    end
end

local function crawlerWheel(p, x, y, z)
    p.fill(x-4*z, y-4*z, 8*z, 9*z, 0x242731)
    p.fill(x-3*z, y-4*z, 6*z, 2*z, 0x4b4a4a)
    p.fill(x-2*z, y-z, 4*z, 3*z, 0xc48e41)
    p.fill(x-z, y-z, 2*z, 2*z, 0xffd78c)
end

local function crawlerLink(p, mountX, mountY, bracketX, bracketY, z)
    p.line(mountX, mountY+z, bracketX, bracketY+z, 0x27333e)
    p.line(mountX, mountY, bracketX, bracketY, 0xc2dce4)
    p.fill(mountX-z, mountY-z, 2*z, 2*z, 0x324d51)
    p.fill(bracketX-z, bracketY-z, 2*z, 2*z, 0xcc9956)
end

local function crawlerAxle(p, camera, layout, surface, a, cx, cy, forwardX, forwardY, sideX, sideY, z)
    local x, y = a.x+9*forwardX, a.y+9*forwardY
    local lh = layout and surface(layout, x+sideX, y+sideY) or a.z
    local rh = layout and surface(layout, x-sideX, y-sideY) or a.z
    local u, v = camera:raisedPoint(x+sideX, y+sideY, a.z+clamp(lh-a.z, -7, 7))
    local j, k = camera:raisedPoint(x-sideX, y-sideY, a.z+clamp(rh-a.z, -7, 7))
    p.line(u, v, j, k, 0x372e29)
    p.line(u, v-z, j, k-z, 0xf4bc62)
    -- Upper pivots follow the rigid frame. The lower brackets sit on the rolling axle.
    local mx, my = cx+4*forwardX*z, cy+4*forwardY*z
    local sx, sy = sideX*0.36*z, sideY*0.36*z
    crawlerLink(p, mx+sx, my+sy, u*0.8+j*0.2, v*0.8+k*0.2-z, z)
    crawlerLink(p, mx-sx, my-sy, j*0.8+u*0.2, k*0.8+v*0.2-z, z)
    crawlerWheel(p, u, v, z)
    crawlerWheel(p, j, k, z)
end

function Paint.crawler(p, camera, layout, surface, a)
    local z = camera.scale/100
    local forwardX, forwardY = math.cos(a.yaw), math.sin(a.yaw)
    local sideX, sideY = -forwardY, forwardX
    local x, y = camera:raisedPoint(a.x, a.y, a.z)
    local ax, ay = forwardX*10*z, forwardY*10*z
    local bx, by = sideX*4*z, sideY*4*z
    local paint = a.practice and (a.style == 2 and 0x747aa8 or 0xb47950) or 0x668a65
    p.tri(x+ax+bx, y+ay+by, x+ax-bx, y+ay-by, x-ax-bx, y-ay-by, paint)
    p.tri(x-ax-bx, y-ay-by, x-ax+bx, y-ay+by, x+ax+bx, y+ay+by, paint)
    p.line(x+bx, y+by, x-bx, y-by, 0x2f4c56)
    crawlerAxle(p, camera, layout, surface, a, x, y, -forwardX, -forwardY, sideX*10, sideY*10, z)
    crawlerAxle(p, camera, layout, surface, a, x, y, forwardX, forwardY, sideX*10, sideY*10, z)
    p.fill(x+ax-z, y+ay-z, 2*z, 2*z, 0xffe2a4)
end

function Paint.tree(p, x, y, z)
    p.fill(x-2*z, y-14*z, 5*z, 16*z, 0x5c494c)
    p.tri(x, y-42*z, x-21*z, y-19*z, x+20*z, y-18*z, 0x527b66)
    p.fill(x-18*z, y-24*z, 35*z, 14*z, 0x426d60)
end

return Paint
