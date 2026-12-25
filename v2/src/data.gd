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

## What healing things give back: HP, Cycles, and whether both partners get it.
const HEALS := {"hotfix": [30, 0, false], "servicepack": [80, 0, false], "lts": [200, 0, false], "patchset": [110, 0, true], "java": [0, 14, false], "doublejava": [0, 40, false]}

const ITEMS := {
	"hotfix": ["Hotfix", "Restores 30 HP. Nobody reviewed it.", 10],
	"servicepack": ["Service Pack", "Restores 80 HP. Takes itself seriously.", 26],
	"lts": ["LTS Release", "Restores 200 HP. Supported until somebody forgets.", 60],
	"patchset": ["Patch Set", "Restores 110 HP to both of you. 1 of 47.", 70],
	"java": ["Java", "Restores 14 Cycles. Verbose, but it works.", 8],
	"doublejava": ["Double Java", "Restores 40 Cycles. AbstractCoffeeFactoryBean.", 24],
	"rollback": ["Rollback", "Brings a crashed partner back with half HP.", 30],
	"overclock": ["Overclock", "Attack up for three turns. Voids warranty.", 24],
	"duck": ["Rubber duck", "Explain your problem to it. It listens.", 0],
	"letter": ["TCP's letter", "For POSTMASTER at /var/mail.", 0],
	"badge": ["Inspector's badge", "ASSERT, Safety. The pin is bent.", 0],
	"lanyard": ["Lanyard", "Opens doors, mostly in people.", 0],
	"seedling": ["Seedling", "A very small tree. Two leaves, both labelled.", 0],
	"wrench": ["Merge wrench", "Fits both sides of most arguments.", 0],
	"photo": ["Old photograph", "Four people in front of a house. One of them is small and blue.", 0],
	"cookie": ["Fortune cookie", "It says: \"You will be tracked.\"", 0],
	"fuse": ["Fuse", "Third rail, ninety amps.", 0],
	"disk": ["Boot floppy", "Label: DO NOT LOSE. Found under a cushion.", 0],
	"symtab": ["The symbol table", "Everybody's name, and where they live.", 0],
	"stamp": ["Rubber stamp", "APPROVED. The ink is still good.", 0],
	"parcel": ["Parcel", "Signature required. It ticks, politely.", 0],
	"soup": ["Cup of /dev/zero", "Soup. There is nothing in it. It's warm.", 0],
}

const FLAGS := {
	"polite": ["--priority", "PRI +8: more critical hits, better prices."],
	"strict": ["--strict", "Defence +3, and more as you level."],
	"force": ["--force", "Attack +25%, defence -25%."],
	"async": ["--async", "Speed +5: act sooner, build the clock bonus faster."],
	"verbose": ["--verbose", "Timing windows are a quarter wider."],
	"dryrun": ["--dry-run", "The first missed block of each battle costs nothing."],
	"recursive": ["--recursive", "PING echoes one more time."],
	"cache": ["--cache", "Pipes cost two fewer Cycles."],
	"watch": ["--watch", "Recover a little HP at the start of each turn."],
	"sudo": ["--sudo", "Attack +12% on everything. It does not ask twice."],
	"debug": ["--debug", "A quarter more experience from fights."],
	"greedy": ["--greedy", "Half as many tokens again from fights."],
	"quiet": ["--quiet", "Trouble in the streets notices you much later."],
	"keepalive": ["--keep-alive", "Once per battle, a hit that would crash you leaves 1 HP."],
	"compress": ["--compress", "Items heal half as much again."],
	"parallel": ["--parallel", "Pipes hit a fifth harder."],
	"lockfile": ["--lockfile", "Nobody can drain your Cycles or slow you down."],
	"mirror": ["--mirror", "Counters hit twice as hard."],
	"warm": ["--warm-start", "Every battle starts with the clock at x1.20."],
	"werror": ["--Werror", "Critical hits do much more damage."],
	"background": ["--background", "Recover 2 Cycles at the start of each turn."],
	"noroot": ["--no-preserve-root", "Attack +45%, but blocks only stop half."],
	"retry": ["--retry", "The first missed attack tap of each battle counts as good."],
	"trap": ["--trap", "States you break stay open one turn longer."],
}

## name, things, flags with their price
## Bought for good, for everybody in the party: [name, what it does, first price, {stat: how much}, how often]
const UPGRADES := {
	"ram": ["More RAM", "+10 max HP for both of you. For good.", 240, {"mhp": 10}, 5],
	"core": ["Another core", "+2 power for both of you. For good.", 320, {"pow": 2}, 4],
	"sink": ["Heat sink", "+2 defence for both of you. For good.", 280, {"def": 2}, 4],
	"bus": ["Wider bus", "+4 max cycles for both of you. For good.", 260, {"mcyc": 4}, 4],
}
const SHOPS := {
	"apt": ["APT", ["hotfix", "servicepack", "java", "rollback", "overclock"], [["debug", 90]]],
	"pawn": ["PAWN", ["hotfix", "java", "rollback"], [["greedy", 160], ["quiet", 120]]],
	"market": ["PIPE MARKET", ["hotfix", "java", "overclock"], []],
	"canteen": ["CANTEEN", ["hotfix", "servicepack", "java"], []],
	"artifacts": ["ARTIFACT STORE", ["servicepack", "java", "rollback", "overclock"], [["compress", 220]], ["ram", "sink"]],
	"chandler": ["CHANDLER", ["servicepack", "java", "doublejava", "rollback", "overclock"], [["lockfile", 260]], ["ram", "core"]],
	"saas": ["EVERYTHING AS A SERVICE", ["servicepack", "lts", "patchset", "doublejava", "rollback", "overclock"], [["warm", 480], ["parallel", 520]], ["ram", "core", "sink", "bus"]],
	"ranger": ["RANGER", ["servicepack", "lts", "doublejava", "rollback"], [["background", 560]], ["ram", "sink", "bus"]],
	"allowlist": ["THE ALLOW LIST", ["lts", "patchset", "doublejava", "rollback", "overclock"], [["werror", 900]], ["ram", "core", "sink", "bus"]],
}

## What waits in the streets of each sector: [encounter, how many, when]
static var WILD: Dictionary:
	get:
		Foes.read()
		return Foes.wild
static var ENC: Dictionary:
	get:
		Foes.read()
		return Foes.enc
static var BOSSES: Dictionary:
	get:
		Foes.read()
		return Foes.bosses
static var FOES: Dictionary:
	get:
		Foes.read()
		return Foes.foes

static var all_: Array = []

## Everything that stands anywhere, from the content files, plus stations, stray trouble and parity bits.
static func entities() -> Array:
	Content.read()
	if all_.is_empty():
		all_ = Content.ents.duplicate()
		_extra()
	return all_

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
		if City.d.bad.any(func(q): return q[0].distance_to(p) < q[1] + 40) or City.shut(p) or not City.roomy(p, 26):
			continue
		_used.append(p)
		return p
	return City.stop(s)
