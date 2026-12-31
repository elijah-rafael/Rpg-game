#!/usr/bin/env python3
"""Ten bugs on purpose, each in a throwaway copy of the game, to see which of them the tests notice.

  plants10.py N|0 COMMIT DIR    copies COMMIT to DIR/N, puts bug N in (0: none, to compare with), runs every test and SEED playtests
Prints what differs from the copy without a bug. The copies are deleted afterwards.
"""
import json, os, re, subprocess, sys, shutil, time, concurrent.futures as cf
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(os.path.dirname(HERE))
PLANTS = {
 1: ("a new level forgets defence", "src/g.gd", "	for k in up:\n		d[k] += up[k]", "	for k in up:\n		if k != \"def\": d[k] += up[k]"),
 2: ("beaten enemies are forgotten when loading", "src/g.gd", "	beaten = d.beaten\n", "	beaten = {}\n"),
 3: ("a side case that cannot be finished (typo in a flag)", "data/b9.txt", "  !set done_borrowedcoat\n", "  !set done_borowedcoat\n"),
 4: ("a collectible inside a wall", "data/s1.txt", "@col eggs java.1,2\n", "@col eggs java.0,0\n"),
 5: ("more flags switched on than allowed", "src/menu.gd", "	elif G.equipped.size() < G.slots():\n		G.equipped.append(id)", "	elif G.equipped.size() < 99:\n		G.equipped.append(id)"),
 6: ("music at 0 still plays softly", "src/snd.gd", "maxf(.0001, G.settings.music * .62)", "maxf(.06, G.settings.music * .62)"),
 7: ("the train to one station goes to another", "src/main.gd", '	if to != "":\n		G.flags["rode"] = true\n', '	if to != "":\n		if to == "8": to = "9"\n		G.flags["rode"] = true\n'),
 8: ("a button off the screen on a wide screen", "src/menu.gd", "btn(Rect2(ins, ty + 148, w, 74), \"Back to the city\"", "btn(Rect2(ins, ty + 148 + (300 if view().x > 900 else 0), w, 74), \"Back to the city\""),
 9: ("walking speed follows the frame rate", "src/world.gd", "move * SPEED * dt", "move * SPEED / 60.0"),
 10: ("fights are never thrown away (memory)", "src/main.gd", None, None),
}
T = {"content": "content.tscn", "nowall": "nowall.tscn", "walk": "walk.tscn", "talk": "talk.tscn", "save": "@60 save.tscn", "combo": "@60 combo.tscn", "signs": "signs.tscn",
     "bubbles": "bubbles.tscn", "board": "board.tscn", "hurt": "hurt.tscn", "share": "share.tscn", "chaos": "chaos.tscn -- 1 40", "leave": "@30 leave.tscn", "alley": "alley.tscn",
     "tunes": "tunes.tscn", "walls": "playtest/walls.tscn", "saves": "@60 playtest/saves.tscn", "twice": "@60 playtest/twice.tscn", "fingers": "@60 playtest/fingers.tscn",
     "fps30": "@30 playtest/fps.tscn -- 30", "fps60": "@60 playtest/fps.tscn -- 60", "fps120": "@120 playtest/fps.tscn -- 120", "leak": "@30 leak.tscn -- 1 .01 calm only:fight rounds:14",
     "instant": "@60 playtest/instant.tscn", "rules": "@60 playtest/rules.tscn"}

def put(n, d):
    if not n: return
    _, f, a, b = PLANTS[n]
    s = open(f"{d}/{f}", encoding="utf8").read()
    if n == 10:
        i = s.index("G.beaten[f.n] = int("); j = s.index("btl.queue_free()", i)
        s = s[:j] + "btl.visible = false; btl.process_mode = Node.PROCESS_MODE_DISABLED" + s[j + 16:]
    else:
        assert s.count(a) == 1, (n, s.count(a)); s = s.replace(a, b)
    open(f"{d}/{f}", "w", encoding="utf8").write(s)

def test(d, name):
    w = T[name].split(); fps = []
    if w[0][0] == "@": fps = ["--fixed-fps", w.pop(0)[1:]]
    if not os.path.exists(f"{d}/tests/{w[0]}"): return name, None, 0
    t = time.time(); e = dict(os.environ, XDG_DATA_HOME=f"{d}/.home_{name}")
    try: p = subprocess.run(["godot", "--headless", *fps, "--path", d, "res://tests/" + w[0], *w[1:]], capture_output=True, text=True, errors="replace", env=e, timeout=900); o, c = p.stdout + p.stderr, p.returncode
    except subprocess.TimeoutExpired as x: o, c = (x.stdout or b"").decode(errors="replace") + "\nTIMED OUT", 99
    open(f"{d}.{name}.log", "w").write(o)
    keep = [l.strip() for l in o.split("\n") if re.search(r"SCRIPT ERROR|FAIL|TIMED OUT|same spot|mistakes|problem|PROBLEM|cannot|can't|nobody|unreach|grew|leak:|FPS|not reach", l)]
    return name, (c, sorted(set(re.sub(r"\d+(\.\d+)? ?(ms|s)\b", "", k)[:160] for k in keep))[:60]), time.time() - t

if __name__ == "__main__":
    n, commit, base = int(sys.argv[1]), sys.argv[2], sys.argv[3]
    d = f"{base}/{n}"; os.makedirs(d, exist_ok=True)
    subprocess.run(f"git -C '{ROOT}' archive {commit} | tar x -C {d}", shell=True, check=True)
    put(n, d)
    subprocess.run(["godot", "--headless", "--path", d, "--import"], capture_output=True)
    out = {}
    with cf.ThreadPoolExecutor(int(os.environ.get("JOBS", 2))) as ex:
        only = os.environ.get("ONLY", "").split(",") if os.environ.get("ONLY") else T
        for name, r, s in ex.map(lambda k: test(d, k), only):
            out[name] = r
            if not n: print(f"{name:9} {s:5.0f} s  {None if r is None else (r[0], len(r[1]))}", flush=True)
    m = os.environ.get("PLAY", "main:48:91000")
    if m != "0":
        subprocess.run([sys.executable, f"{d}/tests/playtest/batch.py", "run", "p", *m.split(), "--jobs", os.environ.get("JOBS", "2")], capture_output=True, env=dict(os.environ, RESULTS=f"{base}/r{n}"))
        out["playtests"] = (0, sorted(f"{x.get('seed')} {b}"[:200] for x in map(json.loads, open(f"{base}/r{n}/p.jsonl")) for b in x.get("bugs", [])))
    if os.path.exists(f"{base}/{n}.json"): out = json.load(open(f"{base}/{n}.json")) | out
    json.dump(out, open(f"{base}/{n}.json", "w"), indent=1)
    if n:
        z = json.load(open(f"{base}/0.json"))
        hit = [k for k in out if out[k] and z.get(k) and [out[k][0], out[k][1]] != list(z[k])]
        print(f"BUG {n} {PLANTS[n][0]}: " + (", ".join(hit) or "NOTHING"), flush=True)
        for k in hit: print("    ", k, [q for q in out[k][1] if q not in z[k][1]][:3], out[k][0], flush=True)
    shutil.rmtree(d)
