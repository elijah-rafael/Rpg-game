extends Node
## Owns the screens and moves between them.

var world: World
var city: World
var hud: Hud
var dlg: Dlg
var menu: CaseFile
var screens: Screens
var btl: Battle
var weather: ColorRect
var fader: ColorRect
var card: Ui
var board: CaseBoard
var puzzle_now: Puzzle
var card_text := ["", "", ""]
var card_a := 0.0
var card_done := false
var moving := false
var layers := {}

func _layer(n: int) -> CanvasLayer:
	if not layers.has(n):
		var l := CanvasLayer.new()
		l.layer = n
		add_child(l)
		layers[n] = l
	return layers[n]

func _ready() -> void:
	G.main = self
	Content.read()
	get_tree().set_auto_accept_quit(true)
	weather = ColorRect.new()
	weather.set_anchors_preset(Control.PRESET_FULL_RECT)
	weather.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wm := ShaderMaterial.new()
	wm.shader = load("res://shaders/weather.gdshader")
	weather.material = wm
	_layer(1).add_child(weather)
	hud = Hud.new()
	_layer(5).add_child(hud)
	dlg = Dlg.new()
	_layer(8).add_child(dlg)
	screens = Screens.new()
	screens.visible = false
	_layer(12).add_child(screens)
	board = CaseBoard.new()
	_layer(13).add_child(board)
	fader = ColorRect.new()
	fader.color = Color(.01, .013, .025, 1)
	fader.set_anchors_preset(Control.PRESET_FULL_RECT)
	fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer(20).add_child(fader)
	card = Ui.new()
	card.draw.connect(_draw_card)
	_layer(21).add_child(card)
	# after add_child: becoming ready switches input back on, and this layer would eat every tap
	card.set_process_input(false)
	hud.visible = false
	weather.visible = false
	if not G.testing:
		title()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and hud:
		hud.release()          # a thumb that was down when a call came in never comes up again
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if world and btl == null and (not world.busy or menu) and not moving:
			G.save_game()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if board.visible:
			board.close()
		elif card_a > .9:
			card_done = true
		elif screens.visible:
			screens.back()
		elif puzzle_now:
			puzzle_now.back()
		elif world and world.riding:
			world.rides.skip = true
		elif btl and btl.practice:
			if btl.menu == "practice":
				btl.choose("done")
		elif menu:
			if not moving and not menu.back():
				menu.close()
		elif world and not world.busy and not moving and btl == null:
			open_menu()

func _process(dt: float) -> void:
	if world:
		G.playtime += dt
		weather.material.set_shader_parameter("cam", world.cam.position)
		weather.material.set_shader_parameter("size", get_viewport().get_visible_rect().size)
		if not moving and btl == null and world.exit_check() != "":
			leave_room()

# ------------------------------------------------------------------ small things scripts ask for

func pause(s: float) -> void:
	await get_tree().create_timer(s).timeout

## Two at a time happen, when somebody taps a door while the last screen is still coming up. The later one wins.
var fades := 0
func fade(a: float, s: float) -> void:
	fades += 1
	var me := fades
	var from := fader.color.a
	var k := 0.0
	while k < s:
		await get_tree().process_frame
		k += get_process_delta_time()
		if me == fades:
			fader.color.a = lerpf(from, a, minf(1, k / s))
	if me == fades:
		fader.color.a = a

func flash() -> void:
	var r := ColorRect.new()
	r.color = Color(.9, .95, 1, .9)
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer(19).add_child(r)
	var tw := create_tween()
	tw.tween_property(r, "color:a", 0.0, .7)
	tw.tween_callback(r.queue_free)

## A pop-up about something you got. It stays for as long as it takes to read, and that only counts while nothing else
## wants your attention (src/hud.gd). When there are more than fit, the rest wait for their turn.
func toast(s: String) -> void:
	hud.toasts.append([s, 4.0 + s.length() * .08])
	if hud.toasts.size() > 12:
		hud.toasts.pop_front()

func hint(s: String) -> void:
	hud.tip = s
	hud.tip_t = 9.0

## A new chapter: its name and the story so far, until you tap.
func chapter(ch: int) -> void:
	card_text = ["chapter %d" % ch, Content.chapters[ch], Content.recaps.get(ch, "")]
	card.hits.clear()
	card_done = false
	card.set_process_input(true)
	card.hit(Rect2(Vector2.ZERO, card.view()), func(): card_done = card_a > .9)
	Snd.play("quest", -4)
	var tw := create_tween()
	tw.tween_property(self, "card_a", 1.0, .02 if G.testing else .7)
	await tw.finished
	card.t = 0
	while not card_done and not (G.testing and not has_meta("look")):
		await get_tree().process_frame
	card.set_process_input(false)
	tw = create_tween()
	tw.tween_property(self, "card_a", 0.0, .02 if G.testing else .5)
	await tw.finished

func _draw_card() -> void:
	if card_a <= 0:
		return
	var v := card.view()
	var y := v.y * .36
	card.draw_rect(Rect2(Vector2.ZERO, v), Color(.008, .012, .024, card_a * .96))
	Art.text(card, G.font, Vector2(v.x / 2, y - 72), card_text[0], 24, Color(.6, .8, 1, card_a * .8), 1)
	Art.text(card, G.disp, Vector2(v.x / 2, y), card_text[1], Ui.fit(G.disp, card_text[1], 72, v.x - 70), Color(.88, .95, 1, card_a), 1)
	card.draw_line(Vector2(v.x / 2 - 220 * card_a, y + 28), Vector2(v.x / 2 + 220 * card_a, y + 28), Color(Art.BLUE, card_a), 2)
	Art.text(card, G.font, Vector2(v.x / 2, y + 86), "The story so far", 19, Color(Art.AMBER, card_a * .9), 1)
	card.cpara(y + 106, card_text[2], v.x - 110, 24, Color(1, 1, 1, card_a * .95))
	if card.t > .6:
		Art.text(card, G.font, Vector2(v.x / 2, v.y - Ui.bot() - 90), "Tap to go on", 21, Color(1, 1, 1, card_a * (.55 + .25 * sin(card.t * 3))), 1)

## The case board, over everything, until you go back.
func open_board() -> void:
	Snd.play("open", -8)
	board.open()
	if G.testing and not has_meta("look"):
		board.close()
		return
	await board.closed

## Walking across an avenue into another part of town.
func enter_sector(id: String) -> void:
	var d := City.info(id)
	var risky := City.dangerous(id)
	hud.show_place(d[0], "DANGEROUS" if risky else d[1], Color("ff5060") if risky else Color.WHITE)
	G.flags["seen_" + id] = true
	if risky and not G.flags.has("warned_" + id):
		G.flags["warned_" + id] = true
		hint("The trouble around here is too strong for you. Come back when you're stronger.")
	if world and not world.busy:
		Snd.music(place_music())

func place_music() -> String:
	if world == null:
		return "title"
	return Tunes.here(world)

func level_to(p: String, lv: int) -> void:
	while G.party[p].lv < lv:
		G.grow(p)

## Experience from anything but a fight.
## Whoever is ahead of the story learns less from it, and whoever is behind learns more, so that side cases help
## without making the rest of the game a walk.
func gain_xp(n: int) -> void:
	var got := int(n * G.pace())
	if G.testing: tally("told", got)
	toast("+%d XP" % got)
	if G.earn(got) > 0:
		hud.cheer()

## For tests/bot.gd: where the experience on the way through each level came from.
var ledger := {}
func tally(what: String, xp: int) -> void:
	var l: Dictionary = ledger.get_or_add(int(G.party.trace.lv), {})
	l[what] = l.get(what, 0) + xp
	l["n_" + what] = l.get("n_" + what, 0) + 1

# ------------------------------------------------------------------ places

## These two outlive the room they started in: a script may warp away and free it.
func use(e: Ent) -> void:
	if e.d.t == "station":
		await station(e)
	else:
		await dlg.run(e.d.s)
	if world:
		world.busy = false
		world.safe_t = maxf(world.safe_t, 1.0)
		if btl == null and not moving:
			Snd.music(place_music())
			G.save_game()     # closing the app never costs more than the last conversation

func locked(label: String) -> void:
	await dlg.run(label)
	if world:
		world.busy = false

func puzzle(kind: String, args: Array) -> bool:
	hud.release()
	var p := Puzzle.new()
	_layer(9).add_child(p)
	p.start(kind, args)
	puzzle_now = p
	var ok: bool = await p.done
	puzzle_now = null
	p.queue_free()
	return ok

func field_fight(e: Ent, how: String) -> void:
	G.save_game()             # a phone may close the app in the middle of the fight
	var res := await battle(e.d.enc, how, e.d.pick)
	if world:
		world.busy = false
		world.safe_t = 2.0
	if is_instance_valid(e):
		if res == "win":
			e.set_meta("gone", true)
			e.gone_t = world.t + 420.0 if e.d.get("wild", false) else 0.0
			if not e.d.get("wild", false):
				G.flags["gone_" + e.d.id] = true
			world.refresh()
			G.save_game()
		elif res == "flee":
			e.stun = 5.0

func go(id: String, at) -> void:
	if moving:
		return
	moving = true
	hud.release()
	await fade(1, .28)
	_swap(id, at)
	await get_tree().process_frame
	await fade(0, .35)
	moving = false

func _swap(id: String, at) -> void:
	var busy_was := world.busy if world else false
	hud.place_t = 0
	if world and world.id == id and id == "city":
		world.place(world.free_spot(at))
	else:
		if world:
			remove_child(world)
			if world != city:
				world.queue_free()
		if id == "city":
			if city == null:
				city = World.new()
				city.build("city")
			world = city
		else:
			G.flags["been_" + id] = true
			world = World.new()
			world.build(id)
		add_child(world)
		move_child(world, 0)
		world.cam.make_current()
		var to: Vector2 = at if at is Vector2 else (world.default_spawn() if at == "@" else Maps.marker(id, at) + Vector2(0, 62))
		world.place(world.free_spot(to))
		world.refresh()
	world.busy = busy_was
	world.visible = true
	world.process_mode = Node.PROCESS_MODE_INHERIT
	world.move = Vector2.ZERO
	G.map = id
	G.pos = world.player.position
	var m: Dictionary = world.m
	weather.material.set_shader_parameter("rain", 1.0 if id == "city" or m.has("outdoor") else 0.0)
	weather.material.set_shader_parameter("dark", .42 if id == "city" else (.95 if m.has("dark") else .60))
	Snd.music(place_music())
	if id != "city":
		hud.show_place(m.name, "")
	elif not G.testing:
		world.sector = City.sector(world.player.position)
	if G.step > 0:
		G.save_game()

func leave_room() -> void:
	var o := Content.way_out(world.id)
	if o[0] == "city":
		var e: Dictionary = Content.by_id.get("to_" + world.id, {})
		go("city", o[1] + e.get("out", Vector2.DOWN) * 30)
	else:
		go(o[0], o[1])

func station(e: Ent) -> void:
	screens.open("train", {"here": e.d.sec})
	var to: String = await screens.chose
	screens.visible = false
	if to != "":
		G.flags["rode"] = true
		Snd.play("sweep", -4)
		hud.place_t = 0
		await world.ride(e.d.sec, to)
		enter_sector(to)

func shop(id: String) -> void:
	screens.open("shop", {"id": id})
	await screens.chose
	screens.visible = false

func open_menu() -> void:
	if menu or world == null or world.busy:
		return
	Snd.play("open", -8)
	world.busy = true
	hud.release()
	menu = CaseFile.new()
	_layer(10).add_child(menu)
	await menu.closed
	menu.queue_free()
	menu = null
	if world:
		world.busy = false

# ------------------------------------------------------------------ fights

func battle(enc: String, how := "", pick := -1, story := false, flag := "") -> String:
	moving = true
	hud.release()
	Snd.play("alert")
	var before: Dictionary = G.party.duplicate(true)
	var items: Dictionary = G.items.duplicate()
	var res := ""
	var talk := dlg.visible
	var tries := 0
	dlg.visible = false
	while true:
		await fade(1, .22)
		world.visible = false
		world.process_mode = Node.PROCESS_MODE_DISABLED
		weather.visible = false
		hud.visible = false
		btl = Battle.new()
		btl.tint = world.accent if world.id != "city" else City.tint(world.player.position)
		_layer(7).add_child(btl)
		btl.mercy = maxf(.52, 1.0 - tries * .16)   # every retry hits a little softer, and has less to hit (Battle._add_foe)
		btl.start(enc, how, pick)
		if flag != "":
			# what changes in the street changes while nobody is looking at it
			G.flags[flag] = true
			world.refresh()
		fade(0, .3)
		res = await btl.done
		if res == "win":
			for f in btl.foes:
				G.beaten[f.n] = int(G.beaten.get(f.n, 0)) + 1
		if res != "lose":
			break
		btl.queue_free()
		btl = null
		Snd.music("")
		screens.open("over", {"story": story, "later": enc != "scrubber_first"})
		var c: String = await screens.chose
		screens.visible = false
		G.party = before.duplicate(true)
		G.items = items.duplicate()
		for p in G.party:
			G.party[p].hp = G.party[p].mhp
			G.party[p].cyc = G.party[p].mcyc
		how = ""
		tries += 1
		if c == "assist":
			G.settings.assist = true
			G.save_settings()
		if c in ["home", "later"]:
			res = c
			break
	await fade(1, .22)
	for p in G.who():
		G.party[p].hp = maxi(1, G.party[p].hp)      # whoever was down when you ran gets up again, just
	if btl:
		btl.queue_free()
		btl = null
	world.visible = true
	world.process_mode = Node.PROCESS_MODE_INHERIT
	weather.visible = true
	hud.visible = true
	dlg.visible = talk
	Snd.music(place_music())
	moving = false
	if res == "home":
		G.heal_all()
		_swap("office", "@")
	await fade(0, .25)
	return res

## Opened from the case file. Whatever happens in there, everything is put back afterwards.
func practice() -> void:
	if btl or moving or menu == null:
		return
	moving = true
	var party: Dictionary = G.party.duplicate(true)
	var items: Dictionary = G.items.duplicate()
	await fade(1, .2)
	menu.visible = false
	world.visible = false
	world.process_mode = Node.PROCESS_MODE_DISABLED
	weather.visible = false
	hud.visible = false
	G.heal_all()
	btl = Battle.new()
	btl.tint = Art.BLUE
	_layer(7).add_child(btl)
	btl.start_practice()
	fade(0, .25)
	await btl.done
	await fade(1, .2)
	btl.queue_free()
	btl = null
	G.party = party
	G.items = items
	world.visible = true
	world.process_mode = Node.PROCESS_MODE_INHERIT
	weather.visible = true
	hud.visible = true
	menu.visible = true
	Snd.music(place_music())
	moving = false
	await fade(0, .2)

# ------------------------------------------------------------------ start and end

func title() -> void:
	Snd.music("title")
	fade(0, .8 if screens.art.seen else 0.0)
	while true:
		screens.open("title")
		var c: String = await screens.chose
		if c == "continue":
			await fade(1, .4)
			screens.visible = false
			if G.load_game():
				begin(true)
				return
			fade(0, .2)
			screens.open("confirm", {"text": "This save can't be read", "sub": "The file is damaged. Nothing has been deleted.", "yes": "Try again", "no": "Back"})
			await screens.chose
			continue
		if G.has_save():
			screens.open("confirm", {"text": "Start a new case?", "sub": "This replaces your saved one.", "yes": "Start over", "no": "Keep it"})
			if not await screens.chose:
				continue
		await fade(1, .5)
		screens.visible = false
		G.reset()
		begin(false)
		return

func begin(loaded: bool) -> void:
	weather.visible = true
	hud.visible = true
	fader.color.a = 1
	var at = G.pos
	_swap(G.map, at)
	if loaded:
		fade(0, .6)
		return
	world.busy = true
	await dlg.run("intro")
	world.busy = false
	G.save_game()

func to_title() -> void:
	if moving:
		return
	moving = true
	await fade(1, .4)
	if menu:
		menu.queue_free()
		menu = null
	_drop_world()
	moving = false
	title()

func _drop_world() -> void:
	hud.visible = false
	weather.visible = false
	hud.release()
	hud.toasts.clear()
	hud.tip_t = 0
	if world and world != city:
		world.queue_free()
	if city:
		city.queue_free()
	city = null
	world = null

## The last page: what somebody outside the machine reads. kind says how it was printed.
func ending(kind: String) -> void:
	dlg.visible = false
	await fade(1, 1.6)
	Snd.music("")
	hud.visible = false
	fade(0, .1)
	await screens.play_terminal(kind)
	await fade(1, 1.5)
	screens.visible = false
	hud.visible = true
	Snd.music("morning")
	moving = false
	_swap("office", "@")
	dlg.visible = true
	fade(0, 1.2)
