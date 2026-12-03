"""Pavement edges, storefront approaches and park planting for the city tiles."""

import math
import random

from outskirts_art import band


def road_axes(world):
    vertical, horizontal = world["roads"]["vertical"], world["roads"]["horizontal"]
    return ((True, vertical, horizontal, world["height"]),
            (False, horizontal, vertical, world["width"]))


def strip(vertical, left, width, start, end):
    return (left, start, width, end-start) if vertical else (start, left, end-start, width)


def aligned(start, end, first, step):
    return range(start+(first-start)%step, end, step)


def intersections(road, crossings):
    center, width, start, end, _ = road
    left = center-width//2
    for cross in crossings:
        at, span, approach, departure, _ = cross
        edge = at-span//2
        if approach <= left+width and departure >= left and edge <= end and edge+span >= start:
            yield cross


def road_covers(roads, center, start, end):
    return any(at == center and left <= start and end <= right for at, _, left, right, _ in roads)


def junctions(c, world):
    lane, inset = world["trafficLane"], world["stopBarInset"]
    vertical, horizontal = world["roads"]["vertical"], world["roads"]["horizontal"]
    for col, row, _ in world["trafficSignals"]:
        x, width = world["vertical"][col-1]
        y, height = world["horizontal"][row-1]
        if not (road_covers(vertical, x, y-14, y+14) and road_covers(horizontal, y, x-14, x+14)):
            continue
        c.circle(x+10, y+9, 6, "323942")
        c.circle(x+9, y+8, 5, "64686a")
        c.line(x+6, y+8, x+12, y+8, "41474d")
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            crossing = width if dx else height
            road = height if dx else width
            nx, ny = -dy, dx
            a, b = x-dx*(crossing//2+inset), y-dy*(crossing//2+inset)
            stop = a if dx else b
            far = stop-30*(dx or dy)
            if not road_covers(horizontal if dx else vertical, y if dx else x, min(stop, far), max(stop, far)):
                continue
            c.line(a+nx*4, b+ny*4, a+nx*(road//2-7), b+ny*(road//2-7), "ded5c4", 3)
            # A short directional stencil marks the approaching lane before the stop bar.
            a, b = a+nx*lane-dx*15, b+ny*lane-dy*15
            c.line(a, b, a-dx*13, b-dy*13, "94948f", 2)
            c.line(a, b, a-dx*5+nx*4, b-dy*5+ny*4, "aead9f")
            c.line(a, b, a-dx*5-nx*4, b-dy*5-ny*4, "aead9f")


def police_bay(c, x, y):
    c.rect(x-27, y-19, 54, 43, "3c4758")
    c.rect(x-27, y-19, 54, 2, "748fa0")
    c.rect(x-27, y+10, 54, 2, "748fa0")
    c.rect(x-27, y-19, 2, 31, "748fa0")
    c.rect(x+25, y-19, 2, 31, "748fa0")
    c.text(x-8, y+15, "FAA", "b2c6d2")


def sidewalks(c, world):
    for vertical, roads, _, _ in road_axes(world):
        for center, width, start, _, sidewalk_end in roads:
            if sidewalk_end <= start:
                continue
            left = center-width//2
            for curb, side in ((left, -1), (left+width, 1)):
                outer = curb-35 if side < 0 else curb
                c.rect(*strip(vertical, outer, 35, start, sidewalk_end), "686562")
                walk = outer+2
                slab = strip(vertical, walk, 31, start, sidewalk_end)
                c.rect(*slab, "a29788")
                for along in aligned(start, sidewalk_end-20, 8, 32):
                    finish = min(along+32, sidewalk_end)
                    tint = ("a99c8b", "a09789", "9a9083", "a49988")[(along//32+center//7+side)%4]
                    c.rect(*strip(vertical, walk, 31, along, finish), tint)
                    c.rect(*strip(vertical, walk, 31, along, along+1), "706e6a")
                    c.rect(*strip(vertical, walk, 31, along+1, along+2), "b7aa96")
                c.grain(*slab, ["aea18e", "8e867c", "a49988"], 15, center)
                edge = curb if side > 0 else curb-4
                lift = edge if side > 0 else edge+3
                c.rect(*strip(vertical, edge, 4, start, sidewalk_end), "c3b4a1")
                c.rect(*strip(vertical, lift, 1, start, sidewalk_end), "e0c9ad")


def pavement(c, world):
    for vertical, roads, crossings, limit in road_axes(world):
        for road in roads:
            center, width, start, end, _ = road
            left = center-width//2
            box = strip(vertical, left, width, start, end)
            c.rect(*box, "414953")
            for edge in (left+4, left+width-5):
                c.rect(*strip(vertical, edge, 2, start, end), "55585d")
            c.grain(*box, ["454e59", "4b4c53", "3a424d", "515559"], 33, center)
            connected = list(intersections(road, crossings))
            if vertical and world.get("shoreRoad"):
                west, along, east, span = world["shoreRoad"]
                connected.extend(intersections(road, [(along, span, west, east, west)]))
            for at, cap in ((start, start), (end, end-4)):
                if at in (0, limit) or any(cross-span//2 <= at <= cross-span//2+span
                                           for cross, span, *_ in connected):
                    continue
                if any(other is not road and other[0] == center and other[2] <= at <= other[3] for other in roads):
                    continue
                c.rect(*strip(vertical, left, width, max(start, cap), min(end, cap+4)), "858479")


def road_markings(c, world):
    for vertical, roads, crossings, _ in road_axes(world):
        for road in roads:
            center, width, start, end, sidewalk_end = road
            joined = list(intersections(road, crossings))
            for pos in aligned(start+3, end-15, 8, 30):
                if any(abs(pos-cross) < span/2+12 for cross, span, *_ in joined):
                    continue
                c.rect(*strip(vertical, center-1, 2, pos, pos+13), "d7a972")
                c.rect(*strip(vertical, center+3, 1, pos, pos+11), "8c7965")
            for cross, span, *_ in joined:
                for side in (-1, 1):
                    pos = cross+side*(span//2+7)
                    if pos-3 < start or pos+4 > sidewalk_end:
                        continue
                    for stripe in range(-width//2+11, width//2-7, 8):
                        c.rect(*strip(vertical, center+stripe, 4, pos-3, pos+4), "a5a3a0")


def road_surface(c, world):
    rng = random.Random(496)
    for vertical, roads, crossings, _ in road_axes(world):
        for road in roads:
            center, width, start, _, sidewalk_end = road
            if sidewalk_end <= start:
                continue
            segments, previous = [], start
            for cross, span, *_ in sorted(intersections(road, crossings)):
                gap = min(sidewalk_end, cross-span//2-10)
                if previous < gap:
                    segments.append((previous, gap))
                previous = max(previous, cross+span//2+10)
            if previous < sidewalk_end:
                segments.append((previous, sidewalk_end))
            for side in (-1, 1):
                gutter = center+side*(width//2-6)
                for left, right in segments:
                    c.rect(*strip(vertical, gutter, 3, left, right), "535a60")
                for along in aligned(start, sidewalk_end-23, 68+center%61, 112):
                    if not any(left+4 <= along <= right-20 for left, right in segments):
                        continue
                    x, y = (gutter, along) if vertical else (along, gutter)
                    c.rect(x-1, y-1, 7 if vertical else 15, 15 if vertical else 7, "333941")
                    for notch in range(0, 13, 3):
                        c.rect(x+(0 if vertical else notch), y+(notch if vertical else 0),
                               4 if vertical else 1, 1 if vertical else 4, "727575")
            for along in aligned(start+12, sidewalk_end-46, 78+center%31, 188):
                offset = rng.choice((-1, 1))*rng.randrange(width//5, width//3)
                x, y = (center+offset, along) if vertical else (along, center+offset)
                c.circle(x, y, 6, "363d47")
                c.circle(x-1, y-1, 4, "727374")
                c.rect(x-3, y-1, 5, 1, "444951")
                c.line(x-4, y-4, x-9, y-6, "635d5a")


def street_marks(c, world):
    vertical, horizontal = world["roads"]["vertical"], world["roads"]["horizontal"]
    for column, row, paint in ((2, 2, "SLOW"), (4, 2, "BIKE"), (5, 2, "KEEP CLEAR"),
                               (3, 3, "SLOW"), (6, 3, "LOADING")):
        x, width = world["vertical"][column-1]
        y, height = world["horizontal"][row-1]
        text_x = x+width//2+25
        if not road_covers(horizontal, y, text_x, text_x+len(paint)*6):
            continue
        c.text(text_x+1, y+height//4+1, paint, "3c4249")
        c.text(text_x, y+height//4, paint, "b3ac9a")
        c.line(text_x+2, y+height//4+10, text_x+len(paint)*6-5, y+height//4+10, "777a78")

    for column, row, _ in world["trafficSignals"]:
        x, width = world["vertical"][column-1]
        y, height = world["horizontal"][row-1]
        for dx in (-1, 1):
            for dy in (-1, 1):
                curb_x, curb_y = x+dx*(width//2+10), y+dy*(height//2+10)
                if not any(at == x and start <= curb_y <= walks for at, _, start, _, walks in vertical):
                    continue
                if not any(at == y and start <= curb_x <= walks for at, _, start, _, walks in horizontal):
                    continue
                left, top = curb_x-6, curb_y-5
                c.rect(left, top, 13, 11, "626560")
                c.rect(left+1, top+1, 11, 9, "c3aa80")
                for row in (2, 5, 8):
                    for column in (2, 5, 8):
                        c.rect(left+column, top+row, 1, 1, "e3c193")

    for x, y, angle in ((428, 928, 1), (828, 1054, -1), (1110, 1056, 1),
                        (1529, 1048, -1), (2123, 925, 1), (2951, 928, -1)):
        c.rect(x-4, y+1, 13, 7, "69656a")
        c.rect(x-3, y-4, 10, 9, "585f75")
        c.rect(x-2, y-3, 8, 5, "ddd6bf")
        c.rect(x-1, y-2, 5, 1, "a06464")
        c.polygon([(x+angle*17, y+5), (x+angle*23, y+4), (x+angle*24, y+8),
                   (x+angle*18, y+9)], "c3b7a1")
        c.line(x+angle*19, y+6, x+angle*22, y+6, "827d70")


def planting(c, x, y, scale, rng):
    shades = ("425948", "577456", "6c8863", "65805e")
    c.circle(x+2, y+2, scale+2, "3d5145")
    for i, color in enumerate(shades):
        ox, oy = rng.randrange(-scale//2, scale//2+1), rng.randrange(-scale//2, scale//2+1)
        c.circle(x+ox, y+oy, max(3, scale-i*2), color)
    if rng.randrange(3) == 0:
        hue = rng.choice(("d0a378", "d4b38d", "c28c97"))
        for _ in range(4):
            c.circle(x+rng.randrange(-scale//2, scale//2+1), y+rng.randrange(-scale//2, scale//2+1), 1, hue)


def lawn(c, bounds, seed, beds=True):
    x, y, width, height = bounds
    rng = random.Random(seed)
    c.rect(x, y, width, height, "7e8771")
    c.rect(x+2, y+2, width-4, height-4, "4f6956")
    for _ in range(max(15, width*height//1900)):
        size = rng.randrange(6, 19)
        xx, yy = rng.randrange(x+size+3, x+width-size-2), rng.randrange(y+size+3, y+height-size-2)
        c.circle(xx, yy, size, rng.choice(("536e58", "5c755c", "4b6453", "64795e")))
    c.grain(x+3, y+3, width-6, height-6, ["5c755e", "789377", "476455"], 29, seed)
    if beds:
        for xx in range(x+24, x+width-20, 47):
            for yy in (y+16, y+height-16):
                planting(c, xx+rng.randint(-4, 4), yy+rng.randint(-4, 4), rng.randint(7, 12), rng)


def path(c, points, width):
    band(c, points, width+5, "526157")
    band(c, points, width, "8a8473")
    band(c, points, max(5, width-5), "a49983")


def path_slabs(c, area):
    x, y, width, height = area
    c.rect(x, y, width, height, "76776e")
    c.rect(x+2, y+2, width-4, height-4, "a59a88")
    if width > height:
        c.rect(x, y+height-3, width, 2, "c4b69f")
        for seam in range(x+21, x+width-4, 23): c.rect(seam, y+3, 1, height-6, "7e7a70")
    else:
        c.rect(x+width-3, y, 2, height, "c4b69f")
        for seam in range(y+21, y+height-4, 23): c.rect(x+3, seam, width-6, 1, "7e7a70")


def pocket_parks(c, world):
    for area in world["parks"]:
        if area == world["redditGrounds"]:
            continue
        x, y, w, h = area
        lawn(c, (x, y, w, h), x+y)
        path(c, [(x+3, y+h//2), (x+w//4, y+h//2-12), (x+w//2, y+h//2),
                 (x+w*3//4, y+h//2+14), (x+w-3, y+h//2)], 13)
        path(c, [(x+w//2+17, y+3), (x+w//2, y+h//2), (x+w//2+22, y+h-3)], 10)
        rng = random.Random(x)
        for half in (w//4, w*3//4):
            px, py = x+half, y+h//2
            c.rect(px-11, py+20, 24, 6, "414b48")
            c.rect(px-11, py+17, 24, 5, "ab896c")
            c.rect(px-9, py+18, 20, 1, "d5ae83")
            planting(c, px+24, py+26, 9, rng)


def frontage(c, world):
    access = { "shop": "shop", "momo": "chase", "print": "usb", "mall": "megaMall", "faa": "faaHq" }
    for b in world["buildings"]:
        if b.get("hidden") or b.get("feature") or b["x"] > 3800:
            continue
        x, y, w, d = (b[k] for k in ("x", "y", "w", "d"))
        c.polygon([(x+7, y+3), (x+w+14, y+1), (x+w+23, y+d+15),
                   (x+15, y+d+19)], "555257")
        c.rect(x-5, y+d-1, w+10, 11, "9f9187")
        c.rect(x-3, y+d+6, w+6, 2, "c5b09c")
        key = access.get(b.get("sign"))
        dx, dy = world[key] if key else (x+w//2, y+d+20)
        door_y = y if dy < y else y+d
        door_x = max(x+12, min(x+w-12, dx))
        door_step = door_y-5 if dy < y else door_y+5
        if (door_x, door_step) != (dx, dy):
            band(c, [(door_x, door_step), (dx, dy)], 27 if key else 18, "aaa092")
        c.rect(door_x-12, door_step-3, 24, 6, "756b65")
        c.rect(door_x-9, door_step-2, 18, 2, "d6beaa")
        rng = random.Random(x+y)
        if b["style"] in ("house", "shop", "brick"):
            for offset in (-26, 26):
                planting(c, door_x+offset, door_step, 6, rng)


def cedar_homestead(c, yard):
    _, north, _, height = yard["bounds"]
    lawn = yard["lawn"]
    c.polygon([(x+4, y+2) for x, y in lawn], "435948")
    c.polygon(lawn, "678259")
    # Follow the irregular edge so the mown bands fade into the woods.
    edges = list(zip(lawn, lawn[1:]+lawn[:1]))
    rng = random.Random(6185)
    for row in range(north+6, north+height-5, 3):
        middle = row+1
        intersections = sorted(round(x+(middle-y)*(u-x)/(v-y)) for (x, y), (u, v) in edges
                               if min(y, v) <= middle < max(y, v))
        for left, right in zip(intersections[::2], intersections[1::2]):
            shade = "70895f" if (row-north)//32%2 else "68835a"
            c.rect(left+5, row, right-left-10, 3, shade)
            for px in range(left+8, right-8, 25):
                c.rect(px+rng.randrange(8), row, 2, 1, rng.choice(("627d55", "779165", "809769")))
    for span in yard["fences"]:
        for (x, y), (u, v) in zip(span, span[1:]):
            c.line(x+3, y+2, u+3, v+2, "52664c", 4)
            c.line(x, y-7, u, v-7, "3f332b", 2)
            c.line(x, y-4, u, v-4, "49392f", 2)
            c.line(x, y, u, v, "524035", 3)
            n = max(1, round(math.hypot(u-x, v-y)/23))
            for mark in range(n):
                px, py = round(x+(u-x)*mark/n), round(y+(v-y)*mark/n)
                c.rect(px-1, py-10, 4, 12, "3e322c")
                c.rect(px-1, py-10, 3, 2, "795f4d")


def cedar_driveways(c, yard):
    for drive, width in ((yard["drive"], 29), (yard["garageTurnout"], 19)):
        band(c, drive, width, "6f5741")
        band(c, drive, width-7, "96714f")
        for x, y in drive:
            c.grain(x-7, y-6, 14, 12, ["7f5c43", "b28860", "a77d57"], 15, x+y)


def cedar_yards(c, world):
    cedar_homestead(c, world["jbYard"])
    for b in world["buildings"]:
        x, y, w, d = (b[k] for k in ("x", "y", "w", "d"))
        if b.get("style") != "house" or not (5480 < x < 6460 and 434 < y < 922):
            continue
        lawn(c, (x-15, y-18, w+31, d+47), x, beds=False)
        c.rect(x+4, y+3, w+7, d+8, "495954")
        drive = x+w//2-19
        c.rect(drive, y+d-4, 39, 33, "6b6d64")
        c.rect(drive+3, y+d-4, 33, 33, "a29881")
        for row in range(y+d+7, y+d+28, 10):
            c.rect(drive+3, row, 33, 2, "8a8572")
        c.rect(drive-6, y+d+17, 4, 6, "d0b48c")
        c.rect(drive-10, y+d+11, 12, 7, "824e56")
        rng = random.Random(x)
        for px in (x+7, x+26, x+w-25, x+w-7):
            planting(c, px, y+d+16, 8, rng)
        for px in range(x+3, x+w, 10):
            c.rect(px, y-8, 6, 3, "7d786c")


def plazas(c, world):
    for landmark in world["buildings"]:
        if not landmark.get("landmark"):
            continue
        x, y, width, depth = (landmark[key] for key in ("x", "y", "w", "d"))
        sculpture = landmark["feature"] == "sculpture"
        border = 18 if sculpture else 30
        left, top = x-border, y-border
        right, bottom = x+width+border, y+depth+border
        c.polygon([(left, top+10), (left+10, top), (right-10, top), (right, top+10),
                   (right, bottom-10), (right-10, bottom), (left+10, bottom), (left, bottom-10)], "6a7570")
        c.rect(left+5, top+9, right-left-10, bottom-top-18, "a19785")
        c.rect(left+9, top+5, right-left-18, bottom-top-10, "a19785")
        c.rect(x-6, y-5, width+12, depth+10, "bbae9b")
        c.rect(x-4, y-3, width+8, depth+6, "797c75")
        for yy in range(top+14, bottom-7, 11):
            c.rect(left+7, yy, right-left-14, 1, "847f74")
            for xx in range(left+12+(yy//11)%2*8, right-8, 16):
                c.rect(xx, yy-7, 1, 7, "888477")
        c.line(left+13, top+7, right-13, top+7, "c8b5a0", 2)
        c.line(left+13, bottom-6, right-13, bottom-6, "7d817a", 2)


def harbor_workyard(c):
    x, y = 2599, 1839
    c.rect(x, y, 208, 41, "555b61")
    c.rect(x+2, y+2, 204, 3, "8b8578")
    c.rect(x+4, y+7, 198, 20, "626462")
    for px in range(x+7, x+194, 12):
        c.line(px, y+25, px+8, y+12, "d2a961", 2)
    c.text(x+5, y+31, "LOADING", "e0c7a0")
    c.rect(2595, 1881, 395, 9, "88867b")
    c.rect(3065, 1881, 454, 9, "88867b")
    c.rect(3604, 1881, 159, 9, "88867b")
    for rail_x, rail_w in ((2595, 395), (3065, 454), (3604, 159)):
        c.rect(rail_x, 1887, rail_w, 3, "a9a294")
        for px in range(rail_x+9, rail_x+rail_w-6, 29):
            c.rect(px, 1884, 5, 9, "575d60")


def south_shore(c, world):
    x, y, end, width = world["shoreRoad"]
    water_x, water_y, water_w, water_h = world["water"]
    bank = water_y+water_h
    top = y-width//2
    # The two inland streets meet the waterfront road. A continuous seawall and
    # pedestrian promenade occupy the strip between the carriageway and the slip.
    seawall_end = min(water_x+water_w, world["outer"]["creek"][0])
    c.rect(water_x, bank-4, seawall_end-water_x, top-bank+4, "78827c")
    c.rect(water_x, bank-3, seawall_end-water_x, 6, "a2a394")
    promenade = top-bank-4
    c.rect(water_x, bank+4, seawall_end-water_x, promenade, "9b9481")
    c.rect(water_x, top-1, seawall_end-water_x, 1, "b6aa92")
    for along in range(water_x+6, seawall_end-4, 22):
        c.rect(along, bank+4, 1, promenade-1, "7b786e")
        c.rect(along, bank+2, 4, 5, "4f585a")
    for along in range(water_x+118, seawall_end-12, 208):
        c.rect(along-9, bank+5, 18, 3, "6d675e")
        c.rect(along-8, bank+4, 16, 2, "afa080")
    c.rect(x, top-2, end-x, width+4, "89897d")
    c.rect(x, top, end-x, width, "414953")
    c.grain(x, top, end-x, width, ["474f59", "4b4c53", "3a424d"], 29, 2164)
    c.rect(x+50, top+3, end-x-40, 2, "626565")
    for along in range(x+57, end-45, 29):
        c.rect(along, y-1, 13, 2, "d7a972")
    for center, span in world["vertical"]:
        if not x < center <= end:
            continue
        if center == end:
            c.rect(end, top, span//2, width, "414953")
        for along in range(center-span//2+11, center+span//2-5, 8):
            c.rect(along, y+width//2+6, 4, 6, "b4ac9b")
    c.text(x+118, y+3, "BREAKWATER DRIVE", "bab3a2")
