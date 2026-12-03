"""Original headquarters artwork and short mission sound effects."""

import math
import random
import struct
import wave


def headquarters(canvas):
    c = canvas(512, 320, "151c2b")
    c.rect(27, 19, 458, 286, "303b4c")
    c.rect(32, 25, 448, 275, "384658")
    for row in range(25, 300, 18):
        for x in range(32+24*((row//18)%2), 480, 48):
            c.rect(x, row, min(47, 480-x), 1, "313e50")
    c.grain(32, 25, 448, 272, ["435164", "39485a", "3e4a5b"], 110, 742)
    c.rect(44, 34, 424, 36, "262c3b")
    c.rect(143, 41, 225, 17, "1e2d3b")
    for x in range(149, 363, 13):
        c.rect(x, 43, 3, 10, "394653")
    c.polygon([(221, 72), (291, 72), (343, 204), (167, 204)], "4b5665")
    c.polygon([(234, 72), (278, 72), (326, 201), (184, 201)], "515c69")
    c.rect(195, 116, 122, 43, "242f40")
    c.rect(198, 119, 116, 35, "354558")
    for x, y in [(256, 180), (256, 104), (355, 166)]:
        c.rect(x-10, y-8, 21, 18, "223143")
        c.rect(x-8, y-7, 17, 13, "3b4558")
        c.rect(x-8, y+5, 17, 2, "82939a")
    c.rect(211, 270, 90, 30, "222c3b")
    c.rect(219, 277, 74, 11, "526071")
    c.rect(218, 294, 76, 3, "e3b87f")
    c.text(244, 279, "EXIT", "eac897")
    c.rect(348, 188, 108, 44, "414d60")
    c.rect(350, 189, 104, 2, "869994")
    c.line(356, 215, 447, 215, "b1a376")
    c.text(365, 220, "PART 107 DESK", "deb980")
    c.rect(352, 29, 89, 3, "516476")
    c.text(356, 32, "INTERVIEW 02", "beb9aa")
    return c


RATE = 16000


def envelope(t, duration, fade_in, fade_out):
    return max(0, min(1, t/fade_in, (duration-t)/fade_out))


def radio(t, noise):
    gate = 0.16 + 0.72*float(0.027 < t < 0.065 or 0.225 < t < 0.275)
    voice = math.sin(math.tau*1210*t) * (math.sin(math.tau*8*t)**4)
    return (noise*0.58 + 0.18*voice) * gate


def siren(t, noise):
    phase = math.tau*(565*t-29*math.cos(math.tau*2.3*t))
    return (0.42*math.sin(phase) + 0.10*math.sin(2*phase) + noise*0.022)*(0.55 + t*0.38)


def custody(t, noise):
    bass = math.sin(math.tau*(55*t + 3.4*(1-math.exp(-8*t))))*math.exp(-5.7*t)
    strike = noise*math.exp(-37*abs(t-0.09)) + noise*0.42*math.exp(-51*abs(t-0.235))
    return bass*0.63+strike*0.28


def reel(t, noise):
    whir = math.sin(math.tau*95*t) + 0.14*math.sin(math.tau*286*t)
    return 0.24*whir*math.exp(-2*t)+noise*0.25*math.exp(-24*abs(t-0.20))


def latch(t, noise):
    return noise*0.38*math.exp(-25*abs(t-0.038)) + math.sin(math.tau*164*t)*0.22*math.exp(-14*t)


def shutter(t, noise):
    ratchet = math.sin(math.tau*(32*t+8*t*t))**4
    motor = math.sin(math.tau*(108*t+12*t*t))
    return (0.32*noise + 0.19*motor)*(0.25+0.75*ratchet)


def bulletin(t, noise):
    note = int(t/0.09)
    tone = (392, 587.33, 783.99, 587.33, 523.25, 523.25)[min(5, note)]
    elapsed = t-note*0.09
    phase = math.tau*tone*elapsed
    return envelope(elapsed, 0.09, 0.004, 0.04)*(0.41*math.sin(phase) + 0.12*math.sin(2*phase)) + noise*0.025


EFFECTS = {
    "faaRadio": (0.31, radio),
    "faaSiren": (0.97, siren),
    "faaCustody": (0.64, custody),
    "faaInterview": (0.56, reel),
    "faaLatch": (0.27, latch),
    "faaShutter": (0.72, shutter),
    "newsBreak": (0.45, bulletin),
}


def audio(target):
    for index, (name, (duration, effect)) in enumerate(EFFECTS.items()):
        randomizer = random.Random(131 + index)
        samples = bytearray()
        for frame in range(int(duration*RATE)):
            t = frame/RATE
            noise = randomizer.uniform(-1, 1)
            sample = envelope(t, duration, 0.013, 0.07)*effect(t, noise)
            samples += struct.pack("<h", int(11200*sample))
        with wave.open(str(target / (name+".wav")), "wb") as stream:
            stream.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
            stream.writeframes(samples)


def generate(canvas, target):
    headquarters(canvas).png(target / "faa_room.png", opaque=True)
    storefront = canvas(103, 17, "253244")
    storefront.rect(0, 14, 103, 3, "88adc8")
    storefront.text(4, 4, "FAA HEADQUARTERS", "d4e5ed")
    storefront.png(target / "s_faa.png")
    audio(target)
