class_name Foes
## Reads data/foes.txt. An enemy's numbers follow from its level and from what the heroes can do at that level, so the
## file only has to say how it differs from the others.

static var foes := {}
static var enc := {}
static var bosses := {}
static var wild := {}

## What a party of level L is made of, give or take: the yardstick for everything here. (Main.level_up adds these up.)
static func hero_pow(l: float) -> float: return 7.5 + 2.45 * (l - 1)
static func hero_def(l: float) -> float: return 3.7 + 1.25 * (l - 1)
static func hero_hp(l: float) -> float: return 31 + 6.8 * (l - 1) + 3 * maxf(0, l - 12)

## What one of our turns does on average, with decent timing, to an enemy with defence d.
static func turn(l: float, d: float) -> float:
	return hero_pow(l) * 12.0 / (12.0 + d) * (1.65 + .07 * l)

static func numbers(l: float, turns: float, o: Dictionary) -> Dictionary:
	var df: float = (1 + .5 * l) * float(o.get("def", 1))
	# a plain hit that nobody blocks takes this share of a hero's health
	var share := lerpf(.15, .27, clampf((l - 1) / 12.0, 0, 1))
	var pw := share * hero_hp(l) / 1.4 * (12 + hero_def(l)) / 12.0 * float(o.get("pow", 1))
	if turns > 6 and l > 5:
		turns *= 1.35         # against a boss nobody saves their Cycles
	return {"hp": int(turns * turn(l, df)), "def": int(round(df)), "pow": int(round(pw)), "spd": int(6 + l * 1.05 + float(o.get("spd", 0))),
		"xp": int((5 + 2.2 * l + .28 * l * l) * pow(turns / 2.4, .7) * float(o.get("xp", 1))), "tok": int((3 + .9 * l) * pow(turns / 2.4, .6))}

static func read() -> void:
	if not foes.is_empty():
		return
	var f := {}
	for raw in FileAccess.get_file_as_string("res://data/foes.txt").split("\n"):
		var s := raw.strip_edges()
		if s == "" or s.begins_with("#"):
			continue
		if s.begins_with("@foe "):
			var q := Array(s.substr(5).split("|")).map(func(x): return x.strip_edges())
			var o := _opts(q[7])
			var lk: PackedStringArray = q[3].split(" ")
			var d := numbers(float(q[1]), float(q[5]), o)
			d.merge({"lv": int(q[1]), "name": q[2], "r": int(q[4]), "atk": [], "ph": [], "turns": float(q[5])})
			d.look = {"shape": lk[0], "col": Color(lk[1]), "in": lk[2]}
			if lk[2].begins_with("txt:"):
				d.look.merge({"in": "txt", "t": lk[2].substr(4), "ts": .7 if lk[2].length() < 6 else .55}, true)
			if q[6] != "-":
				d.modes = Array(q[6].split(",")).map(func(x): return "" if x == "-" else x)
			for k in ["grow", "lock", "solo"]:
				if o.has(k): d[k] = true
			foes[q[0]] = d
			f = d
		elif s.begins_with("@enc "):
			var q := s.substr(5).split(" ", false)
			if q[1] == "boss":
				bosses[q[0]] = true
				enc[q[0]] = [Array(q[2].split(","))]
			else:
				enc[q[0]] = Array(" ".join(q.slice(1)).split("/")).map(func(x): return Array(x.strip_edges().split(",")))
		elif s.begins_with("@wild "):
			var q := s.substr(6).split(" ", false)
			if not wild.has(q[0]):
				wild[q[0]] = []
			wild[q[0]].append([q[1], int(q[2]), q[3] if q.size() > 3 else "past:bar"])
		elif s.begins_with("phase "):
			var q := Array(s.substr(6).split("|")).map(func(x): return x.strip_edges())
			var o := _opts(q[3] if q.size() > 3 else "")
			f.ph.append({"at": float(q[0]), "say": q[1], "modes": Array(q[2].split(",")).map(func(x): return "" if x == "-" else x), "o": o})
		else:
			var q := Array(s.split("|")).map(func(x): return x.strip_edges())
			var hits := []
			for h in q[3].split(" ", false):
				var a: PackedStringArray = h.split(":")
				var hit := [float(a[0]), {"a": 0, "b": 1, "ab": 2, "x": -1, "h": 3}[a[1]]]
				if a.size() > 2:
					hit.append(float(a[2]))
				hits.append(hit)
			f.atk.append([q[0], q[1], float(q[2]), hits, q[4] if q.size() > 4 else ""])
	foes.mock.merge({"hp": 9999, "pow": 9, "def": 3, "spd": 1, "xp": 0, "tok": 0}, true)
	bosses["scrubber_first"] = true

static func _opts(s: String) -> Dictionary:
	var o := {}
	for x in s.split(" ", false):
		o[x.get_slice(":", 0)] = x.substr(x.find(":") + 1) if ":" in x else true
	return o
