#!/usr/bin/env python3
"""One save, one player, and an app that is really killed (kill -9) again and again, at any instant: after every kill the save
must be readable, and the story must never go back by more than nothing.   chain.py SEED KILLS [SAVE.json]"""
import json, os, random, re, shutil, signal, subprocess, sys, time
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
seed, kills = int(sys.argv[1]), int(sys.argv[2]); rng = random.Random(seed)
home = "/tmp/chain/%d" % seed; shutil.rmtree(home, ignore_errors=True)
STEPS = [m[1] for f in ("main1.txt", "main2.txt", "main3.txt") for l in open(f"{ROOT}/data/{f}", encoding="utf8") for m in [re.match(r"@main (\w+)", l)] if m]
at = f"{home}/godot/app_userdata/Dangling Pointer"; os.makedirs(at)
if len(sys.argv) > 3: shutil.copy(sys.argv[3], at + "/save.json")
def state():
    for f in ("save.json", "save.json.bak"):
        try: d = json.load(open(f"{at}/{f}"))
        except (OSError, ValueError): continue
        return d, f
    return None, None
before, bad, back = None, 0, 0
for k in range(kills):
    p = subprocess.Popen(["godot", "--headless", "--fixed-fps", "30", "--path", ROOT, "res://tests/playtest/play2.tscn", "--", str(seed * 1000 + k), "bot:average", "goal:full", "min:600", "resume"], env=dict(os.environ, XDG_DATA_HOME=home), stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    try: out = p.communicate(timeout=rng.uniform(7, 16))[0].decode(errors="replace")
    except subprocess.TimeoutExpired: p.send_signal(signal.SIGKILL); out = p.communicate()[0].decode(errors="replace")
    for l in out.split("\n"):
        if " BUG " in l or "SCRIPT ERROR" in l: bad += 1; print("   ", l[:200])
    d, f = state()
    if d is None:
        if before: bad += 1; print("BAD kill %d: the save is gone" % k)
        continue
    back += f != "save.json"
    if before:
        a, b = [(STEPS + ["end"]).index(x["step"]) for x in (before, d)]
        gone = [x for x in before["flags"] if before["flags"][x] and not d["flags"].get(x)]
        if b < a or d["party"]["trace"]["lv"] < before["party"]["trace"]["lv"] or len(d["clues"]) < len(before["clues"]) or d["playtime"] < before["playtime"] - .1: bad += 1; print("BAD kill %d: went back" % k, before["step"], d["step"])
    before = d
print("CHAIN %d: %d kills, now at %s, level %d, %.0f minutes, %d from the spare copy, %d problems" % (seed, kills, before["step"] if before else "-", before["party"]["trace"]["lv"] if before else 0, (before or {"playtime": 0})["playtime"] / 60, back, bad))
