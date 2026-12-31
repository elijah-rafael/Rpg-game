extends "res://tests/players.gd"
## Numbers nobody should ever have: a fortune, nothing at all, everything collected, nobody standing, a thousand hours.
## Each is saved, loaded, and then every screen, every shop and a won and a lost fight is gone through with it.
##   godot --headless --fixed-fps 60 --path . res://tests/playtest/extremes.tscn [-- OUT]    with xvfb and OUT: pictures

var fails := 0
var out := ""
var fits := {}

func _ready() -> void:
	OS.add_logger(ears)
	set_process(false)
	G.testing = true
	var a := OS.get_cmdline_user_args()
	if not a.is_empty():
		out = a[0]
		DirAccess.make_dir_recursive_absolute(out)
		RenderingServer.render_loop_enabled = false
	get_window().size = Vector2i(720, 1280)
	M = load("res://main.tscn").instantiate()
	add_child(M)
	M.set_meta("look", true)
	Content.read()
	for what in ["fortune", "nothing", "everything", "below zero"]:
		G.reset()
		G.step = Content.index_of("gather")
		G.has_temp = true
		G.map = "office"
		G.pos = Maps.marker("office", "@")
		G.flags["walked"] = true
		match what:
			"fortune":
				G.tokens = 999999999999
				for i in Data.ITEMS: G.items[i] = 999999
				G.playtime = 3.6e6
				while G.party.trace.lv < G.TOP: G.earn(100000)
				G.earn(2000000000)
			"nothing":
				G.tokens = 0
				G.items = {}
				for p in G.party:
					G.party[p].hp = 0
					G.party[p].cyc = 0
			"everything":
				G.step = Content.steps.size()
				for f in Data.FLAGS: G.flag_gear.append(f)
				for c in Content.clues: G.clues.append(c)
				for k in Content.case_ids:
					G.flags[Content.cases[k].open] = true
					for s in Content.cases[k].steps: if s is Array and s.size() > 1: G.flags[str(s[1])] = true
				for u in Data.UPGRADES: G.vars["up_" + u] = Data.UPGRADES[u][4]
				for i in Content.ents.size(): G.beaten["x%d" % i] = 1000000
			"below zero":
				G.tokens = -50
				G.playtime = -1.0
				G.party.trace.xp = -500
				G.party.trace.hp = -20
				G.items = {"hotfix": -3, "java": 0}
		var had := [G.tokens, G.items.duplicate(), G.clues.size(), G.flag_gear.size(), G.party.trace.lv, G.party.trace.xp]
		G.save_game()
		G.reset()
		_ok(what + ": the save loads", G.load_game())
		if what != "below zero":
			_ok(what + ": nothing is lost", had == [G.tokens, G.items, G.clues.size(), G.flag_gear.size(), G.party.trace.lv, G.party.trace.xp], str(had).left(200))
		_ok(what + ": nobody is dead, nothing is owed", G.tokens >= 0 and G.party.trace.hp > 0 and G.party.temp.hp > 0 and G.party.trace.xp >= 0 and G.items.values().all(func(n): return n > 0), str(G.party.trace))
		M.begin(true)
		await _frames(60)
		for i in 900:
			if M.world and not M.world.busy: break
			await _frames(1)
		await _look(what, "hud")
		M.open_menu()
		for tb in ["case", "party", "flags", "items", "map", "set"]:
			M.menu.tab = tb
			await _frames(8)
			await _look(what, "menu_" + tb)
			for h in M.menu.hits.slice(0, 40):
				if tb == "items" and h[1].is_valid() and str(h[1].get_method()) == "_use": h[1].call()
		M.menu.close()
		await _frames(20)
		for s in Data.SHOPS:
			M.shop(s)
			await _frames(6)
			await _look(what, "shop_" + s)
			var t: int = G.tokens
			for i in 60:
				var b: Array = M.screens.hits.filter(func(h): return h[1].is_valid() and str(h[1].get_method()).begins_with("_buy"))
				if b.is_empty(): break
				b.pick_random()[1].call()
				await _frames(1)
			_ok("%s: shop %s never costs more than there is" % [what, s], G.tokens >= 0 and G.tokens <= t)
			M.screens.out(0)
			await _frames(4)
		for end in ["won", "lost"]:
			var b := Battle.new()
			M._layer(7).add_child(b)
			b.start("butlers", "first", 0)
			for i in 400:
				await _frames(1)
				if b.menu == "coach": b.choose("ok")
				if b.menu == "cmd": break
			await _look(what, "fight")
			if end == "won":
				b._win()
				await _frames(200)
				await _look(what, "won")
			b.queue_free()
			await _frames(2)
		var e: Array = ears.heard.duplicate()
		ears.heard.clear()
		_ok(what + ": no errors", e.is_empty(), str(e).left(600))
	print("EXTREMES TEST %s" % ("ok" if fails == 0 else "%d problems" % fails))
	get_tree().quit(1 if fails else 0)

func _look(what: String, n: String) -> void:
	if out == "": return
	# drawn only for the picture: there is no graphics card here. Needs --fixed-fps.
	RenderingServer.render_loop_enabled = true
	await _frames(4)
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, what.replace(" ", "_"), n])

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _ok(what: String, good: bool, more := "") -> void:
	if not good: fails += 1
	printerr("%s %s%s" % ["ok  " if good else "FAIL", what, "" if good else "   " + more])
