extends Node
## Global game state: story progress, party, inventory, settings, saving.

signal changed

const SAVE := "user://save.json"
const CONF := "user://settings.json"
const PING_RANGE := 280.0
const TOP := 30            # nobody goes past this level
const START := Vector2(1362, 5270)          # out of reach of everybody, so that no bubble shows before the first step

var step := 0               # which step of the main case we are on
var vars := {}             # counters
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
var beaten := {}
var follow_main := true    # does an arrow point to the main case?
var follow := ""           # and to at most one other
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
	# letters of other languages: ć, č, ž and so on
	font.fallbacks = [load("res://assets/fonts/mono_ext.woff2")]
	bold.fallbacks = [load("res://assets/fonts/mono_bold_ext.woff2")]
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
	if _put(CONF + ".tmp", JSON.stringify(settings)):
		DirAccess.rename_absolute(CONF + ".tmp", CONF)

## Writes a file and reads it back: on a full phone the engine says that all went well and leaves an empty file behind.
func _put(path: String, text: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()
	return FileAccess.get_file_as_string(path) == text

func reset() -> void:
	step = 0
	vars = {}
	flags = {}
	items = {"hotfix": 3, "java": 1}
	clues = []
	flag_gear = []
	equipped = []
	tokens = 40
	has_temp = false
	playtime = 0.0
	beaten = {}
	follow = ""
	follow_main = true
	case_order = []
	case_seen = {}
	case_at = {}
	map = "city"
	pos = START
	party = {
		"trace": {"name": "TRACE", "lv": 1, "xp": 0, "hp": 32, "mhp": 32, "cyc": 12, "mcyc": 12, "pow": 7, "def": 4, "spd": 8, "nice": 5},
		"temp": {"name": "TEMP", "lv": 1, "xp": 0, "hp": 25, "mhp": 25, "cyc": 13, "mcyc": 13, "pow": 6, "def": 2, "spd": 6, "nice": 7},
	}

func who() -> Array:
	return ["trace", "temp"] if has_temp else ["trace"]

## How badly somebody is doing: 0 well enough, 1 at half their health or less, 2 at a quarter or less.
func hurt(p: String) -> int:
	var d: Dictionary = party[p]
	return 2 if d.hp * 4 <= d.mhp else (1 if d.hp * 2 <= d.mhp else 0)

## The same by the name people see. Only the two heroes are ever hurt outside a fight.
func hurt_look(who_: String) -> int:
	for p in who():
		if party[p].name == who_:
			return hurt(p)
	return 0

func gear(id: String) -> bool:
	return equipped.has(id)

func slots() -> int:
	return 2 + int(party.trace.lv >= 6) + int(party.trace.lv >= 15) + int(party.trace.lv >= 24)

func stat(p: String, s: String) -> int:
	var v: int = party[p][s]
	match s:
		"pow":
			if gear("force"): v = int(ceil(v * 1.25))
			if gear("noroot"): v = int(ceil(v * 1.45))
		"def":
			if gear("force"): v = int(v * .75)
			if gear("strict"): v += 3 + party[p].lv / 4
			if gear("enterprise"): v += 4
		"spd":
			if gear("async"): v += 5
		"nice":
			if gear("polite"): v += 8
	return v

## What one healing item is worth now.
func heals(id: String) -> Array:
	var h: Array = Data.HEALS[id].duplicate()
	if gear("compress"):
		h[0] = h[0] * 3 / 2
		h[1] = h[1] * 3 / 2
	return h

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

## The next one of these costs more than the last.
func upgrade_price(id: String) -> int:
	return price(int(Data.UPGRADES[id][2] * (1 + n("up_" + id))))

func upgrade(id: String) -> void:
	vars["up_" + id] = n("up_" + id) + 1
	var gain: Dictionary = Data.UPGRADES[id][3]
	for p in party:
		for k in gain:
			party[p][k] += gain[k]

func xp_next(lv: int) -> int:
	# the first one takes about three fights: with less, a clean win in the opening alley was a level on the spot
	return 36 if lv < 2 else int(14 * pow(lv, 1.55)) + 6

## The level somebody usually has at the end of each chapter.
const EXPECT := [2, 4, 7, 9, 12, 14, 17, 20, 22, 24, 27, 29, 30]

func pace() -> float:
	return clampf(1.0 + (EXPECT[clampi(ch() - 1, 0, 12)] - int(party.trace.lv)) * .35, .4, 1.9)

## Experience and levels are shared: TRACE's count, and TEMP has the same for as long as it is there.
## Returns how many levels that was.
func earn(xp: int) -> int:
	var d: Dictionary = party.trace
	var ups := 0
	if d.lv < TOP:
		d.xp += xp
	while d.lv < TOP and d.xp >= xp_next(d.lv):
		d.xp -= xp_next(d.lv)
		for p in who():
			grow(p)
		ups += 1
	if has_temp:
		# not level_with: that would hand back what the new level has just cost
		party.temp.xp = d.xp
	return ups

## Puts both on the same level and the same experience, up to whoever has more: when TEMP joins or comes back, and in
## games saved before 0.9.27, where each had their own.
func level_with() -> void:
	if not has_temp:
		return
	var a: Dictionary = party.trace
	var b: Dictionary = party.temp
	if b.lv > a.lv:
		a.xp = b.xp
	elif b.lv == a.lv:
		a.xp = maxi(a.xp, b.xp)
	while a.lv < b.lv:
		grow("trace")
	while b.lv < a.lv:
		grow("temp")
	b.xp = a.xp

func grow(p: String) -> void:
	var d: Dictionary = party[p]
	d.lv += 1
	var up := {"mhp": 6, "mcyc": 2, "pow": 2, "def": 1, "spd": 1, "nice": 1} if p == "trace" else {"mhp": 5, "mcyc": 3, "pow": 2, "def": 1, "spd": 1, "nice": 1}
	if d.lv > 12:
		# later on people get tougher rather than stronger
		up.mhp += 3
	for k in up:
		d[k] += up[k]
	d.hp = mini(d.mhp, d.hp + int(d.mhp * .4))
	d.cyc = mini(d.mcyc, d.cyc + int(d.mcyc * .4))

## The chapter we are in.
func ch() -> int:
	return Content.steps[mini(step, Content.steps.size() - 1)].ch if step < Content.steps.size() else 13

## A counter: from the story, or one of the built-in ones.
func n(k: String) -> int:
	match k:
		"tokens": return tokens
		"lv": return party.trace.lv
		"ch": return ch()
	return int(vars.get(k, 0))

## Conditions: space separated, all must hold. "flag !flag item:duck cats>=4 at:step from:step pre:step temp ch>=3"
func cond(c: String) -> bool:
	if c == "":
		return true
	for t in c.split(" ", false):
		var ok := false
		if t.begins_with("!"): ok = not cond(t.substr(1))
		elif ">=" in t: ok = n(t.get_slice(">=", 0)) >= int(t.get_slice(">=", 1))
		elif "<" in t: ok = n(t.get_slice("<", 0)) < int(t.get_slice("<", 1))
		elif t.begins_with("item:"): ok = count(t.substr(5)) > 0
		elif t.begins_with("clue:"): ok = clues.has(t.substr(5))
		elif t.begins_with("at:"): ok = step == Content.index_of(t.substr(3))
		elif t.begins_with("from:"): ok = step >= Content.index_of(t.substr(5))
		elif t.begins_with("pre:"): ok = step < Content.index_of(t.substr(4))
		elif t.begins_with("past:"): ok = step > Content.index_of(t.substr(5))
		elif t == "temp": ok = has_temp
		else: ok = flags.has(t)
		if not ok:
			return false
	return true

## Everything a conversation can change, to put it back when a fight in the middle of it is called off.
func snap() -> Dictionary:
	return {"step": step, "vars": vars.duplicate(), "flags": flags.duplicate(), "items": items.duplicate(), "clues": clues.duplicate(),
		"flag_gear": flag_gear.duplicate(), "equipped": equipped.duplicate(), "tokens": tokens, "party": party.duplicate(true), "has_temp": has_temp,
		"follow": follow, "follow_main": follow_main, "case_order": case_order.duplicate(), "case_at": case_at.duplicate()}

func unsnap(d: Dictionary) -> void:
	# what the player has been shown in the fight need not be shown again
	for f: String in flags:
		if f.begins_with("tut_") or f.begins_with("st_"):
			d.flags[f] = true
	for k in d:
		set(k, d[k])
	heal_all()

## What is in a saved game, and what a part that is missing or broken is replaced with.
const PARTS := {"vars": {}, "flags": {}, "items": {}, "clues": [], "flag_gear": [], "equipped": [], "tokens": 0.0, "has_temp": false, "map": "city",
	"x": 0.0, "y": 0.0, "playtime": 0.0, "beaten": {}}
## The same for what older versions did not write.
const LATER := {"v": 1.0, "follow": "", "follow_main": true, "case_order": [], "case_seen": {}}

## The saved game. If something is wrong with it, the one before it; if that is no better, what can be saved of either.
func _saved() -> Dictionary:
	var found := []
	for f in [SAVE, SAVE + ".bak"]:
		if FileAccess.file_exists(f):
			var js := JSON.new()
			if js.parse(FileAccess.get_file_as_string(f)) == OK and js.data is Dictionary and _playable(js.data):
				if _whole(js.data):
					return js.data
				found.append(js.data)
	return found[0] if not found.is_empty() else {}

## Without these two there is no telling where somebody was.
func _playable(d: Dictionary) -> bool:
	return d.get("step") is String and (d.step == "end" or Content.step_at.has(d.step)) and d.get("party") is Dictionary and d.party.get("trace") is Dictionary

func _whole(d: Dictionary) -> bool:
	for k in PARTS:
		if typeof(d.get(k)) != typeof(PARTS[k]):
			return false
	for k in LATER:
		if d.has(k) and typeof(d[k]) != typeof(LATER[k]):
			return false
	for p in party:
		if not d.party.get(p) is Dictionary:
			return false
		for k in party[p]:
			if typeof(d.party[p].get(k)) != (TYPE_STRING if k == "name" else TYPE_FLOAT):
				return false
	return d.map == "city" or Content.rooms.has(d.map)

func has_save() -> bool:
	return FileAccess.file_exists(SAVE) or FileAccess.file_exists(SAVE + ".bak")

## Does the saved game have TEMP in it? For the title screen, before anything is loaded.
func saved_partner() -> bool:
	return is_same(_saved().get("has_temp"), true)

func save_game() -> void:
	var fl := flags
	if main and main.world and not main.world.timers.is_empty():
		# what runs out in a minute is not worth remembering, and nothing would ever make it run out after a restart
		fl = flags.duplicate()
		for f in main.world.timers:
			fl.erase(f)
	var d := {"v": 2, "step": Content.steps[step].id if step < Content.steps.size() else "end", "vars": vars, "flags": fl, "items": items, "clues": clues, "flag_gear": flag_gear,
		"equipped": equipped, "tokens": tokens, "party": party, "has_temp": has_temp, "map": map,
		"x": pos.x, "y": pos.y, "playtime": playtime, "beaten": beaten,
		"follow": follow, "follow_main": follow_main, "case_order": case_order, "case_seen": case_seen}
	# write then swap, so a crash mid-write or a full phone never eats the only save
	if not _put(SAVE + ".tmp", JSON.stringify(d)):
		return
	if FileAccess.file_exists(SAVE):
		DirAccess.rename_absolute(SAVE, SAVE + ".bak")
	DirAccess.rename_absolute(SAVE + ".tmp", SAVE)

func load_game() -> bool:
	var d := _saved()
	if d.is_empty():
		return false
	reset()
	var lost: bool = not (d.get("map") is String and d.get("x") is float and d.get("y") is float)
	for q in [PARTS, LATER]:
		for k in q:
			if typeof(d.get(k)) != typeof(q[k]):
				d[k] = q[k].duplicate() if q[k] is Dictionary or q[k] is Array else q[k]
	step = Content.steps.size() if d.step == "end" else Content.index_of(d.step)
	for k in d.vars:
		if d.vars[k] is float:
			vars[k] = int(d.vars[k])
	flags = Content.rename(d.flags) if int(d.v) < 2 else d.flags
	Content.mend(flags)
	clues = d.clues.filter(func(c): return Content.clues.has(c))
	flag_gear = d.flag_gear.filter(func(f): return Data.FLAGS.has(f))
	tokens = maxi(0, int(d.tokens))
	has_temp = d.has_temp
	map = d.map
	pos = Vector2(d.x, d.y)
	if lost or not (City.BOUNDS.grow(250).has_point(pos) if map == "city" else Content.rooms.has(map)):
		# a place that is gone, or a save that has lost it: the office is always there
		map = "office"
		pos = Maps.marker("office", "@")
	if step == 0 and (map != "city" or not World.ALLEY.has_point(pos)):
		map = "city"
		pos = START
	playtime = d.playtime
	beaten = d.beaten
	items = {}
	for k in d.items:
		if Data.ITEMS.has(k) and d.items[k] is float and d.items[k] >= 1:
			items[k] = int(d.items[k])
	for p in party:
		var q = d.party.get(p)
		if not q is Dictionary:
			continue
		for k in party[p]:
			if k == "name":
				party[p].name = q.name if q.get("name") is String else party[p].name
			elif q.get(k) is float:
				party[p][k] = maxi(0, int(q[k]))
		party[p].lv = clampi(party[p].lv, 1, TOP)
		party[p].mhp = maxi(1, party[p].mhp)
		party[p].hp = clampi(party[p].hp, 1, party[p].mhp)
		party[p].cyc = clampi(party[p].cyc, 0, party[p].mcyc)
	equipped = d.equipped.filter(func(f): return flag_gear.has(f)).slice(0, slots())
	level_with()
	follow = d.follow if Content.cases.has(d.follow) else ""
	follow_main = d.follow_main
	case_order = d.case_order.filter(func(c): return Content.cases.has(c))
	case_seen = d.case_seen
	Cases.check(true)
	return true
