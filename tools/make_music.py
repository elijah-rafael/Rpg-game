#!/usr/bin/env python3
"""Composes and plays every piece of music in the game with numpy.  Usage: make_music.py OUT_DIR [names]

Three tunes come back all over the city, in other keys, tempos and instruments:
  TRACE   the detective: title, alley, noir, stroll, office, bar (a hint), battle, morning
  NAMES   those who are kept in mind: names, tmp, chapel, kernel (far away), battle_final (at the end), morning
  O3      relentlessly pleasant: steward, cloud, kernel, battle_boss, battle_final (in minor)
The rest have tunes of their own.  No brushes, no shaken or swept noise and no rain in any of them: cymbals are
struck metal (a handful of sines), and the only noise is the crack of a snare or a clap in the fights and the club.
"""
import sys, os, subprocess, wave, functools, re, zlib
import numpy as np

SR = 32000
OUT = sys.argv[1] if len(sys.argv) > 1 else "."
TAU = 2 * np.pi

def f(m): return 440.0 * 2 ** ((m - 69) / 12)
def T(d): return np.arange(int(d * SR)) / SR

# ------------------------------------------------------------------ instruments

def partials(fr, d, amp, decay=None, inh=0.0, vib=0.0, rate=5.2, late=.3, top=.42, seed=0):
    """A sum of overtones: amp(h) how loud, decay(h) how fast each dies."""
    t = T(d); y = np.zeros_like(t); g = np.random.default_rng(seed)
    bend = vib * np.sin(TAU * rate * t) * np.clip((t - late) / .35, 0, 1) if vib else 0
    for h in range(1, 40):
        q = h * fr * np.sqrt(1 + inh * h * h)
        if q > SR * top: break
        a = amp(h)
        if a < .0015: continue
        w = a * np.sin(TAU * q * t + h * bend + g.random() * .6)
        y += w * np.exp(-t * decay(h)) if decay else w
    return y

def shape(y, a, r, hold):
    """Fade in over a seconds; from `hold` on fade out over r."""
    t = np.arange(len(y)) / SR
    e = np.minimum(1, t / a) if a > 0 else 1.0
    k = np.clip((t - hold) / r, 0, 1)
    return y * e * .5 * (1 + np.cos(np.pi * k))

@functools.lru_cache(maxsize=6000)
def raw(inst, m, d):
    fr = f(m)
    if inst == "piano":
        L = min(d + .5, 5); k = 1 + (m - 60) / 40
        y = partials(fr, L, lambda h: np.exp(-h * fr / 2300) / h ** .55 * (1 if h != 7 else .4), lambda h: (.9 + .32 * h) * k, .00035)
        y += .5 * partials(fr * 1.0009, L, lambda h: np.exp(-h * fr / 1700) / h ** .7, lambda h: (.7 + .3 * h) * k, .00035, seed=2)
        return shape(y, .003, .3, d) * .42
    if inst == "rhodes":
        t = T(d + .7); mod = np.sin(TAU * fr * t) * 1.15 * np.exp(-t * 2.6) + .22 * np.sin(TAU * fr * 14 * t if fr * 14 < SR * .4 else 0 * t) * np.exp(-t * 16)
        y = np.sin(TAU * fr * t + mod) * np.exp(-t * 1.1) * (1 + .10 * np.sin(TAU * 4.3 * t)); return shape(y, .004, .5, d) * .75
    if inst == "vibes":
        t = T(d + 1.3); y = (np.sin(TAU * fr * t) + .32 * np.sin(TAU * fr * 4 * t) * np.exp(-t * 5) + .1 * np.sin(TAU * min(fr * 10, 12000) * t) * np.exp(-t * 22))
        return shape(y * np.exp(-t * 1.5) * (1 + .22 * np.sin(TAU * 5.4 * t)), .002, 1.0, d) * .7
    if inst == "bell":
        t = T(d + 1.6); y = np.sin(TAU * fr * t) + .4 * np.sin(TAU * fr * 2.76 * t) * np.exp(-t * 4) + .18 * np.sin(TAU * min(fr * 5.4, 13000) * t) * np.exp(-t * 9)
        return shape(y * np.exp(-t * 2.4), .002, .5, d + 1) * .7
    if inst == "box":   # a music box
        t = T(1.8); y = np.sin(TAU * fr * t) * np.exp(-t * 3) + .25 * np.sin(TAU * fr * 3.01 * t) * np.exp(-t * 8) + .15 * np.sin(TAU * min(fr * 6.2, 13000) * t) * np.exp(-t * 18)
        return shape(y, .001, .3, 1.4) * .7
    if inst == "guitar":
        L = d + .35; y = partials(fr, L, lambda h: abs(np.sin(np.pi * h * .21)) / h ** 1.05, lambda h: 1.6 + .55 * h, .00008); return shape(y, .003, .18, d) * .95
    if inst == "harp":
        L = max(d, 1.2) + .8; y = partials(fr, L, lambda h: abs(np.sin(np.pi * h * .37)) / h ** 1.35, lambda h: 1.3 + .5 * h); return shape(y, .003, .6, L - .7) * .95
    if inst == "steel":  # a slide guitar, slightly rough
        L = d + .4; y = np.tanh(1.6 * partials(fr, L, lambda h: abs(np.sin(np.pi * h * .14)) / h ** .85, lambda h: .8 + .35 * h, .0001, .22, 5.6, .2)); return shape(y, .006, .2, d) * .62
    if inst == "upright":
        L = d + .25; y = partials(fr, L, lambda h: np.exp(-h * fr / 420) / h ** .5 * (1.25 if h == 2 else 1), lambda h: 1.4 + .9 * h)
        t = T(L); y += .35 * np.sin(TAU * 92 * t) * np.exp(-t * 38); return shape(y, .005, .16, d) * 1.0
    if inst == "bass":
        L = d + .12; t = T(L); y = partials(fr, L, lambda h: np.exp(-h * fr / 520) / h ** .8, lambda h: .6 + .8 * h); return shape(y, .004, .1, d) * 1.0
    if inst == "sub":
        L = d + .15; y = np.tanh(1.4 * np.sin(TAU * fr * T(L))); return shape(y, .012, .13, d) * .8
    if inst == "horn":   # muted trumpet: narrow, a little nasal, vibrato that comes late
        L = d + .22; t = T(L)
        y = partials(fr, L, lambda h: (np.exp(-((h * fr - 1250) / 900) ** 2) + .30 * np.exp(-h * fr / 900)) / h ** .25, vib=.13, rate=5.1, late=.35)
        return shape(y * (.72 + .28 * np.exp(-t * 5)) * np.minimum(1, .55 + t * 6), .045, .16, d) * .42
    if inst == "sax":
        L = d + .22; t = T(L)
        y = partials(fr, L, lambda h: (np.exp(-((h * fr - 620) / 480) ** 2) + .45 * np.exp(-((h * fr - 1500) / 600) ** 2) + .22 * np.exp(-h * fr / 700)) / h ** .2, vib=.16, rate=4.9, late=.3)
        return shape(y * np.minimum(1, .5 + t * 5), .05, .16, d) * .36
    if inst == "flute":
        L = d + .2; y = partials(fr, L, lambda h: [0, 1, .34, .12, .05, .02][h] if h < 6 else 0, vib=.10, rate=5.3, late=.2); return shape(y, .06, .14, d) * .62
    if inst == "clarinet":
        L = d + .18; y = partials(fr, L, lambda h: (np.exp(-h * fr / 1500) / h ** .6) * (1 if h % 2 else .07), vib=.05, late=.4); return shape(y, .04, .13, d) * .55
    if inst == "harmonica":
        L = d + .15; t = T(L); y = sum(partials(fr * x, L, lambda h: np.exp(-h * fr / 2100) / h ** .55 * (1 if h % 2 else .55), vib=.05, rate=5.8, seed=i) for i, x in enumerate((.9985, 1.0015))) / 2
        return shape(y * (1 + .16 * np.sin(TAU * 5.8 * t) * np.clip((t - .25) * 4, 0, 1)), .05, .12, d) * .42
    if inst == "squeeze":  # an accordion
        L = d + .12; y = sum(partials(fr * x, L, lambda h: np.exp(-h * fr / 1900) / h ** .75, seed=i) for i, x in enumerate((.996, 1, 1.0045))) / 3; return shape(y, .05, .1, d) * .55
    if inst == "strings":
        L = d + .8; y = sum(partials(fr * x, L, lambda h: np.exp(-h * fr / 1300) / h ** .95, vib=.06, rate=4.6 + i * .5, late=.1, seed=i) for i, x in enumerate((.9965, .999, 1.002, 1.0045))) / 4
        return shape(y, min(.35, d * .4), .7, d) * .75
    if inst == "pizz":
        L = .5; y = partials(fr, L, lambda h: np.exp(-h * fr / 1100) / h ** .7, lambda h: 7 + 1.5 * h); return shape(y, .003, .1, .38) * 1.0
    if inst == "pad":
        L = d + 1.2; y = sum(partials(fr * x, L, lambda h: np.exp(-h * fr / 620) / h, seed=i) for i, x in enumerate((.996, 1, 1.0045))) / 3; return shape(y, .7, 1.1, d) * .9
    if inst == "organ":
        L = d + .2; t = T(L); y = sum(a * np.sin(TAU * fr * h * t + h) for h, a in ((.5, .35), (1, 1), (2, .5), (3, .2), (4, .16), (6, .05)) if fr * h < 12000) / 1.8; return shape(y, .05, .17, d) * .7
    if inst == "choir":  # voices far away, humming
        L = d + .8; y = sum(partials(fr * x, L, lambda h: (np.exp(-((h * fr - 420) / 260) ** 2) + .25 * np.exp(-((h * fr - 900) / 300) ** 2) + .1 / h) , vib=.09, rate=4.4 + i * .6, late=.1, seed=i) for i, x in enumerate((.996, 1.001, 1.005))) / 3
        return shape(y, .4, .7, d) * .5
    if inst == "lead":
        L = d + .15; y = partials(fr, L, lambda h: np.exp(-h * fr / 2600) / h ** .9 * (1 if h % 2 else .35), vib=.12, late=.15); y = y + .5 * partials(fr * 1.006, L, lambda h: np.exp(-h * fr / 1900) / h); return shape(y, .008, .1, d) * .5
    if inst == "brass":
        L = d + .15; t = T(L); y = sum(partials(fr * x, L, lambda h: np.exp(-h * fr / 1700) / h ** .55, seed=i) for i, x in enumerate((.998, 1.003))) / 2; return shape(y * (.6 + .4 * np.exp(-t * 6)), .02, .1, d) * .5
    if inst == "pluck":
        L = d + .25; y = partials(fr, L, lambda h: np.exp(-h * fr / 2200) / h ** .8 * (1 if h % 2 else .4), lambda h: 4 + 1.4 * h); return shape(y, .003, .12, d + .1) * .8
    if inst == "stab":
        L = d + .15; y = sum(partials(fr * x, L, lambda h: np.exp(-h * fr / 2300) / h ** .8, lambda h: 3 + .8 * h, seed=i) for i, x in enumerate((.994, 1, 1.006))) / 3; return shape(y, .004, .1, d) * .9
    if inst == "marimba":
        t = T(.7); y = np.sin(TAU * fr * t) * np.exp(-t * 6) + .35 * np.sin(TAU * min(fr * 3.93, 12000) * t) * np.exp(-t * 18); return shape(y, .002, .2, .5) * .9
    raise KeyError(inst)

def loud(y):
    """How loud it seems, in dB (A-weighted)."""
    q = np.fft.rfftfreq(SR, 1 / SR) + 1; a = 12194 ** 2 * q ** 4 / ((q * q + 20.6 ** 2) * np.sqrt((q * q + 107.7 ** 2) * (q * q + 737.9 ** 2)) * (q * q + 12194 ** 2))
    return 10 * np.log10(((np.abs(np.fft.rfft(y, SR)) * a) ** 2).sum() / len(y) / SR + 1e-12)

@functools.lru_cache(maxsize=2000)
def even(inst, m):
    """Brings every instrument, high or low, to about the same loudness, so that the numbers in the songs mean something."""
    if inst in ("upright", "bass", "sub"): return 1.0
    return 10 ** (((-20 if inst in ("strings", "pad", "choir") else -18) - loud(raw(inst, m, .6)[:int(.6 * SR)])) * .8 / 20)

@functools.lru_cache(maxsize=6000)
def note(inst, m, d): return raw(inst, m, d) * even(inst, m)

def metal(freqs, d, k, seed):
    t = T(d); g = np.random.default_rng(seed); return sum(np.sin(TAU * q * t + g.random() * 6) * (.6 + .8 * g.random()) for q in freqs) / len(freqs) * np.exp(-t * k)

@functools.lru_cache(maxsize=60)
def drum(n):
    g = np.random.default_rng(3)
    def crack(d, k, lo):
        w = g.normal(size=int(d * SR)); W = np.fft.rfft(w); q = np.fft.rfftfreq(len(w), 1 / SR); W *= np.exp(-((q - lo) / (lo * .55)) ** 2); y = np.fft.irfft(W, len(w)); return y / np.abs(y).max() * np.exp(-T(d)[:len(w)] * k)
    if n == "k": t = T(.3); return np.sin(TAU * (48 * t + 5 * (1 - np.exp(-t * 26)))) * np.exp(-t * 11) * np.minimum(1, t / .003)
    if n == "K": t = T(.3); return np.tanh(1.7 * np.sin(TAU * (47 * t + 10 * (1 - np.exp(-t * 30))))) * np.exp(-t * 10) * 1.1
    if n == "x": t = T(.07); return (np.sin(TAU * 1650 * t) + .5 * np.sin(TAU * 820 * t)) * np.exp(-t * 85) * .45          # rim
    if n == "f": t = T(.09); return (np.sin(TAU * 2100 * t) * .5 + np.sin(TAU * 1430 * t)) * np.exp(-t * 75) * .4 + crack(.09, 90, 1900) * .25   # fingers
    if n == "w": t = T(.12); return (np.sin(TAU * 980 * t) + .3 * np.sin(TAU * 2610 * t)) * np.exp(-t * 48) * .5         # wood block
    if n == "W": t = T(.12); return (np.sin(TAU * 740 * t) + .3 * np.sin(TAU * 1970 * t)) * np.exp(-t * 48) * .5
    if n == "h": return metal([4200, 5310, 6230, 7450, 8610, 9240, 10110], .05, 95, 1) * .55      # a closed cymbal, struck
    if n == "o": return metal([4200, 5310, 6230, 7450, 8610, 9240, 10110], .16, 26, 1) * .45
    if n == "r": y = metal([3120, 4180, 5230, 6070, 7411], .5, 9, 2) * .42; q = metal([5230, 8010], .05, 90, 4) * .3; y[:len(q)] += q; return y   # ride, tip of the stick
    if n == "j": return metal([4400, 6900, 9300], .9, 5, 5) * .4                         # triangle
    if n == "s": t = T(.16); return crack(.16, 30, 2300) * .5 + np.sin(TAU * 195 * t) * np.exp(-t * 26) * .6
    if n == "c": y = crack(.14, 32, 1500) * .6; z = y.copy(); z[int(.011 * SR):] += y[:-int(.011 * SR)] * .7; return z
    if n == "m": t = T(.35); return np.sin(TAU * (125 * t + 4 * (1 - np.exp(-t * 18)))) * np.exp(-t * 9)
    if n == "l": t = T(.4); return np.sin(TAU * (82 * t + 4 * (1 - np.exp(-t * 18)))) * np.exp(-t * 8)
    if n == "a": return metal([612, 1487, 2210, 3390, 4720], .8, 7, 6) * .7               # an anvil
    if n == "p": return metal([318, 797, 1290, 1880], .35, 13, 7) * .8                    # a pipe
    raise KeyError(n)

# ------------------------------------------------------------------ harmony

QUAL = {"": [0, 4, 7], "m": [0, 3, 7], "7": [0, 4, 7, 10], "maj7": [0, 4, 7, 11], "m7": [0, 3, 7, 10], "m9": [0, 3, 7, 10, 14], "maj9": [0, 4, 7, 11, 14], "9": [0, 4, 7, 10, 14], 
    "13": [0, 4, 10, 14, 21], "7b9": [0, 4, 7, 10, 13], "m7b5": [0, 3, 6, 10], "dim": [0, 3, 6, 9], "6": [0, 4, 7, 9], "69": [0, 4, 7, 9, 14], "m6": [0, 3, 7, 9], "sus": [0, 5, 7], "7sus": [0, 5, 7, 10], "5": [0, 7], "add9": [0, 4, 7, 14], "madd9": [0, 3, 7, 14]}
ROOT = {"C": 0, "Db": 1, "D": 2, "Eb": 3, "E": 4, "F": 5, "Gb": 6, "G": 7, "Ab": 8, "A": 9, "Bb": 10, "B": 11, "F#": 6, "C#": 1, "G#": 8}

def chord(c):
    k = re.match(r"([A-G][b#]?)(.*)", c); return ROOT[k[1]], QUAL[k[2]]

def voices(c, mid=62, n=4, tr=0):
    """The notes of a chord without its root when there are enough others, close together round `mid`."""
    r, q = chord(c); pcs = [(r + x + tr) % 12 for x in (q[1:] if len(q) > 3 else q)][:n]; out = []
    for pc in pcs:
        m = mid - 6 + (pc - (mid - 6)) % 12
        out.append(m)
    out = sorted(set(out))
    for k in range(len(out) - 1):       # no two of them a half step apart: the lower one goes on top instead
        if out[k + 1] - out[k] == 1: return sorted(out[:k] + [out[k] + 12] + out[k + 1:])
    return out

def low(c, lo=33, tr=0): r = (chord(c)[0] + tr) % 12; return lo + (r - lo) % 12

def spell(bars):
    """'Am9 Dm7/G7': one chord a bar, or two with a stroke -> [(bar, share of the bar, length, chord)]"""
    l = []
    for i, b in enumerate(bars.split()):
        p = b.split("/")
        for k, c in enumerate(p): l.append((i, k / len(p), 1 / len(p), c))
    return l

def tune(s):
    """'76:1.5 74:.5 r:2' -> [(note or None, beats)]"""
    return [(None if a == "r" else int(a), float(b)) for a, b in (x.split(":") for x in s.split() if x != "|")]

# ------------------------------------------------------------------ the desk

class Song:
    def __init__(s, name, bpm, bars, swing=0.0, bpb=4):
        s.name = name; s.b = 60 / bpm; s.bpb = bpb; s.bars = bars; s.n = int(round(bars * bpb * s.b * SR)); s.sw = swing
        s.dry = np.zeros((s.n, 2)); s.wet = np.zeros((s.n, 2)); s.ec = np.zeros((s.n, 2)); s.g = np.random.default_rng(zlib.crc32(name.encode())); s.loose = .006; s.log = []
    def put(s, y, beat, v, pan=0.0, room=.25, echo=0.0):
        fr = beat % 1
        if s.sw and abs(fr - .5) < .02: beat += s.sw
        elif s.sw and abs(fr - .75) < .02: beat += s.sw * .5
        i = int((beat * s.b + s.g.normal() * s.loose) * SR) % s.n
        v *= 1 + s.g.normal() * .05; l = np.sqrt(.5 * (1 - pan)); r = np.sqrt(.5 * (1 + pan)); k = 0
        while k < len(y):
            m = min(len(y) - k, s.n - i); q = y[k:k + m, None] * (v * np.array([l, r])); s.dry[i:i + m] += q
            if room: s.wet[i:i + m] += q * room
            if echo: s.ec[i:i + m] += q * echo
            k += m; i = 0
    def note(s, inst, m, beat, d, v=.2, pan=0.0, room=.25, echo=0.0): s.log.append((inst, int(m), beat, d, v)); s.put(note(inst, int(m), round(max(.03, d * s.b), 3)), beat, v, pan, room, echo)
    def sing(s, inst, t, bar, tr=0, v=.2, pan=0.0, room=.4, echo=0.0, slow=1.0, legato=.94, fit=None):
        """Plays a tune from a bar on. slow: 2 is half as fast. fit: {semitone: shift} bends it into another scale."""
        b = bar * s.bpb
        for m, d in (tune(t) if isinstance(t, str) else t):
            if m is not None: s.note(inst, m + tr + (fit or {}).get(m % 12, 0), b, d * slow * legato, v, pan, room, echo)
            b += d * slow
    def comp(s, inst, bars, bar, hits, v=.09, pan=0.0, mid=62, tr=0, room=.25, echo=0.0, n=4):
        """Chords on a rhythm: hits is a list of [(beat, length)] patterns, taken in turn bar by bar."""
        for i, at, ln, c in spell(bars):
            for b, d in hits[i % len(hits)]:
                if at <= b / s.bpb < at + ln - 1e-6:
                    q = voices(c, mid, n, tr)
                    for k, m in enumerate(q): s.note(inst, m, (bar + i) * s.bpb + b + k * .008, d, v, pan + (k - len(q) / 2) * .1, room, echo)
    def roll(s, inst, bars, bar, order, step, d, v=.08, mid=66, tr=0, spread=.35, room=.3, echo=0.0):
        """Broken chords: order picks from the chord's notes, over and over an octave higher when it runs past the end."""
        for i, at, ln, c in spell(bars):
            q = voices(c, mid, 5, tr); k = int(round(at * s.bpb / step))
            while k * step < (at + ln) * s.bpb - 1e-6:
                o = order[k % len(order)]
                if o is not None: s.note(inst, q[o % len(q)] + 12 * (o // len(q)), (bar + i) * s.bpb + k * step, d, v * (1.15 if k == 0 else 1), spread * (-1) ** k, room, echo)
                k += 1
    def bass(s, bars, bar, pat, inst="upright", v=.42, tr=0, lo=31):
        """pat: [(beat, interval or 'a' for a step towards the next chord, length)] patterns in turn"""
        l = spell(bars)
        for x, (i, at, ln, c) in enumerate(l):
            r = low(c, lo, tr); q = chord(c)[1]; nx = low(l[(x + 1) % len(l)][3], lo, tr); fifth = next((z for z in q if z in (6, 7)), 7)
            for b, k, d in pat[i % len(pat)]:
                if at <= b / s.bpb < at + ln - 1e-6:
                    m = nx + (1 if nx <= r else -1) if k == "a" else r + {5: fifth, 3: q[1], 7: q[3] if len(q) > 3 else 12, 1: 0, 8: 12}[k]
                    s.note(inst, m, (bar + i) * s.bpb + b, d, v * (1 if b == 0 else .86), 0, .08)
    def beat(s, pat, bar, bars, v=.5, step=.25, room=.12):
        pan = {"h": .25, "o": .25, "r": -.3, "x": .12, "f": -.12, "w": .35, "W": .2, "a": -.4, "p": .4, "j": .5, "m": .2, "l": -.2}
        for i in range(bars):
            for k, p in pat.items():
                p = p.split("|")[i % len(p.split("|"))]
                for j, c in enumerate(p):
                    if c != ".": s.put(drum(k), (bar + i) * s.bpb + j * step, v * (1 if c == "x" else .5), pan.get(k, 0), room)
    def solo(s, inst, bars, bar, scale, lo=64, hi=84, v=.15, pan=-.1, seed=1, busy=.8, room=.35, echo=0.0):
        """Improvises: short ideas that are repeated a step away, chord notes on the strong beats, breath at the ends."""
        g = np.random.default_rng(seed); cells = [[1, .5, .5, 1], [.5, .5, 1, 1.5], [1.5, .5, 1], [.5, .5, .5, .5, 1], [2, 1], [1, 1, .5, .5], [.5, 1, .5, 1]]
        pool = [m for m in range(lo, hi + 1) if m % 12 in scale]; cur = pool[len(pool) // 2]; cell = None; moves = None; cs = {}
        for i, at, ln, c in spell(bars): cs.setdefault(i, []).append((at, c))
        for i in sorted(cs):
            if i % 4 in (0, 2) or cell is None: cell = cells[g.integers(len(cells))]; moves = [int(z) for z in g.choice([-2, -1, -1, 1, 1, 2, 3, -3], len(cell))]
            if i % 4 == 3 or g.random() > busy: use, mv = cell[:2], moves[:2]
            else: use, mv = cell, moves
            b = 0.0 if i % 2 == 0 else .5
            for d, k in zip(use, mv):
                if b >= s.bpb - .4: break
                j = min(range(len(pool)), key=lambda z: abs(pool[z] - cur)); j = int(np.clip(j + k, 0, len(pool) - 1)); cur = pool[j]
                if b % 1 == 0:
                    c = [x for a, x in cs[i] if a <= b / s.bpb + 1e-6][-1]; r, q = chord(c); want = [(r + x) % 12 for x in q]
                    cur = min((m for m in range(lo, hi + 1) if m % 12 in want), key=lambda m: abs(m - cur) + (.5 if m == cur else 0))
                last = d is use[-1] and i % 4 == 3
                s.note(inst, cur, (bar + i) * s.bpb + b, min(d * (.9 if not last else 1.8), s.bpb - b), v * (1.1 if b % 1 == 0 else .9), pan, room, echo); b += d
    def done(s, lufs=-16.5, echo=0.0, fb=.35, beats=.75, tail=1.8, dark=2600, wide=True):
        y = s.dry.copy()
        if echo:
            d = int(beats * s.b * SR); w = np.zeros_like(y)
            for i in range(1, 5): w += np.roll(s.ec, d * i, 0)[:, ::(-1 if i % 2 else 1)] * fb ** (i - 1)
            y += w * echo; s.wet += w * echo * .3
        n = min(int(tail * SR), s.n); t = np.arange(n) / SR; g = np.random.default_rng(5); q = np.fft.rfftfreq(s.n, 1 / SR)
        for c in (0, 1):   # a dark room, so that nothing in it hisses
            ir = np.zeros(s.n); ir[:n] = g.normal(size=n) * np.exp(-t * 6.0 / tail) * np.minimum(1, t / .012); H = np.fft.rfft(ir) / (1 + (q / dark) ** 2) / (1 + (90 / np.maximum(q, 1)) ** 4)
            H /= np.sqrt((np.abs(H) ** 2).mean() / 1); y[:, c] += np.fft.irfft(np.fft.rfft(s.wet[:, c]) * H, s.n) * .55
        y -= y.mean(0); y /= np.abs(y).max()
        name, p = s.name, f"{OUT}/{s.name}.wav"
        for go in (0, 1):   # measure how loud it is, then set it
            z = y if go == 0 else np.tanh(y * gain * 1.1) / 1.1
            z = np.clip(z, -.97, .97)
            with wave.open(p, "wb") as w: w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((z * 32767).astype("<i2").tobytes())
            if go == 0:
                e = subprocess.run(["ffmpeg", "-hide_banner", "-i", p, "-af", "ebur128", "-f", "null", "-"], capture_output=True, text=True).stderr; gain = 10 ** ((lufs - float(re.findall(r"I:\s+(-?[\d.]+) LUFS", e)[-1])) / 20)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", p, "-c:a", "libvorbis", "-q:a", "2.5", f"{OUT}/{name}.ogg"], check=True); os.remove(p)
        print("%-14s %3d s" % (name, s.n / SR), flush=True)

# ------------------------------------------------------------------ the tunes that come back

TRACE = "76:1.5 74:.5 72:2 | r:2 71:.5 72:.5 69:1 | 69:1.5 r:1.5 65:.5 69:.5 | 68:3 r:1"
TRACE2 = "81:1.5 79:.5 76:1.5 r:.5 | 77:1 76:1 72:2 | r:2 74:.5 76:.5 74:1 | 71:1 68:3"
TRACE_B = "77:1.5 76:.5 74:1 72:1 | 71:3 r:1 | 76:1.5 74:.5 72:1 71:1 | 69:3 r:1 | 74:1 72:.5 74:.5 77:1 76:1 | 74:1 71:1 68:2 | 69:4 | r:4"
TC = "Am7 F6 Dm9 E7b9 "                       # what it walks on
TB = "Dm7 G13 Cmaj9 Fmaj7 Bm7b5 E7b9 Am9 Am9 "
NAMES = "67:1 72:1 74:1 76:1 | 74:1 72:1 69:2 | 67:1 72:1 74:1 79:1 | 76:2 74:2 | 81:1 79:1 76:2 | 79:1 76:1 74:2 | 72:1 74:1 72:1 69:1 | 72:4"
NC = "C F C G F C Dm7/G7sus C "
NC_M = "Am F Am Em F Am Dm7/F Am "              # the same tune over darker chords
O3 = "72:1.5 76:.5 79:2 | 77:1 76:1 72:2 | 69:1.5 72:.5 76:2 | 74:1 71:1 67:2"
O3B = "84:1.5 83:.5 79:2 | 81:1 79:1 76:2 | 77:1 76:1 74:1 72:1 | 74:3 r:1"
OC = "Cmaj7 Am7 Fmaj7 G7 "
TEMP = "72:.5 74:.5 77:.5 79:.5 84:1 r:1 | 82:.5 79:.5 77:1 r:2 | 72:.5 74:.5 77:.5 79:.5 86:1 84:1 | 81:2 r:2"
AM = {9, 11, 0, 2, 4, 5, 7}; AMB = {9, 0, 2, 3, 4, 7}
WALK = [[(0, 1, .95), (1, 3, .95), (2, 5, .95), (3, "a", .9)], [(0, 1, .95), (1, 5, .95), (2, 7, .95), (3, "a", .9)]]
TWO = [[(0, 1, 1.8), (2.5, 5, 1.2)], [(0, 1, 1.8), (2, 5, 1), (3, "a", .9)]]
LONG = [[(0, 1, 3.6)]]
CH = [[(.5, 1.2), (2.5, 1.2)], [(0, .5), (1.5, 2)]]
SW = [[(1.5, .4), (3, .8)], [(0, .4), (2.5, .5)], [(.5, .4), (3.5, .4)], [(1, .3), (2.5, .9)]]

# ------------------------------------------------------------------ the detective

def title():
    s = Song("title", 66, 40); s.loose = .012
    s.sing("piano", TRACE, 0, v=.26, echo=.2); s.bass(TC, 0, LONG, v=.3)
    for b in (4, 8): s.comp("strings", TC, b, [[(0, 3.9)]], v=.045); s.bass(TC, b, LONG, v=.36); s.roll("piano", TC, b, [0, 2, 3, 1, 4, 2, 3, 1], .5, .6, .07)
    s.sing("horn", TRACE, 4, v=.2, pan=.1, room=.8); s.sing("horn", TRACE2, 8, v=.2, pan=.1, room=.8)
    s.comp("pad", TB, 12, [[(0, 3.9)]], v=.07); s.bass(TB, 12, TWO, v=.34); s.sing("piano", TRACE_B, 12, v=.24, echo=.2); s.roll("vibes", TB, 12, [None, 1, 2, None, 3, None, 2, 1], .5, .5, .05)
    for b in (20, 24): s.comp("strings", TC, b, [[(0, 3.9)]], v=.06); s.bass(TC, b, TWO, v=.38); s.roll("harp", TC, b, [0, 1, 2, 3, 4, 5, 4, 2], .5, .5, .07)
    s.sing("strings", TRACE, 20, v=.13, room=.6); s.sing("horn", TRACE, 20, -12, v=.12, room=.7); s.sing("strings", TRACE2, 24, v=.13, room=.6); s.sing("horn", TRACE2, 24, v=.15, pan=.2, room=.8)
    s.comp("pad", NC_M, 28, [[(0, 3.9)]], v=.07); s.bass(NC_M, 28, LONG, v=.34); s.sing("box", NAMES, 28, 12, v=.12, room=.7, echo=.3)
    s.comp("strings", TC, 36, [[(0, 3.9)]], v=.035); s.bass(TC, 36, LONG, v=.3); s.sing("piano", TRACE, 36, -12, v=.2, room=.6)
    s.done(-16.5, .5, .4, 1.5, 2.6)

def alley():  # the first minutes: hardly anything, and far away
    s = Song("alley", 60, 32); s.loose = .015
    for i in range(8): s.bass(TC, i * 4, LONG if i % 2 == 0 else [[(0, 1, 2.4), (3, 5, .8)]], v=.36)
    for b in range(0, 32, 4): s.comp("rhodes", TC, b, [[(.5, 3)], [(1, 2.4)]], v=.055, room=.5)
    s.sing("horn", TRACE, 4, v=.15, room=1.0, pan=.3); s.sing("vibes", TRACE, 12, v=.17, room=.6, echo=.4); s.sing("horn", TRACE2, 16, v=.15, room=1.0, pan=.3); s.sing("piano", TRACE, 24, -12, v=.2, room=.6, echo=.3)
    for b, m in ((2, 88), (35, 83), (38, 81), (82, 88), (87, 84), (113, 81), (116, 80), (123, 76)): s.note("bell", m, b, 1, .05, .5, .8, .5)
    for b in range(0, 32, 2): s.put(drum("f"), b * 4 + 2, .16, .3, .7)
    s.done(-18, .5, .45, 1.5, 2.8)

def noir():  # Userland: the walking-pace jazz, now without the brushes
    s = Song("noir", 76, 56, .13); D = {"k": "x.......o.......|x.........o.....", "x": "............x...|....o.......x...", "f": "....x.......x..."}; R = {"r": "x...x.o.x...x.o.", "k": "x.......o.......", "x": "............o..."}
    s.comp("rhodes", TC, 0, CH, v=.085); s.bass(TC, 0, TWO)
    s.beat({"f": "....x.......x..."}, 0, 4, .32)
    for b, d in ((4, D), (8, D), (20, R), (24, D), (32, R), (36, R), (48, D)): s.beat(d, b, 4 if b != 12 else 8, .36); s.comp("rhodes", TC, b, CH if d is D else SW, v=.08); s.bass(TC, b, TWO if d is D else WALK, v=.42)
    s.sing("horn", TRACE, 4, v=.2, pan=.15); s.sing("horn", TRACE2, 8, v=.2, pan=.15)
    s.comp("rhodes", TB, 12, CH, v=.08); s.bass(TB, 12, WALK); s.beat(R, 12, 8, .34); s.sing("piano", TRACE_B, 12, v=.2, pan=-.15, echo=.15)
    s.sing("horn", TRACE, 20, v=.19, pan=.15); s.roll("vibes", TC, 20, [None, None, 2, None, None, 3, 1, None], .5, .5, .06)
    s.sing("sax", TRACE2, 24, -12, v=.22, pan=-.1)
    s.comp("rhodes", TB, 28, SW, v=.07); s.solo("sax", TC, 28, AM, 57, 76, .19, -.15, 5); s.bass(TC, 28, WALK); s.beat(R, 28, 4, .36)
    s.solo("sax", TC + TC, 32, AM, 59, 79, .19, -.15, 8)
    s.comp("rhodes", TB, 40, SW, v=.075); s.bass(TB, 40, WALK); s.beat(R, 40, 8, .36); s.sing("horn", TRACE_B, 40, v=.19, pan=.15); s.comp("strings", TB, 40, [[(0, 3.8)]], v=.028)
    s.sing("horn", TRACE, 48, v=.2, pan=.15); s.sing("piano", TRACE, 48, -12, v=.1, pan=-.2)
    s.comp("rhodes", TC, 52, [[(0, 3)]], v=.08); s.bass(TC, 52, LONG); s.sing("vibes", "88:1 86:1 84:2 | r:4 | 81:1 77:1 76:2 | 80:4", 52, v=.12, echo=.3)
    s.done(-16.5, .35, .3, 1.5, 1.9)

def stroll():  # Userland again: the same tune with its hands in its pockets, swinging
    s = Song("stroll", 116, 64, .16); A_ = "Am7 D9 Dm7 G13 Cmaj9 Fmaj7 Bm7b5 E7b9 "; H = {"r": "x...x.x.x...x.x.", "x": "....o.......o...", "k": "x.........o.....", "f": "....x.......x..."}
    T_ = "76:1.5 74:.5 72:1 69:1 | r:1 72:.5 74:.5 78:1 76:1 | 77:1.5 76:.5 74:1 72:1 | r:1 71:.5 74:.5 76:2 | 79:1.5 76:.5 74:1 71:1 | r:1 69:.5 72:.5 76:1 74:1 | 74:1.5 72:.5 71:1 69:1 | 68:2 r:2"
    for i in range(8):
        b = i * 8; A = A_ if i < 7 else TC + TC; s.comp("rhodes" if i not in (3, 4) else "guitar", A, b, SW, v=.08 if i not in (3, 4) else .10); s.bass(A, b, WALK if i else TWO, v=.4)
        s.beat(H if i else {"f": "....x.......x..."}, b, 8, .3)
    s.sing("vibes", T_, 8, v=.2, echo=.1); s.sing("clarinet", T_, 16, v=.17, pan=.15); s.sing("vibes", T_, 16, v=.07)
    A = A_; s.solo("vibes", A, 24, AM, 67, 88, .17, -.15, 12); s.solo("clarinet", A, 32, AM, 62, 84, .16, .15, 17)
    s.sing("piano", TEMP, 40, -5, v=.17); s.sing("vibes", TEMP, 44, -5, v=.17, echo=.2); s.sing("vibes", T_, 48, v=.18); s.sing("clarinet", T_, 48, v=.13, pan=.2); s.sing("piano", TRACE, 56, v=.16); s.sing("horn", TRACE2, 60, v=.15, pan=.2)
    s.done(-16.5, .25, .25, 1, 1.4)

def office():  # late, alone, one lamp
    s = Song("office", 63, 32); s.loose = .016; X = "Am7 Fmaj7 Dm9/G13 Cmaj9 Fmaj7 Bm7b5/E7b9 Am9 E7b9 "
    M = "r:1 64:.5 69:.5 71:1 72:1 | 76:1.5 74:.5 72:2 | 74:1 72:.5 69:.5 67:1 64:1 | 71:3 r:1 | 72:1.5 71:.5 69:1 65:1 | 69:1 71:.5 72:.5 74:1 68:1 | 69:3 r:1 | r:4"
    for i, c in enumerate((X, TC + TC, X, TC + TC)): s.comp("piano", c, i * 8, [[(0, 3.6)], [(0, 1.7), (2, 1.8)]], v=.08, mid=57); s.bass(c, i * 8, LONG if i % 2 == 0 else TWO, v=.3)
    s.sing("piano", M, 0, v=.22, room=.4); s.sing("piano", TRACE, 8, v=.22, room=.4); s.sing("piano", TRACE2, 12, v=.21, room=.4); s.sing("horn", M, 16, v=.13, room=.9, pan=.2); s.roll("rhodes", X, 16, [None, 1, 2, 3], .5, .5, .05); s.sing("piano", TRACE, 24, 0, v=.2, room=.5); s.sing("vibes", "76:4 | 72:4 | 77:2 74:2 | 71:4", 28, v=.12, room=.6, echo=.3)
    s.done(-18, .4, .4, 1, 2.2)

def bar():  # a small smoky trio
    s = Song("bar", 108, 64, .16); A = "Dm9 G13 Cmaj9 A7b9 "; B = "Fmaj7 F#dim Em7 A7 Dm9 G7b9 C69 A7b9 "
    M = "74:1.5 77:.5 76:1 r:1 | 74:.5 71:.5 69:1 r:2 | 72:1 76:.5 79:.5 83:1 79:1 | 82:1 79:1 76:1 73:1"; M2 = "81:1.5 79:.5 76:2 | 78:1.5 75:.5 72:2 | 79:1 76:1 74:1 71:1 | 73:3 r:1 | 77:1 76:.5 74:.5 72:1 69:1 | 71:1 68:1 65:1 r:1 | 64:1 67:1 72:2 | r:4"
    H = {"r": "x...x.x.x...x.x.", "x": "............o...|....o...........", "k": "o.......o......."}
    form = (A + A) + B + A; forms = [form + A, form + "Dm7 Bb6 Gm7 A7b9 "]
    for k in (0, 1):
        o = 4 + k * 28; form = forms[k]; s.comp("piano", form, o, SW, v=.075, pan=-.15); s.bass(form, o, WALK, v=.42); s.beat(H, o, 24, .32)
    s.comp("piano", A, 0, SW, v=.08); s.bass(A, 0, WALK); s.beat({"f": "....x.......x..."}, 0, 4, .3)
    s.sing("sax", M, 4, -12, v=.21); s.sing("sax", M, 8, -12, v=.21); s.sing("sax", M2, 12, -12, v=.21); s.sing("sax", M, 20, -12, v=.21); s.solo("sax", A, 24, AM, 57, 76, .19, .1, 41)
    s.comp("piano", A, 28, SW, v=.075); s.bass(A, 28, WALK); s.beat(H, 28, 4, .32)
    s.solo("piano", form, 32, AM, 67, 88, .16, -.1, 23); s.sing("sax", TRACE, 52, 5 - 12, v=.19); s.comp("piano", A + A, 56, SW, v=.075); s.bass(A + A, 56, WALK); s.beat(H, 56, 8, .32); s.sing("sax", M, 56, -12, v=.21); s.solo("vibes", A, 60, AM, 69, 86, .14, .2, 9)
    s.done(-17, 0, tail=1.1)

def morning():  # after the end: both tunes together, in the light
    s = Song("morning", 84, 48, .08); C2 = "Cmaj9 Am7 Dm9 G13 "; fit = {8: -1}
    H = {"r": "x...x.o.x...x.o.", "k": "x.......x.o.....", "x": "....x.......x..."}
    for i in range(6): s.bass(NC, i * 8, TWO, v=.4); s.comp("piano", NC, i * 8, [[(0, 1.5), (2.5, 1.2)], [(0, 1), (1.5, 2)]], v=.08); 
    s.beat({"f": "....x.......x..."}, 4, 4, .3); s.beat(H, 8, 32, .32)
    s.sing("piano", NAMES, 0, v=.2); s.sing("horn", NAMES, 8, v=.19, pan=.15); s.comp("strings", NC, 8, [[(0, 3.8)]], v=.035)
    s.sing("vibes", "76:1.5 74:.5 72:2 | r:2 72:.5 74:.5 77:1 | 76:1.5 r:1.5 72:.5 76:.5 | 74:3 r:1 | 81:1.5 79:.5 76:1.5 r:.5 | 79:1 76:1 72:2 | r:2 74:.5 76:.5 77:1 | 76:4", 16, v=.18, echo=.15); s.comp("strings", NC, 16, [[(0, 3.8)]], v=.03)
    s.sing("strings", NAMES, 24, v=.12); s.sing("horn", "76:1.5 74:.5 72:2 | r:2 72:.5 74:.5 77:1 | 76:1.5 r:1.5 72:.5 76:.5 | 74:3 r:1 | 81:1.5 79:.5 76:1.5 r:.5 | 79:1 76:1 72:2 | r:2 74:.5 76:.5 77:1 | 76:4", 24, v=.15, pan=.2); s.roll("harp", NC, 24, [0, 1, 2, 3, 4, 3, 2, 1], .5, .5, .07)
    s.solo("sax", NC, 32, {0, 2, 4, 7, 9}, 60, 79, .18, -.1, 4); s.sing("choir", NAMES, 40, -12, v=.16, room=.6); s.sing("box", NAMES, 40, 12, v=.12, echo=.3)
    s.done(-16.5, .3, .3, .75, 1.8)

# ------------------------------------------------------------------ those who are kept in mind

def names():
    s = Song("names", 72, 40); s.loose = .012
    for i, c in enumerate((NC, NC, NC_M, NC, NC)):
        s.bass(c, i * 8, LONG if i in (0, 4) else TWO, v=.3); s.roll("guitar", c, i * 8, [0, 2, 3, 2, 4, 2, 3, 1], .5, .8, .085, mid=60)
        if i in (2, 3): s.comp("strings", c, i * 8, [[(0, 3.9)]], v=.04)
    s.sing("box", NAMES, 0, 12, v=.17, room=.6, echo=.25); s.sing("flute", NAMES, 8, v=.17, room=.5); s.sing("clarinet", "64:4 | 60:4 | 64:2 67:2 | 71:2 67:2 | 69:4 | 67:4 | 65:2 71:2 | 67:4", 8, v=.08, pan=.3)
    s.sing("choir", NAMES, 16, -12, v=.18, room=.7); s.sing("piano", "76:1.5 74:.5 72:2 | r:4 | 76:1.5 74:.5 72:2 | 71:4 | 77:2 76:2 | 72:4 | 74:2 68:2 | 69:4", 16, v=.13, echo=.2); s.sing("harmonica", NAMES, 24, v=.14, pan=.1, room=.5); s.sing("box", NAMES, 32, 12, v=.15, room=.7, echo=.3)
    s.done(-18, .4, .35, 1, 2.2)

def tmp():  # /tmp: a slow blues on a porch that may not be there tomorrow
    s = Song("tmp", 82, 48, .17); B = "Am7 Dm7 Am7 Am7 Dm7 Dm7 Am7 Am7 E7 Dm7 Am7 E7 "; E_ = {9, 0, 2, 3, 4, 7}
    H = {"k": "x.......x.o.....", "x": "....x.......x...", "w": "..........o...o."}
    for i in range(4):
        b = i * 12; c = B if i != 2 else NC_M + "F G Am E7 "
        s.comp("guitar", c, b, [[(0, .5), (.5, .3), (1, .5), (1.5, .3), (2, .5), (2.5, .3), (3, .5), (3.5, .3)]], v=.07, mid=57, n=3); s.bass(c, b, [[(0, 1, 1.4), (1.5, 1, .5), (2, 5, 1), (3, 7, .9)]], v=.42)
        s.beat(H if i else {"k": "x.......x.......", "f": "....x.......x..."}, b, 12, .36)
    L = "r:1 76:.5 79:.5 81:2 | 79:.5 76:.5 74:1 72:2 | r:1 72:.5 74:.5 76:1 72:.5 69:.5 | 69:3 r:1"
    s.sing("harmonica", L, 0, v=.16, room=.4); s.sing("steel", "69:2 72:1 74:1 | 72:3 r:1 | 74:.5 72:.5 69:1 67:2 | 69:3 r:1", 4, v=.16, pan=-.2); s.sing("harmonica", "76:1 74:1 71:2 | 74:1 72:1 69:2 | 69:4 | r:4", 8, v=.16)
    s.solo("steel", B, 12, E_, 57, 79, .16, -.2, 31, .7); s.sing("harmonica", NAMES, 24, v=.16, room=.45); s.sing("steel", NAMES, 24, -12, v=.08, pan=-.3); s.solo("harmonica", "F G Am E7 ", 32, AM, 64, 81, .15, .1, 3); s.solo("harmonica", B[:28], 36, E_, 64, 84, .15, .1, 14, .75); s.sing("steel", "76:1 74:1 71:2 | 74:1 72:1 69:2 | 69:4 | r:4", 44, v=.16)
    s.done(-16.5, 0, tail=1.3)

def chapel():
    s = Song("chapel", 60, 32); s.loose = .01; X = "Am Em F C Dm Am Bm7b5 E "
    for i, c in enumerate((X, NC, X, NC)):
        s.comp("organ", c, i * 8, [[(0, 3.95)], [(0, 1.95), (2, 1.95)]], v=.07, mid=60, n=4, room=.5); s.bass(c, i * 8, LONG, "organ", .10, lo=36)
    s.sing("organ", "76:2 72:2 | 71:2 67:2 | 69:1 72:1 77:2 | 76:4 | 77:2 74:2 | 72:2 76:2 | 74:2 71:2 | 68:4", 0, v=.10, room=.6); s.sing("choir", NAMES, 8, -12, v=.2, room=.8); s.sing("bell", NAMES, 8, 12, v=.05, room=.7)
    s.roll("bell", X, 16, [None, 2, None, 3, None, 4, None, 1], .5, .8, .05); s.sing("choir", "69:4 | 67:4 | 65:4 | 67:4 | 65:4 | 64:4 | 62:4 | 64:4", 16, v=.16, room=.8); s.sing("strings", NAMES, 24, v=.12, room=.7); s.sing("choir", NAMES, 24, -12, v=.16, room=.8)
    s.done(-17.5, 0, tail=3.4)

# ------------------------------------------------------------------ O3

def steward():  # relentlessly pleasant
    s = Song("steward", 108, 56); X = "Cmaj7 Am7 Fmaj7 G7 "; Y = "Fmaj7 Em7 Dm7 G7 Fmaj7 Em7 Dm7 Db7 "
    BO = [[(0, 1, 1.3), (1.5, 5, .4), (2, 5, 1.3), (3.5, 1, .4)]]; H = {"w": "x.....x...x.....", "x": "..x...x..x..x...", "k": "x.....o.x.....o.", "h": "o.o.o.o.o.o.o.o."}
    for b, c in ((0, X), (4, X), (8, X), (12, Y), (20, X), (24, X), (28, Y), (36, X), (40, X), (44, X), (48, Y)):
        n = len(c.split()); s.roll("vibes", c, b, [0, 1, 2, 3, 2, 1, 2, 1], .5, .4, .07); s.bass(c, b, BO, "bass", .3); s.comp("organ", c, b, [[(1, .3), (3, .3)]], v=.035); s.beat(H, b, n, .26)
    s.sing("flute", O3, 4, v=.15); s.sing("flute", O3B, 8, v=.15); s.sing("strings", "81:2 79:2 | 79:3 76:1 | 77:2 74:2 | 74:4 | 81:2 79:2 | 79:3 76:1 | 77:2 74:2 | 73:4", 12, v=.08); s.sing("bell", O3, 20, 12, v=.07); s.sing("flute", O3, 20, v=.13); s.sing("bell", O3B, 24, v=.08); s.sing("clarinet", "81:2 79:2 | 79:3 76:1 | 77:2 74:2 | 74:4 | 81:2 79:2 | 79:3 76:1 | 77:2 74:2 | 73:4", 28, -12, v=.13)
    s.sing("flute", O3, 40, 12, v=.08); s.sing("flute", O3, 40, v=.13); s.sing("strings", O3B, 44, v=.09); s.sing("flute", O3, 48, 5, v=.12)
    for b in (19, 35, 55): s.note("bass", 37, b * 4 + 2, 1.8, .3)          # the one wrong note
    s.done(-18, 0, tail=1.2)

def cloud():  # The Cloud: O3's tune in glass and very clean electronics
    s = Song("cloud", 100, 56); X = "C69 Am7 F69 G13 "; Z = "Eb69 Cm7 Ab69 Bb13 "
    BA = [[(0, 1, .7), (1.5, 1, .3), (2.5, 5, .4), (3.5, 8, .3)], [(0, 1, .7), (1.75, 8, .3), (2.5, 1, .8)]]; H = {"k": "x.......x.x.....|x.....o.x.......", "f": "....x.......x...", "h": "..o...o...o...o."}
    for b, c in ((0, X), (4, X), (8, X), (12, X), (16, Z), (20, Z), (24, X), (28, X), (32, X), (36, X), (40, Z), (44, Z), (48, X), (52, X)):
        s.roll("pluck", c, b, [0, 2, 4, 1, 3, 5, 2, 4], .5, .2, .06, mid=70, echo=.5); s.comp("pad", c, b, [[(0, 3.9)]], v=.06)
        if b >= 4 and b != 32: s.bass(c, b, BA, "bass", .36); s.beat(H, b, 4, .34)
    s.sing("vibes", O3, 8, v=.17, echo=.3); s.sing("vibes", O3B, 12, v=.17, echo=.3); s.sing("lead", "75:3 74:1 | 72:4 | 72:1 74:1 75:2 | 77:4 | 79:3 77:1 | 75:4 | 72:1 70:1 68:2 | 70:4", 16, v=.09, echo=.3, room=.5); s.sing("vibes", O3, 24, v=.13); s.sing("flute", O3, 24, v=.10, pan=.2); s.solo("rhodes", X + X, 28, {0, 2, 4, 7, 9, 11}, 65, 84, .16, -.1, 19, echo=.3)
    s.sing("bell", O3, 36, 12, v=.07, echo=.4); s.sing("lead", "75:3 74:1 | 72:4 | 72:1 74:1 75:2 | 77:4 | 79:3 77:1 | 75:4 | 72:1 70:1 68:2 | 70:4", 40, v=.09, echo=.3, room=.5); s.sing("strings", O3, 48, v=.09); s.sing("vibes", O3B, 52, v=.15, echo=.3)
    s.done(-16.5, .45, .4, .75, 1.6)

def kernel():  # the island and the rings: O3 underneath, the names very far off
    s = Song("kernel", 80, 48); s.loose = .002; X = "Cm Ab Fm G "
    for b in range(0, 48, 4):
        X = {28: "Cm Ab Cm Eb/Gm ", 32: "Ab Cm/Gm Fm Cm "}.get(b, "Cm Ab Fm G ")
        s.comp("pad", X, b, [[(0, 3.9)]], v=.08, mid=55); s.bass(X, b, [[(0, 1, .4), (1, 1, .3), (2, 1, .4), (3, 1, .3), (3.5, 8, .3)]] if b % 16 >= 4 else LONG, "sub", .36, lo=29)
        if b >= 8: s.roll("marimba", X, b, [0, 1, 2, 0, 1, 2, 0, 1] if b < 24 else [0, 2, 1, 3, 2, 4, 3, 1], .5, .2, .08, mid=60, echo=.5)
        if b >= 16: s.beat({"k": "x.......x..o....", "p": "......o.........|..........o.....", "x": "............x..."}, b, 4, .34)
    fit = {4: -1, 9: -1, 11: 0}; s.sing("bell", O3, 12, fit=fit, v=.10, echo=.6, room=.7); s.sing("strings", O3B, 20, -12, fit=fit, v=.10, room=.6); s.sing("choir", NAMES, 28, -12, fit=fit, v=.17, room=.9); s.sing("brass", O3, 36, -12, fit=fit, v=.12, room=.5); s.sing("strings", O3, 36, fit=fit, v=.09); s.sing("bell", O3B, 40, fit=fit, v=.09, echo=.6, room=.7)
    s.done(-17, .5, .45, .75, 2.6)

# ------------------------------------------------------------------ the other sectors

def ports():  # The Docks: fog, a squeezebox, six beats to the bar
    s = Song("ports", 176, 80, 0, 6); X = "Dm Bb C Am Dm Bb Gm A7 "; Y = "F C Dm Am Bb F Gm A7 "
    M = "69:3 74:2 76:1 | 77:3 74:3 | 76:2 74:1 72:3 | 69:6 | 69:3 74:2 76:1 | 77:2 79:1 77:3 | 74:2 76:1 74:2 70:1 | 69:6"; M2 = "81:3 77:3 | 79:2 77:1 76:3 | 77:2 76:1 74:3 | 72:6 | 74:3 77:2 74:1 | 72:3 69:3 | 70:2 74:1 79:3 | 73:6"
    for i, c in enumerate((X, X, X, Y, X, Y, X, Y, X, X)):
        b = i * 8; s.bass(c, b, [[(0, 1, 2.6), (3, 5, 2.4)]], v=.42); s.comp("guitar", c, b, [[(1, .8), (2, .8), (4, .8), (5, .8)]], v=.055, mid=60, n=3)
        if i: s.beat({"k": "x.....", "w": "...x..|...x.o", "x": "...o.."}, b, 8, .34, 1.0)
        s.comp("squeeze", c, b, [[(0, 5.7)]], v=.028, mid=58)
    s.sing("squeeze", M, 8, v=.18); s.sing("squeeze", M, 16, v=.18); s.sing("flute", M, 16, 12, v=.07, pan=.25); s.sing("squeeze", M2, 24, v=.18); s.sing("clarinet", M, 32, -12, v=.17, pan=-.2); s.sing("squeeze", M2, 40, v=.18); s.sing("flute", M2, 40, v=.08, pan=.25); s.sing("horn", M, 48, v=.15, room=.9); s.sing("harmonica", M2, 56, v=.18); s.sing("squeeze", M, 64, v=.18); s.sing("clarinet", M, 64, -12, v=.12); s.sing("bell", "81:6 | 77:6 | 79:6 | 76:6 | 77:6 | 74:6 | 74:6 | 73:6", 72, v=.07, room=.8, echo=.4)
    s.done(-16.5, .35, .4, 3, 2.2)

def shanty():  # inside, by the harbour: the same crew, warmer and louder
    s = Song("shanty", 132, 64, .06); X = "G C G D G C G/D G "; Y = "Em C G D Em C D D "
    M = "67:1 71:1 74:1 71:.5 74:.5 | 76:1 72:1 74:2 | 71:1 74:.5 71:.5 67:1 71:1 | 69:3 62:1 | 67:1 71:1 74:1 71:.5 74:.5 | 76:1 79:1 76:1 72:1 | 74:1 71:1 72:1 69:1 | 67:3 r:1"; M2 = "79:1.5 78:.5 76:2 | 76:1 74:1 72:2 | 74:1.5 72:.5 71:1 67:1 | 69:4 | 79:1.5 78:.5 76:2 | 76:1 74:1 72:1 76:1 | 74:2 78:2 | 74:4"
    for i, c in enumerate((X, X, Y, X, Y, X, Y, X)):
        b = i * 8; s.bass(c, b, [[(0, 1, .9), (2, 5, .9)]], v=.42); s.comp("guitar", c, b, [[(1, .4), (3, .4), (3.5, .3)]], v=.09, mid=62, n=3); s.beat({"k": "x.......x.......", "f": "....x.......x...", "w": "......o.......o."} if i else {"k": "x.......x.......", "l": "....o.......o..."}, b, 8, .36)
    for b, m, i, t, v in ((0, M, "squeeze", 0, .14), (8, M, "squeeze", 0, .13), (16, M2, "squeeze", 0, .13), (24, M, "clarinet", 0, .15), (32, M2, "harmonica", 0, .13), (40, M, "steel", 0, .13), (48, M2, "squeeze", 0, .12), (48, M2, "clarinet", -12, .13), (56, M, "squeeze", 0, .13), (56, M, "flute", 12, .08)): s.sing(i, m, b, t, v=v, pan=.1)
    s.done(-17, 0, tail=1.1)

def lake():  # Lakeside: water, in three
    s = Song("lake", 96, 72, 0, 3); s.loose = .01; X = "G69 Em7 Cmaj9 D7sus G69 Bm7 Cmaj9 D7 "; Y = "Ebmaj9 Bb Cm7 D7 Gm7 Ebmaj9 Am7 D7sus "
    M = "74:2 78:1 | 79:3 | 76:1 78:1 79:1 | 81:3 | 83:2 81:1 | 78:3 | 76:1 74:1 71:1 | 74:3"; M2 = "79:2 77:1 | 74:3 | 75:1 74:1 72:1 | 74:3 | 70:1 74:1 79:1 | 79:2 77:1 | 76:1 72:1 69:1 | 74:3"
    for i, c in enumerate((X, X, X, Y, X, X, Y, X, X)):
        b = i * 8; s.roll("harp", c, b, [0, 1, 2, 3, 4, 3] if i % 2 == 0 else [0, 2, 4, 5, 3, 1], .5, .6, .12, mid=64); s.bass(c, b, [[(0, 1, 2.8)]], v=.32)
        if i in (2, 3, 5, 6, 7): s.comp("strings", c, b, [[(0, 2.9)]], v=.032)
    s.sing("flute", M, 8, v=.16, room=.5); s.sing("flute", M, 16, v=.15, room=.5); s.sing("strings", M2, 24, v=.11, room=.5); s.sing("piano", M, 32, 12, v=.12, echo=.3); s.sing("clarinet", M, 40, -12, v=.17, room=.5); s.sing("flute", M2, 48, v=.15, room=.5); s.sing("strings", M, 56, v=.10); s.sing("flute", M, 56, 12, v=.08); s.sing("vibes", "79:3 | 76:3 | 74:3 | 81:3 | 79:3 | 78:3 | 76:3 | 74:3", 64, v=.12, echo=.3)
    s.done(-17, .4, .4, 1, 2.6)

def waltz():  # inside, by the lake: a small clockwork waltz
    s = Song("waltz", 138, 96, 0, 3); X = "Em Am B7 Em C Am6 B7 Em "; Y = "G D7 G B7 C G Am6/B7 Em "
    M = "76:2 75:1 | 76:1 72:1 69:1 | 71:1 72:1 75:1 | 79:3 | 76:2 74:1 | 72:1 71:1 69:1 | 66:1 71:1 75:1 | 76:3"; M2 = "74:1 79:1 83:1 | 84:2 81:1 | 83:3 | 81:1 78:1 75:1 | 76:1 79:1 84:1 | 83:2 79:1 | 78:1 76:1 75:1 | 76:3"
    for i in range(12):
        c = X if i % 3 < 2 else Y; b = i * 8; s.bass(c, b, [[(0, 1, .9)], [(0, 5, .9)]], "pizz", .22, lo=36); s.comp("pizz" if i % 4 < 2 else "guitar", c, b, [[(1, .3), (2, .3)]], v=.065, mid=62, n=3)
        m = M if i % 3 < 2 else M2; who = ["clarinet", "box", "piano", "flute", "vibes", "strings", "box", "clarinet", "flute", "piano", "vibes", "clarinet"][i]
        if i: s.sing(who, m, b, {"box": 12}.get(who, 0), v={"strings": .11, "box": .15}.get(who, .16), pan=.15 * (-1) ** i)
        if i > 3: s.beat({"j": "x.....|......"}, b, 8, .12, .5); s.beat({"w": "..o.o."}, b, 8, .16, .5)
    s.done(-18, 0, tail=1.5)

BOSSA = {"x": "x..x..x...x..x..", "k": "x.....o.x.....o.", "h": "o.o.o.o.o.o.o.o."}
def hills():  # Root Hills: a bossa nova with an account of its own
    s = Song("hills", 126, 72); X = "Dm7 G13 Cmaj9 A7b9 "; Y = "F69 Fm6 Em7 A7b9 Dm9 Db7 C69 A7b9 "
    M = "r:1 77:1 76:.5 74:1 72:.5 | 76:3 r:1 | r:1 74:1 71:.5 67:1 71:.5 | 70:3 r:1"; M_ = "r:1 77:1 76:.5 74:1 72:.5 | 81:2 79:2 | 76:1.5 74:.5 71:2 | 73:3 r:1"; M2 = "81:1.5 79:.5 77:1 76:1 | 80:3 r:1 | 79:1.5 76:.5 74:1 71:1 | 73:3 r:1 | 77:1.5 76:.5 74:1 72:1 | 75:1 77:1 80:2 | 79:4 | r:4"
    BO = [[(0, 1, 1.4), (1.5, 5, .45), (2, 5, 1.4), (3.5, "a", .45)]]
    f_ = [("gtr", 0), ("A", 8), ("B", 16), ("A2", 24), ("solo", 32), ("B2", 40), ("A3", 48), ("piano", 56), ("out", 64)]
    for w, b in f_:
        c = Y if w in ("B", "B2", "piano") else X + X; s.comp("guitar", c, b, [[(0, .4), (1.5, .4), (3, .4)], [(.5, .4), (2, .4), (3.5, .4)]], v=.105, mid=62); s.bass(c, b, BO, v=.38)
        s.beat(BOSSA if w != "gtr" else {"x": "x..x..x...x..x.."}, b, 8, .26)
        if w in ("B", "B2", "A3"): s.comp("strings", c, b, [[(0, 3.8)]], v=.03)
    for w, b in ((M, 8), (M_, 12), (M, 24), (M_, 28), (M, 48), (M_, 52)): s.sing("flute" if b < 24 else ("vibes" if b < 48 else "flute"), w, b, v=.16)
    s.sing("sax", M2, 16, -12, v=.2); s.solo("guitar", X + X, 32, {0, 2, 4, 5, 7, 9, 11}, 67, 86, .24, -.1, 77); s.sing("flute", M2, 40, v=.15); s.sing("sax", M2, 40, -12, v=.12); s.solo("piano", Y, 56, {0, 2, 4, 5, 7, 9, 11}, 69, 88, .15, .1, 6); s.sing("vibes", M, 64, v=.14, echo=.2)
    s.done(-17, .3, .3, 1, 1.5)

def parlour():  # inside, on the hill: a string quartet that knows its place
    s = Song("parlour", 104, 64, 0, 3); s.loose = .005; X = "D A7 D G D Em A7 D "; Y = "Bm F#7 Bm Em A7 D E7 A7 "
    M = "78:1 81:1 78:1 | 76:1.5 74:.5 73:1 | 74:.5 76:.5 78:1 74:1 | 71:3 | 78:1 81:1 86:1 | 83:1.5 81:.5 79:1 | 78:.5 76:.5 74:1 73:1 | 74:3"; M2 = "74:1 73:1 71:1 | 73:1 70:1 66:1 | 71:1 74:1 78:1 | 79:3 | 76:1 73:1 69:1 | 74:1 78:1 81:1 | 80:1 78:1 76:1 | 81:2 79:1"
    for i, c in enumerate((X, X, Y, X, Y, X, X, X)):
        b = i * 8; s.bass(c, b, [[(0, 1, .8), (1, 3, .8), (2, 5, .8)]], "pizz", .2, lo=38); s.comp("strings", c, b, [[(0, 2.8)]], v=.028, mid=60); 
        if i % 2: s.roll("harp", c, b, [0, 1, 2, 3, 2, 1], .5, .4, .07)
        s.sing(["piano", "strings", "strings", "clarinet", "flute", "strings", "piano", "strings"][i], M2 if c == Y else M, b, v=[.18, .2, .2, .17, .16, .2, .18, .2][i], room=.4)
        if i in (5, 7): s.sing("flute", M, b, 0, v=.07, pan=.3)
    s.done(-18, 0, tail=1.9)

def works():  # Build Works: five beats to the bar, and everything is hit with something
    s = Song("works", 126, 60, 0, 5); s.loose = .003; X = "Em Em G A Em Em C B7 "; O_ = [[(0, 1, .4), (1, 1, .3), (1.5, 8, .3), (2.5, 7, .4), (3, 1, .4), (4, 5, .4), (4.5, 7, .3)]]
    H = {"K": "x.....o...x.........", "a": "......x...........x.|......x.............", "p": "..o.....x.....o...o.", "x": "..........x.......x."}
    M = "76:1.5 79:.5 78:1 76:2 | r:1 74:1 71:1 74:2 | 71:1.5 74:.5 79:1 78:2 | 76:1 73:1 69:3"; M2 = "83:2 81:1 79:2 | 78:1 76:1 74:3 | 76:2 79:1 84:2 | 83:2 81:1 78:2"
    for i in range(7):
        b = 4 + i * 8; s.bass(X, b, O_, "bass", .4, lo=28)
        if i != 3: s.beat(H, b, 8, .42)
        s.roll("marimba", X, b, [0, 1, 2, 0, 1, 2, 3, 1, 2, 0] if i % 2 else [0, None, 2, None, 1, 2, None, 3, None, 1], .5, .2, .10, mid=64)
        if i in (2, 4, 6): s.comp("brass", X, b, [[(0, .4), (3, .4)]], v=.06, mid=59, n=3)
    s.beat({"K": "x.....o...x.........", "a": "......x...........x."}, 0, 4, .42); s.beat({"p": "x...o...x...o...x.o."}, 28, 8, .3)
    s.sing("clarinet", M, 12, v=.16); s.sing("clarinet", M2, 16, v=.15); s.sing("brass", M, 20, -12, v=.16); s.sing("brass", M2, 24, -12, v=.16); s.sing("vibes", M, 28, v=.15, echo=.3); s.sing("vibes", M2, 32, v=.15, echo=.3); s.sing("lead", M, 36, v=.10); s.sing("lead", M2, 40, v=.10); s.solo("marimba", X, 44, {4, 7, 9, 11, 2}, 64, 86, .2, .2, 13); s.sing("brass", M, 52, -12, v=.15); s.sing("clarinet", M, 52, v=.12); s.sing("brass", M2, 56, -12, v=.15); s.sing("clarinet", M2, 56, v=.12)
    s.done(-16.5, .3, .3, .5, 1.3)

def canteen():  # the Works at lunch: a shuffle in G
    s = Song("canteen", 120, 60, .17); B = "G7 C7 G7 G7 C7 C7 G7 E7 Am7 D7 G7 D7 "; S_ = {7, 10, 0, 1, 2, 5, 11}
    W = [[(0, 1, .9), (1, 3, .9), (2, 5, .9), (3, 7, .9)], [(0, 8, .9), (1, 7, .9), (2, 5, .9), (3, "a", .9)]]; R = "r:.5 74:.5 77:.5 79:1 77:.5 74:1 | r:.5 72:.5 70:1 67:2 | r:.5 74:.5 77:.5 79:1 82:.5 79:1 | 77:.5 74:.5 70:1 67:2"
    for i in range(5):
        b = i * 12; s.bass(B, b, W, v=.42); s.comp("organ" if i in (1, 3) else "piano", B, b, [[(1, .3), (1.5, .3), (3, .3)], [(1, .3), (2.5, .3), (3, .5)]], v=.07 if i not in (1, 3) else .045, n=3); s.beat({"k": "x.......x.......", "x": "....x.......x...", "r": "x.....x.x.....x."}, b, 12, .34)
    s.sing("sax", R, 0, -12, v=.2); s.sing("sax", R, 4, -12, v=.2); s.sing("sax", "76:1 74:1 72:1 69:1 | 74:1 72:1 69:1 66:1 | 67:3 r:1 | r:4", 8, -12, v=.2); s.solo("sax", B, 12, S_, 55, 77, .19, .1, 51); s.solo("piano", B, 24, S_, 67, 89, .16, -.1, 52); s.solo("steel", B, 36, S_, 55, 77, .15, .2, 53); s.sing("sax", R, 48, -12, v=.2); s.sing("clarinet", R, 48, v=.10, pan=.3); s.sing("sax", R, 52, -12, v=.2); s.sing("sax", "76:1 74:1 72:1 69:1 | 74:1 72:1 69:1 66:1 | 67:3 r:1 | r:4", 56, -12, v=.2)
    s.done(-17, 0, tail=1.0)

def market():  # stations and stalls: quick feet, TEMP's tune
    s = Song("market", 128, 64, .05); X = "F Dm7 Gm7 C7 "; Y = "Bbmaj7 Bbm6 Am7 D7 Gm7 C7 F C7 "
    M2 = "82:1.5 81:.5 79:1 77:1 | 81:1 80:1 77:2 | 79:1.5 76:.5 72:1 76:1 | 78:3 r:1 | 77:1 79:.5 77:.5 74:1 70:1 | 72:1 76:1 79:2 | 77:3 r:1 | r:4"
    for b, c in ((0, X), (4, X), (8, X), (12, Y), (20, X), (24, X), (28, X), (32, Y), (40, X), (44, X), (48, Y), (56, X), (60, X)):
        n = len(c.split()); s.bass(c, b, [[(0, 1, .7), (1.5, 1, .4), (2, 5, .7), (3.5, 5, .4)]], v=.38); s.comp("guitar", c, b, [[(.5, .25), (1.5, .25), (2.5, .25), (3.5, .25)]], v=.09, n=3); s.beat({"k": "x.....o.x.......", "f": "....x.......x...", "w": "x..x..x...x..x..", "h": "..o...o...o...o."}, b, n, .28)
    s.sing("marimba", TEMP, 4, v=.24); s.sing("clarinet", TEMP, 8, v=.16); s.sing("clarinet", M2, 12, v=.15); s.sing("flute", TEMP, 20, v=.15); s.sing("marimba", TEMP, 24, v=.2); s.solo("clarinet", X, 28, {5, 7, 9, 0, 2, 10, 4}, 65, 84, .15, .1, 61); s.sing("squeeze", M2, 32, v=.12); s.solo("marimba", X + X, 40, {5, 7, 9, 0, 2, 4}, 65, 86, .2, -.2, 62); s.sing("flute", M2, 48, v=.14); s.sing("clarinet", M2, 48, -12, v=.12); s.sing("marimba", TEMP, 56, v=.2); s.sing("flute", TEMP, 56, 12, v=.07); s.sing("clarinet", TEMP, 60, v=.15)
    s.done(-17, 0, tail=1.0)

def club():  # 114 beats a minute, which is what they dance to on the boats
    s = Song("club", 114, 64); s.loose = .002; X = "Fm9 Bbm9 Eb9 Abmaj9 "; Y = "Dbmaj9 Eb9 Fm9 Fm9 "
    B8 = [[(0, 1, .3), (.5, 8, .3), (1, 1, .3), (1.5, 8, .3), (2, 1, .3), (2.5, 8, .3), (3, 5, .3), (3.5, 7, .3)]]; H = {"K": "x...x...x...x...", "c": "....x.......x...", "o": "..x...x...x...x."}
    M = "72:.5 75:.5 77:1 r:.5 80:.5 77:1 | 75:.5 73:.5 70:2 r:1 | 73:.5 75:.5 77:1 r:.5 79:.5 77:1 | 75:1 72:2 r:1"
    for i in range(16):
        c = Y if i in (6, 7, 12, 13) else X; b = i * 4
        if i: s.bass(c, b, B8, "bass", .38, lo=29)
        if i not in (0, 8): s.beat(H, b, 4, .4)
        else: s.beat({"K": "x...x...x...x..."}, b, 4, .36)
        s.comp("rhodes" if i % 4 < 2 else "stab", c, b, [[(.75, .25), (1.5, .4), (3.25, .25)], [(0, .25), (1.5, .4), (2.75, .5)]], v=.075, echo=.3)
        if i > 7: s.comp("strings", c, b, [[(0, 3.8)]], v=.03)
    for b, w, v in ((8, "lead", .10), (12, "lead", .10), (16, "sax", .17), (20, "sax", .17), (32, "vibes", .16), (36, "lead", .10), (56, "lead", .10), (60, "lead", .10)): s.sing(w, M, b, 0 if w != "sax" else -12, v=v, echo=.25)
    s.solo("rhodes", X + X, 40, {5, 7, 8, 10, 0, 1, 3}, 65, 87, .18, -.1, 71, echo=.2); s.sing("strings", "77:4 | 79:4 | 80:4 | 84:4 | 77:4 | 79:4 | 80:2 79:2 | 77:4", 24, v=.08); s.sing("lead", O3, 48, 5, v=.07, fit={4: -1, 9: -1, 11: -1})
    s.done(-16, .35, .35, .75, 1.1)

# ------------------------------------------------------------------ below ground

def heap():
    s = Song("heap", 76, 40, .1); X = "Gm Bbm Fm Abm "; Y = "Gm Eb Cm D "
    for i in range(10):
        c = X if i not in (3, 4, 6, 8) else Y; b = i * 4; s.bass(c, b, LONG, "sub", .42, lo=29); s.comp("pad", c, b, [[(0, 3.9)]], v=.08, mid=55)
        if i: s.roll("pluck", c, b, [0, 1, 3, 2, 4, 3] if i % 2 else [0, 2, None, 3, 1, None], .75, .3, .08, mid=60, echo=.6)
        if i > 1: s.beat({"l": "x.....o.....x...", "p": "......o.........|............o...", "x": "....x..........."}, b, 4, .34)
    s.sing("vibes", "74:3 r:1 | 73:2 70:2 | 72:3 r:1 | 71:2 68:2", 12, v=.12, echo=.6, room=.7); s.sing("clarinet", "67:2 70:2 | 75:3 74:1 | 72:2 75:2 | 74:4", 16, -12, v=.16, room=.6); s.sing("horn", TRACE, 24, -2, fit={}, v=.10, room=1.0, slow=1); s.sing("clarinet", "74:3 r:1 | 73:2 70:2 | 72:3 r:1 | 71:2 68:2", 28, -12, v=.15, room=.6); s.sing("vibes", "67:2 70:2 | 75:3 74:1 | 72:2 75:2 | 74:4", 32, v=.12, echo=.6, room=.7)
    s.done(-17, .5, .45, .75, 2.6)

def tension():
    s = Song("tension", 92, 48); s.loose = .002; X = "Am Am Bb E "; Y = "Dm Am Bdim E "
    for i in range(12):
        c = "Am F Dm E " if i == 6 else X if i % 4 < 2 else Y; b = i * 4; s.bass(c, b, [[(k * .5, 1 if k not in (3, 6) else 8, .28) for k in range(8)]], "bass", .32, lo=28); s.comp("strings", c, b, [[(0, 3.9)]] if i % 3 else [[(0, .3), (1.5, .3), (3, .3)]], v=.045, mid=57)
        if i: s.beat({"k": "x.......x..o....", "x": "......x.......x.", "p": "............o..."}, b, 4, .36)
        if i % 2: s.roll("pizz", c, b, [None, 0, None, 2, 1, None, 3, None], .5, .2, .13, mid=69, echo=.4)
    s.sing("vibes", "r:1.5 72:.75 71:1.75 | r:1.5 76:.75 75:1.75 | r:1.5 74:.75 70:1.75 | r:1.5 71:.75 68:1.75", 8, v=.14, echo=.5); s.sing("clarinet", "69:3 72:1 | 71:3 69:1 | 70:2 65:2 | 68:4", 16, -12, v=.17); s.sing("horn", TRACE, 24, v=.13, room=.9); s.sing("strings", "81:4 | 79:2 76:2 | 77:4 | 74:2 76:2", 32, v=.08); s.sing("vibes", "r:1.5 72:.75 71:1.75 | r:1.5 76:.75 75:1.75 | r:1.5 74:.75 70:1.75 | r:1.5 71:.75 68:1.75", 40, v=.14, echo=.5)
    s.done(-17, .45, .4, .75, 1.8)

# ------------------------------------------------------------------ fights. The tempo is what src/battle.gd counts on: 124, 132, 140

def engine(s, c, bar, bars, heavy=False, drums=True, chug=None, v=.4):
    n = len(c.split())
    for b in range(bar, bar + bars, n):
        s.bass(c, b, chug or [[(k * .5, 8 if k in (3, 6) else 1, .33) for k in range(8)]], "bass", v, lo=28)
        s.comp("stab", c, b, [[(0, .3), (1.5, .3), (3, .3)], [(0, .3), (1.5, .3), (2.5, .3), (3.5, .3)]], v=.075, mid=60, n=3)
    if heavy: s.beat({"K": "x..xx...x..xx...", "s": "....x.......x...|....x.......x.xx", "h": "x.x.x.x.x.x.x.x."}, bar, bars, .5)
    elif drums: s.beat({"K": "x...x...x...x...|x...x...x..xx...", "s": "....x.......x...", "h": "..x...x...x...x."}, bar, bars, .48)

def battle():  # the detective's tune with its sleeves rolled up
    s = Song("battle", 124, 48); s.loose = .002; X = "Am Am C G Am Am F E "; Y = "Dm Dm Am Am F G E E "
    F = "69:.75 72:.75 76:1.5 r:1 | 74:.75 72:.75 69:1.5 r:1 | 72:.75 76:.75 79:1.5 r:1 | 78:1 74:1 71:2 | 69:.75 72:.75 76:1.5 r:1 | 81:1.5 79:.5 76:2 | 77:1 76:1 72:1 69:1 | 68:2 71:2"
    for b, c in ((0, X), (8, X), (16, Y), (24, "Am F Dm E Am F Dm E "), (32, Y), (40, X)): engine(s, c, b, 8)
    s.sing("lead", F, 0, v=.12); s.sing("horn", F, 8, v=.17); s.roll("pluck", X, 8, [0, 3, 1, 4, 2, 5, 3, 1], .5, .2, .06, echo=.3)
    s.sing("brass", "77:1.5 76:.5 74:1 72:1 | 74:4 | 76:1.5 74:.5 72:1 71:1 | 72:4 | 77:1.5 76:.5 77:2 | 79:1.5 77:.5 79:2 | 80:4 | 83:2 80:2", 16, v=.14)
    s.sing("horn", TRACE, 24, v=.18); s.sing("horn", TRACE2, 28, v=.18); s.roll("piano", "Am F Dm E Am F Dm E ", 24, [0, 1, 2, 3, 2, 1, 2, 3], .5, .3, .07); s.solo("sax", Y, 32, AM, 60, 81, .18, .1, 81, 1); s.sing("lead", F, 40, v=.12); s.sing("brass", F, 40, -12, v=.12)
    s.done(-15.5, .25, .3, .75, .9)

def battle_2():  # down at the Works and the Docks: pipes and anvils
    s = Song("battle_2", 124, 48); s.loose = .002; X = "Em Em G A Em Em C D "; Y = "C D Em Em C D B7 B7 "
    M = "76:.5 76:.5 79:.5 78:.5 76:1 71:1 | 74:.5 76:.5 71:2 r:1 | 79:.5 79:.5 83:.5 81:.5 79:1 74:1 | 76:1 73:1 69:2 | 76:.5 76:.5 79:.5 78:.5 76:1 83:1 | 81:.5 79:.5 76:2 r:1 | 79:1 76:1 72:1 76:1 | 78:2 74:2"
    CH_ = [[(0, 1, .3), (.5, 1, .2), (1.5, 1, .3), (2, 8, .3), (3, 7, .3), (3.5, 5, .3)]]
    for b, c in ((0, X), (8, X), (16, Y), (24, X), (32, Y), (40, X)): engine(s, c, b, 8, False, True, CH_); s.beat({"a": "..........x.....|......x.........", "p": "..x...x.......x."}, b, 8, .34)
    s.sing("brass", M, 0, -12, v=.17); s.sing("clarinet", M, 8, v=.17); s.sing("brass", M, 8, -12, v=.1); s.sing("squeeze", "79:3 76:1 | 78:3 74:1 | 76:4 | r:4 | 79:3 76:1 | 81:3 78:1 | 83:4 | 87:4", 16, v=.14); s.roll("marimba", X, 24, [0, 2, 1, 3, 2, 4, 3, 1], .5, .2, .16); s.sing("steel", M, 24, v=.12); s.solo("clarinet", Y, 32, {4, 6, 7, 9, 11, 2}, 64, 84, .17, .1, 82, 1); s.sing("brass", M, 40, -12, v=.16); s.sing("lead", M, 40, v=.09)
    s.done(-15.5, .2, .3, .75, .9)

def battle_3():  # up in the Cloud, the hills and the wood: quick, cold, polite
    s = Song("battle_3", 124, 48); s.loose = .002; X = "Cm Ab Bb G Cm Ab Fm G "; Y = "Eb Bb Fm Cm Ab Eb Fm G "
    M = "79:1 75:.5 77:.5 79:1 84:1 | 83:.5 84:.5 80:2 r:1 | 77:1 74:.5 75:.5 77:1 82:1 | 79:3 r:1 | 87:1 86:.5 84:.5 82:1 80:1 | 84:.5 82:.5 80:2 r:1 | 80:1 79:1 77:1 75:1 | 74:2 79:2"
    for b, c in ((0, X), (8, X), (16, Y), (24, X), (32, Y), (40, X)): engine(s, c, b, 8); s.roll("pizz" if b % 16 else "harp", c, b, [0, 1, 2, 3, 4, 3, 2, 1], .5, .25, .12, mid=67)
    s.sing("strings", M, 0, v=.13); s.sing("flute", M, 8, v=.17); s.sing("strings", M, 8, -12, v=.09); s.sing("horn", "75:3 77:1 | 74:3 70:1 | 72:2 80:2 | 79:4 | 84:3 82:1 | 79:3 75:1 | 77:2 80:2 | 79:4", 16, v=.17); s.sing("vibes", M, 24, v=.2, echo=.2); s.solo("piano", Y, 32, {0, 2, 3, 5, 7, 8, 10}, 67, 89, .18, -.1, 83, 1); s.sing("strings", M, 40, v=.12); s.sing("flute", M, 40, 0, v=.1)
    s.done(-15.5, .2, .3, .75, 1.0)

def battle_boss():
    s = Song("battle_boss", 132, 56); s.loose = .002; X = "Em Em G Gb Em Em Bb A "; Y = "Am Em C B7 Am Em F B7 "
    M = "64:1 67:.5 70:1.5 r:1 | 69:.5 67:.5 64:2 r:1 | 67:1 71:.5 74:1.5 r:1 | 73:1 70:1 66:2 | 76:1 75:.5 76:1.5 r:1 | 79:1 78:.5 76:1.5 r:1 | 74:.5 73:.5 70:1 65:2 | 69:1 70:1 73:2"
    for b, c in ((0, X), (8, X), (16, Y), (24, X), (32, X), (40, Y), (48, X)): engine(s, c, b, 8, b != 24)
    s.beat({"l": "x..x..x.x..x..x."}, 24, 8, .4); s.bass("Em Em G Gb Em Em Bb A ", 0, LONG, "sub", .2, lo=28)
    s.sing("brass", M, 0, v=.16); s.sing("lead", M, 8, 12, v=.09); s.sing("brass", M, 8, v=.14); s.sing("strings", "76:2 72:2 | 71:4 | 79:2 76:2 | 75:4 | 81:2 76:2 | 79:4 | 77:2 81:2 | 83:4", 16, v=.13); s.sing("horn", "76:2 72:2 | 71:4 | 79:2 76:2 | 75:4 | 81:2 76:2 | 79:4 | 77:2 81:2 | 83:4", 16, -12, v=.14)
    s.sing("bell", O3, 24, 4, fit={4: -1, 9: -1}, v=.12, echo=.4); s.sing("bell", O3, 28, 4, fit={4: -1, 9: -1}, v=.12, echo=.4); s.solo("lead", X, 32, {4, 7, 9, 10, 11, 2}, 64, 88, .11, .1, 84, 1); s.sing("brass", "76:2 72:2 | 71:4 | 79:2 76:2 | 75:4 | 81:2 76:2 | 79:4 | 77:2 81:2 | 83:4", 40, v=.13); s.sing("brass", M, 48, v=.15); s.sing("strings", M, 48, 12, v=.09)
    s.done(-15, .25, .3, .75, .9)

def battle_boss_2():  # the big quiet ones: a slow tune over a fast floor
    s = Song("battle_boss_2", 132, 56); s.loose = .002; X = "Dm Bb Gm A Dm Bb Eb A "; Y = "F C Gm Dm Bb F Eb A "
    M = "74:3 77:1 | 76:.5 74:.5 70:3 | 74:2 79:2 | 73:4 | 81:3 79:1 | 77:1 74:1 70:2 | 75:2 79:2 | 81:4"; CH_ = [[(0, 1, .3), (.5, 1, .2), (.75, 1, .2), (1.5, 8, .3), (2, 1, .3), (2.5, 1, .2), (2.75, 1, .2), (3.5, 5, .3)]]
    for b, c in ((0, X), (8, X), (16, Y), (24, X), (32, X), (40, Y), (48, X)): engine(s, c, b, 8, b not in (0, 24), b != 0, CH_); s.roll("organ", c, b, [0, 1, 2, 1], .5, .4, .045, mid=66) if b % 16 else None
    s.beat({"l": "x...x.o.x...x.o.", "m": "......x.......x."}, 0, 8, .4); s.sing("choir", M, 8, -12, v=.2, room=.6); s.sing("horn", "77:2 81:2 | 79:3 76:1 | 74:2 79:2 | 77:4 | 82:2 77:2 | 81:3 77:1 | 79:2 75:2 | 76:4", 16, v=.17); s.sing("organ", M, 24, v=.13); s.sing("choir", M, 24, -12, v=.16); s.solo("strings", X, 32, {2, 4, 5, 7, 9, 10, 0}, 67, 88, .13, .1, 85, 1); s.sing("brass", "77:2 81:2 | 79:3 76:1 | 74:2 79:2 | 77:4 | 82:2 77:2 | 81:3 77:1 | 79:2 75:2 | 76:4", 40, v=.14); s.sing("choir", M, 48, -12, v=.18, room=.6); s.sing("strings", M, 48, v=.1)
    s.done(-15, .2, .3, .75, 1.4)

def battle_final():  # O3's tune in minor at a run. Towards the end, everybody's names
    s = Song("battle_final", 140, 72); s.loose = .002; X = "Cm Am7b5 Fm G Cm Am7b5 Ab G "; fit = {4: -1, 9: -1, 11: -1}; Z = "C F C G F C Dm7/G7 C "; Y = "Ab Bb Cm Cm Ab Bb G G "
    for b, c in ((0, X), (8, X), (16, Y), (24, X), (32, X), (40, Y), (48, Z), (56, Z), (64, X)):
        engine(s, c, b, 8, b not in (24,), True)
        if b in (0, 8, 24, 32, 64): s.roll("vibes", c, b, [0, 1, 2, 3, 2, 1, 2, 1], .5, .3, .07, mid=70)
    L = "72:1.5 75:.5 79:2 | 77:1 75:1 72:2 | 68:1.5 72:.5 75:2 | 74:1 71:1 67:2 | 84:1.5 82:.5 79:2 | 80:1 79:1 75:2 | 77:1 75:1 74:1 72:1 | 71:4"
    s.sing("lead", L, 0, v=.11); s.sing("brass", L, 8, -12, v=.15); s.sing("lead", L, 8, v=.09); s.sing("strings", "80:2 84:2 | 82:3 77:1 | 79:4 | 75:4 | 80:2 84:2 | 86:3 82:1 | 83:4 | 86:4", 16, v=.13); s.sing("bell", L, 24, v=.13, echo=.4); s.solo("sax", X, 32, {0, 2, 3, 5, 7, 8, 10}, 60, 82, .17, .1, 86, 1); s.sing("horn", "80:2 84:2 | 82:3 77:1 | 79:4 | 75:4 | 80:2 84:2 | 86:3 82:1 | 83:4 | 86:4", 40, -12, v=.17)
    s.sing("choir", NAMES, 48, -12, v=.2); s.sing("horn", NAMES, 48, v=.15); s.sing("strings", NAMES, 56, v=.13); s.sing("brass", NAMES, 56, -12, v=.14); s.sing("box", NAMES, 56, 12, v=.1); s.sing("brass", L, 64, -12, v=.14); s.sing("lead", L, 64, v=.1)
    s.done(-15, .2, .3, .75, 1.0)

SONGS = [title, alley, noir, stroll, office, bar, morning, names, tmp, chapel, steward, cloud, kernel, ports, shanty, lake, waltz, hills, parlour, works, canteen, market, club, heap, tension, battle, battle_2, battle_3, battle_boss, battle_boss_2, battle_final]
if __name__ == "__main__":
    import multiprocessing as mp
    os.makedirs(OUT, exist_ok=True); want = sys.argv[2:]; todo = [x for x in SONGS if not want or x.__name__ in want]
    with mp.Pool(4, maxtasksperchild=1) as pool:
        l = [(x.__name__, pool.apply_async(x)) for x in todo]
        for n, r in l:
            try: r.get()
            except Exception as e: print("FAILED", n, repr(e))
