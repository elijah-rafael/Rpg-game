extends "res://tests/touch.gd"
# The credits, opened from the title and closed again with real taps.
# Nothing is drawn between the pictures, to be quick: that needs --fixed-fps 60, and has to go if the game ever gets GPU particles.
# xvfb-run godot --fixed-fps 60 --path . --resolution 720x1600 res://tests/credits.tscn -- [OUT_DIR] [notch]

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() else ""
	if a.size() > 1: Ui.notch = Vector2(float(a[1]), 40)
	M = load("res://main.tscn").instantiate()
	add_child(M)
	var S: Screens = M.screens
	RenderingServer.render_loop_enabled = false
	while S.art.t < 3 or S.hits.is_empty(): await get_tree().process_frame
	var C: Credits = S.credits
	var v := S.view()
	var button: Vector2 = S.hits.filter(func(h): return h[1] == S._credits)[0][0].get_center()
	check(button.x > v.x * .8 and button.y < v.y * .15, "the button is at the top right")
	var foot := Vector2(v.x / 2, v.y - Ui.bot() - 58)
	await snap("title")
	await tap(button)
	await wait(.5)
	check(C.visible and not S.art.visible, "a tap at the top right opens the credits")
	await snap("credits")
	for r in C.rows:
		var f: Font = G.disp if r[0] == Credits.HEAD else G.bold if r[0] in [Credits.NAME, Credits.BUTTON] else G.font
		for ch in r[1]:
			if f.has_char(ch.unicode_at(0)) or ch == "\n": continue
			check(false, "no letter for " + ch)
	for ch in "© 2027 Mijatović": check(G.font.has_char(ch.unicode_at(0)), "the letter " + ch)
	check(C.rows.any(func(r): return "mislav.org" in r[1]), "the website is there")
	var n := 1
	while C.scroll < C.scroll_max:
		C.scroll = minf(C.scroll_max, C.scroll + C.body.size.y - 60)
		await wait(.1)
		n += 1
		await snap("credits%d" % n)
	C.scroll = 0
	await wait(.1)
	await flick(Vector2(v.x / 2, v.y * .7), -40, 6)
	check(C.scroll > 100, "a finger moves the page")
	C.fling = 0
	for r in C.rows:
		if r[0] == Credits.BUTTON: C.scroll = r[2] - 200
	await wait(.1)
	var was := C.scroll
	var line: Array = C.rows.filter(func(r): return r[0] == Credits.BUTTON)[0]
	await tap(Vector2(v.x / 2, C.body.position.y + line[2] - C.scroll + 38))
	await wait(.4)
	check(C.page == "all" and C.rows.size() > 200, "the licences open (%d rows, %d high)" % [C.rows.size(), C.tall])
	var t0 := Time.get_ticks_usec()
	C._lay(v.x - 88)
	print("laying them out takes %d ms" % ((Time.get_ticks_usec() - t0) / 1000))
	check(C.rows.any(func(r): return "Oxanium" in r[1]), "the licence of the fonts is there")
	await snap("licences")
	C.scroll = C.scroll_max / 2
	await wait(.1)
	await snap("licences2")
	await tap(foot)
	await wait(.3)
	check(C.visible and C.page == "" and absf(C.scroll - was) < 2, "Back returns to where the credits were")
	await tap(foot)
	await wait(.3)
	check(not C.visible and S.art.visible and S.mode == "title", "Back again returns to the title")
	await tap(button)
	await wait(.3)
	M.screens.back()
	await wait(.2)
	check(not C.visible, "the phone's own back button closes it")
	await tap(Vector2(v.x / 2, v.y - Ui.bot() - v.y * .05 - 50))
	await wait(.15)
	await tap(button)             # while the title fades away
	await wait(1.5)
	check(S.mode != "title" or not S.visible, "the title still works afterwards")
	check(not C.visible, "a late tap on Credits does not open it over the game")
	print("CREDITS TEST ", "ok" if fails == 0 else "%d problems" % fails)
	get_tree().quit(fails)

func snap(n: String) -> void:
	if out == "": return
	RenderingServer.render_loop_enabled = true
	for i in 4: await get_tree().process_frame
	await super(n)
	RenderingServer.render_loop_enabled = false
