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


def save(path, samples, peak=0.72):
    top = max(abs(s) for s in samples) or 1
    tail = int(RATE * 0.06)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1), w.setsampwidth(2), w.setframerate(RATE)
        w.writeframes(b"".join(
            struct.pack("<h", int(32767 * peak * math.tanh(1.25 * s / top) / math.tanh(1.25) * min(1, (len(samples) - i) / tail)))
            for i, s in enumerate(samples)))


if __name__ == "__main__":
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[2] / "assets" / "sounds"
    out.mkdir(parents=True, exist_ok=True)
    for name, make in sorted(globals().items()):
        if name.startswith(("dragon_", "mixtape_")):
            save(out / f"{name}.wav", make())
            print(name)
