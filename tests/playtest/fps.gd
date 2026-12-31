extends "res://tests/playtest/fingers.gd"
## The same few seconds at any frame rate: how far a thumb takes you, how long a switch stays on, how fast somebody
## comes after you, how long a ride, a fight's first turn and a fade take. Run it with --fixed-fps 30, 60, 90 and 120
## and compare the lines (batch.py fps does).

var hz := 60.0
func _ready() -> void:
	OS.add_logger(ears)
	set_process(false)
	G.testing = true
	for x: String in OS.get_cmdline_user_args(): if x.is_valid_int(): hz = float(x)
	get_window().size = Vector2i(720, 1280)
	M = load("res://main.tscn").instantiate()
	add_child(M)
	M.set_meta("look", true)
	Content.read()
	G.reset()
	G.step = Content.index_of("canteen")
	G.has_temp = true
	G.flags.merge({"walked": true, "alley_clear": true, "told_ping": true})
	M.level_to("trace", 8); M.level_to("temp", 8)
	G.map = "vi"
	G.pos = Maps.marker("vi", "@")
	M.begin(true)
	await _secs(1.5)
	var out := {}
	# a thumb pushes up for a second and a half
	var a: Vector2 = M.world.player.position
	_touch(Vector2(360, 900), true); await _frames(1)
	var e := InputEventScreenDrag.new()
	e.position = get_viewport().get_screen_transform() * Vector2(360, 780)
	e.relative = Vector2(0, -120)
	Input.parse_input_event(e)
	await _secs(1.0)
	out.walked = roundi(a.distance_to(M.world.player.position))
	_touch(Vector2(360, 780), false)
	await _secs(.5)
	# a switch that turns itself off
	M.world.timers["fpstest"] = 3.0
	G.flags["fpstest"] = true
	out.switch = await _until(func(): return not G.flags.has("fpstest"))
	# a door, there and back
	M.go("office", "@")
	out.door = await _until(func(): return not M.moving)
	# a train
	M._swap("city", City.stop("4") + Vector2(0, 80))
	await _secs(.5)
	M.world.ride("4", "7")
	out.ride = await _until(func(): return not M.world.riding)
	# a fight, from the start until somebody else has had a turn and it is our move again
	M.battle("blg4", "", 0)
	out.fight_opens = await _until(func(): return M.btl and M.btl.menu in ["cmd", "coach"])
	if M.btl:
		for i in 60:
			if M.btl.menu == "coach": M.btl.choose("ok")
			await _frames(1)
		out.bpm = M.btl.bpm
	print("FPS ", JSON.stringify(out), " errors ", ears.heard.size())
	get_tree().quit()

func _secs(s: float) -> void: await _frames(roundi(s * hz))

func _until(f: Callable) -> float:
	var n := 0
	while not f.call() and n < hz * 90:
		n += 1
		await get_tree().process_frame
	return snappedf(n / hz, .1)
