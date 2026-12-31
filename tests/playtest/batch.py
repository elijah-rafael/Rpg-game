#!/usr/bin/env python3
"""Runs many playtests side by side and keeps what came out of each, so that a stopped batch goes on where it was.

  batch.py run NAME PLAN [--jobs 4] [--limit SECONDS]     PLAN: see plans() below
  batch.py report NAME [NAME ...]                         bugs, win rates, where they stop
  batch.py tables NAME [NAME ...]                         win rates as tables (markdown) for the report
  batch.py replay SEED args...                            one run again, with everything it does written down

Results: tests/playtest/results/NAME.jsonl, one line per run with the command that repeats it.
Saves to start from: $SAVES (default tests/playtest/saves), made by "play.tscn ... keep:DIR".
"""
import json, os, random, re, subprocess, sys, time, shutil, threading, queue, collections, glob

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.environ.get("RESULTS", os.path.join(HERE, "results"))
SAVES = os.environ.get("SAVES", os.path.join(HERE, "saves"))
GODOT = os.environ.get("GODOT", "godot")

def names(pattern, files="*.txt"):
    out = []
    for f in sorted(glob.glob(os.path.join(ROOT, "data", files))):
        for l in open(f, encoding="utf8"):
            m = re.match(pattern, l)
            if m: out.append(m.groups())
    return out

STEPS = [g[0] for f in ("main1.txt", "main2.txt", "main3.txt", "main4.txt") for g in names(r"@main (\w+)", f)]
CASES = [(g[0], g[3].strip(), g[-1] == "@collect") for g in
         [(m[1], m[2], m[3], m[4], "@" + m[0]) for m in names(r"@(case|collect) (\w+) *\|([^|]*)\|([^|]*)\|([^|]*)\|")]]
def _late():
    """Cases with something in them that waits for a later chapter: they start near the end of the story."""
    out = {}
    for f in glob.glob(os.path.join(ROOT, "data", "*.txt")):
        now = None
        for l in open(f, encoding="utf8"):
            m = re.match(r"@(case|collect) (\w+)", l)
            if m: now = m[2]
            elif now and l[:1] == "+":
                q = re.search(r"\?from:(\w+)", l)
                if q: out[now] = "gather"
            elif l[:1] == "@": now = None
    return out
LATE = _late()
GAMES = [g[0] for g in names(r"@puzzle (\w+)", "puzzles.txt")]
ENCS = [(g[0], len(g[1].split("/")) if not g[1].startswith("boss") else 1) for g in names(r"@enc (\w+) (.*)", "foes.txt")]
SECTOR_AT = {"4": "cron", "7": "o2meet", "8": "letters", "9": "office2", "1": "cabin", "2": "gatehouse", "3": "gather"}

def save_at(step, rng):
    """A save at the beginning of that step, from any of the players who made them."""
    a = sorted(glob.glob(os.path.join(SAVES, "*_%s.json" % step)))
    return rng.choice(a) if a else None

HURT = sorted(glob.glob(os.path.join(SAVES, "h_*.json")))

def plans(kind, n, seed0):
    rng = random.Random(seed0)
    out = []
    def add(bot, goal, step=None, mins=8, fps=None, extra=()):
        i = seed0 + len(out)
        a = [str(i), "bot:" + bot, "goal:" + goal, "min:%s" % mins] + list(extra)
        if step:
            s = save_at(step, rng)
            if not s: return
            a.append("save:" + os.path.relpath(s, ROOT))
        if rng.random() < .15 and "assist" not in a: a.append("assist")
        if rng.random() < .1: a.append("nocues")
        out.append((fps or rng.choice([30, 30, 60, 60, 90, 120] if seed0 < 20000 else [30, 30, 30, 60, 60, 90, 120]), a))
    humans = ["skilled", "average", "average", "beginner"]
    if kind == "smoke":
        for b in ("skilled", "average", "beginner"):
            add(b, "title")
            add(b, "story:2", "archive")
            add(b, "game:" + rng.choice(GAMES), "make")
            add(b, "fight:usr3", "cron")
        for b in ("chaos", "idle", "explorer", "menu"):
            add(b, "roam:2", "canteen")
            add(b, "roam:2", "beacon")
        return out
    if kind == "main":
        # spread over everything there is: every step, case, minigame and encounter comes up before any comes up twice
        def deck(l):
            while True:
                k = list(l); rng.shuffle(k)
                yield from k
        steps, cases, games = deck(STEPS), deck(CASES), deck(GAMES)
        encs = deck([(e, k) for e, c in ENCS for k in range(c)])
        k = 0
        while len(out) < n:
            k += 1
            r = k % 20
            h = humans[rng.randrange(4)]
            if r < 4: add(h, "game:" + next(games), rng.choice(STEPS[3:-1]), 8)
            elif r < 9:
                e, p = next(encs)
                add(h, "fight:%s:%d" % (e, p), "cron" if e.startswith("usr") and rng.random() < .3 else rng.choice(STEPS[7:-1]), 12)
            elif r < 13:
                s = next(steps)
                add(h, "story:1" if rng.random() < .7 else "story:2", s if s != "alley" else None, 20)
            elif r < 15:
                c, sec, col = next(cases)
                add(h, "case:" + c, LATE.get(c, SECTOR_AT.get(sec, "gather")), 25 if col else 14)
            elif r == 15: add("chaos", "roam:3", next(steps), 4)
            elif r == 16: add("menu", rng.choice(["story:1", "roam:3", "story:1"]), next(steps), 6)
            elif r == 17: add("explorer", "roam:3", next(steps), 5)
            elif r == 18: add(rng.choice(["chaos", "menu", "chaos"]), rng.choice(["fight:%s:%d" % next(encs), "game:" + next(games)]), rng.choice(STEPS[5:-1]), 4)
            else: add(rng.choice(["idle", "explorer", "menu"]), "roam:2" if rng.random() < .8 else "title", next(steps), 4)
        return out
    if kind == "full":
        for i in range(n): add(humans[i % 4], "full", None, 600, 30)
        return out
    if kind == "long":
        # hours of play without a break
        for i in range(n):
            b = ["explorer", "average", "menu", "chaos", "idle", "skilled"][i % 6]
            add(b, "roam:%d" % (120 if b != "idle" else 180), ["gather", "archive", "letters", "office2", "cabin", "gatehouse"][i % 6], 200, 30)
        return out
    raise SystemExit("no plan " + kind)

def run_one(slot, fps, args, limit, log=None):
    home = "/tmp/playtest/%s" % slot
    os.makedirs(home, exist_ok=True)
    cmd = [GODOT, "--headless", "--fixed-fps", str(fps), "--path", ROOT, "res://tests/playtest/play.tscn", "--"] + args
    t0 = time.time()
    env = dict(os.environ, XDG_DATA_HOME=home)
    hung = False
    try:
        p = subprocess.run(cmd, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=limit)
        txt, code = p.stdout.decode("utf8", "replace"), p.returncode
    except subprocess.TimeoutExpired as e:
        txt, code, hung = (e.stdout or b"").decode("utf8", "replace"), -99, True
    if log: open(log, "w").write(txt)
    d = {"seed": int(args[0]), "bot": "", "goal": "", "how": "no end", "bugs": {}}
    for l in txt.split("\n"):
        if l.startswith("RUN "): d = json.loads(l[4:])
    # nothing may be printed as an error that the testers' own ears did not already count
    said = [l for l in txt.split("\n") if re.match(r"(SCRIPT |USER )?(ERROR|WARNING)", l) and not re.search("leaked at exit|still in use at exit", l)]
    for l in said:
        if not any(l[l.find(":") + 2:][:60] in b for b in d["bugs"]): d["bugs"]["printed: " + l[:160]] = d["bugs"].get("printed: " + l[:160], 0) + 1
    if d["how"] == "no end": d["bugs"]["the game hung" if hung else "the game crashed (code %d)" % code] = 1
    d["details"] = [l[:700] for l in txt.split("\n") if " BUG " in l][:6]
    d["cmd"] = "--fixed-fps %d -- %s" % (fps, " ".join(args))
    d["fps"] = fps
    d["real"] = round(time.time() - t0, 1)
    if not d["bugs"]: d.pop("details")
    return d

def run(name, plan, jobs, limit):
    os.makedirs(OUT, exist_ok=True)
    f = os.path.join(OUT, name + ".jsonl")
    done = set()
    if os.path.exists(f): done = {json.loads(l)["seed"] for l in open(f)}
    kind, n, seed0 = plan.split(":")
    todo = [p for p in plans(kind, int(n), int(seed0)) if int(p[1][0]) not in done]
    q = queue.Queue()
    for p in todo: q.put(p)
    lock = threading.Lock()
    t0 = time.time()
    count = [0, 0]
    def work(slot):
        while time.time() - t0 < limit:
            try: fps, a = q.get_nowait()
            except queue.Empty: return
            d = run_one("%s-%d" % (name, slot), fps, a, 9000 if "goal:full" in a or "min:200" in a else 1500)
            with lock:
                open(f, "a").write(json.dumps(d, ensure_ascii=False) + "\n")
                count[0] += 1
                count[1] += bool(d["bugs"])
    ts = [threading.Thread(target=work, args=(i,)) for i in range(jobs)]
    [t.start() for t in ts]; [t.join() for t in ts]
    print("%s: %d done now, %d with bugs, %d before, %d left, %.0f s" % (name, count[0], count[1], len(done), q.qsize(), time.time() - t0))

def report(ns):
    rows = []
    for n in ns: rows += [json.loads(l) for l in open(os.path.join(OUT, n + ".jsonl"))]
    print("%d runs, %.1f hours of play" % (len(rows), sum(r.get("min", 0) for r in rows) / 60))
    by = collections.defaultdict(collections.Counter)
    for r in rows: by[r["bot"]][re.sub(" on .*", "", r["how"])] += 1
    for b in sorted(by): print("  %-9s %5d  %s" % (b, sum(by[b].values()), dict(by[b].most_common(8))))
    k = collections.defaultdict(list)
    for r in rows:
        for b in r["bugs"]: k[re.sub(r"0x[0-9a-f]+|#\d+", "", b)].append(r)
    for b, rs in sorted(k.items(), key=lambda x: -len(x[1])):
        print("BUG %4d runs  %s" % (len(rs), b[:260]))
        for r in rs[:2]:
            print("      ", r["cmd"][:200])
            for d in [x for x in r.get("details", []) if b[:30] in x][:1]: print("          ", d[:420])

def tables(ns):
    rows = []
    for n in ns: rows += [json.loads(l) for l in open(os.path.join(OUT, n + ".jsonl"))]
    who = ["skilled", "average", "beginner"]
    pct = lambda a: "-" if not a else "%d%% of %d" % (round(100 * sum(a) / len(a)), len(a))
    print("### Playtests by bot\n\n| Bot | Runs | Hours of play | Runs with a bug |\n|---|---|---|---|")
    for b in who + ["chaos", "idle", "explorer", "menu"]:
        r = [x for x in rows if x["bot"] == b]
        print("| %s | %d | %.1f | %d |" % (b, len(r), sum(x.get("min", 0) for x in r) / 60, sum(bool(x["bugs"]) for x in r)))
    print("| all | %d | %.1f | %d |" % (len(rows), sum(x.get("min", 0) for x in rows) / 60, sum(bool(x["bugs"]) for x in rows)))
    print("\n### Goals reached\n\n| Goal | %s |\n|---|---|---|---|" % " | ".join(who))
    for g in ("title", "story", "case", "game", "fight"):
        print("| %s | %s |" % (g, " | ".join(pct([x["how"] in ("won", "win", "done") for x in rows if x["bot"] == b and x["goal"].split(":")[0] == g]) for b in who)))
    f = collections.defaultdict(lambda: collections.defaultdict(list))
    ch = collections.defaultdict(lambda: collections.defaultdict(list))
    for x in rows:
        if x["bot"] not in who: continue
        for e in x["fights"]:
            f[e[0]][x["bot"]].append(e[1] == "won")
            if len(e) > 6: ch[e[6]][x["bot"]].append(e[1] == "won")
    every = {e for e, _ in ENCS}
    print("\n### Fights by step of the story: tries won\n\n| Step | %s |\n|---|---|---|---|" % " | ".join(who))
    for k in sorted(ch): print("| %d %s | %s |" % (k, STEPS[k] if 0 <= k < len(STEPS) else "after the end", " | ".join(pct(ch[k][b]) for b in who)))
    print("\n### Fights: tries won, hardest first\n\n| Fight | %s |\n|---|---|---|---|" % " | ".join(who))
    rate = lambda e: sum(sum(v) for v in f[e].values()) / max(1, sum(len(v) for v in f[e].values()))
    for e in sorted(f, key=rate): print("| %s | %s |" % (e, " | ".join(pct(f[e][b]) for b in who)))
    print("\nNot met by these three: " + (", ".join(sorted(every - set(f))) or "none"))
    g = collections.defaultdict(lambda: collections.defaultdict(list))
    for x in rows:
        if x["bot"] in who and x["goal"].startswith("game:"): g[x["goal"][5:]][x["bot"]].append(x["how"] in ("won", "win", "done"))
    print("\n### Minigames solved: %d of %d tried. Not solved every time:\n\n| Minigame | %s |\n|---|---|---|---|" % (len(g), len(GAMES), " | ".join(who)))
    for e in sorted(g):
        if not all(all(v) for v in g[e].values()): print("| %s | %s |" % (e, " | ".join(pct(g[e][b]) for b in who)))
    k = {x["goal"][5:] for x in rows if x["goal"].startswith("case:") and x["how"] in ("won", "done")}
    print("\nSide cases finished at least once: %d of %d" % (len(k), len(CASES)))
    print("not yet: " + ", ".join(c for c, _, _ in CASES if c not in k))
    print("Steps of the story played: %d of %d" % (len({x["step0"] for x in rows if x["goal"].startswith("story") or x["goal"] == "title"}), len(STEPS)))

if __name__ == "__main__":
    a = sys.argv[1:]
    opt = lambda k, d: type(d)(a[a.index(k) + 1]) if k in a else d
    if a[0] == "run": run(a[1], a[2], opt("--jobs", 4), opt("--limit", 1e9))
    elif a[0] == "report": report(a[1:])
    elif a[0] == "tables": tables(a[1:])
    elif a[0] == "replay":
        i = a.index("--")
        d = run_one("replay", int(a[a.index("--fixed-fps") + 1]) if "--fixed-fps" in a else 60, a[i + 1:] + ["log"], 5400, "/tmp/replay.log")
        print(json.dumps(d, indent=1)[:3000]); print("everything it did: /tmp/replay.log")
