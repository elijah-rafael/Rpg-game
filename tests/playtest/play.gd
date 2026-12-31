extends "res://tests/players.gd"
## Playtesters who only have fingers. Everything they do to the game is a touch, a drag, a second finger or the phone's
## own buttons, sent through Input the way a phone sends them. They look at the game's state to decide what to do, as
## somebody looks at the screen, but never change it. (The older testers next door call functions of the game to walk,
## talk and fight.)
##
##   godot --headless --fixed-fps 60 --path . res://tests/playtest/play.tscn -- SEED bot:KIND goal:GOAL [options]
##
## bot    skilled  quick, good timing (.03 s off on average), reads what the enemy is doing
##        average  half a second to react, .085 s off, sometimes misses a button or taps the wrong one
##        beginner slow, .16 s off, forgets to tap, falls for fakes, always the same attack, takes no hints
##        chaos    any finger anywhere, up to five of them, as fast as it goes
##        idle     puts the phone down
##        explorer pushes against walls, corners, water, holes and doors to get stuck or out of the map
##        menu     plays like "average" and interrupts everything: pause, quit, back button, killed app, a phone that folds
## goal   story:N       the next N steps of the main case        full        from here to the last page
##        case:ID       one side case or collection, to its end
##        fight:ENC[:K] one encounter, at the level it is meant for
##        game:ID       one minigame
##        roam:MIN      no aim, for so many minutes
##        title         a new game: title, opening, first fight
## options  save:FILE where to start (without it: a new game)   min:N minutes at most   secs:N real seconds at most
##          assist    relaxed timing     nocues  no timing rings     size:WxH  another screen
##          plant:X   breaks the game on purpose (tests/playtest/plant.gd), to see whether the testers notice
##          log       says what it does
## Same seed, same options, same --fixed-fps: the same run, tap for tap. Ends with one line "RUN {json}".

const HANDS := {
	"skilled": {"react": .16, "off": .03, "forget": .0, "fake": .02, "slip": .0, "daft": .05, "read": .15, "patience": 12},
	"average": {"react": .38, "off": .085, "forget": .04, "fake": .15, "slip": .03, "daft": .25, "read": .45, "patience": 9},
	"beginner": {"react": .8, "off": .15, "forget": .15, "fake": .45, "slip": .07, "daft": .8, "read": .8, "patience": 7},
}
const SIZES := [Vector2i(720, 1280), Vector2i(1080, 2340), Vector2i(720, 1600), Vector2i(1080, 2520), Vector2i(1600, 2560), Vector2i(1812, 2176), Vector2i(480, 800), Vector2i(1080, 1920)]

var bot := "average"
var hand_ := {}
var aim_ := "roam:3"
var talkative := false
var fingers := {}                # index -> {pos, until: when it lifts, or a cue it has to hold}
var walk_dir := Vector2.ZERO
var wait_ := 0.0                 # not before this has run out
var state_was := ""
var state_t := 0.0
var won := ""                    # how it ended
var start_step := 0
var tries := {}                  # fight -> lost so far
var over_was := false
var trace := 0                   # a number that depends on everything that happened, to compare two runs of a seed
var frames := 0
var slow := 0.0
var slow_sum := 0.0
var shop_t := 0
var tired_ := false
var heal_from_bag := false
var bag_tried := 0.0
var plant := ""
var results := {"won": 0, "lost": 0, "fled": 0}
var fight_log := []
var places := {}
var ledger_ := {}
var pos_prev := Vector2.INF
var map_prev := ""
var step_prev := -1
var isle_prev := false
var stage := 0                  # fight/game goals: 0 not begun, 1 running
var begun_t := 0.0
var game_ok = null
var hurt_t := 0.0
var cue_plan := {}
var ui_same := 0.0
var ui_key := ""
var annoy_t := 3.0
var relaunches := 0
var titles := 0
var explore_t := 0.0
var explore_mode := ""
var seen_cells := {}
var goal_case := ""
var pieces := []
var deaf := 0.0
var menu_reason := ""
var opened_at := ""
var kept := {}
var quit_state := {}
var nogo_t := {}

func _ready() -> void:
	OS.add_logger(ears)
	args = Array(OS.get_cmdline_user_args())
	var sd := int(args[0])
	seed(sd)
	rng.seed = sd
	limit = 30 * 60
	var size_ := SIZES[sd % SIZES.size()] as Vector2i
	var from := ""
	for x: String in args:
		if x.begins_with("bot:"): bot = x.substr(4)
		if x.begins_with("goal:"): aim_ = x.substr(5)
		if x.begins_with("min:"): limit = float(x.substr(4)) * 60
		if x.begins_with("secs:"): secs = float(x.substr(5))
		if x.begins_with("save:"): from = x.substr(5)
		if x.begins_with("plant:"): plant = x.substr(6)
		if x.begins_with("keep:"): keep = x.substr(5)
		if x.begins_with("shots:"): shots = x.substr(6)
		if x.begins_with("size:"): size_ = Vector2i(int(x.substr(5).get_slice("x", 0)), int(x.substr(5).get_slice("x", 1)))
	talkative = args.has("log")
	hand_ = HANDS.get(bot, HANDS.average)
	kind = "touch"
	skill = hand_.off
	get_window().size = size_
	G.testing = true          # the clock of the city goes by the frames then, and not by the wall
	for f in [G.SAVE, G.SAVE + ".bak", G.SAVE + ".tmp", G.CONF]:
		if FileAccess.file_exists(f): DirAccess.remove_absolute(f)
	G.settings.merge({"music": 0.8, "sfx": 0.8, "cues": not args.has("nocues"), "offset": 0.03, "shake": true, "assist": args.has("assist")}, true)
	G.save_settings()
	if from != "": DirAccess.copy_absolute(from, ProjectSettings.globalize_path(G.SAVE))
	if plant != "": load("res://tests/playtest/plant.gd").put(plant)
	_launch()
	if aim_.begins_with("case:"): goal_case = aim_.substr(5)

func _launch() -> void:
	M = load("res://main.tscn").instantiate()
	add_child(M)
	M.set_meta("look", true)
	G.reset()
	M.title()
	b = null
	was = ""
	path = []
	path_to = Vector2.INF
	target = ""
	riding_for = ""
	place_was = ""
	pos_prev = Vector2.INF
	fingers = {}
	walk_dir = Vector2.ZERO
	cue_plan = {}
	step_prev = -1
	last = ""
	wait_ = .5

## Every quarter of an hour of play: what is in memory, and how long frames took on this machine.
var quarters := []
var frame_at := 0
var spent := [0, 0, 0]           # frames, microseconds, frames over 33 ms
func _meter() -> void:
	var now := Time.get_ticks_usec()
	if frame_at > 0:
		spent[0] += 1
		spent[1] += now - frame_at
		if now - frame_at > 33000: spent[2] += 1
	frame_at = now
	if t < (quarters.size() + 1) * 900: return
	quarters.append([int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576), int(Performance.get_monitor(Performance.OBJECT_COUNT)), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), snappedf(spent[1] / 1000.0 / spent[0], .01), spent[2], M.world.id if M.world else ""])
	print("QUARTER %d  mem %d MB  objects %d  nodes %d  %.2f ms a frame, %d over 33 ms, in %s" % ([quarters.size()] + quarters[-1]))
	spent = [0, 0, 0]

func finish(how: String) -> void:
	if not is_processing(): return
	_hear()
	if won == "": won = how
	var d := {"seed": int(args[0]), "bot": bot, "goal": aim_, "how": won, "min": snappedf(t / 60, .01), "bugs": bugs, "step0": start_step, "step": G.step, "lv": G.party.trace.lv,
		"fights": fight_log, "wins": results, "talks": done_n, "quits": relaunches, "titles": titles, "trace": trace, "frames": frames, "ms": snappedf(slow_sum / maxi(1, frames), .01), "worst": snappedf(slow, .1),
		"mem": int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1024), "objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)), "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), "assist": G.settings.assist, "size": "%dx%d" % [get_window().size.x, get_window().size.y], "seen": seen_cells.size(), "quarters": quarters}
	print("RUN " + JSON.stringify(d))
	set_process(false)
	if M.city and M.city != M.world: M.city.free()
	get_tree().quit()

func did(s: String) -> void:
	super(s)
	trace = hash([trace, s, frames])
	if talkative: print("%7.1f  %s" % [t, s])

# ------------------------------------------------------------------ fingers

func _send(e: InputEvent) -> void:
	e.position = get_viewport().get_screen_transform() * e.position
	Input.parse_input_event(e)

func _touch(p: Vector2, on: bool, i := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.pressed = on
	e.position = p
	_send(e)

func _drag(p: Vector2, rel: Vector2, i := 0, slowly := false) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.relative = rel
	e.velocity = Vector2.ZERO if slowly else rel * 60
	e.position = p
	_send(e)

## A tap that stays down for as long as a finger does.
func _tap(p: Vector2, i := 1, held := -1.0) -> void:
	if fingers.has(i): return
	_touch(p, true, i)
	fingers[i] = {"pos": p, "until": t + (held if held >= 0 else rng.randf_range(.04, .11))}

func _lift(i: int) -> void:
	if fingers.has(i):
		_touch(fingers[i].pos, false, i)
		fingers.erase(i)

func _hands(_dt: float) -> void:
	for i in fingers.keys():
		var f: Dictionary = fingers[i]
		if f.has("until") and t >= f.until: _lift(i)

## The left thumb on the stick: v is how far it is pushed, 0 to 1.
func _stick(v: Vector2) -> void:
	if v.length() < .02 or not M.hud.handles():
		_lift(0)
		walk_dir = Vector2.ZERO
		return
	var size_ := get_viewport().get_visible_rect().size
	if not fingers.has(0):
		# somewhere low on the screen where there is nothing to tap
		for k in 12:
			var o := Vector2(rng.randf_range(.25, .75) * size_.x, rng.randf_range(.62, .86) * size_.y)
			if M.hud.hits.any(func(h): return h[0].grow(12).has_point(o)): continue
			_touch(o, true, 0)
			fingers[0] = {"pos": o, "at": o}
			return
		return
	var f: Dictionary = fingers[0]
	if M.hud.stick_id != 0:
		_lift(0)
		return
	var to: Vector2 = M.hud.origin + v.normalized() * (6 + clampf(v.length(), .25, 1) * 88 * .62)
	if to.distance_to(f.pos) > 1.5:
		_drag(to, to - f.pos, 0)
		f.pos = to
	walk_dir = v

## The button that calls this function (with this argument), if it is there. Clumsy hands sometimes hit the one beside it.
func _press_btn(ui, m: String, arg = null) -> bool:
	for h in ui.hits:
		if h[1].is_valid() and str(h[1].get_method()) == m and (arg == null or h[1].get_bound_arguments().any(func(x): return typeof(x) == typeof(arg) and x == arg)):
			_tap_rect(h[0], ui)
			did("%s: %s %s" % [_name(ui), m, str(arg).left(24)])
			return true
	return false

var off_screen := {}          # screen -> [how often in a row, when last]
func _tap_rect(r: Rect2, ui = null) -> void:
	var v := get_viewport().get_visible_rect()
	if not v.grow(1).has_point(r.get_center()):
		# in the frame after a phone is folded the old places are still there: only what stays away counts
		var o: Array = off_screen.get(_name(ui) if ui else "", [0, -9.0])
		off_screen[_name(ui) if ui else ""] = [o[0] + 1 if t - o[1] < 6 else 1, t]
		if o[0] >= 2 and t - o[1] < 6: bug("button off the screen", "%s %s" % [_name(ui) if ui else "", r])
		return
	var p := r.position + r.size * Vector2(rng.randf_range(.3, .7), rng.randf_range(.3, .7))
	if rng.randf() < hand_.slip: p += Vector2.from_angle(rng.randf() * TAU) * 90
	_tap(p)

## A drag that scrolls, all in one go.
func _swipe(p: Vector2, by: Vector2, slowly := false) -> void:
	if fingers.has(1): return
	_touch(p, true, 1)
	for k in 6: _drag(p + by * (k + 1) / 6.0, by / 6.0, 1, slowly)
	_touch(p + by, false, 1)

# ------------------------------------------------------------------ the loop

func _process(dt: float) -> void:
	frames += 1
	fps_ = 1.0 / maxf(dt, .001)
	var ms: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000
	slow_sum += ms
	if frames > 120: slow = maxf(slow, ms)
	_hear()
	_meter()
	t += dt
	if M.world: trace = hash([trace, M.world.player.position.round()])
	if t > limit:
		finish("time is up" if not aim_.begins_with("roam") else "done")
		return
	if Time.get_ticks_msec() > secs * 1000:
		finish("out of real time")
		return
	if shots != "": _picture(dt)
	_hands(dt)
	_watch(dt)
	_audit(dt)
	_note_fights()
	if _reached(dt): return
	match bot:
		"chaos": _chaos(dt)
		"idle": _idle(dt)
		"explorer": _human(dt)
		"menu":
			if not _annoy(dt): _human(dt)
		_: _human(dt)
	if keep != "" and is_processing() and M.world: _keep()

## Has it got what it came for? Fights and minigames are begun here, like a level that is picked from a list.
func _reached(dt: float) -> bool:
	if G.step != step:
		step = G.step
		step_t = 0
		used = {}
		if start_step == 0 and stage == 0: start_step = step
		if talkative: print("%7.1f  STEP %s  lv %d  tokens %d" % [t, Content.steps[step].id if step < Content.steps.size() else "end", G.party.trace.lv, G.tokens])
	step_t += dt
	var goal := aim_.get_slice(":", 0)
	if not M.world: return false
	if stage == 0 and _free() and M.fader.color.a < .05:
		stage = 1
		begun_t = t
		start_step = G.step
		if goal == "fight": _begin_fight()
		elif goal == "game": _begin_game()
		return false
	if stage == 0: return false
	match goal:
		"story":
			if G.step >= mini(Content.steps.size(), start_step + int(aim_.get_slice(":", 1))) and _free():
				finish("won")
				return true
		"full", "title":
			if G.step >= (Content.steps.size() if goal == "full" else 1) and _free():
				finish("won")
				return true
		"case":
			if Cases.state(goal_case) == "closed" and _free():
				finish("won")
				return true
		"fight":
			if stage == 2 and _free():
				finish(won if won != "" else "over")
				return true
		"game":
			if game_ok != null:
				finish("won" if game_ok else "left")
				return true
	return false

func _begin_fight() -> void:
	var q := aim_.split(":")
	var pick := int(q[2]) if q.size() > 2 else 0
	var lv := Data.enc_level(q[1], pick)
	# the level somebody has who meets this for the first time
	for p in G.party: M.level_to(p, mini(lv, G.TOP))
	G.heal_all()
	G.save_game()
	_fight_goal(q[1], pick)

func _fight_goal(enc: String, pick: int) -> void:
	M.world.busy = true
	var story: bool = Data.BOSSES.has(enc)
	var r: String = await M.battle(enc, "", pick, story)
	if M.world: M.world.busy = false
	won = r
	stage = 2

func _begin_game() -> void:
	M.world.busy = true          # as in the talk that opens it: nobody walks into a fight meanwhile
	var r: bool = await M.puzzle(aim_.substr(5), [])
	if M.world: M.world.busy = false
	game_ok = r

# ------------------------------------------------------------------ what must never happen (on top of players.gd)

var a_t := 0.0
var dt_was := 0.0            # the hero moves after the testers have looked, so a long frame shows one frame later
func _audit(dt: float) -> void:
	var w = M.world
	if M.btl: target_t = t          # a long fight is not a long walk
	# the same thing on the screen for ages, although somebody is tapping
	var k: String = _name(_top()) + (M.dlg.line if M.dlg.active else "")
	ui_same = ui_same + dt if k == ui_key else 0.0
	ui_key = k
	var can: float = {"idle": 1e9, "chaos": 240.0}.get(bot, 90.0)
	if M.screens.visible and M.screens.mode == "term": can = 240.0     # the terminal at the end writes for a minute and a half, by design
	if k.begins_with("fight") and M.btl and M.btl.menu == "": can = maxf(can, 150.0)     # a whole round without a question
	if ui_same > can and k != "hud" and not k.begins_with("puzzle") and not (M.screens.visible and M.screens.mode in ["term", "title"] and bot == "chaos"):
		bug("nothing gets past this screen", k)
		ui_same = 0
	if w == null:
		pos_prev = Vector2.INF
		return
	var pl: Vector2 = w.player.position
	var quiet: bool = _free()
	if pos_prev != Vector2.INF and map_prev == w.id and not M.moving and not w.riding and quiet:
		var far := pl.distance_to(pos_prev)
		if far > (World.SPEED + 140) * minf(maxf(dt, dt_was), .25) + 24: bug("thrown across the map", "%.0f units from %s to %s in %s" % [far, pos_prev.round(), pl.round(), w.id])
	if w.id == "city" and quiet:
		if not City.BOUNDS.grow(190).has_point(pl): bug("outside the map", str(pl.round()))
		if w.in_alley() and not World.ALLEY.grow(4).has_point(pl): bug("out of the opening alley too early", str(pl.round()))
	pos_prev = pl if not M.moving and not w.riding else Vector2.INF
	map_prev = w.id
	dt_was = dt
	if step_prev >= 0 and G.step != step_prev and G.step != step_prev + 1 and not (G.step == 0 and G.playtime < 9): bug("the main case jumped", "%d to %d" % [step_prev, G.step])
	step_prev = G.step
	a_t -= dt
	if a_t > 0: return
	a_t = 1.0
	if not is_finite(pl.x + pl.y): bug("position is not a number")
	for q in G.equipped:
		if not G.flag_gear.has(q): bug("a flag in use that nobody owns", q)
	for c in Content.cases:
		if Content.cases[c].col and G.n(c) > Content.total(c): bug("more found than there are", "%s %d" % [c, G.n(c)])
	for p in G.who():
		if G.party[p].lv < G.TOP and G.party[p].xp >= G.xp_next(G.party[p].lv): bug("a level that was not given", p)
	if G.has_temp and (G.party.trace.lv != G.party.temp.lv): bug("the two are on different levels")
	_buttons()

## Everything one can tap: on the screen, big enough for a thumb, and not on top of something else.
var view_was := Rect2()
func _buttons() -> void:
	var ui = _top()
	if ui == M.hud or not ui.visible or ui.appear < 1: return
	if ui == M.btl and ui.menu in ["levelup"]: return
	var v := get_viewport().get_visible_rect().grow(1)
	if v != view_was:
		view_was = v               # folded in this very frame: nothing has been drawn for the new shape yet
		return
	var hs: Array = ui.hits.filter(func(h): return h[1].is_valid())
	for h in hs:
		if not v.encloses(h[0]) and not (ui == M.dlg): bug("button off the screen", "%s %s %s on %s" % [_name(ui), h[1].get_method(), h[0], v.size])
	if ui is Puzzle or ui == M.board or ui == M.screens and ui.mode == "train": return
	for i in hs.size():
		for j in i:
			var x: Rect2 = hs[i][0].intersection(hs[j][0])
			if x.size.x > 6 and x.size.y > 6: bug("buttons on top of each other", "%s %s %s" % [_name(ui), hs[i][0], hs[j][0]])

## Wins, losses, and whether they paid what the screen said.
var fight_now: Dictionary = {}
func _note_fights() -> void:
	var x = M.btl
	if x and not x.practice:
		if fight_now.is_empty() or fight_now.b != x:
			fight_now = {"b": x, "enc": x.enc_id, "t": t, "tok": G.tokens, "xp": _xp(), "lv": int(G.party.trace.lv), "paid": false, "how": "", "tries": tries.get(x.enc_id, 0), "low": 1.0, "items": G.items.duplicate(), "step": G.step}
			fights += 1
		var hp := 0.0
		var mh := 0.0
		for p in x.heroes:
			hp += maxi(0, G.party[p].hp)
			mh += G.party[p].mhp
		if not x.coaching: fight_now.low = minf(fight_now.low, hp / mh)
		if x.over and fight_now.how == "":
			if x.alive_foes().is_empty(): fight_now.how = "won"
			elif x.alive_heroes().is_empty(): fight_now.how = "lost"
			else: fight_now.how = "fled"
			fight_now.end = t
		if x.menu == "result" and not fight_now.paid:
			fight_now.paid = true
			if G.tokens - fight_now.tok != x.result.tok: bug("wrong tokens after a fight", "%s: %d more, the screen says %d" % [x.enc_id, G.tokens - fight_now.tok, x.result.tok])
			if fight_now.lv < G.TOP and G.party.trace.lv < G.TOP and _xp() - fight_now.xp != x.result.xp: bug("wrong experience after a fight", "%s: %d more, the screen says %d" % [x.enc_id, _xp() - fight_now.xp, x.result.xp])
	elif not fight_now.is_empty():
		var h: String = fight_now.how
		if h == "": h = "cut short"
		if h == "lost":
			tries[fight_now.enc] = tries.get(fight_now.enc, 0) + 1
			was = fight_now.enc
			losses += 1
		elif h == "won": tries.erase(fight_now.enc)
		results[h] = results.get(h, 0) + 1
		if h in ["lost", "fled"] and G.tokens != fight_now.tok: bug("tokens changed in a fight that was not won", fight_now.enc)
		fight_log.append([fight_now.enc, h, int(fight_now.get("end", t) - fight_now.t), snappedf(fight_now.low, .01), fight_now.lv, fight_now.tries, fight_now.step])
		fight_now = {}

## All experience there has ever been, levels included.
func _xp() -> int:
	var n: int = G.party.trace.xp
	for l in range(1, int(G.party.trace.lv)): n += G.xp_next(l)
	return n

# ------------------------------------------------------------------ somebody who plays

func _human(dt: float) -> void:
	acted -= dt
	ping_t -= dt
	bag_tried -= dt
	var ui = _top()
	var n := _name(ui)
	if ui == M.dlg: n += M.dlg.line + M.dlg.prompt
	if n != state_was:
		state_was = n
		state_t = 0
		wait_ = hand_.react * rng.randf_range(.6, 1.7)
	state_t += dt
	wait_ -= dt
	if ui != M.hud and fingers.has(0) and wait_ <= 0:
		_lift(0)                      # the thumb leaves the stick once there is something else to look at
	if ui == M.btl:
		_box(dt)
		return
	if wait_ > 0: return
	if ui == M.card:
		_tap(_mid(.5, .6))
		wait_ = .3
	elif ui == M.board: _look_at_board()
	elif ui == M.screens: _screen()
	elif ui == M.menu: _file()
	elif ui is Puzzle: _ponder(ui)
	elif ui == M.dlg: _chat()
	elif M.world and M.world.riding:
		if state_t > 3 and rng.randf() < .02: _tap(_mid(.5, .7))
	elif _free(): _walk(dt)

func _mid(x: float, y: float) -> Vector2:
	var v := get_viewport().get_visible_rect().size
	return v * Vector2(x, y) + Vector2(rng.randf_range(-40, 40), rng.randf_range(-40, 40))

func _chat() -> void:
	if M.dlg.mode == "say":
		_tap(_mid(.5, .8))
		wait_ = hand_.read * rng.randf_range(.4, 1.4)
		return
	# a question
	if M.dlg.t < M.dlg.ready_at + .02: return
	var hs: Array = M.dlg.hits
	if hs.is_empty():
		bug("question without answers", M.dlg.prompt)
		wait_ = 1
		return
	var key: String = M.dlg.prompt + M.dlg.choices[0][0]
	picks[key] = rng.randi() % M.dlg.choices.size() if not picks.has(key) else picks[key] + 1
	var i: int = picks[key] % M.dlg.choices.size()
	if not _press_btn(M.dlg, "pick", i):
		# further down the list; whoever keeps flying past the row they want drags slowly
		if state_t > 20 and rng.randf() < .7: _swipe(_mid(.5, .75), Vector2(0, rng.randf_range(80, 260) * (-1 if rng.randf() < .6 else 1)), true)
		else: _swipe(_mid(.5, .75), Vector2(0, -260 if rng.randf() < .7 else 260))
		picks[key] -= 1
	wait_ = hand_.react

func _look_at_board() -> void:
	if state_t < 2.5 and rng.randf() < .6 and M.board.hits.size() > 1:
		_tap_rect(M.board.hits[rng.randi() % (M.board.hits.size() - 1)][0], M.board)
	else: _press_btn(M.board, "close")
	wait_ = .5

var curious := 2                 # how often they look at the credits
func _screen() -> void:
	var s = M.screens
	if s.t < s.ready_at + .02: return          # a person sees it first
	wait_ = hand_.react + .1
	match s.mode:
		"title":
			if s.credits.visible:
				# reads a little, opens the licences or goes back
				var ch: Array = s.credits.hits.filter(func(h): return h[1].is_valid())
				if rng.randf() < .5: _swipe(_mid(.5, .6), Vector2(0, -300))
				elif not ch.is_empty(): _tap_rect(ch[rng.randi() % ch.size()][0], s.credits)
				else: M.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
				return
			if s.hits.is_empty(): return
			if curious > 0 and rng.randf() < .2:
				curious -= 1
				if _press_btn(s, "_credits"): return
			titles += 1
			if not _press_btn(s, "out", "continue"): _press_btn(s, "out", "new")
			wait_ = 1.2
		"confirm": _press_btn(s, "out", s.data.yes != "Start over")
		"term":
			# half of them have seen enough after a while
			if int(args[0]) % 2 == 0 and state_t > 8: _press_btn(s, "skip")
		"over":
			var n: int = tries.get(fight_now.enc if not fight_now.is_empty() else was, 1)
			if won == "": tries["_all"] = tries.get("_all", 0) + 1
			var how := "retry"
			if aim_.begins_with("fight"): how = "home" if not s.data.story else "later"
			elif n >= 3 and not G.settings.assist: how = "assist"
			elif not s.data.story and rng.randf() < .3: how = "home"
			elif n > hand_.patience:
				# enough: they put the phone away
				finish("gave up on " + str(fight_log[-1][0] if not fight_log.is_empty() else ""))
				return
			if not _press_btn(s, "out", how): _press_btn(s, "out", "retry")
		"shop":
			if state_t < 6 and rng.randf() < .8:
				# whatever is useful and affordable
				for m in ["_buy_flag", "_buy_up", "_buy"]:
					for h in s.hits:
						if h[1].is_valid() and h[1].get_method() == m and G.tokens > h[1].get_bound_arguments()[1] * 1.4 and (m != "_buy" or G.count(h[1].get_bound_arguments()[0]) < 4):
							did("buy %s for %s, have %d" % [h[1].get_bound_arguments()[0], h[1].get_bound_arguments()[1], G.tokens])
							_tap_rect(h[0], s)
							return
			_press_btn(s, "out", 0)
		"train":
			if want_train == "" or want_train == s.data.here or not _press_btn(s, "out", want_train): _press_btn(s, "out", "")
			want_train = ""
		_: pass

var want_train := ""

## The case file: to use something from the bag, or just to look.
func _file() -> void:
	var m = M.menu
	wait_ = hand_.react + .1
	if not m.handles(): return
	if menu_reason == "heal":
		if m.tab != "items":
			for h in m.hits:
				if h[0].position.y > m.tabs_y() - 1 and h[0].position.y < m.tabs_y() + 145:
					pass
			_tab(m, "items")
			return
		var best := ""
		for i in ["hotfix", "servicepack", "patchset", "lts"]:
			if G.count(i) > 0: best = i if best == "" else best
		if best != "" and state_t < 14 and G.who().any(func(p): return G.party[p].hp < G.party[p].mhp * .75):
			if _press_btn(m, "_use", best): return
			_swipe(m.body().get_center(), Vector2(0, -200))
			return
		menu_reason = ""
	elif state_t < 3 and rng.randf() < .7 and not m.hits.is_empty():
		# anything but the way out: those are the last ones here and the settings' last row
		var hs: Array = m.hits.filter(func(h): return h[1].is_valid() and not str(h[1].get_method()) in ["close", "practice", "_setv"] and not (m.tab == "set" and str(h[1].get_method()).begins_with("<")))
		if not hs.is_empty(): _tap_rect(hs[rng.randi() % hs.size()][0], m)
		return
	if m.case != "": _press_btn(m, "_read", "")
	else: _press_btn(m, "close")

func _tab(m, id: String) -> void:
	for i in m.TABS.size():
		if m.TABS[i][0] == id and m.hits.size() > i:
			did("tab " + id)
			_tap_rect(m.hits[i][0], m)

## Minigames: whoever is good at them takes the hints, others try things first, and some have it done for them.
func _ponder(z: Puzzle) -> void:
	if z.over > 0: return
	puzzle_t = puzzle_t + 1 if z.id == opened_at else 0.0
	opened_at = z.id
	wait_ = hand_.react * .8 + .08
	if state_t > 400:
		bug("a minigame that does not end", "%s %s" % [z.id, str(z.s).left(200)])
		state_t = 0
		_press_btn(z, "leave", false)
		return
	if z.kind == "echo" and (z.s.show > 0 or z.s.i < z.s.round): return
	if bot == "beginner" and state_t > 60 and _press_btn(z, "leave", true): return
	if z.kind == "echo" and rng.randf() > hand_.daft * .25:
		_press_btn(z, "_key", z.s.seq[z.s.at])
		return
	if not z.glow.is_empty() and rng.randf() > hand_.daft * .3:
		# the hint may light up two things, one after the other
		var g: Array = z.glow.duplicate()
		for h in g:
			var hs: Array = z.hits.filter(func(q): return q[1].is_valid() and str(q[1].get_method()) == h[0] and (h[1] == null or q[1].get_bound_arguments() == [h[1]]))
			if hs.is_empty(): continue
			if g.size() > 1 and h == g[-1] and fingers.has(1): 
				todo_tap = [h[0], h[1]]
				return
			_tap(hs[0][0].get_center())
			did("puzzle %s %s" % [h[0], str(h[1])])
		return
	if not todo_tap.is_empty():
		_press_btn(z, todo_tap[0], todo_tap[1])
		todo_tap = []
		return
	if rng.randf() < (.12 if bot == "skilled" else (.5 if bot != "beginner" else .85)) and state_t < 150:
		var hs: Array = z.hits.filter(func(h): return h[1].is_valid() and not str(h[1].get_method()) in ["leave", "_again", "hint", "_undo"])
		if hs.is_empty(): return
		_tap_rect(hs[rng.randi() % hs.size()][0], z)
		return
	_press_btn(z, "hint")

var todo_tap := []

# ------------------------------------------------------------------ walking

func _wants() -> Array:
	if tired_ and G.step > 2:
		var bed = Content.by_id["officebed"]
		if not (G.step < Content.steps.size() and Content.steps[G.step].id in ["replaced", "mini"]) and _open_to("office"): return [bed]
		tired_ = false
	if goal_case != "": return _case_wants()
	if G.step >= Content.steps.size(): return []
	return Cases.points("main")

func _case_wants() -> Array:
	var c: Dictionary = Content.cases[goal_case]
	if by_col.is_empty():
		for e in Data.entities():
			if e.get("col", "") != "": by_col[e.col] = by_col.get(e.col, []) + [e]
			if e.t == "npc": by_look[e.look] = by_look.get(e.look, []) + [e]
	var a := []
	if c.col and G.n(goal_case) < Content.total(goal_case): a = by_col[goal_case].filter(func(e): return G.cond(e.c))
	elif Cases.state(goal_case) == "open": a = Cases.points(goal_case)
	else: a = by_look.get(c.who, []).filter(func(e): return G.cond(e.c) and used.get(e.id, 0) < 4)
	return a.filter(func(e): return used.get(e.id, 0) < 8 and not nogo.has(e.id))

func _walk(dt: float) -> void:
	var w = M.world
	var pl: Vector2 = w.player.position
	if wants_heal():
		if not M.hud.hits.is_empty() and bag_tried <= 0:
			_stick(Vector2.ZERO)
			menu_reason = "heal"
			bag_tried = 25
			_press_btn(M.hud, "open_menu")
			wait_ = .3
			return
	if tired_ and G.who().all(func(p): return G.party[p].hp >= G.party[p].mhp * .9): tired_ = false
	if bot == "explorer" and aim_.begins_with("roam"):
		_explore(dt)
		return
	if bot != "skilled" and rng.randf() < dt / 150:
		menu_reason = "look"
		_stick(Vector2.ZERO)
		_press_btn(M.hud, "open_menu")
		wait_ = .3
		return
	var list := _wants()
	if aim_.begins_with("roam"): list = _anything(w)
	if list.is_empty():
		_stick(Vector2.ZERO)
		if goal_case != "" and step_t > 30: finish("nothing left to try")
		if acted <= 0 and aim_.begins_with("roam"):
			acted = 2
			seen_n.clear()
		return
	var best = null
	var bd := INF
	for e in list:
		var to = Content.towards(w.id, e)
		var p: Vector2 = Maps.marker(w.id, "X") if to is String else w.spot(to)
		var dd: float = p.distance_to(pl) + (0.0 if e.m == w.id else 3000.0) + int(used.get(e.id, 0)) * 900 + float(seen_n.get(e.id, 0)) * 1500
		if e.id == target: dd -= 1e6
		if dd < bd:
			bd = dd
			best = [e, to, p]
	var g: Vector2 = best[2]
	if best[0].id != target:
		target = best[0].id
		target_t = t
	elif t - target_t > 420:
		if talkative or goal_case == "": bug("walked towards something for 7 minutes", "%s in %s, now in %s at %s" % [target, best[0].m, w.id, pl.round()])
		nogo[target] = 1
		target = ""
		target_t = t
	_go_to(dt, w, pl, best[0], best[1], g)

func wants_heal() -> bool:
	if bot == "beginner" and rng.randf() > .002: return false
	var low := G.who().any(func(p): return G.party[p].hp < G.party[p].mhp * .5)
	if not low: return false
	if ["hotfix", "servicepack", "lts", "patchset"].any(func(i): return G.count(i) > 0): return true
	if G.who().any(func(p): return G.party[p].hp < G.party[p].mhp * .35) and goal_case == "" and aim_.get_slice(":", 0) in ["full", "story"]: tired_ = true
	return false

## One moment of walking towards something: round corners, by train or boat, and tapping it once it is in reach.
func _go_to(dt: float, w, pl: Vector2, what: Dictionary, to, g: Vector2) -> void:
	var ent = w.find(to.id) if to is Dictionary else null
	if ent: g = ent.position
	if w.id == "city" and City.on_isle(g) != City.on_isle(pl):
		var over := G.flags.has("crossed")
		var boat = w.find(("islequay" if over else "isleboat") if City.on_isle(pl) else ("quay2" if over else "cityboat"))
		if boat:
			ent = boat
			g = boat.position
	if w.id == "city" and G.step > 6:
		var c: String = w.by_train(g) if riding_for != target else w._nearest_stop(g)
		if c == w._nearest_stop(pl): c = ""
		riding_for = target if c != "" else ""
		if c != "":
			ent = w.find("station_" + w._nearest_stop(pl))
			g = ent.position
			want_train = c
	var far := g.distance_to(pl)
	if ent and ent.d.get("hidden", false) and ent.revealed <= .3 and not ent.moved_on() and far < 230 and ping_t <= 0:
		ping_t = 1.4
		_ping()
		return
	if bot != "beginner" and ping_t <= 0:
		for e in w.ents:
			if e.visible and e.d.t == "enemy" and e.stun <= 0 and e.position.distance_to(pl) < 130 and rng.randf() < .3:
				ping_t = 2.0
				_ping()
				return
	# somebody else's bubble may lie over the one we want: a person then walks closer to that one
	var covered: bool = ent and w.near != null and w.near != ent and seen_n.get(ent.d.id, 0) > 0 and M.hud.bubble.grow(16).has_point(w.to_screen(ent.position)) and far > 42
	if ent and ent.can_use() and far - (ent.r - 21) < 96 and not covered and w.reaches(pl, ent):
		_stick(Vector2.ZERO)
		if acted > 0: return
		if w.near == null or M.hud.bub_a < .95: return
		acted = .8 + hand_.react
		path = []
		path_to = Vector2.INF
		used[ent.d.id] = used.get(ent.d.id, 0) + 1
		seen_n[ent.d.id] = seen_n.get(ent.d.id, 0) + 1
		if ent.d.id == target: target = ""
		wait_ = .15
		did("tap %s at %s" % [ent.d.id, pl.round()])
		if talkative: print("         near %s, bubble %s, it is at %s, buttons %s" % [w.near.d.id, M.hud.bubble, w.to_screen(ent.position), M.hud.hits.map(func(h): return h[0])])
		if w.near == ent: _tap_rect(M.hud.bubble)
		else: _tap(w.to_screen(ent.position))
		return
	if g.distance_to(path_to) > 30 or path.is_empty():
		path_to = g
		path = _find(pl, g, 20.0 if ent == null or ent.d.t == "bit" else (34.0 if covered else 60.0))
		if path.is_empty():
			# out of a lane that is too narrow for the grid: the way in, backwards
			path = _find(g, pl, 60.0)
			path.reverse()
		if path.is_empty():
			if acted <= 0:
				acted = 6
				nogo_t[what.id] = nogo_t.get(what.id, 0) + 1
				if nogo_t[what.id] == 3: bug("no way to somewhere the case leads", "%s in %s from %s to %s" % [what.id, w.id, pl.round(), g.round()])
			_stick(Vector2.from_angle(rng.randf() * TAU))
			return
	while not path.is_empty() and pl.distance_to(path[0]) < maxf(9, (145 if dt < .04 else 260) * dt): path.remove_at(0)
	var way := (path[0] if not path.is_empty() else g) - pl
	_stick(_towards(way))
	stuck = stuck + dt if pl.distance_to(lastp) < 40 * dt and fingers.has(0) and M.hud.moved else 0.0
	lastp = pl
	if stuck > 1.5:
		# a person wriggles
		stuck = 0
		path = []
		path_to = Vector2.INF
		wriggle += 1
		if wriggle % 12 == 0: bug("could not walk on", "%s %s towards %s (%s) near %s" % [w.id, pl.round(), g.round(), what.id, w.near.d.id if w.near else ""])
		wriggle_t = .5
		wriggle_dir = Vector2.from_angle(rng.randf() * TAU)
	if wriggle_t > 0:
		wriggle_t -= dt
		_stick(wriggle_dir)

var wriggle := 0
var wriggle_t := 0.0
var wriggle_dir := Vector2.ZERO

func _ping() -> void:
	if fingers.has(0):
		_lift(0)
	var v := get_viewport().get_visible_rect().size
	for k in 12:
		var p := Vector2(rng.randf_range(.2, .8), rng.randf_range(.55, .85)) * v
		if not M.hud.hits.any(func(h): return h[0].grow(8).has_point(p)):
			_tap(p)
			did("ping")
			return

## For somebody without an aim: whatever is about that has not been tried.
func _anything(w) -> Array:
	var a := []
	for e in w.ents:
		if e.visible and (not w.in_alley() or World.ALLEY.has_point(e.position)) and e.can_use() and not nogo.has(e.d.id) and seen_n.get(e.d.id, 0) < 2 and not (w.id == "city" and City.on_isle(e.position) != City.on_isle(w.player.position)): a.append(e.d)
	if w.id != "city" and (a.is_empty() or rng.randf() < .002):
		var c = Content.by_id.get("to_" + w.id)
		return [c] if c else []
	return a

# ------------------------------------------------------------------ trying to get out of the world

func _explore(dt: float) -> void:
	var w = M.world
	var pl: Vector2 = w.player.position
	seen_cells["%s %s" % [w.id, (pl / 96).round()]] = true
	explore_t -= dt
	if explore_t <= 0:
		explore_t = rng.randf_range(.6, 4)
		var r := rng.randf()
		explore_mode = "push" if r < .45 else ("corner" if r < .65 else ("tap" if r < .85 else "jitter"))
		wriggle_dir = Vector2.from_angle(rng.randf() * TAU)
		if explore_mode == "corner":
			# into the nearest corner between a wall and whatever stands beside it
			for k in 16:
				var q := Vector2.from_angle(TAU * k / 16 + rng.randf())
				if not w.walkable(pl + q * 40, 17):
					wriggle_dir = q
					break
		if explore_mode == "tap" and w.near and M.hud.bub_a > .9 and seen_n.get(w.near.d.id, 0) < 2:
			seen_n[w.near.d.id] = seen_n.get(w.near.d.id, 0) + 1
			did("tap " + w.near.d.id)
			_lift(0)
			_tap_rect(M.hud.bubble)
			wait_ = .4
			return
	match explore_mode:
		"jitter":
			if frames % 3 == 0: wriggle_dir = Vector2.from_angle(rng.randf() * TAU)
			_stick(wriggle_dir)
		_:
			_stick(wriggle_dir)
			# along the wall
			if pl.distance_to(lastp) < 60 * dt: wriggle_dir = wriggle_dir.rotated(rng.randf_range(-.5, .5))
	lastp = pl

# ------------------------------------------------------------------ puts the phone down

func _idle(_dt: float) -> void:
	# only gets as far as the game: after that, nothing
	if M.screens.visible and M.screens.mode in ["title", "confirm"] and stage == 0:
		wait_ -= _dt
		if wait_ <= 0: _screen()

# ------------------------------------------------------------------ any finger, anywhere

func _chaos(dt: float) -> void:
	tap_t -= dt
	if tap_t > 0: return
	tap_t = rng.randf_range(.0, .16)
	var v := get_viewport().get_visible_rect().size
	var ui = _top()
	var hs: Array = ui.hits.filter(func(h): return h[1].is_valid())
	if ui == M.screens and ui.mode == "confirm" and rng.randf() < .95 and hs.size() > 1: hs = [hs[1]]      # keeps the save, mostly
	for n in rng.randi_range(1, 3):
		var i := rng.randi() % 5
		if fingers.has(i): continue
		var p := Vector2(rng.randf() * v.x, rng.randf() * v.y)
		var r := rng.randf()
		if r < .5 and not hs.is_empty():
			var h: Array = hs[rng.randi() % hs.size()]
			p = h[0].get_center()
			if rng.randf() < .05: did("%s: %s" % [_name(ui), h[1].get_method()])
			_tap(p, i, rng.randf() * .12)
			if rng.randf() < .3:                 # twice in the same instant
				_lift(i)
				_tap(p, i, .02)
		elif r < .7: _tap(p, i, rng.randf() * .5)
		elif r < .96:
			_touch(p, true, i)
			var d := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(3, 30)
			for k in 6: _drag(p + d * (k + 1), d, i)
			fingers[i] = {"pos": p + d * 6, "until": t + rng.randf() * 2.5}
		elif r < .985:
			if ui == M.screens and ui.mode == "title": continue
			M.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
		else: _away(rng.randf() < .5)

# ------------------------------------------------------------------ interrupts everything

## A call comes in: every finger is taken off the glass by the system, then the app sleeps and wakes up.
func _away(call_: bool) -> void:
	for i in fingers.keys():
		var e := InputEventScreenTouch.new()
		e.index = i
		e.pressed = false
		e.canceled = true
		e.position = fingers[i].pos
		_send(e)
		fingers.erase(i)
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	if not call_:
		get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_PAUSED)
		get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_RESUMED)
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_IN)

## True when something has been done this frame.
func _annoy(dt: float) -> bool:
	annoy_t -= dt
	if annoy_t > 0 or stage == 0: return false
	annoy_t = rng.randf_range(.3, 9)
	var ui = _top()
	var r := rng.randf()
	if r < .28:
		did("back during " + _busy_with())
		M.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
		if rng.randf() < .3: M.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	elif r < .45:
		did("away during " + _busy_with())
		_away(rng.randf() < .4)
	elif r < .55 and M.world and M.hud.handles() and not M.hud.hits.is_empty():
		did("menu, twice at once")
		_press_btn(M.hud, "open_menu")
		_lift(1)
		_press_btn(M.hud, "open_menu")
	elif r < .68 and M.menu and M.menu.handles():
		# settings: practice, or quit to the title
		if M.menu.tab != "set": _tab(M.menu, "set")
		else:
			var a: Array = M.menu.hits.filter(func(h): return not str(h[1].get_method()) in ["close"])
			var h: Array = a[-1] if rng.randf() < .5 else a[rng.randi() % a.size()]
			did("settings: %s" % h[1].get_method())
			_tap_rect(h[0], M.menu)
			_lift(1)
			_tap_rect(h[0], M.menu)
			annoy_t = .2
	elif r < .80 and not (aim_.begins_with("fight") or aim_.begins_with("game")) and M.world:
		_kill()
	elif r < .88:
		# folded, or turned
		var s: Vector2i = SIZES[rng.randi() % SIZES.size()]
		did("screen is %s now" % s)
		get_window().size = s
	elif not ui.hits.is_empty() and ui != M.menu and not (ui == M.screens and ui.mode == "confirm"):
		var h: Array = ui.hits[rng.randi() % ui.hits.size()]
		did("double tap on %s: %s" % [_name(ui), h[1].get_method()])
		for k in 2:
			_tap(h[0].get_center())
			_lift(1)
	return true

## The app is gone, with or without a word of warning, and opened again.
func _kill() -> void:
	relaunches += 1
	var warned := rng.randf() < .7
	did("%s during %s" % ["closed" if warned else "killed", _busy_with()])
	var calm: bool = _free() or M.menu != null and M.world and not M.moving and M.btl == null
	quit_state = _state() if warned and calm else {}
	if warned: get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_PAUSED)
	for i in fingers.keys(): _lift(i)
	var had := G.has_save()
	if M.city and M.city != M.world: M.city.free()
	M.free()          # at once: nothing of the old one may go on, as when the app is really gone
	fight_now = {}
	_launch()
	if not had: stage = 0
	check_after = 1

var check_after := 0

## What a save has to bring back.
func _state() -> Dictionary:
	return {"step": G.step, "tokens": G.tokens, "items": G.items.duplicate(), "party": G.party.duplicate(true), "map": G.map, "flags": G.flags.size() - (M.world.timers.size() if M.world else 0), "gear": G.flag_gear.duplicate(), "on": G.equipped.duplicate(), "clues": G.clues.duplicate(), "vars": G.vars.duplicate()}

func _watch(dt: float) -> void:
	if check_after == 1 and M.world and not M.screens.visible:          # before anybody has touched anything
		check_after = 0
		if not quit_state.is_empty():
			var now := _state()
			for k in quit_state:
				if k == "flags" and absi(now[k] - quit_state[k]) <= 1: continue      # one that runs out
				if var_to_str(now[k]) != var_to_str(quit_state[k]): bug("lost when the app was closed", "%s was %s, is %s" % [k, str(quit_state[k]).left(150), str(now[k]).left(150)])
		quit_state = {}
	if stage == 0: return
	super(dt)

# ------------------------------------------------------------------ fighting

func _box(_dt: float) -> void:
	b = M.btl
	var h := hand_
	if b.menu == "" or b.menu == "coach" and b.frozen:
		# a lesson that stands still until there is a tap: after a moment there is one
		if b.frozen and wait_ <= 0:
			cue_plan.erase("guess")
			_tap(_mid(.5, .7))
			wait_ = .25
			# a press that has to be held
			for c in b.cues:
				if c.res == "" and c.len > 0: fingers[1].until = t + 60.0 / b.bpm * c.len * 3 + .5
			return
		if b.act.get("k", "") == "guess" and b.act.stop < 0:
			if not cue_plan.has("guess"): cue_plan.guess = b.act.b0 + 1 - .1 + rng.randfn(0, h.off) * 2.5
			if b.beat >= cue_plan.guess:
				_tap(_mid(.5, .7))
				cue_plan.erase("guess")
			return
		cue_plan.erase("guess")
		for c in b.cues:
			if c.res != "" or c.has("done"): continue
			if not c.has("aim"):
				c.aim = b.secs(c.b) + rng.randfn(0, h.off) + G.settings.offset - 1.0 / maxf(20, fps_)
				if c.feint: c.skip = rng.randf() > h.fake
				else: c.skip = rng.randf() < h.forget
			if not c.skip and b.clock >= c.aim:
				c.done = true
				# both together count with one tap
				for q in b.cues:
					if q != c and absf(q.b - c.b) < .05: q.done = true
				if fingers.has(1): _lift(1)
				_tap(_mid(rng.randf_range(.2, .8), rng.randf_range(.3, .85)), 1, .05)
				if c.len > 0 and fingers.has(1): fingers[1].until = t + 60.0 / b.bpm * c.len + (.12 if rng.randf() > h.forget else -.3)
		return
	if b.menu != last or b.menu == "cmd" and b.actor + str(b.rounds) != box_who:
		last = b.menu
		box_who = b.actor + str(b.rounds)
		wait_ = h.react * rng.randf_range(.7, 1.8) + (.35 if b.menu == "cmd" else 0.0)
		return
	if wait_ > 0: return
	wait_ = h.react + .15
	match b.menu:
		"cmd":
			if b.only != "":
				aim = [b.only]
				_press_btn(b, "choose", b.only)
				return
			turn += 1
			aim = _pick()
			if goal_flee(): aim = ["flee"]
			var k: String = aim[0]
			if k == "item": _press_btn(b, "choose", "items")
			elif k == "flee": _press_btn(b, "choose", "flee")
			elif k == k.to_upper(): _press_btn(b, "choose", k)
			else: _press_btn(b, "choose", "pipes")
		"pipes":
			var o := b.pipes().filter(func(q): return not aim.is_empty() and q[0] == aim[0])
			if o.is_empty() and b.only == "pipes": o = [b.pipes()[0]]
			if o.is_empty() or not _press_btn(b, "choose", o[0]): _press_btn(b, "choose", "back")
		"items":
			if aim.size() < 2 or not aim[1] is String or not _press_btn(b, "choose", aim[1]): _press_btn(b, "choose", "back")
		"target":
			var f = aim[1] if aim.size() > 1 and aim[1] is Dictionary and aim[1].alive else b.alive_foes()[0]
			_tap(b.at(f) + Vector2(rng.randf_range(-12, 12), rng.randf_range(-12, 12)))
		"coach":
			if not _press_btn(b, "choose", "ok" if rng.randf() < .7 else "skip"): _tap(_mid(.5, .8))
		"levelup": _press_btn(b, "choose", ["pow", "mhp", "def", "mcyc", "spd", "nice"][rng.randi() % 6])
		"practice":
			if rng.randf() < .3 or state_t > 40: _press_btn(b, "choose", "done")
			else: _tap_rect(b.hits[rng.randi() % b.hits.size()][0], b)
		_: _tap(_mid(.5, .7))

var box_who := ""
var fps_ := 60.0

func goal_flee() -> bool:
	return not b.is_boss and not aim_.begins_with("fight") and rng.randf() < (.04 if bot == "beginner" else .01)

func _pick() -> Array:
	if rng.randf() < hand_.daft:
		# always the same, or whatever comes to mind
		var mine: Array = b.moves(b.actor).map(func(m): return m[0])
		var fs := b.alive_foes()
		var u := b.usable()
		if bot != "beginner" and not u.is_empty() and b.alive_heroes().any(func(p): return G.party[p].hp < G.party[p].mhp * .4): return ["item", u[0]]
		return [mine[0] if rng.randf() < .6 else mine[rng.randi() % mine.size()], fs[rng.randi() % fs.size()]]
	return super()
