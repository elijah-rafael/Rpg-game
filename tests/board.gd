extends "res://tests/touch.gd"
# The case board and the chapter cards, opened by their scripts and closed with real taps.
# godot --headless --path . res://tests/board.tscn

func ok(b: bool, s: String) -> void:
	if not b:
		fails += 1
		print("FAIL ", s)

func _ready() -> void:
	M = load("res://main.tscn").instantiate()
	add_child(M)
	await wait(.5)
	G.reset()
	M._swap("office", Vector2.ZERO)
	await wait(.3)
	var B: CaseBoard = M.board
	# every pin goes up once, inside the frame, and its text fits
	var before := 0
	for st in Content.steps.size() + 1:
		G.step = st
		var up := CaseBoard.pins()
		ok(up.size() >= before, "a pin came off at step %d" % st)
		before = up.size()
	ok(before == Content.pins.size(), "only %d of %d pins go up" % [before, Content.pins.size()])
	var ids := {}
	var spots := {}
	for p in Content.pins:
		ok(not ids.has(p.id) and not spots.has(p.at), "%s is there twice, or on top of another" % p.id)
		ids[p.id] = true
		spots[p.at] = true
		ok(B.frame().grow(-60).has_point(B._spot(p)), "%s hangs over the edge" % p.id)
		ok(G.font.get_multiline_string_size(p.text, HORIZONTAL_ALIGNMENT_LEFT, 650, 21).y < 112, "%s: text too long" % p.id)
	for s in Content.strings:
		ok(ids.has(s[0]) and ids.has(s[1]), "string to nowhere: %s" % str(s))
	# the board in the office, the way a player uses it
	G.step = Content.index_of("cron")
	M.world.busy = true
	M.dlg.run("board")
	await wait(1.0)
	ok(B.visible, "the board did not open")
	await wait(3.5)
	await tap(B._spot(Content.pins[0]))
	ok(B.read == Content.pins[0].id, "a tap on a photo did nothing")
	await tap(Vector2(B.view().x / 2, B.view().y - Ui.bot() - 45))
	await wait(.3)
	ok(not B.visible, "Back did not close it")
	ok(not M.dlg.active, "the talk goes on after the board")
	# a new chapter
	for ch in range(2, 13):
		M.chapter(ch)
		await wait(.8)
		ok(M.card_a > .9, "no card for chapter %d" % ch)
		await wait(.6)
		ok(M.card_a > .9, "the card of chapter %d left by itself" % ch)
		await tap(Vector2(360, 700))
		await wait(.7)
		ok(M.card_a <= 0, "a tap did not close the card of chapter %d" % ch)
	print("BOARD TEST ", "ok" if fails == 0 else "%d problems" % fails)
	get_tree().quit(fails)
