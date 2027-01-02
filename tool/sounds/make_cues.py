#!/usr/bin/env python3
"""Makes the short sounds in assets/sounds: python3 tool/sounds/make_cues.py

Every sound is synthesised here from sine waves, noise and plucked-string
models. Nothing is sampled, so there is nothing to license. Standard library
only; the output is the same on every run.
"""
import math, random, struct, sys, wave
from pathlib import Path

RATE = 22050
TAU = 2 * math.pi


def track(seconds):
    return [0.0] * int(RATE * seconds)


def add(out, at, samples, gain=1.0):
    i0 = int(at * RATE)
    for i, s in enumerate(samples):
        if i0 + i >= len(out):
            break
        out[i0 + i] += s * gain


def note(n):
    """Frequency of a MIDI note number."""
    return 440 * 2 ** ((n - 69) / 12)


def pluck(freq, seconds, bright=0.5, seed=1):
    """A plucked string (Karplus-Strong): the koto."""
    r, n = random.Random(seed), max(2, int(RATE / freq))
    buf = [r.uniform(-1, 1) for _ in range(n)]
    for _ in range(int((1 - bright) * 4)):
        buf = [(buf[i] + buf[i - 1]) / 2 for i in range(n)]
    # Noise rarely averages to zero, and a string must: an offset clicks.
    mean = sum(buf) / n
    buf = [b - mean for b in buf]
    out, damp = [], 0.996
    for i in range(int(RATE * seconds)):
        k = i % n
        out.append(buf[k])
        buf[k] = damp * (0.5 * buf[k] + 0.5 * buf[(k + 1) % n])
    return out


def drum(f0, f1, seconds, click=0.25, seed=2):
    """A skin drum: a falling sine with a slap at the front."""
    r, out, ph = random.Random(seed), [], 0.0
    for i in range(int(RATE * seconds)):
        t = i / RATE
        ph += TAU * (f1 + (f0 - f1) * math.exp(-t * 28)) / RATE
        out.append(math.sin(ph) * math.exp(-t * 6.5) + click * r.uniform(-1, 1) * math.exp(-t * 90))
    return out


def drop(f0, f1, seconds=0.16):
    """A water drop: a quick upward chirp."""
    out, ph = [], 0.0
    for i in range(int(RATE * seconds)):
        u = i / (RATE * seconds)
        ph += TAU * (f0 + (f1 - f0) * u * u) / RATE
        out.append(math.sin(ph) * math.sin(math.pi * u) * (1 - u))
    return out


def gong(freq, seconds):
    parts = [(1, 1, 1.4), (1.52, .7, 1.8), (2.05, .55, 2.3), (2.74, .4, 3.1), (3.76, .3, 4.2), (5.1, .16, 6)]
    return [sum(a * math.sin(TAU * freq * m * i / RATE + m) * math.exp(-d * i / RATE) for m, a, d in parts) / 2.6
            * min(1, i / 300) for i in range(int(RATE * seconds))]


def growl(freq, seconds):
    """The dragon: a rough low voice that swells and falls."""
    r, out, ph, low = random.Random(9), [], 0.0, 0.0
    for i in range(int(RATE * seconds)):
        t, u = i / RATE, i / (RATE * seconds)
        ph += TAU * freq * (1.25 - 0.45 * u + 0.05 * math.sin(TAU * 5 * t)) / RATE
        saw = sum(math.sin(ph * k) / k for k in range(1, 9))
        rough = 0.6 + 0.4 * math.sin(TAU * 27 * t)
        low += 0.16 * ((saw + 0.5 * r.uniform(-1, 1)) * rough - low)
        out.append(low * math.sin(math.pi * u) ** 1.3)
    return out


def clunk(seed=4):
    """A cassette dropping into its deck: two knocks and a rattle."""
    r, out = random.Random(seed), [0.0] * int(RATE * 0.2)
    for at, f, g in ((0, 190, 1), (0.062, 260, 0.75)):
        ph = 0.0
        for i in range(int(RATE * 0.09)):
            t = i / RATE
            ph += TAU * f / RATE
            out[int(at * RATE) + i] += g * (math.sin(ph) * math.exp(-t * 60) + 0.7 * r.uniform(-1, 1) * math.exp(-t * 150))
    return out


def keys(freq, seconds, decay=3.2, bell=2.0):
    """An electric piano: one sine bending another."""
    return [math.sin(TAU * freq * i / RATE + bell * math.exp(-7 * i / RATE) * math.sin(TAU * freq * 2 * i / RATE))
            * math.exp(-decay * i / RATE) * min(1, i / 60) for i in range(int(RATE * seconds))]


def synth(freq, seconds, cutoff=0.22, decay=5.0):
    """Two detuned saws through a soft filter."""
    out, low, a, b = [], 0.0, 0.0, 0.0
    for i in range(int(RATE * seconds)):
        a = (a + freq / RATE) % 1
        b = (b + freq * 1.007 / RATE) % 1
        low += cutoff * ((a + b - 1) - low)
        out.append(low * math.exp(-decay * i / RATE) * min(1, i / 80))
    return out


def snare(seed=6):
    r = random.Random(seed)
    return [(0.8 * r.uniform(-1, 1) + 0.4 * math.sin(TAU * 185 * i / RATE)) * math.exp(-20 * i / RATE)
            for i in range(int(RATE * 0.2))]


def rewind(seconds):
    """Tape running backwards past the head: a rising, fluttering chatter."""
    r, out, ph, hiss = random.Random(12), [], 0.0, 0.0
    for i in range(int(RATE * seconds)):
        t, u = i / RATE, i / (RATE * seconds)
        f = 500 + 1500 * u + 260 * math.sin(TAU * 13 * t) + 180 * math.sin(TAU * 21.7 * t)
        ph += TAU * f / RATE
        hiss += 0.4 * (r.uniform(-1, 1) - hiss)
        chatter = 0.45 + 0.55 * (math.sin(TAU * (17 + 10 * u) * t) > -0.2)
        out.append((0.5 * math.sin(ph) + 0.2 * math.sin(2.01 * ph) + 0.3 * hiss) * chatter * min(1, u * 14) * min(1, (1 - u) * 9))
    return out


def koto(out, plan, gain=0.8, ring=1.1):
    for k, (at, n) in enumerate(plan):
        add(out, at, pluck(note(n), ring, 0.55, seed=20 + k), gain)


# ---- Dragon Gate: koto in a Japanese scale (D, Eb, G, A, Bb), drums, water.
def dragon_start():
    o = track(2.1)
    add(o, 0, drum(150, 58, 0.9), 1.0)
    koto(o, [(0.16, 62), (0.32, 67), (0.48, 69), (0.66, 74), (0.86, 79)], 0.75, 1.2)
    for at, f in ((0.05, 700), (1.06, 900), (1.2, 1250)):
        add(o, at, drop(f, f * 1.9), 0.22)
    return o


def dragon_eco():
    o = track(1.15)
    for at, f in ((0, 620), (0.13, 880)):
        add(o, at, drop(f, f * 2), 0.6)
    koto(o, [(0.22, 74), (0.34, 79)], 0.6, 0.8)
    return o


def dragon_normal():
    o = track(1.3)
    koto(o, [(0, 67), (0.13, 69), (0.26, 74)], 0.85, 1.0)
    return o


def dragon_sport():
    o = track(1.35)
    add(o, 0, drum(170, 70, 0.5), 1.0)
    add(o, 0.17, drum(200, 85, 0.5, seed=3), 0.9)
    koto(o, [(0.17, 62), (0.25, 67), (0.33, 70), (0.41, 74), (0.49, 79)], 0.6, 0.8)
    return o


def dragon_hyper():
    o = track(2.2)
    for k, at in enumerate((0, 0.13, 0.26, 0.42)):
        add(o, at, drum(165 - 8 * k, 60, 0.7, seed=5 + k), 0.6 + 0.13 * k)
    add(o, 0.42, gong(98, 1.7), 0.75)
    add(o, 0.4, growl(72, 1.35), 1.5)
    return o


def dragon_reverse():
    o = track(1.0)
    koto(o, [(0, 74), (0.16, 67), (0.32, 63)], 0.75, 0.6)
    return o


# ---- Mixtape: a tape deck, an electric piano and two cheap synths.
def chord(o, at, notes, voice, gain):
    for n in notes:
        add(o, at, voice(note(n)), gain)


def mixtape_start():
    o = track(1.9)
    add(o, 0, clunk(), 0.9)
    r, low = random.Random(8), 0.0
    whirr = []
    for i in range(int(RATE * 0.5)):
        low += 0.09 * (r.uniform(-1, 1) - low)
        whirr.append(low * min(1, i / (RATE * 0.35)))
    add(o, 0.12, whirr, 0.5)
    chord(o, 0.5, (55, 62, 66, 69, 73), lambda f: keys(f, 1.35, 2.4), 0.3)
    add(o, 0.5, drum(120, 50, 0.4), 0.55)
    return o


def mixtape_eco():
    o = track(1.35)
    add(o, 0, clunk(), 0.7)
    chord(o, 0.24, (60, 64, 67, 71), lambda f: keys(f, 1.05, 3.2, 1.4), 0.32)
    return o


def mixtape_normal():
    o = track(1.35)
    add(o, 0, clunk(5), 0.7)
    chord(o, 0.24, (62, 65, 69, 72), lambda f: keys(f, 0.3, 7), 0.32)
    chord(o, 0.44, (64, 67, 71, 74), lambda f: keys(f, 0.85, 3.6), 0.32)
    return o


def mixtape_sport():
    o = track(1.4)
    add(o, 0, clunk(7), 0.7)
    for at in (0.24, 0.62):
        add(o, at, drum(140, 48, 0.3), 0.95)
    add(o, 0.43, snare(), 0.5)
    add(o, 0.81, snare(7), 0.6)
    for at, n in ((0.24, 40), (0.38, 40), (0.52, 43), (0.62, 45), (0.81, 52)):
        add(o, at, synth(note(n), 0.3, 0.3, 7), 0.75)
    return o


def mixtape_hyper():
    o = track(1.7)
    add(o, 0, clunk(9), 0.7)
    for k, n in enumerate((57, 64, 69, 72, 76, 81, 84, 88)):
        add(o, 0.24 + k * 0.075, synth(note(n), 0.35, 0.34, 7), 0.55)
    chord(o, 0.86, (57, 64, 69, 72, 76), lambda f: synth(f, 0.8, 0.26, 4), 0.32)
    add(o, 0.24, drum(140, 45, 0.4), 0.8)
    add(o, 0.86, drum(150, 45, 0.5), 0.95)
    return o


def mixtape_reverse():
    o = track(1.05)
    add(o, 0, rewind(0.8), 0.8)
    add(o, 0.8, clunk(11), 0.7)
    return o


# ---- Roar: a big cat, made from a rough low voice, breath and skin drums.
def purr(seconds, rate=25):
    """A sleepy purr: soft low beats that swell and fade."""
    r, out, low = random.Random(31), [], 0.0
    for i in range(int(RATE * seconds)):
        t, u = i / RATE, i / (RATE * seconds)
        beat = max(0.0, math.sin(TAU * rate * t)) ** 2
        low += 0.09 * ((math.sin(TAU * 58 * t) + 0.8 * math.sin(TAU * 87 * t) + 0.9 * r.uniform(-1, 1)) * beat - low)
        out.append(low * math.sin(math.pi * u) ** 0.8)
    return out


def snarl(freq, seconds, bite=1.0, seed=33):
    """A roar: a torn voice with breath over it, opening and closing."""
    r, out, ph, low, air = random.Random(seed), [], 0.0, 0.0, 0.0
    for i in range(int(RATE * seconds)):
        t, u = i / RATE, i / (RATE * seconds)
        shape = min(1, u * 5) * min(1, (1 - u) * 2.6)
        ph += TAU * freq * (0.8 + 0.55 * math.sin(math.pi * u) + 0.05 * math.sin(TAU * 7 * t) + 0.04 * r.uniform(-1, 1)) / RATE
        voice = sum(math.sin(ph * k + k) / k ** 0.8 for k in range(1, 12))
        tear = 0.55 + 0.45 * math.sin(TAU * (31 + 9 * math.sin(TAU * 1.7 * t)) * t)
        open_ = 0.05 + 0.2 * math.sin(math.pi * u) * bite
        noise = r.uniform(-1, 1)
        air += 0.35 * (noise - air)
        low += open_ * (voice * tear - low)
        out.append((low + 0.35 * bite * air * math.sin(math.pi * u)) * shape)
    return out


def roar_start():
    o = track(1.9)
    add(o, 0, drum(120, 46, 0.7), 0.8)
    add(o, 0.12, snarl(74, 1.6, 0.8), 0.9)
    return o


def roar_eco():
    o = track(1.25)
    add(o, 0, purr(1.2), 1.0)
    return o


def roar_normal():
    o = track(1.0)
    add(o, 0, snarl(66, 0.8, 0.45, 35), 0.9)
    return o


def roar_sport():
    o = track(1.35)
    add(o, 0, drum(170, 62, 0.4), 0.7)
    add(o, 0.05, snarl(92, 1.15, 1.0, 36), 1.0)
    return o


def roar_hyper():
    o = track(2.2)
    for k, at in enumerate((0, 0.14, 0.28)):
        add(o, at, drum(160 - 12 * k, 52, 0.6, seed=40 + k), 0.6 + 0.15 * k)
    add(o, 0.3, snarl(104, 1.8, 1.3, 37), 1.15)
    add(o, 0.3, growl(60, 1.5), 0.7)
    return o


def roar_reverse():
    o = track(0.9)
    for at in (0, 0.36):
        add(o, at, snarl(52, 0.32, 0.3, 38), 0.8)
    return o


# ---- Departures: flaps clacking over, then the station chime.
def flaps(count, gap, seed=50):
    """Split flaps falling one after another, slowing to a stop."""
    r, out = random.Random(seed), [0.0] * int(RATE * (count * gap * 1.6 + 0.1))
    at = 0.0
    for k in range(count):
        tone, i0 = r.uniform(1500, 2600), int(at * RATE)
        for i in range(int(RATE * 0.03)):
            t = i / RATE
            if i0 + i < len(out):
                out[i0 + i] += (0.7 * r.uniform(-1, 1) + 0.5 * math.sin(TAU * tone * t)) * math.exp(-t * 190) * r.uniform(0.6, 1)
        at += gap * (0.8 + 0.7 * (k / count) ** 3) * r.uniform(0.85, 1.15)
    return out


def chime(freq, seconds):
    parts = [(1, 1, 2.6), (2.0, .28, 4), (3.01, .16, 6), (4.2, .07, 9)]
    return [sum(a * math.sin(TAU * freq * m * i / RATE) * math.exp(-d * i / RATE) for m, a, d in parts)
            * min(1, i / 40) for i in range(int(RATE * seconds))]


def board(count, gap, notes, step=0.24, seconds=1.0, seed=50):
    o = track(count * gap * 1.1 + 0.05 + step * len(notes) + seconds)
    add(o, 0, flaps(count, gap, seed), 0.75)
    for k, n in enumerate(notes):
        add(o, count * gap * 0.95 + k * step, chime(note(n), seconds), 0.42)
    return o


def departures_start():
    return board(22, 0.026, (67, 71, 74, 79), 0.2, 1.1)


def departures_eco():
    return board(10, 0.036, (72, 76), 0.24, 0.8, 51)


def departures_normal():
    return board(13, 0.032, (74, 81), 0.24, 0.8, 52)


def departures_sport():
    return board(17, 0.024, (76, 83, 88), 0.13, 0.7, 53)


def departures_hyper():
    return board(28, 0.016, (79, 83, 86, 91, 95), 0.09, 0.9, 54)


def departures_reverse():
    return board(8, 0.042, (76, 71), 0.24, 0.7, 55)


# ---- Turbo: square waves, as a 16-bit console made them.
def square(freq, seconds, duty=0.5, decay=4.0, slide=0.0):
    out, ph = [], 0.0
    for i in range(int(RATE * seconds)):
        t = i / RATE
        ph = (ph + freq * 2 ** (slide * t) / RATE) % 1
        out.append(((1 if ph < duty else -1) - (2 * duty - 1)) * 0.5 * math.exp(-decay * t) * min(1, i / 30))
    return out


def arp(o, at, notes, step, last=0.3, duty=0.25, gain=0.55):
    for k, n in enumerate(notes):
        end = k == len(notes) - 1
        add(o, at + k * step, square(note(n), last if end else step * 1.1, duty, 5 if end else 2), gain)


def whoosh(seconds, f0, f1, seed=60):
    r, out, a, b = random.Random(seed), [], 0.0, 0.0
    for i in range(int(RATE * seconds)):
        u = i / (RATE * seconds)
        k = min(0.9, TAU * (f0 + (f1 - f0) * u) / RATE)
        a += k * (r.uniform(-1, 1) - a)
        b += k * 0.35 * (a - b)
        out.append((a - b) * math.sin(math.pi * u) ** 0.7)
    return out


def turbo_start():
    o = track(1.5)
    for k in range(3):
        add(o, k * 0.24, square(note(69), 0.13, 0.5, 3), 0.6)
    add(o, 0.72, square(note(81), 0.6, 0.5, 3), 0.65)
    return o


def turbo_eco():
    o = track(0.7)
    arp(o, 0, (67, 72, 76), 0.09)
    return o


def turbo_normal():
    o = track(0.8)
    arp(o, 0, (67, 72, 76, 79), 0.08)
    return o


def turbo_sport():
    o = track(0.95)
    arp(o, 0, (64, 67, 72, 76, 79, 84), 0.062, 0.35)
    add(o, 0, square(note(40), 0.4, 0.5, 6), 0.5)
    return o


def turbo_hyper():
    o = track(1.6)
    arp(o, 0, (72, 76, 79, 84, 88, 91, 96), 0.05, 0.4)
    add(o, 0.35, square(note(45), 0.7, 0.4, 2.2, 2.6), 0.4)
    add(o, 0.3, whoosh(1.1, 500, 5200), 0.9)
    return o


def turbo_reverse():
    o = track(1.0)
    for k in range(3):
        add(o, k * 0.3, square(note(76), 0.16, 0.5, 1), 0.5)
    return o


# ---- Big Wave: surf, with a bamboo flute over it.
def surf(seconds, low, high, peak=0.4, seed=70):
    """A wave that swells, breaks at [peak] and runs out."""
    r, out, a, b = random.Random(seed), [], 0.0, 0.0
    for i in range(int(RATE * seconds)):
        u = i / (RATE * seconds)
        swell = (u / peak) ** 1.7 if u < peak else ((1 - u) / (1 - peak)) ** 1.5
        k = min(0.9, TAU * (low + (high - low) * swell) / RATE)
        a += k * (r.uniform(-1, 1) - a)
        b += 0.012 * (a - b)
        out.append((a - b) * swell)
    return out


def flute(freq, seconds, seed=71):
    r, out, ph, air = random.Random(seed), [], 0.0, 0.0
    for i in range(int(RATE * seconds)):
        t, u = i / RATE, i / (RATE * seconds)
        f = freq * (1 - 0.03 * math.exp(-t * 22)) * (1 + 0.006 * math.sin(TAU * 5.2 * t) * min(1, t * 4))
        ph += TAU * f / RATE
        air += 0.3 * (r.uniform(-1, 1) - air)
        env = min(1, t * 22) * min(1, (1 - u) * 5)
        out.append((math.sin(ph) + 0.22 * math.sin(2 * ph) + 0.08 * math.sin(3 * ph) + 0.22 * air) * env)
    return out


def sea(seconds, swell, notes):
    o = track(seconds)
    add(o, 0, swell, 1.0)
    for at, n, d in notes:
        add(o, at, flute(note(n), d, 71 + n), 0.24)
    return o


def wave_start():
    return sea(2.2, surf(2.1, 200, 3200, 0.45), ((0.35, 69, 0.4), (0.72, 74, 0.35), (1.04, 76, 0.8)))


def wave_eco():
    return sea(1.35, surf(1.3, 180, 1500, 0.4, 72), ((0.12, 74, 0.7),))


def wave_normal():
    return sea(1.4, surf(1.35, 200, 2200, 0.4, 73), ((0.08, 71, 0.3), (0.36, 76, 0.7)))


def wave_sport():
    o = sea(1.5, surf(1.45, 220, 4200, 0.3, 74), ((0.05, 76, 0.2), (0.24, 79, 0.2), (0.43, 81, 0.6)))
    add(o, 0.3, drum(110, 42, 0.6), 0.7)
    return o


def wave_hyper():
    o = track(2.3)
    add(o, 0, surf(2.2, 240, 6500, 0.35, 75), 1.25)
    add(o, 0.62, drum(100, 36, 0.9), 0.9)
    add(o, 0.72, gong(82, 1.4), 0.35)
    return o


def wave_reverse():
    o = track(1.15)
    add(o, 0, list(reversed(surf(1.1, 180, 2400, 0.25, 76))), 1.0)
    return o


# ---- Riding loops. Each is one bar that joins up with itself; the dash plays
# it slower or faster with the speed, so pace and pitch rise together.
def loop(seconds):
    return track(seconds)


def around(out, at, samples, gain=1.0):
    """Adds [samples], carrying any tail over to the front of the loop."""
    n, i0 = len(out), int(at * RATE)
    for i, s in enumerate(samples):
        out[(i0 + i) % n] += s * gain


def rumble(out, low, gain, seed, swells=1):
    """Soft noise whose level rises and falls a whole number of times."""
    r, n, a, b, raw = random.Random(seed), len(out), 0.0, 0.0, []
    lap = int(RATE * 0.2)
    for _ in range(n + lap):
        a += low * (r.uniform(-1, 1) - a)
        b += 0.01 * (a - b)
        raw.append(a - b)
    for i in range(n):
        # The end fades into what came before the start, so there is no seam.
        s = raw[i + lap]
        if i >= n - lap:
            k = (i - (n - lap)) / lap
            s = s * (1 - k) + raw[i - (n - lap)] * k
        out[i] += gain * s * (0.6 + 0.4 * math.sin(TAU * swells * i / n))


def dragon_ride():
    """Koto and water drops over a small drum."""
    o = loop(2.4)
    for k, n in enumerate((62, 69, 67, 74, 72, 69, 67, 64)):
        around(o, k * 0.3, pluck(note(n), 0.9, 0.45, 20 + k), 0.5)
    for at in (0, 1.2):
        around(o, at, drum(120, 58, 0.4, 0.1), 0.5)
    for at in (0.75, 1.95):
        around(o, at, drop(700, 1500, 0.12), 0.35)
    rumble(o, 0.12, 0.5, 80)
    return o


def mixtape_ride():
    """A tape beat: kick, snare, hats and electric piano."""
    o = loop(2.0)
    for at in (0, 0.75, 1.0):
        around(o, at, drum(130, 50, 0.3, 0.1), 0.7)
    for at in (0.5, 1.5):
        around(o, at, snare(), 0.4)
    for k in range(8):
        r = random.Random(90 + k)
        around(o, k * 0.25, [r.uniform(-1, 1) * math.exp(-i / 160) for i in range(900)], 0.13)
    for at, ns in ((0, (57, 60, 64, 67)), (1.0, (53, 57, 60, 64))):
        for n in ns:
            around(o, at, keys(note(n), 0.95, 2.4), 0.2)
    for at, n in ((0.25, 72), (0.62, 76), (1.25, 74), (1.62, 69)):
        around(o, at, synth(note(n), 0.35, 0.3, 6), 0.3)
    return o


def roar_ride():
    """Jungle drums over a low purr."""
    o = loop(1.8)
    for at, f, g in ((0, 120, 1), (0.45, 170, .6), (0.675, 170, .5), (0.9, 120, .9), (1.35, 210, .6), (1.575, 170, .6)):
        around(o, at, drum(f, f * .5, 0.32, 0.3, int(f)), 0.75 * g)
    for k in range(8):
        r = random.Random(120 + k)
        around(o, k * 0.225, [r.uniform(-1, 1) * math.exp(-i / (420 if k % 2 else 130)) for i in range(1500)], 0.12)
    n = len(o)
    ph = 0.0
    for i in range(n):
        # 45 purrs a loop, a whole number, so it closes.
        u = 45 * i / n % 1
        ph = TAU * 216 * i / n
        o[i] += 0.3 * math.sin(ph) * math.exp(-u * 4)
    return o


def departures_ride():
    """Wheels over rail joints, and a flap turning now and then."""
    o = loop(2.0)
    for at in (0, 1.0):
        for d, g in ((0, .9), (0.11, .7), (0.42, .55), (0.53, .45)):
            around(o, at + d, clunk(30 + int(d * 100)), 0.5 * g)
    for at, n in ((0.75, 76), (1.75, 71)):
        around(o, at, chime(note(n), 0.9), 0.16)
    around(o, 1.3, flaps(3, 0.05), 0.4)
    rumble(o, 0.2, 0.9, 81, 2)
    return o


def turbo_ride():
    """A racing game's running tune."""
    o = loop(1.92)
    for k, n in enumerate((69, 76, 72, 76, 67, 74, 71, 74, 65, 72, 69, 72, 67, 74, 71, 79)):
        around(o, k * 0.12, square(note(n), 0.115, 0.25, 5), 0.4)
    for k, n in enumerate((45, 45, 43, 43, 41, 41, 43, 43)):
        around(o, k * 0.24, square(note(n + 12), 0.2, 0.5, 4), 0.4)
    for k in range(8):
        r = random.Random(140 + k)
        around(o, 0.12 + k * 0.24, [r.uniform(-1, 1) * math.exp(-i / 140) for i in range(700)], 0.25)
    return o


def wave_ride():
    """Swell after swell, with a bamboo flute over them."""
    o = loop(3.2)
    rumble(o, 0.3, 2.6, 82, 2)
    for at, n, d in ((0.1, 74, .55), (0.7, 76, .3), (1.05, 79, .5), (1.75, 76, .45), (2.3, 71, .35), (2.7, 69, .45)):
        around(o, at, flute(note(n), d, 90 + n), 0.22)
    for at in (0, 1.6):
        around(o, at, drum(105, 50, 0.6, 0.08), 0.5)
    return o


def save(path, samples, peak=0.72, loops=False):
    top = max(abs(s) for s in samples) or 1
    tail = int(RATE * 0.06)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1), w.setsampwidth(2), w.setframerate(RATE)
        w.writeframes(b"".join(
            struct.pack("<h", int(32767 * peak * math.tanh(1.25 * s / top) / math.tanh(1.25) * (1 if loops else min(1, (len(samples) - i) / tail))))
            for i, s in enumerate(samples)))

# ---- The 0.4.1 layouts: Black Hole, Horn OK, Multiball, Other Side, Duck Dash.
def tone(freq, seconds, decay=3.0, atk=0.01, detune=1.0):
    out = []
    for i in range(int(RATE * seconds)):
        t = i / RATE
        out.append((math.sin(TAU * freq * t) + 0.3 * math.sin(TAU * freq * detune * t)) * math.exp(-decay * t) * min(1, t / atk))
    return out


def organ(out, at, freqs, seconds, gain, rev=0.4):
    for f in freqs:
        for k, a in ((0.5, 0.5), (1, 1), (2, 0.55), (3, 0.2), (4, 0.24), (6, 0.08)):
            add(out, at, tone(f * k, seconds, 1.0 + rev, 0.08), gain * a)


def glass(freq, seconds, gain=0.4):
    return [math.sin(TAU * freq * i / RATE) * math.exp(-2.2 * i / RATE) * min(1, i / 120) for i in range(int(RATE * seconds))]


def airhorn(freq, seconds, gain=1.0):
    out = []
    for i in range(int(RATE * seconds)):
        t = i / RATE
        s = sum(((((freq * r * t) % 1) * 2 - 1)) for r in (1, 1.26, 1.498, 2.0)) / 4
        out.append(s * min(1, t / 0.03) * min(1, (seconds - t) * 6))
    return out


def uke(freq, seconds, gain=0.7):
    return pluck(freq, seconds, 0.55, seed=int(freq) % 97)


def toyp(freq, seconds):
    return [(math.sin(TAU * freq * i / RATE) + 0.3 * math.sin(TAU * freq * 3.93 * i / RATE)) * math.exp(-4 * i / RATE) for i in range(int(RATE * seconds))]


def block(hi=False):
    f0, f1 = (1250, 1100) if hi else (820, 700)
    return [math.sin(TAU * (f1 + (f0 - f1) * math.exp(-60 * i / RATE)) * i / RATE) * math.exp(-40 * i / RATE) for i in range(int(RATE * 0.06))]


def quack(seconds=0.2, k=1.0):
    r, out, ph = random.Random(7), [], 0.0
    for i in range(int(RATE * seconds)):
        t, u = i / RATE, i / (RATE * seconds)
        f = (390 - 160 * u) * k
        ph += TAU * f / RATE
        out.append((((ph / TAU) % 1) * 2 - 1) * math.exp(-5 * u) * min(1, t / 0.012))
    return out


# Black Hole: cathedral organ and glass chimes.
def hole_start():
    o = track(3.0)
    organ(o, 0, [65.4, 98, 196, 294], 2.6, 0.08)
    add(o, 1.0, glass(1175, 1.2), 0.5)
    return o


def hole_eco():
    o = track(2.0)
    organ(o, 0, [131, 196, 330], 1.6, 0.07)
    return o


def hole_normal():
    o = track(2.0)
    organ(o, 0, [110, 165, 277, 330], 1.7, 0.07)
    return o


def hole_sport():
    o = track(1.8)
    organ(o, 0, [98, 147, 233, 294], 1.4, 0.09)
    return o


def hole_hyper():
    o = track(2.4)
    organ(o, 0, [73.4, 110, 220, 370, 440], 2.0, 0.08)
    for i, f in enumerate((1480, 1865, 2217)):
        add(o, 1.1 + i * 0.14, glass(f, 0.9), 0.4)
    return o


def hole_reverse():
    o = track(1.4)
    organ(o, 0, [220, 165], 1.0, 0.07)
    return o


def hole_ride():
    o = loop(2.4)
    organ(o, 0, [131, 196, 330], 1.2, 0.045)
    organ(o, 1.2, [147, 220, 294], 1.2, 0.045)
    for k, at in enumerate((0.3, 0.9, 1.5, 2.1)):
        around(o, at, glass([1047, 1319, 1568, 1047][k], 0.5), 0.14)
    rumble(o, 0.1, 0.5, 44)
    return o


# Horn OK: dhol drums, hand bells, a pipe tune and an air horn.
def pipe(freq, seconds):
    out = []
    for i in range(int(RATE * seconds)):
        t = i / RATE
        s = ((((freq * t) % 1) * 2 - 1)) + 0.4 * (1 if (freq * 1.003 * t) % 1 < 0.5 else -1)
        out.append(s * 0.5 * math.exp(-2.5 * t) * min(1, t / 0.03))
    return out


def jingle():
    return [sum(math.sin(TAU * f * i / RATE) for f in (4700, 5900, 7300)) / 3 * math.exp(-18 * i / RATE) for i in range(int(RATE * 0.12))]


def truck_start():
    o = track(1.6)
    for k, n in enumerate((392, 523, 659, 784)):
        add(o, k * 0.14, airhorn(n, 0.2 if k == 3 else 0.13), 0.4)
        add(o, k * 0.14, drum(150, 58, 0.3), 0.6)
        add(o, k * 0.14, jingle(), 0.2)
    return o


def truck_eco():
    o = track(1.0)
    add(o, 0, airhorn(523, 0.2), 0.4)
    add(o, 0.24, airhorn(392, 0.2), 0.4)
    return o


def truck_normal():
    o = track(1.0)
    for k, n in enumerate((392, 494, 392, 494)):
        add(o, k * 0.17, airhorn(n, 0.16), 0.35)
    return o


def truck_sport():
    o = track(1.0)
    for k, n in enumerate((392, 523, 659, 784)):
        add(o, k * 0.1, airhorn(n, 0.12), 0.35)
        add(o, k * 0.1, drum(150, 58, 0.2), 0.5)
    return o


def truck_hyper():
    o = track(1.3)
    for k, n in enumerate((392, 494, 587, 784, 1047)):
        add(o, k * 0.09, airhorn(n, 0.5 if k == 4 else 0.1), 0.4)
        add(o, k * 0.09, drum(150, 58, 0.2), 0.5)
    return o


def truck_reverse():
    o = track(1.1)
    for k in range(3):
        add(o, k * 0.42, pipe(980, 0.2), 0.5)
        add(o, k * 0.42 + 0.21, drum(150, 58, 0.3), 0.4)
    return o


def truck_ride():
    o = loop(2.0)
    pat = "D.tnD.t.D.tnDDt."
    tune = [587, 0, 659, 0, 784, 0, 0, 659, 587, 0, 659, 784, 659, 0, 587, 0]
    for st in range(16):
        at = st * 0.125
        if tune[st]:
            around(o, at, pipe(tune[st], 0.19), 0.2)
        ch = pat[st]
        if ch == "D":
            around(o, at, drum(150, 58, 0.24), 0.7)
        elif ch == "t":
            around(o, at, drum(210, 90, 0.18, click=0.3), 0.6)
        elif ch == "n":
            around(o, at, jingle(), 0.2)
    rumble(o, 0.2, 0.7, 81, 2)
    return o


# Multiball: metal bells, clicking flippers and an arcade tune.
def pbell(freq, seconds=0.2):
    return [sum(a * math.sin(TAU * freq * m * i / RATE) * math.exp(-d * i / RATE) for m, a, d in ((1, 1, 6), (2.76, 0.5, 10), (5.4, 0.3, 18))) for i in range(int(RATE * seconds))]


def clack():
    r = random.Random(3)
    return [(0.8 * r.uniform(-1, 1) + 0.4 * math.sin(TAU * 240 * i / RATE)) * math.exp(-40 * i / RATE) for i in range(int(RATE * 0.04))]


def pinball_start():
    o = track(1.6)
    for i in range(7):
        add(o, i * 0.045, clack(), 0.6)
    for i, f in enumerate((659, 784, 988, 1319, 1568)):
        add(o, 0.92 + i * 0.09, pbell(f, 0.18), 0.5)
        add(o, 0.92 + i * 0.09, square(note_f(f) if False else f, 0.085, 0.5, 6), 0.0)
    return o


def note_f(f):
    return f


def pinball_eco():
    o = track(0.8)
    add(o, 0, clack(), 0.6)
    add(o, 0.1, pbell(880, 0.3), 0.5)
    add(o, 0.3, pbell(1175, 0.3), 0.5)
    return o


def pinball_normal():
    o = track(0.9)
    add(o, 0, clack(), 0.7)
    for k, n in enumerate((523, 659, 784, 1047)):
        add(o, 0.1 + k * 0.1, square(n, 0.09, 0.25, 5), 0.5)
    return o


def pinball_sport():
    o = track(0.9)
    for k, n in enumerate((392, 587, 784, 1175)):
        add(o, k * 0.08, square(n, 0.09, 0.25, 5), 0.5)
        add(o, k * 0.08, pbell(n * 2, 0.1), 0.3)
    return o


def pinball_hyper():
    o = track(1.3)
    for i in range(10):
        add(o, i * 0.055, pbell(1047 * (1, 1.26, 1.5, 2)[i % 4], 0.15), 0.4)
    for k, n in enumerate((523, 659, 784, 1047, 1319, 1568)):
        add(o, 0.2 + k * 0.07, square(n, 0.065, 0.25, 6), 0.4)
    return o


def pinball_reverse():
    o = track(0.9)
    add(o, 0, clack(), 0.6)
    for k, n in enumerate((523, 466, 415, 370)):
        add(o, k * 0.13, square(n, 0.12, 0.25, 5), 0.5)
    return o


def pinball_ride():
    o = loop(1.92)
    tune = [523, 0, 659, 0, 784, 0, 659, 880, 0, 784, 0, 659, 587, 0, 494, 0]
    for st in range(16):
        at = st * 0.12
        if tune[st]:
            around(o, at, square(tune[st], 0.1, 0.25, 6), 0.3)
        if st % 4 == 0:
            around(o, at, pbell(262, 0.14), 0.4)
        if st % 2 == 0:
            around(o, at, clack(), 0.25)
    return o


# Other Side: 80s synth with echo, a heartbeat and buzzing bulbs.
def heart(gain=0.3):
    o = track(0.5)
    add(o, 0, [math.sin(TAU * (72 - 36 * i / (RATE * 0.2)) * i / RATE) * math.exp(-8 * i / RATE) for i in range(int(RATE * 0.2))], gain)
    add(o, 0.2, [math.sin(TAU * (62 - 30 * i / (RATE * 0.24)) * i / RATE) * math.exp(-8 * i / RATE) for i in range(int(RATE * 0.24))], gain * 0.75)
    return o


def bulb(seconds=0.1):
    r = random.Random(5)
    return [((((100 * i / RATE) % 1) * 2 - 1) + 0.6 * r.uniform(-1, 1)) * math.exp(-10 * i / RATE) for i in range(int(RATE * seconds))]


def other_start():
    o = track(2.2)
    add(o, 0, bulb(0.08), 0.5)
    add(o, 0.16, bulb(0.08), 0.5)
    for k, n in enumerate((0, 0, 110, 220, 165, 233, 208)):
        if n:
            add(o, k * 0.17, synth(n, 0.5, 0.3, 4), 0.4)
    add(o, 0.3, heart(), 0.6)
    return o


def _other_run(notes, step=0.2, dur=0.5):
    o = track(step * len(notes) + dur)
    for k, n in enumerate(notes):
        if n:
            add(o, k * step, synth(n, dur, 0.3, 4), 0.35)
    return o


def other_eco():
    return _other_run((220, 330, 294), 0.24, 0.7)


def other_normal():
    o = _other_run((147, 220, 208, 294), 0.16, 0.45)
    add(o, 0, bulb(0.12), 0.3)
    return o


def other_sport():
    return _other_run((110, 116, 110, 233), 0.09, 0.3)


def other_hyper():
    o = _other_run((0, 0, 440, 466, 440, 466), 0.08, 0.3)
    add(o, 0, [math.sin(TAU * (58 - 29 * i / (RATE * 1.8)) * i / RATE) * math.exp(-1.5 * i / RATE) for i in range(int(RATE * 1.8))], 0.3)
    return o


def other_reverse():
    return _other_run((294, 277, 220, 208), 0.2, 0.4)


def other_ride():
    o = loop(2.4)
    riff = [110, 0, 220, 0, 165, 0, 208, 0, 110, 0, 233, 0, 165, 0, 147, 0]
    for st in range(16):
        at = st * 0.15
        if riff[st]:
            around(o, at, synth(riff[st] * 2, 0.32, 0.3, 5), 0.2)
        if st == 0 or st == 8:
            around(o, at, heart(), 0.3)
        if st == 12:
            around(o, at, bulb(0.09), 0.2)
    rumble(o, 0.12, 0.5, 80)
    return o


# Duck Dash: a toy band of ukulele, toy piano, wood blocks and a duck.
def duck_start():
    o = track(1.5)
    add(o, 0, quack(0.2, 1.0), 0.6)
    add(o, 0.24, quack(0.2, 1.12), 0.6)
    for k, n in enumerate((392, 494, 587, 494, 659, 784)):
        add(o, 0.5 + k * 0.12, uke(n, 0.3), 0.3)
        add(o, 0.5 + k * 0.12, toyp(n * 2, 0.12), 0.12)
    return o


def duck_eco():
    o = track(0.9)
    for k, n in enumerate((392, 494, 587)):
        add(o, k * 0.14, uke(n, 0.4), 0.3)
    add(o, 0.5, quack(0.2, 1.0), 0.4)
    return o


def duck_normal():
    o = track(1.0)
    for k, n in enumerate((440, 554, 659, 880)):
        add(o, k * 0.11, uke(n, 0.4), 0.3)
        add(o, k * 0.11, toyp(n * 2, 0.1), 0.1)
    add(o, 0.52, quack(0.2, 1.05), 0.4)
    return o


def duck_sport():
    o = track(1.0)
    for k, n in enumerate((440, 440, 659, 587, 659, 880)):
        add(o, k * 0.085, uke(n, 0.3), 0.3)
        add(o, k * 0.085, block(k % 2 == 1), 0.3)
    add(o, 0.58, quack(0.2, 1.15), 0.5)
    return o


def duck_hyper():
    o = track(1.5)
    for k, n in enumerate((784, 988, 1175, 1568)):
        add(o, 0.6 + k * 0.09, toyp(n, 0.2), 0.2)
    for k in range(3):
        add(o, 1.0 + k * 0.13, quack(0.2, 1.25 + k), 0.4)
    return o


def duck_reverse():
    o = track(1.0)
    for k in range(2):
        add(o, 0.1 + k * 0.28, quack(0.2, 0.8 - k * 0.04), 0.5)
    return o


def duck_ride():
    o = loop(1.92)
    tune = [392, 0, 587, 0, 494, 0, 587, 0, 440, 0, 587, 0, 494, 392, 0, 0]
    for st in range(16):
        at = st * 0.12
        if tune[st]:
            around(o, at, uke(tune[st], 0.18), 0.18)
        if st % 8 == 0:
            around(o, at, toyp(110, 0.22), 0.3)
        if st % 2 == 0:
            around(o, at, block(st % 4 == 2), 0.12)
        if st == 15:
            around(o, at, quack(0.2, 1.1), 0.3)
    return o


# ---- The first six layouts: Ember, Pulse, RS Blades, Ribbon, Warp, Terrain.
def echo(play, at, samples, gain, delay, times=3, fall=0.45):
    """[samples] and its echoes; [play] is add or around on one track."""
    for k in range(times + 1):
        play(at + k * delay, samples, gain * fall ** k)


# Ember: a thumb piano by a crackling fire.
def kalimba(freq, seconds=0.9):
    return [(math.sin(TAU * freq * i / RATE) * math.exp(-3.6 * i / RATE)
             + 0.3 * math.sin(TAU * freq * 2.01 * i / RATE) * math.exp(-7 * i / RATE)
             + 0.28 * math.sin(TAU * freq * 5.43 * i / RATE) * math.exp(-30 * i / RATE))
            * min(1, i / 25) for i in range(int(RATE * seconds))]


def fire(seconds, pops, seed=200):
    r, out, low = random.Random(seed), [0.0] * int(RATE * seconds), 0.0
    for _ in range(int(seconds * pops)):
        i0, g, d = r.randrange(len(out)), r.uniform(0.15, 1) ** 2, r.uniform(180, 700)
        for i in range(260):
            if i0 + i < len(out):
                out[i0 + i] += g * r.uniform(-1, 1) * math.exp(-i * d / RATE)
    return out


def _ember(notes, step, seconds, pops=16, low=None):
    o = track(seconds)
    add(o, 0, fire(seconds, pops, 200 + len(notes)), 0.4)
    for k, n in enumerate(notes):
        add(o, 0.04 + k * step, kalimba(note(n)), 0.5)
    if low:
        add(o, 0.04, kalimba(note(low), 1.2), 0.5)
    return o


def ember_start():
    o = _ember((62, 69, 74, 78, 81), 0.15, 1.9, 34, 57)
    add(o, 0, whoosh(0.7, 300, 1500, 205), 0.9)
    return o


def ember_eco():
    return _ember((69, 74), 0.2, 1.1)


def ember_normal():
    return _ember((69, 74, 78), 0.14, 1.15)


def ember_sport():
    return _ember((62, 69, 74, 78, 81), 0.075, 1.15, 26, 57)


def ember_hyper():
    o = _ember((62, 66, 69, 74, 78, 81, 86), 0.06, 1.6, 48, 50)
    add(o, 0.1, whoosh(1.1, 300, 3600, 206), 1.3)
    for k in range(6):
        add(o, 0.55 + k * 0.09, kalimba(note(86 if k % 2 else 90), 0.4), 0.3)
    return o


def ember_reverse():
    return _ember((74, 69, 66), 0.2, 1.1)


def ember_ride():
    """A rolling thumb-piano figure over the fire."""
    o = loop(2.4)
    for k, n in enumerate((62, 74, 69, 78, 66, 74, 69, 81, 59, 74, 67, 78, 62, 71, 69, 74)):
        around(o, k * 0.15, kalimba(note(n), 0.7), 0.4 if k % 4 else 0.55)
    around(o, 0, fire(2.4, 22, 210), 0.3)
    for k in range(8):
        r = random.Random(220 + k)
        around(o, 0.15 + k * 0.3, [r.uniform(-1, 1) * math.exp(-i / 260) * min(1, i / 120) for i in range(1100)], 0.1)
    return o


# Pulse: a marimba whose notes ripple outward, and a sonar ping.
def marimba(freq, seconds=0.5):
    return [(math.sin(TAU * freq * i / RATE) * math.exp(-7 * i / RATE)
             + 0.35 * math.sin(TAU * freq * 3.98 * i / RATE) * math.exp(-22 * i / RATE)
             + 0.12 * math.sin(TAU * freq * 9.6 * i / RATE) * math.exp(-60 * i / RATE))
            * min(1, i / 20) for i in range(int(RATE * seconds))]


def ping(freq, seconds=0.9):
    return [math.sin(TAU * freq * (1 - 0.012 * i / RATE) * i / RATE) * math.exp(-4.5 * i / RATE) * min(1, i / 60)
            for i in range(int(RATE * seconds))]


def _pulse(notes, step, seconds, pinged=None, delay=0.11):
    o = track(seconds)
    for k, n in enumerate(notes):
        echo(lambda a, s, g: add(o, a, s, g), k * step, marimba(note(n)), 0.5, delay)
    if pinged:
        add(o, 0, ping(note(pinged)), 0.4)
    return o


def pulse_start():
    return _pulse((64, 71, 76, 78, 83), 0.17, 2.0, 88, 0.13)


def pulse_eco():
    return _pulse((76, 71), 0.24, 1.2, 83)


def pulse_normal():
    return _pulse((71, 76, 78), 0.15, 1.2)


def pulse_sport():
    return _pulse((64, 71, 76, 71, 78, 83), 0.085, 1.25)


def pulse_hyper():
    o = _pulse((64, 68, 71, 76, 78, 83, 88, 90), 0.065, 1.7, 95, 0.09)
    add(o, 0.52, drum(170, 60, 0.6), 0.7)
    add(o, 0.52, ping(note(100), 1.0), 0.35)
    return o


def pulse_reverse():
    return _pulse((78, 71, 78, 71), 0.19, 1.2)


def pulse_ride():
    """Two marimba patterns of different lengths that drift and meet."""
    o = loop(2.16)
    a, b = (64, 71, 76, 71), (78, 83, 80)
    for k in range(12):
        around(o, k * 0.18, marimba(note(a[k % 4])), 0.45)
        around(o, k * 0.18 + 0.09, marimba(note(b[k % 3]), 0.35), 0.26)
    for at in (0, 1.08):
        echo(lambda x, s, g: around(o, x, s, g), at, ping(note(88 if at else 83), 0.5), 0.16, 0.18)
    return o


# RS Blades: struck steel, a blade drawn, and a tight machine beat.
def steel(freq, seconds=0.7, ring=5.0):
    parts = ((1, 1, 1), (1.47, .8, 1.3), (2.09, .65, 1.6), (2.56, .5, 2.1), (3.39, .4, 2.8), (5.1, .25, 4))
    return [sum(a * math.sin(TAU * freq * m * i / RATE + m) * math.exp(-ring * d * i / RATE) for m, a, d in parts) / 2.4
            * min(1, i / 12) for i in range(int(RATE * seconds))]


def shing(seconds, seed=230):
    """A blade leaving its sheath: bright noise and rising steel."""
    r, out, prev, ph = random.Random(seed), [], 0.0, 0.0
    for i in range(int(RATE * seconds)):
        u = i / (RATE * seconds)
        n = r.uniform(-1, 1)
        ph += TAU * (2100 + 1900 * u * u) / RATE
        out.append((0.45 * (n - prev) + 0.3 * math.sin(ph) + 0.2 * math.sin(ph * 1.51)) * math.sin(math.pi * u ** 0.6) ** 1.5)
        prev = n
    return out


def drive(freq, seconds, push=3.0):
    """A hard, driven bass note."""
    return [math.tanh(push * v) * 0.6 * min(1, (len_ - i) / 300)
            for len_ in (int(RATE * seconds),) for i, v in enumerate(synth(freq, seconds, 0.45, 5))]


def blades_start():
    o = track(1.6)
    add(o, 0, shing(0.55), 0.8)
    for at, f in ((0.5, 620), (0.62, 830)):
        add(o, at, steel(f, 0.95, 3.2), 0.6)
    add(o, 0.5, drum(170, 55, 0.5), 0.8)
    return o


def blades_eco():
    o = track(0.9)
    add(o, 0, shing(0.35, 231), 0.5)
    add(o, 0.26, steel(620, 0.6), 0.5)
    return o


def blades_normal():
    o = track(0.95)
    for k, f in enumerate((620, 830)):
        add(o, k * 0.15, steel(f, 0.6), 0.6)
    add(o, 0.15, drum(160, 60, 0.3), 0.5)
    return o


def blades_sport():
    o = track(1.1)
    for k, n in enumerate((52, 52, 55, 59)):
        add(o, k * 0.11, drive(note(n), 0.2), 0.6)
        add(o, k * 0.11, drum(170, 60, 0.2), 0.5)
    add(o, 0.4, shing(0.4, 232), 0.6)
    add(o, 0.44, steel(930, 0.6), 0.5)
    return o


def blades_hyper():
    o = track(1.7)
    for k, n in enumerate((52, 55, 59, 62, 64, 71)):
        add(o, k * 0.08, drive(note(n), 0.18), 0.55)
    for k, at in enumerate((0.48, 0.6, 0.72)):
        add(o, at, shing(0.4, 233 + k), 0.55)
        add(o, at + 0.08, steel(830 * (1, 1.19, 1.5)[k], 0.8, 3.5), 0.5)
    add(o, 0.72, drum(180, 50, 0.7), 0.9)
    return o


def blades_reverse():
    o = track(1.0)
    for k in range(2):
        add(o, k * 0.4, steel(520, 0.3, 9), 0.6)
        add(o, k * 0.4 + 0.12, steel(440, 0.3, 9), 0.5)
    return o


def blades_ride():
    """A machine beat: driven bass, clipped hats, steel on the off-beat."""
    o = loop(1.92)
    for st, n in enumerate((52, 0, 52, 64, 0, 52, 55, 0, 52, 0, 52, 62, 0, 59, 55, 0)):
        if n:
            around(o, st * 0.12, drive(note(n), 0.13), 0.32)
        r = random.Random(240 + st)
        around(o, st * 0.12, [r.uniform(-1, 1) * math.exp(-i / (260 if st % 4 == 2 else 90)) for i in range(900)], 0.13)
    for at in (0, 0.72, 0.96):
        around(o, at, drum(160, 55, 0.25, 0.15), 0.6)
    for at, f in ((0.48, 930), (1.44, 830), (1.68, 1240)):
        around(o, at, steel(f, 0.4, 8), 0.22)
    return o


# Ribbon: a small string section that leans from note to note.
def bow(f0, seconds, f1=None, seed=250, attack=0.12):
    """A bowed string sliding from [f0] to [f1], with vibrato and rosin."""
    r, out, ph, low, air = random.Random(seed), [], 0.0, 0.0, 0.0
    f1 = f1 or f0
    for i in range(int(RATE * seconds)):
        t, u = i / RATE, i / (RATE * seconds)
        slide = 1 / (1 + math.exp(-14 * (u - 0.4)))
        f = f0 * (f1 / f0) ** slide * (1 + 0.006 * math.sin(TAU * 5.6 * t + seed) * min(1, t * 3))
        ph = (ph + f / RATE) % 1
        air += 0.5 * (r.uniform(-1, 1) - air)
        low += 0.36 * ((2 * ph - 1) + 0.12 * air - low)
        out.append(low * min(1, t / attack) * min(1, (1 - u) * seconds / 0.16))
    return out


def _bows(o, at, slides, seconds, gain=0.3, attack=0.12):
    for k, (a, b) in enumerate(slides):
        add(o, at, bow(note(a), seconds, note(b), 250 + k, attack), gain)


def ribbon_start():
    o = track(2.1)
    _bows(o, 0, ((55, 57), (62, 64), (67, 72), (71, 79)), 1.9, 0.3, 0.3)
    return o


def ribbon_eco():
    o = track(1.3)
    _bows(o, 0, ((67, 67), (71, 74)), 1.2, 0.34, 0.2)
    return o


def ribbon_normal():
    o = track(1.3)
    _bows(o, 0, ((60, 60), (67, 69), (72, 76)), 1.2, 0.32, 0.14)
    return o


def ribbon_sport():
    o = track(1.25)
    for k, n in enumerate((64, 69, 72)):
        _bows(o, k * 0.13, ((n, n), (n + 7, n + 7)), 0.14, 0.34, 0.015)
    _bows(o, 0.39, ((69, 69), (76, 81)), 0.8, 0.34, 0.04)
    return o


def ribbon_hyper():
    o = track(1.9)
    for k, n in enumerate((57, 60, 64, 69, 72, 76, 81)):
        _bows(o, k * 0.07, ((n, n),), 0.1, 0.4, 0.012)
    _bows(o, 0.5, ((57, 57), (69, 72), (76, 81), (81, 88)), 1.35, 0.32, 0.05)
    return o


def ribbon_reverse():
    o = track(1.2)
    _bows(o, 0, ((74, 67),), 0.55, 0.4, 0.06)
    _bows(o, 0.55, ((72, 65),), 0.6, 0.4, 0.06)
    return o


def ribbon_ride():
    """Short bows running under a slow line that slides."""
    o = loop(2.56)
    for k, n in enumerate((57, 64, 60, 64, 57, 64, 62, 64, 53, 60, 57, 60, 55, 62, 59, 62)):
        around(o, k * 0.16, bow(note(n + 12), 0.15, None, 260 + k, 0.012), 0.24)
    for at, a, b in ((0, 76, 72), (0.64, 72, 74), (1.28, 69, 72), (1.92, 71, 76)):
        around(o, at, bow(note(a), 0.72, note(b), 280 + a, 0.1), 0.2)
    return o


# Warp: a theremin, radio bleeps and the ship's engines winding up.
def theremin(f0, f1, seconds, wobble=0.012):
    out, ph = [], 0.0
    for i in range(int(RATE * seconds)):
        t, u = i / RATE, i / (RATE * seconds)
        ease = u * u * (3 - 2 * u)
        ph += TAU * f0 * (f1 / f0) ** ease * (1 + wobble * math.sin(TAU * 6.3 * t)) / RATE
        out.append((math.sin(ph) + 0.28 * math.sin(2 * ph) + 0.1 * math.sin(3 * ph)) * min(1, u * 12) * min(1, (1 - u) * 6))
    return out


def bleep(freq, seconds=0.07):
    n = int(RATE * seconds)
    return [math.sin(TAU * freq * i / RATE + 1.6 * math.sin(TAU * freq * 1.5 * i / RATE)) * min(1, i / 40, (n - i) / 90) for i in range(n)]


def zap(f0, f1, seconds=0.22):
    out, ph = [], 0.0
    for i in range(int(RATE * seconds)):
        u = i / (RATE * seconds)
        ph += TAU * f0 * (f1 / f0) ** (u ** 0.5) / RATE
        out.append(math.sin(ph + 0.8 * math.sin(ph * 0.5)) * (1 - u) ** 1.4 * min(1, i / 30))
    return out


def _bleeps(o, at, freqs, step=0.075, gain=0.35):
    for k, f in enumerate(freqs):
        if f:
            add(o, at + k * step, bleep(f), gain)


def warp_start():
    o = track(2.0)
    _bleeps(o, 0, (1320, 990, 1320, 1760), 0.085)
    add(o, 0.2, theremin(220, 880, 1.6), 0.5)
    add(o, 0.2, whoosh(1.7, 250, 4200, 300), 1.1)
    return o


def warp_eco():
    o = track(1.0)
    add(o, 0, theremin(660, 440, 0.8), 0.5)
    _bleeps(o, 0.62, (990, 880))
    return o


def warp_normal():
    o = track(1.0)
    _bleeps(o, 0, (880, 1175))
    add(o, 0.16, theremin(440, 587, 0.75), 0.5)
    return o


def warp_sport():
    o = track(1.05)
    for k in range(3):
        add(o, k * 0.13, zap(1900 + 300 * k, 320), 0.5)
    add(o, 0.38, theremin(440, 988, 0.6), 0.5)
    return o


def warp_hyper():
    o = track(1.9)
    add(o, 0, theremin(196, 1568, 1.05, 0.02), 0.5)
    add(o, 0, whoosh(1.1, 300, 7000, 301), 1.1)
    add(o, 1.02, drum(190, 45, 0.8), 0.9)
    for k in range(5):
        add(o, 1.05 + k * 0.1, zap(2900 - 260 * k, 500, 0.3), 0.36)
    return o


def warp_reverse():
    o = track(1.1)
    for k in range(2):
        add(o, k * 0.5, theremin(784, 392, 0.42), 0.5)
    return o


def warp_ride():
    """An engine hum, a radio pattern, and the theremin wandering above."""
    o = loop(2.4)
    n = len(o)
    for i in range(n):
        # Whole numbers of cycles, so the hum closes on itself.
        a, b = TAU * 528 * i / n, TAU * 795 * i / n
        o[i] += (0.16 * math.sin(a) + 0.09 * math.sin(b)) * (0.7 + 0.3 * math.sin(TAU * 4 * i / n))
    for st, f in enumerate((880, 0, 1175, 0, 0, 990, 0, 1320, 880, 0, 0, 1175, 0, 1480, 0, 990)):
        if f:
            around(o, st * 0.15, bleep(f), 0.17)
    for at, f0, f1 in ((0, 440, 587), (0.8, 587, 494), (1.6, 494, 440)):
        around(o, at, theremin(f0, f1, 0.86), 0.2)
    rumble(o, 0.25, 0.5, 302, 2)
    return o


# Terrain: horns across a valley, a frame drum, wind and a far-off bell.
def horn(freq, seconds, bright=1.0, seed=310):
    """A brass horn: more edge while it is loud."""
    out, ph, n = [], 0.0, int(RATE * seconds)
    for i in range(n):
        t = i / RATE
        env = min(1, t / 0.07) * min(1, (n - i) / (RATE * 0.14)) * (0.8 + 0.2 * math.exp(-5 * t))
        ph += TAU * freq * (1 - 0.02 * math.exp(-t * 30)) * (1 + 0.003 * math.sin(TAU * 4.8 * t)) / RATE
        out.append(env * sum(math.sin(ph * k) * (0.62 * bright * env) ** (k - 1) for k in range(1, 8)) * 0.6)
    return out


def wind(seconds, seed=320):
    return surf(seconds, 250, 1300, 0.5, seed)


def _calls(notes, seconds, bright=1.0, air=0.6, far=True):
    """[notes] as (when, note, how long), with the valley answering."""
    o = track(seconds)
    add(o, 0, wind(seconds, 320 + len(notes)), air)
    for at, n, d in notes:
        h = horn(note(n), d, bright)
        add(o, at, h, 0.5)
        if far:
            add(o, at + 0.3, h, 0.13)
    return o


def terrain_start():
    o = _calls(((0.1, 53, 0.5), (0.1, 60, 0.5), (0.55, 60, 0.35), (0.55, 65, 0.35), (0.88, 65, 0.9), (0.88, 72, 0.9)), 2.2)
    add(o, 0.88, drum(130, 55, 0.8), 0.8)
    return o


def terrain_eco():
    o = _calls(((0.05, 60, 0.75),), 1.3, 0.7, 0.9)
    add(o, 0.4, chime(note(84), 0.8), 0.2)
    return o


def terrain_normal():
    return _calls(((0, 60, 0.26), (0.24, 65, 0.7)), 1.3, 0.9)


def terrain_sport():
    o = _calls(((0, 65, 0.15), (0.16, 65, 0.15), (0.32, 72, 0.6), (0.32, 65, 0.6)), 1.25, 1.2, 0.3)
    for at in (0, 0.16, 0.32):
        add(o, at, drum(150, 60, 0.35), 0.6)
    return o


def terrain_hyper():
    o = _calls(((0.36, 53, 1.3), (0.36, 60, 1.3), (0.5, 65, 1.2), (0.64, 69, 1.05), (0.78, 77, 0.9)), 2.1, 1.35, 0.5)
    for k in range(5):
        add(o, k * 0.09, drum(140 + 8 * k, 55, 0.5, 0.25, 330 + k), 0.4 + 0.12 * k)
    return o


def terrain_reverse():
    return _calls(((0, 65, 0.25), (0.42, 60, 0.4)), 1.15, 0.8, 0.3)


def terrain_ride():
    """Walking pace on a frame drum, with a horn line and the wind."""
    o = loop(2.88)
    for k, g in enumerate((1, .4, .6, .4, .9, .4, .6, .7)):
        around(o, k * 0.36, drum(230 if k % 2 else 140, 110 if k % 2 else 62, 0.3, 0.2, 340 + k), 0.5 * g)
    for at, n, d in ((0, 65, .62), (0.72, 69, .3), (1.08, 67, .3), (1.44, 72, .62), (2.16, 67, .3), (2.52, 64, .3)):
        around(o, at, horn(note(n), d, 0.8), 0.24)
    for at, n in ((0.54, 84), (1.98, 81)):
        around(o, at, chime(note(n), 0.7), 0.09)
    rumble(o, 0.22, 1.3, 341, 2)
    return o


def loudness(samples):
    """How loud a small speaker makes it: the strongest 0.3 s above 200 Hz."""
    k, y, prev, sq = math.exp(-TAU * 200 / RATE), 0.0, 0.0, []
    for x in samples:
        y = k * (y + x - prev)
        prev = x
        sq.append(y * y)
    n = min(len(sq), int(0.3 * RATE))
    run = best = sum(sq[:n])
    for i in range(n, len(sq)):
        run += sq[i] - sq[i - n]
        best = max(best, run)
    return math.sqrt(best / n)


# What the first nine sound sets measure on average, for the rest to match.
CUE_LOUD, RIDE_LOUD = 0.217, 0.157


def level(samples, loops, least=0.0):
    """The peak that brings [samples] to the same loudness as the others."""
    top = max(abs(s) for s in samples) or 1
    full = loudness([math.tanh(1.25 * s / top) / math.tanh(1.25) for s in samples])
    return max(least, min(0.9, (RIDE_LOUD if loops else CUE_LOUD) / full))


OWN_LEVEL = ("turbo_", "pinball_", "ember_", "pulse_", "blades_", "ribbon_", "warp_", "terrain_")
AS_MADE = ("dragon_", "mixtape_", "roar_", "departures_", "wave_", "hole_", "truck_", "other_", "duck_")

if __name__ == "__main__":
    # make_cues.py [folder] [only these, by the start of their name ...]
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[2] / "assets" / "sounds"
    only = tuple(sys.argv[2:]) or AS_MADE + OWN_LEVEL
    out.mkdir(parents=True, exist_ok=True)
    for name, make in sorted(globals().items()):
        if name.startswith(only) and name.startswith(AS_MADE + OWN_LEVEL):
            loops, made = name.endswith("_ride"), make()
            # Turbo and Multiball never go below the level they first had.
            least = 0.4 if name.startswith(("turbo_", "pinball_")) else 0.0
            save(out / f"{name}.wav", made, level(made, loops, least) if name.startswith(OWN_LEVEL) else 0.72, loops)
            print(name)
