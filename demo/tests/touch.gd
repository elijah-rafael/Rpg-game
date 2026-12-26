extends Node
# Plays the opening with nothing but touch events, the way a phone sends them.
# Starts a new game, so it replaces user://save.json: only run it on a test machine.
# xvfb-run godot --path . --resolution 720x1600 res://tests/touch.tscn -- OUT_DIR

var M: Node
var out := ""
var fails := 0

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() else ""
	if FileAccess.file_exists("user://save.json"):
		DirAccess.remove_absolute("user://save.json")
	M = load("res://main.tscn").instantiate()
	add_child(M)
	await _go()
	print("TOUCH TEST ", "ok" if fails == 0 else "%d problems" % fails)
	get_tree().quit(fails)

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func touch(p: Vector2, on: bool, i := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.pressed = on
	e.position = get_viewport().get_screen_transform() * p
	Input.parse_input_event(e)

func drag(p: Vector2, rel: Vector2, i := 0) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = get_viewport().get_screen_transform() * p
	e.relative = rel
	Input.parse_input_event(e)

func tap(p: Vector2) -> void:
	touch(p, true)
	await wait(.05)
	touch(p, false)
	await wait(.05)

func flick(p: Vector2, dy: float, n: int) -> void:
	touch(p, true)
	for i in n:
		drag(p + Vector2(0, dy * (i + 1)), Vector2(0, dy))
		await get_tree().process_frame
	touch(p + Vector2(0, dy * n), false)
	await wait(.05)

func check(ok: bool, what: String) -> void:
	print("ok   " if ok else "FAIL ", what)
	if not ok:
		fails += 1

func snap(n: String) -> void:
	if out != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "/touch_" + n + ".png")

# taps through dialogue, always taking the first choice
func talk(limit := 60.0) -> void:
	var end := Time.get_ticks_msec() + limit * 1000
	while M.dlg.active and M.btl == null and Time.get_ticks_msec() < end:
		if M.dlg.mode == "pick" and not M.dlg.hits.is_empty():
			await tap(M.dlg.hits[0][0].get_center())
		else:
			await tap(get_viewport().get_visible_rect().size / 2)
		await wait(.05)

func _go() -> void:
	var v := get_viewport().get_visible_rect().size
	await wait(1.0)
	await tap(M.screens.hits[0][0].get_center())
	await wait(2.0)
	check(M.world != null, "New case starts the game")
	await talk()
	await wait(.5)
	check(not M.world.busy, "the intro ends and hands over control")
	await snap("start")
	var p0: Vector2 = M.world.player.position
	for dir in [Vector2.RIGHT, Vector2.UP, Vector2.LEFT, Vector2.DOWN]:
		var o := Vector2(v.x * .3, v.y * .6)
		touch(o, true)
		for i in 10:
			drag(o + dir * i * 9, dir * 9)
			await get_tree().process_frame
		await wait(.4)
		if dir == Vector2.RIGHT:
			await snap("stick")
		touch(o + dir * 90, false)
		await wait(.1)
		if M.dlg.active:
			await talk()
	var e = null
	for x in M.world.ents:
		if x.d.t == "npc" and x.visible and x.position.distance_to(p0) < 900:
			e = x
			break
	check(M.hud.stick_id < 0 and M.world.move == Vector2.ZERO, "lifting the thumb stops the hero")
	var p1: Vector2 = M.world.player.position
	touch(Vector2(300, 400), true)
	drag(Vector2(380, 400), Vector2(80, 0))
	await wait(.3)
	drag(Vector2(220, 400), Vector2(-160, 0))
	await wait(.15)
	touch(Vector2(220, 400), false)
	await wait(.1)
	check(M.world.player.position != p1, "the pad moves the hero")
	check(e != null, "somebody is near the start")
	if e:
		M.world.player.position = e.position + Vector2(0, 70)
		await wait(.6)
		check(M.world.near != null, "a speech bubble appears")
		await snap("bubble")
		await tap(M.hud.bubble.get_center())
		await wait(.3)
		check(M.dlg.active or M.btl != null, "tapping the bubble talks")
		await talk()
		await wait(.4)
	if M.btl == null:
		await _alley()
	if M.btl == null:
		await tap(M.hud.hits[0][0].get_center())
		await wait(.4)
		check(M.menu != null, "the case file opens")
		if M.menu:
			await tap(M.menu.hits[1][0].get_center())
			await wait(.2)
			check(M.menu.tab == "party", "the tabs switch")
			# the case log: the list, one case in detail, a long one scrolled end to end
			var had: Array = G.clues.duplicate()
			var st: int = G.stage
			var made := ["orphan_with", "phil_known", "duck_known", "tcp_job", "lp_done"]
			G.clues.assign(Data.CLUES.keys())
			G.stage = 10
			for f in made:
				G.flags[f] = true
			Cases.check(true)
			await tap(M.menu.hits[0][0].get_center())
			await wait(.1)
			var pane: Control = M.menu.pane
			var mid := pane.position + pane.size / 2
			check(M.menu.rows.filter(func(r): return r[0] == "case").size() == 5, "the open cases are listed")
			await snap("log_list")
			await tap(M.menu.hits[8][0].get_center())
			await wait(.1)
			var gone: Array = M.menu.rows.filter(func(r): return r[0] == "case")
			check(gone.size() == 1 and gone[0][2] == "lp", "closed cases have their own list")
			await tap(M.menu.hits[7][0].get_center())
			await wait(.1)
			await tap(pane.position + Vector2(200, 44 + 60))
			await wait(.1)
			check(M.menu.case == "main", "tapping the main case opens it")
			check(pane.visible and M.menu.scroll_max > 0, "a full case scrolls")
			check(pane.clip_contents and Rect2(Vector2.ZERO, v).encloses(pane.get_rect()) and pane.get_rect().end.y < M.menu.tabs_y(), "the log stays between its buttons and the tabs")
			await flick(mid, -30, 8)
			check(M.menu.scroll > 100, "dragging moves the log")
			await snap("log_mid")
			await tap(M.menu.hits[2][0].get_center())
			await wait(.1)
			check(not pane.visible and M.menu.scroll == 0, "switching tabs takes the log away")
			await snap("log_flags")
			await tap(M.menu.hits[0][0].get_center())
			await wait(.1)
			check(pane.visible and M.menu.scroll == 0 and M.menu.case == "", "coming back starts at the list")
			M.menu._read("main")
			await wait(.1)
			for i in 30:
				await flick(mid, -40, 8)
			await wait(.6)
			check(absf(M.menu.scroll - M.menu.scroll_max) < 1, "a case stops at its last clue")
			await snap("log_end")
			for i in 30:
				await flick(mid, 40, 8)
			await wait(.6)
			check(M.menu.scroll == 0, "and at its first line")
			await tap(M.menu.hits[7][0].get_center())
			await wait(.1)
			check(M.menu.case == "", "All cases goes back to the list")
			M.menu._read("phil")
			await wait(.1)
			await tap(M.menu.hits[8][0].get_center())
			await wait(.1)
			check(Cases.following() == "phil" and M.world.goal_pos() == Vector2(1715, 2102), "following a side case moves the arrow")
			await tap(M.menu.hits[8][0].get_center())
			await wait(.1)
			check(Cases.following() == "main", "and it can be switched back")
			for f in made:
				G.flags.erase(f)
			G.stage = st
			Cases.check(true)
			G.clues.assign(had)
			await tap(M.menu.hits[M.menu.TABS.size()][0].get_center())
			await wait(.4)
			check(M.menu == null, "the case file closes")
		M.battle("tmp1", "", -1)
		await wait(1.2)
	await _touch_fight(v)

# the opening alley: no way out until everything in it is done
func _alley() -> void:
	var w = M.world
	check(w.zoom > 1.5, "the alley starts zoomed in")
	w.player.position = Vector2(505, 1838)
	var o := Vector2(300, 700)
	touch(o, true)
	drag(o + Vector2(90, 0), Vector2(90, 0))
	await wait(1.0)
	await snap("gate")
	touch(o + Vector2(90, 0), false)
	check(w.player.position.x < 540, "the cordon holds")
	for id in ["auditd", "body", "tag"]:
		if M.btl or w.find(id) == null or G.flags.has({"auditd": "met_auditd", "body": "clue_body", "tag": "clue_exit"}[id]):
			continue
		w.player.position = w.find(id).position + (Vector2(60, -10) if id == "body" else Vector2(0, 62))
		await wait(.3)
		await tap(M.hud.bubble.get_center())
		await wait(.3)
		await talk()
		await wait(.3)
	w.player.position = Vector2(445, 1850)
	await wait(.4)
	check(M.hud.waved and M.hud.tip.contains("ping"), "it asks for a ping")
	await snap("askping")
	await tap(Vector2(560, 900))
	await wait(1.0)
	check(Data.token_seen(), "one tap pings and shows the hidden thing")
	await snap("pinged")
	check(G.stage == 0, "still in the first case")
	w.player.position = Data.TOKEN + Vector2(0, 50)
	await wait(.3)
	await tap(M.hud.bubble.get_center())
	await wait(.3)
	await talk()
	await wait(1.5)
	check(M.btl != null and M.btl.tutor, "then the first fight starts")
	if M.btl:
		await _touch_fight(get_viewport().get_visible_rect().size)
	await wait(1.0)
	await talk()
	await wait(1.0)
	check(G.stage == 1 and G.flags.has("tut_solo"), "the case moves on")
	w.player.position = Vector2(505, 1838)
	touch(o, true)
	drag(o + Vector2(90, 0), Vector2(90, 0))
	await wait(1.0)
	touch(o + Vector2(90, 0), false)
	check(w.player.position.x > 560, "the cordon is gone")
	await wait(2.0)
	check(w.zoom < 1.0, "and the view opens up")
	w.player.position = Vector2(700, 1838)

func _touch_fight(v: Vector2) -> void:
	# fight it by touch: ping, then press on every cue
	var b = M.btl
	check(b != null, "a fight starts")
	var end := Time.get_ticks_msec() + 200000
	var done := {}
	var shot := false
	while M.btl != null and is_instance_valid(b) and Time.get_ticks_msec() < end:
		if M.screens.visible:
			check(false, "lost the fight")
			break
		if b.menu != "":
			if b.menu == "coach":
				await snap("lesson_%s" % b.coach[0].validate_node_name())
				await wait(.5)
			if not b.hits.is_empty() and b.menu != "target":
				await tap(b.hits[0][0].get_center())
			elif b.menu == "target" and not b.alive_foes().is_empty():
				await tap(b.at(b.alive_foes()[0]))
			else:
				await tap(v / 2)
			await wait(.15)
		else:
			for c in b.cues:
				if c.res == "" and not done.has(c) and (absf(c.b - b.beat) < .07 or b.frozen) and not c.feint:
					var where := Vector2(randf() * v.x, randf() * v.y)   # anywhere will do
					touch(where, true, 1)
					await get_tree().process_frame
					touch(where, false, 1)
					if not shot:
						shot = true
						await snap("hit")
					break
			await get_tree().process_frame
	print("     fight stats: ", b.stats if is_instance_valid(b) else {})
	check(M.btl == null, "the fight finishes by touch")
