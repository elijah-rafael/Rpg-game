extends "res://tests/bot.gd"
## Does the game keep more and more in memory? Does everything one can do again and again, and looks at what stays:
##   godot --headless --fixed-fps 30 --path . res://tests/leak.tscn -- 1 .08 calm [only:fight,room] [rounds:N]
## Every part is done N times and a few to fill what is kept on purpose, then N times more. What each of those adds is printed;
## more than about 1,500 bytes each time, again and again, is a leak (a few sounds and notes come and go). With xvfb-run and no --headless it also
## counts what is on the graphics card.

const MON := [Performance.MEMORY_STATIC, Performance.OBJECT_COUNT, Performance.OBJECT_RESOURCE_COUNT, Performance.OBJECT_NODE_COUNT, Performance.OBJECT_ORPHAN_NODE_COUNT, Performance.RENDER_TEXTURE_MEM_USED, Performance.RENDER_BUFFER_MEM_USED]
const HOME := Vector2(1338, 5290)
var rounds := 10
var bad := 0
var story := []

func _ready() -> void:
	super()
	_all.call_deferred()

## The bot only fights, reads and shops here. Where to go is decided below.
func _process(dt: float) -> void:
	t += dt
	if M.btl or M.dlg.active:
		step = G.step
		super(dt)
	elif was != "":
		was = ""
		b = null

func _still(n := 6) -> void:
	for i in n: await get_tree().process_frame

func _free() -> void:
	while M.moving or M.btl or M.dlg.active or M.world == null or M.world.busy: await get_tree().process_frame
	await _still()

## Always from the same spot, and only when the last sounds are over: those play in real time, whatever the clock says.
func _look() -> Array:
	if M.world.id != "city" or M.world.player.position.distance_to(HOME) > 40: M._swap("city", HOME)
	await _still(60)
	OS.delay_msec(1200)
	await _still(20)
	return MON.map(func(m): return Performance.get_monitor(m))

func _all() -> void:
	await _free()
	_skip_to(Content.steps[45].id)
	M._swap("city", G.pos)
	G.settings.assist = true
	if OS.get_cmdline_user_args().has("mute"): G.settings.sfx = 0.0
	var only := []
	for x in OS.get_cmdline_user_args():
		if x.begins_with("only:"): only = Array(x.substr(5).split(","))
		if x.begins_with("rounds:"): rounds = int(x.substr(7))
	var parts := {"nothing": _nothing, "fight": _a_fight, "lost": _lost, "flee": _flee, "room": _rooms, "tour": _tour, "talk": _talk, "listen": _listen, "menu": _menu, "puzzle": _puzzles, "shop": _shops,
		"train": _ride, "walk": _walk, "street": _street, "popups": _popups, "retitle": _retitle, "songs": _songs}
	for k in parts:
		if not only.is_empty() and not k in only: continue
		for i in 3 + rounds: await parts[k].call(i)
		var a: Array = await _look()
		var rss := _rss()
		if OS.get_cmdline_user_args().has("fonts"): print("         letters: ", _letters())
		for i in rounds: await parts[k].call(3 + rounds + i)
		var z: Array = await _look()
		var d := range(a.size()).map(func(i): return (z[i] - a[i]) / rounds)
		var leak: bool = (d[0] > 1500 and z[0] - a[0] > 150000) or z[1] - a[1] > 30 or d[5] > 20000 or d[6] > 20000
		if leak: bad += 1
		if OS.get_cmdline_user_args().has("fonts"): print("         letters: ", _letters())
		print("%s %-8s each time: %8d bytes  %5.1f objects  %5.1f resources  %5.1f nodes  %5.1f orphans  | card: textures %7d  buffers %7d | program %+d KB in all, now %d MB" % ["GROWS" if leak else "ok   ", k, d[0], d[1], d[2], d[3], d[4], d[5], d[6], _rss() - rss, _rss() / 1024])
	print("LEAK TEST ", "ok" if bad == 0 else "%d parts grow" % bad)
	get_tree().quit(bad)

func _rss() -> int:
	for l in FileAccess.get_file_as_string("/proc/self/status").split("\n"):
		if l.begins_with("VmRSS"): return int(l)
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)
	while f and not f.eof_reached():
		var l := f.get_line()
		if l.begins_with("VmRSS"): return int(l)
	return 0

## [sizes, pictures of letters, letters] each font has made so far. They stay, so there must be an end to them.
func _letters() -> Array:
	return [G.font, G.bold, G.disp].map(func(f):
		var n := [0, 0, 0]
		for z in f.get_size_cache_list(0):
			n[0] += 1
			n[1] += f.get_texture_count(0, z)
			n[2] += f.get_glyph_list(0, z).size()
		return n)

func _nothing(_i: int) -> void:
	await _still(300)

func _battle(enc: String) -> String:
	var party: Dictionary = G.party.duplicate(true)
	var items: Dictionary = G.items.duplicate()
	G.heal_all()
	var r: String = await M.battle(enc, "", 0, true)
	G.party = party
	G.items = items
	return r

func _a_fight(_i: int) -> void:
	seed(5)
	rng.seed = 5
	skill = .01
	await _battle("firewall")

func _lost(_i: int) -> void:
	seed(6)
	_battle("collector")
	while not M.btl: await get_tree().process_frame
	await _still(60)
	for p in G.who(): G.party[p].hp = 1
	skill = 9.0
	while not M.screens.visible: await get_tree().process_frame
	skill = .01
	M.screens.out("home")
	await _still(120)
	M._swap("city", G.pos if G.map == "city" else HOME)

func _flee(_i: int) -> void:
	seed(7)
	_battle("firewall")
	while not M.btl: await get_tree().process_frame
	await _still(200)
	var x = M.btl
	x.over = true
	x.done.emit("flee")
	await _free()

func _rooms(_i: int) -> void:
	var ids := Content.rooms.keys()
	for j in 6:
		M._swap(ids[j * 71 % ids.size()], "@")
		await _still(12)
	M._swap("city", HOME)
	await _still(12)

## Other rooms every time, and below other people's lines.
func _tour(i: int) -> void:
	var ids := Content.rooms.keys()
	for j in 15:
		M._swap(ids[(i * 15 + j) % ids.size()], "@")
		await _still(5)

func _listen(i: int) -> void:
	await _talk(-1)
	var flags: Dictionary = G.flags.duplicate()
	for j in 30: await M.dlg.run(story[(i * 30 + j) % story.size()])
	G.flags = flags
	await _free()

func _talk(_i: int) -> void:
	seed(8)
	if story.is_empty():
		for l in Content.blocks:
			var s := "\n".join(Content.blocks[l])
			if not "!" in s and not "?" in s and s.length() > 200: story.append(l)
	var flags: Dictionary = G.flags.duplicate()
	for j in 12: await M.dlg.run(story[j % story.size()])      # few are this long since the talk got shorter
	G.flags = flags
	await _free()

func _menu(_i: int) -> void:
	M.open_menu()
	await _still(5)
	for x in CaseFile.TABS:
		M.menu.tab = x[0]
		await _still(6)
	M.menu.closed.emit()
	await _still()

func _puzzles(_i: int) -> void:
	Puzzle.read()
	M.set_meta("look", true)      # or a puzzle counts as solved at once when testing
	var had := {}
	for id in Puzzle.all:
		var k: String = Puzzle.all[id].kind
		if had.has(k): continue
		had[k] = true
		M.puzzle(id, [])
		await _still(10)
		var x: Puzzle = null
		for c in M.layers[9].get_children():
			if c is Puzzle and not c.is_queued_for_deletion(): x = c
		x.hint()
		await _still(10)
		x.done.emit(false)
		await _still(3)

func _shops(_i: int) -> void:
	for id in Data.SHOPS:
		M.shop(id)
		await _still(8)
		M.screens.out(0)
		await _still(3)

func _ride(i: int) -> void:
	M.world.busy = true
	await M.world.ride(["4", "2", "9", "7"][i % 4], ["2", "9", "7", "4"][i % 4])
	M.world.busy = false
	await _still()

## Right across the city, faster than anybody can run.
func _walk(_i: int) -> void:
	var way := [City.stop("4"), City.stop("1"), City.stop("2"), City.stop("3"), City.stop("9"), City.stop("8"), City.stop("7"), City.stop("4")]
	var w = M.world
	w.busy = true
	for k in range(1, way.size()):
		var n := int(way[k - 1].distance_to(way[k]) / 60)
		for j in n:
			w.player.position = way[k - 1].lerp(way[k], float(j) / n)
			w.cam.position = w.cam_clamp(w.player.position)
			if j % 20 == 0: w.ping()
			await get_tree().process_frame
	w.busy = false
	M._swap("city", HOME)
	await _still(60)

func _street(_i: int) -> void:
	M.world.busy = true      # nobody starts a fight
	await _still(900)
	M.world.busy = false

func _popups(_i: int) -> void:
	for j in 6:
		M.toast("Something to read, number %d" % j)
		M.hint("Something else")
		M.flash()
		M.chapter(2)
		for n in ["ping", "coin", "quest"]: Snd.play_at(n, .1)
		await _still(20)
	await _still(240)

func _retitle(_i: int) -> void:
	G.save_game()
	await M.to_title()
	await _still(30)
	M.screens.out("continue")
	while M.world == null: await get_tree().process_frame
	await _free()

func _songs(_i: int) -> void:
	for n in ["noir", "hills", "ports", "names", "tmp"]:
		Snd.music(n)
		await _still(60)
	Snd.music(M.place_music())
	await _still(60)
