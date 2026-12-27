extends "res://tests/players.gd"
## The whole game from the alley to the last page, as different people play it:
##   godot --headless --fixed-fps 30 --path . res://tests/marathon.tscn -- SEED TIMING goal:G [hand:H] [quick] [jump] [calm] [secs:N]
## goal  main      only the main story
##       side      and every side case
##       collect   and every collection
##       explore   and every building, everybody in it, every minigame
##       all       all of that: 100 %
## hand  reads     picks moves for what the enemy is doing (most of the time)
##       plain     uses the same few moves for everything
##       tired     reads, but never opens the bag
## Everybody rests when badly hurt: in the office, or for tokens nearby. Minigames are played by touch, with hints.
## Prints FIGHT lines (what, step, level, lowest health, turns, seconds, won), CHAPTER lines, BUG lines, and one END line.

var goal := "main"
var hand := "reads"
var spoken := {}                # everybody spoken to, ever
var been := {}              # every room entered
var played := {}             # minigames finished
var sector_of := {}
var town := []               # everybody and everything one can walk up to
var chapter := -1
var rests := 0
var lost_here := 0
var f_level := 0
var tired := false
var last_hit := 0.0

func _ready() -> void:
	for x in OS.get_cmdline_user_args():
		if x.begins_with("goal:"): goal = x.substr(5)
		if x.begins_with("hand:"): hand = x.substr(5)
	super()
	all = goal != "main"
	M.set_meta("look", true)

func _sector(e: Dictionary) -> String:
	if not sector_of.has(e.id):
		var d = e if e.m == "city" else Content.by_id.get("to_" + Content.chain(e.m)[0])
		sector_of[e.id] = City.sector(d.p) if d and d.p is Vector2 else ""
	return sector_of[e.id]

func _chores() -> Array:
	var out := []
	if goal in ["side", "collect", "all"]:
		out = super()
		if goal != "all":
			out = out.filter(func(e): return _for(e))
			# the ones that were asked for are hidden behind the others in the same sector: look on
			if out.is_empty(): out = _cases()
	if out.is_empty() and goal in ["explore", "all"]:
		if town.is_empty():
			town = Data.entities().filter(func(e): return e.t in ["npc", "obj", "shop"] and not e.get("mute", false))
		for sec in SECTOR_AT:
			if step < Content.index_of(SECTOR_AT[sec]): continue
			for e in town:
				if _sector(e) == sec and not spoken.has(e.id) and not nogo.has(e.id) and G.cond(e.c) and _open_to(e.m) and not Foes.foes.has(e.id): out.append(e)
			if not out.is_empty(): return out
	return out

func _for(e: Dictionary) -> bool:
	return wanted.has(e.id)

var wanted := {}

## Only side cases, or only collections, in the sectors that are open.
func _cases() -> Array:
	var out := []
	for sec in SECTOR_AT:
		if step < Content.index_of(SECTOR_AT[sec]): continue
		for id in Content.case_ids:
			var c: Dictionary = Content.cases[id]
			if c.sec != sec or bool(c.col) != (goal == "collect") or Cases.state(id) == "closed" or id == "parity" and step < Content.index_of("gather"): continue
			if Cases.state(id) == "open":
				if c.col and G.n(id) < Content.total(id):
					out.append_array(by_col[id].filter(func(e): return G.cond(e.c) and not nogo.has(e.id)))
				else:
					out.append_array(Cases.points(id).filter(func(e): return not (Foes.foes.has(e.id) and Foes.foes[e.id].lv > G.party.trace.lv + 1) and used.get(e.id, 0) < 6 and not nogo.has(e.id)))
			else:
				out.append_array(by_look.get(c.who, []).filter(func(e): return G.cond(e.c) and used.get(e.id, 0) < 3 and not nogo.has(e.id)))
		if not out.is_empty(): break
	for e in out: wanted[e.id] = true
	return out

func _wants() -> Array:
	if tired and step > 2:
		var bed = Content.by_id["officebed"]
		if not (step < Content.steps.size() and Content.steps[step].id in ["replaced", "mini"]) and _open_to("office"): return [bed]
		tired = false
	return super()

func _pick() -> Array:
	if hand == "plain":
		var mine: Array = b.moves(b.actor).map(func(m): return m[0]).filter(func(m): return m != "WATCH")
		var f: Dictionary = b.alive_foes()[0]
		var u := b.usable()
		if b.alive_heroes().any(func(p): return G.party[p].hp < G.party[p].mhp * .3):
			for i in ["hotfix", "servicepack", "lts"]:
				if u.has(i): return ["item", i]
		return [mine[rng.randi() % mini(3, mine.size())], f]
	return super()

func _mend() -> void:
	if hand != "tired": super()
	for p in G.who(): G.party[p].hp = maxi(G.party[p].hp, 1)
	tired = G.who().any(func(p): return G.party[p].hp < G.party[p].mhp * .4)

func _process(dt: float) -> void:
	if M.world and not been.has(M.world.id): been[M.world.id] = true
	if tired and M.world and not M.btl and G.who().all(func(p): return G.party[p].hp >= G.party[p].mhp * .9):
		tired = false
		rests += 1
	var z = _puzzle()
	if z:
		_solve(z, dt)
		return
	if M.screens.visible and M.screens.mode == "over":
		_hear()
		_note_fight(false)
		losses += 1
		lost_here += 1
		lost_to[was] = lost_to.get(was, 0) + 1
		bt = t
		turn = 0
		low = 1.0
		# most try again; whoever has lost three times takes the slower timing, or goes home if they can
		var how := "retry"
		if lost_here >= 3: how = "assist"
		elif not M.screens.data.story and rng.randf() < .4: how = "home"
		if lost_here > 8: bug("lost the same fight again and again", was)
		M.screens.visible = false
		M.screens.out(how)
		was = ""
		if how == "home": lost_here = 0
		return
	if was != "" and M.btl == null:
		_note_fight(true)
		lost_here = 0
		if G.settings.assist: G.settings.assist = false
	elif M.btl and was == "": f_level = G.party.trace.lv
	if G.step < Content.steps.size() and Content.steps[G.step].ch != chapter:
		chapter = Content.steps[G.step].ch
		grids.clear()       # what the tester itself remembers is not the game's memory
		labels.clear()
		print("CHAPTER %d | %s | %s | %.2f | lv %d/%d | tokens %d | %d min | %d fights | %d lost | %d rests | items %d | flags %d | memory %d KB" % [chapter, goal, hand, skill, G.party.trace.lv, G.party.temp.lv, G.tokens, t / 60, fights, losses, rests, G.items.values().reduce(func(a, x): return a + x, 0), G.flag_gear.size(), Performance.get_monitor(Performance.MEMORY_STATIC) / 1024])
	super(dt)

func _note_fight(won: bool) -> void:
	print("FIGHT %s | %s | %s | %.2f | %s | %d | %d | %d | %d | %s" % [was, goal, hand, skill, Content.steps[mini(G.step, Content.steps.size() - 1)].id, f_level, int(maxf(low, 0) * 100) if won else 0, turn, t - bt, "won" if won else "lost"])

## Every minigame by touch, following the hint.
func _solve(z: Puzzle, dt: float) -> void:
	t += dt
	puzzle_t += dt
	if z.over > 0:
		if not played.has(z.id): played[z.id] = true
		puzzle_t = 0
		return
	acted -= dt
	if puzzle_t > 240:
		bug("a minigame that does not end", "%s %s" % [z.id, z.s])
		puzzle_t = 0
		z.leave(true)
		return
	if acted > 0 or z.kind == "echo" and (z.s.show > 0 or z.s.i < z.s.round): return
	acted = .15
	if z.kind == "echo":
		_press(z, "_key", z.s.seq[z.s.at])
		return
	if z.glow.is_empty(): z.hint()
	var g: Array = z.glow.duplicate()
	if g.is_empty(): return
	for h in g:
		if z.over <= 0: _press(z, h[0], h[1])

func _press(z: Puzzle, m: String, arg) -> void:
	for h in z.hits:
		if h[1].is_valid() and h[1].get_method() == m and (arg == null or h[1].get_bound_arguments() == [arg]):
			_tap(h[0].get_center())
			return

func _roam(dt: float) -> void:
	super(dt)
	for id in used:
		if used[id] > 0: spoken[id] = true

func finish(how: String) -> void:
	var left := []
	for id in Content.case_ids:
		var c: Dictionary = Content.cases[id]
		var mine: bool = goal == "all" or goal == "side" and not c.col or goal == "collect" and c.col
		if mine and Cases.state(id) != "closed": left.append("%s %d" % [id, Cases.step(id)])
	if how != "FINISHED": bug("did not get to the end", how)
	if not left.is_empty(): bug("side cases or collections left over", str(left))
	var shut := []
	var alone := []
	if goal in ["all", "explore"]:
		for r in Content.rooms:
			if not been.has(r): shut.append(r)
		for e in Data.entities():
			if e.t == "npc" and not spoken.has(e.id): alone.append(e.id)
		for p in Puzzle.all:
			if not played.has(p): left.append(p)
	print("END %s | %s | %.2f | %s | lv %d/%d | %d min | %d fights | %d street | %d lost | %d rests | tokens %d, upgrades %s | rooms %d/%d | people %d | games %d/%d | nogo %s | bugs %d | lost to %s" % [goal, hand, skill, how, G.party.trace.lv, G.party.temp.lv, t / 60, M.fought if "fought" in M else fights, wilds, losses, rests, G.tokens, Data.UPGRADES.keys().map(func(u): return G.n("up_" + u)), been.size(), Content.rooms.size(), spoken.size(), played.size(), Puzzle.all.size(), nogo, bugs.size(), lost_to])
	if goal in ["all", "explore"]: print("NOT ENTERED %s\nNOT MET %d %s\nNOT PLAYED %s" % [shut, alone.size(), alone.slice(0, 60), left])
	super(how)
