"""Original storefront marks, pit livery, and Red Tag merchandise."""

RED = "de374c"
CREAM = "fae6cf"
PURPLE = "ba83ff"
GOLD = "fac356"
NAVY = "273246"
BEAST_BLUE = "4f92e0"
PLACARDS = {
    "tapes", "slice", "shop", "momo", "noods", "wash", "mall",
    "print", "cutaway", "studio", "jam", "dome", "finals",
}
RETAIL = {
    "lipo": ("PUFF DADDY LIPOS", "BATTERY SHOP", "f8c680", "4e3a55"),
    "pasta": ("PASTA 3D", "PRINTERS", "ffa263", "403545"),
    "cnc": ("CNC BROS", "CARBON FRAMES", "ade8dc", "304849"),
    "dollar": ("DOLLAR STORE", "EVERYDAY BINS", "cde699", "334e46"),
    "imports": ("MOSTLY DECLARED", "IMPORT/EXPORT", "f0d18f", "544843"),
    "shrink": ("HEAT SHRINK", "WORLD OF TUBING", "e4b6ea", "4f4060"),
    "pawn": ("BENCH TEST", "PAWN & REPAIR", "ffd1ae", "593a45"),
    "beer": ("BEER GOGGLES", "CALIFORNIA IPA", "ffd386", "483248"),
}


def mark(c, name, x, y, width, background=NAVY):
    """Stamp a mark centered on x, y using a 32-pixel design grid."""
    scale = width/32

    def point(px, py):
        return round(x+(px-16)*scale), round(y+(py-16)*scale)

    def poly(points, hue):
        c.polygon([point(px, py) for px, py in points], hue)

    def line(points, hue, thick=2):
        coordinates = [point(px, py) for px, py in points]
        for a, b in zip(coordinates, coordinates[1:]):
            c.line(*a, *b, hue, max(1, round(thick*scale)))

    def block(px, py, w, h, hue):
        a, b = point(px, py)
        c.rect(a, b, max(1, round(w*scale)), max(1, round(h*scale)), hue)

    def circle(px, py, radius, hue):
        c.circle(*point(px, py), max(1, round(radius*scale)), hue)

    if name == "ranger":
        poly([(3, 8), (29, 8), (29, 22), (16, 31), (3, 22)], "386656")
        poly([(6, 10), (10, 3), (13, 11), (20, 11), (24, 3), (27, 13), (25, 23), (16, 28), (8, 23)], "a8a694")
        poly([(7, 14), (25, 14), (23, 20), (17, 17), (10, 21)], "34454b")
        block(10, 15, 3, 2, CREAM)
        block(20, 15, 3, 2, CREAM)
        circle(16, 22, 3, NAVY)
        poly([(5, 11), (10, 7), (12, 2), (21, 2), (24, 8), (29, 11)], "95754e")
        line([(10, 8), (24, 8)], "eece88", 2)
    elif name == "traxxon":
        poly([(2, 22), (9, 5), (30, 5), (23, 12), (16, 12), (11, 26)], "ffb96e")
        line([(19, 18), (29, 18)], CREAM, 3)
        line([(16, 24), (26, 24)], CREAM, 3)
    elif name == "fatuba":
        poly([(2, 19), (12, 8), (30, 8), (24, 15), (14, 15), (8, 22)], "9fdaef")
        poly([(9, 24), (16, 17), (23, 17), (18, 24)], "eefaff")
        line([(18, 27), (25, 20), (30, 20)], "5fa6ca", 2)
    elif name == "axleline":
        line([(4, 20), (8, 15), (12, 15), (16, 8), (23, 8), (27, 15), (30, 15)], "e0ae70", 3)
        line([(3, 24), (29, 24)], "ad8a59", 4)
        for wheel in (7, 25):
            circle(wheel, 24, 6, NAVY)
            circle(wheel, 24, 3, GOLD)
    elif name == "balsa_trainer":
        # The uncovered wing ribs and hardwood nose are visible in the kit cutaway.
        poly([(2, 20), (9, 17), (19, 16), (29, 18), (27, 21), (13, 23), (4, 22)], "583725")
        poly([(3, 19), (8, 17), (19, 16), (27, 18), (25, 20), (12, 22), (4, 21)], "b55b34")
        poly([(6, 19), (3, 12), (6, 12), (11, 18)], "b55b34")
        poly([(9, 16), (13, 9), (25, 11), (20, 17)], "785030")
        poly([(10, 15), (14, 10), (23, 12), (19, 16)], "e6b775")
        for a, b in ((14, 12), (17, 13), (20, 14)):
            line([(a, b-1), (a-2, b+3)], "9a653d", 1)
        line([(29, 13), (29, 23)], "785030", 2)
        line([(13, 22), (11, 25)], "463327", 1)
        line([(19, 21), (21, 25)], "463327", 1)
        circle(10, 26, 2, "463327")
        circle(22, 26, 2, "463327")
    elif name == "wood_props":
        poly([(4, 21), (5, 17), (12, 14), (22, 9), (29, 8), (29, 12),
              (23, 16), (11, 21), (4, 24)], "74472b")
        poly([(4, 20), (7, 17), (14, 16), (23, 10), (29, 8), (27, 12),
              (21, 16), (13, 19), (5, 22)], "cb9657")
        line([(7, 20), (14, 17), (23, 13), (27, 10)], "f2ce87", 1)
        line([(9, 9), (15, 15), (23, 22)], "9b6843", 4)
        line([(9, 9), (15, 14), (23, 21)], "e0a966", 2)
        circle(16, 16, 4, "855434")
        circle(16, 16, 2, "eec894")
        circle(16, 16, 1, "573b2c")
    elif name == "channel_flags":
        for px, a, hue in ((5, 7, "b9443c"), (11, 4, "cc8b34"), (17, 7, "338066"), (23, 4, "3b6493")):
            line([(px, a), (px, 25)], "634c36", 1)
            poly([(px+1, a+1), (px+8, a+3), (px+1, a+6)], hue)
        block(3, 24, 26, 5, "967047")
        line([(4, 25), (28, 25)], "d0a06b", 1)
    elif name == "invert_heli":
        # Show it inverted, with the main shaft and rotor below the cabin.
        line([(13, 13), (27, 11)], "6f89ae", 3)
        poly([(3, 15), (6, 8), (13, 7), (19, 11), (17, 17), (9, 19)], "fb6c9c")
        poly([(4, 14), (7, 9), (13, 8), (15, 12), (8, 14)], "9de8ed")
        line([(7, 17), (13, 17), (17, 14)], "da3f74", 2)
        line([(8, 7), (9, 5), (17, 5)], "8db6d9", 1)
        line([(27, 8), (27, 14)], "9de8ed", 2)
        line([(14, 17), (14, 23)], "c6dfed", 2)
        line([(3, 24), (28, 22)], "9de8ed", 2)
        line([(7, 27), (29, 25)], "625eaf", 1)
    elif name == "wobbly":
        for offset, hue in ((4, "613e65"), (2, "a05d7d"), (0, "f2a4a7")):
            line([(3, 8+offset), (14, 14+offset), (27, 5+offset)], hue, 4)
            line([(5, 25+offset), (16, 15+offset), (28, 24+offset)], hue, 4)
        circle(16, 16, 3, "fff1c1")
    elif name == "luminous":
        for px, py in ((7, 8), (25, 8), (7, 23), (25, 23)):
            circle(px, py, 6, GOLD)
            circle(px, py, 4, "594252")
        poly([(10, 9), (22, 9), (25, 20), (16, 25), (7, 20)], "b78a57")
        circle(16, 17, 6, NAVY)
        circle(17, 16, 3, "a7e0e2")
    elif name in ("props", "antenna", "receiver", "esc", "nightcam", "goggles"):
        if name == "props":
            for shape in ([(16, 16), (6, 5), (4, 12), (11, 18)], [(16, 16), (29, 11), (29, 19), (21, 20)],
                          [(16, 16), (17, 29), (10, 27), (12, 19)]):
                poly(shape, "9be2c0")
            circle(16, 16, 3, CREAM)
        elif name == "antenna":
            line([(16, 28), (16, 14)], GOLD, 3)
            for radius, hue in ((12, "69c2d0"), (8, background), (5, "a3eef0")):
                circle(16, 13, radius, hue)
            circle(16, 13, 2, "f7ce7a")
        elif name == "nightcam":
            block(4, 7, 24, 20, "7684ad")
            circle(16, 17, 8, NAVY)
            circle(16, 17, 5, "61baa9")
            circle(14, 15, 2, CREAM)
        elif name == "goggles":
            poly([(2, 12), (5, 7), (27, 7), (30, 12), (27, 24), (18, 24), (16, 19), (14, 24), (5, 24)], "f3c376")
            block(6, 11, 20, 8, "495d83")
            line([(9, 13), (16, 13)], "b4e7d7")
        elif name == "receiver":
            block(3, 11, 17, 17, "689887")
            block(8, 16, 8, 8, NAVY)
            for pin in (6, 11, 16):
                block(pin, 25, 2, 3, GOLD)
            line([(14, 13), (22, 5), (29, 5)], CREAM)
            block(23, 22, 3, 6, "a3eef0")
            block(28, 17, 3, 11, "a3eef0")
        else:
            block(4, 5, 24, 22, "587e70")
            block(10, 10, 12, 12, NAVY)
            for pin in (9, 15, 21):
                block(pin, 5, 2, 4, GOLD)
                block(pin, 23, 2, 4, GOLD)
            line([(12, 18), (16, 14), (20, 17)], CREAM)
    elif name == "mall":
        poly([(2, 9), (22, 4), (30, 10), (31, 15), (24, 23), (5, 28)], "973548")
        poly([(1, 7), (21, 2), (29, 8), (30, 13), (23, 21), (4, 26)], RED)
        line([(3, 8), (20, 4), (26, 8)], "ff7b7c")
        circle(24, 11, 2, background)
        line([(8, 20), (15, 18)], CREAM, 2)
    elif name == "beast":
        poly([(3, 9), (29, 3), (31, 19), (12, 27)], GOLD)
        poly([(1, 24), (6, 16), (7, 11), (11, 7), (18, 7), (22, 10),
              (27, 7), (30, 7), (28, 12), (30, 17), (26, 21), (20, 21),
              (15, 25), (11, 25), (15, 18), (9, 19), (5, 24)], "275788")
        poly([(8, 12), (12, 8), (18, 8), (23, 12), (27, 13), (28, 17),
              (25, 19), (20, 18), (15, 21), (16, 16), (9, 18)], BEAST_BLUE)
        poly([(21, 12), (26, 9), (30, 7), (28, 13), (25, 14)], CREAM)
        block(22, 15, 2, 2, "203557")
        line([(2, 27), (15, 27), (28, 24)], "7999cc")
    elif name == "shop":
        line([(2, 10), (6, 6), (17, 4), (19, 6), (15, 8), (13, 16), (9, 21),
              (5, 19), (6, 15)], "653ba3", 4)
        line([(2, 10), (6, 6), (17, 4), (19, 6), (15, 8), (13, 16), (9, 21),
              (5, 19), (6, 15)], PURPLE, 2)
        line([(18, 21), (20, 8), (24, 5), (28, 7), (27, 10), (21, 13),
              (26, 13), (29, 16), (26, 19), (18, 21)], PURPLE, 2)
        line([(2, 28), (13, 25), (21, 26), (30, 23)], "edb5ff")
        line([(7, 30), (14, 29), (21, 29)], "9b6fd8", 1)
        line([(28, 4), (31, 4)], CREAM, 1)
        line([(29, 2), (29, 7)], CREAM, 1)
    elif name == "tapes":
        block(3, 7, 26, 17, "739bb2")
        block(5, 9, 22, 9, "354c66")
        for reel in (10, 22):
            circle(reel, 13, 3, "d5ebe7")
            circle(reel, 13, 1, "3f5b78")
        poly([(7, 24), (11, 18), (21, 18), (25, 24)], "d0b381")
    elif name == "slice":
        poly([(2, 8), (10, 4), (23, 6), (29, 12), (9, 28)], "c57a55")
        poly([(4, 10), (12, 7), (23, 8), (26, 12), (10, 25)], "f3bb73")
        for px, py in ((11, 12), (17, 14), (12, 19)):
            circle(px, py, 2, RED)
    elif name == "lipo":
        block(4, 7, 23, 19, "f3bf69")
        block(27, 12, 4, 9, "f3bf69")
        poly([(18, 9), (8, 18), (15, 18), (13, 25), (23, 15), (16, 15)], "794d4f")
    elif name == "pasta":
        line([(4, 28), (4, 5), (28, 5), (28, 28), (4, 28)], "f39755", 3)
        line([(5, 11), (27, 11)], CREAM)
        poly([(12, 10), (20, 10), (20, 14), (16, 18), (12, 14)], "dc744a")
        line([(16, 17), (13, 19), (20, 21), (22, 19), (11, 21), (9, 23),
              (18, 24), (23, 23)], GOLD, 1)
        line([(9, 26), (22, 26)], CREAM, 2)
    elif name == "cnc":
        poly([(1, 9), (11, 9), (16, 13), (22, 9), (31, 9), (31, 14), (22, 17),
              (25, 22), (29, 22), (29, 26), (21, 26), (16, 22), (11, 26),
              (3, 26), (3, 22), (7, 22), (10, 17), (1, 14)], "a5c8c6")
        for px, py in ((5, 12), (27, 12), (7, 24), (25, 24)):
            circle(px, py, 2, background)
        line([(12, 15), (20, 20)], "5f7a81")
    elif name == "dollar":
        circle(16, 16, 13, "8cb670")
        circle(16, 16, 10, "416c58")
        line([(20, 10), (12, 10), (10, 13), (12, 16), (20, 17), (22, 21), (19, 24), (11, 24)], CREAM)
        line([(16, 7), (16, 26)], CREAM)
    elif name == "beer":
        line([(6, 14), (4, 3), (2, 3)], "78e5eb", 2)
        line([(25, 14), (28, 2), (30, 2)], "78e5eb", 2)
        poly([(0, 16), (4, 11), (28, 11), (32, 16), (30, 25), (25, 28),
              (20, 27), (16, 23), (12, 27), (7, 28), (2, 25)], "f98dc5")
        poly([(2, 16), (6, 13), (26, 13), (30, 16), (28, 24), (24, 26),
              (20, 25), (16, 21), (12, 25), (8, 26), (4, 24)], "493253")
        for left in (5, 19):
            block(left, 15, 8, 7, "89e3ec")
            block(left+1, 18, 6, 3, "5477a8")
            line([(left+1, 17), (left+4, 16)], "e1ffff", 1)
        poly([(16, 12), (10, 7), (10, 4), (13, 2), (16, 4), (19, 2), (22, 4), (22, 7)], "ff638d")
        block(12, 4, 2, 1, "ffe3df")
    elif name == "imports":
        block(3, 8, 26, 17, "aa7859")
        for px in (6, 11, 16, 21, 26):
            line([(px, 11), (px, 21)], "5b4a46")
        line([(4, 24), (28, 24)], GOLD)
        line([(21, 19), (25, 23), (31, 16)], "ead5a4", 3)
    elif name == "shrink":
        for px, py, hue in ((10, 12, "d4779f"), (21, 13, "73b9b3"), (15, 22, "b5a2db")):
            circle(px, py, 7, hue)
            circle(px, py, 4, background)
    elif name == "pawn":
        for px in (7, 16, 25):
            circle(px, 8, 3, GOLD)
        line([(8, 15), (23, 15), (21, 25), (11, 25), (8, 15)], CREAM)
        line([(13, 20), (18, 20)], "e99d73")
    elif name == "momo":
        poly([(2, 25), (2, 14), (9, 9), (15, 13), (15, 25)], "d58992")
        poly([(16, 25), (16, 9), (23, 4), (30, 8), (30, 25)], "efaab5")
        for px, py in ((6, 16), (10, 16), (21, 10), (25, 10), (21, 16), (25, 16)):
            block(px, py, 2, 5, background)
    elif name == "noods":
        poly([(2, 14), (30, 14), (27, 21), (21, 25), (10, 25), (5, 21)], "eeaf79")
        line([(11, 11), (25, 4)], CREAM)
        line([(15, 13), (29, 6)], CREAM)
        line([(6, 15), (25, 15)], "824c58")
    elif name == "wash":
        poly([(17, 2), (7, 15), (5, 20), (9, 26), (17, 29), (24, 25), (28, 20), (24, 11)], "77b6d1")
        line([(10, 16), (9, 21), (13, 25)], "e0eecf")
    elif name == "print":
        poly([(5, 3), (21, 3), (28, 10), (28, 28), (5, 28)], "e6d8ba")
        poly([(21, 3), (21, 10), (28, 10)], "b09083")
        for py in (14, 18, 22):
            block(9, py, 14 if py < 22 else 9, 1, "67818b")
    elif name in ("cutaway", "studio"):
        circle(16, 16, 13, "71c1bf")
        poly([(11, 5), (24, 9), (28, 18), (20, 26), (8, 25), (3, 13)], "537584")
        poly([(13, 10), (22, 13), (22, 21), (13, 23), (8, 16)], background)
    elif name in ("jam", "dome", "finals"):
        hue = "dd7298" if name in ("dome", "finals") else "f3c580"
        for px, py in ((8, 8), (24, 8), (8, 24), (24, 24)):
            circle(px, py, 6, hue)
            circle(px, py, 3, background)
        poly([(10, 15), (16, 9), (22, 15), (16, 23)], hue)
    elif name == "cart":
        line([(2, 6), (6, 6), (10, 22), (25, 22), (29, 10), (8, 10)], CREAM, 3)
        circle(11, 26, 2, CREAM)
        circle(24, 26, 2, CREAM)
    elif name == "cafe":
        poly([(7, 10), (23, 10), (22, 23), (10, 24)], CREAM)
        line([(20, 13), (28, 13), (27, 19), (22, 20)], CREAM)
        line([(11, 8), (12, 5), (10, 3)], CREAM)
    elif name == "home":
        poly([(3, 15), (16, 4), (29, 15), (25, 15), (25, 26), (8, 26), (8, 15)], CREAM)
        block(14, 19, 5, 7, background)
    elif name == "grocery":
        circle(12, 17, 7, CREAM)
        circle(21, 17, 7, CREAM)
        line([(15, 8), (19, 5), (24, 5)], "a4c491", 3)
    elif name == "mavix":
        for a, b in ((6, 5), (26, 5), (4, 24), (28, 24)):
            circle(a, b, 4, "778898")
            line([(a-4, b-1), (a+3, b+1)], "b7c8cf")
        poly([(1, 9), (4, 5), (13, 11), (19, 11), (27, 5), (31, 8),
              (21, 17), (28, 24), (25, 28), (17, 22), (13, 22), (5, 28),
              (2, 24), (11, 17)], "303b4a")
        poly([(11, 15), (14, 8), (19, 8), (22, 15), (20, 25), (12, 25)], "708090")
        line([(13, 14), (15, 10), (18, 10)], "dbe3df")
        block(13, 21, 7, 6, "263246")
        circle(17, 24, 2, "71bbb9")
    elif name == "butta":
        for a, b in ((5, 9), (26, 9), (5, 24), (26, 24)):
            circle(a, b, 5, "bc794b")
            circle(a, b-1, 4, GOLD)
            circle(a, b-1, 2, background)
        poly([(7, 11), (24, 8), (25, 22), (9, 25)], "b96d43")
        poly([(7, 10), (21, 6), (24, 17), (9, 22)], "ffe49a")
        poly([(9, 11), (20, 8), (21, 13), (10, 16)], "fff4bf")
        block(9, 17, 4, 3, "835147")
    elif name in ("send5", "swarm35"):
        protected = name == "swarm35"
        frame = "79c7c0" if protected else "ba6c88"
        top = GOLD if protected else "f67895"
        for a, b in ((7, 7), (25, 7), (7, 24), (25, 24)):
            line([(16, 16), (a, b)], NAVY, 5)
            line([(16, 15), (a, b-1)], frame, 3)
        for a, b in ((7, 7), (25, 7), (7, 24), (25, 24)):
            if protected:
                circle(a, b+1, 7, NAVY)
                circle(a, b, 7, frame)
                circle(a, b, 5, background)
            poly([(a-5, b+1), (a+3, b-3), (a+5, b-1), (a-3, b+3)], "b8bbce")
            circle(a, b, 2, CREAM)
        poly([(11, 7), (19, 6), (22, 12), (21, 23), (13, 26), (10, 20)], top)
        line([(13, 10), (19, 9), (20, 16)], CREAM)
        block(12, 19, 8, 5, NAVY)
        circle(16, 22, 2, "83d6d5")
    elif name == "predator":
        poly([(2, 17), (8, 14), (12, 8), (19, 6), (23, 9), (30, 8),
              (31, 15), (27, 21), (7, 26), (2, 23)], "181d24")
        poly([(2, 17), (9, 13), (12, 8), (19, 6), (23, 10), (29, 8),
              (30, 13), (24, 17), (10, 21), (3, 21)], "96ba51")
        poly([(11, 12), (14, 9), (19, 8), (22, 11), (17, 13)], "324539")
        line([(4, 17), (10, 16), (16, 15), (20, 13), (28, 11)], "e4f49d")
        line([(9, 22), (25, 18)], "ad8565", 2)
        for wheel_x, wheel_y in ((7, 23), (25, 18)):
            circle(wheel_x, wheel_y, 6, "181d24")
            line([(wheel_x-4, wheel_y-3), (wheel_x-2, wheel_y-5), (wheel_x+1, wheel_y-5)], "66665d", 1)
            line([(wheel_x+4, wheel_y+2), (wheel_x+2, wheel_y+4)], "66665d", 1)
            circle(wheel_x, wheel_y, 3, "b09c7c")
            circle(wheel_x, wheel_y, 1, "3b3538")
    elif name in ("basher", "crawler", "traxxon_trail", "sprint"):
        high = name in ("crawler", "traxxon_trail")
        shell = {"basher": "eb7d58", "crawler": "8ba8a2", "traxxon_trail": "c7624e", "sprint": "5a9fcc"}[name]
        poly([(2, 21), (2, 17), (8, 15), (11, 8), (21, 8 if high else 11),
              (27, 16), (31, 17), (31, 22)], shell)
        poly([(10, 15), (13, 10), (19, 10), (23, 15)], NAVY)
        line([(4, 16), (9, 15), (25, 16), (30, 17)], CREAM)
        line([(4, 22), (29, 22)], "443840", 3)
        if high:
            line([(10, 7), (13, 5), (23, 5), (25, 8)], "b8c2a8")
        elif name == "sprint":
            line([(3, 13), (7, 13), (7, 18)], "94cdec", 2)
            line([(10, 19), (21, 19), (25, 17)], "e2f5ff", 2)
        for wheel in (7, 25):
            circle(wheel, 23, 6 if high else 5, NAVY)
            circle(wheel, 23, 3, "c49356" if high else "d5b6a1")
            circle(wheel, 23, 1, "fff0d0")
    elif name == "wheel_radio":
        poly([(5, 5), (20, 5), (22, 13), (16, 18), (14, 28), (5, 28), (8, 15), (4, 13)], "4588bb")
        block(6, 7, 12, 6, NAVY)
        block(7, 8, 7, 3, "a5e1d8")
        line([(7, 23), (12, 25)], "d5efff")
        circle(23, 14, 7, NAVY)
        circle(23, 14, 5, "b6c2cb")
        circle(23, 14, 3, NAVY)
    elif name == "stick_radio":
        poly([(3, 8), (29, 8), (31, 17), (27, 26), (20, 26), (17, 22),
              (13, 22), (10, 26), (5, 26), (1, 17)], "91aeb7")
        block(13, 4, 6, 4, "aaa282")
        for a in (9, 23):
            circle(a, 14, 4, NAVY)
            circle(a, 14, 2, CREAM)
        block(12, 17, 8, 4, "486a75")
    elif name == "iflying":
        poly([(2, 6), (16, 13), (30, 3), (24, 23), (16, 29), (12, 23)], "8b355e")
        poly([(2, 6), (17, 10), (30, 3), (24, 15), (15, 19)], "f06883")
        poly([(17, 12), (28, 5), (23, 11), (17, 18)], "fff0ce")
        line([(3, 25), (8, 22)], "eb8b83")
        line([(4, 29), (11, 25)], "eb8b83")
    elif name == "hornet":
        poly([(14, 13), (5, 5), (2, 10), (6, 17), (13, 19)], "79c7c0")
        poly([(18, 13), (27, 4), (31, 10), (26, 17), (19, 19)], "79c7c0")
        poly([(11, 9), (22, 9), (24, 18), (16, 29), (9, 18)], GOLD)
        line([(10, 14), (22, 14)], NAVY, 3)
        line([(11, 20), (20, 20)], NAVY, 2)
        line([(13, 10), (11, 6), (8, 5)], CREAM, 1)
        line([(20, 10), (22, 5), (25, 3)], CREAM, 1)
    elif name == "radioking":
        poly([(2, 7), (10, 12), (16, 3), (22, 12), (30, 7), (26, 23), (6, 23)], "efae58")
        line([(7, 25), (25, 25)], "efae58", 2)
        circle(11, 17, 3, background)
        circle(21, 17, 3, background)
    elif name == "jumpshark":
        poly([(4, 24), (10, 18), (16, 8), (24, 3), (21, 11), (22, 18), (28, 24)], "8ccdbf")
        line([(11, 20), (16, 12), (22, 7)], "e5f2dc")
        line([(2, 25), (9, 24), (17, 26), (25, 24), (31, 25)], "6aa3b6", 2)
        line([(5, 29), (13, 29), (19, 28), (27, 30)], "637b9e")
    elif name in ("firebomb", "puff"):
        if name == "firebomb":
            poly([(15, 2), (20, 9), (23, 7), (28, 18), (24, 24),
                  (10, 25), (4, 19), (6, 11), (12, 13)], "df6049")
            poly([(16, 8), (21, 14), (21, 19), (10, 19), (12, 14)], GOLD)
        poly([(3, 16), (24, 14), (28, 18), (28, 26), (23, 30), (3, 28)], "746281")
        poly([(3, 16), (24, 14), (27, 18), (23, 26), (3, 26)], CREAM)
        if name == "puff":
            circle(14, 18, 7, "9982ac")
            circle(13, 16, 4, "cfb7d0")
        line([(28, 22), (30, 20), (30, 17)], RED)
        line([(27, 25), (30, 25)], NAVY)
    elif name in ("motor", "shriek"):
        circle(16, 16, 13, "81798d")
        circle(16, 14, 12, "e5ac91" if name == "motor" else "87d8c2")
        circle(16, 14, 8, NAVY)
        for a, b in ((16, 8), (22, 12), (20, 20), (12, 20), (10, 12)):
            circle(a, b, 2, "dc8765")
        circle(16, 14, 3, CREAM)
        block(15, 10, 2, 5, "eee4d2")
    elif name in ("charger", "beepmax"):
        poly([(4, 8), (26, 6), (30, 12), (29, 25), (3, 26), (2, 13)], "887d90")
        poly([(4, 8), (26, 6), (30, 11), (27, 22), (3, 24), (2, 13)], "e9af63")
        block(8, 10, 15, 9, NAVY)
        line([(10, 14), (13, 14), (16, 11), (20, 14)], "8ce1c2")
        for a in (9, 23):
            block(a, 21, 4, 3, CREAM)
    elif name in ("smoke", "charge"):
        poly([(16, 2), (29, 6), (27, 21), (16, 29), (5, 21), (3, 6)], "729b8a")
        poly([(16, 4), (26, 8), (24, 19), (16, 26), (8, 19), (6, 8)], CREAM)
        if name == "smoke":
            circle(16, 12, 4, "bd7953")
            block(14, 14, 4, 6, "4a6060")
        else:
            line([(10, 15), (15, 19), (22, 10)], "3b7967", 3)


def sign(Canvas, key, title, hue):
    branded = key in PLACARDS
    c = Canvas(len(title)*6+(27 if branded else 7), 15, NAVY)
    c.rect(0, 0, c.w, 1, hue)
    c.rect(0, 13, c.w, 1, "45455b")
    if branded:
        mark(c, key, 12, 7, 15)
    c.text(23 if branded else 4, 4, title, hue)
    return c


def retail_sign(Canvas, key):
    title, subtitle, ink, base = RETAIL[key]
    lines = [(title, ink), (subtitle, CREAM)]
    if key == "pasta":
        lines.append(("BY JOSEPH PASTA", CREAM))
    c = Canvas(26+5*max(len(line) for line, _ in lines), 9*len(lines)+3, base)
    c.rect(0, 0, c.w, 1, ink)
    c.rect(0, c.h-2, c.w, 2, NAVY)
    mark(c, key, 12, c.h//2, 19, base)
    for row, (line, color) in enumerate(lines):
        c.text(24, 3+9*row, line, color, gap=0)
    return c


def storefronts(c, world):
    for b in world["buildings"]:
        logo = b.get("sign")
        if logo in RETAIL:
            _, _, ink, base = RETAIL[logo]
            x, y = b["x"]+b["w"]//2, b["y"]+b["d"]+7
            c.rect(x-23, y-2, 46, 16, base)
            c.rect(x-23, y-2, 46, 1, ink)
            mark(c, logo, x, y+6, 19, base)
            if logo == "imports":
                for offset in (-43, -35, 34, 42):
                    c.line(x+offset, y-3, x+offset-6, y+13, "ae9161", 2)
                for offset in (-45, 36):
                    c.rect(x+offset, y-1, 9, 18, "69604e")
                    for slat_y in (y+1, y+6, y+11):
                        c.rect(x+offset, slat_y, 9, 3, "9d8064")
            elif logo == "dollar":
                for offset, color in ((-40, "7b8a63"), (-28, "8a7655"), (27, "8d8063"), (39, "647d60")):
                    c.rect(x+offset, y-3, 10, 10, "535956")
                    c.rect(x+offset+1, y-3, 8, 7, color)
                    c.rect(x+offset+3, y-1, 4, 2, "d7c893")
            elif logo == "beer":
                for offset in (-51, 32):
                    c.rect(x+offset, y-2, 21, 11, "584057")
                    c.rect(x+offset+2, y, 17, 5, "d77899")
                    c.rect(x+offset+3, y+1, 15, 2, "ffc98a")
            continue
        if logo not in PLACARDS or b.get("hidden") or logo in ("mall", "shop", "print"):
            continue
        bx, by = b["x"]+b["w"]//2, b["y"]+b["d"]+12
        if logo == "momo":
            px, py = world["chase"]
            bx = px-30
            by = py-12
        c.rect(bx-12, by-8, 24, 16, "34424b")
        mark(c, logo, bx, by, 20)
    x, y = world["megaMall"]
    c.rect(x-111, y-27, 223, 48, "a49a98")
    c.rect(x-107, y-26, 215, 44, "dacaba")
    for offset in range(-96, 103, 17):
        c.rect(x+offset, y-26, 1, 42, "c2b2a7")
    c.rect(x-107, y+2, 215, 4, "af666c")
    c.rect(x-27, y-21, 54, 18, "736c73")
    c.rect(x-42, y-26, 84, 9, "546a79")
    for offset in (-42, -21, 0, 21, 40):
        c.rect(x+offset, y-26, 2, 9, "c8ceca")
    for offset in (-98, -66, -36, 37, 67, 98):
        c.circle(x+offset+2, y+10, 5, "99857c")
        c.circle(x+offset, y+8, 4, "ac3748")
        c.circle(x+offset-1, y+7, 2, "ed7779")
    for offset in (-112, 112):
        c.rect(x+offset-19, y-14, 40, 25, "9a7b77")
        c.rect(x+offset-19, y-17, 38, 24, CREAM)
        mark(c, "mall", x+offset, y-4, 29, CREAM)
    sx, sy = world["mallService"]
    mark(c, "mall", sx-34, sy-2, 27, "53565f")
    sx, sy = world["jbInvitational"]
    c.rect(sx-78, sy+32, 56, 31, "3e354a")
    mark(c, "shop", sx-50, sy+48, 37)


def beast_panel(c, x, y, width, title=None):
    height = round(width*(0.36 if title else 0.71))
    c.rect(x+3, y+3, width, height, "3b4555")
    c.rect(x, y, width, height, "384f70")
    c.rect(x+2, y+2, width-4, height-4, NAVY)
    c.polygon([(x+2, y+height-12), (x+width-2, y+height-18),
               (x+width-2, y+height-3), (x+2, y+height-3)], "384f70")
    c.line(x+2, y+height-7, x+width-4, y+height-13, BEAST_BLUE, 2)
    c.rect(x+3, y+2, width-6, 2, GOLD)
    if title:
        mark(c, "beast", x+28, y+height//2, 43)
        c.text(x+59, y+height//2-10, title, "ffdc93")
        c.rect(x+60, y+height//2+1, 29, 2, BEAST_BLUE)
    else:
        mark(c, "beast", x+width//2, y+height//2, width*0.74)


def supermarket(c, room):
    door_x, door_y = room["entry"]
    c.rect(door_x+89, door_y-50, 158, 73, CREAM)
    c.rect(door_x+89, door_y-50, 158, 5, RED)
    mark(c, "mall", door_x+168, door_y-15, 111, CREAM)
    for x, y, icon in ((118, 129, "cafe"), (740, 126, "mall"), (1176, 472, "home"),
                       (326, 473, "grocery"), (1242, 799, "cart")):
        c.rect(x-29, y-14, 58, 28, "9a4655")
        c.rect(x-29, y-14, 58, 2, "e38185")
        mark(c, icon, x, y, 26, "9a4655")
    for lane, x in enumerate((285, 472, 1056), 1):
        c.rect(x-12, 779, 24, 27, CREAM)
        mark(c, "mall", x, 788, 16, CREAM)
        c.text(x-2, 796, str(lane), "914456")
    c.rect(door_x-73, door_y+15, 146, 16, "a54858")
    # Promotional endcaps use the same marks as the exterior signs.
    beast_panel(c, 327, 517, 67)
    for x, y in ((858, 253), (1165, 725), (547, 714)):
        c.rect(x-19, y-12, 38, 24, CREAM)
        mark(c, "mall", x, y, 27, CREAM)


def shelf(Canvas, tones):
    c = Canvas(36, 49, "625b68")
    c.rect(2, 1, 32, 45, "756d77")
    for row in range(4):
        for col in range(3):
            x, y = 3+10*col, 3+10*row
            hue, light = tones[(col+row*2) % len(tones)]
            c.rect(x, y+2, 8, 8, "4b4757")
            c.rect(x, y, 7, 8, hue)
            c.rect(x+1, y+1, 5, 2, light)
            c.rect(x+2, y+5, 3, 1, CREAM)
    c.rect(1, 45, 34, 3, CREAM)
    return c


def assets(Canvas, target):
    for name in ("pasta", "dollar", "cnc"):
        c = Canvas(60, 60)
        mark(c, name, 30, 30, 56, RETAIL[name][3])
        c.png(target / f"brand_{name}.png")
    logo = Canvas(108, 77)
    mark(logo, "mall", 54, 41, 90, CREAM)
    logo.png(target / "brand_redtag.png")
    signature = Canvas(80, 64)
    mark(signature, "shop", 40, 31, 68)
    signature.png(target / "brand_jb.png")
    beast = Canvas(84, 65)
    mark(beast, "beast", 42, 33, 76)
    beast.png(target / "brand_beast.png")
    for size in (10, 24):
        c = Canvas(size, size)
        mark(c, "mall", size//2, size//2, size, CREAM)
        c.png(target / f"red_tag_{size}.png")
    for section, tones in (
        ("grocery", (("b75f61", "f3cd84"), ("a0795e", "fad79a"), ("c28751", "e7b690"))),
        ("home", (("6589a9", "cbd9d5"), ("9481a5", "cbc7e2"), ("668f77", "b7ddbc"))),
        ("drink", (("ba475b", "f2b75b"), ("d0985e", "fff0a3"), ("655b8b", "dcbefa"))),
    ):
        c = shelf(Canvas, tones)
        c.png(target / f"red_stock_{section}.png", opaque=True)
        c.rotate().png(target / f"red_stock_{section}_wide.png", opaque=True)
