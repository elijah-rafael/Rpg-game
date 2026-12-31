extends "res://tests/players.gd"
## Rules that must always hold and that a bot walking by does not notice when they are broken: what a new level gives, how
## many flags go on, silence when the sound is off, where the train stops, what a save remembers, buttons on every shape of
## screen, and nothing left behind by a fight.
##   godot --headless --fixed-fps 60 --path . res://tests/playtest/rules.tscn

const SHAPES := [Vector2i(480, 800), Vector2i(720, 960), Vector2i(720, 1280), Vector2i(1080, 2400), Vector2i(1080, 2640), Vector2i(1536, 2048), Vector2i(1812, 2176)]
## [HP, cycles, POW, DEF, SPD, PRI] at levels 1, 12, 20 and 30, written down once from the version before the first stress test.
const GROWN := {"trace": {}, "temp": {}}
var fails := 0

func _ready() -> void:
	OS.add_logger(ears)
	set_process(false)
	G.testing = true
	get_window().size = Vector2i(720, 1280)
	M = load("res://main.tscn").instantiate()
	add_child(M)
	M.set_meta("look", true)
	Content.read()
	Puzzle.read()
	_grown()
	_new("office")
	await _frames(60)
	await _flags()
	await _silence()
	_saved_all()
	_cases()
	if not "trains" in OS.get_cmdline_user_args():
		await _pieces()
		await _screens()
	await _fights()
	await _trains()
	_ok("no errors", ears.heard.is_empty(), str(ears.heard).left(500))
	print("RULES TEST %s" % ("ok" if fails == 0 else "%d problems" % fails))
	get_tree().quit(1 if fails else 0)

func _new(map: String) -> void:
	G.reset()
	G.step = Content.index_of("gather")
	G.has_temp = true
	G.map = map
	G.pos = Maps.marker("office", "@") if map != "city" else City.stop("4") + Vector2(0, 74)
	for f in ["walked", "alley_clear", "told_ping", "pinged"]: G.flags[f] = true
	M.begin(true)

func _grown() -> void:
	var want := {"trace": {1: [32, 12, 7, 4, 8, 5], 30: [260, 70, 65, 33, 37, 34]}, "temp": {30: [224, 100, 64, 31, 35, 36]}}
	G.reset()
	G.has_temp = true
	var got := {"trace": {1: _stats("trace")}, "temp": {}}
	while G.party.trace.lv < 30: G.earn(500)
	for p in ["trace", "temp"]: got[p][30] = _stats(p)
	_ok("a new level gives what it always gave", got == want, str(got))

func _stats(p: String) -> Array:
	var d: Dictionary = G.party[p]
	return [d.mhp, d.mcyc, d.pow, d.def, d.spd, d.nice]

func _flags() -> void:
	G.flag_gear = Data.FLAGS.keys()
	G.equipped = []
	M.open_menu()
	await _frames(20)
	M.menu.tab = "flags"
	await _frames(5)
	for k in Data.FLAGS.size():
		var l: Array = M.menu.hits.filter(func(h): return h[1].is_valid() and str(h[1].get_method()) == "_toggle" and not h[1].get_bound_arguments()[0] in G.equipped)
		if l.is_empty(): break
		M.menu.tap(l[0][0].get_center())
		await _frames(2)
	_ok("no more flags at a time than allowed", G.equipped.size() == G.slots(), "%d on, %d allowed" % [G.equipped.size(), G.slots()])
	M.menu.close()
	await _frames(20)

func _silence() -> void:
	var was: Dictionary = G.settings.duplicate()
	G.settings.music = 0.0
	G.settings.sfx = 0.0
	Snd.music(M.place_music())
	await _frames(120)
	for p in Snd.pool: p.stop()
	Snd.play("quest")
	Snd.play("ping", 6)
	await _frames(2)
	_ok("sound at 0 is silence", Snd.mus.volume_db <= -60 and not Snd.pool.any(func(p): return p.playing and p.volume_db > -60), "music at %.0f dB" % Snd.mus.volume_db)
	G.settings = was

## Everything a save holds, filled with something, comes back.
func _saved_all() -> void:
	_fill()
	var a := _all()
	G.save_game()
	G.reset()
	G.load_game()
	var b := _all()
	var lost := []
	for k in a: if a[k] != b[k]: lost.append(k)
	_ok("a save brings everything back", lost.is_empty(), str(lost))
	G.reset()

func _fill() -> void:
	G.beaten = {"alpha": 3, "scrubber": 1}
	G.playtime = 1234.0
	G.tokens = 77
	G.vars["up_core"] = 2
	G.follow = Content.case_ids[3]
	G.follow_main = false
	G.case_order = [Content.case_ids[3]]
	G.case_seen = {Content.case_ids[3]: "open 1"}
	G.flag_gear = Data.FLAGS.keys().slice(0, 4)
	G.equipped = G.flag_gear.slice(0, 2)

func _all() -> Dictionary:
	return {"beaten": JSON.stringify(G.beaten).replace(".0", ""), "playtime": G.playtime, "tokens": G.tokens, "up": G.n("up_core"), "follow": G.follow, "follow_main": G.follow_main, "case_order": G.case_order.slice(0, 1), "case_seen": str(G.case_seen), "gear": str(G.flag_gear), "on": str(G.equipped), "items": str(G.items)}

## Every step of every case has a mark, and some script really sets that mark.
func _cases() -> void:
	var made := {}
	for f in DirAccess.get_files_at("res://data"):
		if not f.ends_with(".txt"): continue
		for l in FileAccess.get_file_as_string("res://data/" + f).split("\n"):
			var w := l.strip_edges().split(" ", false)
			if w.size() > 1 and w[0].begins_with("!"):
				for x in w.slice(1): made[x.get_slice("=", 0).get_slice("+", 0)] = true
	var never := []
	var n := 0
	for id in Content.case_ids + Content.steps.map(func(s): return s.id):
		var c: Dictionary = Content.cases[id] if Content.cases.has(id) else Content.steps.filter(func(s): return s.id == id)[0]
		for s in c.get("steps", []) + c.get("parts", []):
			n += 1
			for x in str(s[1]).split(" ", false):
				if x.is_valid_identifier() and not made.has(x) and not Content.cases.has(x): never.append("%s: %s" % [id, x])
	_ok("every step of every case can be done (%d looked at)" % n, n > 200 and never.is_empty(), str(never.slice(0, 12)))

## Nothing to collect lies where nobody can stand.
func _pieces() -> void:
	var bad := []
	var by := {}
	for e in Data.entities():
		if e.t == "bit": by[e.m] = by.get(e.m, []) + [e.id]
	var n := 0
	for m in by:
		M._swap(m, "@" if m != "city" else City.stop("4"))
		await _frames(3)
		for e in M.world.ents:
			if not e.d.id in by[m]: continue
			n += 1
			# taken from 34 away
			var free := false
			for a in 12: free = free or M.world.walkable(e.position + Vector2.from_angle(a * TAU / 12) * 24, 12)
			if not free and not M.world.walkable(e.position, 12): bad.append("%s in %s" % [e.d.id, m])
	_ok("every piece of every collection lies in the open (%d looked at)" % n, n > 60 and bad.is_empty(), str(bad))

func _screens() -> void:
	var off := {}
	for size_: Vector2i in SHAPES:
		get_window().size = size_
		_new("office")
		await _frames(50)
		M.open_menu()
		await _frames(10)
		for tb in ["case", "party", "flags", "items", "map", "set"]:
			M.menu.tab = tb
			await _frames(4)
			_inside(M.menu, size_, "case file " + tb, off)
		M.menu.close()
		await _frames(10)
		for q in [["title", {}], ["confirm", {"text": "Start a new case?", "sub": "This replaces your saved one.", "yes": "Start over", "no": "Keep it"}], ["over", {"story": true, "later": true}], ["over", {"story": false}], ["train", {"here": "4"}]]:
			M.screens.open(q[0], q[1])
			await _frames(100)
			_inside(M.screens, size_, "screen " + q[0], off)
		for s in Data.SHOPS:
			M.screens.open("shop", {"id": s})
			await _frames(3)
			_inside(M.screens, size_, "shop " + s, off)
		M.screens.visible = false
		for id in Puzzle.all.keys().filter(func(k): return hash(k) % 6 == 0):
			var z := Puzzle.new()
			add_child(z)
			z.start(id, [])
			await _frames(4)
			_inside(z, size_, "minigame " + id, off)
			z.queue_free()
		var b := Battle.new()
		M._layer(7).add_child(b)
		b.start("butlers", "first", 0)
		for i in 900:
			await _frames(1)
			if b.menu == "coach": b.choose("ok")
			if b.menu == "cmd": break
		for mn in ["cmd", "items", "pipes"]:
			b.menu = mn
			await _frames(3)
			_inside(b, size_, "fight " + mn, off)
		b.queue_free()
		await _frames(2)
	get_window().size = Vector2i(720, 1280)
	_ok("every button is on the screen, on %d shapes" % SHAPES.size(), off.is_empty(), str(off).left(900))

func _inside(ui, size_: Vector2i, what: String, off: Dictionary) -> void:
	var v: Rect2 = Rect2(Vector2.ZERO, ui.view()).grow(2)
	if ui.scroll_max > 0: return               # a list that scrolls draws more than fits
	if ui.hits.is_empty(): off["%s on %s" % [what, size_]] = "no buttons"
	for h in ui.hits:
		if not v.encloses(h[0]) and h[0].size.x < v.size.x - 5: off["%s on %s" % [what, size_]] = h[0]

func _fights() -> void:
	_new("office")
	await _frames(60)
	M.level_to("trace", 30)
	M.level_to("temp", 30)
	var was := _battles()
	for i in 3:
		M.battle("lak4")
		var lost := 0
		for k in 2400:
			await _frames(1)
			if M.screens.visible and M.screens.mode == "over" and k % 20 == 0: M.screens.out("retry")
			if M.btl and M.btl.menu == "coach": M.btl.choose("ok")
			if M.btl and M.btl.menu == "cmd" and not M.btl.over:
				if lost < i:
					# lost first, once or twice, and started again
					lost += 1
					M.btl.menu = ""
					M.btl.over = true
					M.btl._finish_after("lose", .2)
					continue
				M.btl._win()
				break
		for k in 1500:
			await _frames(1)
			if M.btl == null and not M.moving: break
			if M.btl and M.btl.menu in ["result", "spin"] and k % 20 == 0: M.btl.tap_empty(Vector2.ZERO)
			elif M.btl and M.btl.menu == "levelup" and k % 20 == 0: M.btl.choose("mhp")
	await _frames(20)
	_ok("nothing of a fight is left behind", _battles() == was, "%d before, %d after" % [was, _battles()])

func _battles() -> int:
	return get_tree().root.find_children("*", "", true, false).filter(func(n): return n is Battle).size()

func _trains() -> void:
	var bad := []
	var all := ["1", "2", "3", "4", "7", "8", "9"]
	_new("city")
	M.world.safe_t = 9999.0
	await _frames(60)
	for i in all.size():
		M.world.safe_t = 9999.0                # nobody attacks here
		var from: String = all[i]
		var to: String = all[(i * 3 + 2) % 7] if all[(i * 3 + 2) % 7] != from else all[(i + 1) % 7]
		var e = null
		for x in M.world.ents: if x.d.t == "station" and x.d.sec == from: e = x
		if e == null:
			bad.append("no station in " + from)
			continue
		for k in 600:
			if not M.world.frozen(): break
			await _frames(1)
		M.world.interact(e)
		await _frames(12)
		var hs: Array = M.screens.hits.filter(func(h): return h[1].is_valid() and h[1].get_bound_arguments() == [to])
		if hs.is_empty():
			bad.append("no button for %s (%s %s busy %s moving %s fight %s talk %s step %d)" % [to, M.screens.mode, M.screens.visible, M.world.busy, M.moving, M.btl, M.dlg.who, G.step])
			continue
		M.screens.tap(hs[0][0].get_center())
		for k in 4000:
			await _frames(1)
			if M.world.riding: M.world.rides.skip = true
			elif k > 30: break
		if "-v" in OS.get_cmdline_user_args(): print(from, " ", to, " ", M.world.player.position, " ", City.stop(to), " ", M.world.riding, " ", M.world.rides.t, " btl ", M.btl, " moving ", M.moving, " mode ", M.world.process_mode, " busy ", M.world.busy, " dlg ", M.dlg.active)
		if M.world.player.position.distance_to(City.stop(to)) > 260 or City.sector(M.world.player.position) != to: bad.append("%s to %s ends in %s" % [from, to, City.sector(M.world.player.position)])
	_ok("the train stops where you asked", bad.is_empty(), str(bad))

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _ok(what: String, good: bool, more := "") -> void:
	if not good: fails += 1
	print("%s %s%s" % ["ok  " if good else "FAIL", what, "" if good else "   " + more])
