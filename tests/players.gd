extends "res://tests/bot.gd"
# Playtesters who don't behave: the same player as tests/bot.gd, with other habits and with eyes that look for trouble.
#   godot --headless --fixed-fps 30 --path . res://tests/players.tscn -- SEED SKILL KIND [save:FILE] [min:N] [keep:DIR] [every:S] [bot options]
# KIND:
#   story    follows the main case (with "all": every side case too)
#   quitter  the same, but kills the app every S seconds or so, wherever it is, and goes on from the save
#   early    follows the main case, but before every step looks into rooms where the story hasn't been yet and touches
#            everything there: nothing done too early may break what comes later
#   poker    walks up to anything in reach by real touch, tries every answer, plays the puzzles, opens every menu
#   masher   ("hop": somewhere else in the city every minute) taps, drags and presses "back" at random, everywhere, with several fingers
# "shots:DIR" takes a picture every quarter of a minute (with xvfb-run instead of --headless).
# "save:" starts from a saved game, "keep:" writes a copy of the save at every step and closed case.
# Every line that starts with "BUG" is something that should not happen. It ends in "PLAYERS ..." with a count.

class Ears extends Logger:
	var heard := []
	func _log_error(f: String, file: String, line: int, code: String, why: String, _n: bool, _type: int, bt: Array[ScriptBacktrace]) -> void:
		var s := "%s %s" % [code, why]
		for b in bt:
			for i in mini(3, b.get_frame_count()):
				s += " < %s:%d" % [b.get_frame_file(i).get_file(), b.get_frame_line(i)]
		if bt.is_empty(): s += " (%s %s:%d)" % [f, file.get_file(), line]
		# a line of the last page that was still being typed when the app was killed: only happens here
		if "data.tree" in s and "screens.gd" in s or "create_timer" in s: return
		heard.append(s)

var kind := "story"
var args := []
var limit := 1e9
var every := 40.0
var keep := ""
var ears := Ears.new()
var bugs := {}
var next_quit := 0.0
var quits := 0
var loading := 0.0
var held_t := 0.0
var free_t := 0.0
var look_t := 0.0
var place_was := ""
var pos_was := Vector2.ZERO
var labels := {}
var closed := {}
var seen_n := {}
var goal_ent = null
var goal_t := 0.0
var goal_stuck := 0.0
var goal_last := Vector2.ZERO
var touches := []            # [when, event]
var tap_t := 0.0
var ui_t := 0.0
var ui_was := ""
var puzzle_t := 0.0
var trail_ := []             # the last few things done, for the report
var done_n := 0
var no_goal := 0.0
var leaving := false
var shots := ""            # a folder for a picture every so often (needs a window, so xvfb-run)
var shot_n := 0
var shot_t := 0.0
var black := 0.0
var secs := 1e9            # real seconds this run may take

func _ready() -> void:
	OS.add_logger(ears)
	args = Array(OS.get_cmdline_user_args())
	# another phone each time: 16:9, 19.5:9, 20:9, 21:9, a tablet, an unfolded one. Without a window the view would be a square
	get_window().size = [Vector2i(720, 1280), Vector2i(1080, 2340), Vector2i(720, 1600), Vector2i(1080, 2520), Vector2i(1600, 2560), Vector2i(1812, 2176)][int(args[0]) % 6]
	for x: String in args:
		if x in ["story", "quitter", "early", "poker", "masher"]: kind = x
		if x.begins_with("min:"): limit = float(x.substr(4)) * 60
		if x.begins_with("shots:"): shots = x.substr(6)
		if x.begins_with("secs:"): secs = float(x.substr(5))
		if x.begins_with("every:"): every = float(x.substr(6))
		if x.begins_with("keep:"): keep = x.substr(5)
	super()
	for x: String in args:
		if x.begins_with("save:"):
			DirAccess.copy_absolute(x.substr(5), ProjectSettings.globalize_path(G.SAVE))
			_restart(true)
	next_quit = every * rng.randf_range(.3, 1.5)
	if kind in ["poker", "masher"]: M.set_meta("look", true)

func did(s: String) -> void:
	trail_.append(s)
	done_n += 1
	if trail_.size() > 6: trail_.pop_front()

func bug(what: String, more := "") -> void:
	var n: int = bugs.get(what, 0) + 1
	bugs[what] = n
	if n <= 2:
		var w = M.world if M and is_instance_valid(M) else null
		say("BUG %s | %s | step %s map %s at %s dlg '%s' fight %s | %s" % [what, more, Content.steps[G.step].id if G.step < Content.steps.size() else "end", w.id if w else "-", w.player.position.round() if w else "",
			M.dlg.line.left(50) if M.dlg.active else "", M.btl.enc_id if M.btl else "", " / ".join(trail_)])

func finish(how: String) -> void:
	if how == "STUCK": bug("stuck in the story")
	_hear()
	print("PLAYERS %s %s seed %s: %s  %dm, %d kinds of bug, %d quits, %d things done, step %d, level %d, %d fights, %d lost" % [kind, " ".join(args), args[0], how, t / 60, bugs.size(), quits, done_n, G.step, G.party.trace.lv, fights, losses])
	set_process(false)
	get_tree().quit()

func _hear() -> void:
	while not ears.heard.is_empty():
		bug("error " + ears.heard.pop_front())

# ------------------------------------------------------------------ the loop

func _process(dt: float) -> void:
	_hear()
	if t > limit or Time.get_ticks_msec() > secs * 1000:
		finish("time is up")
		return
	if loading > 0:
		loading -= dt
		if loading <= 0: _look_after_loading()
		return
	_watch(dt)
	if shots != "": _picture(dt)
	if kind == "quitter":
		# no patience: a tap skips the train ride
		if M.world and M.world.riding and rng.randf() < .05: _tap(Vector2(300, 600))
		next_quit -= dt
		# nobody quits all the time through the last page, which has to be read in one go
		if next_quit < 0 and not (M.screens.visible and M.screens.mode == "term" and quits % 9 > 0):
			next_quit = every * rng.randf_range(.1, 2)
			_quit()
			return
	match kind:
		"poker":
			t += dt
			_poke(dt)
		"masher":
			t += dt
			_mash(dt)
		_: super(dt)
	if keep != "" and is_processing(): _keep()

func _keep() -> void:
	var n := "%02d_%s" % [G.step, Content.steps[G.step].id if G.step < Content.steps.size() else "end"]
	var c := 0
	if all:
		for id in Content.case_ids:
			if Cases.state(id) == "closed": c += 1
		n = "c%03d_" % c + n
	if closed.has(n) or not _free(): return
	closed[n] = true
	G.save_game()
	DirAccess.copy_absolute(ProjectSettings.globalize_path(G.SAVE), keep + "/" + n + ".json")

func _free() -> bool:
	return M.world != null and not M.world.busy and not M.moving and M.btl == null and not M.dlg.active and M.menu == null and not M.screens.visible

# ------------------------------------------------------------------ too early

var ahead_step := -1
var ahead := []
var touched := {}

func _wants() -> Array:
	if kind != "early" or step < 1 or step >= Content.steps.size(): return super()
	if step != ahead_step:
		ahead_step = step
		ahead = []
		# the rooms of the coming steps, nearest first in the story, and some at random from further on
		var rooms := {}
		for k in range(step, Content.steps.size()):
			if k > step + 3 and rng.randf() > .25: continue
			for w: String in Content.steps[k].find:
				var e = Content.by_id.get(w.get_slice("?", 0))
				if e and e.m != "city": rooms[e.m] = true
		for e in Data.entities():
			if rooms.has(e.m) and e.t in ["npc", "obj"] and touched.get(e.id, -9) < step - 6 and not Cases.points("main").has(e): ahead.append(e)
	ahead = ahead.filter(func(e): return used.get(e.id, 0) == 0 and not nogo.has(e.id) and G.cond(e.c) and not e.get("mute", false) and _open_to(e.m))
	if ahead.is_empty() or step_t > 1500: return Cases.points("main")
	for e in ahead: touched[e.id] = step
	return ahead

func _open_to(id: String) -> bool:
	for r in Content.chain(id):
		var d = Content.by_id.get("to_" + r)
		if d == null or not G.cond(d.c): return false
		var l: String = d.get("b", d.to)
		if Content.locks.has(l) and G.cond(Content.locks[l][0]): return false
	return true

# ------------------------------------------------------------------ killing the app

func _busy_with() -> String:
	if M.screens.visible: return "screen " + M.screens.mode
	if M.menu: return "menu " + M.menu.tab
	if M.btl: return "fight"
	if M.dlg.active: return "talk " + M.dlg.mode
	if M.world and M.world.riding: return "train"
	if M.moving: return "fade"
	return "walk"

func _quit() -> void:
	quits += 1
	var how := rng.randi() % 3
	did("quit %d during %s" % [how, _busy_with()])
	if how > 0: M.notification(NOTIFICATION_APPLICATION_PAUSED)
	if how > 1: M.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	_restart(false)

var saved := {}
func _restart(first: bool) -> void:
	touches = []
	remove_child(M)
	M.queue_free()
	M = _new_main(args)
	add_child(M)
	if kind in ["poker", "masher"]: M.set_meta("look", true)
	b = null
	was = ""
	last = ""
	path = []
	path_to = Vector2.INF
	target = ""
	riding_for = ""
	goal_ent = null
	acted = .5
	place_was = ""
	saved = {}
	G.reset()
	if G.has_save():
		saved = JSON.parse_string(FileAccess.get_file_as_string(G.SAVE))
	if G.load_game():
		M.begin(true)
	else:
		if not first: did("no save yet: new game")
		M.begin(false)
	loading = 1.0

func _look_after_loading() -> void:
	if saved.is_empty() or M.world == null: return
	var p := Vector2(saved.x, saved.y)
	if G.step > 0:
		if M.world.id != saved.map: bug("loaded in another place", "%s instead of %s" % [M.world.id, saved.map])
		elif M.world.player.position.distance_to(p) > 60: bug("loaded far away from the save", "%s saved, %s now" % [p.round(), M.world.player.position.round()])
	if M.world.busy or M.dlg.active: bug("busy right after loading")

# ------------------------------------------------------------------ eyes

## Drawing is off in between: it is by far the slowest part.
func _picture(dt: float) -> void:
	shot_t += dt
	RenderingServer.render_loop_enabled = shot_t > 11.7
	if shot_t < 12: return
	shot_t = rng.randf_range(0, 6)
	get_viewport().get_texture().get_image().save_png("%s/%s_%03d.png" % [shots, args[0], shot_n])
	print("SHOT %03d %s %s %s" % [shot_n, _busy_with(), M.world.id if M.world else "", M.world.player.position.round() if M.world else ""])
	shot_n += 1

func _watch(dt: float) -> void:
	if M.world == null: return
	var w = M.world
	# held up with nothing to look at or tap
	var showing: bool = M.dlg.active and M.dlg.mode != "" or M.btl != null or M.menu != null or M.screens.visible or _puzzle() != null or w.riding or M.board.visible or M.card_a > .5
	held_t = held_t + dt if (w.busy or M.moving) and not showing else 0.0
	if held_t > 9.0:
		bug("held up with nothing on the screen", "busy %s moving %s dlg '%s' card %.1f fader %.1f" % [w.busy, M.moving, M.dlg.mode, M.card_a, M.fader.color.a])
		held_t = -60
	look_t -= dt
	if look_t > 0: return
	look_t = .5
	for p in G.who():
		var d: Dictionary = G.party[p]
		if d.hp > d.mhp or d.cyc > d.mcyc or d.hp < 0 or d.cyc < 0: bug("health or cycles out of bounds", "%s %s/%s %s/%s" % [p, d.hp, d.mhp, d.cyc, d.mcyc])
		if d.lv > G.TOP: bug("above the top level")
		if d.hp <= 0 and _free(): bug("walking about with no health", p)
	if G.tokens < 0: bug("negative tokens")
	for i in G.items:
		if G.items[i] <= 0: bug("none of an item left in the bag", i)
	if G.equipped.size() > G.slots(): bug("too many flags on")
	black = black + .5 if M.fader.color.a > .9 and _free() else 0.0
	if black > 1.5: bug("black screen while free")
	if not _free(): return
	if not w.visible or not M.hud.visible or w.process_mode == PROCESS_MODE_DISABLED: bug("world or hud hidden while free")
	var pl: Vector2 = w.player.position
	if not w.walkable(pl, 10): bug("standing in a wall", "%s %s" % [w.id, (pl / 48).round()])
	if w.id != place_was or pl.distance_to(pos_was) > 200:
		place_was = w.id
		if not _way_out(w, pl) and not (w.id == "city" and _way_out_fine(w, pl)): bug("nowhere to go from here", "%s %s" % [w.id, pl.round()])
		if M.world.cam.position.distance_to(M.world.cam_clamp(pl)) > 500 and w.id != "city": bug("camera far from the hero", w.id)
	pos_was = pl
	if w.near and M.hud.bub_a > .9 and M.hud.handles():
		var v := get_viewport().get_visible_rect()
		if not v.grow(-2).encloses(M.hud.bubble): bug("speech bubble off the screen", "%s %s" % [w.near.d.id, M.hud.bubble])
		if w.near.on_roof():
			var at: Vector2 = w.to_screen(w.near.position)
			if M.hud.bubble.get_center().distance_to(at) > 150: bug("speech bubble far from its door", w.near.d.id)
	if G.step < Content.steps.size() and G.follow_main and w.goal("main").is_empty():
		no_goal += .5
		if no_goal > 4 and not Cases.points("main").all(func(e): return e.get("hidden", false)): bug("no arrow for the main case", "%s %s" % [w.id, Cases.points("main").map(func(e): return e.id)])
	else: no_goal = 0
	if Snd.cur == "": bug("silence")
	elif Snd.cur.begins_with("battle") or Snd.cur == "title": bug("wrong music while walking", Snd.cur)
	if G.testing and get_child_count() > 1: bug("two games at once")

func _puzzle():
	if M.layers.has(9):
		for c in M.layers[9].get_children():
			if c is Puzzle and not c.is_queued_for_deletion(): return c
	return null

## Is there a way from here to the rest of the city, or to the door of the room?
func _way_out(w, p: Vector2) -> bool:
	var g := _grid(w)
	var c := _open(g, p, 70)
	if g.is_point_solid(c): return false
	if not labels.has(w.id): labels[w.id] = {}
	var known: Dictionary = labels[w.id]
	if known.has(c): return known[c]
	var seen := {c: true}
	var q := [c]
	var ok := false
	while not q.is_empty() and not ok:
		var x: Vector2i = q.pop_back()
		for o in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var y: Vector2i = x + o
			if seen.has(y) or not g.region.has_point(y) or g.is_point_solid(y): continue
			seen[y] = true
			q.append(y)
			if w.id == "city" and (seen.size() > 6000 or City.on_isle(p) and seen.size() > 60): ok = true
			elif w.id != "city" and Maps.at(w.m, Vector2i((Vector2(y) * S / Maps.CELL).floor())) == "X": ok = true
	for y in seen: known[y] = ok
	return ok

## The grid is coarse and closes narrow alleys: ask the city itself before calling it a trap.
func _way_out_fine(w, p: Vector2) -> bool:
	var seen := {Vector2i.ZERO: true}
	var q := [Vector2i.ZERO]
	while not q.is_empty() and seen.size() < 20000:
		var x: Vector2i = q.pop_back()
		for o in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var y: Vector2i = x + o
			if seen.has(y) or not w.walkable(p + Vector2(y) * 12, 17): continue
			seen[y] = true
			q.append(y)
	return seen.size() >= 20000

func _nudged(at: Vector2) -> void:
	var d: String = M.world.near.d.id if M.world.near else ""
	bug("could not walk on", "%s %s towards %s near %s" % [M.world.id, at.round(), path_to.round(), d])

# ------------------------------------------------------------------ real fingers

func _touch(p: Vector2, on: bool, i := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.pressed = on
	e.position = p
	get_viewport().push_input(e, true)

func _drag(p: Vector2, rel: Vector2, i := 0) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = p
	e.relative = rel
	e.velocity = rel * 30
	get_viewport().push_input(e, true)

func _tap(p: Vector2, i := 0) -> void:
	_touch(p, true, i)
	_touch(p, false, i)

## Whatever is in front.
func _top():
	if M.card_a > 0: return M.card
	if M.board.visible: return M.board
	if M.screens.visible: return M.screens
	if M.menu and M.menu.visible: return M.menu
	var z = _puzzle()
	if z: return z
	if M.dlg.visible and M.dlg.active and M.dlg.mode != "": return M.dlg
	if M.btl: return M.btl
	return M.hud

func _name(ui) -> String:
	if ui == M.card: return "chapter card"
	if ui == M.board: return "board"
	if ui == M.screens: return "screen " + M.screens.mode
	if ui == M.menu: return "menu " + M.menu.tab
	if ui is Puzzle: return "puzzle " + ui.id
	if ui == M.dlg: return "dlg " + M.dlg.mode + M.dlg.line.left(20)
	if ui == M.btl: return "fight " + M.btl.menu
	return "hud"

func _hit_some(ui) -> bool:
	var hs: Array = ui.hits.filter(func(h): return h[1].is_valid())
	if ui == M.screens and ui.mode == "confirm" and rng.randf() < .99: hs = [hs[-1]]      # keep the save
	if hs.is_empty(): return false
	var h: Array = hs[rng.randi() % hs.size()]
	var v := get_viewport().get_visible_rect().grow(1)
	if not v.has_point(h[0].get_center()): bug("button off the screen", "%s %s" % [_name(ui), h[0]])
	did("%s: %s" % [_name(ui), h[1].get_method()])
	_tap(h[0].get_center())
	return true

# ------------------------------------------------------------------ pokes at everything

func _poke(dt: float) -> void:
	tap_t -= dt
	acted -= dt
	ping_t -= dt
	if M.world == null and not M.screens.visible: return
	var ui = _top()
	var n := _name(ui)
	ui_t = ui_t + dt if n == ui_was else 0.0
	ui_was = n
	if ui == M.btl and M.btl.menu == "practice":
		if tap_t <= 0:
			tap_t = .5
			_hit_some(ui)
		return
	if ui == M.btl:
		_fight(M.btl)
		if ui_t > 240:
			bug("fight stands still", n)
			ui_t = 0
		return
	was = ""
	if ui != M.hud:
		if tap_t > 0: return
		tap_t = .25
		_poke_screen(ui, n)
		return
	if not _free() or leaving: return
	_mend()
	_stroll(dt)

func _poke_screen(ui, n: String) -> void:
	var v := get_viewport().get_visible_rect().size
	if ui_t > (150.0 if ui is Puzzle else 60.0) and not n.begins_with("screen term"):
		bug("no way on from a screen", n)
		ui_t = 0
	if ui == M.card: _tap(v / 2)
	elif ui == M.board:
		if ui_t > 8 or rng.randf() < .05:
			did("back")
			M.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
		else: _hit_some(ui)
	elif ui is Puzzle:
		if ui_t > 70:
			for h in ui.hits:
				if h[1].is_valid() and h[1].get_method() == "leave" and h[1].get_bound_arguments() == [true]:
					_tap(h[0].get_center())
					return
		if rng.randf() < .7 and _hit_some(ui): return
		var p := Vector2(rng.randf_range(20, v.x - 20), rng.randf_range(150, v.y - 130))
		_touch(p, true)
		for i in 4: _drag(p + Vector2(i * 12, i * 5), Vector2(12, 5))
		_touch(p + Vector2(36, 15), false)
	elif ui == M.dlg:
		if M.dlg.mode == "pick":
			if M.dlg.appear >= 1:
				if not _hit_some(ui): bug("question without answers", n)
				tap_t = .4
		else: _tap(v * Vector2(.5, .8))
	elif ui == M.screens:
		if ui.mode == "term": return
		if ui.mode == "title" and ui.hits.is_empty(): return
		if ui_t > 6 and ui.mode in ["shop", "train"]:
			_tap(ui.hits[0][0].get_center())      # Done, Stay
		else: _hit_some(ui)
	elif ui == M.menu:
		if ui_t > 4 or done_n % 25 == 0:
			did("back")
			M.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
		else: _hit_some(ui)

func _stroll(dt: float) -> void:
	var w = M.world
	var pl: Vector2 = w.player.position
	if rng.randf() < dt / 90:
		did("menu")
		_tap(M.hud.hits[0][0].get_center()) if not M.hud.hits.is_empty() else null
		return
	if rng.randf() < dt / 20:
		did("ping")
		w.ping()
	if goal_ent == null or not is_instance_valid(goal_ent) or goal_ent.d.m != w.id or not goal_ent.visible or goal_t > 90:
		if goal_t > 90 and is_instance_valid(goal_ent): bug("walked towards something for 90 seconds", goal_ent.d.id)
		_choose(w, pl)
		return
	goal_t += dt
	var g: Vector2 = goal_ent.position
	if goal_ent.d.has("_x"): g = goal_ent.d._x
	var far: float = pl.distance_to(g) - (goal_ent.r - 21)
	if goal_ent.can_use() and far < 100 and acted <= 0 and w.reaches(pl, goal_ent):
		w.move = Vector2.ZERO
		if w.near != goal_ent and w.near != null and goal_t < 60 and far > 40:
			pass          # somebody else is nearer: step closer
		elif w.near == null or M.hud.bub_a < .95: return
		else:
			if w.near != goal_ent:
				if far <= 40 and M.hud.bubble.grow(16).has_point(w.to_screen(goal_ent.position)): bug("somebody else always has the bubble", "%s instead of %s" % [w.near.d.id, goal_ent.d.id])
			acted = 1.0
			seen_n[goal_ent.d.id] = seen_n.get(goal_ent.d.id, 0) + 1
			did("tap " + w.near.d.id)
			var before := done_n
			var name_: String = w.near.d.id
			var other: Vector2 = w.to_screen(goal_ent.position) if w.near != goal_ent else Vector2.INF
			goal_ent = null
			if other != Vector2.INF and not M.hud.bubble.grow(16).has_point(other): _tap(other)
			else: _tap(M.hud.bubble.get_center())
			if _free() and not M.moving: bug("the bubble does nothing", name_)
			return
	if path.is_empty() or path_to.distance_to(g) > 40:
		path_to = g
		path = _find(pl, g, 60.0)
		if path.is_empty():
			bug("no way to something in sight", "%s %s from %s" % [w.id, goal_ent.d.id, pl.round()])
			seen_n[goal_ent.d.id] = 99
			goal_ent = null
			return
	while not path.is_empty() and pl.distance_to(path[0]) < maxf(9, 145 * get_process_delta_time()): path.remove_at(0)
	w.move = _towards((path[0] if not path.is_empty() else g) - pl)
	goal_stuck = goal_stuck + dt if pl.distance_to(goal_last) < 40 * dt else 0.0
	goal_last = pl
	if goal_stuck > 1.5:
		goal_stuck = 0
		_nudged(pl)
		seen_n[goal_ent.d.id] = 99
		goal_ent = null

func _choose(w, pl: Vector2) -> void:
	goal_t = 0
	path = []
	var best = null
	var bd := INF
	for e in w.ents:
		if not e.visible or not e.can_use(): continue
		var d: float = e.position.distance_to(pl) * rng.randf_range(.5, 2) + seen_n.get(e.d.id, 0) * 900
		if w.in_alley() and not World.ALLEY.has_point(e.position): continue
		if w.id == "city" and City.on_isle(e.position) != City.on_isle(pl): continue
		if d < bd:
			bd = d
			best = e
	if w.id != "city" and (best == null or seen_n.get(best.d.id, 0) > 0 or rng.randf() < .1):
		# out again, on foot
		did("leave " + w.id)
		var x: Vector2 = Maps.marker(w.id, "X")
		path = _find(pl, x, 20)
		if path.is_empty() and pl.distance_to(x) > 60:
			bug("no way out of a room", w.id)
			w.place(x)
			return
		_leaving(w, x)
		return
	goal_ent = best

func _leaving(w, x: Vector2) -> void:
	leaving = true
	await _walk_out(w, x)
	leaving = false

func _walk_out(w, x: Vector2) -> void:
	var k := 0.0
	var at: Vector2 = w.player.position
	var t0 := 0.0
	while is_instance_valid(w) and M.world == w and _free() and k < 40:
		var pl: Vector2 = w.player.position
		while not path.is_empty() and pl.distance_to(path[0]) < maxf(9, 145 * get_process_delta_time()): path.remove_at(0)
		w.move = _towards((path[0] if not path.is_empty() else x) - pl)
		acted = .5
		goal_t = 0
		tap_t = .2
		await get_tree().process_frame
		k += 1.0 / 30
		t0 = t0 + 1.0 / 30 if is_instance_valid(w) and w.player.position.distance_to(at) < 1 else 0.0
		if is_instance_valid(w): at = w.player.position
		if t0 > 2:
			bug("stuck on the way out of a room", w.id)
			break

# ------------------------------------------------------------------ bangs on the glass

func _mash(dt: float) -> void:
	tap_t -= dt
	for q in touches.duplicate():
		q[0] -= dt
		if q[0] <= 0:
			touches.erase(q)
			_touch(q[2], false, q[1])
	var ui = _top()
	var n := _name(ui)
	ui_t = ui_t + dt if n == ui_was else 0.0
	if n != ui_was: did(n)
	ui_was = n
	if ui_t > 200 and not n in ["hud", "screen term"]:
		bug("stayed on a screen for ages", n)
		ui_t = 0
	if M.btl: _mend_mash()
	hop_t -= dt
	if hop_t < 0 and args.has("hop") and _free():
		hop_t = rng.randf_range(15, 70)
		_hop()
		return
	if tap_t > 0: return
	tap_t = rng.randf_range(.0, .3)
	var v := get_viewport().get_visible_rect().size
	var p := Vector2(rng.randf() * v.x, rng.randf() * v.y)
	var r := rng.randf()
	var i := rng.randi() % 3
	for q in touches:
		if q[1] == i: return
	if r < .45 and not ui.hits.is_empty():
		var hs: Array = ui.hits.filter(func(h): return h[1].is_valid())
		if hs.is_empty(): return
		if ui == M.screens and ui.mode == "confirm" and rng.randf() < .998: hs = [hs[-1]]      # keep the save
		var h: Array = hs[rng.randi() % hs.size()]
		if not get_viewport().get_visible_rect().grow(1).has_point(h[0].get_center()) : bug("button off the screen", "%s %s" % [n, h[0]])
		p = h[0].get_center()
		_touch(p, true, i)
		touches.append([rng.randf() * .15, i, p])
	elif ui == M.screens and ui.mode == "confirm": return
	elif r < .75:
		_touch(p, true, i)
		touches.append([rng.randf() * .4, i, p])
	elif r < .97:
		_touch(p, true, i)
		var d := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(4, 30)
		for k in 8: _drag(p + d * k, d, i)
		touches.append([rng.randf() * 2.5, i, p + d * 8])
	elif r < .985:
		did("back button")
		M.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	else:
		M.notification(NOTIFICATION_APPLICATION_PAUSED)

var hop_t := 5.0
func _hop() -> void:
	if G.step == 0: return
	var all_ := Data.entities()
	for k in 300:
		var e: Dictionary = all_[rng.randi() % all_.size()]
		if not e.t in ["npc", "obj", "enemy", "door", "station"] or e.get("mute", false) or not G.cond(e.c) or e.m != "city" and not _open_to(e.m): continue
		did("hop to " + e.id)
		await M.go(e.m, e.p + Vector2(0, 50) if e.m == "city" else "@")
		var w = M.world
		if w and e.m != "city":
			var x = w.find(e.id)
			if x: w.place(w.free_spot(x.position + Vector2(0, 45)))
		return

func _mend_mash() -> void:
	# mashing loses every fight; sometimes let it win one
	if rng.randf() < .002:
		for f in M.btl.alive_foes(): f.hp = mini(f.hp, 1)
