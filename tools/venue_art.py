"""Paint pit equipment, street furniture, and context around event entrances."""

from brands import mark
from beer_art import patio
from campaign_art import tents
from outskirts_art import banner


def case(c, x, y, paint, open_lid=False):
    c.rect(x+2, y+2, 28, 15, "393743")
    c.rect(x, y, 26, 14, "2d3442")
    c.rect(x+2, y+2, 22, 8, paint)
    c.rect(x+4, y+3, 18, 4, "383b48" if open_lid else paint)
    c.rect(x+4, y+10, 5, 2, "c6ad83")
    c.rect(x+17, y+10, 5, 2, "c6ad83")
    c.rect(x+9, y+13, 8, 2, "5c5f66")


def worktable(c, x, y, paint, gear):
    c.rect(x+3, y+3, 55, 23, "43444c")
    c.rect(x, y, 54, 22, "3b424b")
    c.rect(x+2, y+2, 50, 17, "b09678")
    c.rect(x+4, y+4, 32, 13, paint)
    c.rect(x+2, y+18, 50, 2, "6f6862")
    if gear == "radio":
        c.rect(x+10, y+6, 16, 8, "263441")
        c.rect(x+12, y+3, 2, 5, "d2bba3")
        c.rect(x+21, y+3, 2, 5, "d2bba3")
        c.rect(x+16, y+9, 5, 2, "77cbd3")
    elif gear == "solder":
        c.rect(x+8, y+6, 16, 8, "36474f")
        c.rect(x+11, y+8, 8, 3, "edbd7e")
        c.line(x+29, y+5, x+21, y+15, "d9d0bb", 2)
    else:
        for offset in (7, 16, 25):
            c.rect(x+offset, y+5, 5, 10, "d08876")
            c.rect(x+offset+1, y+5, 3, 4, "e6c186")
    c.line(x+40, y+7, x+45, y+13, "61545a", 2)
    c.line(x+49, y+7, x+44, y+13, "705861", 2)


def cones(c, x, y, count, step=13):
    for i in range(count):
        px = x+i*step
        c.rect(px-4, y+1, 9, 5, "53515c")
        c.polygon([(px, y-6), (px+4, y+3), (px-4, y+3)], "e29368")
        c.rect(px-2, y-1, 5, 2, "ffe0b4")


def timetables(c, x, y, title, paint):
    banner(c, x, y, title, paint)
    c.rect(x+2, y+14, 9, 4, "595860")
    c.rect(x+len(title)*6-3, y+14, 9, 4, "595860")


def pits(c, x, y, title, paint, shade, gear, logo=None):
    c.rect(x-12, y-10, 142, 77, "464b50")
    c.rect(x-9, y-7, 136, 71, "77726b")
    c.rect(x-7, y-5, 132, 67, "676267")
    for xx in range(x-6, x+125, 15):
        c.rect(xx, y+60, 8, 2, "aa9889")
    tents(c, x+6, y, shade, paint)
    worktable(c, x+65, y+8, shade, gear)
    case(c, x+66, y+35, paint)
    case(c, x+96, y+35, shade, True)
    if logo:
        mark(c, logo, x+26, y+14, 23, shade)
    timetables(c, x, y+43, title, paint)


def racks(c, x, y, paint):
    c.rect(x-2, y+4, 45, 15, "59575d")
    for offset in (2, 14, 26, 38):
        c.line(x+offset, y+11, x+offset, y, "656770", 3)
        c.line(x+offset, y, x+offset+5, y, paint, 2)
        c.line(x+offset+5, y, x+offset+5, y+10, paint, 2)


def tiedown(c, x, y, paint):
    c.rect(x-39, y-25, 77, 50, "5b6666")
    for dx in (-28, 27):
        c.circle(x+dx, y+11, 4, "b3a48b")
        c.line(x+dx, y+11, x+dx//3, y+2, "9a8d79")
    c.polygon([(x, y-15), (x+8, y+5), (x+34, y+12), (x+27, y+18),
               (x+8, y+9), (x, y+22), (x-8, y+9), (x-27, y+18), (x-34, y+13), (x-8, y+5)], "414851")
    c.line(x-28, y+10, x+31, y+10, paint, 5)
    c.line(x, y-16, x, y+16, "e3d3ab", 4)
    c.line(x-9, y+18, x+8, y+18, paint, 3)
    c.rect(x-5, y-12, 10, 4, "454456")


def scale_yard(c, x, y):
    c.rect(x, y, 91, 42, "786858")
    c.rect(x+2, y+3, 87, 36, "b09879")
    c.line(x+4, y+31, x+39, y+31, "7d7569", 6)
    c.line(x+39, y+31, x+88, y+24, "7d7569", 6)
    for dx, dy, hue in ((13, 10, "9b685d"), (33, 7, "597b73"), (68, 11, "947f60")):
        c.rect(x+dx, y+dy, 12, 11, "6f6260")
        c.rect(x+dx-1, y+dy-2, 14, 8, hue)
        c.rect(x+dx+5, y+dy+5, 3, 4, "e1c49d")
    for dx in range(47, 67, 4):
        c.line(x+dx, y+23, x+dx+2, y+34, "61504a", 2)
    for offset in (0, 5):
        c.line(x+44, y+26+offset, x+70, y+22+offset, "e0cf9c")


def sidewalk(c, world):
    x, y = world["shop"]
    racks(c, x+52, y-10, "c5a9d4")
    case(c, x-73, y-10, "895b98", True)
    x, y = world["beerGoggles"]
    for offset in (-53, 48):
        c.rect(x+offset-16, y-2, 32, 15, "514252")
        c.rect(x+offset-14, y-4, 28, 13, "a27b84")
        for leaf in (-9, -4, 4, 9):
            c.circle(x+offset+leaf, y, 4, "637e68")
            c.circle(x+offset+leaf, y-2, 2, "92ab78")
        c.rect(x+offset-12, y+7, 24, 2, "dd86ad")
    racks(c, x+38, y+19, "8bdad8")
    patio(c, world["beerPatio"])
    x, y = world["megaMall"]
    ox = x+131
    c.rect(ox, y-7, 33, 27, "93656a")
    c.rect(ox+2, y-5, 29, 22, "bd7f80")
    for col in (5, 15, 24):
        c.rect(ox+col, y-2, 7, 16, "59606b")
        c.rect(ox+col+1, y+1, 5, 7, "c8c1b7")
    mark(c, "mall", ox+17, y+28, 16, "846067")
    x, y = world["parkFlightPad"]
    worktable(c, x-72, y+49, "789a79", "radio")
    case(c, x-12, y+49, "ce9e77")
    x, y = world["floodwayHarbor"]
    for dx, dy in ((-105, 76), (-91, 91), (116, 65)):
        c.rect(x+dx, y+dy, 23, 17, "56565c")
        for plank in range(0, 23, 4):
            c.rect(x+dx+plank, y+dy, 2, 14, "b78e68")
    cones(c, x+69, y+71, 3, 14)
    # Keep the floodworks equipment clear of the travel lane and flight pads.
    for dx in (-547, 317):
        base, curb = x+dx, y+161
        c.rect(base-4, curb-4, 88, 29, "4b515c")
        c.rect(base, curb, 80, 21, "77777d")
        c.line(base+2, curb+11, base+77, curb+11, "b0a58d", 7)
        c.line(base+2, curb+7, base+77, curb+7, "c2b59d", 2)
        for joint in (17, 41, 65):
            c.rect(base+joint, curb+4, 4, 13, "61626a")
            c.circle(base+joint+2, curb+7, 1, "d2c4a4")
        c.rect(base+34, curb-10, 17, 12, "475264")
        c.circle(base+42, curb-5, 4, "d39272")
        c.circle(base+42, curb-5, 1, "613e44")
    timetables(c, x-549, y+126, "FLOOD CONTROL", "c7dcc9")
    for dx in (-38, 19, 94):
        base, curb = x+dx, y+192
        c.rect(base, curb, 20, 5, "5b6871")
        c.rect(base+1, curb-2, 3, 4, "d29c79")
        c.rect(base+16, curb-2, 3, 4, "d29c79")
        c.line(base+4, curb, base+15, curb, "b9cbd0", 2)


def venues(c, world):
    for x, y, name, paint, shade, gear, logo in (
        (2919, 1482, "PIT TABLES", "dccf9c", "7c9370", "radio", None),
        (6048, 1091, "BLUE BEAST PITS", "a7caff", "4f70a5", "packs", "beast"),
        (4445, 1130, "BASH PITS", "e6ae7d", "947052", "packs", "traxxon"),
        (7987, 1372, "TIMING CREW", "abdcf5", "566f9c", "radio", "fatuba"),
        (5070, 2899, "SCALE INSPECTION", "dbc18e", "ad8859", "radio", None),
        (4460, 524, "FLIGHT LINE", "e9d1a2", "7d997d", "radio", None),
        (7086, 3622, "RANGE TABLES", "d7e2b7", "769379", "radio", None),
        (5550, 2673, "PILOT CHECK-IN", "e8cb92", "9a9166", "packs", None),
        (2269, 2752, "PACK SWAP", "eab5af", "876b92", "solder", None),
        (7451, 889, "TIMING CREW", "f5a4c5", "98679b", "radio", None),
    ):
        pits(c, x, y, name, paint, shade, gear, logo)
    cones(c, 4330, 1350, 6, 16)
    cones(c, 7998, 1535, 7, 17)
    cones(c, 6995, 3571, 5, 17)
    tiedown(c, 4639, 587, "d6b56f")
    tiedown(c, 7330, 3663, "94c7b9")
    scale_yard(c, 5020, 3022)
    worktable(c, 6268, 690, "94779f", "solder")
    case(c, 6343, 689, "d5a078", True)
    case(c, 1021, 3066, "cf989a", True)
    worktable(c, 1061, 3063, "9974ae", "packs")
    case(c, 7140, 978, "ca81a8", True)
    case(c, 7172, 978, "a66f92")


def shop(c, room):
    x, y = room["solderBench"]
    worktable(c, x-36, y-55, "657f72", "solder")
    case(c, x+22, y-51, "bd946e", True)
    worktable(c, x-36, y+24, "85739c", "packs")
    case(c, x+22, y+27, "be8b78")
    case(c, 909, 387, "78739b", True)
    case(c, 942, 390, "64a4a8")
    for offset in range(0, 114, 19):
        c.rect(771+offset, 365, 11, 3, ("86d4d2", "d58ea7", "a6a0e0")[offset//19%3])


def superstore(c, room):
    x, y = room["pad"]
    for sx, sy in ((x-64, y-24), (x+70, y-24), (x+334, y+34)):
        c.rect(sx-13, sy-7, 27, 14, "a49b9b")
        c.rect(sx-11, sy-5, 23, 10, "785963")
        for px in (-7, 0, 7):
            c.rect(sx+px-2, sy-3, 4, 6, "b98a8b")
    for sx in (674, 851):
        for offset in range(0, 43, 8):
            c.rect(sx+offset, 544, 4, 2, "d5bb88")
        c.rect(sx, 546, 44, 1, "998d89")
    for i, y in enumerate((199, 501, 761), 1):
        px = 67
        c.rect(px, y-16, 49, 17, "875b68")
        c.rect(px+2, y-14, 45, 13, "a97175")
        c.text(px+6, y-12, f"AISLE {i}", "f6dfc8", gap=0)
