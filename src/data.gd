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
	"enterprise": ["--enterprise", "Attack +10%, defence +4. The licence says ACME."],
	"trap": ["--trap", "States you break stay open one turn longer."],
}

## name, things, flags with their price
## Bought for good, for everybody in the party: [name, what it does, first price, {stat: how much}, how often]
const UPGRADES := {
	"ram": ["More RAM", "+10 max HP for both of you. For good.", 240, {"mhp": 10}, 6],
	"core": ["Another core", "+2 power for both of you. For good.", 320, {"pow": 2}, 5],
	"sink": ["Heat sink", "+2 defence for both of you. For good.", 280, {"def": 2}, 5],
	"bus": ["Wider bus", "+4 max cycles for both of you. For good.", 260, {"mcyc": 4}, 5],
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
	"hatter": ["UNDER THE COUNTER", ["hotfix", "java", "rollback"], [["dryrun", 140], ["enterprise", 9000]]],
	"screws": ["NUTS & VOLTS", ["hotfix", "servicepack", "java", "overclock"], [["force", 210]]],
	"bait": ["THE SWITCH", ["hotfix", "servicepack", "java", "rollback"], [["recursive", 260]]],
	"pies": ["HOT FIX PIES", ["hotfix", "servicepack", "doublejava"], [["retry", 380]]],
	"rethreads": ["OFF A LORRY", ["hotfix", "servicepack", "java", "rollback"], []],
	"services": ["SERVICES", ["hotfix", "servicepack", "java", "doublejava"], []],
	"hoodies": ["GREY, DARKER GREY", ["servicepack", "lts", "doublejava", "overclock"], [["async", 420]]],
	"ices": ["ICES", ["servicepack", "lts", "patchset", "doublejava"], []],
	"bespoke": ["BESPOKE", ["lts", "patchset", "doublejava", "rollback", "overclock"], [["mirror", 820]]],
	"allowlist": ["THE ALLOW LIST", ["lts", "patchset", "doublejava", "rollback", "overclock"], [["werror", 900]], ["ram", "core", "sink", "bus"]],
	# in every block (0.9.3)
	"xsemicolon": ["THE SEMICOLON", ["hotfix", "java", "servicepack"], []],
	"xoffbyonesho": ["OFF BY ONE", ["hotfix", "java"], []],
	"xretry": ["THE RETRY", ["java", "doublejava", "hotfix"], []],
	"xhashbrowns": ["HASH BROWNS", ["hotfix", "servicepack", "java"], []],
	"xflakys": ["FLAKY'S", ["hotfix", "servicepack", "java"], []],
	"xcanteenb": ["CANTEEN B", ["servicepack", "java", "hotfix"], []],
	"xport0": ["PORT 0", ["servicepack", "java", "rollback"], []],
	"xbackbonesmo": ["SMOKEHOUSE", ["servicepack", "lts", "java"], []],
	"xbarnacle": ["THE BARNACLE", ["servicepack", "doublejava", "rollback"], []],
	"xswapshop": ["SWAP SHOP", ["servicepack", "java", "rollback"], []],
	"xsecondhandf": ["SECOND HAND", ["lts", "servicepack", "overclock"], []],
	"xdrippingtap": ["THE DRIPPING TAP", ["servicepack", "doublejava", "java"], []],
	"xserverless": ["SERVERLESS", ["lts", "doublejava", "patchset"], []],
	"xmarketplace": ["THE MARKETPLACE", ["lts", "patchset", "rollback", "overclock"], []],
	"xhoneypot": ["THE HONEY POT", ["lts", "servicepack", "doublejava"], []],
	"xyachtrelati": ["YACHTS & SUNDRIES", ["lts", "patchset", "doublejava", "overclock"], []],
	"xteaat9999": ["TEA AT FOUR", ["patchset", "doublejava", "lts"], []],
	"xgenerichats": ["HATS OF T", ["lts", "rollback", "overclock"], []],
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
	for s in WILD:
		var n := 0
		for q in WILD[s]:
			for i in q[1]:
				n += 1
				all_.append({"t": "enemy", "id": "wild_%s_%d" % [s, n], "m": "city", "p": _stray(s, n), "enc": q[0], "c": q[2] if q.size() > 2 else "past:alley", "s": "", "look": "", "wild": true})
	# parity bits: invisible until pinged, exactly 64 of them
	var k := 0
	for s in ["4", "7", "8", "9", "1", "2", "3"]:
		for i in 10 if s == "4" else 9:
			k += 1
			Content.totals["parity"] = k
			all_.append({"t": "bit", "id": "parity_%d" % k, "m": "city", "p": _stray(s, i + 1, "bits"), "col": "parity", "hidden": true, "c": "!parity_%d" % k, "s": "", "look": ""})
	for e in all_:
		Content.by_id[e.id] = e

## Somewhere out of the way in a sector: an alley, or the quiet end of a street.
static func _stray(s: String, n: int, what := "wild") -> Vector2:
	City.read_street()
	var a: Array = City.street.get(what, {}).get(s, [])
	return a[n - 1] if n <= a.size() else City.stop(s)
