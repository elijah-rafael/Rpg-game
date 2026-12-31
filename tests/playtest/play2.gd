extends "res://tests/playtest/play.gd"
## The testers of the second stress test. The same fingers as play.gd, and no short cuts: a fight or a minigame is never
## opened from outside, somebody walks up to it.
##
##   godot --headless --fixed-fps 60 --path . res://tests/playtest/play2.tscn -- SEED bot:KIND goal:GOAL [options]
##
## bot   runner     speedrunner: reads nothing, runs from every street fight, skips every ride, never rests
##       complete   wants everything: every case, collection, person, door and shop
##       breaker    waits for the worst moment (dying, winning, half through a door, a question that has just come up) and then
##                  presses back, closes the app, folds the phone, taps twice or gets a call, all in that same frame
##       edge       taps the outermost pixel of every button, and at the last moment that still counts
##       clumsy     late, double, sliding and accidental touches, a palm on the glass
##       returning  plays a little, closes the app (or it is killed), comes back, for as long as it takes
##       skilled, average, beginner, chaos, menu, explorer, idle: as in play.gd
## goal  visit:ID,ID,...   walks up to each of these (people, things, doors, enemies, pieces) and sees through what comes of it
##       hundred           everything there is, then the last page
##       and those of play.gd, except fight: and game:
## more  resume     goes on from the save that is there (a real restart of the app)
##       real       the game does not know that it is tested: its real clock, the music's beat, the slow chapter cards. Start it
##                  without --fixed-fps, so that it runs in real time
##       lag        every now and then a frame that takes as long as the engine allows
##       after:F mut:N   the first F frames as always for this seed, then different luck and a worse hand (mutator)
## In the RUN line: near = how close it came to going wrong; hits = for every fight how hard and how suddenly it hurt.

const MORE := {
	"runner": {"react": .05, "off": .025, "forget": .0, "fake": .0, "slip": .0, "daft": .02, "read": .02, "patience": 40},
	"complete": {"react": .2, "off": .05, "forget": .01, "fake": .05, "slip": .01, "daft": .1, "read": .1, "patience": 40},
	"breaker": {"react": .3, "off": .07, "forget": .03, "fake": .1, "slip": .03, "daft": .2, "read": .25, "patience": 40},
	"edge": {"react": .15, "off": .0, "forget": .0, "fake": .0, "slip": .0, "daft": .1, "read": .1, "patience": 40},
	"clumsy": {"react": .5, "off": .11, "forget": .08, "fake": .3, "slip": .15, "daft": .5, "read": .4, "patience": 40},
	"returning": {"react": .3, "off": .07, "forget": .03, "fake": .1, "slip": .02, "daft": .2, "read": .2, "patience": 40},
}
var targets := []
var missed := {}
var resume := {}
var lag := false
var real_ := false
var dim_ := 0
var mut_at := -1
var mut := 0
var near_ := {"hp": 1.0, "ui": 0.0, "wriggle": 0, "walk": 0.0}
var later_ := []              # taps that come too late: [when, where, finger]
var next_close := 0.0
var moment := {}
var moments := 0
var lost_before := {}
var town := []
var step_seen := -1
var chore_key := ""
var chores_ := []
var hurts := {}

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	for x in a:
		if x == "resume":
			for f in [G.SAVE, G.SAVE + ".bak", G.SAVE + ".tmp"]:
				if FileAccess.file_exists(f): resume[f] = FileAccess.get_file_as_bytes(f)
		if x == "lag": lag = true
		if x == "real": real_ = true
		if x.begins_with("after:"): mut_at = int(x.substr(6))
		if x.begins_with("mut:"): mut = int(x.substr(4))
	super()
	if MORE.has(bot):
		hand_ = MORE[bot]
		skill = hand_.off
	if aim_.begins_with("visit:"): targets = Array(aim_.substr(6).split(",", false))
	next_close = rng.randf_range(20, 200)

func _launch() -> void:
	for f in resume:
		var o := FileAccess.open(f, FileAccess.WRITE)
		o.store_buffer(resume[f])
		o.close()
	resume = {}
	super()

func finish(how: String) -> void:
	if not is_processing(): return
	near_.wriggle = wriggle
	print("NEAR " + JSON.stringify({"near": near_, "missed": missed, "moments": moments, "hits": hurts.values(), "closed": Content.case_ids.filter(func(i): return Cases.state(i) == "closed").size(), "left": _left().size() if aim_.begins_with("visit") else 0}))
	super(how)

# ------------------------------------------------------------------ the loop

func _process(dt: float) -> void:
	if real_: G.testing = false
	if lag: Engine.time_scale = _spike() if rng.randf() < .012 else 1.0
	# three runs in four do not draw what is only there to be looked at (traffic, boats, birds, passers-by, signs): it goes on
	# moving, and leaving out the pictures takes a third of the time off a run. The other runs draw everything
	if int(args[0]) % 4 > 0 and M and is_instance_valid(M) and M.world and dim_ != M.world.get_instance_id():
		dim_ = M.world.get_instance_id()
		for c in M.world.get_children():
			if c is Traffic or c is Port or c is Boats or c is SeaLife or c is DeckCars or c is Crowd: c.visible = false
			elif c is Labels:
				c.visible = false
				c.set_process(false)
	if frames == mut_at and mut > 0:
		seed(mut)
		rng.seed = mut
		hand_ = hand_.duplicate()
		for k in ["react", "off", "forget", "slip", "daft"]: hand_[k] = hand_[k] * rng.randf_range(1.0, 1.9) + .01
	for q in later_.duplicate():
		if t >= q[0]:
			later_.erase(q)
			super._tap(q[1], q[2])
	if is_processing() and M and is_instance_valid(M) and stage > 0:
		if bot == "breaker": _worst()
		if bot == "returning": _come_and_go(dt)
	near_.ui = maxf(near_.ui, ui_same if not (M.screens.visible and M.screens.mode == "term") else 0.0)
	_how_it_hurts()
	super(dt)

## The longest step the engine ever gives a frame, however long the phone was busy (8 ticks of its physics clock).
func _spike() -> float:
	return .133 * float(fps_)

func _reached(dt: float) -> bool:
	if super(dt): return true
	if stage == 0 or not M.world: return false
	if aim_.begins_with("visit:"):
		if M.btl and not M.btl.practice:
			for e in M.world.ents:
				if e.d.t == "enemy" and e.d.id in targets and e.position.distance_to(M.world.player.position) < 90: seen_n[e.d.id] = 1
		if _free() and results.lost >= 5:
			# a place far too dangerous for this level: a person has turned back by now
			finish("turned back")
			return true
		if _free() and acted <= 0 and _left().is_empty():
			finish("won" if missed.is_empty() else "done")
			return true
	elif aim_.begins_with("case:") and _free() and results.lost >= 5:
		finish("turned back")          # the list says "level 15", the player is level 7
		return true
	elif aim_ == "hundred":
		if step_seen != G.step:
			step_seen = G.step
			chore_key = ""
		if _free() and G.step >= Content.steps.size() and _everything().is_empty():
			var open := Content.case_ids.filter(func(i): return Cases.state(i) != "closed")
			if not open.is_empty(): bug("not everything can be finished", ", ".join(open))
			finish("won" if open.is_empty() else "done")
			return true
	return false

## What is still to be visited, as things in the world.
func _left() -> Array:
	var out := []
	for id in targets:
		var e = Content.by_id.get(id)
		if e == null: e = _named(id)
		if e == null or missed.has(id): continue
		if e.t == "bit":
			if G.flags.has(id): continue
		elif seen_n.get(id, 0) > 0: continue
		if nogo.has(id):
			missed[id] = "no way"
			continue
		if not G.cond(e.c) or e.m != "city" and not _open_to(e.m):
			missed[id] = "not there (any more)"
			continue
		out.append(e)
	return out

var names_ := {}
func _named(id: String):
	if names_.is_empty():
		for e in Data.entities(): names_[e.id] = e
	return names_.get(id)

## Everything somebody could still do now, main case left out.
func _everything() -> Array:
	var key := "%d %d %d %d %d" % [G.step, G.flags.size(), done_n, nogo.size(), G.tokens]
	if key == chore_key: return chores_
	chore_key = key
	chores_ = _chores()
	if chores_.is_empty() and bot in ["complete", "returning"]:
		if town.is_empty(): town = Data.entities().filter(func(e): return e.t in ["npc", "obj", "door"] and not e.get("mute", false))
		for sec in SECTOR_AT:
			if G.step < Content.index_of(SECTOR_AT[sec]): continue
			for e in town:
				if seen_n.get(e.id, 0) == 0 and not nogo.has(e.id) and G.cond(e.c) and _open_to(e.m) and not Foes.foes.has(e.id) and _sector_of(e) == sec: chores_.append(e)
			if not chores_.is_empty(): break
	return chores_

var sec_of := {}
func _sector_of(e: Dictionary) -> String:
	if not sec_of.has(e.id):
		var d = e if e.m == "city" else Content.by_id.get("to_" + Content.chain(e.m)[0])
		sec_of[e.id] = City.sector(d.p) if d and d.p is Vector2 else ""
	return sec_of[e.id]

func _wants() -> Array:
	if aim_.begins_with("visit:"): return _left()
	if aim_ == "hundred" and not tired_ and G.step > 5:
		var l := _everything()
		if not l.is_empty(): return l
	return super()

func wants_heal() -> bool:
	if bot == "runner": return false
	var r := super()
	if not r and aim_ == "hundred" and G.who().any(func(p): return G.party[p].hp < G.party[p].mhp * .35): tired_ = true
	return r

func goal_flee() -> bool:
	if bot == "runner": return not b.is_boss and not M.dlg.active
	return super()

func _ping() -> void:
	super()

## Skips the train at once.
func _human(dt: float) -> void:
	if bot == "runner" and M.world and M.world.riding and not fingers.has(1): super._tap(_mid(.5, .7))
	super(dt)
	near_.walk = maxf(near_.walk, t - target_t if target != "" else 0.0)

# ------------------------------------------------------------------ how a fight hurts

## For every fight: the largest part of all health lost between two of our turns, whether somebody fell before anybody could
## do anything, and the shortest time between seeing an attack and having to answer it.
func _how_it_hurts() -> void:
	var x = M.btl if M and is_instance_valid(M) else null
	if x == null or x.practice or x.coaching: return
	var k: int = x.get_instance_id()
	var hp := 0.0
	var mh := 0.0
	for p in x.heroes:
		hp += maxi(0, G.party[p].hp)
		mh += G.party[p].mhp
	if not hurts.has(k): hurts[k] = {"enc": x.enc_id, "lv": int(G.party.trace.lv), "foe": x.foes.map(func(f): return int(f.d.lv)).max() if not x.foes.is_empty() else 0, "burst": 0.0, "at": hp / mh, "turns": 0, "early": false, "lead": 9.0, "m": ""}
	var h: Dictionary = hurts[k]
	if x.menu != h.m:
		h.m = x.menu
		if x.menu == "cmd":
			h.turns += 1
			h.at = hp / mh
	h.burst = snappedf(maxf(h.burst, h.at - hp / mh), .01)
	if hp <= 0 and h.turns == 0: h.early = true
	for c in x.cues:
		if c.atk and not c.feint: h.lead = snappedf(minf(h.lead, x.secs(c.b - c.born)), .01)
	if x.over and not x.alive_foes().is_empty() and hp <= 0 and not h.has("lost"): h.lost = true
	if x.over and x.alive_foes().is_empty(): near_.hp = minf(near_.hp, snappedf(hp / mh, .01))

# ------------------------------------------------------------------ the worst moment

func _now_() -> Dictionary:
	var d := {}
	if M.btl:
		d.menu = "fight " + M.btl.menu
		d.over = M.btl.over
		for p in M.btl.heroes: d[p] = G.party[p].hp <= 0
		d.foes = M.btl.alive_foes().size()
		d.frozen = M.btl.frozen
	d.screen = M.screens.mode if M.screens.visible else ""
	d.credits = M.screens.credits.visible
	d.say = M.dlg.mode if M.dlg.active else "-"
	d.fade = 0 if M.fader.color.a < .05 else (2 if M.fader.color.a > .95 else 1)
	d.move = M.moving
	d.card = 0 if M.card_a <= 0 else (2 if M.card_a >= 1 else 1)
	d.file = M.menu != null
	d.board = M.board.visible
	var z = _puzzle()
	d.game = "" if z == null else ("solved" if z.over > 0 else "on")
	if M.world:
		d.ride = M.world.riding
		d.place = M.world.id
		d.near = M.world.near != null
	d.lv = G.party.trace.lv
	d.step = G.step
	return d

var killed_in := {}
func _worst() -> void:
	var now := _now_()
	if now == moment: return
	var what := []
	for k in now:
		if moment.get(k) != now[k]: what.append(k)
	moment = now
	if what == ["near"] and rng.randf() < .9 or what == ["say"] and rng.randf() < .7: return
	if rng.randf() > .33: return
	moments += 1
	var ui = _top()
	var hs: Array = ui.hits.filter(func(h): return h[1].is_valid()) if ui else []
	if ui == M.screens and ui.mode == "confirm": hs = hs.filter(func(h): return h[1].get_bound_arguments() == [false])
	if ui == M.screens and ui.mode == "title": hs = hs.filter(func(h): return h[1].get_bound_arguments() != ["new"])
	var r := rng.randf()
	did("%s changed: %s" % ["/".join(what), _busy_with()])
	if r < .22:
		M.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
		if rng.randf() < .4: M.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	elif r < .36: _away(rng.randf() < .4)
	elif r < .52:
		# closing the app loses the fight: whoever does it four times over the same one would like to see its end now
		var k: String = str(G.step) + (M.btl.enc_id if M.btl else "")
		if not M.btl or killed_in.get(k, 0) < 4:
			if M.btl: killed_in[k] = killed_in.get(k, 0) + 1
			_kill()
	elif r < .60: get_window().size = SIZES[rng.randi() % SIZES.size()]
	elif not hs.is_empty():
		# two different buttons, or the same one twice, without a picture in between
		for k in 2:
			_lift(1)
			super._tap(hs[rng.randi() % hs.size()][0].get_center())
			_lift(1)
	else:
		for k in 3:
			super._tap(_mid(rng.randf(), rng.randf()), 2)
			_lift(2)

# ------------------------------------------------------------------ comes back again and again

func _come_and_go(dt: float) -> void:
	next_close -= dt
	if next_close > 0: return
	next_close = rng.randf_range(5, 420)
	_kill()

# ------------------------------------------------------------------ hands

func _tap(p: Vector2, i := 1, held := -1.0) -> void:
	if bot != "clumsy" or fingers.has(i):
		super(p, i, held)
		return
	var r := rng.randf()
	if r < .14:
		super(p, i, .02)
		_lift(i)
		super(p, i, .03)
		did("double")
	elif r < .22:
		# slides off
		_touch(p, true, i)
		var d := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(8, 70)
		for k in 4: _drag(p + d * (k + 1) / 4.0, d / 4.0, i)
		_touch(p + d, false, i)
		did("slide")
	elif r < .30: later_.append([t + rng.randf_range(.1, .6), p, i])
	elif r < .38:
		super(p, i, rng.randf_range(.4, 1.1))
	else: super(p, i, held)
	if rng.randf() < .08 and not fingers.has(3):
		# the palm
		var v := get_viewport().get_visible_rect().size
		super(Vector2(rng.randf() * v.x, rng.randf_range(.75, 1) * v.y), 3, rng.randf_range(.1, 1.5))

func _tap_rect(r: Rect2, ui = null) -> void:
	if bot != "edge":
		super(r, ui)
		return
	# one pixel inside a corner or an edge. What lies there is what a person means: nothing else may be on top
	var a := r.position + Vector2(1.5, 1.5)
	var z := r.end - Vector2(1.5, 1.5)
	var p: Vector2 = [a, z, Vector2(a.x, z.y), Vector2(z.x, a.y), Vector2(a.x, r.get_center().y), Vector2(r.get_center().x, z.y)][rng.randi() % 6]
	if not get_viewport().get_visible_rect().has_point(p): p = r.get_center()
	_tap(p)

func _box(dt: float) -> void:
	b = M.btl
	if bot == "edge" and b:
		# the first or the last frame that still counts, give or take one
		for c in b.cues:
			if c.res != "" or c.has("aim"): continue
			c.skip = c.feint
			var w: float = b.window(Battle.GOOD) - 1.6 / maxf(20, fps_)
			c.aim = b.secs(c.b) + G.settings.offset + maxf(.02, w) * (1 if rng.randf() < .5 else -1) - 1.0 / maxf(20, fps_)
	super(dt)
