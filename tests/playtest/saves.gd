extends "res://tests/players.gd"
## Broken saves. Every one is put where the game keeps its save, the app is opened, and CONTINUE is tapped with a finger.
## Afterwards there has to be a game to play, or a plain message, never an error and never a black screen.
##   godot --headless --fixed-fps 60 --path . res://tests/playtest/saves.tscn -- SAVE.json [only a name]
## Also: the app being killed at every single point while it writes the save.

var good := ""
var fails := 0
var only := ""

func _ready() -> void:
	OS.add_logger(ears)
	args = Array(OS.get_cmdline_user_args())
	if args.is_empty(): args = ["res://tests/playtest/saves/a_32_plant.json"]
	good = FileAccess.get_file_as_string(args[0])
	if args.size() > 1: only = args[1]
	set_process(false)
	G.testing = true
	get_window().size = Vector2i(720, 1280)
	var d: Dictionary = JSON.parse_string(good)
	Content.read()
	var bad := {}
	for n in [0, 1, 40, good.length() / 3, good.length() / 2, good.length() - 1]: bad["cut off after %d" % n] = good.left(n)
	bad["zeros"] = "\u0001".repeat(300)
	bad["a list"] = "[1, 2, 3]"
	bad["an empty dictionary"] = "{}"
	bad["only a party"] = "{\"party\": {}}"
	bad["a party of nonsense"] = _with(d, {"party": {"trace": 5, "temp": null}})
	for k in d: bad["no " + k] = _without(d, k)
	for k in d: bad["null for " + k] = _with(d, {k: null})
	for k in d: bad["text for " + k] = _with(d, {k: "what"})
	for k in d: bad["a number for " + k] = _with(d, {k: -3})
	bad["a room that is gone"] = _with(d, {"map": "no_such_room"})
	bad["a step that is gone"] = _with(d, {"step": "no_such_step"})
	bad["an item that is gone"] = _with(d, {"items": {"hotfix": 2, "floppy9": 3}})
	bad["a flag that is gone"] = _with(d, {"flag_gear": ["force", "oldflag"], "equipped": ["oldflag", "force"]})
	bad["a clue that is gone"] = _with(d, {"clues": ["pid", "oldclue"]})
	bad["a case that is gone"] = _with(d, {"case_order": ["oldcase"], "follow": "oldcase", "case_seen": {"oldcase": "x"}})
	bad["far outside the map"] = _with(d, {"map": "city", "x": -90000, "y": 1e9})
	bad["a person with a level too many"] = _with(d, {"party": _party(d, {"lv": 77, "xp": -4})})
	bad["nobody has any health"] = _with(d, {"party": _party(d, {"hp": 0})})
	bad["too many flags on"] = _with(d, {"flag_gear": Data.FLAGS.keys(), "equipped": Data.FLAGS.keys()})
	if only == "":
		# at the very edge of the city: playtest 10836 stood at x 16000, and the save was taken for a lost one
		_clear()
		_write(G.SAVE, _with(d, {"map": "city", "x": City.BOUNDS.end.x, "y": 9607.0}))
		G.load_game()
		_say("a save at the eastern edge of the city", G.map, G.map == "city" and G.pos.x > 15000)
	var got := {}
	for k: String in bad:
		if only != "" and not only in k: continue
		_clear()
		_write(G.SAVE, bad[k])
		var r: String = await _app()
		got[r] = got.get(r, 0) + 1
		_say(k, r, r in ["plays", "says it is damaged", "no save, a new game is offered"])
		# with an older one beside it, that one has to be used when the newer can't be
		if r != "plays":
			_clear()
			_write(G.SAVE, bad[k])
			_write(G.SAVE + ".bak", good)
			r = await _app()
			_say(k + ", with an older save beside it", r, r == "plays")
	if only == "":
		# killed while saving: what lies there after every step of G.save_game
		var half := good.left(good.length() / 2)
		for st in [["the new one half written", {".tmp": half, "": good}], ["written, not swapped", {".tmp": good, "": good}], ["the old one moved away", {".tmp": good, ".bak": good}],
				["swapped", {"": good, ".bak": good}], ["first save ever, half written", {".tmp": half}], ["the only one is the older one", {".bak": good}]]:
			_clear()
			for f in st[1]: _write(G.SAVE + f, st[1][f])
			var r: String = await _app()
			_say("killed: " + st[0], r, r == "plays" or st[0].begins_with("first") and r.begins_with("no save"))
			if r == "plays":
				G.tokens = 4321
				G.save_game()
				G.reset()
				_say("   and it can be saved again", "", G.load_game() and G.tokens == 4321)
		# broken settings
		for s in ["", "{", "[]", "{\"music\": null, \"offset\": \"x\", \"cues\": 7, \"assist\": []}", "{\"music\": 99, \"sfx\": -4, \"offset\": 50}"]:
			_clear()
			_write(G.SAVE, good)
			_write(G.CONF, s)
			G.settings = {"music": 0.8, "sfx": 0.8, "cues": true, "offset": 0.03, "shake": true, "assist": false}
			G._ready()
			var r: String = await _app()
			var fine: bool = G.settings.music is float and G.settings.offset is float and G.settings.music <= 1 and G.settings.sfx >= 0 and absf(G.settings.offset) <= .2 and G.settings.cues is bool and G.settings.assist is bool
			_say("settings: '%s'" % s.left(40), "%s %s" % [r, "" if fine else str(G.settings)], r == "plays" and fine)
	_clear()
	print("SAVES TEST %s   %s" % ["ok" if fails == 0 else "%d problems" % fails, got])
	get_tree().quit(1 if fails else 0)

func _party(d: Dictionary, x: Dictionary) -> Dictionary:
	var p: Dictionary = d.party.duplicate(true)
	for k in p: p[k].merge(x, true)
	return p

func _with(d: Dictionary, x: Dictionary) -> String:
	var c := d.duplicate(true)
	c.merge(x, true)
	return JSON.stringify(c)

func _without(d: Dictionary, k: String) -> String:
	var c := d.duplicate(true)
	c.erase(k)
	return JSON.stringify(c)

func _write(f: String, s: String) -> void:
	var h := FileAccess.open(f, FileAccess.WRITE)
	h.store_string(s)
	h.close()

func _clear() -> void:
	for f in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(G.SAVE + f): DirAccess.remove_absolute(G.SAVE + f)

func _say(what: String, how: String, ok: bool) -> void:
	var errs: Array = ears.heard.filter(func(e): return not "Parse JSON failed" in e)
	ears.heard.clear()
	if not ok or not errs.is_empty():
		fails += 1
		print("FAIL %s: %s  %s" % [what, how, errs.slice(0, 2)])
	else: print("ok   %s: %s" % [what, how])

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _find_btn(m: String, arg) -> bool:
	for h in M.screens.hits:
		if h[1].is_valid() and str(h[1].get_method()) == m and h[1].get_bound_arguments() == [arg]:
			for on in [true, false]:
				var e := InputEventScreenTouch.new()
				e.pressed = on
				e.position = get_viewport().get_screen_transform() * h[0].get_center()
				Input.parse_input_event(e)
				await _frames(2)
			return true
	return false

func _app() -> String:
	M = load("res://main.tscn").instantiate()
	add_child(M)
	M.set_meta("look", true)
	G.reset()
	M.title()
	await _frames(260)
	var out := "nothing happens"
	if not await _find_btn("out", "continue"): out = "no save, a new game is offered"
	else:
		await _frames(130)
		if M.screens.visible and M.screens.mode == "confirm": out = "says it is damaged"
		elif M.world and M.fader.color.a < .05:
			out = "plays"
			# a step in some direction, and the case file, page by page
			var p: Vector2 = M.world.player.position
			if not M.world.walkable(p, 10): out = "stands in a wall at %s in %s" % [p, M.world.id]
			M.open_menu()
			await _frames(5)
			for tb in ["case", "party", "flags", "items", "map", "set"]:
				if M.menu:
					M.menu.tab = tb
					await _frames(3)
			if M.menu: M.menu.close()
			await _frames(3)
			G.save_game()
			for q in G.who():
				if G.party[q].hp <= 0: out = "plays, but %s has no health" % q
			if G.equipped.size() > G.slots(): out = "plays with too many flags on"
	remove_child(M)
	M.queue_free()
	await _frames(2)
	return out
