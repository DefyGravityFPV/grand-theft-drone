"""Define billboard copy, compact brand badges, and handheld radio sprites."""

import brands

BADGE_SIZE = 24

# Logo, wordmark, display headline, pitch, and print colors.
PRODUCTS = {
    "kingmax": ("radioking", "RADIOKING", "MAX", "SAME STICKS.\nNOW WITH RGB.", "253344", "ddfcf3", "4d4381"),
    "kingelite": ("fatuba", "FATUBA", "PIT KING ELITE", "TUNE YOUR GYRO AGAIN", "24354b", "dff4ff", "365c83"),
    "fatuba_car": ("fatuba", "FATUBA", "1:10 SPRINT", "EVERY MILLISECOND COUNTS", "24354b", "dff4ff", "365c83"),
    "traxxon": ("traxxon", "TRAXXON", "1:10 BASHER", "STANDARD LIPOS?\nWE FIXED THAT.", "51333d", "ffd985", "954b46"),
    "arrnold": ("predator", "ARRNOLD", "PREDATOR", "1:8 SCALE 6S BASHER\nIT'S BACK!", "242730", "e4f49d", "49593b"),
    "traxxon_crawler": ("traxxon", "TRAXXON", "1:10 CRAWLER", "NEW PLUG. NEW PACK.\nNEW CHARGER, TOO.", "51333d", "ffd985", "954b46"),
    "axleline": ("axleline", "AXLELINE", "1:10 CRAWLERS", "PORTAL BRASS BY THE POUND", "414635", "f4d9a1", "795a47"),
    "mavix": ("mavix", "DJX", "MAVIX 8K", "SCHARFENFREUDE OPTIK\nIT FLIES ITSELF", "e0e9ed", "253746", "b7d5d9"),
    "butta": ("butta", "BUTTAFPV", "BUTTA 65", "FLIES LIKE BUTTA", "5f344b", "fff0b4", "bc634d"),
    "iflying": ("iflying", "IFLYING", "YOLO 5", "BUILT FOR BAD IDEAS", "33283e", "ffdab6", "7a3e63"),
    "hornet": ("hornet", "SPEEDYHORNET", "F7 STACK", "THE BUZZ IS NORMAL", "274f54", "ffdc83", "3e7270"),
    "hornet_quad": ("hornet", "SPEEDYHORNET", "SWARM 35", "FIND YOUR BUZZLINE", "233f46", "ffdf88", "3e7270"),
    "radioking": ("radioking", "RADIOKING", "", "THE THUMB MONARCHY", "2c384f", "ffd795", "4d5e7b"),
    "jumpshark": ("jumpshark", "JUMPSHARK", "HALL GIMBALS", "LEGACY OF FPV", "233749", "dbf5e7", "495873"),
    "firebomb": ("firebomb", "FIRE BOMB", "EXPLOSIVE LIPO POWER", "NOW WITH LESS PUFF", "502c40", "ffe1aa", "9b4253"),
    "puff": ("puff", "SPICY PILLOW", "¡LiPos Calientes!", "FITS GREAT WHEN NEW", "4b3c60", "ead8f0", "7d6791"),
    "motor": ("motor", "G-MAXX MOTORS", "SKY TURN VERY STRONG", "SERVER TRANSLATE ERROR", "322534", "ffe1b3", "693f47"),
    "shriek": ("shriek", "BENT BELL", "2207 MOTORS", "BALANCED-ISH", "304447", "ccf2cd", "517e75"),
    "charger": ("charger", "HOLA D6 PRO", "100C+ Charger", "Get Charged With Battery", "2d354e", "f5e3ba", "486384"),
    "beepmax": ("beepmax", "BEEPMAX", "WHISPER 120", "SILENCE SOLD SEPARATELY", "373445", "f3d097", "775668"),
    "redtag": ("mall", "RED TAG", "SUPERSTORE", "PAY MORE, EXPECT ACTION", "eee0cb", "a54858", "ded0be"),
    "bluebeast": ("beast", "BLUE BEAST", "FACTORY RACE TEAM", "GIVES YOU BALLS", "253650", "ffda91", "527cb1"),
    "jb": ("shop", "JB'S FPV", "FIX IT", "LEARN SOMETHING TODAY", "40334e", "e9b9ff", "685178"),
    "slice": ("slice", "SLICE JOINT", "PROP SLICE PIZZA", "GREASE INCLUDED", "583c44", "ffde9b", "985d51"),
    "lipo": ("lipo", "PUFF DADDY LIPOS", "DRAWING CHARGES", "SINCE 2024", "4e3a55", "ffdc96", "82536e"),
    "tapes": ("tapes", "HOUDINI RECORDS", "ANALOG NEVER DIED", "NEW AND USED MUSIC", "2c455f", "bedce6", "507692"),
    "dome": ("dome", "THUNDERDOME", "TWO PILOTS ENTER.", "ONE PILOT LEAVES.", "442b48", "f9a8c2", "894b71"),
    "wobbly": ("wobbly", "WOBBLY'S CUSTOM", "3D PRINTED FRAMES", "PID TUNE PERFECTION", "4b3456", "ffe0c4", "7d537f"),
    "luminous": ("luminous", "FRANKIEFPV + LUMINOUS", "HOLLYWOOD CINEWHOOP", "$979,999", "2b222e", "ffe1a9", "693d50"),
    "jbkit": ("shop", "JB + LUMINOUS", "STARTER KIT", "BARGAIN $3,999", "3e2c53", "f7d9ff", "694b88"),
    "props": ("props", "YeetFan", "TRI-BLADE PROPS", "NOW IN SIX LOUD COLORS", "34584f", "e1f3c0", "588676"),
    "antenna": ("antenna", "LONGEAR", "VTX + ANTENNAS", "GREAT FROM OVER HERE", "2f4360", "bcebf0", "526284"),
    "receiver": ("receiver", "LAST PACKET", "MICRO RECEIVER", "I HEARD MOST OF THAT", "36574e", "e7f5c9", "6f8972"),
    "esc": ("esc", "FIRESTARTER", "4-IN-1 ESC", "THE SMOKE STAYS INSIDE", "272d32", "ffe6bb", "763d42"),
    "nightcam": ("nightcam", "GLINT CAM", "NIGHT CAMERA", "THAT BLUR WAS A TREE", "302f54", "e6d5ff", "625487"),
    "goggles": ("goggles", "HOT BOX", "FPV GOGGLES", "FLY HIGHER", "1a1721", "f6d4aa", "241e2b"),
    "balsa_kit": ("balsa_trainer", "BALSA & FOAM", "FIXED WING KIT", "BUILD IT BY HAND", "ead8af", "3f2b25", "d69f66"),
    "grainline": ("wood_props", "GRAINLINE", "WOOD PROPS", "BALANCED BY HAND", "ece2be", "2e3b2b", "adba8b"),
    "channel_club": ("channel_flags", "CHANNEL CLUB", "CHANNEL FLAGS", "PIN IT BEFORE POWER", "ecdfb8", "38374b", "cad0b6"),
    "rift_rotors": ("invert_heli", "RIFT ROTORS", "INVERT 700 3D HELI", "BREAKS PHYSICS", "231934", "f7e5f9", "523266"),
}

NOTICES = {
    "smoke": ("USE A SMOKE STOPPER", "DON'T TEST BY SMELL", "LIPO COUNTY RANGERS"),
    "charge": ("CHARGING AT 1C", "SAVES LIVES", "LIPO CITY RC CLUB"),
}

CAMERA = "CRIMSON 8K"

# Print treatments keep familiar products distinct without loading panel backgrounds.
TREATMENTS = {
    "kingmax": ("rgb", "9ef3dd"),
    "kingelite": ("race", "91dbef"), "fatuba_car": ("race", "91dbef"),
    "traxxon": ("race", "ffb568"), "traxxon_crawler": ("race", "ffb568"),
    "arrnold": ("race", "c8ed62"), "axleline": ("race", "edba78"),
    "bluebeast": ("race", "ffd063"), "props": ("race", "bdf792"),
    "mavix": ("retail", "2e668b"), "redtag": ("retail", "b63049"),
    "luminous": ("cinema", "f3c277"),
    "firebomb": ("heat", "ffc46b"), "puff": ("heat", "d9a6f4"),
    "motor": ("heat", "ffae68"), "shriek": ("heat", "c2e389"),
    "butta": ("neon", "ffd365"), "iflying": ("neon", "ff8db9"),
    "hornet": ("neon", "f7d567"), "hornet_quad": ("neon", "f7d567"),
    "jb": ("neon", "d6a4ff"), "jbkit": ("neon", "d6a4ff"),
    "slice": ("neon", "ffc276"), "lipo": ("neon", "ffd183"),
    "tapes": ("neon", "8bd9ed"), "dome": ("neon", "ff78a4"),
    "wobbly": ("neon", "ffaec4"), "rift_rotors": ("neon", "f69bd7"),
    "balsa_kit": ("paper", "9f542f"), "grainline": ("paper", "587344"),
    "channel_club": ("paper", "776247"), "smoke": ("paper", "64764b"),
    "charge": ("paper", "466f5c"),
    "esc": ("tech", "ff936e"), "nightcam": ("tech", "a9d6fc"), "jumpshark": ("tech", "9fdfd6"),
    "goggles": ("solid", "241e2b"),
}


def fallback_panels():
    panels = {}
    for key, (_, brand, headline, copy, base, ink, secondary) in PRODUCTS.items():
        lines, fonts = [brand], ["heading"]
        if headline:
            lines.append(" ".join(headline.splitlines()))
            fonts.append("normal")
        if key == "luminous":
            lines.append(CAMERA)
            fonts.append("tiny")
        if copy:
            lines.extend(copy.splitlines())
            fonts.extend("tiny" for _ in copy.splitlines())
        if key == "kingmax":
            fonts = ["normal", "heading", "normal", "normal"]
        panels[key] = {"base": int(base, 16), "ink": int(ink, 16), "trim": int(secondary, 16), "lines": lines,
                       "fonts": fonts}
    for key, lines in NOTICES.items():
        panels[key] = {"base": 0xe8dfc5, "ink": 0x273c36, "trim": 0xaabd95, "lines": list(lines),
                       "fonts": ["heading", "normal", "tiny"]}
    for key, panel in panels.items():
        design, accent = TREATMENTS.get(key, ("tech", f"{panel['ink']:06x}"))
        panel.update(design=design, accent=int(accent, 16))
    panels["goggles"]["letterColors"] = [0xff665f, 0xffd447, 0x72dd79]
    return panels


def badge(Canvas, key):
    if key in PRODUCTS:
        icon, _, _, _, base, _, trim = PRODUCTS[key]
    else:
        icon = "ranger" if key == "smoke" else key
        base, trim = "344956", "648b74"
    c = Canvas(BADGE_SIZE, BADGE_SIZE, base)
    c.rect(0, 0, BADGE_SIZE, 1, trim)
    c.rect(0, BADGE_SIZE-1, BADGE_SIZE, 1, trim)
    c.rect(0, 1, 1, BADGE_SIZE-2, trim)
    c.rect(BADGE_SIZE-1, 1, 1, BADGE_SIZE-2, trim)
    center = BADGE_SIZE//2
    brands.mark(c, icon, center, center, BADGE_SIZE-4, base)
    return c


def equipment(Canvas, target):
    c = Canvas(30, 30)
    brands.mark(c, "mavix", 15, 15, 27)
    c.png(target / "djx_mavix.png")

    c = Canvas(24, 16)
    c.rect(10, 0, 4, 3, "4d5060")
    c.polygon([(3, 4), (21, 4), (23, 9), (21, 15), (17, 15), (15, 12),
               (9, 12), (7, 15), (3, 15), (1, 9)], "273246")
    c.rect(4, 4, 17, 2, "9bb2c0")
    for x in (6, 18):
        c.circle(x, 8, 2, "e1ddd2")
        c.circle(x, 8, 1, "4f576b")
    c.rect(10, 9, 5, 3, "86c8ba")
    c.rect(11, 5, 3, 2, brands.GOLD)
    c.png(target / "radio_king.png")

    c = Canvas(24, 16)
    brands.mark(c, "wheel_radio", 12, 8, 17)
    c.png(target / "radio_fatuba_wheel.png")

    c = Canvas(24, 16)
    c.rect(2, 3, 20, 12, "495363")
    c.rect(3, 4, 18, 9, "adbcc0")
    c.rect(6, 1, 12, 8, "283644")
    c.rect(7, 2, 10, 6, "92c1cc")
    c.line(7, 7, 16, 4, "dbe8db")
    c.circle(6, 11, 2, "4b5162")
    c.circle(18, 11, 2, "4b5162")
    c.png(target / "radio_djx.png")

    c = Canvas(24, 16)
    c.polygon([(8, 2), (14, 1), (17, 4), (15, 7), (13, 14), (9, 15), (8, 10)], "324356")
    c.line(9, 7, 9, 13, "758d99", 2)
    c.circle(12, 5, 2, "a7e5ee")
    c.rect(13, 9, 1, 3, "ebc478")
    c.png(target / "radio_djx_motion.png")


def generate(Canvas, world, target):
    keys = PRODUCTS.keys() | NOTICES.keys()
    roofs = {"roof", "roofCompact", "roofPlaque"}
    mounts = roofs | {"poster", "banner", "workshop"}
    panels = set()
    for key, x, y, mount in world.get("ads", ()):
        if mount not in roofs or not any(
            not b.get("hidden") and not b.get("feature") and b["x"]+6 < x < b["x"]+b["w"]-6
            and b["y"] < y < b["y"]+b["d"] for b in world["buildings"]
        ):
            raise ValueError(f"Outdoor ad {key} needs a rooftop at ({x}, {y})")
    for area, ads in ((world, world.get("ads", ())), (world["interior"], world["interior"].get("ads", ())),
                      (world["mallInterior"], world["mallInterior"].get("ads", ()))):
        for key, x, y, mount in ads:
            if key not in keys or mount not in mounts:
                raise ValueError(f"Invalid ad placement for {key} at ({x}, {y})")
            if not 0 < x < area["width"] or not 0 < y < area["height"]:
                raise ValueError(f"Ad {key} falls outside the map at ({x}, {y})")
            panels.add(key)
    names = set()
    for key in sorted(panels):
        name = f"adbadge_{key}"
        badge(Canvas, key).png(target / f"{name}.png", opaque=True)
        names.add(name)
    equipment(Canvas, target)
    return names
