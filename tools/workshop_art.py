"""Original art for the waterfront workshop and the East Ridge plazas."""

from outskirts_art import band, banner


def street(c, world):
    x, y, w, h = world["skateGrounds"]
    c.rect(x+5, y+6, w, h, "445d50")
    c.rect(x, y, w, h, "bdb5a3")
    c.rect(x+5, y+5, w-10, h-10, "848591")
    c.grain(x+8, y+8, w-16, h-16, ["8f8f99", "777c8c", "95919b"], 54, 120)
    line = [point[:2] for point in world["skateLine"]]
    band(c, [line[-1]]+line, 32, "9696a0")
    features = world["skateFeatures"]
    bowl = features["bowl"]
    c.polygon(bowl, "494f60")
    c.polygon([(3072, 163), (3129, 143), (3194, 148), (3202, 175), (3166, 195), (3096, 191)], "66677b")
    c.polygon([(3095, 166), (3140, 153), (3185, 155), (3176, 175), (3143, 184), (3101, 181)], "5a5a72")
    for index, (ax, ay) in enumerate(bowl):
        bx, by = bowl[(index+1)%len(bowl)]
        c.line(ax, ay, bx, by, "a098a9", 2)
    for ax, ay, bx, by in ((3089, 150, 3127, 135), (3211, 178, 3176, 200)):
        c.line(ax, ay, bx, by, "e1c4d0", 2)
    sx, sy, sw, sh = features["stairs"]
    c.rect(sx-4, sy-12, sw+8, sh+14, "5c6175")
    c.rect(sx, sy-10, sw, 12, "b3aebb")
    c.line(sx, sy+1, sx+sw-1, sy+1, "e5c2a0", 2)
    for step in range(5):
        edge = sy+4+step*6
        c.rect(sx, edge, sw, 6, "9091a0" if step%2 == 0 else "a5a3af")
        c.line(sx, edge, sx+sw-1, edge, "555b6d")
    for step, color in enumerate(("5c6175", "717686", "898e99", "a6a8ac")):
        c.rect(3266+step*4, 178+step*4, 28-step*4, 34-step*4, color)
    ax, ay, bx, by = features["grindRail"]
    for start, top, end, bottom in ((ax, ay, bx, by), (3215, 220, 3260, 220)):
        c.line(start-3, top+3, end+4, bottom+3, "656779", 4)
        for post in (start+4, end-4):
            c.rect(post, top-2, 2, 6, "51576a")
        c.line(start, top-3, end, bottom-3, "e1d8de", 2)
    c.line(3083, 248, 3173, 248, "d6ad73", 3)
    banner(c, x+14, y+12, "EAST RIDGE SKATE PLAZA", "fcdeae")

    x, y = world["cameraPlaza"]
    c.rect(x-162, y-48, 324, 83, "a8999c")
    for row in range(5):
        for col in range(16):
            shade = ("b8aa9b", "beb4aa", "aa9b99")[(row+col)%3]
            c.rect(x-158+col*20, y-45+row*15, 19, 14, shade)
    c.circle(x, y-21, 18, "585466")
    c.circle(x, y-23, 14, "678d9b")
    c.circle(x, y-25, 7, "a0bac1")
    for side in (-1, 1):
        c.rect(x+side*137-17, y-30, 35, 12, "727367")
        c.rect(x+side*137-15, y-33, 31, 10, "5c796c")
    banner(c, x-79, y+29, "EAST RIDGE TERRACE", "f1d7a0")

    x, y = world["stormLab"]
    c.rect(x-37, y-22, 74, 35, "4e585f")
    c.rect(x-32, y-19, 64, 3, "94aaa7")
    c.line(x-46, y+10, x+47, y+10, "a3a486", 2)
    x, y = world["recordsDoor"]
    c.rect(x-27, y-13, 54, 31, "74686a")
    c.rect(x-27, y+15, 54, 3, "b9a67e")
    x, y = world["faaHq"]
    c.rect(x-100, y-22, 200, 37, "6c7c86")
    for stall in range(5):
        c.rect(x-92+stall*43, y+20, 2, 30, "c2c9c7")
    c.rect(x-23, y-22, 46, 2, "c4d1d2")
    banner(c, x-99, y+18, "FLEET", "b8cad4")
    for offset in (-34, -23, 25, 36):
        c.circle(x+offset, y-14, 2, "e3c16f")
    x, y = world["megaMall"]
    c.rect(x-102, y-19, 205, 10, "e5c4b6")
    for offset in (-78, -54, -29, 28, 54, 78):
        c.circle(x+offset+2, y-4, 5, "6e5056")
        c.circle(x+offset, y-7, 5, "b83c52")
        c.circle(x+offset-1, y-8, 2, "ed9295")
    c.rect(x+87, y+3, 47, 17, "4d5e70")
    c.rect(x+90, y+5, 41, 3, "ddc7b3")


def drill_board(c, x, y, width, height, title):
    c.rect(x-3, y-3, width+6, height+6, "292b42")
    c.rect(x, y, width, height, "424765")
    c.rect(x+4, y+4, width-8, height-8, "a3d3cc")
    c.polygon([(x+13, y+height-13), (x+27, y+height-19), (x+41, y+height-13),
               (x+58, y+height-20), (x+width-13, y+height-14), (x+width-13, y+height-8),
               (x+13, y+height-8)], "578f9d")
    banner(c, x+8, y+8, title, "eed3b3")


def lab(c, room):
    c.rect(13, 13, 1126, 741, "39404b")
    c.rect(24, 24, 1104, 720, "535f63")
    for x in range(26, 1125, 64):
        c.line(x, 25, x, 741, "4a535c")
    for y in range(27, 742, 64):
        c.line(25, y, 1125, y, "4a535c")
    c.rect(35, 39, 359, 354, "313d49")
    c.rect(44, 79, 336, 301, "40515b")
    for x, y, _ in room["workstations"]:
        c.rect(x-35, y-34, 70, 70, "435764")
        c.rect(x-23, y-1, 46, 29, "354852")
        c.rect(x-16, y+19, 32, 3, "78949b")
    banner(c, 71, 55, "TAKEOFF FPV", "8ff2cc", 3)
    banner(c, 53, 354, "SIM LAB  /  SIX SEATS", "91b7ad")
    drill_board(c, 73, 474, 102, 64, "FLOOD DRILL")
    drill_board(c, 321, 467, 119, 62, "RELAY MAP")
    c.rect(229, 467, 61, 62, "393954")
    c.polygon([(259, 473), (245, 493), (243, 505), (252, 514), (267, 514),
               (276, 505), (273, 493)], "a4ded0")
    for side in (-1, 1):
        c.line(259+side*18, 483, 259+side*23, 490, "f1a579", 2)
        c.line(259+side*23, 501, 259+side*18, 509, "f1a579", 2)
    banner(c, 79, 566, "VOLUNTEER DESK", "e8ceaa", 2)
    banner(c, 272, 619, "FLOODWAY REPAIR CO-OP", "a5c6d2", 2)

    points = [gate[:2] for gate in room["gates"]]
    band(c, [points[-1]]+points, 95, "83816e")
    band(c, [points[-1]]+points, 89, "373e4c")
    band(c, [points[-1]]+points, 76, "4d6270")
    banner(c, 646, 51, "FLIGHT TEST FLOOR", "aadbca", 3)
    for x, y, label in ((600, 662, "LOANERS"), (605, 629, "LAUNCH"), (455, 724, "EXIT")):
        banner(c, x, y, label, "f1d08d")
    for x, y in ((741, 386), (822, 336), (873, 467)):
        c.rect(x-20, y-12, 40, 24, "66727a")
        c.rect(x-18, y-10, 36, 20, "515b62")
        c.rect(x-12, y-2, 24, 4, "b7cca7")


def annex(c, room):
    c.rect(15, 17, 737, 538, "392f39")
    c.rect(22, 23, 721, 527, "70636c")
    for y in range(25, 550, 23):
        c.line(22, y, 743, y, "625863", 1)
    c.grain(23, 24, 717, 522, ["7c6c71", "615962", "86747e"], 81, 49)
    band(c, [(190, 511), (190, 390), (359, 355), (516, 355), (597, 218)], 54, "4b4659")
    banner(c, 78, 463, "RECORDS ANNEX", "c8af9f", 2)
    banner(c, 568, 164, "ARCHIVE", "c1acbd", 2)
    banner(c, 174, 536, "EXIT", "edd5a0")
    x, y = room["safe"]
    c.rect(x-28, y-14, 56, 27, "504b60")
    c.rect(x-25, y-11, 50, 2, "bd8a9c")
    for i, color in enumerate(("ee819b", "f0c369", "77cbac", "80a9e4")):
        c.rect(x-16+i*9, y-4, 5, 5, color)
