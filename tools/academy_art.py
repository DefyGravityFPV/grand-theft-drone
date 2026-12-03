"""East Ridge approach and interior scenery for Reverneau Aerial Academy."""


def approach(c, world):
    x, y = world["mavixBroker"]
    c.rect(x-88, y-23, 176, 51, "8b8b91")
    c.rect(x-87, y-22, 174, 46, "a3a3a7")
    for offset in range(-84, 85, 28):
        c.line(x+offset, y-22, x+offset, y+23, "929398")
    c.rect(x-38, y-22, 76, 44, "606e77")
    c.rect(x-32, y-22, 64, 41, "384f63")
    c.line(x-28, y-22, x-28, y+18, "cfab78", 2)
    c.line(x+28, y-22, x+28, y+18, "cfab78", 2)
    for dx in (-69, 69):
        c.rect(x+dx-18, y-17, 36, 11, "404d50")
        c.rect(x+dx-16, y-16, 32, 7, "5f786d")
        for shrub in (-10, 0, 10):
            c.circle(x+dx+shrub, y-14, 4, "7d9f85")
    c.line(x-87, y+24, x+86, y+24, "cac5b9")


def panel(c, x, y, w, h, face="1b3045", edge="b38a59"):
    c.rect(x+3, y+4, w, h, "192535")
    c.rect(x, y, w, h, edge)
    c.rect(x+2, y+2, w-4, h-4, face)


def listing_image(c, x, y, w, h):
    c.rect(x, y, w, h, "8dabad")
    c.polygon([(x, y+h//2), (x+w//4, y+8), (x+w*2//3, y+h//2), (x+w, y+12),
               (x+w, y+h), (x, y+h)], "819f86")
    c.rect(x, y+h-8, w, 8, "648878")
    c.rect(x+w//3, y+h//3, w//3, h//2, "dba875")
    c.polygon([(x+w//3-4, y+h//3+2), (x+w//2, y+3),
               (x+w*2//3+5, y+h//3+2)], "715a59")
    c.rect(x+w//2-3, y+h//2, 7, h//4, "354f5b")
    for tree in (w//7, w*4//5):
        c.circle(x+tree, y+h//2, 5, "5e7c68")
        c.rect(x+tree-1, y+h//2+3, 2, 4, "6d695c")


def survey_image(c, x, y, w, h):
    c.rect(x, y, w, h, "405d60")
    c.polygon([(x, y+h-3), (x+w//4, y+3), (x+w*3//4, y+3), (x+w-4, y+h-3)], "749a73")
    for dx in range(6, w-5, 12):
        c.line(x+dx, y+3, x+dx, y+h-3, "c2b582")
    for dy in range(5, h-4, 7):
        c.line(x+3, y+dy, x+w-3, y+dy, "c2b582")
        c.circle(x+10+(dy % 13)*3, y+dy, 2, "ffe2a9")
    c.rect(x+w-8, y+3, 4, 5, "f3d3a6")


def office(c, room):
    l, r, t, b = (room[key] for key in ("left", "right", "top", "bottom"))
    c.rect(l-4, t-4, r-l+8, b-t+8, "172535")
    c.rect(l, t, r-l, b-t, "617383")
    for y in range(t+3, b-3, 22):
        for x in range(l+3, r-3, 40):
            tone = ("778894", "71838e", "7e8d97")[(x//40+2*y//22) % 3]
            c.rect(x, y, min(39, r-x), min(21, b-y), tone)

    c.rect(l, t, r-l, 78, "253a4f")
    c.rect(l, t+76, r-l, 3, "ad926b")
    for x in (l+8, r-10):
        c.rect(x, t+5, 2, 69, "8a7761")
    for x, title, image in ((54, "LISTING", listing_image), (414, "SURVEY", survey_image)):
        panel(c, x, 36, 106, 57)
        image(c, x+7, 42, 92, 30)
        c.text(x+(106-len(title)*12)//2, 76, title, "e9d9b5", 2)

    panel(c, 177, 33, 222, 59, "1b3045", "d4a66b")
    c.rect(181, 37, 214, 1, "f8d995")
    c.text(234, 43, "REVERNEAU", "fff0ca", 2)
    c.text(204, 63, "AERIAL ACADEMY", "efbe70", 2)
    c.rect(176, 96, 224, 3, "607280")

    # The central runner leaves a straight, illuminated route to both doors and desk.
    x, y = room["entry"]
    c.rect(x-34, 157, 68, y-137, "3b576e")
    c.rect(x-29, 157, 58, y-137, "4c6980")
    for dx in (-32, 30):
        c.rect(x+dx, 164, 2, y-148, "a8a18c")
    panel(c, x-47, y-13, 94, 35, "2c465a", "d4a66b")
    c.text(x-24, y+3, "EXIT", "ffe7bc", 2)

    # An area rug and recessed lighting distinguish the lounge and portfolio displays.
    c.rect(42, 223, 131, 105, "526a73")
    c.rect(44, 225, 127, 101, "5c7881")
    c.line(48, 229, 166, 229, "ad9f83", 2)
    c.line(48, 321, 166, 321, "ad9f83", 2)
    for px in (61, 413):
        c.rect(px, 110, 100, 2, "bda580")

    x, y, w, h = room["reception"]
    panel(c, x, y, w, h, "4e626d")
    c.rect(x+4, y+4, w-8, 4, "ad8790")
    c.rect(x+6, y+17, w-12, 14, "263c50")
    c.rect(x+14, y+6, 23, 11, "1e3448")
    c.rect(x+16, y+7, 19, 7, "8abdc5")
    c.rect(x+w-34, y+9, 24, 7, "e0c8a4")
    c.line(x+w-31, y+11, x+w-14, y+11, "8c786c")

    x, y, w, h = room["listingDisplay"]
    panel(c, x, y, w, h, "263b4f")
    for dx in (6, 58):
        listing_image(c, x+dx, y+6, 46, 21)
    c.text(x+13, y+h+8, "ORCHARD", "2d4456", 2)
    x, y, w, h = room["surveyDisplay"]
    panel(c, x, y, w, h, "263b4f")
    survey_image(c, x+7, y+6, w-14, h-13)
    c.text(x+11, y+h+8, "FOX RUN", "2d4456", 2)

    x, y, w, h = room["sofa"]
    panel(c, x, y, w, h, "314a5a", "607d87")
    c.rect(x+5, y+5, w-10, 8, "79979b")
    for dx in (10, 38, 66):
        c.rect(x+dx, y+16, 25, 12, "597985")
        c.line(x+dx, y+16, x+dx+23, y+16, "74929b")
    x, y, w, h = room["coffeeTable"]
    panel(c, x, y, w, h, "53636e", "728a91")
    c.rect(x+7, y+6, 18, 13, "cca879")
    c.rect(x+10, y+8, 12, 3, "415364")
    c.circle(x+w-13, y+12, 5, "d0c4aa")
