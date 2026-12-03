"""Glass frontage and lobby artwork for the DJX headquarters."""

import brands


def plaza(c, world):
    x, y = world["djxHq"]
    c.rect(x-189, y-27, 378, 60, "697981")
    c.rect(x-177, y-27, 354, 56, "b8c5c8")
    for offset in range(-160, 180, 22):
        c.line(x+offset, y-27, x+offset, y+28, "9cabb0")
    c.rect(x-43, y-27, 86, 50, "779da9")
    c.rect(x-43, y-26, 2, 48, "c1f5f4")
    c.rect(x+41, y-26, 2, 48, "c1f5f4")
    for offset in (-128, 128):
        c.rect(x+offset-34, y-16, 68, 16, "445762")
        c.rect(x+offset-31, y-15, 62, 11, "648979")
        for planter in range(-24, 26, 10):
            c.circle(x+offset+planter, y-11, 4, "83af9b")
    x, y = world["djxDemoBlock"]
    c.rect(x-42, y-31, 152, 63, "a0aeb6")
    for offset in range(-39, 111, 19):
        c.line(x+offset, y-28, x+offset, y+28, "889ca5")
    c.rect(x-39, y-26, 145, 13, "2d4b61")
    c.text(x-27, y-23, "DJX MAVIX 8K DEMOS", "cbf2f3")


def sign(Canvas):
    c = Canvas(112, 21, "182d41")
    c.rect(0, 0, 112, 2, "b9eff3")
    c.rect(0, 19, 112, 2, "72becb")
    c.text(5, 4, "DJX", "f0fbfb", 2)
    c.text(47, 7, "AIR SYSTEMS", "a5d9e9")
    return c


def lobby(c, room):
    l, r, t, b = (room[k] for k in ("left", "right", "top", "bottom"))
    c.rect(l-5, t-5, r-l+10, b-t+10, "172639")
    c.rect(l, t, r-l, b-t, "a1b2b9")
    for y in range(t+4, b-4, 24):
        for x in range(l+4, r-4, 32):
            hue = ("c4ced0", "bac7c9", "ccd6d7")[(x//32+2*y//24)%3]
            c.rect(x, y, min(31, r-x), min(23, b-y), hue)
    c.rect(l, t, r-l, 105, "223b53")
    for x in range(l+8, r-28, 30):
        c.rect(x, t+8, 28, 66, "477892")
        c.polygon([(x, t+8), (x+26, t+8), (x+12, t+74), (x, t+74)], "568ca1")
        c.rect(x, t+81, 28, 5, "244a61")
    c.rect(180, 29, 216, 43, "152b3e")
    c.text(205, 39, "DJX", "f3faf6", 3)
    c.text(277, 45, "AIR SYSTEMS", "a9dde6", 1)
    c.rect(180, 70, 216, 2, "89d6e3")

    for x, text in ((62, "STAFF ONLY"), (420, "ACCESS DENIED")):
        c.rect(x, 78, 90, 49, "173044")
        c.rect(x+5, 83, 80, 30, "57798d")
        c.rect(x+45, 83, 2, 30, "263f52")
        c.rect(x+7, 115, 4, 4, "ef757b")
        c.text(x+14, 114, text, "fbc2bd", 1, 0)
    y = 145
    c.rect(220, y+21, 136, 3, "819ca6")
    c.rect(224, y, 128, 20, "1b3850")
    c.rect(224, y, 128, 4, "b5edf1")
    for x in (236, 337):
        c.rect(x, y-6, 7, 5, "759fae")
        c.rect(x, y-6, 7, 1, "cbfbfb")
    for x in range(l+4, r-16, 29):
        if x < 205 or x > 362:
            c.rect(x, 130, 22, 13, "2b4e63")
            c.rect(x+4, 131, 14, 2, "e3f5f2")
    for x, name in ((69, "MAVIX"), (427, "AUTOFLY")):
        c.rect(x+2, 195, 81, 49, "698494")
        c.rect(x, 192, 79, 48, "24455b")
        c.rect(x+1, 193, 77, 2, "a0e7eb")
        brands.mark(c, "mavix", x+39, 211, 25, "24455b")
        c.text(x+(79-len(name)*6)//2, 228, name, "e6f4f5")
    x, y = room["entry"]
    c.rect(x-31, 169, 62, y-160, "8da3ad")
    c.rect(x-26, 170, 52, y-161, "9db3bb")
    for dx in (-30, 29):
        c.rect(x+dx, 171, 2, y-173, "d2eff0")
    c.rect(x+31, 269, 231, 2, "81a9b8")
    c.rect(x+31, 270, 231, 1, "bce3e6")
    c.rect(x-52, y-22, 104, 46, "41667a")
    c.rect(x-49, y-20, 98, 2, "8bdeea")
    c.text(x-11, y+7, "EXIT", "e8f9f3")
    autopilot_theater(c, room)


def autopilot_theater(c, room):
    c.rect(552, 30, 367, 93, "152e45")
    for i in range(3):
        x = 566+i*118
        c.rect(x, 42, 109, 66, "213e57")
        for row in range(0, 50, 8):
            c.line(x+5, 50+row, x+103, 50+row, "2e5b72")
        for col in range(0, 95, 14):
            c.line(x+7+col, 47, x+7+col, 103, "2e5b72")
        c.line(x+11, 92-i*4, x+39, 74+i*3, "58b8c9")
        c.line(x+39, 74+i*3, x+65, 82-i*5, "59cdcf")
        c.line(x+65, 82-i*5, x+96, 61+i*4, "9bf4df")
        for dx, dy in ((11, 92-i*4), (39, 74+i*3), (65, 82-i*5), (96, 61+i*4)):
            c.rect(x+dx-2, dy-2, 4, 4, "bcf9f0")
    c.rect(552, 119, 367, 27, "10283e")
    c.rect(552, 119, 367, 2, "8fdef0")
    c.rect(565, 146, 354, 126, "43758b")
    c.rect(569, 148, 346, 120, "213e58")
    for x in range(577, 914, 18):
        c.line(x, 151, x, 265, "2d546c")
    for y in range(154, 268, 16):
        c.line(573, y, 912, y, "335f75")
    c.polygon([(572, 157), (612, 150), (732, 150), (588, 268), (570, 268)], "315975")
    c.polygon([(827, 150), (882, 150), (911, 153), (805, 268), (751, 268)], "2e516d")
    for lane, route in enumerate(room["demoRoutes"]):
        for a, b in zip(route, route[1:]+route[:1]):
            c.line(a[0], a[1], b[0], b[1], ("408197", "397c95", "426f9b")[lane])
        x, y = route[0][:2]
        c.circle(x, y, 17, "162d4c")
        c.circle(x, y, 14, "72d4e0")
        c.circle(x, y, 11, "365b78")
        c.text(x-2, y-3, str(lane+1), "deffff")
    for x, y, color in ((683, 194, "507da6"), (783, 193, "5fb0bf"), (880, 196, "6f86ba")):
        c.circle(x+3, y+5, 15, "1c3451")
        c.polygon([(x-13, y), (x-13, y-25), (x, y-33), (x+13, y-25), (x+13, y)], color)
        c.polygon([(x-13, y-25), (x, y-33), (x+13, y-25), (x, y-17)], "b5eff6")
        c.line(x, y-17, x, y, "94e5f3")
        c.line(x-13, y-25, x-13, y, "b1f2ee")
        c.rect(x-11, y-14, 22, 2, "d7ffff")
    c.rect(565, 270, 354, 3, "c7f3fb")
    c.rect(565, 273, 354, 6, "8ba3af")
    c.rect(567, 297, 350, 2, "dceaf1")
    c.rect(552, 314, 372, 20, "456781")
    c.rect(560, 315, 360, 2, "8ed3e5")
    for x in (615, 740, 865):
        c.line(x-14, 329, x+14, 329, "7498ab")
        c.polygon([(x-5, 325), (x, 320), (x+5, 325)], "afdce7")
