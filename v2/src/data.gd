class_name Data
## Tables: who people are, what is where, what things cost.

static func L(shape: String, col: String, inn := "", ex := {}) -> Dictionary:
	var d := {"shape": shape, "col": Color(col), "in": inn}
	d.merge(ex)
	return d

static var LOOK: Dictionary:
	get:
		Content.read()
		return Content.looks

const ITEMS := {
	"hotfix": ["Hotfix", "Restores 30 HP. Nobody reviewed it.", 10],
	"servicepack": ["Service Pack", "Restores 80 HP. Takes itself seriously.", 26],
	"java": ["Java", "Restores 14 Cycles. Verbose, but it works.", 8],
	"rollback": ["Rollback", "Brings a crashed partner back with half HP.", 30],
	"overclock": ["Overclock", "Attack up for three turns. Voids warranty.", 24],
	"duck": ["Rubber duck", "Explain your problem to it. It listens.", 0],
	"letter": ["TCP's letter", "For POSTMASTER at /var/mail.", 0],
}

const FLAGS := {
	"polite": ["--priority", "PRI +8: more critical hits, better prices."],
	"strict": ["--strict", "Defence +3."],
	"force": ["--force", "Attack +25%, defence -25%."],
	"async": ["--async", "Speed +5: act sooner, build the clock bonus faster."],
	"verbose": ["--verbose", "Timing windows are a quarter wider."],
	"dryrun": ["--dry-run", "The first missed block of each battle costs nothing."],
	"recursive": ["--recursive", "PING echoes one more time."],
	"cache": ["--cache", "Pipes cost two fewer Cycles."],
	"watch": ["--watch", "Recover 3 HP at the start of each turn."],
	"sudo": ["--sudo", "Attack +4 on everything. It does not ask twice."],
}

const SHOPS := {
	"apt": ["APT", ["hotfix", "servicepack", "java", "rollback", "overclock"], []],
	"pawn": ["PAWN", ["hotfix", "java"], [["quiet_shoes", 0]]],
	"market": ["PIPE MARKET", ["hotfix", "java", "overclock"], []],
}

## What waits in the streets of each sector: [encounter, how many]
const WILD := {}

static var all_: Array = []

## Everything that stands anywhere, from the content files, plus stations, stray trouble and parity bits.
static func entities() -> Array:
	Content.read()
	if all_.is_empty():
		all_ = Content.ents.duplicate()
		_extra()
	return all_

const ENC := {
	"scrubber_first": [["scrubber"]],
	"tmp1": [["mite", "mite"], ["mite", "cookie"]],
	"tmp2": [["cookie", "mite"], ["popup"], ["mite", "mite", "mite"]],
	"dev1": [["popup", "mite"], ["race", "cookie"]],
	"dev2": [["race", "race"], ["worm"]],
	"port1": [["worm", "cookie"], ["guard", "mite"]],
	"port2": [["guard"], ["race", "worm"]],
	"var1": [["scrubber2", "cookie"], ["guard", "race"]],
	"heap1": [["leak", "mite"], ["race", "leak"]],
	"heap2": [["leak", "worm"], ["guard", "leak"]],
	"stk1": [["scrubber2", "mite"], ["scrubber2", "cookie"]],
	"stk2": [["worm", "mite"], ["scrubber2", "race"]],
	"yard1": [["guard", "worm"]],
	"yard2": [["guard", "race"]],
	"gc1": [["leak", "leak"], ["sweeper", "race"]],
	"gc2": [["sweeper", "sweeper"], ["sweeper", "guard"]],
	"subs": [["subagent", "subagent"], ["subagent", "guard2"]],
	"logrotate": [["logrotate"]], "firewall": [["firewall"]], "oom": [["oom"]], "collector": [["collector"]],
	"room2207": [["reused", "cookie"]], "forkbomb": [["forkling", "forkling", "forkling"]], "spam": [["spam", "spam"]], "bleeder": [["bleeder"]],
	"deadlock": [["lock", "lock"]], "printjob": [["printjob"]], "subagents": [["subagent", "subagent", "subagent"]], "steward": [["steward"]],
}
const BOSSES := ["logrotate", "firewall", "oom", "collector", "steward", "printjob", "scrubber_first", "deadlock", "subagents", "room2207", "forkbomb", "spam", "bleeder"]

## attack = [name, kind, damage multiplier, hits]; hit = [beat, who] who: 0 target, 1 the other one, 2 both, -1 feint, 3 hold (then length in beats)
static var FOES := {
	"mock": {"lv": 0, "name": "Mock Object", "look": L("hex", "8fb8e8", "x"), "r": 34, "hp": 9999, "pow": 9, "def": 3, "spd": 1, "xp": 0, "tok": 0, "atk": []},
	"mite": {"lv": 1, "name": "Null Mite", "look": L("tri_down", "ff5f6f", "slash"), "r": 24, "hp": 24, "pow": 7, "def": 1, "spd": 6, "xp": 6, "tok": 4,
		"atk": [["dereference", "charge", 1.0, [[3, 0]]], ["double free", "charge", .6, [[3, 0], [4, 0]]]]},
	"cookie": {"lv": 2, "modes": ["", "crypt"], "name": "Tracking Cookie", "look": L("circle", "e0a060", "dots"), "r": 26, "hp": 34, "pow": 8, "def": 2, "spd": 5, "xp": 8, "tok": 6,
		"atk": [["follow", "charge", 1.0, [[4, 0]]], ["third-party", "shot", .7, [[3, 0], [4, 1]]]]},
	"popup": {"lv": 2, "modes": ["", "charge"], "name": "Pop-up", "look": L("square", "ff8fd0", "x"), "r": 32, "hp": 57, "pow": 10, "def": 2, "spd": 7, "xp": 14, "tok": 12,
		"atk": [["SUBSCRIBE?", "drop", .9, [[2, -1], [4, 0]]], ["are you sure", "drop", .7, [[3, 0], [4, 0], [5.5, 0]]]]},
	"worm": {"lv": 3, "modes": ["crypt", ""], "name": "Worm", "look": L("oct", "b0e060", "spin"), "r": 27, "hp": 63, "pow": 11, "def": 3, "spd": 6, "xp": 15, "tok": 10,
		"atk": [["propagate", "charge", .65, [[3, 0], [3.5, 1], [4.5, 0]]], ["tunnel", "charge", 1.1, [[4.5, 0]]]]},
	"race": {"lv": 3, "modes": ["run"], "name": "Race Condition", "look": L("tri", "7fd0ff", "slash"), "r": 23, "hp": 46, "pow": 11, "def": 1, "spd": 14, "xp": 14, "tok": 9,
		"atk": [["who's first", "shot", .8, [[2.5, 0], [3, 1]]], ["who's first?", "shot", .8, [[2.5, 1], [3, 0]]], ["interleave", "shot", .55, [[2, 0], [2.5, 1], [3, 0], [3.5, 1]]]]},
	"guard": {"lv": 4, "modes": ["shield"], "name": "ACL Guard", "look": L("shield", "ff944d", "wall"), "r": 30, "hp": 72, "pow": 12, "def": 5, "spd": 4, "xp": 18, "tok": 13,
		"atk": [["deny", "charge", 1.1, [[4, 0]]], ["deny all", "wave", .8, [[4, 2]]]]},
	"guard2": {"lv": 10, "modes": ["shield", "charge"], "name": "Ring Guard", "look": L("shield", "cfe6ff", "wall"), "r": 32, "hp": 152, "pow": 22, "def": 9, "spd": 9, "xp": 60, "tok": 24,
		"atk": [["fault", "charge", 1.1, [[3, 0]]], ["trap", "wave", .8, [[2, -1], [3, 2]]]]},
	"scrubber": {"lv": 1, "name": "Log Scrubber", "look": L("wide", "e8eefc", "dots"), "r": 32, "hp": 39, "pow": 6, "def": 1, "spd": 5, "xp": 16, "tok": 15, "boss": true,
		"atk": [["tidy up", "charge", 1.0, [[4, 0]]], ["never happened", "shot", .7, [[3, 0], [5, 0]]]]},
	"scrubber2": {"lv": 3, "modes": ["crypt", "", "run"], "name": "Log Scrubber", "look": L("wide", "e8eefc", "dots"), "r": 28, "hp": 57, "pow": 10, "def": 2, "spd": 6, "xp": 13, "tok": 9,
		"atk": [["tidy up", "charge", 1.0, [[3, 0]]], ["redact", "shot", .7, [[3, 0], [4, 1]]]]},
	"leak": {"lv": 4, "name": "Memory Leak", "look": L("circle", "9a7bff", "bars"), "r": 26, "hp": 82, "pow": 12, "def": 2, "spd": 3, "xp": 22, "tok": 12, "grow": true,
		"atk": [["allocate", "drop", .9, [[4, 0]]], ["never free", "wave", .7, [[4, 2]]]]},
	"sweeper": {"lv": 6, "modes": ["", "charge"], "name": "Sweeper", "look": L("trap", "b9e04f", "spin"), "r": 28, "hp": 98, "pow": 16, "def": 5, "spd": 7, "xp": 28, "tok": 15,
		"atk": [["mark", "beam", .9, [[3, 3, 1.5]]], ["sweep", "wave", .85, [[3, 2]]]]},
	"lock": {"lv": 4, "name": "Philosopher", "look": L("circle", "e0b0ff", "slash"), "r": 30, "hp": 81, "pow": 11, "def": 4, "spd": 5, "xp": 26, "tok": 10, "lock": true, "boss": true,
		"atk": [["fork", "shot", .8, [[3, 0], [4, 1]]], ["other fork", "shot", .8, [[2, -1], [4, 0]]]]},
	"reused": {"lv": 2, "modes": ["", "run"], "name": "Reused PID", "look": L("tri", "b8a040", "x"), "r": 30, "hp": 62, "pow": 9, "def": 2, "spd": 7, "xp": 26, "tok": 12, "boss": true,
		"atk": [["cheep", "shot", .7, [[3, 0], [4, 1]]], ["assume identity", "charge", 1.0, [[2, -1], [4, 0]]]]},
	"forkling": {"lv": 3, "modes": ["", "charge", "run"], "name": "Forkling", "look": L("tri_down", "d66bff", "one"), "r": 24, "hp": 44, "pow": 9, "def": 2, "spd": 8, "xp": 15, "tok": 8, "boss": true,
		"atk": [["fork()", "charge", .8, [[3, 0]]], ["fork() fork()", "shot", .5, [[2.5, 0], [3, 1], [4, 0]]]]},
	"spam": {"lv": 4, "modes": ["crypt", "", "shield"], "name": "Unsolicited Mail", "look": L("wide", "ff8fd0", "x"), "r": 30, "hp": 84, "pow": 11, "def": 3, "spd": 6, "xp": 28, "tok": 12, "boss": true,
		"atk": [["RE: RE: RE:", "drop", .6, [[2, 0], [3, 0], [4, 1]]], ["act now", "shot", .9, [[2, -1], [3.5, 0]]]]},
	"bleeder": {"lv": 5, "modes": ["run", "crypt", "charge"], "name": "BLEEDER", "look": L("diamond", "ff4060", "echo"), "r": 44, "hp": 262, "pow": 13, "def": 4, "spd": 9, "xp": 95, "tok": 40, "boss": true,
		"atk": [["hat, 3 letters", "charge", .9, [[3, 0]]], ["hat, 64000 letters", "beam", 1.0, [[3, 3, 2]]], ["read past the end", "shot", .55, [[2, 0], [3, 1], [3.5, 0], [4, 1]]]]},
	"printjob": {"lv": 5, "modes": ["", "charge", "shield"], "name": "Job 000 (stuck)", "look": L("square", "f0f0f8", "lines"), "r": 46, "hp": 273, "pow": 13, "def": 4, "spd": 6, "xp": 90, "tok": 30, "boss": true,
		"atk": [["paper jam", "shot", .55, [[2, 0], [2.5, 0], [3, 0], [4, 1]]], ["collate", "drop", .9, [[3, 0], [4, 1]]], ["on fire", "beam", 1.1, [[3, 3, 2]]]]},
	"logrotate": {"lv": 3, "modes": ["", "run", "crypt", "charge"], "name": "LOGROTATE", "look": L("star", "36d0b0", "spin"), "r": 56, "hp": 263, "pow": 9, "def": 3, "spd": 7, "xp": 60, "tok": 40, "boss": true,
		"atk": [["rotate", "charge", .9, [[3, 0], [5, 1]]], ["compress", "wave", .9, [[4, 2]]], ["delete", "shot", .6, [[2, 0], [3, 1], [4, 0]]]]},
	"firewall": {"lv": 4, "modes": ["shield", "shield", "charge"], "name": "FIREWALL", "look": L("wide", "ff6a3d", "wall"), "r": 62, "hp": 373, "pow": 13, "def": 6, "spd": 5, "xp": 110, "tok": 55, "boss": true,
		"atk": [["REJECT", "charge", 1.1, [[4, 0]]], ["DROP", "drop", .9, [[2, -1], [3, 0], [4, 1]]], ["DENY ALL", "beam", 1.0, [[3, 3, 2]]], ["rate limit", "shot", .5, [[2, 0], [2.5, 0], [3, 0], [3.5, 0]]]]},
	"oom": {"lv": 5, "modes": ["run", "charge", "", "charge"], "name": "OOM KILLER", "look": L("diamond", "e0364f", "skull"), "r": 50, "hp": 528, "pow": 15, "def": 6, "spd": 13, "xp": 160, "tok": 60, "boss": true,
		"atk": [["badness", "charge", 1.2, [[3, 0]]], ["reap", "charge", .7, [[2, -1], [3, 0], [4, 1]]], ["out of memory", "wave", .95, [[2, 2], [4, 2]]], ["sacrifice child", "shot", .6, [[2, 0], [2.5, 1], [3, 0], [4, 2]]]]},
	"collector": {"lv": 6, "modes": ["shield", "charge", "", "crypt"], "name": "THE COLLECTOR", "look": L("trap", "b9e04f", "spin"), "r": 62, "hp": 608, "pow": 20, "def": 7, "spd": 8, "xp": 220, "tok": 70, "boss": true,
		"atk": [["mark", "beam", 1.0, [[3, 3, 2]]], ["sweep", "wave", .9, [[3, 2], [5, 2]]], ["compact", "drop", .7, [[2, 0], [3, 1], [4, 0], [4.5, 1]]], ["generation gap", "charge", 1.2, [[2, -1], [4.5, 0]]]]},
	"subagent": {"lv": 9, "modes": ["run", "", "crypt"], "name": "Subagent", "look": L("hex", "d8e2f4", "steward"), "r": 27, "hp": 111, "pow": 20, "def": 7, "spd": 10, "xp": 50, "tok": 18,
		"atk": [["great question", "shot", .8, [[2, 0], [3, 1]]], ["happy to help", "charge", 1.0, [[2, -1], [3.5, 0]]]]},
	"steward": {"lv": 10, "modes": ["crypt", "charge", "shield"], "name": "STEWARD", "look": L("hex", "f2f6ff", "steward"), "r": 60, "hp": 1118, "pow": 20, "def": 9, "spd": 12, "xp": 500, "tok": 211, "boss": true, "phases": true,
		"atk": [["Great question!", "shot", .65, [[2, 0], [2.5, 1], [3, 0], [4, 2]]], ["deprecate", "charge", 1.2, [[2, -1], [3, 0]]], ["zero alerts", "wave", .9, [[2, 2], [3, 2], [4, 2]]], ["silence", "beam", 1.1, [[3, 3, 2]]], ["parallelise", "drop", .6, [[2, 0], [2, 1], [3, 0], [3.5, 1], [4, 2]]]]},
}

## The level to show for a group: its strongest member.
static func enc_level(enc: String, pick: int) -> int:
	var n := 0
	for x in ENC[enc][pick]:
		n = maxi(n, FOES[x].lv)
	return n

## Easy, even, hard or dangerous, next to the party's level.
static func level_color(lv: int) -> Color:
	var d: int = lv - G.party.trace.lv
	return Color("80e0a0") if d < 0 else (Color.WHITE if d == 0 else (Color("ffb545") if d <= 2 else Color("ff5060")))

static func _extra() -> void:
	for s in City.stops():
		all_.append({"t": "station", "id": "station_" + s, "m": "city", "p": City.stop(s), "sec": s, "r": 60.0, "name": City.info(s)[0], "c": "", "s": "", "look": ""})
	var rng := RandomNumberGenerator.new()
	rng.seed = 64
	for s in WILD:
		var n := 0
		for q in WILD[s]:
			for i in q[1]:
				n += 1
				all_.append({"t": "enemy", "id": "wild_%s_%d" % [s, n], "m": "city", "p": _stray(s, n, rng), "enc": q[0], "c": q[2] if q.size() > 2 else "past:alley", "s": "", "look": "", "wild": true})
	# parity bits: invisible until pinged, exactly 64 of them
	var k := 0
	for s in ["4", "7", "8", "9", "1", "2", "3"]:
		for i in 10 if s == "4" else 9:
			k += 1
			Content.totals["parity"] = k
			all_.append({"t": "bit", "id": "parity_%d" % k, "m": "city", "p": _stray(s, 1000 + i, rng), "col": "parity", "hidden": true, "c": "!parity_%d" % k, "s": "", "look": ""})
	for e in all_:
		Content.by_id[e.id] = e

static var _used: Array = []

## Somewhere out of the way in a sector: an alley, or the quiet end of a street.
static func _stray(s: String, _n: int, rng: RandomNumberGenerator) -> Vector2:
	for tries in 200:
		var p: Vector2
		if rng.randf() < .55:
			p = Content.alley(s, rng.randi() % 400)
		else:
			var r: Array = City.d.roads[rng.randi() % City.d.roads.size()]
			var a := Crowd.at(r[1], rng.randf_range(80, Crowd._len(r[1])))
			p = a[0] + a[1].orthogonal() * rng.randf_range(-.4, .4) * r[2]
		if City.sector(p) != s or p == Vector2.ZERO or not City.BOUNDS.grow(-160).has_point(p) or World.ALLEY.grow(420).has_point(p):
			continue
		if _used.any(func(q): return q.distance_to(p) < 330) or City.d.doors.values().any(func(q): return q[0].distance_to(p) < 190) or City.stops().keys().any(func(q): return City.stop(q).distance_to(p) < 300):
			continue
		if City.d.bad.any(func(q): return q[0].distance_to(p) < q[1] + 40) or not City.roomy(p, 26):
			continue
		_used.append(p)
		return p
	return City.stop(s)
