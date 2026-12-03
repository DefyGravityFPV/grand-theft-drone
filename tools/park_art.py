"""The Downtown park's paths, playground, and FPV field."""

import random

import street_art
from outskirts_art import banner, race_lane


def bench(c, x, y):
    c.rect(x+2, y+4, 37, 10, "43534b")
    c.rect(x, y, 39, 3, "b8946e")
    c.rect(x, y+5, 39, 4, "997458")
    c.rect(x+3, y+1, 33, 1, "e5bd85")
    for xx in (x+3, x+33):
        c.rect(xx, y+8, 4, 5, "49545a")


def gateposts(c, x, y):
    c.rect(x-33, y-4, 7, 18, "545959")
    c.rect(x+26, y-4, 7, 18, "545959")
    c.rect(x-36, y-10, 13, 7, "b7a68b")
    c.rect(x+23, y-10, 13, 7, "b7a68b")


def playground(c, x, y):
    c.rect(x-79, y-72, 154, 117, "364b47")
    c.rect(x-75, y-68, 146, 109, "b69570")
    c.grain(x-73, y-66, 142, 105, ["c5a47e", "ad8e70", "b39272"], 24, 481)
    for xx in (x-80, x+70):
        c.rect(xx, y-72, 4, 117, "647c73")
        for yy in range(y-67, y+44, 17):
            c.rect(xx-2, yy, 7, 5, "849f84")
    c.rect(x-76, y-72, 144, 4, "819782")
    c.rect(x-76, y+39, 50, 5, "63796f")
    c.rect(x+27, y+39, 40, 5, "63796f")

    sx, sy = x-46, y-36
    for x1, x2 in ((sx-16, sx), (sx+14, sx), (sx+26, sx+40), (sx+54, sx+40)):
        c.line(x1, sy+22, x2, sy-12, "4d545f", 3)
    c.line(sx, sy-12, sx+40, sy-12, "f4b973", 4)
    for swing in (sx+9, sx+25):
        c.line(swing, sy-10, swing-2, sy+15, "dcd9ca", 2)
        c.line(swing+7, sy-10, swing+5, sy+15, "dcd9ca", 2)
        c.rect(swing-4, sy+14, 12, 5, "507a9b")

    a, b = x+27, y-44
    c.rect(a-9, b+12, 31, 35, "8d765e")
    for xx in (a-8, a+17):
        c.rect(xx, b+3, 4, 30, "625960")
    c.polygon([(a-14, b+5), (a+4, b-13), (a+24, b+5)], "9b5363")
    c.line(a-13, b+4, a+4, b-12, "e99183", 2)
    c.polygon([(a+3, b+9), (a+15, b+9), (a+33, b+47), (a+22, b+48)], "b5dbbf")
    c.line(a+15, b+10, a+32, b+46, "588d8a", 3)
    for i in range(4):
        c.rect(a-10, b+10+i*5, 13, 2, "dab377")
    c.rect(x-55, y+6, 27, 16, "8a6f62")
    c.rect(x-52, y+8, 21, 11, "d6b486")
    c.rect(x-49, y+12, 4, 4, "e4897d")
    gateposts(c, x, y+57)


def practice_field(c, world):
    x, y = world["parkFlightPad"]
    c.rect(x-153, y-156, 285, 145, "91a982")
    for row in range(y-151, y-15, 16):
        c.rect(x-148, row, 275, min(16, y-15-row), ("607f62", "6a8868")[row//16%2])
    c.rect(x-142, y-16, 264, 3, "c5cfad")
    race_lane(c, world["parkCourse"], 25, "577468", "9eb597", "6f9080",
              "b8d7b2", "dce3c2", pitch=104)
    c.circle(x, y, 18, "2c453e")
    c.circle(x, y, 15, "93d4b5")
    c.circle(x, y, 12, "486e5d")
    c.text(x-8, y-3, "FPV", "d2efcf")
    for xx in (x-107, x+63):
        bench(c, xx, y+7)


def beginner_stops(c, build, motion):
    x, y = build
    c.rect(x-38, y-22, 82, 41, "4f6658")
    c.rect(x-35, y-19, 76, 35, "a99478")
    bench(c, x+1, y-13)
    c.rect(x+6, y-14, 12, 5, "53645c")
    for dx in (9, 15):
        c.line(x+dx-2, y-14, x+dx+2, y-17, "e5c591")

    x, y = motion
    c.rect(x-26, y-19, 52, 39, "5a766b")
    c.rect(x-22, y-16, 44, 33, "628d85")
    c.circle(x-6, y+5, 11, "a3b9a2")
    c.circle(x-6, y+5, 9, "55736d")
    c.text(x-11, y+1, "H", "d6e6c0")


def picnic(c, scene):
    x, y, w, h = scene["table"]
    c.rect(x-10, y-11, w+19, h+30, "5b715e")
    c.rect(x-6, y-9, w+13, h+26, "989078")
    for side in (y-9, y+h+4):
        c.rect(x+4, side+2, w-8, 7, "4e5150")
        c.rect(x+3, side, w-8, 5, "b69470")
        c.rect(x+4, side+1, w-10, 1, "dbb687")
    c.rect(x+2, y+3, w, h, "4d524d")
    c.rect(x, y, w, h, "946d53")
    for row in range(y+1, y+h-2, 5):
        c.rect(x+1, row, w-3, 4, "c39b73")
        c.rect(x+2, row, w-6, 1, "dfbb8b")
    c.rect(x+23, y-1, 16, h+2, "cf7774")
    for row in range(y, y+h, 4):
        for col in range(x+23+(row-y)//4%2*4, x+38, 8):
            c.rect(col, row, 4, 4, "f5c1a1")
    c.rect(x+24, y+4, 14, 11, "edc894")
    c.polygon([(x+26, y+5), (x+35, y+5), (x+32, y+13)], "c85c52")
    c.polygon([(x+27, y+5), (x+34, y+5), (x+32, y+11)], "efb066")
    for col in (x+8, x+47):
        c.rect(col, y+5, 5, 6, "566970")
        c.rect(col, y+5, 5, 2, "e5e2bf")
    c.rect(x+11, y+13, 8, 4, "e0d8ba")
    c.rect(x+1, y-17, 15, 10, "474951")
    c.rect(x+2, y-17, 13, 6, "81a5a6")
    c.rect(x+6, y-15, 5, 2, "c0e2c9")

    x, y, w, h = scene["blanket"]
    c.rect(x+2, y+3, w, h, "435c52")
    c.rect(x, y, w, h, "773f5a")
    c.rect(x+2, y+2, w-4, h-4, "d88b97")
    for row in range(y+2, y+h-5, 5):
        c.rect(x+2, row, w-4, 2, "ecc2af")
    for col in range(x+2, x+w-4, 6):
        c.rect(col, y+2, 2, h-4, "ad667c")
    c.rect(x+7, y+8, 21, 15, "694957")
    c.rect(x+9, y+9, 17, 12, "cfaa7f")
    for strip in range(x+11, x+25, 3):
        c.rect(strip, y+10, 1, 10, "e5c291")
    c.rect(x+33, y+6, 10, 7, "ede0b5")
    c.rect(x+35, y+7, 5, 3, "759185")

    x, y, w, h = scene["splitStation"]
    c.rect(x+2, y+3, w, h, "435951")
    c.rect(x, y, w, h, "4b5261")
    c.rect(x+2, y+2, w-4, h-6, "777f86")
    c.rect(x+5, y+3, 15, 9, "314249")
    for row in range(y+5, y+11, 2):
        c.rect(x+7, row, 9+(row-y)%3, 1, "8bd4bb")
    c.rect(x+2, y+h-4, w-4, 2, "af9275")

    x, y, w, h = scene["toolCase"]
    c.rect(x-6, y-6, w+12, h+13, "617d6c")
    c.rect(x-4, y-4, w+8, h+9, "789580")
    c.rect(x, y, w, h, "36454e")
    c.rect(x+2, y+2, w-4, h-6, "596e6e")
    c.rect(x+4, y+h-3, 4, 2, "d1a675")
    for col in (x+w-9, x+w-5):
        c.circle(col, y+6, 2, "d6be90")


def north_practice_path(c, world):
    x, y = world["parkAfterglow"]
    street_art.lawn(c, (x-46, y-96, 69, 216), 781, beds=False)
    street_art.path(c, [(x-19, y+115), (x-24, y+67), (x, y), (x-5, y-42), (x-17, y-92)], 17)
    for i, (px, py) in enumerate(((x-29, y-53), (x+11, y-24), (x-36, y+40), (x+11, y+61), (x-34, y+104))):
        c.circle(px, py+4, 10, "576b60")
        c.circle(px, py+1, 6, "7a9384")
        c.rect(px-2, py-9, 4, 12, "4b5260")
        c.rect(px-5, py-11, 10, 4, ("a9ded0", "c0b3db")[i%2])
    c.circle(x, y, 14, "2d4745")
    c.circle(x, y, 12, "9fbdb0")
    c.circle(x, y, 9, "4c6962")
    c.text(x-5, y-3, "FP", "d2efcf")
    banner(c, x-44, y+46, "AFTERGLOW", "bdd9bd")


def draw(c, world):
    x, y, w, h = world["redditGrounds"]
    street_art.lawn(c, (x, y, w, h), 112, beds=False)
    right, bottom = x+w, y+h
    px, py = world["redditPark"]
    fx, fy = world["parkFlightPad"]
    nx, ny = world["parkPlayground"]
    bx, by = world["parkBuildBench"]
    mx, my = world["parkMotionDemo"]
    routes = [
        [(x-15, py+32), (x+34, py+24), (px, py), (px+74, py-32),
         (fx-19, fy+57), (nx+3, ny+64), (nx+3, bottom+26)],
        [(px, bottom+28), (px-14, bottom-25), (px, py), (px+16, py-60),
         (px+23, y+132), (px+24, y-18)],
        [(x+11, bottom-19), (px+77, bottom-17), (nx+3, ny+63), (right+14, ny+34)],
        [(px+10, py-61), (px+81, py-50), (fx, fy+9)],
        [(px-14, bottom-25), (bx-37, by+31), (bx, by)],
        [(fx-19, fy+57), (mx-38, my-11), (mx, my), (right+11, my-7)],
    ]
    for route in routes:
        street_art.path(c, route, 22)
    gateposts(c, nx+4, bottom+8)
    gateposts(c, x+18, py+24)
    gateposts(c, px+23, y+5)

    picnic(c, world["parkPicnic"])
    fountain_x, fountain_y = x+75, y+77
    for ring, fill in ((39, "455e55"), (33, "aaab95"), (29, "618e91"), (21, "46747e"), (9, "83aaa3")):
        c.circle(fountain_x, fountain_y, ring, fill)
    c.line(fountain_x-16, fountain_y+8, fountain_x+18, fountain_y+6, "94b7ac", 2)
    c.line(fountain_x, fountain_y-13, fountain_x+11, fountain_y-2, "c2dbbd", 3)
    tx, ty = world["parkFlowChat"]
    bench(c, tx-21, ty+33)

    practice_field(c, world)
    playground(c, nx, ny)
    beginner_stops(c, (bx, by), (mx, my))
    rng = random.Random(482)
    for cx, cy in ((x+14, y+31), (x+148, y+32), (right-16, y+33), (right-18, fy+18),
                   (x+12, py+69), (x+49, bottom-59), (px+105, bottom-49), (nx+108, ny-37), (nx-104, ny-17)):
        for i in range(3):
            street_art.planting(c, cx+rng.randint(-11, 11), cy+rng.randint(-8, 12), rng.randint(7, 16), rng)
    north_practice_path(c, world)
