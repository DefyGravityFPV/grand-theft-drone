"""Pixel scenery for the Beer Goggles bar and its sidewalk patio."""

def plank_floor(c, x, y, w, h, colors):
    for yy in range(y, y+h, 12):
        depth = min(11, y+h-yy)
        c.rect(x, yy, w, depth, colors[(yy-y)//12 % len(colors)])
        c.rect(x, yy, w, 1, colors[0])
        for xx in range(x+23+(yy-y)//12 % 3*18, x+w-4, 73):
            c.rect(xx, yy+1, 1, depth-1, colors[0])


def panel(c, x, y, w, h, ink, trim, face):
    c.rect(x+3, y+5, w, h, "302635")
    c.rect(x, y, w, h, ink)
    c.rect(x+2, y+2, w-4, h-6, face)
    c.rect(x+3, y+2, w-6, 2, trim)
    c.rect(x+2, y+h-4, w-4, 2, trim)


def glass(c, x, y):
    c.rect(x+2, y+3, 8, 9, "514259")
    c.polygon([(x, y), (x+9, y), (x+7, y+11), (x+2, y+11)], "e9d1a5")
    c.rect(x+2, y+3, 6, 6, "c88c55")
    c.rect(x+1, y+1, 7, 3, "fff0c7")
    c.rect(x+3, y+5, 1, 5, "f5c77c")


def taproom(c):
    c.rect(61, 51, 322, 202, "372d40")
    c.rect(65, 56, 314, 213, "56405a")
    c.rect(71, 62, 302, 79, "29263a")
    c.rect(71, 62, 302, 3, "a25a89")
    for x in (315, 324, 333, 342, 351):
        c.rect(x, 86, 4, 29, "694368")
        c.rect(x, 115-(x % 17), 4, x % 17, "d283b3")
    panel(c, 80, 145, 272, 61, "392c42", "ac798b", "765563")
    c.rect(87, 152, 258, 12, "4a3546")
    c.rect(87, 153, 258, 2, "cc91a0")
    for idx, x in enumerate(range(105, 338, 33)):
        ink = ("ad83b9", "e1b28c", "81bebe", "dd8aa4")[idx % 4]
        c.rect(x, 149, 3, 13, "cfbbc3")
        c.rect(x-1, 146, 5, 8, ink)
        c.rect(x, 160, 7, 2, "e3cfcb")
        glass(c, x+8, 176+(idx % 2)*3)
        c.circle(x, 222, 10, "362a38")
        c.circle(x, 220, 7, "a96a70")
        c.rect(x-4, 217, 8, 2, "d99089")


def felt_table(c, x, y, w, h):
    c.rect(x-16, y-14, w+32, h+27, "594051")
    c.rect(x-13, y-11, w+26, h+22, "80606d")
    c.rect(x-10, y-8, w+20, h+16, "644b60")
    panel(c, x, y, w, h, "2e2d3e", "dba17f", "8d5a55")
    c.rect(x+8, y+8, w-16, h-17, "385c58")
    c.rect(x+10, y+10, w-20, h-20, "478a73")
    c.grain(x+10, y+10, w-20, h-20, ("42816d", "4c927b"), 26, 642)
    for px in (x+9, x+w//2, x+w-10):
        for py in (y+9, y+h-10):
            c.circle(px, py, 4, "243541")
            c.rect(px-1, py-1, 2, 1, "161f2e")
    for dx in (32, 51, 100, 119):
        c.rect(x+dx, y+3, 2, 2, "f2d5a1")
        c.rect(x+dx, y+h-5, 2, 2, "f2d5a1")


def jukebox(c, x, y):
    c.rect(x-11, y-8, 62, 74, "48364c")
    c.rect(x-9, y-6, 58, 70, "62465c")
    c.rect(x-7, y-3, 54, 64, "76576a")
    c.rect(x-5, y+54, 50, 3, "ae7696")
    c.rect(x-3, y+14, 43, 41, "44314a")
    silhouette = [(x, y+48), (x, y+12), (x+6, y+2), (x+14, y),
                  (x+24, y), (x+34, y+8), (x+36, y+14), (x+36, y+48)]
    c.polygon([(px+3, py+5) for px, py in silhouette], "302538")
    c.polygon(silhouette, "222638")
    for offset, ink in ((1, "8b4ba5"), (3, "fa84bf"), (5, "78dce4")):
        c.line(x+offset, y+45, x+offset, y+13, ink, 2)
        c.line(x+offset, y+13, x+11, y+offset, ink, 2)
        c.line(x+11, y+offset, x+24, y+offset, ink, 2)
        c.line(x+24, y+offset, x+34-offset, y+13, ink, 2)
        c.line(x+34-offset, y+13, x+34-offset, y+45, ink, 2)
    c.rect(x+8, y+14, 20, 13, "46546e")
    c.rect(x+10, y+16, 16, 6, "b9eee5")
    c.circle(x+18, y+36, 7, "55476a")
    c.circle(x+18, y+36, 5, "272739")
    c.circle(x+18, y+36, 2, "f3ae6e")
    for i, ink in enumerate(("ed747f", "f9be70", "aad47d", "77d9df", "b88ad8")):
        c.rect(x+8+i*4, y+46, 3, 3, ink)


CABINETS = (
    ("c86a93", "ffd2aa", "534161", "f6c369"),
    ("5a8d81", "d7f2c6", "365355", "b0e598"),
    ("477897", "bde8ff", "3a486a", "7ee1f0"),
)


def cabinet(c, x, y, index, brand):
    enamel, ink, sky, neon = brand
    c.rect(x+4, y+5, 63, 78, "322842")
    c.polygon([(x+1, y+9), (x+8, y), (x+57, y), (x+64, y+8),
               (x+64, y+75), (x+60, y+80), (x+4, y+80), (x+1, y+75)], "252537")
    c.rect(x+3, y+8, 2, 69, enamel)
    c.rect(x+60, y+8, 2, 69, enamel)
    c.rect(x+5, y+3, 54, 19, enamel)
    c.rect(x+5, y+2, 54, 2, neon)
    y += 4
    c.rect(x+8, y+20, 49, 36, "171a2b")
    c.rect(x+11, y+23, 43, 28, sky)
    c.rect(x+11, y+38, 43, 13, "30384a")
    for i in range(5):
        c.line(x+11, y+41+i*2, x+53, y+41+i*2, sky)
        c.line(x+32, y+38, x+12+i*10, y+50, sky)
    if index == 0:
        c.circle(x+31, y+36, 7, ink)
        c.circle(x+29, y+33, 3, "fff3da")
        c.line(x+17, y+45, x+24, y+39, neon, 2)
        c.circle(x+45, y+29, 3, "f48d77")
        c.circle(x+43, y+43, 2, neon)
    elif index == 1:
        c.rect(x+39, y+23, 8, 11, "ad6551")
        c.rect(x+39, y+44, 8, 7, "ad6551")
        c.rect(x+37, y+33, 12, 2, "e08b5d")
        c.rect(x+37, y+43, 12, 2, "e08b5d")
        c.rect(x+19, y+37, 12, 3, neon)
        c.rect(x+23, y+35, 5, 7, ink)
    else:
        c.polygon([(x+14, y+26), (x+37, y+27), (x+39, y+34), (x+51, y+43),
                   (x+37, y+40), (x+25, y+49), (x+29, y+36)], "191b2e")
        c.line(x+15, y+26, x+30, y+35, neon, 2)
        c.circle(x+36, y+33, 2, "ffd47f")
    c.rect(x+9, y+55, 47, 13, "493c55")
    c.rect(x+9, y+55, 47, 2, enamel)
    c.circle(x+20, y+61, 3, "211f30")
    c.rect(x+20, y+56, 1, 5, ink)
    c.circle(x+20, y+56, 2, neon)
    for i in range(3):
        c.circle(x+38+i*5, y+61+i%2, 1, neon)
    c.rect(x+14, y+71, 36, 3, enamel)


def lounge(c, room):
    l, r, t, b = (room[k] for k in ("left", "right", "top", "bottom"))
    c.rect(l-7, t-6, r-l+14, b-t+12, "241e35")
    c.rect(l, t, r-l, b-t, "52424f")
    plank_floor(c, l+4, t+5, r-l-8, b-t-7, ("483746", "5f4952", "624a54", "674d58"))
    c.grain(l+4, t+6, r-l-8, b-t-9, ("72545a", "4d3b4b", "674c59"), 48, 1267)
    c.rect(l+4, t+3, r-l-8, 4, "87506b")
    c.rect(l+5, t+4, r-l-10, 1, "e58bb1")
    taproom(c)

    c.rect(468, 51, 231, 222, "392b45")
    c.rect(472, 57, 223, 211, "68425d")
    c.rect(476, 61, 215, 4, "9d5c89")
    panel(c, 486, 83, 198, 31, "382a43", "ca729d", "593a59")
    panel(c, 530, 153, 119, 53, "3a2c46", "ad7789", "7c5666")
    for x, y in ((551, 161), (586, 170), (618, 160)):
        glass(c, x, y)
    c.rect(493, 136, 174, 6, "392f47")
    for x in range(499, 668, 33):
        c.line(x, 138, x+13, 137, "be7897")

    c.circle(156, 386, 54, "51394d")
    c.circle(156, 382, 51, "756063")
    c.circle(156, 382, 46, "5c4356")
    panel(c, 120, 358, 74, 49, "393142", "aa7d8d", "795863")
    glass(c, 140, 370)
    glass(c, 156, 379)
    glass(c, 173, 368)
    for x in (99, 202):
        panel(c, x, 378, 17, 24, "43334b", "ad7289", "a0667f")
    panel(c, 383, 244, 63, 47, "3c2b41", "d28b96", "835666")
    for idx in range(3):
        x, y = 395+idx*2, 251+idx*9
        c.rect(x, y, 40, 12, "a66a69")
        c.rect(x, y, 39, 8, "f0c68e")
        c.rect(x+2, y+2, 35, 1, "a95860")
        c.rect(x+15, y+4, 9, 2, "aa6364")
    felt_table(c, *room["pool"])
    jukebox(c, *room["jukebox"][:2])
    x, y = room["arcade"]
    c.rect(x-7, y-39, 295, 144, "44314b")
    c.rect(x-4, y-36, 289, 136, "55405e")
    c.rect(x-4, y-36, 289, 2, "a65f98")
    for index, brand in enumerate(CABINETS):
        cabinet(c, x+index*room["cabinetPitch"], y, index, brand)

    x, y = room["entry"]
    c.rect(x-83, y-30, 166, 17, "433149")
    c.rect(x-38, b-28, 76, 31, "303843")
    c.rect(x-35, b-11, 70, 5, "91d6ba")


def patio(c, rect):
    x, y, w, h = rect
    c.rect(x+3, y+5, w+1, h, "504153")
    c.rect(x, y, w, h, "737168")
    c.rect(x+3, y+3, w-6, h-6, "795764")
    plank_floor(c, x+5, y+5, w-10, h-10, ("5b444f", "926976", "886675", "846370"))
    for px in range(x+8, x+w-6, 19):
        c.rect(px, y+4, 3, 7, "dfb698")
        if px < x+30 or px > x+w-32:
            c.rect(px, y+h-10, 3, 7, "dfb698")
    c.rect(x+5, y+4, w-10, 2, "c69d90")
    c.rect(x+5, y+5, 2, h-7, "b6978b")
    c.rect(x+w-8, y+5, 2, h-7, "b6978b")
    for i, (px, py) in enumerate(((x+29, y+30), (x+83, y+52), (x+36, y+90))):
        c.circle(px+3, py+4, 16, "5c414e")
        for dx, dy in ((-20, 0), (20, 0), (0, 20)):
            c.circle(px+dx, py+dy, 6, "4d3d53")
            c.rect(px+dx-3, py+dy-3, 7, 2, "d397a3")
        c.circle(px, py, 13, "64465b")
        c.circle(px, py-1, 11, ("99758a", "a86e81", "a48183")[i])
        c.rect(px-5, py-3, 10, 2, "dba2a8")
        glass(c, px-2, py-6)
    for i in range(13):
        px, py = x+10+i*8, y+17+min(i, 12-i)
        c.line(px-7, py, px, py, "3b3049")
        c.circle(px, py+2, 2, ("ffcd93", "80dcd7", "ef91cb")[i % 3])
    for px, py in ((x+15, y+h-27), (x+w-15, y+h-27), (x+w-13, y+17)):
        c.rect(px-6, py+2, 14, 8, "4e3a4e")
        c.rect(px-5, py+4, 12, 5, "c48387")
        for dx, dy in ((-3, 0), (0, -3), (4, -1)):
            c.circle(px+dx, py+dy, 4, "729477")
            c.rect(px+dx, py+dy-2, 2, 2, "acbd86")
