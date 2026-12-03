"""Original county terrain, RC models, and short sound cues."""

import math
import random
import struct
import brands


def ground(c, world):
    outer = world["outer"]
    bank = outer["creek"][0] + outer["creek"][2]
    c.rect(bank, 0, world["width"]-bank, world["height"], "526553")
    c.grain(bank, 0, world["width"]-bank, world["height"],
            ["5c6d53", "4e6254", "657056", "586c5b"], 51, 368)
    for points, color in (
        ([(3922, 1090), (4695, 1070), (5412, 1270), (5520, 1980),
          (5284, 2112), (3922, 2112)], "7d6952"),
        ([(3922, 1550), (4211, 1770), (5062, 1907), (5270, 2112),
          (3922, 2112)], "8d7558"),
        ([(5380, 3), (6950, 0), (7513, 322), (7357, 700), (6765, 590),
          (6224, 425), (5602, 401)], "415948"),
        ([(5700, 0), (6612, 0), (6886, 242), (6544, 364), (5900, 225)], "496452"),
        ([(6460, 1430), (6917, 1150), (7301, 1195), (7679, 1492),
          (7679, 2112), (6512, 2112)], "7b7362"),
        ([(6840, 1660), (7110, 1370), (7435, 1550), (7680, 1860),
          (7680, 2112), (6960, 2112)], "8e8069"),
    ):
        c.polygon(points, color)
    rng = random.Random(737)
    for _ in range(500):
        x, y = rng.randrange(5420, 7460), rng.randrange(20, 502)
        if 305 < y < 385 or 6480 < x < 6560:
            continue
        c.circle(x+2, y+3, rng.randrange(3, 8), "3f5045")
        c.circle(x, y, rng.randrange(3, 7), rng.choice(["5f7459", "617d63", "4e6751", "748368"]))
    for _ in range(310):
        x, y = rng.randrange(4000, 5300), rng.randrange(1080, 2088)
        c.rect(x, y, rng.randrange(2, 7), rng.randrange(1, 5), rng.choice(["a08a65", "5c5b4a", "776a50"]))
    for area, fill, detail in (
        ("marsh", "42655b", ["567b65", "496c63", "3e5b57"]),
        ("breakwater", "687276", ["928776", "626b72", "838980"]),
        ("canyon", "826951", ["9a795d", "8b6b50", "6f6253"]),
        ("switchyard", "676364", ["747579", "57575f", "71616a"]),
        ("suncrest", "76785a", ["959270", "6c7157", "86865f"]),
    ):
        x, y, w, h = world["county"][area]
        c.rect(x, y, w, h, fill)
        c.grain(x+1, y+1, w-2, h-2, detail, 88, x)
    suncrest_farms(c)


def suncrest_farms(c):
    # Visible breaks in the landscape between the two eastern county roads.
    farms = (
        ([(7852, 2960), (8385, 2939), (8455, 3065), (8417, 3275), (7850, 3308)], "5d6b52"),
        ([(8496, 2936), (9048, 2940), (9032, 3188), (8578, 3210), (8498, 3092)], "6f7654"),
        ([(7848, 3330), (8394, 3303), (8555, 3362), (8512, 3492), (7856, 3477)], "827458"),
        ([(8574, 3243), (9016, 3214), (9045, 3490), (8551, 3489), (8601, 3371)], "69755a"),
    )
    for points, fill in farms:
        c.polygon([(x+5, y+7) for x, y in points], "566052")
        c.polygon(points, fill)
        for (x, y), (u, v) in zip(points, points[1:]+points[:1]):
            c.line(x, y, u, v, "8c8968", 3)
    for y in range(2992, 3280, 19):
        x = 8371+min((y-2990)//4, 53)
        c.line(7875, y, x, y-21, "495c49", 6)
        c.line(7878, y+3, x-1, y-17, "788364", 3)
    for y in range(2985, 3194, 22):
        x = 8516+min((y-2985)//3, 75)
        c.line(x, y, 9014, y-8, "5a6751", 7)
        c.line(x+3, y+3, 9013, y-5, "879172", 3)
    for y in range(3351, 3469, 18):
        c.line(7883, y+3, 8474, y-5, "6b6751", 8)
        c.line(7885, y, 8474, y-8, "9b8b68", 3)
    rng = random.Random(8942)
    for y in range(3279, 3484, 27):
        for x in range(8625, 9010, 31):
            px, py = x+rng.randrange(-4, 5), y+rng.randrange(-4, 5)
            c.circle(px+4, py+4, 11, "526353")
            c.circle(px, py, 9, rng.choice(("798961", "748366", "657d5c")))
            c.circle(px-2, py-3, 4, "929469")
    lane = [(8167, 2904), (8177, 2942), (8421, 2931), (8469, 2988), (8506, 3182),
            (8540, 3294), (8517, 3413), (8541, 3520)]
    band(c, lane, 23, "666c55")
    band(c, lane, 15, "9d8e6e")
    for x, y in ((8471, 2980), (8498, 3139), (8536, 3283), (8518, 3429)):
        c.rect(x-3, y-11, 4, 16, "51564d")
        c.rect(x-3, y-11, 10, 5, "c9b28b")


def banner(c, x, y, label, color, scale=1):
    width, height = len(label)*6*scale+15, 8*scale+12
    c.rect(x+3, y+3, width, height, "272d35")
    c.rect(x, y, width, height, "343949")
    c.rect(x, y, 3, height, color)
    c.text(x+8, y+5, label, color, scale)


def spectator_spot(c, point, label, accent, paving):
    x, y = point
    c.rect(x-49, y-13, 98, 39, "39454c")
    c.rect(x-48, y-12, 96, 36, paving)
    c.rect(x-28, y+14, 57, 6, "354753")
    c.rect(x-26, y+13, 53, 3, accent)
    banner(c, x-(len(label)*6+15)//2, y-41, label, accent)


def band(c, points, width, color):
    radius = width/2
    for (x, y), (u, v) in zip(points, points[1:]):
        length = math.hypot(u-x, v-y)
        if length < 1:
            continue
        dx, dy = (y-v)*radius/length, (u-x)*radius/length
        c.polygon([(round(x+dx), round(y+dy)), (round(u+dx), round(v+dy)),
                   (round(u-dx), round(v-dy)), (round(x-dx), round(y-dy))], color)
    for x, y in points:
        c.circle(x, y, round(radius), color)


def arrows(c, points, color, pitch=180, size=12):
    distance, next_mark = 0, pitch/2
    for (x, y), (u, v) in zip(points, points[1:]):
        dx, dy = u-x, v-y
        length = math.hypot(dx, dy)
        if length < 1:
            continue
        dx, dy = dx/length, dy/length
        while next_mark <= distance+length:
            along = next_mark-distance
            a, b = x+dx*along, y+dy*along
            corners = ((size, 0), (-size*0.5, size*0.6), (-size*0.04, 0), (-size*0.5, -size*0.6))
            c.polygon([(round(a+dx*f-dy*s), round(b+dy*f+dx*s)) for f, s in corners], color)
            next_mark += pitch
        distance += length


def bridge(c, world):
    x, y, w, h = world["outer"]["creek"]
    c.rect(x-14, y, w+28, h, "81785e")
    c.rect(x-4, y, w+8, h, "476260")
    c.rect(x, y, w, h, "3d6670")
    c.grain(x, y, w, h, ["477783", "4d7880", "375963", "487077"], 33, 1903)
    for i in range(120):
        px, py = x+7+(i*31)%(w-35), y+6+(i*47)%(h-20)
        c.rect(px, py, 15+i%19, 1, "688d90" if i%3 else "52767c")
        c.rect(x+(w-2 if i%2 else -4), py+2, 5, 6, "8f9883")
    bridge_deck(c, world["outer"]["bridge"], "RIDGEWAY BRIDGE", "658d9e", "afcdd0")
    bridge_deck(c, world["outer"]["southBridge"], "SOUTH CREEK", "996b5b", "ddab88")


def bridge_deck(c, bounds, label, steel, highlight):
    x, y, w, h = bounds
    c.rect(x-7, y+h-2, w+14, 37, "2b505c")
    for px in (x+w//4, x+3*w//4):
        c.circle(px+4, y+h+24, 16, "395d66")
        c.rect(px-10, y+h-2, 23, 29, "656871")
        c.rect(px-9, y+h+6, 6, 21, "9b9690")
        c.rect(px-12, y+h+25, 28, 4, "7a8384")
        c.line(px-18, y+h+31, px+18, y+h+31, "58818a")
    for bank in (x, x+w):
        c.rect(bank-18, y-22, 36, h+49, "54535b")
        c.rect(bank-20, y-22, 39, h+41, "8c8982")
        for shoulder in (y-20, y+h+3):
            c.rect(bank-25, shoulder, 48, 13, "6e6a68")
            c.rect(bank-27, shoulder-4, 52, 8, "beb3a0")
            c.rect(bank-21, shoulder-2, 40, 1, "d8cbb3")
    c.rect(x-52, y-1, w+104, h+11, "323a49")
    c.rect(x-51, y+4, w+102, h-6, "565f69")
    c.grain(x-51, y+4, w+102, h-6, ["5c646c", "4c5661", "5a6770"], 24, x+y)
    for py in (y+13, y+h-14):
        c.rect(x-51, py, w+102, 2, "c1c2b6")
    for py in (y+h//2-3, y+h//2+1):
        c.rect(x-51, py, w+102, 2, "d3aa6f")
    for bank in (x, x+w):
        c.rect(bank-2, y+10, 5, h-19, "38404b")
        c.rect(bank, y+10, 1, h-19, "9d9e95")
    for start, end in ((x-148, x-4), (x+w+4, x+w+148)):
        c.rect(start, y+4, end-start, 19, "9c9483")
        c.rect(start, y+22, end-start, 2, "c0b499")
        for seam in range(start+9, end, 17):
            c.rect(seam, y+5, 1, 17, "7b766e")
    # The two trusses sit outside the travel lanes, with concrete towers on each bank.
    for py in (y-1, y+h-7):
        left, right = x-14, x+w+14
        c.rect(left, py, right-left, 8, "303946")
        c.rect(left, py-2, right-left, 5, steel)
        c.rect(left, py-2, right-left, 1, highlight)
        for i in range(6):
            a = left+(right-left)*i//6
            b = left+(right-left)*(i+1)//6
            c.rect(a-1, py-17, 3, 18, steel)
            c.line(a, py-15, b, py-3, "303946", 4)
            c.line(a, py-16, b, py-4, highlight, 2)
        c.rect(left, py-19, right-left, 5, steel)
        c.rect(left, py-19, right-left, 1, highlight)
        for bank in (left, right):
            c.rect(bank-5, py-23, 10, 32, "696a6b")
            c.rect(bank-7, py-25, 14, 8, "b9b19f")
            c.rect(bank-4, py-13, 8, 15, "3e414a")
            for stripe in range(py-12, py, 5):
                c.rect(bank-3, stripe, 6, 2, "efbf70")
    banner(c, x-149, y-30, label, "82d6c2")
    banner(c, x+w+28, y-28, "E-BIKE CROSSING", "97d5c4")
    banner(c, x-138, y+h+13, "SIDEWALK ENDS", "f7c276")
    banner(c, x+w+44, y+h+13, "SIDEWALK ENDS", "f7c276")


def dirt_line(gates):
    points = []
    for i, gate in enumerate(gates):
        x, y = gate[:2]
        px, py = gates[i-1][:2]
        nx, ny = gates[(i+1)%len(gates)][:2]
        before, after = math.hypot(x-px, y-py), math.hypot(nx-x, ny-y)
        dx, dy = (x-px)/before, (y-py)/before
        ux, uy = (nx-x)/after, (ny-y)/after
        if not -0.89 < dx*ux+dy*uy < 0.97 or len(gate) > 10 and gate[10] == "fence":
            points.append((x, y))
            continue
        trim = min(43, before*0.29, after*0.29, gate[3]*0.86)
        for j in range(6):
            t = j/5
            off_x = (-dx*(1-t)**2+ux*t*t)*trim
            off_y = (-dy*(1-t)**2+uy*t*t)*trim
            point = (round(x+off_x), round(y+off_y))
            if not points or point != points[-1]: points.append(point)
    return points + [points[0]]


def race_lane(c, gates, width, verge, edge, surface, arrow, checkers, *, pitch=195):
    points = dirt_line(gates)
    band(c, points, width+14, verge)
    band(c, points, width+4, edge)
    band(c, points, width, surface)
    arrows(c, points, arrow, pitch, 9)
    finish_stripe(c, gates, width-8, checkers, verge)


def finish_stripe(c, gates, width, light, dark):
    x, y = gates[-1][:2]
    px, py = gates[-2][:2]
    nx, ny = gates[0][:2]
    incoming, outgoing = math.hypot(x-px, y-py), math.hypot(nx-x, ny-y)
    dx, dy = (x-px)/incoming+(nx-x)/outgoing, (y-py)/incoming+(ny-y)/outgoing
    length = math.hypot(dx, dy)
    if length < 0.01:
        return
    dx, dy = dx/length, dy/length
    square = max(4, width//12)
    count = width//square
    for row in range(2):
        for column in range(count):
            side = (column-count/2)*square
            along = (row-1)*square
            corners = [(side, along), (side+square, along),
                       (side+square, along+square), (side, along+square)]
            c.polygon([(round(x-dy*s+dx*f), round(y+dx*s+dy*f)) for s, f in corners],
                      light if (row+column)%2 else dark)


def tire_ruts(c, points, separation, color):
    course = points[:-1] if points[0] == points[-1] else points
    for offset in (-separation, separation):
        marks = []
        for i, (x, y) in enumerate(course):
            ax, ay = course[i-1]
            bx, by = course[(i+1)%len(course)]
            length = max(1, math.hypot(bx-ax, by-ay))
            marks.append((round(x-(by-ay)/length*offset), round(y+(bx-ax)/length*offset)))
        band(c, marks+[marks[0]], 4, color)


def pit_mat(c, x, y, width, edge, deck):
    c.rect(x+3, y+5, width, 44, "514a46")
    c.rect(x, y, width, 43, deck)
    c.rect(x, y, width, 2, edge)
    c.rect(x, y+40, width, 3, edge)
    for px in range(x+9, x+width-8, 23):
        c.rect(px, y+8, 1, 25, edge)
        c.rect(px+4, y+17, 12, 7, "393b40")
        c.rect(px+6, y+18, 8, 3, edge)


def quarry(c, world):
    track = world["rcTracks"]["rcCar"]
    points = dirt_line(track["gates"])
    for width, color in ((160, "524c44"), (150, "806750"), (142, "d1ac7d"),
                         (130, "af8258"), (106, "a5744e"), (54, "916149")):
        band(c, points, width, color)
    tire_ruts(c, points, 14, "815642")
    rng = random.Random(46)
    for (x, y), (u, v) in zip(points, points[1:]):
        length = math.hypot(u-x, v-y)
        if length == 0: continue
        nx, ny = (y-v)/length, (u-x)/length
        for i in range(3, round(length), 6):
            t = i/length
            a, b = round(x+(u-x)*t), round(y+(v-y)*t)
            for offset in (-26, -10, 12, 28):
                grit = offset+rng.randrange(-6, 7)
                c.rect(round(a+nx*grit), round(b+ny*grit), rng.randrange(2, 6), 1,
                       rng.choice(("795441", "815741", "c79569", "b28058")))
            if i%18 == 3:
                for side in (-1, 1):
                    ex, ey = round(a+nx*side*66), round(b+ny*side*66)
                    c.circle(ex, ey, 2, ("cf7c5f" if i%36 == 3 else "eed0a2"))
    for x, y, w, h in track["islands"]:
        c.rect(x-6, y-6, w+12, h+12, "7e644b")
        c.rect(x, y, w, h, "67594c")
        c.grain(x+1, y+1, w-2, h-2, ["846e58", "796854", "67524b", "68594b"], 32, x)
        for px in range(x+5, x+w-4, 17):
            c.circle(px, y+5, 4, "4e4743")
            c.circle(px, y+5, 2, "858176")
        for px in range(x+10, x+w-4, 14):
            c.circle(px, y+h-5, 5, "4c4947")
            c.circle(px, y+h-5, 2, "81675a")
    start = world["rcCar"]
    c.rect(start[0]-56, start[1]+15, 159, 33, "7e6a5c")
    for px in range(start[0]-47, start[0]+86, 22):
        c.rect(px, start[1]+38, 10, 2, "ceb592")
    pit_mat(c, start[0]+116, start[1]-38, 67, "c2a481", "736553")
    for x, y in ((4322, 1360), (4322, 1440), (4545, 1349), (4545, 1434),
                 (5086, 1505), (5136, 1610), (4560, 1802), (4170, 1542)):
        c.rect(x-4, y-4, 9, 9, "564c42")
        c.rect(x-2, y-2, 5, 5, "e1a371")
    banner(c, 4102, 1180, "BASH & BREAK", "ffc78e", 2)
    c.text(4200, 1254, "SEND IT. BUY PARTS.", "f2cc98")
    for j in range(14):
        for stripe in range(2):
            c.rect(4332+stripe*5, 1344+j*8, 5, 8, "e1c39a" if (j+stripe)%2 else "594d45")
    c.text(4356, 1344, "START / FINISH", "efcfaa")
    spectator_spot(c, world["rcBashTalk"], "BASH PITS", "e9ac80", "826a54")
    for x, y in ((4186, 1335), (4078, 1520), (4194, 1717), (5108, 1791), (5220, 1620)):
        c.rect(x, y, 63, 14, "544743")
        c.rect(x, y, 63, 3, "c18b5f")
        for tyre in range(6):
            c.circle(x+6+tyre*10, y+8, 4, "333942")
            c.circle(x+6+tyre*10, y+8, 2, "63564d")


def runway(c, bounds):
    x, y, w, h = bounds
    c.rect(x-11, y-8, w+22, h+16, "8b8b70")
    c.rect(x, y, w, h, "454e58")
    c.rect(x+8, y+7, w-16, 2, "acb4ae")
    c.rect(x+8, y+h-9, w-16, 2, "acb4ae")
    for px in range(x+47, x+w-41, 37):
        c.rect(px, y+h//2-1, 20, 2, "d7ddce")
    for edge in (x+20, x+w-35):
        for offset in range(19, h-16, 10):
            c.rect(edge, y+offset, 16, 3, "adb8b3")
    c.text(x+59, y+11, "09", "d6ddd2", 2)
    c.text(x+w-76, y+11, "27", "d6ddd2", 2)


def airfield(c, world):
    left, top, width, height = world["outer"]["airfield"]
    for y in range(top+19, top+height-10, 30):
        c.rect(left+28, y, width-56, 29, "728266" if y//30%2 else "65785e")
    c.grain(left+29, top+19, width-58, height-35, ["7a896c", "6d805f", "8a9170"], 62, 81)
    bounds = world["outer"]["runway"]
    runway(c, bounds)
    _, y, _, h = bounds
    c.rect(4254, y+h, 51, 45, "858e82")
    c.rect(4278, y+h+8, 2, 35, "d1c294")
    c.rect(4358, 600, 143, 81, "858c7d")
    c.rect(4361, 603, 137, 75, "737e76")
    for plane_x, color in ((4391, "c68e78"), (4469, "9db8b6")):
        c.polygon([(plane_x+3, 616), (plane_x+8, 625), (plane_x+8, 666), (plane_x+1, 666)],
                  "5b6667")
        c.rect(plane_x, 617, 5, 49, color)
        c.rect(plane_x-17, 630, 38, 6, color)
        c.rect(plane_x-9, 656, 22, 4, color)
        c.rect(plane_x+1, 628, 3, 8, "4b5a68")
        c.rect(plane_x-9, 676, 24, 2, "b9b68e")
    banner(c, 4086, 560, "CROSSWIND FIELD", "b7d9c0")
    banner(c, 4396, 556, "FLIGHT LINE", "bfdbc6")
    hangar_x, hangar_y = world["rcHangarTalk"]
    banner(c, hangar_x-19, hangar_y-37, "MUSTANG PROJECT", "e9ceac")
    c.rect(4105, 616, 142, 73, "584b40")
    c.rect(4102, 611, 142, 72, "c3b494")
    c.rect(4105, 614, 136, 13, "526965")
    c.text(4109, 617, "CROSSWIND MODEL CLUB", "f6dfaa")
    for i, rule in enumerate(("MOTORS OFF IN PITS", "CALL LANDING", "NO QUADS OVER FIELD", "SIGN IN WITH BLUE INK")):
        c.text(4109, 630+i*10, rule, "384447")
    c.text(4109, 670, "CHAIR: SEE ADDENDUM", "75432f")
    c.rect(4111, 682, 4, 10, "605947")
    c.rect(4229, 682, 4, 10, "605947")
    x, y = 4266, 686
    c.rect(x-18, y+14, 41, 21, "5b6258")
    c.rect(x-16, y+12, 34, 19, "a7895d")
    for left, right in ((x-14, x-5), (x+7, x+16)):
        c.line(left, y+34, right, y+29, "d8b384", 2)
    c.line(x-9, y+29, x+7, y+11, "50545a", 2)
    c.line(x+10, y+28, x-9, y+10, "565357", 2)
    c.polygon([(x-11, y), (x+7, y-2), (x+10, y+11), (x-8, y+14)], "dd7748")
    c.line(x-10, y+2, x+6, y, "ffab61", 2)
    c.polygon([(x-8, y+14), (x+10, y+11), (x+11, y+17), (x-7, y+20)], "f88d55")


def arena(c, world):
    x, y, w, h = world["arenaField"]
    border = [(x+101, y+25), (x+w-92, y+25), (x+w-25, y+94), (x+w-25, y+h-87),
              (x+w-119, y+h-24), (x+121, y+h-24), (x+19, y+h-93), (x+19, y+92)]
    c.polygon(border, "4f575c")
    c.polygon([(x+117, y+73), (x+w-117, y+73), (x+w-69, y+126), (x+w-69, y+h-116),
               (x+w-143, y+h-57), (x+142, y+h-57), (x+70, y+h-116), (x+70, y+122)], "435255")
    for row in range(y+135, y+h-107, 34):
        c.rect(x+79, row, w-158, 16, "4b5a5a")
    for span in range(4):
        c.rect(x+139, y+h-53+span*6, w-278, 5, "767575" if span%2 else "646771")
        c.rect(x+27+span*7, y+143, 5, h-303, "777879" if span%2 else "656970")
        c.rect(x+w-33-span*7, y+143, 5, h-303, "747777" if span%2 else "656970")
    for px in range(x+137, x+w-140, 59):
        c.rect(px, y+77, 31, 2, "9c766a")
        c.rect(px, y+h-77, 31, 2, "9c766a")
    race_lane(c, world["teamCourse"]["gates"], 64, "2f4350", "5d89bb", "526474",
              "8abbe8", "eed8b6", pitch=180)
    for start, end in ((x+173, x+320), (x+530, x+w-159)):
        c.rect(start, y+86, end-start, 19, "353f4d")
        c.rect(start, y+86, end-start, 3, brands.BEAST_BLUE)
        c.rect(start, y+103, end-start, 2, brands.GOLD)
        for stall in range(start+8, end-11, 22):
            c.rect(stall, y+89, 1, 13, "8392a3")
            c.rect(stall+8, y+93, 7, 4, "566678")
    for row in range(4):
        c.rect(x+103, y+h-54+row*6, w-208, 2, "928e93")
        for section in range(x+124, x+w-145, 37):
            c.rect(section+(row%2)*8, y+h-53+row*6, 6, 3,
                   ("d5b17c", "a87b7e", "728fac")[section%3])
    sign_x, sign_y = x+345, y+43
    banner(c, sign_x, sign_y, "   SKYNET ARENA", "c4eff4", 2)
    mark_x = sign_x+24
    c.circle(mark_x, sign_y+7, 3, "ff846e")
    for side in (-1, 1):
        c.polygon([(mark_x+side*2, sign_y+12), (mark_x+side*14, sign_y+15),
                   (mark_x+side*11, sign_y+19), (mark_x+side*5, sign_y+17)], "349fe5")
        c.polygon([(mark_x+side*2, sign_y+16), (mark_x+side*9, sign_y+21),
                   (mark_x+side*5, sign_y+23), (mark_x+side*2, sign_y+21)], "26d9c6")
    px, py = world["voltBison"]
    if x < px < x+w and y < py < y+h:
        c.rect(px-62, py-32, 116, 67, brands.NAVY)
        c.rect(px-62, py-32, 116, 3, brands.BEAST_BLUE)
        c.rect(px-62, py+32, 116, 3, brands.GOLD)
        c.circle(px, py, 22, "7999cc")
        c.circle(px, py, 18, "364964")
        c.rect(px-8, py-2, 17, 4, brands.CREAM)
        for bx, by in ((5488, 1260), (6447, 1153)):
            brands.beast_panel(c, bx, by, 63)
    spectator_spot(c, world["arenaWestConcourse"], "WEST CONCOURSE", "f2b5a2", "615a60")
    spectator_spot(c, world["arenaEastPits"], "EAST PITS", "f1cc83", "64606a")


def slatewash(c, world):
    x, y, w, h = world["freestyleField"]
    trail = [(x+639, y+h-45), (x+614, y+806), (x+570, y+675), (x+551, y+490),
             (x+673, y+317), (x+849, y+333), (x+w-61, y+241)]
    band(c, trail, 159, "5d675d")
    band(c, trail, 130, "8c826d")
    band(c, trail, 103, "b1a084")
    band(c, trail, 63, "c1ab8c")
    rng = random.Random(3041)
    for _ in range(72):
        px, py = rng.randrange(x+37, x+w-21), rng.randrange(y+100, y+h-18)
        radius = rng.randrange(2, 8)
        c.circle(px+2, py+1, radius, "666c60")
        c.circle(px, py, radius, rng.choice(["7d7d70", "9d9280", "a8a08d"]))
    px, py = world["freestyleTrail"]
    banner(c, px-84, py-43, "SLATEWASH TRAIL", "dfc9a3")


def scenery(c, world):
    bridge(c, world)
    quarry(c, world)
    airfield(c, world)
    arena(c, world)
    slatewash(c, world)
    county(c, world)
    x, y = world["faaHq"]
    c.rect(x-111, y-26, 222, 87, "6a7478")
    c.rect(x-109, y-24, 216, 2, "a2a8a6")
    for offset in range(-96, 95, 23):
        c.rect(x+offset, y+46, 12, 2, "adaeac")
    banner(c, x-54, y-18, "AIRSPACE HQ", "bdc7ca")


def crawler_trail(c, layout, trail, slab):
    points = [tuple(layout["start"])]+[tuple(gate[:2]) for gate in layout["gates"]]
    for width, color in zip((132, 102, 77), trail):
        band(c, points, width, color)
    for patch in layout["surfaces"]:
        x, y, w, h = patch["area"]
        edge = min(12, w//5, h//5)
        for inset, color in zip((0, edge, edge*2), slab):
            c.rect(x+inset, y+inset, w-2*inset, h-2*inset, color)
        c.grain(x+5, y+5, w-10, h-10, slab, 47, x)
    for x, y in points[1:]:
        c.circle(x-26, y-8, 4, "e7d399")
        c.circle(x+26, y-8, 4, "e7d399")


def copper_route(layout, rng):
    gates = [tuple(layout["start"])] + [tuple(gate[:2]) for gate in layout["gates"]]
    points = [gates[0]]
    for previous, point, following in zip(gates, gates[1:], gates[2:]):
        x, y = point
        approach = math.dist(previous, point)
        departure = math.dist(point, following)
        trim = min(30, approach/4, departure/4)
        for i in range(5):
            t = i/4
            before, after = (1-t)**2*trim/approach, t*t*trim/departure
            points.append((x+(previous[0]-x)*before+(following[0]-x)*after,
                           y+(previous[1]-y)*before+(following[1]-y)*after))
    points.append(gates[-1])

    samples = []
    for (x, y), (u, v) in zip(points, points[1:]):
        length = math.hypot(u-x, v-y)
        steps = max(1, round(length/21))
        nx, ny = (y-v)/length, (u-x)/length
        for i in range(steps):
            t = i/steps
            samples.append((x+(u-x)*t, y+(v-y)*t, nx, ny, rng.randrange(44, 62)))
    samples.append((*gates[-1], nx, ny, 48))
    return samples


def copper_band(c, samples, ratio, color):
    left, right = [], []
    for x, y, nx, ny, width in samples:
        width *= ratio
        left.append((round(x+nx*width), round(y+ny*width)))
        right.append((round(x-nx*width), round(y-ny*width)))
    c.polygon(left + right[::-1], color)


def copper_rock(c, x, y, width, height, rng, pale=False):
    shadow, side, base, sun, seam = (
        ("60524c", "796859", "a89879", "c9b58f", "daccab") if pale
        else ("66463d", "8b5947", "b68161", "d39c72", "e4b487")
    )
    ridge = x+round(width*rng.uniform(-0.24, 0.12))
    upper = y-height//2
    west, east = (x-width//2, y+height//5), (x+width//2, y+height//6)
    corners = [west, (x-width//3, upper+height//5), (ridge, upper),
               (x+width//3, upper+height//8), east, (x+width//4, y+height//2),
               (x-width//4, y+height//2+1)]
    c.polygon([(px+3, py+4) for px, py in corners], shadow)
    c.polygon(corners, base)
    c.polygon(corners[4:]+[west, (ridge+width//6, y+height//8)], side)
    c.polygon([*corners[:4], (ridge+width//6, y+height//8)], sun)
    if width >= 16:
        c.line(x-width//4, y+height//8, ridge+width//6, y+height//8, seam)


def copper_terrace(c, patch, rng):
    x, y, w, h = patch["area"]
    loose = patch["grip"] < 0.6
    depth = round(patch["height"]*0.38)
    edge = [(4, 24), (24, 7), (47, 2), (73, 7), (94, 14), (98, 43),
            (93, 77), (82, 91), (62, 96), (40, 92), (18, 96), (4, 81), (2, 51)]
    rim = [(x+u*w//100+rng.randrange(-5, 5), y+v*h//100+rng.randrange(-5, 5))
           for u, v in edge]
    c.polygon([(px+3, py+depth) for px, py in rim], "755344" if loose else "71483b")
    for a, b in zip(rim[5:], rim[6:]+rim[:1]):
        ax, ay = a
        bx, by = b
        c.polygon([a, b, (bx+3, by+depth), (ax+3, ay+depth)], "92725c" if loose else "995e48")
        c.line(ax+2, ay+depth//2, bx+2, by+depth//2, "b19073" if loose else "b77c5d", 2)
    c.polygon(rim, "ae9472" if loose else "bd8b64")
    center = (x+w*0.48, y+h*0.43)
    c.polygon([(round(center[0]+(px-center[0])*0.78), round(center[1]+(py-center[1])*0.72))
               for px, py in rim], "bea989" if loose else "cfa078")
    for _ in range(18 if loose else 8):
        px, py = x+rng.randrange(w//6, w*5//6), y+rng.randrange(h//6, h*5//6)
        width = rng.randrange(5, 12) if loose else rng.randrange(6, 18)
        copper_rock(c, px, py, width, max(4, width//3), rng, pale=loose)
    for _ in range(5):
        px, py = x+rng.randrange(w//5, w*3//5), y+rng.randrange(h//4, h*3//4)
        c.line(px, py, px+rng.randrange(14, w//4), py+rng.randrange(-5, 6),
               "a58d71" if loose else "b17b5b", 2)


def copper_canyon(c, layout):
    rng = random.Random(73982)
    route = copper_route(layout, rng)
    copper_band(c, route, 1.45, "89664f")
    copper_band(c, route, 1.11, "a87d5c")
    copper_band(c, route, 0.79, "ba956d")

    # Keep the cart's main line quiet. Gravel fans and striated outcrops sit on the shoulders.
    for i, (x, y, nx, ny, width) in enumerate(route):
        for side in (-1, 1):
            for _ in range(3):
                spread = side*rng.uniform(0.47, 1.4)*width
                px, py = round(x+nx*spread+rng.randrange(-10, 11)), round(y+ny*spread+rng.randrange(-10, 11))
                size = rng.randrange(3, 9)
                copper_rock(c, px, py, size, max(3, size//2), rng, pale=(i//11)%2 == 0)
            if i%6 == 2:
                spread = side*rng.uniform(1.2, 1.78)*width
                px, py = round(x+nx*spread), round(y+ny*spread)
                size = rng.randrange(22, 42)
                copper_rock(c, px, py, size, rng.randrange(9, 21), rng, pale=side == 1)
    for patch in layout["surfaces"]:
        copper_terrace(c, patch, rng)

    for gate in layout["gates"]:
        x, y = gate[:2]
        for side in (-1, 1):
            px = x+side*27
            c.circle(px+1, y-5, 5, "795945")
            c.circle(px, y-8, 3, "e7d399")


def marsh_shore(c, bounds):
    x, y, w, h = bounds
    rng = random.Random(x+y)
    skirts = [
        (x-19, y-19), (x+w//4, y-23), (x+w//2, y-14), (x+w-17, y-26),
        (x+w+20, y+15), (x+w+13, y+h-20), (x+w-30, y+h+18),
        (x+w//3, y+h+25), (x-21, y+h+9),
    ]
    c.polygon(skirts, "5b7460")
    c.rect(x-5, y-7, w+10, h+14, "78815f")
    c.rect(x, y, w, h, "3a6271")
    c.rect(x+6, y+5, w-12, h-10, "466f79")
    c.grain(x+5, y+5, w-10, h-10, ["537d80", "4b747a", "3e6977"], 56, y)
    for i in range(0, w-11, 22):
        for yy in (y-4, y+h-4):
            px = x+i+rng.randint(1, 9)
            c.circle(px+2, yy+4, rng.randint(3, 6), "5c715a")
            c.line(px, yy+4, px-2, yy-5, "a4a578", 2)
            c.line(px+4, yy+6, px+6, yy-5, "8f9d6b", 2)
    for _ in range(30):
        px, py = rng.randrange(x+15, x+w-24), rng.randrange(y+12, y+h-13)
        c.rect(px, py, rng.randint(6, 19), 2, "638a88")
        if rng.randrange(5) == 0:
            c.circle(px, py, 4, "667d5e")
            c.rect(px+1, py-2, 3, 2, "b4b280")


def marsh_walk(c):
    path = [(815, 2690), (890, 2698), (952, 2754), (953, 2850), (1013, 2914),
            (1112, 2942), (1180, 3039), (1183, 3114), (1302, 3189), (1360, 3188)]
    band(c, path, 29, "516052")
    band(c, path, 22, "80836a")
    band(c, path, 14, "a59877")
    for x, y in ((837, 2692), (933, 2741), (1000, 2896), (1098, 2937), (1258, 3161)):
        c.rect(x-17, y+8, 30, 11, "535b51")
        c.rect(x-16, y+6, 26, 7, "8a785e")
        c.rect(x-15, y+6, 24, 2, "c3a47c")
        c.rect(x-13, y+13, 2, 5, "524e48")
        c.rect(x+7, y+13, 2, 5, "524e48")
    rng = random.Random(21373)
    for x, y, length in ((983, 2806, 93), (1080, 3010, 117), (1260, 3225, 125), (1380, 3048, 132)):
        for _ in range(24):
            px, py = x+rng.randrange(length), y+rng.randrange(53)
            c.circle(px, py+2, 6, "486456")
            c.circle(px, py, rng.randint(3, 7), rng.choice(("627c60", "698371", "79875d")))


def county(c, world):
    tracks, land = world["rcTracks"], world["county"]
    for pond in land["ponds"]:
        marsh_shore(c, pond)
    marsh_walk(c)
    banner(c, 932, 2802, "SASQUATCH MARSH", "b3c9a2", 2)
    banner(c, 2740, 2281, "BREAKWATER FLATS", "cbd6d4", 2)
    for px in range(2680, 3620, 72):
        c.rect(px, 2256, 48, 7, "626b6c")
        c.rect(px, 2263, 48, 2, "a39382")

    sprint = tracks["rcSprint"]
    points = dirt_line(sprint["gates"])
    for width, color in ((163, "5d5557"), (146, "b1a295"), (130, "535961"), (108, "464c59")):
        band(c, points, width, color)
    for x, y, w, h in sprint["gravel"]:
        c.grain(x, y, w, h, ["907d6e", "a49783", "615e5a"], 14, x)
        spacing = min(16, h//4)
        for px in range(x+6, x+w-3, 11):
            c.rect(px, y+h//2-spacing-6, 4, spacing*2+12, "725c50")
        for yy in (y+h//2-spacing, y+h//2+spacing):
            c.rect(x+2, yy, w-4, 3, "4c4b51")
            c.rect(x+2, yy, w-4, 1, "a4a4a3")
    for x, y in ((8030, 1516), (8700, 1654), (8830, 1909), (8270, 2070)):
        c.rect(x-12, y-8, 24, 16, "815a54")
        c.rect(x-9, y-5, 18, 9, "d69a79")
    finish_stripe(c, sprint["gates"], 94, "dbc8b2", "3a424f")
    arrows(c, points, "9b9685", 202, 9)
    spectator_spot(c, world["rcRaceTalk"], "SETUP TABLE", "eeb685", "696168")
    pit_mat(c, 8145, 1547, 144, "b6b1a1", "5a6069")
    for x, y, color in ((7957, 1572, "91b7c6"), (8750, 1554, "a87f94"), (8790, 2134, "9f9a73")):
        c.rect(x+5, y+5, 52, 17, "4c4d53")
        c.rect(x, y, 53, 18, color)
        for rib in range(x+6, x+51, 5):
            c.rect(rib, y+4, 1, 12, "625c65")

    copper_canyon(c, tracks["rcCrawler"])
    x, y, w, h = tracks["rcCrawler"]["checkIn"]["mat"]
    c.rect(x+2, y+2, w, h, "514a46")
    c.rect(x, y, w, h, "ead196")
    c.rect(x+2, y+2, w-4, h-4, "434754")
    for col in range(8):
        c.rect(x+3+col*4, y+7+col%2*4, 4, 4, "ead196")
    banner(c, 5168, 2860, "COPPER CANYON", "f1cd83", 2)
    spectator_spot(c, world["rcCrawlerTalk"], "SCALE PITS", "f1cd83", "8c765e")
    pit_mat(c, 5350, 2764, 100, "ead196", "8e7564")
    crawler_trail(c, tracks["rcBreakwater"], ("5c645d", "858273", "9b9480"), ("79766c", "a49c86", "b8b09b"))
    for x, y in ((3330, 3155), (3553, 3287), (3427, 3493), (3514, 3728), (3113, 3891), (2739, 3704)):
        c.circle(x+5, y+4, 18, "4f534c")
        c.circle(x, y, 17, "737265")
        c.line(x-12, y+2, x+3, y-9, "939181", 3)
    banner(c, 3169, 3040, "BREAKWATER RC", "e1cc98", 2)
    for x, y in ((3316, 3036), (3575, 3240), (3374, 3751), (2762, 3738)):
        c.rect(x-3, y, 6, 23, "564f43")
        c.rect(x-5, y-3, 31, 17, "68706a")
        c.rect(x-4, y-2, 29, 2, "cabe9e")
        c.line(x+3, y+6, x+18, y+6, "e1cc98", 2)
        c.polygon([(x+15, y+2), (x+15, y+10), (x+21, y+6)], "e1cc98")

    plane = tracks["rcRidgePlane"]
    runway(c, plane["runway"])
    x, y = world["rcRidgePlane"]
    c.line(x, y, x, plane["runway"][1]+plane["runway"][3], "989783", 17)
    c.rect(x-120, y-55, 224, 42, "767c73")
    c.rect(x-120, y-54, 223, 2, "b0b3a2")
    for tie in range(x-106, x+91, 37):
        c.rect(tie, y-48, 27, 22, "a2a18e")
        c.rect(tie+1, y-47, 25, 20, "7d8276")
        c.line(tie+8, y-37, tie+19, y-37, "dad5bc", 1)
    banner(c, x-89, y+98, "SUNCREST FIELD", "d3e4ac", 2)


def rotate(sprite, Canvas, angle):
    turned = Canvas(sprite.w, sprite.h)
    cos, sin = math.cos(angle), math.sin(angle)
    mid = (sprite.w-1)/2
    for y in range(sprite.h):
        for x in range(sprite.w):
            sx = round(mid+(x-mid)*cos+(y-mid)*sin)
            sy = round(mid-(x-mid)*sin+(y-mid)*cos)
            if 0 <= sx < sprite.w and 0 <= sy < sprite.h:
                position = (y*sprite.w+x)*4
                source = (sy*sprite.w+sx)*4
                turned.data[position:position+4] = sprite.data[source:source+4]
    return turned


def recolor(sprite, Canvas, palette):
    result = Canvas(sprite.w, sprite.h)
    colors = {bytes.fromhex(old+"ff"): bytes.fromhex(new+"ff") for old, new in palette.items()}
    for offset in range(0, len(sprite.data), 4):
        pixel = bytes(sprite.data[offset:offset+4])
        result.data[offset:offset+4] = colors.get(pixel, pixel)
    return result


def objects(Canvas, target):
    car = Canvas(32, 32)
    for x in (5, 22):
        for y in (7, 19):
            car.rect(x, y, 7, 6, "262736")
            car.rect(x+1, y+1, 5, 4, "4d4d53")
            car.rect(x+2, y+1, 2, 4, "72727b")
    car.rect(5, 13, 23, 6, "6f7880")
    car.rect(7, 10, 17, 12, "413b46")
    car.polygon([(6, 11), (18, 10), (27, 13), (27, 18), (18, 21), (6, 20)], "d17959")
    car.polygon([(10, 12), (18, 12), (21, 15), (18, 18), (10, 18)], "404656")
    car.rect(18, 12, 7, 1, "efbc89")
    car.rect(22, 14, 4, 3, "ffe1ae")
    car.rect(3, 10, 3, 11, "66484d")
    car.rect(3, 11, 1, 9, "b27b5b")
    sprint = Canvas(32, 32)
    for x in (6, 23):
        for y in (7, 20):
            sprint.rect(x, y, 5, 5, "252936")
    sprint.polygon([(3, 11), (9, 8), (24, 8), (30, 12), (30, 20), (24, 24), (9, 24), (3, 21)], "233448")
    sprint.polygon([(5, 12), (10, 9), (24, 9), (29, 12), (29, 20), (24, 23), (10, 23), (5, 20)], "477ead")
    sprint.polygon([(10, 12), (18, 11), (23, 13), (23, 19), (18, 21), (10, 20)], "273951")
    sprint.rect(12, 13, 6, 6, "78b5d5")
    sprint.rect(24, 14, 6, 4, "38577b")
    sprint.rect(26, 11, 3, 2, "dff4ff")
    sprint.rect(26, 19, 3, 2, "dff4ff")
    sprint.rect(4, 12, 2, 3, "e27783")
    sprint.rect(4, 17, 2, 3, "e27783")

    plane = Canvas(40, 40)
    plane.polygon([(22, 18), (15, 4), (10, 4), (13, 18),
                   (13, 21), (10, 35), (15, 35), (22, 21)], "414f61")
    plane.polygon([(20, 18), (14, 5), (11, 5), (15, 19), (15, 20),
                   (11, 34), (14, 34), (20, 21)], "ddc484")
    for y in (7, 29):
        plane.rect(12, y, 4, 3, "c87367")
    plane.polygon([(9, 18), (5, 11), (2, 12), (4, 19), (2, 27), (5, 28), (9, 21)], "8aacbb")
    plane.polygon([(3, 18), (7, 17), (25, 16), (35, 18), (35, 21),
                   (25, 23), (7, 22), (3, 21)], "4d535c")
    plane.polygon([(8, 18), (25, 17), (32, 18), (34, 20), (30, 21), (8, 21)], "f0db9e")
    plane.rect(21, 18, 6, 3, "4a6d80")
    plane.rect(24, 18, 2, 1, "a9d9cd")
    plane.rect(32, 19, 3, 2, "d27968")
    plane.rect(35, 14, 1, 12, "b2bec689")

    for kind, sprite, colors in (
        ("car", car, {"d17959": "6eb8bc", "efbc89": "97e2d6", "66484d": "426975"}),
        ("sprint", sprint, {"477ead": "6fabb8", "dff4ff": "ffdb9e", "78b5d5": "6497a7"}),
        ("plane", plane, {"ddc484": "a9a4cf", "f0db9e": "dad1ef", "c87367": "8a61b1"}),
    ):
        practice = recolor(sprite, Canvas, colors)
        for i in range(8):
            rotate(sprite, Canvas, math.pi*i/4).png(target / f"rc_{kind}_{i}.png")
            rotate(practice, Canvas, math.pi*i/4).png(target / f"rc_{kind}_practice_{i}.png")
    for key, label, accent in (("rcair", "CROSSWIND", "a9d3c3"),
                               ("rcsun", "SUNCREST", "d3e4ac"),
                               ("rcdirt", "BASH & BREAK", "ebaa7d"),
                               ("rccrawl", "RC TRAIL", "dbc27b"),
                               ("arena", "SKYNET ARENA", "f2b49b")):
        sign = Canvas(len(label)*6+8, 13, "2b343e")
        sign.rect(0, 0, sign.w, 1, accent)
        sign.text(4, 3, label, accent)
        sign.png(target / f"s_{key}.png", opaque=True)


def audio(target, write_pcm):
    rng = random.Random(803)
    for effect, length in (("rcIgnition", 0.34), ("rcProp", 0.36), ("rcRollout", 0.42), ("rcLap", 0.29),
                           ("rcSlip", 0.22), ("rcStall", 0.34)):
        samples, airflow = bytearray(), 0
        for frame in range(round(16000*length)):
            t = frame/16000
            part = t/length
            noise = rng.uniform(-1, 1)
            airflow += (noise-airflow)*0.24
            envelope = min(1.0, t*85, (length-t)*15)
            if effect == "rcIgnition":
                phase = math.tau*t*(72+140*t)
                level = math.sin(phase)*0.6 + math.sin(4*phase)*0.24 + 0.28*airflow
            elif effect == "rcProp":
                phase = math.tau*t*(142+245*t)
                level = (math.sin(phase)+0.33*math.sin(3*phase))*0.55 + 0.3*airflow
            elif effect == "rcRollout":
                phase = math.tau*t*(185-210*t)
                level = (math.sin(phase)*0.36+airflow*0.6)*(1-part)
            elif effect == "rcSlip":
                level = airflow*0.72+math.sin(math.tau*t*(89+99*t))*0.16
            elif effect == "rcStall":
                level = math.sin(math.tau*t*(633-780*t))*0.42+airflow*0.22
            else:
                index = min(2, int(part*3))
                phase = math.tau*t*(587, 784, 1175)[index]
                level = (math.sin(phase)+0.18*math.sin(2*phase))*0.6
            samples.extend(struct.pack("<h", int(level*envelope*6100)))
        write_pcm(target / f"{effect}.wav", samples)
