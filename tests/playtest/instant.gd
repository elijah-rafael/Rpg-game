extends "res://tests/players.gd"
## Two taps in one frame: a slow phone hands over a quick double tap all at once, before anything has been drawn again, so
## the second tap still finds the old buttons. It must never pay twice, count twice or break anything.
##   godot --headless --fixed-fps 60 --path . res://tests/playtest/instant.tscn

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
	G.reset()
	G.step = Content.index_of("gather")
	G.has_temp = true
	G.map = "office"
	G.pos = Maps.marker("office", "@")
	G.flags["walked"] = true
	M.begin(true)
	await _frames(60)

	# a flag that is sold once
	G.tokens = 5000
	M.shop("hatter")
	await _frames(40)
	await _twice(M.screens, "_buy_flag", "dryrun")
	_ok("a flag tapped twice is bought once, for its price", G.flag_gear.has("dryrun") and G.tokens == 5000 - G.price(140), "%d tokens left of 5000" % G.tokens)
	M.screens.out(0)
	await _frames(10)
	# the last one of an upgrade, and the price that goes up
	G.tokens = 90000
	M.shop("saas")
	await _frames(40)
	var p: int = G.upgrade_price("core")
	await _twice(M.screens, "_buy_up", "core")
	var paid: int = 90000 - G.tokens
	_ok("an upgrade tapped twice costs what two cost, or what one costs", paid == p and G.n("up_core") == 1 or G.n("up_core") == 2 and paid == p * 3, "%d bought, %d paid, the first is %d" % [G.n("up_core"), paid, p])
	G.vars["up_core"] = Data.UPGRADES.core[4] - 1
	await _frames(5)
	await _twice(M.screens, "_buy_up", "core")
	_ok("never more of an upgrade than there are", G.n("up_core") <= Data.UPGRADES.core[4], "%d of %d" % [G.n("up_core"), Data.UPGRADES.core[4]])
	M.screens.out(0)
	await _frames(10)
	# the last thing in the bag
	G.party.trace.mhp = 500
	G.party.trace.hp = 100
	G.items = {"hotfix": 1}
	M.open_menu()
	await _frames(20)
	M.menu.tab = "items"
	await _frames(5)
	await _twice(M.menu, "_use", "hotfix")
	_ok("one hotfix heals once", G.party.trace.hp == 130 and G.count("hotfix") == 0, "HP 100 is now %d" % G.party.trace.hp)
	M.menu.close()
	await _frames(20)
	# questions: answers that lead straight to the next question
	var loops := 0
	var again := 0
	var broke := []
	for l: String in Content.blocks:
		for x in _asks(Content.tree(l)):
			for i in x[2].size():
				var arm: Array = x[2][i]
				if not arm[2] or not G.cond(arm[1]): continue
				loops += 1
				ears.heard.clear()
				var one := [x[0], x[1], [], null]
				for a in x[2]: one[2].append([a[0], a[1], a[2], a[3] if a != arm else [], a[4]])
				var d = M.dlg.get_script().new()
				M.dlg.get_parent().add_child(d)
				d.set("M", M)
				d.active = true
				d.visible = true
				d._ask(one)
				await _frames(2)
				await _frames(24)
				var n: int = d.choices.size()
				if d.hits.size() >= n and n > 0:
					var at: Vector2 = d.hits[n - 1][0].get_center()
					var before: String = d.choices[n - 1][0]
					d.tap(at)
					if d.mode == "pick" and d.choices.size() > 0:
						again += 1
						var took := [false]
						d.chosen.connect(func(_i): took[0] = true, CONNECT_ONE_SHOT)
						d.tap(at)
						if took[0] or not ears.heard.is_empty(): broke.append(before)
				d.queue_free()
				await _frames(1)
	ears.heard.clear()
	_ok("the next question is never answered by the tap on the last one (%d tried, %d come straight back)" % [loops, again], broke.is_empty(), str(broke.size()))
	# tapping fast through the lines: the question that comes up must not be answered by that
	var hasty := 0
	var asked := 0
	for l in ["pam", "auctioneer", "init"]:
		if not Content.blocks.has(l): continue
		for every in [3, 6, 9]:
			var d = M.dlg.get_script().new()
			M.dlg.get_parent().add_child(d)
			d.active = true
			d.visible = true
			var took := [false]
			d.chosen.connect(func(_i): took[0] = true)
			d._ask([0, "\"A line?\"", [["\"One\"", "", false, [], 0], ["\"Two\"", "", false, [], 1], ["\"Three\"", "", false, [], 2]], null])
			asked += 1
			for k in 18:
				await _frames(1)
				if k % every == 0:
					for h in d.hits.slice(0, 1): _finger(d, h[0].get_center())
			hasty += int(took[0])
			await _frames(20)
			for h in d.hits.slice(0, 1): _finger(d, h[0].get_center())
			if not took[0]: hasty += 100         # and after that it does answer
			d.queue_free()
	_ok("a question is not answered by somebody tapping their way through the lines (%d tried)" % asked, hasty == 0 and asked > 0, str(hasty))
	# the home screen: its buttons rise into place, and "New case" must not slide under a thumb that went down on "Continue"
	var other := 0
	var none := 0
	var over := 0
	var held := 0
	for size: Vector2i in [Vector2i(720, 1280), Vector2i(720, 1600), Vector2i(1536, 2048)]:
		get_window().size = size
		for wait in [0, 3, 6, 10, 15, 20, 26, 34, 45]:
			for hold in [1, 6, 14, 30]:
				var z := Screens.new()
				M.screens.get_parent().add_child(z)
				await _frames(1)
				var got := [null]
				z.chose.connect(func(v): got[0] = v)
				z.open("title")
				z.art.t = TitleArt.HOLD + .69          # just before they appear
				for k in 200:
					await _frames(1)
					if _spot(z, "continue") != null: break
				await _frames(wait)
				var at = _spot(z, "continue")
				_press(z, at, true)
				await _frames(hold)
				_press(z, at, false)
				await _frames(2)
				held += 1
				other += int(got[0] != null and str(got[0]) != "continue")
				if got[0] == null:
					await _frames(40)
					_finger(z, _spot(z, "continue"))
					await _frames(2)
					none += int(str(got[0]) != "continue")
				# and the hasty tap after it on "Start a new case?"
				got[0] = null
				z.open("confirm", {"text": "", "sub": "", "yes": "Start over", "no": "Keep it"})
				await _frames(hold)
				_finger(z, _spot(z, true))
				await _frames(2)
				over += int(got[0] != null and hold < 20)
				z.queue_free()
	get_window().size = Vector2i(720, 1280)
	_ok("a thumb on Continue never presses New case (%d presses)" % held, other == 0 and none == 0, "%d wrong, %d dead" % [other, none])
	_ok("a hasty tap does not start the story over", over == 0, str(over))
	# the tap that solves a minigame, twice
	var odd := {}
	var done := 0
	for id: String in Puzzle.all:
		ears.heard.clear()
		var z := Puzzle.new()
		add_child(z)
		z.start(id, [])
		await _frames(2)
		for i in 900:
			if z.over > 0 or not z.is_processing(): break
			if z.kind == "echo":
				if z.s.show > 0 or z.s.i < z.s.round:
					await _frames(1)
					continue
				_double(z, "_key", z.s.seq[z.s.at])
			else:
				z.hint()
				if z.glow.is_empty(): 
					await _frames(1)
					continue
				for g in z.glow.duplicate():
					await _frames(1)
					_double(z, g[0], g[1])
			while not ears.heard.is_empty(): odd[z.kind + ": " + ears.heard.pop_front().left(110)] = id
			await _frames(1)
		done += int(z.over > 0)
		z.queue_free()
		await _frames(1)
	_ok("every tap on the way to solving a minigame, twice (%d solved)" % done, odd.is_empty(), str(odd))
	print("INSTANT TEST %s" % ("ok" if fails == 0 else "%d problems" % fails))
	get_tree().quit(1 if fails else 0)

func _asks(b: Array) -> Array:
	var out := []
	for x in b:
		if x[0] == "if":
			for arm in x[1]: out.append_array(_asks(arm[1]))
		elif x[0] == "ask":
			out.append(x)
			for a in x[2]: out.append_array(_asks(a[3]))
	return out

func _double(ui, m: String, arg) -> void:
	for h in ui.hits:
		if h[1].is_valid() and str(h[1].get_method()) == m and (arg == null or h[1].get_bound_arguments() == [arg]):
			var p: Vector2 = h[0].get_center()
			ui.tap(p)
			ui.tap(p)
			return

## Down, up, down, up, on the same button, with real touches in one frame.
func _twice(ui, m: String, arg) -> void:
	for h in ui.hits:
		if h[1].is_valid() and str(h[1].get_method()) == m and arg in h[1].get_bound_arguments():
			var p: Vector2 = h[0].get_center()
			for k in 2:
				_real(p, true)
				_real(p, false)
			await _frames(3)
			return
	_ok("there is a button for %s %s" % [m, arg], false)

func _real(p: Vector2, on: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.pressed = on
	e.position = get_viewport().get_screen_transform() * p
	Input.parse_input_event(e)

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _ok(what: String, good: bool, more := "") -> void:
	if not good: fails += 1
	print("%s %s%s" % ["ok  " if good else "FAIL", what, "" if good else "   " + more])

func _spot(ui, arg):
	for h in ui.hits:
		if h[1].is_valid() and h[1].get_bound_arguments() == [arg]: return h[0].get_center()
	return null

func _press(ui, p: Vector2, on: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.pressed = on
	e.position = p
	ui._input(e)

func _finger(ui, p: Vector2) -> void:
	_press(ui, p, true)
	_press(ui, p, false)
