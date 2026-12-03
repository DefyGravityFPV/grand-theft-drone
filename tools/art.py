"""Deterministic, original pixel art using only Python's standard library."""

import math
import random
import struct
import wave
import zlib
from pathlib import Path
from shutil import copyfile
import advertising
import beer_art
import venue_art
import airspace_art
import brands
import outskirts_art
import campaign_art
import park_art
import street_art
import workshop_art
import djx_art
import academy_art
import music


FONT = {
    "A": "0e11111f111111", "B": "1e11111e11111e", "C": "0f10101010100f",
    "D": "1e11111111111e", "E": "1f10101e10101f", "F": "1f10101e101010",
    "G": "0f10101711110f", "H": "1111111f111111", "I": "1f04040404041f",
    "J": "0702020212120c", "K": "11121418141211", "L": "1010101010101f",
    "M": "111b1515111111", "N": "11191915131311", "O": "0e11111111110e",
    "P": "1e11111e101010", "Q": "0e11111115120d", "R": "1e11111e141211",
    "S": "0f10100e01011e", "T": "1f040404040404", "U": "1111111111110e",
    "V": "11111111110a04", "W": "11111115151b11", "X": "11110a040a1111",
    "Y": "11110a04040404", "Z": "1f01020408101f", "0": "0e11131519110e",
    "1": "040c040404040e", "2": "0e11010204081f", "3": "1e01010601011e",
    "4": "02060a121f0202", "5": "1f10101e01011e", "6": "0e10101e11110e",
    "7": "1f010204080808", "8": "0e11110e11110e", "9": "0e11110f01010e",
    ".": "00000000000004", ",": "00000000000408", ":": "00040400040400", "?": "0e110102040004",
    "-": "0000001f000000", "/": "01010204081010",
    "'": "04040800000000", "&": "0c12140a15120d",
    "+": "0004041f040400", "$": "040f140e051e04",
    "r": "00001619101010", "f": "0608081e080808",
    "p": "001e11111e1010", "v": "00001111110a04",
}


def rgb(color):
    return bytes.fromhex(color.ljust(8, "f"))


class Canvas:
    def __init__(self, width, height, color="00000000"):
        self.w, self.h = width, height
        self.data = bytearray(rgb(color) * (width * height))

    def rect(self, x, y, w, h, color):
        a, b = max(0, x), min(x + w, self.w)
        if b <= a:
            return
        line = rgb(color) * (b - a)
        for row in range(max(0, y), min(y + h, self.h)):
            start = (row * self.w + a) * 4
            self.data[start:start + len(line)] = line

    def line(self, x, y, u, v, color, thickness=1):
        steps = max(abs(u-x), abs(v-y), 1)
        for i in range(steps + 1):
            self.rect(round(x + (u-x)*i/steps), round(y + (v-y)*i/steps),
                      thickness, thickness, color)

    def polygon(self, points, color):
        for y in range(max(0, min(y for _, y in points)), min(self.h, max(y for _, y in points)+1)):
            edges = []
            for (x1, y1), (x2, y2) in zip(points, points[1:] + points[:1]):
                if min(y1, y2) <= y < max(y1, y2):
                    edges.append(round(x1 + (y-y1)*(x2-x1)/(y2-y1)))
            edges.sort()
            for a, b in zip(edges[::2], edges[1::2]):
                self.rect(a, y, b-a+1, 1, color)

    def circle(self, x, y, r, color):
        for row in range(-r, r+1):
            w = math.isqrt(r*r-row*row)
            self.rect(x-w, y+row, 2*w+1, 1, color)

    def text(self, x, y, label, color, scale=1, gap=1, uppercase=True, pixels=None):
        width, height = pixels or (5*scale, 7*scale)
        tracking = gap if pixels else gap*scale
        columns = [i*width//5 for i in range(6)]
        rows = [i*height//7 for i in range(8)]
        for char in label.upper() if uppercase else label:
            if char == " ":
                x += ((width+1)//2 if pixels else width)+tracking
                continue
            glyph = bytes.fromhex(FONT.get(char, "00000000000000"))
            for row, bits in enumerate(glyph):
                for col in range(5):
                    if bits & (16 >> col):
                        self.rect(x+columns[col], y+rows[row],
                                  columns[col+1]-columns[col], rows[row+1]-rows[row], color)
            x += width+tracking

    def grain(self, x, y, w, h, colors, density, seed):
        rng = random.Random(seed)
        for _ in range(w*h//density):
            self.rect(x+rng.randrange(w), y+rng.randrange(h), rng.choice([1, 1, 2, 3]),
                      1, rng.choice(colors))

    def crop(self, x, y, w, h):
        out = Canvas(w, h)
        for i in range(h):
            start = ((y+i)*self.w + x)*4
            out.data[i*w*4:(i+1)*w*4] = self.data[start:start+w*4]
        return out

    def rotate(self):
        out = Canvas(self.h, self.w)
        for y in range(self.h):
            for x in range(self.w):
                start = 4*(y*self.w+x)
                dest = 4*(x*self.h+(self.h-y-1))
                out.data[dest:dest+4] = self.data[start:start+4]
        return out

    def png(self, path, opaque=False):
        def chunk(kind, data):
            return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind+data))

        channels = 3 if opaque else 4
        stride = self.w * channels
        data = self.data
        if opaque:
            data = bytearray(stride*self.h)
            data[::3], data[1::3], data[2::3] = self.data[::4], self.data[1::4], self.data[2::4]
        # A Sub filter is effective for flat colors and small variations.
        rows = bytearray()
        for i in range(self.h):
            row = data[i*stride:(i+1)*stride]
            rows.extend(b"\x01" + row[:channels])
            rows.extend((b-a) & 255 for a, b in zip(row, row[channels:]))
        header = struct.pack(">IIBBBBB", self.w, self.h, 8, 2 if opaque else 6, 0, 0, 0)
        path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) +
                         chunk(b"IDAT", zlib.compress(rows, 8)) + chunk(b"IEND", b""))


def pavement(c, x, y, w, h, seed, tint=("817574", "8d807d", "675e62")):
    main, light, dark = tint
    c.rect(x, y, w, h, dark)
    c.rect(x+2, y+2, w-4, h-5, light)
    c.rect(x+4, y+4, w-8, h-8, main)
    for yy in range(y+6, y+h-6, 13):
        c.rect(x+4, yy, w-7, 1, dark)
        for xx in range(x+10+(yy//13%2)*10, x+w-5, 22):
            c.rect(xx, yy, 1, 13, dark)
    c.grain(x+4, y+4, w-8, h-8, [light, dark], 68, seed)


def districts(c, world):
    park_art.draw(c, world)

    x, y = world["devAlley"]
    c.rect(x-64, y-19, 128, 36, "40494b")
    c.grain(x-63, y-18, 126, 34, ["4d5555", "384443", "565956"], 27, 863)
    c.rect(x-62, y-22, 124, 4, "313942")
    for column in (x-59, x+53):
        c.rect(column+2, y-19, 9, 31, "344044")
        c.rect(column, y-19, 8, 25, "6e6d63")
        c.rect(column, y+2, 8, 3, "c69b64")
    c.polygon([(x-45, y-1), (x-29, y-18), (x-12, y-1)], "52686a")
    c.polygon([(x-26, y-12), (x-21, y-1), (x-32, y-1)], "303d44")
    c.rect(x-2, y-9, 32, 10, "73604d")
    c.rect(x+2, y-12, 13, 8, "373c41")
    c.rect(x+3, y-11, 11, 4, "7fae9d")
    c.rect(x+18, y-6, 8, 5, "c5af7e")
    c.rect(x-36, y+8, 73, 10, "343c47")
    c.text(x-32, y+9, "PATCH ALLEY", "e3c29e")


def expansion_scenery(c, world):
    def sign(x, y, label, accent):
        width = len(label)*6+12
        c.rect(x, y+2, width+2, 17, "363b43")
        c.rect(x, y, width, 16, "2f3a41")
        c.rect(x, y, width, 2, accent)
        c.text(x+6, y+5, label, accent)

    def mat(x, y, accent):
        c.circle(x+2, y+2, 15, "364449")
        c.circle(x, y, 15, accent)
        c.circle(x, y, 12, "3c5455")
        c.rect(x-6, y-5, 12, 1, accent)
        c.rect(x-5, y-5, 1, 10, accent)
        c.rect(x+4, y-5, 1, 10, accent)
        c.rect(x-5, y, 10, 1, accent)

    x, y = world["meadowArena"]
    left, top, width, height = world["meadowField"]
    c.rect(left, top, width, height, "70826a")
    for row in range(top+12, top+height-9, 24):
        c.rect(left+9, row, width-18, min(24, top+height-9-row),
               "516e5a" if (row-top)//24 % 2 else "57765f")
    c.grain(left+10, top+14, width-21, height-26, ["64806a", "4d6858", "6d856e"], 39, 440)
    c.rect(left+13, top+20, width-26, 2, "a4aa86")
    c.rect(left+13, top+height-19, width-26, 2, "a4aa86")
    c.rect(left+13, top+22, 2, height-42, "a4aa86")
    c.rect(left+width-15, top+22, 2, height-42, "a4aa86")
    outskirts_art.race_lane(c, world["expansionCourses"]["meadowArena"], 47,
                            "426459", "98a478", "718961", "acc094", "e0cba6", pitch=164)
    for gx, gy, *_ in world["expansionCourses"]["meadowArena"]:
        # Gate footprints are round so they do not contradict the raised gate's heading.
        c.circle(gx, gy, 4, "bfa77d")
    for px in range(left+78, left+width-79, 34):
        c.rect(px, top+9, 13, 4, "a59873")
    c.rect(left-21, y-7, x-left+19, 14, "9b8f77")
    mat(x, y, "e4bb73")
    sign(x-48, y+23, "MEADOW FLIGHT FIELD", "eacd98")
    c.rect(left-10, y+2, 9, 30, "766751")
    c.rect(left-8, y+6, 3, 22, "bda786")

    x, y = world["jbHouse"]
    c.rect(x-24, y-15, 4, 12, "554536")
    c.rect(x-29, y-18, 13, 7, "465951")
    c.rect(x-29, y-18, 11, 2, "7b9180")
    c.rect(x-19, y-18, 2, 4, "c66a59")

    x, y = world["mallService"]
    c.rect(x-24, y-8, 48, 15, "51585d")
    for sx in range(x-22, x+24, 9):
        c.line(sx, y+5, sx+5, y, "e0b97d", 2)
    mat(x, y, "8fd1ba")
    sign(x-70, y-35, "SERVICE", "acd5c9")

    x, y = world["garageDeck"]
    c.rect(x-18, y-22, 142, 4, "55575e")
    for sx in range(x-15, x+122, 15):
        c.rect(sx, y-22, 6, 2, "e4bc79")
    c.rect(x+61, y-28, 66, 3, "827b76")
    for fx in range(x+63, x+129, 12):
        c.rect(fx, y-30, 2, 7, "99a1a0")
    mat(x, y, "efd087")

    wx, wy, ww, wh = world["water"]
    c.rect(wx, wy, ww, wh, "36586d")
    c.grain(wx, wy, ww, wh, ["42667a", "335266", "477184", "304e64"], 31, 711)
    c.rect(wx, wy, ww, 8, "294856")
    c.rect(wx, wy+7, ww, 2, "50767f")
    for line in range(88):
        px = wx+10+(line*131)%(ww-40)
        py = wy+15+(line*17)%(wh-22)
        c.rect(px, py, 8+line%22, 1, "5e8592" if line % 3 else "4d7585")
    for x, y, w, h in world["piers"]:
        c.rect(x+4, y+4, w+3, h+3, "2f4553")
        c.rect(x, y, w, h, "604f50")
        c.rect(x+3, y, w-6, h-4, "a18a74")
        for yy in range(y+2, y+h-3, 6):
            c.rect(x+2, yy, w-4, 1, "665b59")
        for xx in (x+3, x+w-5):
            for yy in range(y+5, y+h-4, 17):
                c.circle(xx, yy, 3, "47454a")
        hull_x, hull_y = x+w+13, y+38
        c.polygon([(hull_x, hull_y-14), (hull_x+10, hull_y-4), (hull_x+10, hull_y+17),
                   (hull_x-9, hull_y+17), (hull_x-9, hull_y-4)], "263c50")
        c.polygon([(hull_x-1, hull_y-16), (hull_x+7, hull_y-6), (hull_x+7, hull_y+14),
                   (hull_x-9, hull_y+14), (hull_x-9, hull_y-6)], "b3b49b")
        c.rect(hull_x-6, hull_y, 11, 8, "736d68")
        c.line(x+w-3, y+25, hull_x-2, hull_y-10, "c5ad88")

    street_art.south_shore(c, world)

    mat(*world["followPad"], "8cc9c9")
    x, y = world["floodwayHarbor"]
    sign(x-22, y+29, "FLOODWAY HARBOR", "a3d5d1")
    x, y = world["manifestPier"]
    c.rect(x-20, y-6, 31, 5, "696966")
    c.rect(x-21, y-9, 32, 5, "9e8068")
    c.rect(x-17, y-6, 2, 8, "655254")
    c.rect(x+5, y-6, 2, 8, "655254")


def downtown(map_data, target):
    w, h, tile = (map_data[k] for k in ("width", "height", "tile"))
    c = Canvas(w, h, "3c514d")
    c.grain(0, 0, w, h, ["435b53", "465950", "2e4545", "566157"], 30, 31)
    outskirts_art.ground(c, map_data)
    campaign_art.ground(c, map_data)
    street_art.sidewalks(c, map_data)
    street_art.pavement(c, map_data)
    street_art.road_surface(c, map_data)
    street_art.road_markings(c, map_data)
    street_art.junctions(c, map_data)
    street_art.street_marks(c, map_data)
    for index, block in enumerate(map_data["blocks"]):
        pavement(c, *block, index+81)
    street_art.pocket_parks(c, map_data)
    for x, y, ww, hh in map_data["lots"]:
        c.rect(x, y, ww, hh, "50545c")
        for xx in range(x+10, x+ww-3, 16):
            c.rect(xx, y+5, 1, hh-11, "b1a482")
    street_art.frontage(c, map_data)
    street_art.cedar_yards(c, map_data)
    alley_x, alley_y = map_data["dumpster"]
    c.rect(alley_x-23, alley_y-312, 53, 409, "535059")
    c.line(alley_x-19, alley_y-310, alley_x-19, alley_y+93, "62575d", 2)
    c.grain(alley_x-22, alley_y-309, 51, 401, ["716972", "434450", "7e6d60"], 27, 56)
    sx, sy = map_data["shop"]
    c.rect(sx-30, sy-16, 62, 29, "403f4a")
    c.rect(sx-27, sy-13, 56, 23, "584a66")
    brands.mark(c, "shop", sx, sy-2, 25, "584a66")
    c.rect(sx-11, sy-20, 22, 6, brands.PURPLE)
    sx, sy = map_data["usb"]
    c.rect(sx-48, sy-26, 96, 43, "33464f")
    c.rect(sx-46, sy-24, 92, 39, "546662")
    c.rect(sx-46, sy-24, 92, 2, "edbd77")
    brands.mark(c, "print", sx-33, sy-10, 19, "546662")
    c.text(sx-20, sy-18, "PRINT SHOP", "ffdb9c")
    c.text(sx-26, sy-4, "PICKUP", "e8e9cc")
    c.line(sx+15, sy, sx+25, sy, "f2c788", 2)
    c.line(sx+21, sy-4, sx+25, sy, "f2c788", 2)
    c.line(sx+21, sy+4, sx+25, sy, "f2c788", 2)
    for b in map_data["buildings"]:
        if b.get("hidden") or b.get("feature"):
            continue
        x, y, bw, bd = (b[k] for k in ("x", "y", "w", "d"))
        c.rect(x+5, y+5, bw+7, bd+7, "514b56")
        c.rect(x-3, y-3, bw+6, bd+6, "a29187")
        c.rect(x, y, bw, bd, "554f59")
        for px in range(x+7, x+bw-8, 21):
            c.rect(px, y+bd+2, 5, 1, "c5ab93")
    yard_x, yard_y, yard_w, yard_h = map_data["jbYard"]["bounds"]
    for x, y in map_data["trees"]:
        if yard_x-30 < x < yard_x+yard_w+40 and yard_y-35 < y < yard_y+yard_h:
            c.circle(x+3, y+2, 16, "567152")
            c.circle(x, y+1, 8, "58694c")
        else:
            c.rect(x-12, y-9, 24, 19, "4b4d49")
            c.rect(x-10, y-7, 20, 15, "675e58")
    for x, y in map_data["lights"]:
        c.rect(x-3, y-3, 7, 6, "676165")
    for x, y in ((330, 851), (411, 807), (506, 828), (879, 848), (1706, 864), (1170, 1173)):
        c.rect(x, y, 6, 3, "b59885")
        c.rect(x+2, y, 2, 2, "dcc9a1")
    c.text(473, 1052, "CAPACITOR AVE", "b6a391")
    c.text(231, 390, "SOLDER ST", "a9aaa0")
    districts(c, map_data)
    expansion_scenery(c, map_data)
    street_art.harbor_workyard(c)
    outskirts_art.scenery(c, map_data)
    campaign_art.scenery(c, map_data)
    workshop_art.street(c, map_data)
    for walk in map_data.get("walkways", ()):
        street_art.path_slabs(c, walk)
    street_art.cedar_driveways(c, map_data["jbYard"])
    outskirts_art.finish_stripe(c, map_data["expansionCourses"]["jbInvitational"], 32, "ebd7ac", "576b59")
    brands.storefronts(c, map_data)
    djx_art.plaza(c, map_data)
    academy_art.approach(c, map_data)
    street_art.plazas(c, map_data)
    venue_art.sidewalk(c, map_data)
    venue_art.venues(c, map_data)
    street_art.police_bay(c, *map_data["faaParking"])
    for yy in range(h//tile):
        for xx in range(w//tile):
            # Two source pixels of apron avoid seams when the LCD rounds scaled tiles.
            x, y = xx*tile, yy*tile
            c.crop(x, y, min(tile+2, w-x), min(tile+2, h-y)).png(
                target / f"g{xx}_{yy}.png", opaque=True)


def room_tiles(canvas, room, target):
    width, height, tile = (room[k] for k in ("width", "height", "tile"))
    for yy in range(height//tile):
        for xx in range(width//tile):
            x, y = xx*tile, yy*tile
            canvas.crop(x, y, min(tile+2, width-x), min(tile+2, height-y)).png(
                target / f"{room['background']}{xx}_{yy}.png", opaque=True)


def interior(room, target):
    left, right, top, bottom = (room[key] for key in ("left", "right", "top", "bottom"))
    c = Canvas(room["width"], room["height"], "252732")
    c.rect(left-15, top-16, right-left+30, bottom-top+25, "373141")
    c.rect(left-9, top-10, right-left+18, bottom-top+16, "6f5552")
    c.rect(left, top, right-left, bottom-top, "6f6265")
    for y in range(top, bottom, 49):
        for x in range(left, right, 64):
            tone = ["8e7a76", "8a7773", "826f70", "8b7472"][(x//64+y//49)%4]
            c.rect(x+1, y+1, min(63, right-x-1), min(48, bottom-y-1), tone)
    c.grain(left+1, top+1, right-left-2, bottom-top-2, ["aa8e83", "836d65", "8e7a75"], 145, 9)

    loop = outskirts_art.dirt_line(room["gates"])
    for width, ink in ((90, "a88e83"), (85, "303a4e"), (76, "455b71"), (60, "4f6579")):
        outskirts_art.band(c, loop, width, ink)
    outskirts_art.arrows(c, loop, "bedcd9", pitch=171, size=13)
    for gate in room["gates"]:
        x, y = gate[:2]
        c.circle(x, y, 5, "68919a")

    for x, y, w, h, ink in (
        (35, 120, 144, 97, "d2a2ee"),
        (410, 252, 260, 222, "dbb690"),
        (726, 269, 184, 113, "eea1c8"),
    ):
        c.rect(x, y, w, h, "41384a")
        c.rect(x+4, y+4, w-8, h-8, "56475b")
        c.rect(x, y+h-4, w, 2, ink)
    for xx in range(755, 882, 7):
        c.rect(xx, 277, 5, 3, ("f283b9", "a694ff", "69d9df", "88e7aa")[xx//7%4])
        c.rect(xx+2, 282, 3, 4, "795d8d")
    tx, ty = room["talk"]
    c.circle(tx, ty, 12, "423e51")
    c.circle(tx, ty, 9, "aa8cb8")
    c.circle(tx, ty, 6, "574663")
    sx, sy = room["solderBench"]
    c.rect(sx-53, sy-19, 106, 37, "343c44")
    c.rect(sx-52, sy-18, 104, 2, "d6aa78")
    for pad in (-16, -5, 6, 17):
        c.circle(sx+pad, sy-9, 3, "8a745b")
        c.circle(sx+pad, sy-9, 1, "f5d4a1")

    entry_x, entry_y = room["entry"]
    for row in range(2):
        for col in range(8):
            if (row+col) % 2 == 0:
                c.rect(entry_x-24+col*6, entry_y-44+row*6, 6, 6, "bbd3c4")

    # Bench mats, aisle lighting, and marked egress.
    brands.mark(c, "shop", 63, 173, 42, "56475b")
    c.rect(entry_x+106, entry_y-72, 104, 69, "3e354a")
    c.rect(entry_x+106, entry_y-72, 104, 2, brands.PURPLE)
    brands.mark(c, "shop", entry_x+158, entry_y-37, 78, "3e354a")
    for x in range(35, right-12, 27):
        c.rect(x, top-6, 11, 3, "bc9a79")
    c.rect(entry_x-38, bottom-13, 76, 25, "263945")
    c.rect(entry_x-32, bottom-10, 64, 16, "80d4b0")
    c.rect(entry_x-26, bottom-7, 52, 13, "1d393b")
    c.rect(entry_x-23, bottom+2, 46, 4, "b6e4c3")
    c.rect(entry_x-26, entry_y-20, 52, 7, "515b59")
    c.polygon([(entry_x-12, entry_y-22), (entry_x+12, entry_y-22),
               (entry_x+12, entry_y-19), (entry_x, entry_y-11), (entry_x-12, entry_y-19)], "afe5bb")
    venue_art.shop(c, room)
    room_tiles(c, room, target)


def mall(room, target):
    width, height = room["width"], room["height"]
    c = Canvas(width, height, "252631")
    l, r, t, b = (room[k] for k in ("left", "right", "top", "bottom"))
    c.rect(l-10, t-10, r-l+20, b-t+18, "944d59")
    c.rect(l-4, t-4, r-l+8, b-t+8, "c7aca1")
    c.rect(l, t, r-l, b-t, "a49a90")
    for y in range(t, b, 34):
        for x in range(l, r, 34):
            shade = ("c4bdb0", "cbbeb1", "bab9b6", "d0c3b5")[(x//34+y//34)%4]
            c.rect(x+1, y+1, min(33, r-x-1), min(33, b-y-1), shade)
    for aisle_y in room["crossAisles"]:
        c.rect(l+25, aisle_y-31, r-l-50, 62, "a3a8a8")
        c.line(l+25, aisle_y-30, r-25, aisle_y-30, "747f88", 2)
        c.line(l+25, aisle_y+30, r-25, aisle_y+30, "b2bcc0", 2)
    for x, y, width, height in room["cartCrossings"]:
        c.rect(x-2, y-2, width+4, height+4, "82878d")
        for stripe in range(x+4, x+width-4, 15):
            c.rect(stripe, y+2, 8, height-4, "d2c2a6")
    for x in range(214, 1320, 61):
        c.rect(x, 787, 28, 4, "ad6268")
    for fixture in room["buildings"]:
        x, y, w, h = (fixture[k] for k in ("x", "y", "w", "d"))
        c.rect(x-5, y-5, w+10, h+10, "908789")
        c.rect(x-3, y-3, w+6, h+6, "767984")
        if fixture["style"] == "carts":
            for offset in range(5, h, 12):
                c.rect(x, y+offset, w, 2, "b45f66")
    pad_x, pad_y = room["pad"]
    c.rect(pad_x-29, pad_y-22, 58, 42, "304654")
    c.rect(pad_x-25, pad_y-18, 50, 34, "527d79")
    c.text(pad_x-18, pad_y-4, "PICKUP", "f5e6c9")
    brands.supermarket(c, room)
    venue_art.superstore(c, room)
    room_tiles(c, room, target)


def vehicle(index):
    body, light = [("a95b63", "d17d78"), ("4d9098", "86b8b9"),
                   ("c4915c", "edd798"), ("65769a", "9ca5bb"),
                   ("d4c9b2", "f0e4d0"), ("dca237", "ffdb7b"),
                   ("6e8c6f", "a4b695"), ("303c56", "ecdfcc")][index]
    c = Canvas(38, 22)
    c.rect(5, 6, 32, 15, "22273490")
    for x in (8, 26):
        c.rect(x, 3, 5, 3, "272833")
        c.rect(x, 17, 5, 3, "272833")
    c.polygon([(4, 8), (8, 5), (31, 5), (34, 8), (34, 16), (30, 18),
               (8, 18), (4, 15)], "232a38")
    c.rect(7, 7, 25, 10, body)
    c.rect(8, 7, 21, 2, light)
    c.rect(12, 8, 15, 8, "242d40")
    c.rect(15, 9, 9, 6, light)
    c.rect(16, 10, 7, 4, body)
    if index == 4:
        c.rect(5, 5, 24, 13, body)
        c.rect(6, 5, 20, 2, light)
        c.rect(9, 8, 14, 7, light)
        c.rect(15, 8, 11, 2, "ab665e")
        c.rect(25, 7, 4, 9, "48546b")
        c.rect(8, 8, 1, 7, "9b9690")
    elif index == 5:
        c.rect(15, 7, 10, 8, "292c38")
        c.rect(16, 8, 8, 6, "fff0be")
        c.rect(17, 10, 6, 1, "5f4d37")
        for px in range(10, 28, 4):
            c.rect(px, 15, 2, 2, "68512d")
    elif index == 6:
        c.rect(8, 8, 10, 8, "364748")
        for px in (10, 13, 16):
            c.rect(px, 9, 1, 6, "6e7b67")
        c.rect(20, 7, 8, 10, "253a45")
        c.rect(20, 8, 5, 8, light)
    elif index == 7:
        c.rect(13, 6, 15, 11, light)
        c.rect(14, 7, 13, 9, "253650")
        c.text(13, 8, "FAA", "fff1d6", gap=0)
        c.rect(8, 5, 5, 13, "20283e")
        c.rect(9, 5, 3, 5, "e95c6a")
        c.rect(9, 13, 3, 5, "72b7ea")
    c.rect(29, 7, 4, 2, "ffe8b5")
    c.rect(29, 15, 4, 2, "ffe8b5")
    c.rect(5, 8, 2, 2, "f9917e")
    c.rect(5, 15, 2, 2, "f9917e")
    return c


def character(index, frame, direction):
    skin, jacket, highlight, hair = [
        ("d59873", "b68067", "d69c83", "60434b"),
        ("e0ae99", "9a6383", "c596b0", "79595e"),
        ("ad725d", "396a6d", "78a29e", "292b3e"),
        ("d2a17c", "8d7eb1", "d0abda", "41364e"),
        ("d99b71", "3d547b", "81a6cb", "413044"),
        ("bd875e", "515751", "888566", "352c2b"),
        ("c18a64", "965740", "f1b691", "5c382e"),
        ("dfae8a", "567e80", "8fd7c1", "dfae8a"),
        ("d3a285", "3d587e", "8bb7e0", "70504a"),
        ("d59e80", "684777", "ceaff2", "553846"),
        ("8b4a32", "4c6451", "93cf9f", "30282b"),
        ("b77a51", "ba7262", "ecb293", "38303a"),
        ("dcba9e", "4c6884", "a0bbb6", "e3d4b5"),
        ("d8ab80", "736341", "dbc27b", "4d3b39"),
        ("c18b70", "4e756e", "82d7d7", "392d41"),
        ("d99b71", "446e61", "92d8bb", "413044"),
        ("d99b71", "787340", "f2bf76", "413044"),
        ("d99b71", "744459", "faa1ba", "413044"),
        ("d6a178", "2c4262", "7798bd", "754b38"),
        ("dba478", "303748", "3d7ddd", "2a5ac0"),
        ("eab189", "a5537a", "e58aa7", "bd7a52"),
        ("a96951", "64508d", "a97ec3", "2e2533"),
        ("bd876c", "4f7b70", "9bdbca", "492e2d"),
        ("df9c81", "345570", "a5edf3", "382b40"),
        ("e4ac87", "3a766d", "98dfc1", "62433e"),
        ("ab7758", "a66a3c", "edbf73", "292936"),
        ("d59670", "255854", "66ae9e", "292034"),
        ("e2ab82", "5a72a6", "9cb8d5", "55404a"),
        ("d8a07e", "45424e", "706c7c", "493439"),
        ("d4a080", "b67b38", "e8a85c", "b4a59a"),
    ][index]
    c = Canvas(17, 23)
    c.rect(2, 18, 13, 3, "2b293780")
    sideways = direction in ("e", "w")
    side = 1 if direction == "e" else -1
    c.rect(5, 15, 3, 4+frame*2, "292b3b")
    c.rect(10, 15, 3, 6-frame*2, "292b3b")
    if sideways:
        c.rect(8-side*(2+frame), 19-frame, 5, 2, "202635")
        c.rect(8+side*frame, 16+frame*2, 5, 3, "353044")
    c.rect(3, 8, 11, 7, "2b2938")
    c.rect(4, 8, 9, 8, jacket)
    c.rect(4, 9, 2, 5, highlight)
    c.rect(11, 10, 2, 5, highlight)
    c.rect(1+frame, 12, 2, 3, skin)
    c.rect(14-frame, 11, 2, 3, skin)
    c.rect(5, 1, 7, 8, hair)
    if direction == "n":
        c.rect(6, 3, 5, 2, hair)
        c.rect(6, 8, 5, 6, "3f3643")
        c.rect(7, 9, 3, 3, jacket)
    elif sideways:
        c.rect(6+side, 4, 5, 4, skin)
        c.rect(8+side*4, 5, 2, 2, skin)
        c.rect(8+side*2, 5, 1, 1, "292536")
    else:
        c.rect(6, 4, 5, 4, skin)
        c.rect(6, 5, 1, 1, "292536")
        c.rect(10, 5, 1, 1, "292536")
    if index >= 4 and index not in (6, 7, 11, 13, 19, 20, 21, 23, 24, 25, 26, 27, 28, 29):
        c.rect(5+side*(1 if sideways else 0), 3 if index == 4 else 2, 7, 2, "262538")
        if direction != "n":
            c.rect(6+side*(1 if sideways else 0), 3 if index == 4 else 2, 4, 1, highlight)
        c.rect(11, 1, 1, 2, "343342")
    if index == 19:
        c.rect(5, 1, 7, 2, "3975d6")
        if direction == "n":
            c.rect(7, 2, 6, 2, "2952a6")
        else:
            front = 5+side if sideways else 5
            c.rect(front, 2, 7, 2, "ccd2d4")
            c.rect(front+1, 3, 5, 1, "4b596d")
            c.rect(front+5, 0, 1, 2, "2d3444")
    if index == 5 and direction != "n":
        c.rect(6, 6, 5, 2, hair)
        c.rect(6+side if sideways else 6, 5, 1, 1, "413a3a")
    if index == 6:
        c.rect(3, 8, 11, 7, jacket)
        c.rect(3, 10, 11, 1, highlight)
        c.rect(5, 5, 1, 5, hair)
        c.rect(11, 5, 1, 5, hair)
        if direction != "n":
            c.rect(6+side*2 if sideways else 7, 6, 4, 1, "bb8a55")
    if index == 7 and direction != "n":
        c.rect(6+side if sideways else 6, 5, 5, 1, "363140")
    if index == 28:
        c.rect(5, 1, 7, 2, "55525f")
        c.rect(6+side if sideways else 6, 2, 5, 1, "899b9f")
        c.rect(6, 0, 1, 2, "2b2330")
        c.rect(11, 0, 1, 2, "2b2330")
        c.rect(3, 9, 11, 7, jacket)
        c.rect(3, 9, 2, 6, highlight)
        c.rect(12, 9, 2, 6, highlight)
        if direction == "n":
            c.rect(5, 8, 7, 3, highlight)
            c.rect(6, 9, 5, 2, jacket)
        else:
            face = 6+side if sideways else 6
            c.rect(6, 10, 5, 6, "292a33")
            c.rect(face-1, 4, 7, 3, "242630")
            c.rect(face, 5, 2, 1, "a9ccd3")
            if not sideways:
                c.rect(face+3, 5, 2, 1, "a9ccd3")
            c.rect(face-2, 7, 9, 3, "714737")
            c.rect(face, 7, 4, 1, "9b6748")
            c.rect(face, 10, 5, 2, "9b6748")
            c.rect(face+1, 11, 3, 3, "714737")
            c.rect(face, 11, 1, 2, "80523e")
            c.rect(face+4, 12, 1, 1, "80523e")
            c.rect(face+5, 7, 2, 1, "2b2330")
            c.rect(9, 15, 2, 1, "81b989")
    if index in (11, 13):
        cap = "aa6854" if index == 11 else "93845f"
        c.rect(5, 1, 7, 3, cap)
        if direction != "n":
            c.rect(5+side if sideways else 4, 3, 9, 1, cap)
        if index == 13 and direction != "n":
            c.rect(6, 6, 5, 3, "a49c89")
    if index in (9, 20):
        c.rect(4, 4, 2, 6, hair)
        c.rect(11, 4, 2, 6, hair)
        c.rect(4, 8, 9, 2, highlight)
    if index == 10:
        c.rect(5, 0, 3, 2, hair)
        c.rect(8, 0, 2, 1, "a06343")
        if direction != "n":
            c.rect(8+side*2 if sideways else 7, 7, 3, 1, hair)
        c.rect(4, 11, 7, 1, highlight)
    if index == 18:
        c.line(5, 12, 12, 11, brands.GOLD)
        c.line(5, 13, 12, 12, brands.RED, 2)
    if index == 21:
        c.rect(7, 0, 5, 2, hair)
        if direction != "n": c.rect(11, 7, 1, 2, "e2b870")
    if index == 22:
        c.line(10, 9, 6, 13, "b98549")
    if index == 24:
        c.rect(4, 1, 9, 3, jacket)
        c.rect(5, 2, 7, 1, highlight)
        c.rect(7, 0, 3, 1, jacket)
    if index == 25:
        c.rect(5, 2, 7, 2, "8e7165")
        if direction != "n":
            left = 5+side if sideways else 4
            c.rect(left, 2, 9, 4, "2b203c")
            c.rect(left+1, 3, 3, 2, "a699f1")
            c.rect(left+5, 3, 3, 2, "c8b5fa")
    if index == 26:
        c.rect(5, 0, 7, 3, hair)
        c.rect(9, 1, 3, 1, "cb4e8a")
        c.rect(3, 9, 2, 5, skin)
        c.rect(12, 9, 2, 5, skin)
        c.line(3, 10, 4, 13, "5c3549")
        c.line(13, 10, 12, 13, "5c3549")
        c.rect(6, 8, 1, 5, highlight)
        c.rect(10, 8, 1, 5, highlight)
        c.rect(5, 12, 7, 1, highlight)
        if direction != "n": c.rect(10 if direction == "w" else 6, 7, 1, 1, "dbb18d")
    if index == 27:
        c.rect(5, 1, 7, 3, "26334d")
        if direction != "n":
            c.rect(5+side if sideways else 4, 3, 8, 1, "344463")
            c.rect(7+side if sideways else 7, 2, 3, 1, "e5d0b3")
            c.rect(6+side if sideways else 6, 5, 5, 1, "8c684e")
        c.rect(8, 9, 1, 4, "27364d")
        c.rect(10, 10, 2, 3, "b6d7db")
    if index == 29:
        c.rect(5, 1, 7, 3, "7a3c4c")
        if direction != "n":
            front = 6+side if sideways else 6
            c.rect(front-2, 3, 9, 1, "9f5662")
            c.rect(front, 5, 5, 1, "a7794d")
            c.rect(front+1, 7, 3, 2, hair)
        c.rect(7, 9, 3, 5, "344a59")
    return c


def transit_vehicle(shuttle):
    c = Canvas(56, 24)
    left, right = (7, 49) if shuttle else (3, 53)
    body, stripe, accent = ("945874", "f5ad91", "5a455a") if shuttle else ("358389", "f7dba4", "2d5962")
    c.rect(left+2, 6, right-left, 16, "1a233490")
    for x in (left+5, right-11):
        c.rect(x, 3, 7, 3, "222731")
        c.rect(x, 18, 7, 3, "222731")
    c.polygon([(left, 8), (left+2, 5), (right-4, 5), (right, 8), (right, 16),
               (right-3, 19), (left+2, 19), (left, 16)], "23313f")
    c.rect(left+2, 6, right-left-5, 12, body)
    c.rect(left+3, 8, right-left-8, 2, stripe)
    c.rect(left+3, 16, right-left-8, 1, stripe)
    for x in range(left+4, right-12, 7):
        c.rect(x, 10, 5, 5, "253b4e")
        c.rect(x+1, 10, 3, 1, "84aeb8")
    c.rect(right-11, 8, 7, 8, "263b4d")
    c.rect(right-10, 9, 5, 3, "7c9eaa")
    c.rect(right-8, 13, 4, 2, accent)
    for y in (7, 15):
        c.rect(right-2, y, 2, 2, "fff2b4")
        c.rect(left+1, y, 2, 2, "ed7271")
    return c


def objects(target):
    for index, name in enumerate(("car0", "car1", "car2", "car3", "car4", "car5", "car6", "faa_cruiser")):
        car = vehicle(index)
        for orientation in range(4):
            car.png(target / f"{name}_{orientation}.png")
            car = car.rotate()
    for name, shuttle in (("city_bus", False), ("county_shuttle", True)):
        vehicle_art = transit_vehicle(shuttle)
        for orientation in range(4):
            vehicle_art.png(target / f"{name}_{orientation}.png")
            vehicle_art = vehicle_art.rotate()
    for index in range(30):
        for direction in "snew":
            for frame in range(2):
                character(index, frame, direction).png(target / f"ped{index}_{direction}{frame}.png")
    c = Canvas(44, 49)
    c.rect(14, 39, 28, 7, "22283a75")
    c.rect(21, 32, 5, 14, "5c494c")
    for x, y, r, color in ((23, 20, 19, "314d4d"), (16, 18, 15, "3a5f58"),
                           (28, 17, 13, "426d60"), (15, 15, 9, "527b66"),
                           (26, 12, 10, "64907a"), (13, 12, 5, "739981"),
                           (24, 22, 9, "4d7a6a"), (32, 20, 6, "527e6c")):
        c.circle(x, y, r, color)
    c.grain(11, 10, 21, 21, ["7f9c78", "608c74", "3e665e"], 24, 43)
    c.png(target / "tree.png")
    for opened in range(2):
        c = Canvas(35, 29)
        c.rect(3, 21, 31, 7, "22273988")
        c.rect(5, 8, 24, 18, "242d37")
        c.rect(7, 10, 20, 13, "47645b")
        c.rect(8, 12, 18, 2, "71917a")
        c.rect(7, 22, 20, 2, "314941")
        for x in range(9, 27, 5):
            c.rect(x, 13, 1, 7, "334b48")
        c.rect(3, 6-opened*5, 28, 7, "324a45")
        c.rect(4, 6-opened*5, 25, 2, "8b9c79")
        if opened:
            c.rect(9, 10, 13, 3, "2b2d36")
            c.rect(12, 9, 5, 4, "b57651")
        c.rect(17, 17, 7, 3, "af8e5d")
        c.png(target / f"bin{opened}.png")
    c = Canvas(28, 28)
    for wheel in (6, 22):
        c.rect(wheel-4, 11, 8, 6, "252c39")
        c.rect(wheel-2, 12, 4, 4, "717a82")
    c.line(6, 13, 21, 13, "e58461", 2)
    c.rect(9, 11, 9, 6, "bb684d")
    c.rect(9, 13, 6, 2, "4f5967")
    c.rect(17, 9, 2, 10, "a5aaab")
    c.rect(24, 12, 2, 4, "fff0b6")
    c.rect(2, 12, 2, 4, "c44a52")
    for direction in "eswn":
        c.png(target / f"bike_{direction}.png")
        c = c.rotate()
    c = Canvas(18, 19)
    c.rect(1, 15, 16, 4, "262b3970")
    c.rect(6, 1, 6, 4, "453846")
    c.rect(3, 4, 12, 13, "51404d")
    c.rect(4, 5, 10, 11, "eb895e")
    c.rect(5, 10, 8, 5, "b55d53")
    c.rect(6, 11, 6, 1, "f2be82")
    c.png(target / "backpack.png")
    for index, color in ((0, "fb885c"), (1, "70d0bf"), (3, "e4c982")):
        c = Canvas(24, 24)
        cine = index == 1
        for x, y in ((6, 7), (17, 7), (6, 16), (17, 16)) if cine else ((6, 6), (17, 6), (6, 17), (17, 17)):
            c.circle(x, y, 5, "262839")
            c.circle(x, y, 4, color)
            c.circle(x, y, 3, "344453")
            c.rect(x-2, y, 5, 1, "829aa6")
            c.rect(x, y-2, 1, 5, "b7c9c7")
        c.rect(9, 5, 6, 14, "222738")
        c.rect(10, 10, 4, 7, color)
        if cine:
            c.rect(8, 4, 8, 6, "27283b")
            c.rect(9, 5, 6, 3, "58717d")
            c.rect(11, 5, 3, 2, "c8f6eb")
            c.rect(9, 13, 6, 2, "40565e")
        else:
            c.rect(10, 6, 4, 3, "414c5a")
            c.rect(11, 6, 2, 2, "fff2bf")
        c.png(target / f"drone{index}.png")
    c = Canvas(24, 24)
    for x, y, u, v in ((4, 4, 19, 19), (4, 19, 19, 4)):
        c.line(x-1, y-1, u-1, v-1, "202638", 3)
        c.line(x, y, u, v, "8793aa")
    for x, y, direction in ((4, 4, 1), (19, 4, -1), (4, 19, -1), (19, 19, 1)):
        c.line(x-4, y+2*direction, x+4, y-2*direction, "b4bacb")
        c.rect(x-1, y-1, 3, 3, "323a51")
        c.rect(x, y, 1, 1, "e9ddbc")
    c.polygon([(10, 4), (14, 4), (16, 8), (15, 18), (13, 20), (10, 18), (8, 9)], "252a3d")
    c.rect(10, 10, 5, 7, "575269")
    c.rect(10, 11, 5, 4, "dc7195")
    c.rect(10, 13, 5, 1, "303348")
    c.rect(10, 6, 4, 3, "636a7d")
    c.rect(11, 6, 2, 2, "ffe5b2")
    c.png(target / "drone2.png")
    for name, title, hue in [
        ("tapes", "HOUDINI RECORDS", "d89ebb"), ("slice", "SLICE JOINT", "f69a6d"),
        ("shop", "JB'S FPV", brands.PURPLE),
        ("momo", "MOJO LOFTS", "ed9ca6"), ("noods", "NOODS", "f5c693"),
        ("wash", "WASH", "a9cee8"), ("post", "POST OFFICE", "ddd2b4"),
        ("mall", "RED TAG", "f58183"), ("print", "PRINT SHOP", "ffdb9c"),
        ("parking", "PARKING", "efd087"), ("jbhome", "JB'S HOUSE", "e4bc91"),
        ("docks", "FLOODWAY HARBOR", "a3d5d1"),
        ("stormlab", "FLOODWAY REPAIR CO-OP", "b9d7cf"),
        ("records", "CUTLINE ARCHIVE", "c9b6b0"),
        ("golf", "FOX RUN CLUB", "ebd4a3"),
        ("ranger", "COUNTY RANGERS", "d8d1a1"),
        ("cutaway", "CUTAWAY", "88d8d1"), ("studio", "STUDIO", "9acbbf"),
        ("orchard", "FARM OFFICE", "d1df9b"), ("freight", "FREIGHT", "d9bba3"),
        ("alder", "PROPSTOCK", "eab2cb"), ("pits", "PIT DESK", "b8d3b7"),
        ("swap", "SWAP TENT", "cdd3a0"), ("jam", "WHOOP JAM", "e8b5a1"),
        ("dome", "THUNDERDOME", "f797a7"), ("finals", "FINALS", "ffca95"),
    ]:
        brands.sign(Canvas, name, title, hue).png(target / f"s_{name}.png", opaque=True)
    djx_art.sign(Canvas).png(target / "s_djx.png", opaque=True)
    copyfile(Path(__file__).resolve().parents[1] / "assets/signage/s_academy.png", target / "s_academy.png")
    for name in brands.RETAIL:
        if name not in ("beer", "shrink"):
            brands.retail_sign(Canvas, name).png(target / f"s_{name}.png", opaque=True)
    brands.assets(Canvas, target)


def cover(target):
    c = Canvas(480, 320)
    for y in range(320):
        q = min(1, y/210)
        color = bytes(round(a+(b-a)*q) for a, b in zip((23, 28, 53), (126, 74, 91))).hex()
        c.rect(0, y, 480, 1, color)
    c.circle(337, 119, 87, "d77967")
    for i in range(9):
        y = 113+i*8
        c.rect(248, y, 179, 1+i//3, "9c5867")
    rng = random.Random(19)
    for i in range(31):
        x, y = rng.randrange(480), rng.randrange(12, 125)
        c.rect(x, y, 1+(i%5 == 0), 1, "a48491")
    for i in range(15):
        x, w, y = i*34-9, rng.randrange(24, 53), rng.randrange(150, 226)
        c.rect(x, y, w, 85, "40384b")
        c.rect(x+4, y-5, w-9, 6, "594254")
        for xx in range(x+6, x+w-4, 8):
            for yy in range(y+8, 238, 9):
                if rng.randrange(3) == 0:
                    c.rect(xx, yy, 2, 2, "a87572")
    for x, w, y in ((0, 75, 222), (87, 60, 242), (156, 45, 216), (209, 49, 233),
                    (273, 72, 202), (357, 49, 241), (414, 72, 185)):
        c.rect(x, y, w, 120, "252b42")
        c.rect(x+4, y-7, w-11, 8, "3a3b53")
        for xx in range(x+7, x+w-4, 11):
            for yy in range(y+8, 299, 10):
                if rng.randrange(2):
                    c.rect(xx, yy, 5, 2, rng.choice(["85576b", "b97169", "778b91"]))
    # A flyer silhouette breaks the skyline on the right.
    c.line(328, 171, 425, 110, "161e36", 7)
    c.line(317, 127, 421, 151, "171e36", 8)
    c.line(328, 169, 425, 108, "657385", 2)
    c.line(320, 127, 423, 150, "657385", 2)
    for x, y in ((330, 170), (425, 110), (320, 127), (421, 153)):
        c.polygon([(x-24, y-2), (x-11, y-8), (x+20, y-10), (x+26, y-5),
                   (x+13, y+3), (x-15, y+4)], "262e48")
        c.line(x-20, y-4, x+19, y-7, "888e9c", 1)
    c.polygon([(360, 130), (385, 119), (401, 126), (395, 149), (368, 155),
               (352, 147)], "20273d")
    c.polygon([(360, 132), (384, 121), (395, 127), (380, 138), (358, 142)], "ce6a5f")
    c.rect(383, 137, 10, 7, "101a31")
    c.rect(388, 138, 4, 4, "8ee2cb")
    c.polygon([(0, 300), (480, 260), (480, 320), (0, 320)], "161e31")
    c.line(0, 300, 479, 259, "49455e", 2)
    c.png(target / "cover.png", opaque=True)
    title = Canvas(275, 99)
    title.text(6, 9, "GRAND THEFT", "181d30", 4)
    title.text(2, 4, "GRAND THEFT", "fff1d6", 4)
    title.text(8, 48, "DRONE", "291f33", 7, 1)
    title.text(2, 41, "DRONE", "ff783f", 7, 1)
    title.rect(2, 91, 207, 2, "ff9b60")
    title.png(target / "logo.png")


TONES = {
    "select": [(620, 55)], "progress": [(720, 60), (990, 90)],
    "launch": [(286, 60), (440, 55), (615, 70)], "battery": [(420, 100), (310, 120)],
    "publish": [(523, 90), (659, 90), (784, 100), (1047, 160)],
    "spark": [(155, 85), (113, 105)], "wobble": [(340, 75), (425, 80), (228, 80)],
    "glow": [(440, 90), (659, 100), (880, 130), (1320, 200)], "impact": [(135, 130)],
    "gate": [(780, 45), (1170, 95)], "land": [(193, 65), (127, 115)],
    "intro": [(147, 110), (220, 95), (293, 190)],
    "lap": [(659, 60), (880, 80), (1174, 120)],
    "bikeMount": [(169, 42), (315, 36), (208, 69)],
    "bikePark": [(268, 41), (135, 74)],
    "bikeBlocked": [(248, 68), (156, 102)],
    "track": [(392, 36), (587, 82)],
    "storeRadio": [(278, 42), (196, 74), (344, 63)],
    "shopBump": [(131, 48), (79, 95)],
    "solderJoint": [(218, 24), (607, 31)],
    "benchFault": [(173, 90), (137, 116)],
    "benchClear": [(330, 63), (440, 56), (660, 97)],
    "photo": [(1730, 12), (495, 22)],
    "chargeSet": [(390, 60), (587, 61)],
    "lastLap": [(503, 84), (740, 61), (980, 165)],
    "finishFlag": [(460, 58), (690, 57), (920, 129)],
    "podium": [(523, 76), (784, 78), (1047, 92), (1318, 181)],
}


def write_pcm(path, samples):
    with wave.open(str(path), "wb") as stream:
        stream.setparams((1, 2, 16000, 0, "NONE", "not compressed"))
        stream.writeframes(samples)


def street_audio(target):
    samples = bytearray()
    for i in range(4800):
        time = i/16000
        volume = min(1, i/340, (4800-i)/1300)
        phase = math.tau*time
        tone = math.sin(315*phase)+0.6*math.sin(402*phase)+0.2*math.sin(630*phase)
        samples += struct.pack("<h", int(volume*tone*1900))
    write_pcm(target / "trafficHorn.wav", samples)

    for name, pulses, pitch in (
            ("trafficHornDouble", ((0, 0.23), (0.31, 0.66)), 327),
            ("trafficHornLong", ((0, 0.58),), 285)):
        samples = bytearray()
        for i in range(round(pulses[-1][1]*16000)):
            time = i/16000
            volume = max(max(0, min(1, (time-start)*80, (end-time)*44)) for start, end in pulses)
            phase = math.tau*time
            tone = math.sin(pitch*phase)+0.69*math.sin(1.23*pitch*phase)+0.21*math.sin(2*pitch*phase)
            samples += struct.pack("<h", int(volume*tone*2500))
        write_pcm(target / f"{name}.wav", samples)

    rng = random.Random(628)
    samples = bytearray()
    noise = 0
    for i in range(8800):
        time = i/16000
        volume = math.sin(math.pi*i/8800)**2
        noise = noise*0.87+rng.uniform(-0.13, 0.13)
        engine = math.sin(math.tau*(126-31*time)*time)
        samples += struct.pack("<h", int(volume*(3900*noise+550*engine)))
    write_pcm(target / "streetPass.wav", samples)

    rng = random.Random(779)
    samples = bytearray()
    phase, breath = 0.0, 0.0
    for i in range(4400):
        t = i / 4400
        phase += math.tau * (113 + 28 * math.sin(math.pi * t) - 33 * t) / 16000
        breath = 0.82 * breath + 0.18 * rng.uniform(-1, 1)
        voice = (0.58 * math.sin(phase) + 0.43 * math.sin(2 * phase)
                 + 0.29 * math.sin(4 * phase) + 0.18 * math.sin(6 * phase))
        grit = 0.70 + 0.30 * math.sin(13 * t)
        envelope = math.sin(math.pi * t) ** 0.71
        samples += struct.pack("<h", round(4960 * envelope * (voice * grit + 0.28 * breath)))
    write_pcm(target / "pedGrumble.wav", samples)


def menu_backdrop(target):
    c = Canvas(480, 320)
    for y in range(320):
        t = min(y, 214)/214
        c.rect(0, y, 480, 1, f"{int(29+52*t):02x}{int(23+19*t):02x}{int(48+35*t):02x}")
    c.circle(385, 110, 76, "bf697e")
    for y in range(106, 186, 8):
        c.rect(305, y, 156, 2, "734762")
    for i in range(22):
        x = i*23-8
        h = 29+(i*43)%62
        c.rect(x, 205-h, 19, h+51, "2d283e")
        c.rect(x+2, 209-h, 15, 2, "804b6b")
        for y in range(216-h, 197, 9):
            if (i+y)%3: c.rect(x+5, y, 3, 2, "b47082")
    c.rect(0, 248, 480, 72, "191d35")
    for x in range(-200, 701, 60):
        c.line(240+(x-240)//7, 248, x, 320, "343753")
    for y in (258, 272, 290, 313):
        c.rect(0, y, 480, 1, "4b3b57")
    for x, y, side in ((21, 130, 1), (445, 105, -1)):
        c.polygon([(x, y), (x+5, y+4), (x+side*19, 251), (x+side*11, 251)], "211b32")
        for dx, dy in ((-45, 19), (-41, -8), (-30, -22), (28, -22), (44, -4), (45, 15)):
            c.polygon([(x, y), (x+dx*3//5, y+dy-4), (x+dx, y+dy), (x+dx//2, y+dy+4)], "211b32")
    c.png(target / "menu.png", opaque=True)


def arena_audio(target):
    rng = random.Random(319)
    samples = bytearray()
    wash = 0
    for index in range(16800):
        t = index/16000
        envelope = math.sin(math.pi*t/1.05)**1.4
        grain = rng.uniform(-1, 1)
        wash += (grain-wash)*0.13
        buzz = sum(math.sin(math.tau*(base*t+0.61*math.sin(t*7+voice)))
                   for voice, base in enumerate((165, 185, 211, 239, 276)))
        fanfare = math.sin(math.tau*(261 if t < 0.38 else 392)*t)*max(0, 1-t*1.3)
        samples += struct.pack("<h", int(envelope*(2400*wash + 350*buzz + 1150*fanfare)))
    write_pcm(target / "arenaWin.wav", samples)


def audio(target):
    for effect, tones in TONES.items():
        data = bytearray()
        for hz, ms in tones:
            length = ms*16
            for t in range(length):
                amp = min(1, t/65, (length-t)/220)
                theta = math.tau*t*hz/16000
                data += struct.pack("<h", int(3800*amp*(math.sin(theta)+math.sin(theta*2)*0.19)))
        write_pcm(target / f"{effect}.wav", data)
    breath = tuple(round(value*4600) for value in music.gasp())
    write_pcm(target / "gasp.wav", struct.pack(f"<{len(breath)}h", *breath))
    arena_audio(target)
    write_pcm(target / "theme.wav", music.opening())
    write_pcm(target / "jukebox.wav", music.jukebox())
    write_pcm(target / "jukeboxHipHop.wav", music.jukebox_hiphop())
    write_pcm(target / "jukeboxReggae.wav", music.jukebox_reggae())
    reveal, reveal_mix = music.reveal()
    write_pcm(target / "revealMusic.wav", reveal)
    write_pcm(target / "revealMix.wav", reveal_mix)
    street_audio(target)


def venue_audio(target):
    for i, (name, ms, pitch, noise) in enumerate((
        ("pitRotor", 610, 185, 0.22), ("pitMotor", 465, 91, 0.42),
        ("pitProp", 775, 122, 0.30), ("cartRoll", 520, 47, 0.71),
        ("barMurmur", 700, 85, 0.76),
    )):
        rng = random.Random(2101+i)
        data = bytearray()
        grain, phase = 0.0, 0.0
        for sample in range(ms*16):
            t = sample/(ms*16)
            grain += (rng.uniform(-1, 1)-grain)*(0.18 if name == "cartRoll" else 0.055)
            phase += math.tau*pitch*(0.93+0.24*t-0.23*t*t)/16000
            tone = 0.24*math.sin(phase) + 0.17*math.sin(phase*3)
            envelope = math.sin(math.pi*t)**1.1
            raw = envelope*(tone*(1-noise)+grain*noise)
            data += struct.pack("<h", int(2650*raw))
        write_pcm(target / f"{name}.wav", data)
    for name, milliseconds in (("skateGrind", 250), ("skateLand", 115)):
        grind = name == "skateGrind"
        rng = random.Random(115 if grind else 417)
        data, previous = bytearray(), 0.0
        for sample in range(milliseconds * 16):
            seconds = sample / 16000
            grain = rng.uniform(-1, 1)
            rasp = grain - previous
            previous = grain
            if grind:
                falloff = math.sin(math.pi * sample / (milliseconds * 16))
                sound = falloff * (1100 * rasp + 450 * math.sin(math.tau * 390 * seconds))
            else:
                falloff = min(1, sample / 20) * math.exp(-seconds * 39)
                sound = falloff * (1800 * rasp + 2900 * math.sin(math.tau * 131 * seconds))
            data += struct.pack("<h", int(sound))
        write_pcm(target / f"{name}.wav", data)


def generate(world, target):
    target.mkdir(parents=True, exist_ok=True)
    downtown(world, target)
    interior(world["interior"], target)
    mall(world["mallInterior"], target)
    for key, draw in (("beerInterior", beer_art.lounge), ("stormInterior", workshop_art.lab),
                      ("recordsInterior", workshop_art.annex), ("djxInterior", djx_art.lobby),
                      ("academyInterior", academy_art.office)):
        room = world[key]
        canvas = Canvas(room["width"], room["height"], "242631")
        draw(canvas, room)
        room_tiles(canvas, room, target)
    objects(target)
    outskirts_art.objects(Canvas, target)
    cover(target)
    menu_backdrop(target)
    audio(target)
    venue_audio(target)
    outskirts_art.audio(target, write_pcm)
    airspace_art.generate(Canvas, target)
    ads = advertising.generate(Canvas, world, target)
    return ads
