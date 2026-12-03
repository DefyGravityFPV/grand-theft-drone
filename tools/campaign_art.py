"""Bake the flight club, festival, and campaign venues into the city tiles."""

import random

from outskirts_art import band, banner, dirt_line, race_lane


def route(c, points, width, fill):
    band(c, points, width+5, "343e45")
    band(c, points, width, fill)


def pad(c, x, y, text, hue, label_offset=(-25, 24), label_scale=1):
    c.circle(x, y, 21, "303941")
    c.circle(x, y, 18, hue)
    c.circle(x, y, 15, "343e45")
    c.line(x-7, y, x+7, y, hue, 2)
    c.line(x, y-7, x, y+7, hue, 2)
    banner(c, x+label_offset[0], y+label_offset[1], text, hue, label_scale)


def tents(c, x, y, hue, accent):
    c.polygon([(x, y), (x+45, y), (x+55, y+26), (x-9, y+26)], "2f3542")
    for i in range(5):
        c.polygon([(x+i*9, y+2), (x+(i+1)*9, y+2),
                   (x+(i+1)*12-7, y+23), (x+i*12-7, y+23)], hue if i % 2 else accent)
    c.rect(x-5, y+24, 54, 2, "252f3b")
    for foot in (x-4, x+47):
        c.rect(foot, y+26, 3, 12, "9d9380")


def benches(c, x, y, rows):
    for row in range(rows):
        top = y+row*13
        c.rect(x, top, 57, 9, "323841")
        c.rect(x+2, top, 52, 3, "ae9573")
        for seat in range(4):
            c.rect(x+seat*13+1, top+4, 4, 5, "6c6470")


def golf_course(c, world):
    x, y, w, h = world["golfGrounds"]
    c.rect(x, y, w, h, "49654e")
    c.grain(x+1, y+1, w-2, h-2, ["546f50", "4b654b", "597455"], 46, 377)
    gates = world["expansionCourses"]["foxRun"]
    loop = dirt_line(gates)
    band(c, loop, 109, "586f4e")
    band(c, loop, 73, "697e52")
    for gx, gy in ((5698, 2709), (6045, 2752), (6359, 2635), (6310, 2465), (6110, 2422), (5788, 2521)):
        c.circle(gx, gy, 32, "7b8858")
        c.circle(gx+4, gy-2, 25, "899968")
        c.rect(gx+2, gy-13, 2, 17, "e5daba")
        c.polygon([(gx+4, gy-13), (gx+17, gy-9), (gx+4, gy-6)], "dd747c")
        c.circle(gx+2, gy+5, 2, "414f40")
    for sx, sy in ((5654, 2664), (5994, 2710), (6251, 2675), (6358, 2504), (6060, 2485), (5660, 2519)):
        for dx, radius in ((0, 24), (19, 16), (-15, 19)):
            c.circle(sx+dx, sy+1, radius, "9a895e")
            c.circle(sx+dx, sy-1, radius-3, "c2a971")
        c.line(sx-18, sy, sx+19, sy-2, "d5bd83")
    for px, py, radius in ((5776, 2594, 43), (6110, 2609, 56)):
        c.circle(px, py, radius+7, "697854")
        c.circle(px, py, radius, "476d76")
        c.line(px-radius+12, py+8, px+radius-12, py+5, "689191")
        c.line(px-radius+19, py-10, px+radius-9, py-12, "527b82")
    race_lane(c, gates, 44, "627951", "879961", "72885b", "a1b184", "dbd2a2", pitch=192)
    banner(c, 5531, 2792, "FOX RUN OPEN", "e8d8ad", 2)


def ground(c, world):
    for key, fill, shades in (
        ("creator", "555763", ["5e6069", "5a5662", "464c57"]),
        ("orchard", "526956", ["677955", "4b6353", "687359"]),
        ("freight", "535660", ["5c5a62", "625b5a", "4c515b"]),
        ("alder", "596b52", ["617956", "4f6655", "65745a"]),
        ("jam", "5d6268", ["62666f", "595962", "74706b"]),
        ("dome", "514955", ["66515b", "5a4959", "4a4752"]),
    ):
        x, y, w, h = world["campaignAreas"][key]
        c.rect(x, y, w, h, fill)
        c.grain(x+2, y+2, w-4, h-4, shades, 99, x)


def scenery(c, world):
    courses = world["expansionCourses"]
    rng = random.Random(939)
    route(c, world["followRoutes"]["creatorPad"], 62, "666571")
    route(c, world["followRoutes"]["ghostVan"], 39, "636471")
    golf_course(c, world)
    for key, width, color, edge, verge, arrow in (
        ("alderQualifier", 58, "6f8259", "8b986d", "50694f", "a4ae84"),
        ("alderFinal", 41, "798660", "a69d74", "566c53", "c4bc8c"),
        ("whoopJam", 39, "6f7287", "ad857c", "4f545f", "dbb7a2"),
        ("jbInvitational", 39, "869a68", "a4ad7a", "657f56", "d5ddad"),
    ):
        race_lane(c, courses[key], width, verge, edge, color, arrow, "ebd7ac", pitch=168)
    for x, y, text, hue in (
        (*world["creatorPad"], "CUTAWAY STUDIO", "80dcd3"),
        (*world["whoopJam"], "MAIN COURSE", "f2bf77"),
        (*world["domeHeat"], "THUNDERDOME", "f5849c"),
        (*world["domeSemi"], "CATWALK", "e9a1ce"),
        (*world["domeFinal"], "FINALS", "ffbe8e"),
        (*world["alderQualifier"], "QUALIFY", "bcdf93"),
        (*world["ghostVan"], "DEPOT PULLOUT", "c0a6cb"),
        (*world["hotBench"], "NORTH RAMP", "dc9a7b"),
        (*world["skateReel"], "SKATE SHOOT", "c0a6ef"),
        (*world["creekReel"], "CREEK OVERLOOK", "a7e3d1"),
    ):
        pad(c, x, y, text, hue)
    pad(c, *world["alderFinal"], "LAST PACK CUP", "e9c172", (52, 19))
    pad(c, *world["jbInvitational"], "JB INVITATIONAL", "c4e497", (26, -44), 2)
    c.polygon([(6219, 670), (6313, 660), (6326, 714), (6211, 723)], "688059")
    c.grain(6225, 680, 87, 32, ["779166", "627652", "8d9469"], 36, 939)
    banner(c, 6219, 644, "INVITATIONAL PITS", "d6e5af")
    banner(c, 699, 2945, "PROPSTOCK", "efacce", 2)
    banner(c, 1000, 3027, "ONE MORE PACK", "f3d094")

    for x, y, hue, accent in (
        (1897, 2850, "9b6d78", "e0b6a5"), (2060, 2870, "58736e", "a5bd8e"),
        (2265, 2904, "916b6e", "d9a86f"), (2399, 2820, "665c80", "bd96b6"),
        (6227, 674, "526d64", "b4c388"),
        (790, 3100, "bb779d", "f0c67a"), (1085, 3003, "9c6ab2", "b5e4bf"),
    ):
        tents(c, x, y, hue, accent)
    for x, y in ((1781, 2861), (1966, 2890), (2210, 2884), (2188, 2986), (2399, 2872),
                 (6260, 707), (6561, 779), (7296, 960), (7410, 985), (1025, 2949)):
        benches(c, x, y, 2)
    banner(c, 1759, 2740, "LIPO WHOOP JAM", "f2c885", 2)
    banner(c, 1760, 2899, "BENT PROPS / FREE ADVICE", "c7b5c1")
    banner(c, 2100, 2881, "SWAP & REPAIR", "95d1aa")
    banner(c, 2307, 2961, "FOOD", "efb382")
    banner(c, 7970, 871, "ORCHARD CUT", "bdd98d")
    for x in range(8169, 8820, 83):
        for y in range(499, 1120, 73):
            c.circle(x+2, y+2, 12, "435449")
            c.circle(x, y, 9, rng.choice(["72815b", "657856", "75845d"]))
            c.circle(x-2, y-2, 3, "a59361")
    for x in (6566, 7572):
        for y in range(493, 1002, 48):
            c.rect(x-3, y, 7, 7, "b19b96")
            c.rect(x-1, y-2, 3, 5, "e5b0a7")
    for x, y in ((6730, 695), (7094, 718), (7058, 586), (7484, 652), (7278, 725)):
        for offset in (-43, 43):
            c.rect(x+offset-8, y-10, 16, 21, "383743")
            c.rect(x+offset-5, y-9, 10, 14, "746274")
            c.rect(x+offset-5, y-10, 10, 3, "e2a78f")
    banner(c, 7248, 990, "TWO PILOTS. ONE WINNER.", "f499ab")
