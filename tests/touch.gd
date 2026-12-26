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
	while M.screens.hits.is_empty() or M.screens.art.t < 2.4:
		await wait(.1)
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
		await _case_file()
		M.battle("usr1", "", -1)
		await wait(1.2)
	await _touch_fight(v)

# presses the button that calls this function
func press(ui, f: String, arg = null) -> bool:
	for h in ui.hits:
		if h[1].get_method() == f and (arg == null or h[1].get_bound_arguments().has(arg)):
			await tap(h[0].get_center())
			await wait(.2)
			return true
	return false

func _open_case(id: String) -> void:
	for f in String(Content.cases[id].open).split("/")[0].split(" ", false):
		if f.is_valid_identifier():
			G.flags[f] = true

func _case_file() -> void:
	await talk()
	await wait(.6)
	await tap(M.hud.hits[0][0].get_center())
	await wait(.4)
	check(M.menu != null, "the case file opens")
	if M.menu == null: return
	var m = M.menu
	var had := [G.step, G.clues.duplicate(), G.flags.duplicate()]
	G.step = 40
	G.clues.assign(Content.clues.keys())
	for id in Content.cases:
		var f := G.flags.duplicate()
		_open_case(id)
		if Cases.state(id) != "open": G.flags = f
	Cases.check(true)
	var pane: Control = m.pane
	var mid := pane.position + pane.size / 2
	for i in 2:
		await flick(mid, -30, 8)
	check(m.scroll_max > 0 and m.scroll > 100, "a long main case scrolls")
	await snap("log_main")
	check(await press(m, "_follow", "main") and not G.follow_main and M.world.goal("main") != null, "the main arrow switches off")
	check(not Cases.followed().has("main"), "and no arrow points to the main case")
	await press(m, "_follow", "main")
	check(G.follow_main, "and on again")
	check(await press(m, "_shelve", "side"), "side cases have their own shelf")
	await snap("log_side")
	var rows: Array = m.rows.filter(func(r): return r[0] == "case")
	check(rows.size() > 1, "open side cases are listed")
	if rows.size() > 1:
		await tap(pane.position + Vector2(200, 50))
		await wait(.2)
		check(m.case == rows[0][2], "tapping a card opens the case")
		await snap("log_one")
		check(await press(m, "_follow", m.case) and G.follow == m.case and Cases.followed() == ["main", m.case], "one side case can have an arrow too")
		await press(m, "_read", "")
		check(m.case == "", "back to the list")
		await tap(pane.position + Vector2(200, 50 + rows[0][1]))
		await wait(.2)
		await press(m, "_follow", m.case)
		check(Cases.followed().size() == 2 and G.follow == rows[1][2], "a second one takes its place")
		await press(m, "_read", "")
	check(await press(m, "_shelve", "col"), "collections have their own shelf")
	await snap("log_find")
	G.step = had[0]
	G.clues.assign(had[1])
	G.flags = had[2]
	G.follow = ""
	G.follow_main = true
	G.case_order.clear()
	Cases.check(true)
	for i in m.TABS.size():
		await tap(m.hits[i][0].get_center())
		await wait(.2)
		check(m.tab == m.TABS[i][0], "tab " + m.TABS[i][1])
		await snap("tab_" + m.TABS[i][0])
	await tap(m.hits[m.TABS.size()][0].get_center())
	await wait(.4)
	check(M.menu == null, "the case file closes")

# the opening alley: no way out until everything in it is done
func _alley() -> void:
	var w = M.world
	check(w.zoom > 1.5, "the alley starts zoomed in")
	check(w.shade != null and w.black == 0, "the rest of the city is dark")
	var above: Array = w.find_children("*", "CanvasItem", true, false).filter(func(n): return n != w.shade and n.z_index >= w.shade.z_index)
	check(above.is_empty(), "and nothing shines through it")
	w.player.position = Vector2(1338, 5370)
	var o := Vector2(300, 700)
	touch(o, true)
	drag(o + Vector2(0, 90), Vector2(0, 90))
	await wait(1.0)
	await snap("gate")
	touch(o + Vector2(0, 90), false)
	check(w.in_alley(), "the cordon holds")
	for q in ["body", "tag", "auditd"]:
		var e = w.find(q)
		if M.btl or e == null or G.cond({"body": "seen_body", "tag": "clue:tag", "auditd": "met_auditd"}[q]):
			continue
		w.player.position = w.free_spot(e.position + Vector2(-12, 14 if q == "tag" else 50), 17)
		await wait(.3)
		await tap(M.hud.bubble.get_center())
		await wait(.3)
		await talk()
		await wait(.3)
	check(G.cond("seen_body") and G.cond("clue:tag") and G.cond("met_auditd"), "the scene is looked over")
	w.player.position = Vector2(1338, 5250)
	await wait(.5)
	check(M.hud.waved and M.hud.tip.contains("ping"), "it asks for a ping")
	await snap("askping")
	await tap(Vector2(560, 900))
	await wait(1.0)
	var b = w.find("badge")
	check(b != null and b.revealed > 0, "one tap pings and shows the hidden thing")
	await snap("pinged")
	w.player.position = b.position + Vector2(-30, 30)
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
	check(G.step == 1, "the case moves on")
	w.player.position = Vector2(1338, 5370)
	touch(o, true)
	drag(o + Vector2(0, 90), Vector2(0, 90))
	await wait(1.0)
	touch(o + Vector2(0, 90), false)
	check(not w.in_alley(), "the cordon is gone")
	await wait(2.0)
	check(w.zoom < 1.0, "and the view opens up")
	await wait(2.0)
	check(w.shade == null, "and the city comes up")
	await snap("street")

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
