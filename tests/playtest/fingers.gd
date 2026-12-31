extends "res://tests/players.gd"
## Touches that go wrong: taken away by the phone, a second finger, a screen that closes under a finger, the app sent
## to the background. And whether every row of the longest list in a fight is on the screen,
## a finger that slides from button to button, and the way out of the terminal at the end.
##   godot --headless --fixed-fps 60 --path . res://tests/playtest/fingers.tscn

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
	G.reset()
	G.step = 3
	G.map = "office"
	G.pos = Maps.marker("office", "@")
	G.flags["walked"] = true
	M.begin(true)
	await _frames(90)
	var menu_btn: Vector2 = M.hud.hits[0][0].get_center()

	# the alley is over, so a quick tap on nothing is a ping
	var free := Vector2(360, 1150)
	_touch(free, true); await _frames(3)
	_touch(free, false, 0, true); await _frames(3)
	_ok("a touch the phone takes away is no ping", M.world.ping_cd <= 0)
	_ok("and the stick is let go", M.hud.stick_id < 0)

	# the case file
	await _press(menu_btn)
	_ok("the case file opens", M.menu != null)
	var back: Vector2 = _shut_btn("Back")
	_touch(back, true); await _frames(3)
	_touch(back, false, 0, true); await _frames(20)
	_ok("a touch taken away presses no button", M.menu != null)
	# a second finger is still down when the back button closes a screen that stays
	if M.menu: M.menu.close()
	await _frames(20)
	M.screens.open("confirm", {"text": "Really?", "sub": "", "yes": "Yes", "no": "No"})
	await _frames(40)
	_touch(Vector2(20, 640), true, 1); await _frames(3)
	M.screens.visible = false
	await _frames(3)
	_touch(Vector2(20, 640), false, 1); await _frames(3)
	var got := []
	M.screens.chose.connect(func(x): got.append(x))
	M.screens.open("confirm", {"text": "Really?", "sub": "", "yes": "Yes", "no": "No"})
	await _frames(40)
	await _press(M.screens.hits[-1][0].get_center())
	_ok("a screen closed under a finger can be used again", got.size() == 1)
	M.screens.visible = false
	# a finger that never comes up, because a call came in
	M.screens.open("confirm", {"text": "Really?", "sub": "", "yes": "Yes", "no": "No"})
	await _frames(40)
	_touch(Vector2(20, 640), true, 2); await _frames(3)
	M.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	M.propagate_notification(NOTIFICATION_APPLICATION_PAUSED)
	await _frames(3)
	got.clear()
	await _press(M.screens.hits[-1][0].get_center())
	_ok("buttons work after a call", got.size() == 1)
	M.screens.visible = false
	await _frames(5)

	# sent to the background with the case file open, then closed for good
	DirAccess.remove_absolute(G.SAVE)
	await _press(menu_btn)
	G.tokens = 777
	M.propagate_notification(NOTIFICATION_APPLICATION_PAUSED)
	await _frames(2)
	_ok("the case file being open does not stop it from saving", FileAccess.file_exists(G.SAVE) and "777" in FileAccess.get_file_as_string(G.SAVE))
	if M.menu: M.menu.close()
	await _frames(20)

	# two who stand close together: whoever is tapped is the one who talks, not whoever is nearer
	M._swap("warehouse", "@")
	M.world.place(Vector2(422, 230))
	await _frames(40)
	_ok("SNOWFLAKE is nearer", M.world.near != null and M.world.near.d.id == "snowflake")
	await _press(M.world.to_screen(M.world.find("star").position))
	await _frames(20)
	_ok("a tap on STAR talks to STAR", G.flags.has("met_star"))
	M.dlg.active = false; M.dlg.visible = false; M.world.busy = false
	M._swap("office", "@")
	await _frames(5)

	# everything there is, in a fight
	for k in Data.ITEMS: G.items[k] = 3
	for k in Battle.FRIENDS: G.flags[Battle.FRIENDS[k][0]] = true
	G.has_temp = true
	for size in [Vector2i(720, 1280), Vector2i(1080, 2400), Vector2i(1600, 2560)]:
		get_window().size = size
		DirAccess.remove_absolute(G.SAVE)
		var e = M.world.ents.filter(func(x): return x.d.t == "npc")[0]
		M.battle("usr3", "", 0)
		for i in 1500:
			await get_tree().process_frame
			if M.btl and M.btl.menu == "coach": M.btl.choose("ok")
			if M.btl and M.btl.menu == "cmd": break
		M.btl.menu = "items"
		await _frames(3)
		var rows: int = M.btl.usable().size() + M.btl.friends().size()
		var screen := Rect2(Vector2.ZERO, M.btl.view()).grow(1)
		var out: int = M.btl.hits.filter(func(h): return not screen.encloses(h[0])).size()
		_ok("%d things to use in a fight, all on the screen at %s" % [rows, size], M.btl.hits.size() >= rows + 1 and out == 0)
		M.btl.queue_free()
		await _frames(2)
		M.btl = null
	# "show me what you have", with every clue in the bag: a handful to choose from, and always one that is right
	G.clues = Content.clues.keys()
	for ask in [["mail", "ines"], ["receipt"]]:
		var arms := [["badge", "", true, []], [" ".join(ask), "", false, []], ["else", "", false, []]]
		for turn in 6:
			G.clues.shuffle()
			var few: Array = M.dlg._few(arms)
			_ok("%d clues to choose from, a right one among them" % few.size(), few.size() == Dlg.FEW and ask.all(func(c): return c in few))
	for size in [Vector2i(480, 800), Vector2i(720, 1280), Vector2i(1080, 2400), Vector2i(1600, 2560)]:
		get_window().size = size
		await _frames(3)
		M.dlg.active = true
		M.dlg.visible = true
		M.dlg._show(["", "Show me something.", [["ines mail", "", false, []]], ""])
		await _frames(20)
		var rows: int = M.dlg.choices.size()
		var screen := Rect2(Vector2.ZERO, M.dlg.view()).grow(1)
		_ok("all %d rows of that question are on the screen at %s" % [rows, size], rows == 6 and M.dlg.hits.size() == rows and M.dlg.hits.all(func(h): return screen.encloses(h[0])))
		M.dlg.pick(rows - 1)
		await _frames(3)
	M.dlg.active = false
	M.dlg.visible = false

	# a finger that slides from one button to another presses neither; one that only rolls a little still counts
	get_window().size = Vector2i(720, 1280)
	await _frames(3)
	got.clear()
	M.screens.open("confirm", {"text": "Really?", "sub": "", "yes": "Yes", "no": "No"})
	await _frames(40)
	var one: Rect2 = M.screens.hits[-1][0]
	var two: Rect2 = M.screens.hits[-2][0]
	await _slide(one.get_center(), two.get_center())
	_ok("sliding from one button to the other presses nothing", got.is_empty())
	await _slide(one.get_center(), Vector2(one.get_center().x, one.position.y - 60))
	_ok("nor does sliding off a button", got.is_empty())
	await _slide(Vector2(one.get_center().x, one.position.y + 5), Vector2(one.get_center().x, one.position.y - 5))
	_ok("a thumb that rolls over the edge still presses", got.size() == 1)
	M.screens.visible = false
	await _frames(5)

	# two answers in the same instant: the second is not for the question after it
	for d in 2:
		got.clear()
		M.screens.open("confirm", {"text": "Really?", "sub": "", "yes": "Yes", "no": "No"})
		await _frames(40)
		M.screens.back()
		if d == 0: M.screens.back()
		else: M.screens.out(true)
		await _frames(5)
		_ok("two answers at once count as one", got.size() == 1 and got[0] == false)
	M.screens.visible = false

	# the terminal at the end: all of it for those who wait, and a way out for those who don't
	for how in ["Skip", "the back button"]:
		var over := [false]
		var run := func():
			await M.screens.play_terminal("print")
			over[0] = true
		run.call()
		await _frames(200)
		_ok("the terminal writes", not over[0] and M.screens.term.size() > 1)
		await _press(Vector2(200, 500))
		_ok("a tap on the text skips nothing", not over[0])
		if how == "Skip": await _press(M.screens.hits[-1][0].get_center())
		else: M.screens.back(); await _frames(3)
		_ok("%s ends it" % how, over[0])
	M.screens.visible = false
	M.dlg.active = false
	_ok("no errors %s" % [ears.heard.slice(0, 3)], ears.heard.is_empty())
	print("FINGERS TEST ", "ok" if fails == 0 else "%d problems" % fails)
	get_tree().quit(1 if fails else 0)

func _shut_btn(_s: String) -> Vector2:
	# the way out of the case file: whichever button closes it
	for h in M.menu.hits:
		if str(h[1].get_method()) == "close": return h[0].get_center()
	return Vector2(360, 1200)

func _touch(p: Vector2, on: bool, i := 0, gone := false) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.pressed = on
	e.canceled = gone
	e.position = get_viewport().get_screen_transform() * p
	Input.parse_input_event(e)

func _press(p: Vector2) -> void:
	_touch(p, true); await _frames(3)
	_touch(p, false); await _frames(8)

func _slide(from: Vector2, to: Vector2) -> void:
	_touch(from, true); await _frames(2)
	for i in 6:
		var e := InputEventScreenDrag.new()
		e.position = get_viewport().get_screen_transform() * from.lerp(to, (i + 1) / 6.0)
		e.relative = (to - from) / 6
		Input.parse_input_event(e)
		await _frames(1)
	_touch(to, false); await _frames(8)

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _ok(what: String, ok: bool) -> void:
	print("ok   " if ok else "FAIL ", what)
	if not ok: fails += 1
