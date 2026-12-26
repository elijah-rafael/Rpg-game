#!/usr/bin/env python3
"""Synthesises every sound and tune in the game with numpy. Usage: make_audio.py OUT_DIR"""
import sys, os, subprocess, wave, functools
from concurrent.futures import ThreadPoolExecutor
import numpy as np

SR = 32000
OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)

def f(m): return 440.0 * 2 ** ((m - 69) / 12)
def T(d): return np.arange(int(d * SR)) / SR

def harm(freq, d, cut, power=1.0, odd=False, vib=0.0, detune=0.0):
    """Band-limited saw/square whose harmonics roll off above `cut`."""
    t = T(d)
    ph = 2 * np.pi * freq * (1 + detune) * t
    if vib:
        ph = ph + vib * np.sin(2 * np.pi * 5.1 * t) * np.minimum(1, t / .35)
    y = np.zeros_like(t)
    for h in range(1, 28, 2 if odd else 1):
        if h * freq > min(SR * .45, cut * 5): break
        y += np.sin(ph * h) / h ** power * np.exp(-h * freq / cut)
    return y

def env(n, a, d, s, r_at=None, r=.05):
    t = np.arange(n) / SR
    e = np.minimum(1, t / max(a, 1e-4)) * (s + (1 - s) * np.exp(-np.maximum(0, t - a) / d))
    end = n / SR if r_at is None else r_at
    return e * np.clip((end - t) / r + 0.0, 0, 1) if r_at is None else e * np.where(t < end, 1, np.exp(-(t - end) / r))

@functools.lru_cache(maxsize=4000)
def note(inst, m, d):
    fr = f(m)
    if inst == "bass":
        y = harm(fr, d + .15, 420, .9); return y * env(len(y), .006, .28, .45, d, .05) * .9
    if inst == "upright":
        y = harm(fr, d + .3, 330, 1.1) + .15 * harm(fr * 2, d + .3, 500); return y * env(len(y), .012, .35, .25, d, .09)
    if inst == "sub":
        y = np.sin(2 * np.pi * fr * T(d + .2)); y = np.tanh(y * 1.5); return y * env(len(y), .01, .5, .7, d, .06) * .8
    if inst == "rhodes":
        t = T(d + .9); mod = np.sin(2 * np.pi * fr * t) * 1.5 * np.exp(-t * 3.2) + .35 * np.sin(2 * np.pi * fr * 7 * t) * np.exp(-t * 14)
        y = np.sin(2 * np.pi * fr * t + mod); return y * env(len(y), .004, .9, .12, d, .28) * (1 + .12 * np.sin(2 * np.pi * 4.6 * t))
    if inst == "pad":
        y = sum(harm(fr, d + 1.4, 700, 1.05, detune=x) for x in (-.004, 0, .0045)) / 3
        return y * env(len(y), .7, 3, .8, d, .5)
    if inst == "organ":
        t = T(d + .5); y = sum(a * np.sin(2 * np.pi * fr * h * t + h) for h, a in ((1, 1), (2, .5), (3, .25), (4, .22), (6, .08))) / 2
        return y * env(len(y), .09, 3, .85, d, .18)
    if inst == "horn":
        y = harm(fr, d + .3, 1150, .8, vib=.35); return y * env(len(y), .06, .8, .75, d, .11)
    if inst == "lead":
        y = harm(fr, d + .2, 1900, .9, odd=True, vib=.2) + .4 * harm(fr, d + .2, 1500, detune=.006); return y * env(len(y), .008, .4, .55, d, .07) * .7
    if inst == "pluck":
        y = harm(fr, d + .35, 1500, .9, odd=True); return y * env(len(y), .003, .13, .06, d, .12)
    if inst == "bell":
        t = T(d + 1.4); y = np.sin(2 * np.pi * fr * t) + .5 * np.sin(2 * np.pi * fr * 2.76 * t) * np.exp(-t * 4) + .25 * np.sin(2 * np.pi * fr * 5.4 * t) * np.exp(-t * 9)
        return y * np.exp(-t * 2.6) * .8
    if inst == "stab":
        y = sum(harm(fr, d + .2, 2100, .85, detune=x) for x in (-.007, .007)) / 2; return y * env(len(y), .004, .16, .2, d, .06)
    raise KeyError(inst)

def lp(x, k):  # smooth by moving average, cheap low-pass
    return np.convolve(x, np.ones(k) / k, "same")

@functools.lru_cache(maxsize=50)
def drum(n):
    g = np.random.default_rng(3)
    if n == "k":
        t = T(.32); return np.sin(2 * np.pi * (46 * t + 9 * (1 - np.exp(-t * 28)))) * np.exp(-t * 11) * 1.25
    if n == "s":
        t = T(.22); w = g.normal(size=len(t)); return (w - lp(w, 5)) * np.exp(-t * 21) * .55 + np.sin(2 * np.pi * 190 * t) * np.exp(-t * 26) * .5
    if n == "h":
        t = T(.06); w = g.normal(size=len(t)); return (w - lp(w, 3)) * np.exp(-t * 80) * .32
    if n == "o":
        t = T(.22); w = g.normal(size=len(t)); return (w - lp(w, 3)) * np.exp(-t * 17) * .26
    if n == "b":  # brush
        t = T(.26); w = g.normal(size=len(t)); return (lp(w, 2) - lp(w, 9)) * np.sin(np.pi * np.minimum(1, t / .26)) ** .7 * .24
    if n == "r":  # ride
        t = T(.5); w = g.normal(size=len(t)); return ((w - lp(w, 2)) * .10 + .06 * np.sin(2 * np.pi * 5230 * t) + .05 * np.sin(2 * np.pi * 7411 * t)) * np.exp(-t * 9)
    if n == "x":  # rim
        t = T(.05); return np.sin(2 * np.pi * 1700 * t) * np.exp(-t * 90) * .5
    if n == "t":
        t = T(.3); return np.sin(2 * np.pi * (82 * t + 6 * (1 - np.exp(-t * 20)))) * np.exp(-t * 9)

class Song:
    def __init__(s, bpm, bars, sw=0.0):
        s.b = 60 / bpm; s.bars = bars; s.n = int(round(bars * 4 * s.b * SR)); s.y = np.zeros((s.n, 2)); s.sw = sw
    def tm(s, beat):
        fr = beat % 1
        if s.sw and abs(fr - .5) < .01: beat += s.sw
        return beat * s.b
    def put(s, y, beat, v, pan=0.0):
        i = int(s.tm(beat) * SR) % s.n; l = np.sqrt(.5 * (1 - pan)); r = np.sqrt(.5 * (1 + pan)); k = 0
        while k < len(y):
            m = min(len(y) - k, s.n - i); s.y[i:i + m, 0] += y[k:k + m] * v * l; s.y[i:i + m, 1] += y[k:k + m] * v * r; k += m; i = 0
    def n_(s, inst, m, beat, d, v=.3, pan=0.0): s.put(note(inst, m, round(d * s.b, 4)), beat, v, pan)
    def ch(s, inst, ms, beat, d, v=.12, pan=0.0):
        for i, m in enumerate(ms): s.n_(inst, m, beat, d, v, pan + (i - len(ms) / 2) * .12)
    def dr(s, pat, bar, v=.5, step=.25):
        """pat: {'k': 'x...x...'} per bar"""
        for k, p in pat.items():
            for i, c in enumerate(p):
                if c != ".": s.put(drum(k), bar * 4 + i * step, v * (1 if c == "x" else .55), {"h": .25, "o": .25, "r": -.3, "b": -.1}.get(k, 0))
    def echo(s, beats=.75, fb=.32, wet=.22):
        d = int(beats * s.b * SR); w = np.zeros_like(s.y); x = s.y
        for i in range(1, 4): w += np.roll(x, d * i, 0)[:, ::(-1 if i % 2 else 1)] * fb ** (i - 1)
        s.y = s.y + w * wet
    def room(s, wet=.16):
        n = int(1.5 * SR); t = np.arange(n) / SR; g = np.random.default_rng(5)
        L = s.n
        for c in (0, 1):
            ir = np.zeros(L); w = lp(g.normal(size=n), 4) * np.exp(-t * 4.2); m = min(n, L); ir[:m] = w[:m]
            ir /= np.sqrt((ir ** 2).sum()); s.y[:, c] += np.fft.irfft(np.fft.rfft(s.y[:, c]) * np.fft.rfft(ir), L) * wet
    def rain(s, v=.02):
        g = np.random.default_rng(11); w = g.normal(size=(s.n, 2)); w = np.stack([lp(w[:, c], 3) - lp(w[:, c], 30) for c in (0, 1)], 1); s.y += w * v
    def out(s, name, peak=.82):
        y = np.tanh(s.y / np.abs(s.y).max() * 1.25); y = y / np.abs(y).max() * peak; save(name, y, 4)

def save(name, y, q=4):
    if y.ndim == 1: y = y[:, None]
    p = f"{OUT}/{name}.wav"
    with wave.open(p, "wb") as w:
        w.setnchannels(y.shape[1]); w.setsampwidth(2); w.setframerate(SR); w.writeframes((np.clip(y, -1, 1) * 32000).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", p, "-c:a", "libvorbis", "-q:a", str(q), f"{OUT}/{name}.ogg"], check=True); os.remove(p)

# ---------------------------------------------------------------- tunes
Am9, Fm7, Dm9, E7 = [57, 60, 64, 67, 71], [53, 57, 60, 64, 67], [50, 57, 60, 64, 65], [52, 56, 62, 67]
def walk(s, roots, inst="upright", v=.42, start=0):
    for i, r in enumerate(roots):
        nx = roots[(i + 1) % len(roots)]
        for b, m in enumerate((r, r + 7, r + 10, nx + (1 if nx < r else -1))): s.n_(inst, m, (start + i) * 4 + b, .9, v)

def noir():  # slow walking-pace noir, a horn that takes its time
    s = Song(72, 16, .12); pr = [Am9, Fm7, Dm9, E7] * 4; rt = [33, 29, 38, 28] * 4
    for i in range(16):
        s.ch("rhodes", pr[i][1:], i * 4 + (0 if i % 2 else .5), 2.6, .12); s.n_("upright", rt[i] + (12 if rt[i] < 30 else 0), i * 4, 1.8, .5); s.n_("upright", rt[i] + 7 + (12 if rt[i] < 30 else 0), i * 4 + 2.5, 1, .34)
        s.dr({"b": "x.o.x.o.x.o.x.o.", "x": "....x.......x..." if i % 4 == 3 else "............x..."}, i, .5)
        if i >= 4: s.ch("pad", pr[i][:3], i * 4, 4, .05)
    for b, m, d in [(16, 76, 1.5), (17.5, 74, .5), (18, 72, 2.4), (22, 71, .5), (22.5, 72, .5), (23, 69, 2.5), (27, 65, .5), (27.5, 69, .5), (28, 68, 3), (40, 81, 1.5), (41.5, 79, .5), (42, 76, 1.5), (44, 77, 1), (45, 76, 1), (46, 72, 2.5), (50, 74, .5), (50.5, 76, .5), (51, 74, 1), (52, 71, 1), (53, 68, 2.6)]: s.n_("horn", m, b, d, .17, .15)
    s.echo(.75, .3, .16); s.room(.22); s.rain(.012); s.out("noir")

def bar():  # small smoky trio
    s = Song(104, 16, .15); pr = [Dm9, [55, 59, 65, 69], [60, 64, 67, 71], [57, 61, 64, 67]] * 4; walk(s, [38, 43, 36, 33 + 12] * 4)
    for i in range(16):
        s.dr({"r": "x...x.x.x...x.x.", "b": "....x.......x...", "k": "o.......o......."}, i, .42)
        for b in ([1.5, 3] if i % 2 else [0, 2.5]): s.ch("rhodes", pr[i], i * 4 + b, .5, .11)
    g = np.random.default_rng(21); sc = [62, 65, 67, 69, 72, 74, 76, 77, 79]; k = 4
    for i in range(2, 16):
        b = i * 4 + g.choice([0, .5, 1])
        while b < i * 4 + 3.4:
            d = g.choice([.5, .5, 1, 1.5]); k = int(np.clip(k + g.integers(-2, 3), 0, 8))
            if g.random() < .72: s.n_("rhodes" if i % 8 < 4 else "horn", sc[k], b, d * .9, .15, -.2)
            b += d
    s.room(.14); s.out("bar", .7)

def plaza():
    s = Song(92, 16, .08); pr = [[57, 60, 64, 71], [55, 59, 62, 69], [53, 57, 60, 67], [55, 59, 64, 67]] * 4; rt = [45, 43, 41, 40] * 4
    for i in range(16):
        for k in range(8): s.n_("pluck", pr[i][[0, 2, 1, 3, 2, 1, 3, 2][k]] + 12, i * 4 + k * .5, .4, .13, .4 * (-1) ** k)
        s.n_("bass", rt[i] - 12, i * 4, 1.4, .4); s.n_("bass", rt[i] - 12, i * 4 + 2.5, .9, .3); s.ch("pad", pr[i], i * 4, 4, .06)
        s.dr({"k": "x.........x.....", "x": "....x.......x...", "h": "o.x.o.x.o.x.o.x."}, i, .4)
    for b, m, d in [(16, 76, 2), (18, 74, 1), (19, 71, 1), (20, 74, 3), (24, 72, 2), (26, 71, 1), (27, 69, 1), (28, 71, 3), (48, 79, 2), (50, 78, 1), (51, 76, 1), (52, 74, 3), (56, 72, 1.5), (57.5, 74, .5), (58, 76, 2), (60, 71, 3)]: s.n_("bell", m, b, d, .13)
    s.echo(.75, .35, .25); s.room(.16); s.out("plaza", .7)

def ports():
    s = Song(80, 16, .1); pr = [[50, 57, 60, 65], [48, 55, 60, 64], [46, 53, 58, 62], [45, 52, 57, 61]] * 4; rt = [38, 36, 34, 33] * 4
    for i in range(16):
        s.ch("organ", pr[i], i * 4, 3.8, .045); s.n_("upright", rt[i], i * 4, 1.5, .5); s.n_("upright", rt[i] + 7, i * 4 + 1.5, .8, .3); s.n_("upright", rt[i] + 12, i * 4 + 3, .8, .3)
        s.dr({"k": "x.....o.x.......", "x": "......x...x...x.", "b": "x...x...x...x..."}, i, .42)
    for b, m, d in [(8, 69, 3), (11, 67, 1), (12, 64, 3.5), (24, 74, 2), (26, 72, 1), (27, 70, 1), (28, 69, 3.5), (40, 77, 1.5), (41.5, 76, .5), (42, 74, 2), (44, 72, 3), (56, 65, 1), (57, 69, 1), (58, 70, 2), (60, 69, 3.6)]: s.n_("horn", m, b, d, .15, -.2)
    s.echo(1.5, .35, .2); s.room(.26); s.rain(.01); s.out("ports", .72)

def tension():
    s = Song(88, 16); rt = [33, 33, 34, 32] * 4
    for i in range(16):
        for k in range(8): s.n_("bass", rt[i] + (12 if k == 6 else 0), i * 4 + k * .5, .3, .26 if k else .4)
        s.ch("pad", [rt[i] + 24, rt[i] + 31, rt[i] + 36], i * 4, 4, .07); s.dr({"k": "x.......x..o....", "x": "......x.......x.", "h": "..o...o...o...o."}, i, .38)
        if i % 2: s.n_("bell", rt[i] + 48 + [3, 7, 10, 6][i // 2 % 4], i * 4 + 1.5, 1, .14, .5); s.n_("bell", rt[i] + 48 + [2, 8, 7, 1][i // 2 % 4], i * 4 + 2.25, 1, .10, -.5)
    s.echo(.75, .45, .35); s.room(.24); s.out("tension", .7)

def heap():
    s = Song(76, 16, .1); rt = [31, 34, 29, 32] * 4
    for i in range(16):
        s.n_("sub", rt[i], i * 4, 3, .5); s.ch("pad", [rt[i] + 24, rt[i] + 27, rt[i] + 34], i * 4, 4, .08)
        for k, m in enumerate((36, 39, 46, 43, 48, 46)): s.n_("pluck", rt[i] + m, i * 4 + k * .75, .3, .09, .5 * (-1) ** k)
        s.dr({"t": "x.....o.....x...", "b": "....x.......x...", "h": "o..o..o..o..o..o"}, i, .36)
    s.echo(.75, .5, .4); s.room(.3); s.out("heap", .7)

def chapel():
    s = Song(60, 12); pr = [[57, 60, 64], [55, 60, 64], [53, 57, 60], [52, 55, 59], [50, 53, 57], [52, 56, 59]] * 2
    for i in range(12):
        s.ch("organ", pr[i], i * 4, 3.9, .09); s.n_("organ", pr[i][0] - 12, i * 4, 3.9, .12)
        for k in range(4): s.n_("bell", pr[i][k % 3] + 24, i * 4 + k + .5, .8, .06, .3 * (-1) ** k)
    s.room(.45); s.out("chapel", .6)

def steward():  # relentlessly pleasant
    s = Song(108, 16); pr = [[60, 64, 67, 71], [57, 60, 64, 67], [53, 57, 60, 64], [55, 59, 62, 65]] * 4; rt = [36, 33, 41, 43] * 4
    for i in range(16):
        for k in range(8): s.n_("bell", pr[i][[0, 1, 2, 3, 2, 1, 2, 1][k]] + 12, i * 4 + k * .5, .3, .10, .3 * (-1) ** k)
        s.n_("bass", rt[i], i * 4, .8, .32); s.n_("bass", rt[i] + 7, i * 4 + 2, .8, .26); s.ch("organ", pr[i], i * 4 + 1, .4, .05); s.ch("organ", pr[i], i * 4 + 3, .4, .05)
        s.dr({"h": "x.o.x.o.x.o.x.o.", "x": "....x.......x..."}, i, .3)
        if i % 8 == 7: s.n_("sub", 37, i * 4 + 2, 2, .35)   # the one wrong note
    s.room(.12); s.out("steward", .62)

def fight(name, bpm, rt, minor, heavy):
    s = Song(bpm, 16)
    for i in range(16):
        r = rt[i % len(rt)]
        for k in range(8): s.n_("bass", r + (12 if k in (3, 6) else 0), i * 4 + k * .5, .36, .42)
        if heavy: s.n_("sub", r - 12 if r > 34 else r, i * 4, 1.8, .3)
        q = [r + 24 + m for m in minor]
        for b in (0, 1.5, 3) if i % 2 == 0 else (0, 1.5, 2.5, 3.5): s.ch("stab", q[:3], i * 4 + b, .3, .10)
        s.dr({"k": "x...x...x...x..." if heavy or i % 4 < 3 else "x...x...x..x..x.", "s": "....x.......x..." if i % 4 < 3 else "....x.......x.xx", "h": "x.o.x.o.x.o.x.o." if not heavy else "xoxoxoxoxoxoxoxo"}, i, .62)
        if i >= 8:
            for k in range(8): s.n_("pluck", q[(k * 3) % len(q)] + 12, i * 4 + k * .5, .25, .09, .5 * (-1) ** k)
    return s

def battle():
    s = fight("battle", 124, [33, 33, 36, 31, 33, 33, 29, 28], [0, 3, 7, 10], False)
    for b, m, d in [(0, 69, .75), (.75, 72, .75), (1.5, 76, 1.5), (4, 74, .75), (4.75, 72, .75), (5.5, 69, 1.5), (8, 72, .75), (8.75, 76, .75), (9.5, 79, 1.5), (12, 78, 1), (13, 74, 1), (14, 71, 2), (16, 69, .75), (16.75, 72, .75), (17.5, 76, 1.5), (20, 81, 1.5), (21.5, 79, .5), (22, 76, 2), (24, 77, 1), (25, 76, 1), (26, 72, 1), (27, 69, 1), (28, 68, 2), (30, 71, 2)]:
        s.n_("lead", m, b, d * .9, .15); s.n_("horn", m, b + 32, d * .9, .15)
    s.echo(.75, .3, .15); s.room(.08); s.out("battle", .8)

def boss():
    s = fight("boss", 132, [28, 28, 31, 30, 28, 28, 34, 33], [0, 3, 6, 10], True)
    for b, m, d in [(0, 64, 1), (1, 67, .5), (1.5, 70, 1.5), (4, 69, .5), (4.5, 67, .5), (5, 64, 2), (8, 67, 1), (9, 71, .5), (9.5, 74, 1.5), (12, 73, 1), (13, 70, 1), (14, 66, 2), (16, 76, 1), (17, 75, .5), (17.5, 76, 1.5), (20, 79, 1), (21, 78, .5), (21.5, 76, 1.5), (24, 74, .5), (24.5, 73, .5), (25, 70, 1), (26, 67, 2), (28, 69, 1), (29, 70, 1), (30, 73, 2)]:
        s.n_("lead", m, b, d * .9, .15); s.n_("lead", m + 12, b + 32, d * .9, .11); s.n_("horn", m, b + 32, d * .9, .12)
    s.echo(.75, .3, .14); s.room(.09); s.out("battle_boss", .82)

def final():  # Steward's muzak, in a minor key, at a run
    s = fight("final", 140, [36, 33, 29, 31, 36, 32, 29, 31], [0, 3, 7, 10], True)
    pr = [[60, 63, 67, 70], [57, 60, 63, 67], [53, 56, 60, 63], [55, 59, 62, 65]] * 4
    for i in range(16):
        for k in range(8): s.n_("bell", pr[i][[0, 1, 2, 3, 2, 1, 2, 1][k]] + 12, i * 4 + k * .5, .3, .11, .4 * (-1) ** k)
    for b, m, d in [(0, 72, 1.5), (1.5, 75, .5), (2, 79, 2), (4, 77, 1), (5, 75, 1), (6, 72, 2), (8, 68, 1.5), (9.5, 72, .5), (10, 75, 2), (12, 74, 1), (13, 71, 1), (14, 67, 2), (16, 84, 1.5), (17.5, 82, .5), (18, 79, 2), (20, 80, 1), (21, 79, 1), (22, 75, 2), (24, 77, 1), (25, 75, 1), (26, 74, 1), (27, 72, 1), (28, 71, 4)]:
        s.n_("lead", m, b, d * .9, .14); s.n_("horn", m - 12, b + 32, d * .9, .16); s.n_("lead", m, b + 32, d * .9, .10)
    s.echo(.75, .3, .15); s.room(.1); s.out("battle_final", .82)

def title():
    s = Song(66, 12); pr = [[57, 60, 64, 71], [53, 60, 64, 67], [50, 57, 60, 65], [52, 56, 59, 62], [57, 60, 64, 67], [48, 55, 64, 67]] * 2; rt = [33, 29, 38, 28, 33, 36] * 2
    for i in range(12):
        s.ch("pad", pr[i], i * 4, 4, .08); s.n_("sub", rt[i] + (12 if rt[i] < 30 else 0), i * 4, 3.4, .32)
        for k in range(6): s.n_("rhodes", pr[i][[0, 2, 3, 1, 3, 2][k]] + 12, i * 4 + k * .5 + .5, .8, .08, .3 * (-1) ** k)
    for b, m, d in [(8, 76, 2), (10, 72, 1), (11, 71, 1), (12, 68, 3), (24, 81, 2), (26, 79, 1), (27, 76, 1), (28, 77, 2), (30, 72, 2), (32, 74, 2), (34, 72, 1), (35, 69, 1), (36, 71, 3.5)]: s.n_("horn", m, b, d, .13)
    s.echo(1.5, .4, .3); s.room(.35); s.rain(.012); s.out("title", .75)

# ---------------------------------------------------------------- effects
def sfx():
    def sweep(a, b, d, k=8, sh=None):
        t = T(d); fr = b + (a - b) * np.exp(-t * k); y = np.sin(2 * np.pi * np.cumsum(fr) / SR); return y if sh is None else np.tanh(y * sh)
    def fade(y, k): t = np.arange(len(y)) / SR; e = np.exp(-t * k); e[-200:] *= np.linspace(1, 0, 200); return y * e * np.minimum(1, t / .002)
    def seq(ms, st, inst="bell", d=.3, v=.5):
        n = int((len(ms) * st + 1.3) * SR); y = np.zeros(n)
        for i, m in enumerate(ms):
            q = note(inst, m, d); k = int(i * st * SR); q = q[:n - k]; y[k:k + len(q)] += q * v
        return y
    noise = lambda d, k: lp(rng.normal(size=int(d * SR)), k)
    t = T(.9); S = {}
    S["ping"] = fade(np.sin(2 * np.pi * 1180 * t) + .4 * np.sin(2 * np.pi * 1770 * t), 5) * .5
    S["reveal"] = seq([84, 88, 91], .06) * .6
    S["stun"] = fade(sweep(900, 220, .3, 9, 2), 10) * .4
    S["step"] = fade(noise(.07, 6), 60) * .8
    S["tick"] = fade(np.sin(2 * np.pi * 1500 * T(.05)), 90) * .5
    S["open"] = fade(sweep(500, 900, .12, 20), 22) * .4
    S["blip"] = fade(harm(330, .05, 1200, odd=True), 50) * .5
    S["coin"] = seq([88, 95], .07) * .6
    S["clue"] = seq([69, 76, 81], .09, "rhodes") * .7
    S["quest"] = seq([69, 72, 76, 81], .1, "rhodes", .5) * .7
    S["join"] = seq([64, 69, 71, 76, 81], .09, "bell", .5) * .6
    S["alert"] = seq([82, 81, 82], .09, "stab", .08) * .8
    S["switch"] = fade(np.sign(np.sin(2 * np.pi * 180 * T(.09))) * .4 + noise(.09, 3) * .5, 30)
    S["gate"] = fade(noise(.9, 14) * 2.2, 4) + fade(sweep(140, 50, .9, 4, 2), 4) * .5
    S["stop"] = fade(sweep(420, 28, 1.1, 5, 3), 2.2) * .7
    S["flee"] = fade(sweep(400, 1200, .3, 9), 7) * .4
    S["purr"] = noise(1.1, 24) * (.5 + .5 * np.sin(2 * np.pi * 24 * T(1.1))) * np.sin(np.pi * T(1.1) / 1.1) * 2.6
    S["pop"] = fade(sweep(200, 900, .14, 14), 16) * .6
    S["soft"] = seq([57, 64, 69, 72], .16, "rhodes", 1.2) * .7
    S["bell"] = seq([52, 52, 52], .8, "bell", 1.5) * .9
    S["page"] = seq([88, 88, 93, 88, 88, 93], .13, "pluck", .1) * .9
    S["kill"] = fade(sweep(900, 30, .8, 11, 4), 4) * .7 + fade(noise(.8, 5), 9) * .6
    S["dice"] = np.concatenate([fade(noise(.05, 2), 70) for _ in range(7)] ) * .8
    S["hit"] = fade(sweep(320, 70, .22, 22, 3), 15) * .7 + fade(noise(.22, 3), 34) * .5
    S["smash"] = fade(sweep(260, 38, .5, 14, 4), 7) * .8 + fade(noise(.5, 4), 14) * .7
    S["perfect"] = fade(np.sin(2 * np.pi * 1318 * T(.35)) + .6 * np.sin(2 * np.pi * 1976 * T(.35)), 11) * .5
    S["good"] = fade(np.sin(2 * np.pi * 988 * T(.2)), 16) * .5
    S["block"] = fade(harm(220, .16, 2400, .6), 24) * .5 + fade(noise(.16, 2), 45) * .3
    S["hurt"] = fade(sweep(240, 60, .3, 9, 6), 9) * .6 + fade(noise(.3, 7), 14) * .8
    S["die"] = fade(sweep(700, 50, .6, 6, 3), 5) * .5 + fade(noise(.6, 4), 8) * .4
    S["tell"] = fade(harm(523, .18, 1800, odd=True), 14) * .4
    S["ticker"] = fade(np.sin(2 * np.pi * 760 * T(.07)) + .5 * np.sin(2 * np.pi * 2280 * T(.07)), 48) * .7
    S["whiff"] = fade(noise(.24, 5) * np.sin(np.pi * T(.24) / .24), 3) * 1.1
    S["turn"] = fade(np.sin(2 * np.pi * 660 * T(.12)), 24) * .4
    S["heal"] = seq([76, 79, 83, 88], .06) * .5
    S["win"] = seq([69, 72, 76, 81, 79, 81], .13, "stab", .22) * .8 + 0
    S["levelup"] = seq([64, 68, 71, 76, 80, 83], .08, "bell", .5) * .6
    S["sweep"] = noise(1.6, 9) * np.sin(np.pi * T(1.6) / 1.6) ** 2 * 1.6
    S["key"] = fade(noise(.04, 2), 90) * .8
    for k, y in S.items():
        y = np.asarray(y, float); save("s_" + k, y / max(1.0, np.abs(y).max()) * .9, 3)

jobs = [noir, bar, plaza, ports, tension, heap, chapel, steward, battle, boss, final, title, sfx]
if __name__ == "__main__":
    import multiprocessing as mp
    ps = [mp.Process(target=j) for j in jobs]
    for i in range(0, len(ps), 4):
        [p.start() for p in ps[i:i + 4]]; [p.join() for p in ps[i:i + 4]]
    bad = [j.__name__ for j, p in zip(jobs, ps) if p.exitcode]
    print("failed:", bad or "none")
