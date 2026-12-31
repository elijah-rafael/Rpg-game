extends Node
## Global game state: story progress, party, inventory, settings, saving.

signal changed

const SAVE := "user://save.json"
const CONF := "user://settings.json"
const PING_RANGE := 280.0
const START := Vector2(450, 1890)

var stage := 0
var flags := {}
var items := {}
var clues: Array = []
var flag_gear := []        # owned command-line flags
var equipped := []         # up to 2 (3 after level 6)
var tokens := 40
var party := {}
var has_temp := false
var map := "city"
var pos := Vector2.ZERO
var playtime := 0.0
const BITS := 20
var bits := 0              # parity bits found, lifetime
var beaten := {}
var follow := "main"       # the case the arrow points to
var case_order := []       # side cases, last one to move at the end
var case_seen := {}        # case -> how far it was when you last read it
var case_at := {}          # case -> how far it was when last checked (not saved)
var settings := {"music": 0.8, "sfx": 0.8, "cues": true, "offset": 0.03, "shake": true, "assist": false}
var testing := false       # set by the automated playthrough
var main
var font: Font
var bold: Font
var disp: Font
var glow: Texture2D

func _ready() -> void:
	font = load("res://assets/fonts/mono.woff2")
	bold = load("res://assets/fonts/mono_bold.woff2")
	disp = load("res://assets/fonts/display.woff2")
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.18, 0.45, 0.75, 1.0])
	gr.colors = PackedColorArray([Color(1,1,1,1), Color(1,1,1,.55), Color(1,1,1,.17), Color(1,1,1,.035), Color(1,1,1,0)])
	var gt := GradientTexture2D.new()
	gt.gradient = gr
	gt.width = 128
	gt.height = 128
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(.5, .5)
	gt.fill_to = Vector2(1, .5)
	glow = gt
	reset()
	if FileAccess.file_exists(CONF):
		var d = JSON.parse_string(FileAccess.get_file_as_string(CONF))
		if d is Dictionary:
			for k in d:
				if settings.has(k) and typeof(d[k]) == typeof(settings[k]):
					settings[k] = d[k] if d[k] is bool else clampf(d[k], -.05 if k == "offset" else 0.0, .2 if k == "offset" else 1.0)

func save_settings() -> void:
	var f := FileAccess.open(CONF, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(settings))

func reset() -> void:
	stage = 0
	flags = {}
	items = {"hotfix": 3, "java": 1}
	clues = []
	flag_gear = []
	equipped = []
	tokens = 40
	has_temp = false
	playtime = 0.0
	bits = 0
	beaten = {}
	follow = "main"
	case_order = []
	case_seen = {}
	case_at = {}
	map = "city"
	pos = START
	party = {
		"trace": {"name": "TRACE", "lv": 1, "xp": 0, "hp": 32, "mhp": 32, "cyc": 12, "mcyc": 12, "pow": 7, "def": 4, "spd": 8, "nice": 5},
		"temp": {"name": "TEMP", "lv": 2, "xp": 0, "hp": 30, "mhp": 30, "cyc": 16, "mcyc": 16, "pow": 8, "def": 3, "spd": 7, "nice": 8},
	}

func who() -> Array:
	return ["trace", "temp"] if has_temp else ["trace"]

func gear(id: String) -> bool:
	return equipped.has(id)

func slots() -> int:
	return 3 if party.trace.lv >= 6 else 2

func stat(p: String, s: String) -> int:
	var v: int = party[p][s]
	match s:
		"pow":
			if gear("force"): v = int(ceil(v * 1.25))
		"def":
			if gear("force"): v = int(v * .75)
			if gear("strict"): v += 3
		"spd":
			if gear("async"): v += 5
		"nice":
			if gear("polite"): v += 8
	return v

func add_item(id: String, n := 1) -> void:
	items[id] = int(items.get(id, 0)) + n
	if items[id] <= 0:
		items.erase(id)
	changed.emit()

func count(id: String) -> int:
	return int(items.get(id, 0))

func heal_all() -> void:
	for p in party:
		party[p].hp = party[p].mhp
		party[p].cyc = party[p].mcyc
	changed.emit()

func price(p: int) -> int:
	return maxi(1, int(round(p * (1.0 - clampf(stat("trace", "nice") * .008, 0, .35)))))

func xp_next(lv: int) -> int:
	return int(14 * pow(lv, 1.55)) + 6

## Conditions: space separated, all must hold. "s>=3 s<6 flag !flag item:duck"
func cond(c: String) -> bool:
	if c == "":
		return true
	for t in c.split(" ", false):
		var ok := false
		if t.begins_with("s>="): ok = stage >= int(t.substr(3))
		elif t.begins_with("s<="): ok = stage <= int(t.substr(3))
		elif t.begins_with("s<"): ok = stage < int(t.substr(2))
		elif t.begins_with("s>"): ok = stage > int(t.substr(2))
		elif t.begins_with("s="): ok = stage == int(t.substr(2))
		elif t.begins_with("item:"): ok = count(t.substr(5)) > 0
		elif t.begins_with("bits>="): ok = bits >= int(t.substr(6))
		elif t.begins_with("tokens>="): ok = tokens >= int(t.substr(8))
		elif t == "temp": ok = has_temp
		elif t == "!temp": ok = not has_temp
		elif t.begins_with("!"): ok = not cond(t.substr(1))
		else: ok = flags.has(t)
		if not ok:
			return false
	return true

func has_save() -> bool:
	return FileAccess.file_exists(SAVE)

## Does the saved game have TEMP in it? For the title screen, before anything is loaded.
func saved_partner() -> bool:
	if not has_save():
		return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	return d is Dictionary and is_same(d.get("has_temp"), true)

func save_game() -> void:
	var d := {"v": 2, "stage": stage, "flags": flags, "items": items, "clues": clues, "flag_gear": flag_gear,
		"equipped": equipped, "tokens": tokens, "party": party, "has_temp": has_temp, "map": map,
		"x": pos.x, "y": pos.y, "playtime": playtime, "bits": bits, "beaten": beaten,
		"follow": follow, "case_order": case_order, "case_seen": case_seen}
	# write then swap, so a crash mid-write never eats the only save
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(d))
	f.close()
	DirAccess.rename_absolute(SAVE + ".tmp", SAVE)

## What a part of a saved game is replaced with if it is missing or broken.
const PARTS := {"v": 2.0, "flags": {}, "items": {}, "clues": [], "flag_gear": [], "equipped": [], "tokens": 0.0, "has_temp": false, "map": "",
	"x": 0.0, "y": 0.0, "playtime": 0.0, "bits": 0.0, "beaten": {}, "follow": "main", "case_order": [], "case_seen": {}}

func load_game() -> bool:
	if not has_save():
		return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if not d is Dictionary or not d.get("party") is Dictionary or not d.party.get("trace") is Dictionary or not d.get("stage") is float:
		return false
	reset()
	for k in PARTS:
		if typeof(d.get(k)) != typeof(PARTS[k]):
			d[k] = PARTS[k].duplicate() if PARTS[k] is Dictionary or PARTS[k] is Array else PARTS[k]
			if k in ["x", "y"]: d.map = ""
	if d.map != "city" and not Maps.ALL.has(d.map):
		d.map = "office"          # a place that is gone, or a save that has lost it
		d.x = Maps.marker("office", "@").x
		d.y = Maps.marker("office", "@").y
	stage = clampi(int(d.stage), 0, 13)
	flags = d.flags
	clues = d.clues.filter(func(c): return Data.CLUES.has(c))
	flag_gear = d.flag_gear.filter(func(f): return Data.FLAGS.has(f))
	equipped = d.equipped.filter(func(f): return flag_gear.has(f)).slice(0, 3)
	tokens = int(d.tokens)
	has_temp = d.has_temp
	map = d.map
	pos = Vector2(d.x, d.y)
	if int(d.v) < 2 and map != "city":
		# 1.0 had wide rooms; the tall ones have different walls, so start at the door
		pos = Maps.marker(map, "@")
	if stage == 0 and (map != "city" or not World.ALLEY.has_point(pos)):
		# older versions let you wander off before the first case was done
		map = "city"
		pos = START
	playtime = d.playtime
	bits = mini(BITS, int(d.bits))   # there were 25 of them once
	beaten = d.beaten
	items = {}
	for k in d.items:
		if Data.ITEMS.has(k) and d.items[k] is float and d.items[k] >= 1:
			items[k] = int(d.items[k])
	for p in party:
		var q = d.party.get(p)
		if q is Dictionary:
			for k in party[p]:
				if q.get(k) is String and k == "name": party[p][k] = q[k]
				elif q.get(k) is float: party[p][k] = maxi(0, int(q[k]))
			party[p].hp = clampi(party[p].hp, 1, maxi(1, party[p].mhp))
	follow = d.get("follow", "main")
	case_order = d.get("case_order", [])
	case_seen = d.get("case_seen", {})
	Cases.check(true)
	return true
