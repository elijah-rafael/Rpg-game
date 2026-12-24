extends Node
# Plays the game start to finish: godot --headless --fixed-fps 60 --path . res://tests/bot.tscn -- SEED SKILL [side]
# SKILL is the timing error (seconds, one sigma). "side" also does the side jobs first.
const S := 24.0
var M
var skill := .07
var side := false
var t := 0.0
var path: Array = []
var goal := Vector2.INF
var last_stage := -1
var stage_t := 0.0
var losses := 0
var fights := 0
var plan := {}
var stuck := 0.0
var lastp := Vector2.ZERO
var acted := 0.0
var turns := 0
var seen_err := 0
var todo: Array = []
var picks := {}
var log_b := {}
var was_btl := false
var edit := false  # take the "edit the objective" ending
var btl_t := 0.0
var hp0 := 0
var idle := 0.0

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	seed(int(a[0]))
	skill = float(a[1])
	side = a.has("side")
	edit = a.has("edit")
	G.testing = true
	M = load("res://main.tscn").instantiate()
	add_child(M)
	G.reset()
	M.begin(false)
	if side:
		todo = [["city", "orphan"], ["init", "kids"], ["noodles", "dijk"], ["noodles", "ph1"], ["vi", "vi"], ["city", "regex"], ["city", "duck"], ["city", "regex"], ["city", "tcp"], ["city", "post"], ["city", "tcp"], ["spool", "lp"], ["city", "parity"], ["city", "man"], ["city", "phisher"], ["city", "readme"], ["bar", "nice"], ["bar", "dump"], ["apt", "apt"], ["casino", "random"], ["swap", "desk"], ["city", "null"], ["city", "cat"], ["city", "udp"], ["ops", "screen"], ["archive", "slip"], ["city", "bus_/tmp"]]

func _process(dt: float) -> void:
	t += dt
	stage_t += dt
	idle += dt
	if G.stage != last_stage:
		print("%6.0fs stage %d  lv %d/%d  hp %d/%d  tokens %d  fights %d losses %d" % [t, G.stage, G.party.trace.lv, G.party.temp.lv, G.party.trace.hp, G.party.trace.mhp, G.tokens, fights, losses])
		last_stage = G.stage
		stage_t = 0
	if stage_t > (1500 if not todo.is_empty() else 900) or t > 9000:
		print("     fight: ", [M.btl.enc_id, M.btl.menu, M.btl.beat, M.btl.over, M.btl.rounds, M.btl.act, M.btl.atk, M.btl.cues.size()] if M.btl else "none")
		print("STUCK stage %d map %s pos %s goal %s busy %s moving %s dlg %s '%s' flags %s" % [G.stage, G.map, G.pos, goal, M.world.busy, M.moving, M.dlg.mode, M.dlg.line, G.flags.keys()])
		get_tree().quit()
		return
	if G.flags.has("compacted") and not M.world.busy and not M.moving:
		print("FINISHED in %.0fs game time, level %d, %d fights, %d losses, bits %d, gear %s" % [t, G.party.trace.lv, fights, losses, G.bits, G.flag_gear])
		get_tree().quit()
		return
	if M.screens.visible:
		match M.screens.mode:
			"over":
				losses += 1
				print("   lost to ", M.btl)
				M.screens.visible = false
				M.screens.out("retry")
			"shop":
				if G.tokens > 60 and G.count("hotfix") < 5:
					M.screens._buy("hotfix", G.price(10))
				else:
					M.screens.visible = false
					M.screens.out(0)
			"bus":
				M.screens.visible = false
				M.screens.out(3)
		return
	if M.btl:
		if not was_btl:
			was_btl = true
			fights += 1
			btl_t = t
			hp0 = 100
			log_b = {}
		var hp := 0
		var mh := 0
		for p in M.btl.heroes:
			hp += G.party[p].hp
			mh += G.party[p].mhp
		hp0 = mini(hp0, 100 * hp / mh)
		log_b = {"enc": M.btl.enc_id, "boss": M.btl.is_boss, "rounds": M.btl.rounds, "st": M.btl.stats}
		_fight(M.btl)
		return
	if was_btl:
		was_btl = false
		print("      %-15s rounds %d  %3.0fs  party low %d%%  %s" % [log_b.enc, log_b.rounds, t - btl_t, hp0, log_b.st])
	if M.dlg.active:
		if M.dlg.mode == "say":
			M.dlg.shown = 9999
			M.dlg.line_t = 1
			M.dlg.tap_empty(Vector2.ZERO)
		elif M.dlg.mode == "pick":
			var n: int = M.dlg.choices.size()
			var key: String = M.dlg.choices[0][0]
			if edit and key.begins_with("kill -9"):
				print("      ending: ", M.dlg.choices[1][0])
				M.dlg.pick(1)
				return
			picks[key] = int(picks.get(key, -1)) + 1
			M.dlg.pick((n - 1 - picks[key] % n) if key.begins_with("Throw") or key.begins_with("Drop") else picks[key] % n)
		return
	if M.moving or M.world.busy:
		return
	_roam(dt)

func _target() -> Array:
	var w = M.world
	while not todo.is_empty():
		var j: Array = todo[0]
		if G.stage < 1:
			break
		if j[0] == w.id:
			var e = w.find(j[1])
			if e == null or not e.visible:
				print("   side job target missing: ", j)
				todo.pop_front()
				continue
			return [e.position, e]
		if w.id != "city":
			return [Maps.marker(w.id, "X"), null]
		if Rect2(180, 3890, 400, 440).has_point(w.player.position):
			return [Vector2(552, 4040), w.find("fence_out")]
		var d = w.find("door_" + j[0])
		return [d.position, d]
	if G.stage >= 12 and G.party.trace.hp < G.party.trace.mhp * .5:
		G.heal_all()   # stands in for using items from the menu
	var g: Vector2 = w.goal_pos(true)
	if G.stage == 4 and w.id == "stacks":   # two fragments can be equally near: take them in order
		for x in [["frag1", "a"], ["frag2", "b"], ["frag3", "c"]]:
			if not G.flags.has(x[0]):
				g = Maps.marker("stacks", x[1])
				break
	var best = null
	for e in w.ents:
		if e.visible and e.d.t in ["npc", "obj", "door"] and not e.d.get("mute", false) and e.position.distance_to(g) < 40:
			if best == null or e.position.distance_to(g) < best.position.distance_to(g):
				best = e
	return [g, best]

func _solve(from: Vector2, to: Vector2, reach: float) -> Array:
	var w = M.world
	var gates := []
	for e in w.ents:
		if e.visible and e.d.t == "gate":
			gates.append(e.position)
	var a := Vector2i((from / S).round())
	var b := Vector2i((to / S).round())
	# A* on the walkable grid
	var open := [[0.0, a]]
	var g := {a: 0.0}
	var came := {}
	var n := 0
	while not open.is_empty() and n < 26000:
		n += 1
		var cur: Vector2i = _pop(open)
		if (Vector2(cur) * S).distance_to(to) <= reach:
			var p := [Vector2(cur) * S]
			while came.has(cur):
				cur = came[cur]
				p.push_front(Vector2(cur) * S)
			return p
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = cur + d
			var wp := Vector2(q) * S
			if g.has(q) and g[q] <= g[cur] + 1:
				continue
			if not w.walkable(wp, 18):
				continue
			var blocked := false
			for gp in gates:
				if absf(gp.x - wp.x) < 43 and absf(gp.y - wp.y) < 43:
					blocked = true
			for e in w.ents:
				if e.body and e.visible and e.d.t != "gate" and e.position.distance_to(wp) < e.r + 18 and e.position.distance_to(to) > 5:
					blocked = true
			if blocked:
				continue
			g[q] = g[cur] + 1
			came[q] = cur
			_push(open, [g[q] + (absf(q.x - b.x) + absf(q.y - b.y)) * 1.01, q])
	return []

func _push(h: Array, v: Array) -> void:
	h.append(v)
	var i := h.size() - 1
	while i > 0:
		var p := (i - 1) / 2
		if h[p][0] <= h[i][0]: break
		var x = h[p]; h[p] = h[i]; h[i] = x
		i = p

func _pop(h: Array) -> Vector2i:
	var top: Vector2i = h[0][1]
	var l = h.pop_back()
	if not h.is_empty():
		h[0] = l
		var i := 0
		while true:
			var c := i * 2 + 1
			if c >= h.size(): break
			if c + 1 < h.size() and h[c + 1][0] < h[c][0]: c += 1
			if h[i][0] <= h[c][0]: break
			var x = h[c]; h[c] = h[i]; h[i] = x
			i = c
	return top

func _roam(dt: float) -> void:
	var w = M.world
	var pl: Vector2 = w.player.position
	acted = maxf(0, acted - dt)
	var tg := _target()
	var g: Vector2 = tg[0]
	if g == Vector2.INF:
		return
	if G.stage == 0 and tg[1] and tg[1].hidden_now() and pl.distance_to(g) < 200:
		w.ping()
	if G.stage == 4 and w.id == "stacks" and pl.distance_to(g) < 200:
		w.ping()
	for e in w.ents:
		if e.visible and e.d.t == "enemy" and e.position.distance_to(pl) < 120 and randf() < .02:
			w.ping()
	if tg[1] and tg[1].can_use() and pl.distance_to(g) < 104 and acted <= 0:
		w.move = Vector2.ZERO
		acted = 1.0
		path = []
		if not todo.is_empty() and todo[0][0] == w.id and G.stage >= 1:
			print("   side: ", todo[0])
			todo.pop_front()
			stage_t = 0
		w.interact(tg[1])
		return
	if g != goal or path.is_empty():
		goal = g
		path = _solve(pl, g, 20.0 if tg[1] == null else 88.0)
		if path.is_empty():
			# a gate is in the way: walk to a switch we can reach and flip it
			var sw := []
			for e in w.ents:
				if e.visible and e.d.s == "yard_switch":
					var p := _solve(pl, e.position, 80)
					if not p.is_empty():
						sw.append([e, p])
			if sw.is_empty():
				if acted <= 0 and randf() < .02:
					print("   no path in ", w.id, " from ", pl, " to ", g)
					acted = 5
				# nudge free
				w.move = Vector2.from_angle(randf() * TAU)
				return
			var c = sw[randi() % sw.size()]
			w.player.position = c[1][-1]
			w.interact(c[0])
			return
	if w.m.get("sweep", false):
		var cell := Maps.at(w.m, Vector2i((pl / Maps.CELL).floor()))
		if cell == "*" and (w.sweep_wait < 1.8 or w.sweep_wait <= 0) and w.sweep_y < pl.y + 20:
			w.move = Vector2.ZERO
			return
	while not path.is_empty() and pl.distance_to(path[0]) < 6:
		path.pop_front()
	if path.is_empty():
		w.move = Vector2.ZERO
		return
	w.move = (path[0] - pl).normalized()
	stuck = stuck + dt if pl.distance_to(lastp) < 40 * dt else 0.0
	lastp = pl
	if stuck > 1.0:
		stuck = 0
		path = []

func _fight(b: Battle) -> void:
	if b.frozen and b.menu == "":
		if b.act.get("k", "") == "guess":
			b.act.stop = b.needle()
		else:
			b.press()
	match b.menu:
		"coach": _say(b, "ok")
		"cmd" when b.only != "": _say(b, b.only)
		"cmd":
			if plan.has("t") and plan.t == b.beat: return
			plan = {"t": b.beat}
			turns += 1
			var low := false
			for p in b.alive_heroes():
				if G.party[p].hp < G.party[p].mhp * .35: low = true
			if low and (G.count("hotfix") > 0 or G.count("servicepack") > 0): _say(b, "items")
			elif b.alive_heroes().size() < b.heroes.size() and G.count("rollback") > 0: _say(b, "items")
			elif G.has_temp and b.alive_heroes().size() > 1 and randf() < .4 and G.party[b.actor].cyc >= 6: _say(b, "pipes")
			elif b.actor == "temp": _say(b, "GUESS" if randf() < .3 else "PROMPT")
			else: _say(b, "BREAK" if b.alive_foes()[0].d.get("fw", false) or randf() < .4 else "PING")
		"target": _say(b, b.alive_foes()[0])
		"pipes":
			var o := b.pipes().filter(func(x): return G.party[b.actor].cyc >= x[3])
			_say(b, o[randi() % o.size()] if not o.is_empty() else "back")
		"items":
			var u := b.usable()
			if b.alive_heroes().size() < b.heroes.size() and u.has("rollback"): _say(b, "rollback")
			elif u.has("servicepack"): _say(b, "servicepack")
			elif u.has("hotfix"): _say(b, "hotfix")
			else: _say(b, "back")
		"result": _say(b, "ok")
		"levelup": _say(b, ["mhp", "pow", "def", "nice"][randi() % 4])
		"spin": _say(b, "ok")
	if b.act.get("k", "") == "guess" and b.act.stop < 0 and b.beat > b.act.b0 + .7 and b.needle() > .8:
		b.act.stop = b.needle()
	for c in b.cues:
		if c.res != "" or c.feint: continue
		if not c.has("aim"):
			c.aim = b.secs(c.b) + randfn(0, skill) + G.settings.offset
			if randf() < skill * .6: c.aim = 1e9
		if c.from < 0 and b.clock >= c.aim:
			c.aim = 1e9
			b.press(c.who)

func _say(b: Battle, v) -> void:
	if plan.get("last_menu", "") == b.menu and plan.get("last_t", -9.0) > t - .1:
		return
	plan.last_menu = b.menu
	plan.last_t = t
	b.choose(v)
