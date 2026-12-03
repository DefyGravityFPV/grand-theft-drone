"""Original LiPo City music cues, arranged for a transmitter speaker."""

import math
import random
import struct


RATE = 16000
LEAD = (1.0, 0.38, 0.19, 0.08)
CHORD = (1.0, 0.22, 0.12)
BASS = (0.56, 1.0, 0.44, 0.21)


def mix(track, start, samples, gain):
    first = round(start * RATE)
    for offset, sample in enumerate(samples):
        index = first + offset
        if index >= len(track):
            break
        track[index] += sample * gain


def note(pitch, length, partials, attack, decay):
    frequency = 440 * 2 ** ((pitch - 69) / 12)
    for frame in range(round(length * RATE)):
        time = frame / RATE
        phase = math.tau * frequency * time + 0.10 * math.sin(math.tau * 5 * time)
        brightness = 0.46 + 0.54 * math.exp(-8 * time)
        tone = partials[0] * math.sin(phase)
        tone += brightness * sum(gain * math.sin(harmonic * phase)
                                 for harmonic, gain in enumerate(partials[1:], 2))
        envelope = min(1, time / attack, (length - time) / 0.05)
        yield tone * envelope * math.exp(-decay * time)


def drums(seed):
    rng = random.Random(seed)
    kick, snare, hat = [], [], []
    body = high = 0.0
    for frame in range(round(0.23 * RATE)):
        time = frame / RATE
        noise = rng.uniform(-1, 1)
        body += 0.23 * (noise - body)
        high += 0.57 * (noise - high)
        attack = min(1, time * 620)
        end = min(1, (0.23 - time) * 100)

        # The pitch sweep adds a midrange knock even when the speaker loses the low end.
        phase = math.tau * (58 * time + 2.2 * (1 - math.exp(-44 * time)))
        kick.append(end * attack * (0.76 * math.sin(phase) * math.exp(-24 * time)
                                    + 0.25 * noise * math.exp(-330 * time)))
        drum_tone = math.sin(math.tau * (174 * time + 0.42 * (1 - math.exp(-87 * time))))
        snare.append(end * attack * (0.28 * drum_tone * math.exp(-52 * time)
                                     + (1.3 * body + 0.38 * (noise - high)) * math.exp(-35 * time)))
        hat.append(attack * (noise - high) * math.exp(-72 * time))
    return kick, snare, hat


def master(track, cutoff, gain, tail):
    # Filter sub-bass and the harsh top before soft saturation and peak normalization.
    mid = low = 0.0
    treble_step = 1 - math.exp(-math.tau * cutoff / RATE)
    bass_step = 1 - math.exp(-math.tau * 112 / RATE)
    for frame, sample in enumerate(track):
        mid += treble_step * (sample - mid)
        low += bass_step * (mid - low)
        envelope = min(1, frame / (0.003 * RATE), (len(track) - frame - 1) / (tail * RATE))
        track[frame] = math.tanh(1.65 * (mid - 0.80 * low)) * envelope
    scale = gain / max(map(abs, track))
    return struct.pack(f"<{len(track)}h", *(round(sample * scale) for sample in track))


def rave_synth(pitch, length, decay):
    """A gated, detuned saw with a short filter sweep."""
    frequency = 440 * 2 ** ((pitch - 69) / 12)
    harmonics = min(7, int(6300 / frequency))
    for frame in range(round(length * RATE)):
        time = frame / RATE
        phase = math.tau * frequency * time
        spread = 0.22 + 0.006 * phase
        brightness = 0.52 + 0.37 * math.exp(-16 * time)
        saw = sum(math.sin(i * phase) * math.cos(i * spread) * brightness ** (i - 1) / i
                  for i in range(1, harmonics + 1))
        envelope = min(1, time / 0.007, (length - time) / 0.037)
        yield (0.80 * saw + 0.20 * math.sin(phase * 0.996)) * envelope * math.exp(-decay * time)


def rave_rise(length):
    rng = random.Random(840)
    low = high = 0.0
    for frame in range(round(length * RATE)):
        time = frame / RATE
        lift = time / length
        noise = rng.uniform(-1, 1)
        high += 0.56 * (noise - high)
        low += (0.04 + 0.19 * lift) * (high - low)
        phase = math.tau * (236 * time + 320 * time**3 / length**2)
        yield lift**2 * (1.2 * (high - low) + 0.18 * math.sin(phase))


def title_kick():
    rng = random.Random(646)
    length = 0.22
    for frame in range(round(length * RATE)):
        time = frame / RATE
        pitch = math.tau * (53 * time + 3.35 * (1 - math.exp(-62 * time)))
        drive = math.tanh(2.6 * math.sin(pitch) + 0.30 * math.sin(2 * pitch))
        click = 0.27 * rng.uniform(-1, 1) * math.exp(-240 * time)
        gate = min(1, time / 0.0015, (length - time) / 0.024)
        yield gate * (drive * math.exp(-15 * time) + click)


def opening():
    track = [0.0] * (4 * RATE)
    _, snare, hat = drums(2317)
    kick = tuple(title_kick())
    step = 60 / 138 / 4

    # Put the riff and the first kick on the same downbeat.
    for tick in range(0, 33, 4):
        mix(track, tick * step, kick, 1.1 if tick == 32 else 0.96)
    for tick in (4, 12, 20, 28, 32):
        start = tick * step
        mix(track, start, snare, 0.68)
        mix(track, start + 0.014, snare, 0.24)
    mix(track, 0.008, hat, 0.54)
    for tick in range(2, 32, 4):
        mix(track, tick * step, hat, 0.45)
        mix(track, (tick + 1) * step + 0.008, hat, 0.25)
    for tick, gain in ((27, 0.21), (29, 0.30), (30, 0.36), (31, 0.58), (31.5, 0.27)):
        mix(track, tick * step, snare, gain)
    mix(track, 24 * step, rave_rise(8 * step), 0.66)
    mix(track, 32 * step, hat, 0.76)

    roots = (38, 38, 38, 38, 34, 34, 36, 36)
    for beat, root in enumerate(roots):
        mix(track, (beat*4 + 1.7) * step, note(root, 0.17, BASS, 0.005, 3.8), 0.56)
        mix(track, (beat*4 + 2.0) * step, rave_synth(root + 12, 0.13, 7.0), 0.35)

    minor = (50, 57, 62, 65)
    chords = ((0, minor), (4, minor), (10, minor), (14, minor),
              (16, (46, 53, 58, 65)), (22, (46, 53, 58, 65)),
              (24, (48, 55, 60, 64)), (28, (48, 55, 60, 67)))
    for tick, chord in chords:
        for pitch in chord:
            mix(track, tick * step, rave_synth(pitch, 0.19, 8.4), 0.23)

    hook = ((0, 74, 1.6), (2, 77, 0.9), (3, 79, 0.83), (4, 81, 2.55), (7, 77, 0.84),
            (8, 84, 1.7), (10, 81, 0.92), (11, 77, 0.86), (12, 79, 2.2), (15, 81, 0.84),
            (16, 74, 1.6), (18, 77, 0.9), (19, 79, 0.83), (20, 81, 2.55), (23, 84, 0.84),
            (24, 86, 1.56), (26, 84, 0.90), (27, 79, 0.84), (28, 81, 1.7), (30, 84, 0.92), (31, 86, 0.82))
    for tick, pitch, length in hook:
        start = tick * step
        melody = tuple(rave_synth(pitch, length * step, 4.2))
        mix(track, start, melody, 0.68)
        mix(track, start, note(pitch - 12, length * step, LEAD, 0.004, 6.2), 0.24)
        mix(track, start + 1.5 * step, melody, 0.064)

    # The final kick and chord act as a logo hit, with a short decaying echo.
    for pitch in (38, 50, 57, 62, 65, 69, 74, 86):
        note_tail = tuple(rave_synth(pitch, 0.44, 7.0))
        mix(track, 32 * step, note_tail, 0.28)
        mix(track, 32 * step + 0.066, note_tail, 0.065)
    return master(track, cutoff=4350, gain=22800, tail=0.11)


def jukebox():
    track = [0.0] * (6 * RATE)
    kick, snare, hat = drums(914)
    step = 60 / 160 / 4
    chords = ((42, (54, 57, 61, 68)), (38, (50, 57, 61, 66)),
              (45, (52, 57, 61, 71)), (40, (52, 56, 59, 61)))
    kick_steps = ((0, 6, 10, 15), (0, 5, 10), (0, 6, 10, 14), (0, 7, 10))
    for bar, (root, chord) in enumerate(chords):
        start = bar * 16 * step
        for beat in kick_steps[bar]:
            mix(track, start + beat * step, kick, 0.46 if beat % 2 else 0.67)
        for beat, gain in ((3, 0.12), (4, 0.65), (9, 0.18), (12, 0.60)):
            mix(track, start + beat * step, snare, gain)
        for beat, gain in enumerate((0.22, 0, 0.15, 0.10, 0, 0, 0.23, 0.09,
                                     0.17, 0, 0.22, 0.13, 0, 0.09, 0.22, 0.11)):
            if gain:
                mix(track, start + beat * step + 0.010 * (beat % 2), hat, gain)
        for beat, interval, length in ((0, 0, 4), (5, 0, 2), (8, 12, 2), (10, 0, 3), (14, 7, 2)):
            mix(track, start + beat * step, note(root + interval, length * step, BASS, 0.012, 2.7), 0.28)
        for pitch in chord:
            mix(track, start + 0.04, note(pitch, 15 * step, CHORD, 0.043, 1.65), 0.090)

    for beat, pitch, length in ((2, 73, 3), (5, 76, 3), (8, 78, 6), (16, 73, 4), (22, 81, 4),
                                 (27, 78, 4), (34, 76, 4), (39, 73, 5), (46, 71, 3),
                                 (51, 73, 3), (55, 76, 4), (59, 78, 5)):
        melody = tuple(note(pitch, length * step, LEAD, 0.018, 3.9))
        mix(track, beat * step, melody, 0.25)
        mix(track, (beat + 3) * step, melody, 0.078)
    return master(track, cutoff=2900, gain=9900, tail=0.34)


def jukebox_hiphop():
    """Dusk on the Block, a slow, swung boom-bap beat with electric keys."""
    track = [0.0] * (11 * RATE)
    kick, snare, hat = drums(1872)
    beat = 60 / 90
    bars = (
        (38, (53, 57, 60, 64), (0, 1.5, 2.75)),
        (43, (53, 58, 62, 65), (0, 1.75, 2.5, 3.5)),
        (46, (53, 57, 62, 65), (0, 1.5, 2.75)),
        (45, (52, 55, 61, 65), (0, 1.75, 2.5)),
    )
    for bar, (root, chord, kicks) in enumerate(bars):
        start = bar * 4
        for hit in kicks:
            mix(track, (start + hit) * beat, kick, 0.89)
        for hit in (1, 3):
            mix(track, (start + hit) * beat + 0.018, snare, 0.73)
        for hit in range(8):
            mix(track, (start + hit * 0.5 + 0.080 * (hit % 2)) * beat,
                hat, 0.18 if hit % 2 else 0.32)
        for hit, interval, length in ((0, 0, 0.88), (1.58, 0, 0.59), (2.75, 7, 0.45), (3.55, 12, 0.28)):
            mix(track, (start + hit) * beat, note(root + interval, length * beat, BASS, 0.012, 2.3), 0.38)
        for position, length in ((0.04, 1.08), (2.13, 0.77)):
            for pitch in chord:
                mix(track, (start + position) * beat, note(pitch, length * beat, CHORD, 0.019, 4.4), 0.17)
    for hit, pitch in ((2.07, 76), (2.61, 74), (3.05, 69), (6.06, 77), (6.61, 74), (7.37, 70),
                       (10.07, 77), (10.64, 81), (11.10, 77), (14.07, 76), (14.61, 73), (15.07, 69)):
        keys = tuple(note(pitch, 0.28, LEAD, 0.008, 6.6))
        mix(track, hit * beat, keys, 0.21)
        mix(track, (hit + 0.57) * beat, keys, 0.051)
    for pitch in (50, 53, 57, 62):
        mix(track, 16 * beat, note(pitch, 0.32, CHORD, 0.016, 4.0), 0.18)
    return master(track, cutoff=3600, gain=12600, tail=0.15)


def jukebox_reggae():
    """Seawall Dub, an offbeat skank with one-drop percussion and a reed lead."""
    track = [0.0] * (12 * RATE)
    kick, snare, hat = drums(4531)
    beat = 60 / 80
    chop, organ, reed = (1, 0.35, 0.28, 0.13), (1, 0.09, 0.55, 0.13), (1, 0.29, 0.38, 0.12)
    bars = ((45, (57, 60, 64, 69)), (43, (55, 59, 62, 67)),
            (41, (53, 57, 60, 65)), (40, (52, 56, 59, 64)))
    for bar, (root, chord) in enumerate(bars):
        start = 4 * bar
        mix(track, (start + 2) * beat, kick, 0.76)
        mix(track, (start + 2) * beat + 0.009, snare, 0.51)
        mix(track, (start + 2.75) * beat, snare, 0.14)
        for hit in range(8):
            mix(track, (start + hit * 0.5) * beat, hat, 0.13 if hit % 2 else 0.23)
        for hit, interval, length in ((0, 0, 0.83), (0.91, 12, 0.38), (1.51, 7, 0.41),
                                      (2.49, 0, 0.72), (3.49, 7, 0.34)):
            mix(track, (start + hit) * beat, note(root + interval, length * beat, BASS, 0.014, 2.8), 0.42)
        for hit in (0.5, 1.5, 2.5, 3.5):
            for pitch in chord:
                mix(track, (start + hit) * beat, note(pitch, 0.122, chop, 0.003, 12.2), 0.17)
            mix(track, (start + hit + 0.28) * beat, note(chord[1], 0.12, organ, 0.006, 8.1), 0.18)
    for hit, pitch, length in ((1.02, 76, 0.41), (1.56, 72, 0.42), (2.08, 69, 0.83), (4.98, 71, 0.57),
                                (5.64, 74, 0.46), (6.23, 67, 0.68), (9.02, 72, 0.42), (9.52, 69, 0.42),
                                (10.06, 65, 0.78), (13.08, 71, 0.42), (13.61, 68, 0.46), (14.20, 69, 0.91)):
        phrase = tuple(note(pitch, length * beat, reed, 0.023, 2.8))
        mix(track, hit * beat, phrase, 0.27)
        mix(track, (hit + 0.75) * beat, phrase, 0.083)
    return master(track, cutoff=3500, gain=12600, tail=0.31)


def gasp():
    rng = random.Random(171)
    airflow = 0.0
    for frame in range(round(0.35 * RATE)):
        time = frame / RATE
        noise = rng.uniform(-1, 1)
        airflow += (noise - airflow) * 0.19
        first = math.sin(math.pi * min(1, time / 0.31)) ** 2
        second = math.sin(math.pi * min(1, max(0, time - 0.045) / 0.29)) ** 2
        yield first * airflow + second * (airflow * 0.6 + noise * 0.21)


def reveal():
    """Score the lift, the arrival at 2.60s, and the title at 3.95s."""
    track = [0.0] * round(5.65 * RATE)
    kick = tuple(title_kick())
    for pitch in (48, 55, 60, 63, 71):
        mix(track, 0.02, note(pitch, 2.48, CHORD, 0.44, 0.36), 0.17)
    mix(track, 0.34, rave_rise(2.04), 0.33)
    for start, pitch in ((0.33, 72), (0.63, 79), (0.93, 83), (1.20, 84), (1.42, 75),
                         (1.63, 79), (1.85, 86), (2.03, 87), (2.20, 91), (2.34, 95)):
        pluck = tuple(note(pitch, 0.37, LEAD, 0.008, 4.7))
        mix(track, start, pluck, 0.30)
        mix(track, start + 0.12, pluck, 0.055)
    mix(track, 2.6, kick, 0.54)
    for pitch in (48, 55, 60, 64, 74):
        mix(track, 2.90, note(pitch, 2.38, CHORD, 0.14, 0.79), 0.15)
    for start, pitch in ((3.05, 76), (3.37, 79), (3.65, 84)):
        mix(track, start, note(pitch, 0.48, LEAD, 0.012, 4.4), 0.24)
    mix(track, 3.95, kick, 0.48)
    for pitch in (48, 55, 60, 64, 67, 76, 84):
        mix(track, 3.95, note(pitch, 1.63, LEAD, 0.04, 2.45), 0.17)

    with_effects = track.copy()
    _, snap, _ = drums(374)
    mix(with_effects, 0.06, snap, 0.30)
    mix(with_effects, 1.46, rave_rise(1.08), 0.25)
    mix(with_effects, 2.60, gasp(), 1.1)
    return master(track, cutoff=4300, gain=18800, tail=0.30), master(
        with_effects, cutoff=4300, gain=18800, tail=0.30)
