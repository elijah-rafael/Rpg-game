extends Node
## A small picture of everything there is, to look at: every room, minigame, fight and screen, and the whole city.
##   xvfb-run godot --path . res://tests/playtest/gallery.tscn -- OUT rooms|games|fights|city|screens [N/M] [size:WxH] [notch]

var M
var out := ""
var part := Vector2i(0, 1)

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	var size_ := Vector2i(720, 1280)
	for x in a.slice(2):
		if x.begins_with("size:"): size_ = Vector2i(int(x.substr(5).get_slice("x", 0)), int(x.get_slice("x", 1)))
		elif x == "notch": Ui.notch = Vector2(70, 40)
		elif "/" in x: part = Vector2i(int(x.get_slice("/", 0)), int(x.get_slice("/", 1)))
	DirAccess.make_dir_recursive_absolute(out)
	G.testing = true
	get_window().size = size_
	M = load("res://main.tscn").instantiate()
	add_child(M)
	M.set_meta("look", true)
	await _wait(1)
	G.reset()
	Content.read()
	Data.entities()
	Puzzle.read()
	G.step = Content.index_of("gather")
	G.has_temp = true
	G.flags.merge({"alley_clear": true, "walked": true, "told_ping": true, "pinged": true})
	M.level_to("trace", 20); M.level_to("temp", 20)
	M.weather.visible = true
	M.hud.visible = true
	M.fader.color.a = 0
	await call("_" + a[1])
	print("GALLERY done ", a[1])
	get_tree().quit()

func _wait(n: int) -> void:
	# only the last frames before a picture are drawn: there is no graphics card here. Needs --fixed-fps.
	for i in n:
		RenderingServer.render_loop_enabled = i >= n - 4
		await get_tree().process_frame

func _mine(l: Array) -> Array:
	var r := []
	for i in l.size():
		if i % part.y == part.x: r.append(l[i])
	return r

func _snap(n: String, small := true) -> void:
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	if small: im.resize(int(im.get_width() * 640.0 / im.get_height()), 640, Image.INTERPOLATE_LANCZOS)
	im.save_png("%s/%s.png" % [out, n.replace("/", "_")])

func _rooms() -> void:
	for id in _mine(Content.rooms.keys()):
		M._swap(id, "@")
		M.world.cam.zoom = Vector2(.62, .62); M.world.zoom = .62
		M.fader.color.a = 0
		await _wait(5)
		M.world.set_process(false)
		M.world.cam.zoom = Vector2(.62, .62)
		M.world.cam.position = Vector2(Maps.size(M.world.m)) * Maps.CELL / 2
		await _wait(2)
		await _snap(id)

func _games() -> void:
	for id in _mine(Puzzle.all.keys()):
		var z := Puzzle.new()
		M._layer(9).add_child(z)
		z.start(id, [])
		await _wait(6)
		await _snap(id)
		z.queue_free()
		await _wait(1)

func _fights() -> void:
	for f in ["m_patch", "m_fork", "m_tee", "m_race", "m_watch", "m_reason", "tut_solo", "tut_duo"] + Battle.STATES.keys().map(func(x): return "st_" + x): G.flags[f] = true
	for id in _mine(Data.ENC.keys()):
		G.heal_all()
		var b := Battle.new()
		M._layer(7).add_child(b)
		b.start(id, "first", 0)
		RenderingServer.render_loop_enabled = false
		for i in 900:
			await get_tree().process_frame
			if b.menu == "coach": b.choose("ok")
			if b.menu == "cmd": break
		await _wait(3)
		await _snap(id)
		b.queue_free()
		await _wait(1)

func _city() -> void:
	M._swap("city", City.stop("4"))
	M.hud.visible = false
	var l := []
	for y in 9:
		for x in 13: l.append(Vector2(700 + x * 1240, 1000 + y * 1500))
	for p in _mine(l):
		var w = M.world
		w.set_process(false)
		w.player.position = p
		w.cam.position = p
		w.cam.zoom = Vector2(.58, .58)
		w.bmat.set_shader_parameter("cam", p)
		w.view.update(0, true)
		await _wait(6)
		await _snap("%05d_%05d" % [p.y, p.x])

func _screens() -> void:
	M._swap("office", "@")
	for i in Data.ITEMS.size(): G.items[Data.ITEMS.keys()[i]] = 2
	for f in Data.FLAGS: G.flag_gear.append(f)
	for c in Content.clues: G.clues.append(c)
	Cases.check(true)
	for k in Content.case_ids: if not G.case_order.has(k): G.case_order.append(k)
	await _wait(8)
	await _snap("hud", false)
	M.open_menu()
	for tb in ["case", "party", "flags", "items", "map", "set"]:
		M.menu.tab = tb
		M.menu.case = ""
		await _wait(8)
		await _snap("menu_" + tb, false)
	M.menu.tab = "case"
	for sh in ["side", "col"]:
		M.menu.shelf = sh
		await _wait(8)
		await _snap("menu_case_" + sh, false)
	M.menu.case = "main"
	await _wait(8)
	await _snap("menu_case_main", false)
	M.menu.close()
	await _wait(8)
	G.save_game()
	for q in [["title", {}], ["confirm", {"text": "Start a new case?", "sub": "This replaces your saved one.", "yes": "Start over", "no": "Keep it"}], ["shop", {"id": Data.SHOPS.keys()[0] if "SHOPS" in Data else "mall"}]]:
		M.screens.open(q[0], q[1])
		await _wait(90)
		await _snap("screen_" + q[0], false)
	M.screens.visible = false
	for c in ([2] if "quick" in OS.get_cmdline_user_args() else range(1, 14)):
		M.chapter(c)
		await _wait(150)
		await _snap("chapter_%02d" % c, false)
		M.card_done = true
		await _wait(60)
	M.open_board()
	await _wait(700)
	await _snap("board", false)
	M.board.close()
	await _wait(60)
	var talk: Array = Content.ents.filter(func(e): return e.t == "npc" and e.s != "" and Content.blocks.has(e.s)).map(func(e): return e.s)
	for s in [talk[3], talk[40], talk[200]]:
		M.dlg.run(s)
		await _wait(80)
		await _snap("talk_" + s.replace(":", "_"), false)
		M.dlg.visible = false
		M.dlg.active = false
	for q in [["puzzle", "tuesday"], ["puzzle", "leakpipes"]]:
		var z := Puzzle.new()
		M._layer(9).add_child(z)
		z.start(q[1], [])
		await _wait(10)
		await _snap("game_" + q[1], false)
		z.queue_free()
	for f in ["m_patch", "m_fork", "m_tee", "m_race", "m_watch", "m_reason", "tut_solo", "tut_duo"] + Battle.STATES.keys().map(func(x): return "st_" + x): G.flags[f] = true
	for f in Battle.FRIENDS: G.flags[Battle.FRIENDS[f][0]] = true
	var b := Battle.new()
	M._layer(7).add_child(b)
	b.start("butlers", "first", 0)
	for i in 900:
		await get_tree().process_frame
		if b.menu == "coach": b.choose("ok")
		if b.menu == "cmd": break
	for mn in ["cmd", "items", "pipes", "target"]:
		b.menu = mn
		await _wait(6)
		await _snap("fight_" + mn, false)
	b.queue_free()
	M.screens.play_terminal("print")
	await _wait(1500)
	await _snap("terminal", false)
