#!/usr/bin/env python3
"""Synthesises every sound effect in the game with numpy. The music is in make_music.py. Usage: make_audio.py OUT_DIR [names]"""
import sys, os, subprocess, wave, functools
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

def save(name, y, q=4):
    if y.ndim == 1: y = y[:, None]
    p = f"{OUT}/{name}.wav"
    with wave.open(p, "wb") as w:
        w.setnchannels(y.shape[1]); w.setsampwidth(2); w.setframerate(SR); w.writeframes((np.clip(y, -1, 1) * 32000).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", p, "-c:a", "libvorbis", "-q:a", str(q), f"{OUT}/{name}.ogg"], check=True); os.remove(p)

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
    noise(.07, 6)      # (the old step; drawn still, so that every other sound stays as it is)
    ts = T(.09); S["step"] = np.sin(2 * np.pi * (190 * ts + 1.2 * (1 - np.exp(-ts * 60)))) * np.exp(-ts * 48) * np.minimum(1, ts / .006) * np.minimum(1, (.09 - ts) / .02) * .6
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
    # a new level: brass up to a chord that stays, with bells on it
    y = np.zeros(int(2.7 * SR))
    for m, at, d, inst, g in ((64, 0, .1, "horn", .8), (68, .12, .1, "horn", .8), (71, .24, .1, "horn", .8), (76, .36, 1.3, "horn", .8), (68, .36, 1.3, "horn", .5), (71, .36, 1.3, "horn", .5),
            (52, .36, 1.3, "horn", .6), (88, .36, .5, "bell", .4), (92, .48, .5, "bell", .35), (95, .60, .5, "bell", .35), (100, .72, .8, "bell", .35)):
        n = note(inst, m, d) * g; i = int(at * SR); k = min(len(n), len(y) - i); y[i:i + k] += n[:k]
    S["fanfare"] = y * np.clip((2.7 - np.arange(len(y)) / SR) / .5, 0, 1) * .5
    S["sweep"] = noise(1.6, 9) * np.sin(np.pi * T(1.6) / 1.6) ** 2 * 1.6
    S["key"] = fade(noise(.04, 2), 90) * .8
    for k, y in S.items():
        if len(sys.argv) > 2 and k not in sys.argv[2:]: continue
        y = np.asarray(y, float); save("s_" + k, y / max(1.0, np.abs(y).max()) * .9, 3)

if __name__ == "__main__":
    sfx()
