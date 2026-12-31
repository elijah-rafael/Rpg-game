#!/usr/bin/env python3
"""Which parts of the game do the testers reach? Works on a copy of the game: every function and every block of src/
gets a counter there, and everything that has a name (people, rooms, enemies, moves, minigames, answers ...) is written down
when it is used. The game itself is never changed.

  cover.py make DEST             a copy of this folder with counters in it (then: godot --headless --path DEST --import)
  cover.py sum FOLDER...         what the runs reached whose files lie in these folders ($COVER while they ran)
  cover.py sum FOLDER... --json OUT

Runs started in DEST write one file each into the folder that the variable COVER names.
"""
import collections, glob, json, os, re, shutil, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))

COV = '''class_name Cov
static var h := []
static var tags := {}
static func tag(kind: String, what) -> void:
	var k := kind + "\\t" + str(what)
	tags[k] = tags.get(k, 0) + 1
static func save(n: String) -> void:
	var dir := OS.get_environment("COVER")
	if dir == "": return
	var on := []
	for i in h.size():
		if h[i]: on.append(i)
	var f := FileAccess.open(dir + "/" + n + ".json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"on": on, "tags": tags}))
	f.close()
static func _static_init() -> void:
	h.resize(%d)
	h.fill(0)
'''

# file: [(line it comes after, what is put there)]
NAMES = {
    "dlg.gd": [("func run(label: String) -> void:", '\tCov.tag("block", label)'),
               ("\t\t\t\t\t\tvar was := owner_", '\t\t\t\t\t\tCov.tag("block", x[2][1])'),
               ("\t\tvar i: int = await chosen", '\t\tCov.tag("answer", x[1] + " > " + choices[i][0])')],
    "battle.gd": [("func _add_foe(n: String, i: int, count: int) -> void:", '\tCov.tag("foe", n)'),
                  ("func _do_move(c: String, f: Dictionary) -> void:", '\tCov.tag("move", c)'),
                  ("func _do_pipe(x: Array, f) -> void:", '\tCov.tag("move", x[0])'),
                  ("func _use(it: String) -> bool:", '\tCov.tag("fight item", it)'),
                  ("func _effect(e: String, f: Dictionary, w: String) -> void:", '\tCov.tag("effect", e)'),
                  ("\tlast_atk = a", '\tCov.tag("attack", f.n + ": " + a[0])'),
                  ("\t\tf.ph += 1", '\t\tCov.tag("phase", "%s %d" % [f.n, f.ph])'),
                  ("func _win() -> void:", '\tCov.tag("won", enc_id)'),
                  ("func start(enc: String, how: String, pick := -1) -> void:", '\tCov.tag("fight", enc)')],
    "main.gd": [("func puzzle(kind: String, args: Array) -> bool:", '\tCov.tag("minigame", kind)'),
                ("func shop(id: String) -> void:", '\tCov.tag("shop", id)'),
                ("func ending(kind: String) -> void:", '\tCov.tag("ending", kind)'),
                ("func _swap(id: String, at) -> void:", '\tCov.tag("room", id)')],
    "puzzle.gd": [("\tover = 1.3", '\tCov.tag("minigame solved", id)')],
    "screens.gd": [("func open(m: String, d := {}) -> void:", '\tCov.tag("screen", m)'),
                   ("func _buy_up(id: String, p: int) -> void:", '\tCov.tag("bought", id)'),
                   ("func _buy_flag(id: String, p: int) -> void:", '\tCov.tag("bought", id)'),
                   ("func _buy(id: String, p: int) -> void:", '\tCov.tag("bought", id)')],
    "world.gd": [("\tfacing = (e.position - player.position).normalized()", '\tCov.tag("used", e.d.id)'),
                 ("func _take_bit(e: Ent) -> void:", '\tCov.tag("piece", e.d.id)')],
    "menu.gd": [("func _use(id: String) -> void:", '\tCov.tag("bag item", id)'),
                ("func _toggle(id: String) -> void:", '\tCov.tag("flag switched", id)'),
                ("func _setv(k: String, val) -> void:", '\tCov.tag("setting", k)')],
}

def depth(l):
    """How many brackets a line leaves open."""
    l = re.sub(r'"(\\.|[^"\\])*"', '""', l)
    l = l.split("#")[0]
    return sum(l.count(c) for c in "([{") - sum(l.count(c) for c in ")]}")

def make(dest):
    if os.path.exists(dest): shutil.rmtree(dest)
    shutil.copytree(ROOT, dest, ignore=shutil.ignore_patterns(".git", "demo", "build", ".godot", "results"))
    marks = []                    # [file, line, function, is it the first of the function]
    for f in sorted(glob.glob(os.path.join(dest, "src", "*.gd"))):
        name = os.path.basename(f)
        lines = open(f, encoding="utf8").read().split("\n")
        for after, put in NAMES.get(name, []):
            at = [i for i, l in enumerate(lines) if l == after]
            if not at: print("not found in %s: %s" % (name, after)); continue
            for i in reversed(at): lines.insert(i + 1, put + "   # COV")
        out, fn, opener, d, n = [], None, None, 0, 0
        for l in lines:
            real = not l.rstrip().endswith("# COV")
            n += real
            s = l.strip()
            if s == "" or s.startswith("#"):
                out.append(l); continue
            ind = len(l) - len(l.lstrip("\t"))
            if d == 0 and ind == 0:
                m = re.match(r"(static )?func (\w+)", l)
                fn = m[2] if m else None
                opener = (0, True, False) if m and l.split("#")[0].rstrip().endswith(":") else None
                d += depth(l)
                out.append(l); continue
            if d == 0 and fn and opener and ind == opener[0] + 1 and not opener[2] and real:
                marks.append([name, n, fn, opener[1]])
                l = "\t" * ind + "Cov.h[%d] = 1; " % (len(marks) - 1) + l.lstrip("\t") if not re.match(r"(if|for|while|match|elif|else)\b", s) else "\t" * ind + "Cov.h[%d] = 1\n" % (len(marks) - 1) + l
                opener = None
            d0 = d
            if real: d += depth(s)
            code = re.sub(r'"(\\.|[^"\\])*"', '""', s).split("#")[0].rstrip()
            if real and d == 0 and fn and d0 == 0:
                opener = (ind, False, code.startswith("match ")) if code.endswith(":") else (None if not real else opener if not code else None)
            out.append(l)
        open(f, "w", encoding="utf8").write("\n".join(out))
    open(os.path.join(dest, "src", "cov.gd"), "w").write(COV % len(marks))
    json.dump(marks, open(os.path.join(dest, "cover_map.json"), "w"))
    p = os.path.join(dest, "tests", "playtest", "play.gd")
    t = open(p, encoding="utf8").read()
    t = t.replace('func finish(how: String) -> void:\n\tif not is_processing(): return\n', 'func finish(how: String) -> void:\n\tif not is_processing(): return\n\tCov.save(str(args[0]) + "".join(Array(args).filter(func(x): return str(x).begins_with("as:"))).replace(":", "_"))\n', 1)
    assert "Cov.save" in t
    open(p, "w", encoding="utf8").write(t)
    print("%d counters in %d functions" % (len(marks), sum(m[3] for m in marks)))

def total(folders):
    """Everything the runs in these folders reached: (counters, names)."""
    on, tags = set(), collections.Counter()
    n = 0
    for d in folders:
        for f in glob.glob(os.path.join(d, "*.json")):
            x = json.load(open(f)); n += 1
            on |= set(int(i) for i in x["on"])
            tags.update({k: int(v) for k, v in x["tags"].items()})
    return n, on, tags

if __name__ == "__main__":
    a = sys.argv[1:]
    if a[0] == "make": make(os.path.abspath(a[1]))
    elif a[0] == "sum":
        out = None
        if "--json" in a: i = a.index("--json"); out = a[i + 1]; del a[i:i + 2]
        n, on, tags = total(a[1:])
        kinds = collections.Counter(k.split("\t")[0] for k in tags)
        print("%d runs, %d counters, names: %s" % (n, len(on), dict(kinds)))
        if out: json.dump({"runs": n, "on": sorted(on), "tags": tags}, open(out, "w"), ensure_ascii=False)
