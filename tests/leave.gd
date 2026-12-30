extends Node
# Every fight in the story can be left, by running or after losing it, and then nothing of the conversation happened.
# Really loses each of them (or runs), taps "Come back later", and compares everything with before. Then wins it.
# godot --headless --fixed-fps 30 --path . res://tests/leave.tscn
var M
var bad := 0
var act_t := 0.0
var way := ""           # lose, flee, win
var rng := RandomNumberGenerator.new()

func fail(s: String) -> void:
	bad += 1
	print("BAD ", s)

func _state() -> String:
	var d := G.snap()
	d.erase("party")
	d.flags = d.flags.keys().filter(func(f): return not (f.begins_with("tut_") or f.begins_with("st_") or f.begins_with("seen_")))
	d.flags.sort()
	return JSON.stringify(d, "", true)

func _ready() -> void:
	G.testing = true
	M = load("res://main.tscn").instantiate()
	add_child(M)
	G.reset()
	var encs := {}
	for label in Content.blocks:
		for l: String in Content.blocks[label]:
			var a := l.strip_edges().split(" ")
			if a[0] == "!battle": encs[a[1]] = true
	print(encs.size(), " fights in the story")
	M._swap("city", City.stop("4"))
	var n := 0
	for enc in encs:
		if enc == "scrubber_first": continue
		for w in ["lose", "flee", "win"]:
			if w == "flee" and Data.BOSSES.has(enc): continue
			way = w
			n += 1
			G.reset()
			G.step = 40
			G.flags = {"alley_clear": true}
			G.has_temp = n % 2 == 0
			for i in 4: G.grow("trace")
			G.level_with()
			Cases.check(true)
			M.world.refresh()
			Content.blocks["_talk"] = ["x"]
			Content.trees["_talk"] = [["cmd", "set", ["set", "before_it"], ""], ["cmd", "give", ["give", "java", "2"], ""], ["say", "*", "Hm."],
				["ask", "Now?", [["Yes", "", false, [["if", [["before_it", [["cmd", "run", ["run", "_talk2"], ""]]]]]], "k1"]]], ["cmd", "set", ["set", "after_it"], ""]]
			Content.blocks["_talk2"] = ["x"]
			Content.trees["_talk2"] = [["cmd", "battle", ["battle", enc, "won_it"], ""], ["cmd", "set", ["set", "right_after"], ""]]
			var before := _state()
			M.world.busy = true
			var over := [false]
			var go := func():
				await M.dlg.run("_talk")
				over[0] = true
			go.call()
			var t := 0.0
			while not over[0] and t < 600:
				await get_tree().process_frame
				t += 1 / 30.0
				if t > 480 and int(t) != int(t - 1 / 30.0) and M.btl: print("  slow: %s round %s beat %.0f menu '%s' foes %s heroes %s '%s' screens %s" % [enc, M.btl.rounds, M.btl.beat, M.btl.menu, M.btl.foes.map(func(f): return [f.hp, f.get("st", "")]), G.who().map(func(p): return G.party[p].hp), M.btl.banner, M.screens.visible])
				_play()
			M.world.busy = false
			if not over[0]:
				fail("%s %s hangs: menu '%s'" % [enc, way, M.btl.menu if M.btl else "-"])
				get_tree().quit(1)
				return
			for i in 20: await get_tree().process_frame
			if M.btl or M.moving or M.dlg.visible or not M.world.visible or not M.hud.visible or M.screens.visible or M.fader.color.a > .1: fail("%s %s leaves something behind" % [enc, way])
			if way == "win":
				if not (G.flags.has("right_after") and G.flags.has("after_it") and G.flags.has("won_it")): fail("%s won, and the talk stopped" % enc)
			elif _state() != before: fail("%s %s changed something:\n%s\n%s" % [enc, way, before, _state()])
			if G.party.trace.hp <= 0: fail("%s %s: no health left" % [enc, way])
	print("LEAVE TEST ", "ok" if bad == 0 else "%d problems" % bad, ": ", n, " fights")
	get_tree().quit(bad)

func _play() -> void:
	if M.screens.visible and M.screens.mode == "over":
		var hs: Array = M.screens.hits.filter(func(h): return h[1].get_bound_arguments() == ["later"])
		if hs.is_empty():
			return             # drawn on the next frame
		hs[0][1].call()
		return
	if M.dlg.handles():
		if M.dlg.mode == "say": M.dlg.tap_empty(Vector2.ZERO)
		elif M.dlg.mode == "pick": M.dlg.pick(0)
		return
	var b = M.btl
	if b == null: return
	if way == "win":
		for f in b.foes: f.hp = mini(f.hp, 1)
		for p in G.who(): G.party[p].hp = G.party[p].mhp
	elif way == "lose":
		for p in G.who(): G.party[p].hp = mini(G.party[p].hp, 1)
		for f in b.foes:
			if f.hp > 0: f.hp = f.mhp
	if b.menu == "" and rng.randf() < (.5 if b.frozen else .05): _tap()
	if b.menu in ["result", "coach", "spin"]: _tap()
	if b.menu == "target" and rng.randf() < .2:
		var fs: Array = b.alive_foes()
		_tap(b.at(fs[rng.randi() % fs.size()]))
		return
	var hs: Array = b.hits.filter(func(h): return h[1].is_valid() and (way == "flee" or h[1].get_bound_arguments() != ["flee"]))
	if hs.is_empty() or rng.randf() < .6: return
	if way == "flee":
		for h in hs:
			if h[1].get_bound_arguments() == ["flee"]:
				h[1].call()
				return
	hs[rng.randi() % hs.size()][1].call()

func _tap(at := Vector2.ZERO) -> void:
	for on in [true, false]:
		var e := InputEventScreenTouch.new()
		e.pressed = on
		e.position = get_viewport().get_visible_rect().size * Vector2(.5, .4) if at == Vector2.ZERO else at
		get_viewport().push_input(e, true)
