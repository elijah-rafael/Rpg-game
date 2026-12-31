extends Node
# Plays the game from the alley to the last page, on foot, fights and all:
#   godot --headless --fixed-fps 30 --path . res://tests/bot.tscn -- SEED [SKILL] [all] [skip] [jump] [from:STEP]
# SKILL is the timing error in seconds. "all" also meets everybody and does every side case and collection a sector has
# while the story is there. "quick" wins fights at once too, but pays out for them; "calm" leaves the streets without
# enemies, for somebody who walks round every one of them. "skip" wins fights at once. "jump" goes places without walking. One line per step of the story.
const S := 24.0
const SECTOR_AT := {"4": "cron", "7": "o2meet", "8": "letters", "9": "office2", "1": "cabin", "2": "gatehouse", "3": "gather"}  # do a sector's side cases before this step
const LEVEL := {"5": 28, "6": 28}

var M
var skill := .08
var all := false
var skip := false
var jump := false
var t := 0.0
var step := -1
var step_t := 0.0
var fights := 0
var losses := 0
var wilds := 0
var lost_to := {}
var grids := {}
var path: PackedVector2Array = []
var path_to := Vector2.INF
var acted := 0.0
var used := {}                # entity id -> how often we talked to it since something changed
var stuck := 0.0
var lastp := Vector2.ZERO
var picks := {}
var b: Battle
var last := ""
var last_t := 0.0
var turn := 0
var aim := []
var was := ""
var bt := 0.0
var low := 1.0
var words := 0
var said := ""
var talk_t := 0.0
var walk_t := 0.0
var fight_t := 0.0
var met := {}
var chores_done := {}
var ping_t := 0.0
var rng := RandomNumberGenerator.new()
var opened := {}
var nogo := {}
var todo := []
var live: FileAccess
var target := ""
var target_t := 0.0
var riding_for := ""          # the target we are on the way to a station for
var todo_at := ""
var by_col := {}
var by_look := {}

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var sd := int(a[0]) if a.size() else 1
	seed(sd)
	rng.seed = sd
	if a.size() > 1 and a[1].is_valid_float(): skill = float(a[1])
	all = a.has("all")
	skip = a.has("skip")
	jump = a.has("jump")
	G.testing = true
	G.settings.merge({"cues": true, "offset": .03, "assist": false}, true)
	if a.has("calm"):
		Foes.read()
		Foes.wild = {}
	M = _new_main(a)
	add_child(M)
	G.reset()
	for x in a:
		if x.begins_with("out:"):
			live = FileAccess.open(x.substr(4), FileAccess.WRITE)
	for x in a:
		if x.begins_with("from:"):
			_skip_to(x.substr(5))
			M.begin(true)
			return
	M.begin(false)

## The game itself, with the fights made short if asked for.
func _new_main(a: Array) -> Node:
	var m = load("res://main.tscn").instantiate()
	if a.has("quick"):
		var fake := GDScript.new()
		fake.source_code = """extends "res://src/main.gd"
var fought := 0
var street := 0
func battle(enc: String, _b := "", pick := -1, story := false, f := "") -> String:
	await get_tree().process_frame
	if f != "": G.flags[f] = true
	fought += 1
	if not story: street += 1
	var pool: Array = Data.ENC[enc]
	var got := Battle.worth((pool[pick] if pick >= 0 else pool.pick_random()).map(func(n): return Data.FOES[n]), randf() < .3)
	tally("fought", got[0])
	G.tokens += got[1]
	G.earn(got[0])
	world.refresh()
	return "win"
"""
		fake.reload()
		m.set_script(fake)
	if skip:
		var fake := GDScript.new()
		fake.source_code = "extends \"res://src/main.gd\"\nfunc battle(_a: String, _b := \"\", _c := -1, _d := false, f := \"\") -> String:\n\tawait get_tree().process_frame\n\tif f != \"\": G.flags[f] = true\n\tworld.refresh()\n\treturn \"win\"\n"
		fake.reload()
		m.set_script(fake)
	return m

## Pretends the story up to a step has happened. Good enough to try a part of it.
func _skip_to(id: String) -> void:
	Content.read()
	G.step = Content.index_of(id)
	G.has_temp = G.step > Content.index_of("agency")
	var lv := 1
	for s in Content.steps.slice(0, G.step):
		G.flags["past:" + s.id] = true
		lv = maxi(lv, int([0, 1, 3, 5, 8, 10, 12, 14, 17, 20, 22, 25, 28, 30][mini(13, s.ch)]))
	for p in G.party: M.level_to(p, lv)
	G.heal_all()
	G.map = "city"
	G.pos = City.stop("4") + Vector2(0, 90)

func say(s: String) -> void:
	print("%5.0fm  %s" % [t / 60, s])
	if live:        # a long run can be followed while it goes
		live.store_line("%5.0fm  %s" % [t / 60, s])
		live.flush()

func finish(how: String) -> void:
	say("%s  level %d/%d, %d fights (%d in the street), %d lost %s, %d words read, walking %dm talking %dm fighting %dm" % [how, G.party.trace.lv, G.party.temp.lv, fights, wilds, losses, lost_to, words, walk_t / 60, talk_t / 60, fight_t / 60])
	for lv in M.ledger:
		var l: Dictionary = M.ledger[lv]
		say("level %2d: %2d fights gave %5d, %2d other things gave %5d, needed %d" % [lv, l.get("n_fought", 0), l.get("fought", 0), l.get("n_told", 0), l.get("told", 0), G.xp_next(lv)])
	var st := {"closed": 0, "open": [], "": []}
	for id in Content.case_ids:
		var s := Cases.state(id)
		if s == "closed": st.closed += 1
		else: st[s].append("%s %d" % [id, Cases.step(id)])
	say("side cases and collections: %d closed, open %s, not found %s" % [st.closed, st.open, st[""]])
	set_process(false)
	get_tree().quit()

func _process(dt: float) -> void:
	if M and M.card_a > .9: M.card_done = true        # a chapter's card waits for a tap
	t += dt
	step_t += dt
	acted -= dt
	ping_t -= dt
	if G.step != step:
		step = G.step
		step_t = 0
		used = {}
		var s = Content.steps[step] if step < Content.steps.size() else {"id": "end", "ch": 13}
		say("ch %d %-10s lv %d/%d  hp %d/%d  tokens %d  flags %d  fights %d lost %d" % [s.ch, s.id, G.party.trace.lv, G.party.temp.lv, G.party.trace.hp, G.party.trace.mhp, G.tokens, G.flag_gear.size(), M.fought if "fought" in M else fights, losses])
	if step >= Content.steps.size() and not M.world.busy and not M.moving and not M.dlg.active:
		if not all or _chores().is_empty():
			finish("FINISHED")
			return
	if step_t > (30000 if all else 5400):
		say("STUCK at %s: map %s pos %s to %s busy %s moving %s dlg '%s' %s" % [Content.steps[step].id if step < Content.steps.size() else "end", G.map, G.pos.round(), path_to, M.world.busy, M.moving, M.dlg.mode, M.dlg.line])
		say("   points %s   btl %s" % [Cases.points("main").map(func(e): return [e.id, e.m, e.p]), [M.btl.menu, M.btl.beat, M.btl.over] if M.btl else ""])
		finish("STUCK")
		return
	if M.board.visible:
		M.board.close()
		return
	if M.screens.visible:
		match M.screens.mode:
			"over":
				losses += 1
				lost_to[was] = lost_to.get(was, 0) + 1
				M.screens.visible = false
				M.screens.out("retry")
			"shop":
				_shop()
			"train":
				pass
			_:
				M.screens.tap_empty(Vector2.ZERO) if M.screens.has_method("tap_empty") else null
		return
	if M.btl:
		fight_t += dt
		if live and int(t) % 60 == 0 and int(t - dt) % 60 != 0: live.store_line("       fight %s menu %s only %s beat %.1f over %s act %s aim %s frozen %s" % [M.btl.enc_id, M.btl.menu, M.btl.only, M.btl.beat, M.btl.over, M.btl.act.get("k", ""), aim.size(), M.btl.frozen]); live.flush()
		_fight(M.btl)
		return
	if was != "":
		if low < .25 or t - bt > 200: say("      %-14s %3.0fs  %d turns, down to %d%%" % [was, t - bt, turn, low * 100])
		was = ""
		b = null
		_mend()
	if M.dlg.active:
		talk_t += dt
		match M.dlg.mode:
			"say":
				if M.dlg.line != said:
					said = M.dlg.line
					words += said.split(" ").size()
					t += said.length() / 22.0      # somebody reads this
					talk_t += said.length() / 22.0
				M.dlg.shown = 9999
				M.dlg.line_t = 1
				M.dlg.tap_empty(Vector2.ZERO)
			"pick":
				var key: String = M.dlg.prompt + M.dlg.choices[0][0]
				t += 4
				if not picks.has(key):
					picks[key] = rng.randi() % M.dlg.choices.size()
				else:
					picks[key] += 1
				M.dlg.pick(picks[key] % M.dlg.choices.size())
		return
	if M.moving or M.world.busy or M.world.riding:
		return
	walk_t += dt
	if live and int(t) % 60 == 0 and int(t - dt) % 60 != 0: live.store_line("       at %s %s going to %s, path %d, acted %.1f, target %s, mode %s move %s speed %s near %s" % [M.world.id, M.world.player.position.round(), path_to.round(), path.size(), acted, target, M.world.process_mode, M.world.move, M.world.speed.round(), M.world.near.d.id if M.world.near else ""]); live.flush()
	_roam(dt)

func _shop() -> void:
	var sh: Array = Data.SHOPS[M.screens.data.id]
	if not sh.is_empty():
		for f in sh[2]:
			if not G.flag_gear.has(f[0]) and G.tokens > f[1] + 60:
				M.screens._buy_flag(f[0], f[1])
				return
		for i in ["lts", "servicepack", "hotfix", "rollback", "doublejava", "java"]:
			if i in sh[1] and G.count(i) < 4 and G.tokens > G.price(Data.ITEMS[i][2]) * 1.5:
				M.screens._buy(i, G.price(Data.ITEMS[i][2]))
				return
		for u in sh[3] if sh.size() > 3 else []:
			var p := G.upgrade_price(u)
			if G.n("up_" + u) < Data.UPGRADES[u][4] and G.tokens > p * 1.3:
				M.screens._buy_up(u, p)
				return
	M.screens.visible = false
	M.screens.out(0)

## Between fights: whatever is in the bag that helps.
func _mend() -> void:
	for p in G.who():
		var d: Dictionary = G.party[p]
		for i in ["hotfix", "servicepack", "lts"]:
			while d.hp < d.mhp * .55 and G.count(i) > 0:
				G.add_item(i, -1)
				d.hp = mini(d.mhp, maxi(1, d.hp) + int(G.heals(i)[0]))
		d.hp = maxi(d.hp, 1)

# ------------------------------------------------------------------ where to go

## Things to do besides the main case: [entity], nearest first is up to whoever walks.
func _chores() -> Array:
	var out := []
	if by_col.is_empty():
		for e in Data.entities():
			if e.get("col", "") != "": by_col[e.col] = by_col.get(e.col, []) + [e]
			if e.t == "npc": by_look[e.look] = by_look.get(e.look, []) + [e]
	for sec in SECTOR_AT:
		if step < Content.index_of(SECTOR_AT[sec]):
			continue
		for id in Content.case_ids:
			var c: Dictionary = Content.cases[id]
			if c.sec != sec or Cases.state(id) == "closed" or id == "parity" and step < Content.index_of("gather"):
				continue
			if Cases.state(id) == "open":
				if c.col and G.n(id) < Content.total(id):
					for e in by_col[id]:
						if G.cond(e.c) and not nogo.has(e.id): out.append(e)
				else:
					for e in Cases.points(id):
						# a wanted bug far above us has to wait
						if Foes.foes.has(e.id) and Foes.foes[e.id].lv > G.party.trace.lv + 1: continue
						if used.get(e.id, 0) < 6 and not nogo.has(e.id): out.append(e)
			else:
				for e in by_look.get(c.who, []):
					if G.cond(e.c) and used.get(e.id, 0) < 3 and not nogo.has(e.id): out.append(e)
		if not out.is_empty():
			return out
	# everybody has something to say
	return out

func _wants() -> Array:
	if all and step > 5:
		# worked out again only when something has changed
		var now := "%d %d %s %d" % [step, G.flags.size(), used, nogo.size()]
		if now != todo_at:
			todo_at = now
			todo = _chores()
		if not todo.is_empty(): return todo
	return Cases.points("main")

func _root(e: Dictionary) -> Vector2:
	if e.m == "city": return M.world.spot(e) if M.world.id == "city" else e.p
	var c := Content.chain(e.m)
	var d: Dictionary = Content.by_id["to_" + c[0]]
	return d.p

func _roam(dt: float) -> void:
	var w = M.world
	var pl: Vector2 = w.player.position
	var list := _wants()
	if list.is_empty():
		if acted <= 0:
			acted = 20
			say("   nothing to walk towards at %s (map %s)" % [Content.steps[step].id if step < Content.steps.size() else "end", w.id])
		return
	# the nearest of them, from here
	var best = null
	var bd := INF
	for e in list:
		var to = Content.towards(w.id, e)
		var p: Vector2 = Maps.marker(w.id, "X") if to is String else w.spot(to)
		var dd: float = p.distance_to(pl) + (0.0 if e.m == w.id else 3000.0) + int(used.get(e.id, 0)) * 900
		if e.id == target: dd -= 1e6      # finish what you started
		if dd < bd:
			bd = dd
			best = [e, to, p]
	var g: Vector2 = best[2]
	if best[0].id != target:
		target = best[0].id
		target_t = t
	elif t - target_t > (400 if jump else 900):
		say("   gave up on %s in %s, at %s in %s, talked %d times" % [target, best[0].m, pl.round(), w.id, used.get(target, 0)])
		nogo[target] = 1
		target = ""
	var ent = w.find(best[1].id) if best[1] is Dictionary else null
	if ent: g = ent.position
	if w.id == "city" and not jump and City.on_isle(g) != City.on_isle(pl):
		# only the boat goes to the Kernel and back
		var over := G.flags.has("crossed")
		var boat = w.find(("islequay" if over else "isleboat") if City.on_isle(pl) else ("quay2" if over else "cityboat"))
		if boat:
			ent = boat
			g = boat.position
	var far := g.distance_to(pl)
	if ent and ent.d.get("hidden", false) and ent.revealed <= 0 and far < 240 and ping_t <= 0:
		ping_t = 1.2
		w.ping()
	for e in w.ents:
		if e.visible and e.d.t == "enemy" and e.position.distance_to(pl) < 120 and rng.randf() < .02:
			w.ping()
	if ent and ent.can_use() and far - (ent.r - 21) < 104 and acted <= 0:
		w.move = Vector2.ZERO
		acted = .6
		path = []
		path_to = Vector2.INF
		used[ent.d.id] = used.get(ent.d.id, 0) + 1
		if used[ent.d.id] == 25: say("   talked to %s 25 times at %s" % [ent.d.id, Content.steps[mini(step, 60)].id])
		if ent.d.id == target: target = ""
		w.interact(ent)
		return
	# take the train
	if w.id == "city" and step > 6:
		# once off to the station, keep going: at some spots walking and riding are a tie, and flip every frame
		var c: String = w.by_train(g) if riding_for != target else w._nearest_stop(g)
		if c == w._nearest_stop(pl): c = ""
		riding_for = target if c != "" else ""
		if c != "":
			var a: String = w._nearest_stop(pl)
			var st = w.find("station_" + a)
			if st.position.distance_to(pl) < 110 or jump:
				w.busy = true
				M.moving = false
				_train(a, c)
				return
			g = st.position
			ent = st
	if jump:
		var bit: bool = ent != null and ent.d.t == "bit"
		w.place(w.free_spot(g + (Vector2.ZERO if bit else Vector2(0, 40)), 12.0 if bit else 24.0))
		if bit: w.move = Vector2(.05, 0)
		w.refresh()
		if w.id != "city" and best[1] is String: w.player.position = Maps.marker(w.id, "X")
		return
	if g.distance_to(path_to) > 30 or path.is_empty():
		path_to = g
		path = _find(pl, g, 20.0 if ent == null or ent.d.t == "bit" else 60.0)
		if path.is_empty():
			if acted <= 0:
				acted = 6
				say("   no way in %s from %s to %s (%s)" % [w.id, pl.round(), g.round(), best[0].id])
				nogo[best[0].id] = nogo.get(best[0].id, 0) + 1
			w.move = Vector2.from_angle(rng.randf() * TAU)
			return
	while not path.is_empty() and pl.distance_to(path[0]) < maxf(9, 145 * get_process_delta_time()):
		path.remove_at(0)
	if path.is_empty():
		w.move = (g - pl).normalized() * .6
		return
	w.move = _towards(path[0] - pl)
	stuck = stuck + dt if pl.distance_to(lastp) < 40 * dt else 0.0
	lastp = pl
	if stuck > 1.2:
		stuck = 0
		_nudged(pl)
		path = []
		path_to = Vector2.INF
		w.player.position = w.free_spot(pl + Vector2.from_angle(rng.randf() * TAU) * 30)

## The hero got nowhere for a second and is about to be helped along. tests/players.gd writes it down.
func _nudged(_at: Vector2) -> void:
	pass

## The stick, pushed that way: gently for the last bit, or a slow phone's long steps would overshoot for ever.
func _towards(way: Vector2) -> Vector2:
	return (way / (World.SPEED * get_process_delta_time())).limit_length(1)

func _train(a: String, c: String) -> void:
	await M.world.ride(a, c)
	M.world.busy = false
	M.enter_sector(c)
	path = []

func _grid(w) -> AStarGrid2D:
	var key: String = w.id
	if grids.has(key): return grids[key]
	var g := AStarGrid2D.new()
	g.cell_size = Vector2(S, S)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	var r := Rect2i(0, 0, 0, 0)
	var file := ""
	if key == "city":
		r = Rect2i(0, 0, 16200 / int(S), 13200 / int(S))
		file = "/tmp/grid-%s.bin" % FileAccess.get_md5("res://data/city.dat")
	else:
		var sz := Vector2(Maps.size(w.m)) * Maps.CELL / S
		r = Rect2i(0, 0, int(sz.x) + 1, int(sz.y) + 1)
	g.region = r
	g.update()
	var bytes := FileAccess.get_file_as_bytes(file) if file != "" and FileAccess.file_exists(file) else PackedByteArray()
	var make := bytes.size() != r.size.x * r.size.y
	if make: bytes.resize(r.size.x * r.size.y)
	for y in r.size.y:
		for x in r.size.x:
			var i: int = y * r.size.x + x
			if make: bytes[i] = 0 if w.walkable(Vector2(x, y) * S, 18) else 1
			if bytes[i]: g.set_point_solid(Vector2i(x, y))
	if make and file != "":
		var f := FileAccess.open(file, FileAccess.WRITE)
		f.store_buffer(bytes)
	grids[key] = g
	return g

func _find(from: Vector2, to: Vector2, reach: float) -> PackedVector2Array:
	var w = M.world
	var g := _grid(w)
	var put := []
	for e in w.ents:
		if e.on and e.wide > 0 and e.d.t != "enemy":
			var far: float = 44.0 if e.d.t == "gate" else e.wide + 19
			var k := int(far / S) + 1
			var c := Vector2i((e.position / S).round())
			for dx in range(-k, k + 1):
				for dy in range(-k, k + 1):
					var q := c + Vector2i(dx, dy)
					if g.region.has_point(q) and not g.is_point_solid(q) and (Vector2(q) * S).distance_to(e.position) < far:
						put.append(q)
						g.set_point_solid(q)
	if w.id == "city":
		# the grid is made once, and holes open in the paving as the story goes on
		for b_ in City.d.bad:
			if not City.is_bad(b_): continue
			var k := int(b_[1] / S) + 1
			var c := Vector2i((b_[0] / S).round())
			for dx in range(-k, k + 1):
				for dy in range(-k, k + 1):
					var q := c + Vector2i(dx, dy)
					if g.region.has_point(q) and not g.is_point_solid(q) and (Vector2(q) * S).distance_to(b_[0]) < b_[1] + 11:
						put.append(q)
						g.set_point_solid(q)
	var a := _open(g, from, 90)
	var out := PackedVector2Array()
	# any open cell close enough will do, on this side of the wall
	var goals := []
	var who: Array = w.ents.filter(func(e): return e.can_use() and e.position == to)
	var k := int(maxf(reach, 104) / S) + 1
	var c := Vector2i((to / S).round())
	for dx in range(-k, k + 1):
		for dy in range(-k, k + 1):
			var q := c + Vector2i(dx, dy)
			var d := (Vector2(q) * S).distance_to(to)
			if g.region.has_point(q) and not g.is_point_solid(q) and d < (100.0 if reach > 30 else 30.0) and (who.is_empty() or w.reaches(Vector2(q) * S, who[0])):
				goals.append([d, q])
	goals.sort_custom(func(x, y): return x[0] < y[0])
	for x in goals.slice(0, 12):
		out = g.get_point_path(a, x[1])
		if not out.is_empty(): break
	if out.is_empty() and w.id == "city": out = _squeeze(w, g, a, to)
	for q in put: g.set_point_solid(q, false)
	return out

## Alleys too narrow for the coarse grid: small steps from the goal outwards until the grid can take over.
func _squeeze(w, g: AStarGrid2D, a: Vector2i, to: Vector2) -> PackedVector2Array:
	const T := 8.0
	var from := {Vector2i((to / T).round()): null}
	var q := from.keys()
	var i := 0
	var tried := {}
	while i < q.size() and i < 9000:
		var x: Vector2i = q[i]
		i += 1
		var c := Vector2i((Vector2(x) * T / S).round())
		if not tried.has(c) and g.region.has_point(c) and not g.is_point_solid(c) and (Vector2(c) * S).distance_to(Vector2(x) * T) < 9:
			tried[c] = true
			var out := g.get_point_path(a, c)
			if not out.is_empty():
				var y = x
				while y != null:
					out.append(Vector2(y) * T)
					y = from[y]
				return out
		for o in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not from.has(x + o) and w.walkable(Vector2(x + o) * T, 17.5):
				from[x + o] = x
				q.append(x + o)
	return PackedVector2Array()

func _open(g: AStarGrid2D, p: Vector2, r: float) -> Vector2i:
	var c := Vector2i((p / S).round())
	var best := c
	var bd := INF
	for dx in range(-4, 5):
		for dy in range(-4, 5):
			var q := c + Vector2i(dx, dy)
			var d := (Vector2(q) * S).distance_to(p)
			if g.region.has_point(q) and not g.is_point_solid(q) and d < bd and d < r:
				bd = d
				best = q
	return best

# ------------------------------------------------------------------ fighting

func _fight(x: Battle) -> void:
	if b != x:
		b = x
		fights += 1
		if not M.world.busy or M.dlg.active == false: wilds += 1
		if was == "": bt = t
		was = b.enc_id
		turn = 0
		low = 1.0
	var hp := 0.0
	var mh := 0.0
	for p in b.heroes:
		hp += maxi(0, G.party[p].hp)
		mh += G.party[p].mhp
	low = minf(low, hp / mh)
	if b.frozen and b.menu == "":
		if b.act.get("k", "") == "guess": b.act.stop = b.needle()
		else: b.press()
	if b.act.get("k", "") == "guess" and b.act.stop < 0 and b.beat > b.act.b0 + 1 - .25 + randfn(0, skill) * 2:
		b.act.stop = b.needle()
	for c in b.cues:
		if c.res != "" or c.feint: continue
		if not c.has("aim"):
			c.aim = b.secs(c.b) + randfn(0, skill) + G.settings.offset
			if randf() < skill * .6: c.aim = 1e9
		if c.from < 0 and b.clock >= c.aim:
			c.aim = 1e9
			b.press()
	if b.menu == "" or b.menu == last and t - last_t < .1: return
	last = b.menu
	last_t = t
	match b.menu:
		"cmd" when b.only != "":
			aim = []
			b.choose(b.only)
		"cmd":
			turn += 1
			aim = _pick()
			var k: String = aim[0]
			if k == "item": b.choose("items")
			elif k == k.to_upper(): b.choose(k)
			else: b.choose("pipes")
		"pipes":
			var o := b.pipes().filter(func(q): return aim.is_empty() or q[0] == aim[0])
			b.choose(o[0] if not o.is_empty() else "back")
		"items": b.choose(aim[1] if aim.size() > 1 and aim[1] is String else "back")
		"target": b.choose(aim[1] if aim.size() > 1 and aim[1] is Dictionary else b.alive_foes()[0])
		"levelup": b.choose(["pow", "mhp", "def", "mcyc", "spd"][rng.randi() % 5])
		_: b.choose("ok")

func _afford(id: String) -> bool:
	if b.alive_heroes().size() < 2: return false
	for x in b.pipes():
		if x[0] == id: return G.party[b.actor].cyc >= x[3]
	return false

# somebody who pays attention most of the time
func _pick() -> Array:
	var fs := b.alive_foes()
	var f: Dictionary = fs[0]
	var tr := b.actor == "trace"
	var mine: Array = b.moves(b.actor).map(func(m): return m[0]).filter(func(m): return m != "WATCH")
	var weak := b.alive_heroes().any(func(p): return G.party[p].hp < G.party[p].mhp * .35)
	var u := b.usable()
	if b.alive_heroes().size() < b.heroes.size() and u.has("rollback"): return ["item", "rollback"]
	if weak:
		for i in ["lts", "servicepack", "hotfix"]:
			if u.has(i): return ["item", i]
		if _afford("patch"): return ["patch", f]
	if randf() < .25: return [mine[randi() % mine.size()], f]
	var best := [mine[0], f, -1.0]
	for x in fs:
		for id in mine + Battle.PIPES.filter(_afford):
			var a := b.forecast(id, x)
			var v: float = 0.0 if a.is_empty() else (a[1] + a[2]) / 2.0 * (fs.size() if id in ["fork", "REASON"] else 1)
			if v > best[2]: best = [id, x, v]
	return best
