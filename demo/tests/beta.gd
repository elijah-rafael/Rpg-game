extends Node
# One beta tester. Plays the whole game through the screen: every step, tap and choice is a touch event.
# The seed picks a personality: how good their timing is, how curious, how careless, how often they quit.
#   godot --headless --fixed-fps 60 --path . res://tests/beta.tscn -- SEED [720x1600]
# Uses user://save.json, so give each run its own XDG_DATA_HOME. tests/beta.sh runs many of them.
# Lines that start with BUG are findings; the last line is FINISHED or STUCK.

const S := 24.0
const LIMIT := 14000.0
const JOBS := [["city", "orphan"], ["init", "kids"], ["noodles", "dijk"], ["noodles", "ph1"], ["vi", "vi"], ["city", "regex"], ["city", "duck"], ["city", "regex"], ["city", "tcp"], ["mail", "postmaster"], ["city", "tcp"], ["spool", "lp"], ["city", "parity"], ["man", "man"], ["city", "phisher"], ["city", "readme"], ["bar", "nice"], ["bar", "dump"], ["apt", "apt"], ["casino", "random"], ["swap", "desk"], ["city", "null"], ["city", "cat"], ["city", "udp"], ["ops", "screen"], ["archive", "slip"], ["pidhotel", "concierge"], ["pidhotel", "room2207"], ["fork", "manager"], ["fork", "forkbomb"], ["pipes", "pipe_seller"], ["man", "head"], ["pipes", "yes"], ["tokenizer", "cobol"], ["ledger", "ledger"], ["tokenizer", "cobol"], ["mail", "mailer"], ["mail", "spam"], ["ssl", "heartbeat"], ["https", "bleeder"], ["ssl", "heartbeat"], ["https", "cert"], ["http", "board"], ["https", "cert"], ["dotcache", "box"], ["eject", "floppy"], ["router", "traceroute"], ["city", "bus_/tmp"]]

var M
var rng := RandomNumberGenerator.new()
var me := {}
var t := 0.0
var bugs := {}
var fights := 0
var losses := 0
var quits := 0
var menus := 0
var talks := 0
var rooms := {}

# fingers
var fingers := {}              # index -> {"until": time, "p": position}
var walk_at := Vector2.INF     # where the walking thumb went down
var next_tap := 0.0

# where to go
var target = null              # an Ent, a Vector2 or null
var detour := false
var path: Array = []
var path_for := Vector2.INF
var arrive_t := 0.0
var stuck_t := 0.0
var last_p := Vector2.ZERO
var left := 0                  # detours still to take
var target_t := 0.0
var afk := 0.0
static var ground := {}        # map -> {cell: walkable}

# watching for trouble
var seen_world = null
var seen_id := ""
var seen_pos := Vector2.ZERO
var travelled := ""            # a reason to be somewhere else: a door, the bus, a reload
var quiet_t := 0.0
var act_was := ""
var stage_t := 0.0
var stage := -1
var field_t := 0.0
var kills: Array = []
var was_btl := false
var post := 0.0
var aims := {}
var cmd_t := 0.0
var sig := ""
var menu_left := 0
var plan_loss := false
var ping_t := 0.0
var saw := {}
var rest := false
var solve_us := 0
var errands: Array = []        # [map, id] people and places to look up between chapters
var tries := 0
var errand_from := 1           # the chapter in which they start on them

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var sd := int(a[0]) if a.size() else 1
	seed(sd)
	rng.seed = sd * 7919
	me = {
		"skill": [.03, .05, .07, .10, .15, .22][rng.randi() % 6],
		"mash": rng.randf() < .15,
		"curious": [0.0, .15, .35, .6][rng.randi() % 4],
		"detours": [0, 10, 30, 80][rng.randi() % 4],
		"fiddly": [0.0, .004, .015, .03][rng.randi() % 4],
		"smart": [.3, .7, .95][rng.randi() % 3],
		"heals": rng.randf() < .8,
		"slow": [.05, .15, .5][rng.randi() % 3],
		"reads": rng.randf() < .2,
		"edit": rng.randf() < .5,
		"quits": [0, 1, 3, 7][rng.randi() % 4],
		"afk": rng.randf() < .3,
	}
	left = me.detours
	rest = sd % 8 != 0
	if sd % 2:
		# half of them do the side jobs: in a sensible order, or everybody in town in no order at all
		if sd % 4 == 1:
			errands = JOBS.duplicate()
		else:
			for e in Data.entities():
				if e.t in ["npc", "obj", "bus"] and not e.get("mute", false) and not e.m in ["yard", "gc", "kernel", "stacks", "office"]:
					errands.append([e.m, e.id])
			for i in range(errands.size() - 1, 0, -1):
				var j := rng.randi() % (i + 1)
				var x = errands[i]
				errands[i] = errands[j]
				errands[j] = x
			errands = errands.slice(0, 40)
		errand_from = rng.randi_range(1, 13)
	Ui.draw_every = 5 if rest else 1
	for i in me.quits:
		kills.append(rng.randf_range(5, 1500))
	kills.sort()
	G.testing = true
	if a.size() > 1:
		# headless ignores --resolution
		var wh := a[1].split("x")
		get_window().size = Vector2i(int(wh[0]), int(wh[1]))
		await get_tree().process_frame
	for f in ["user://save.json", "user://settings.json"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	print("TESTER %d %s view %s" % [sd, me, get_viewport().get_visible_rect().size])
	_boot()

func _boot() -> void:
	M = load("res://main.tscn").instantiate()
	add_child(M)
	M.title()
	travelled = "start"
	field_t = 0
	seen_world = null

func bug(kind: String, what: String) -> void:
	var key := kind + what.left(40)
	if bugs.has(key):
		bugs[key] += 1
		return
	bugs[key] = 1
	print("BUG %s: %s   [%.0fs stage %d %s %s]" % [kind, what, t, G.stage, G.map, G.pos.round()])

# ------------------------------------------------------------------ fingers

func _send(p: Vector2, on: bool, i: int) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.pressed = on
	e.position = get_viewport().get_screen_transform() * p
	Input.parse_input_event(e)

func _drag(p: Vector2, i: int) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = get_viewport().get_screen_transform() * p
	Input.parse_input_event(e)

func tap(p: Vector2, hold := .05) -> bool:
	var i := 1
	while fingers.has(i):
		i += 1
	if i > 4:
		return false
	_send(p, true, i)
	fingers[i] = {"until": t + hold, "p": p}
	return true

func _lift() -> void:
	for i in fingers.keys():
		if t >= fingers[i].until:
			_send(fingers[i].p, false, i)
			fingers.erase(i)

func stop_walking() -> void:
	if walk_at != Vector2.INF:
		_send(walk_at, false, 0)
		walk_at = Vector2.INF

func _steer(dir: Vector2) -> void:
	var v := get_viewport().get_visible_rect().size
	if walk_at == Vector2.INF:
		for k in 20:
			var p := Vector2(rng.randf_range(100, v.x - 100), rng.randf_range(v.y * .45, v.y - 110))
			if not M.hud.hits.any(func(h): return h[0].grow(4).has_point(p)):
				walk_at = p
				_send(p, true, 0)
				return
		return
	if M.hud.stick_id != 0:
		stop_walking()
		return
	_drag(M.hud.origin + dir * 80, 0)

func _any(hits: Array) -> Vector2:
	if hits.is_empty():
		var v := get_viewport().get_visible_rect().size
		return Vector2(rng.randf() * v.x, rng.randf() * v.y)
	var r: Rect2 = hits[rng.randi() % hits.size()][0]
	return r.position + r.size * Vector2(rng.randf_range(.15, .85), rng.randf_range(.15, .85))

# ------------------------------------------------------------------ one frame

func _process(dt: float) -> void:
	if M == null:
		return
	t += dt
	_lift()
	if rest and M.world and M.world.id == "city":
		# most testers skip the scenery nobody can touch, which is most of the work of a frame
		for c in M.world.get_children():
			if (c is Traffic or c is Crowd or c is Decor or c is RoofSign) and c.visible:
				c.process_mode = Node.PROCESS_MODE_DISABLED
				c.visible = false
	_watch(dt)
	if OS.has_environment("TRACE") and int(t / 25) != int((t - dt) / 25):
		print("%d s%d %s %s busy %s mov %s dlg %s/%s btl %s scr %s/%s menu %s tgt %s path %d hp %d solve %d wall %d" % [t, G.stage, G.map, G.pos.round(), M.world.busy if M.world else "-", M.moving, M.dlg.active, M.dlg.mode, [M.btl.enc_id, M.btl.menu, M.btl.rounds, M.btl.frozen, M.btl.lesson, M.btl.cues.size()] if M.btl else "-", M.screens.visible, M.screens.mode, M.menu != null, target.d.id if target is Object and is_instance_valid(target) else target, path.size(), G.party.trace.hp, solve_us / 1000, Time.get_ticks_msec()])
	if t > LIMIT or stage_t > 4200:
		_end("STUCK")
		return
	if not kills.is_empty() and t > kills[0]:
		kills.pop_front()
		_kill()
		return
	if M.world == null or M.screens.visible:
		stop_walking()
		_screens()
		return
	if M.btl:
		stop_walking()
		_battle(M.btl)
		return
	if M.menu:
		stop_walking()
		_menu()
		return
	if M.dlg.active:
		stop_walking()
		target = null
		_talk()
		return
	if M.moving or M.world.busy:
		walk_at = Vector2.INF if M.hud.stick_id < 0 and walk_at != Vector2.INF and _forget() else walk_at
		return
	if G.flags.has("compacted"):
		post += dt
		if left > 0 and post < 60:
			left = maxi(left, 12)
		if (errands.is_empty() or post > 1500) and post > (150 if me.curious > 0 else 20):
			_end("FINISHED")
			return
	if afk > 0:
		afk -= dt
		return
	if me.afk and rng.randf() < .0004:
		afk = rng.randf_range(5, 40)
		stop_walking()
		return
	if rng.randf() < me.fiddly * .1 and not M.hud.hits.is_empty():
		stop_walking()
		tap(M.hud.hits[0][0].get_center())
		menu_left = rng.randi_range(1, 14)
		menus += 1
		next_tap = t + .5
		afk = .4
		return
	_roam(dt)

func _forget() -> bool:
	_send(walk_at, false, 0)
	return true

func _end(how: String) -> void:
	var g: Vector2 = M.world.goal_pos(true) if M.world else Vector2.INF
	print("  shut: ", Cases.list("closed"), "  open: ", Cases.list("open"))
	print("  cases: %d closed, %d open, %d unheard, following %s" % [Cases.list("closed").size(), Cases.list("open").size(), Cases.unheard(), Cases.following()])
	print("%s in %.0fs  stage %d  level %d  fights %d  losses %d  quits %d  menus %d  talks %d  rooms %d  bits %d  gear %d  map %s pos %s goal %s target %s busy %s moving %s dlg %s '%s' flags %s" % [how, t, G.stage, G.party.trace.lv, fights, losses, quits, menus, talks, rooms.size(), G.bits, G.flag_gear.size(), G.map, G.pos.round(), g, target, M.world.busy if M.world else "-", M.moving, M.dlg.mode, M.dlg.line.left(40), G.flags.keys() if how == "STUCK" else G.flags.size()])
	get_tree().quit()

# ------------------------------------------------------------------ what must never happen

func _watch(dt: float) -> void:
	stage_t += dt
	if G.stage != stage:
		stage = G.stage
		stage_t = 0
	for p in G.party:
		var d: Dictionary = G.party[p]
		if d.hp < 0 or d.hp > d.mhp or d.cyc < 0 or d.cyc > d.mcyc:
			bug("STATS", "%s %s" % [p, d])
	for c in Cases.SIDE:
		var st := Cases.state(c[0])
		if st != "" and not G.case_order.has(c[0]) or st == "" and G.case_order.has(c[0]):
			bug("CASES", "%s is '%s' but the list says otherwise" % [c[0], st])
	if Cases.state(Cases.following()) != "open" and G.stage < 13:
		bug("CASES", "following %s, which is closed" % G.follow)
	if G.tokens < 0 or G.equipped.size() > G.slots() and G.equipped.size() > 3:
		bug("STATS", "tokens %d, flags %s" % [G.tokens, G.equipped])
	for k in G.items:
		if G.items[k] <= 0:
			bug("STATS", "%s x%d" % [k, G.items[k]])
	_layout()
	var w = M.world
	if w == null:
		quiet_t = 0
		return
	# moving without walking
	var p: Vector2 = w.player.position
	if w != seen_world or w.id != seen_id:
		if seen_world != null and seen_id != "" and travelled == "":
			var from := seen_id
			if w.id == "city":
				var d := minf(p.distance_to(Data.street_door(from)), p.distance_to(Data.GC_BACK) if from == "gc" else INF)
				if d > 90 and not G.flags.has("compacted"):
					bug("JUMP", "left %s and came out %dpx from its door" % [from, d])
			elif w.id == "office" and not was_btl and G.stage < 13 and seen_id == "city" and seen_pos.distance_to(Data.street_door("office")) > 190:
				bug("JUMP", "pulled into the office from %s" % seen_pos.round())
			elif seen_id == "city" and w.id != "office" and seen_pos.distance_to(Data.street_door(w.id)) > 190 and seen_pos.distance_to(Data.GC_BACK) > 190:
				bug("JUMP", "entered %s from far away, %s" % [w.id, seen_pos.round()])
		rooms[w.id] = true
		path = []
		target = null
		walk_at = Vector2.INF if not M.moving else walk_at
	elif p.distance_to(seen_pos) > maxf(12, World.SPEED * dt * 3) and travelled == "":
		if not (G.flags.has("compacted")):
			bug("JUMP", "%s to %s" % [seen_pos.round(), p.round()])
	seen_world = w
	seen_id = w.id
	seen_pos = p
	var free: bool = not M.moving and not w.busy and M.btl == null and not M.screens.visible
	if free:
		travelled = ""
		field_t += dt
		if not w.walkable(p, 13):
			bug("WALL", "standing in a wall")
		if w.id == "city" and G.stage == 0 and not World.ALLEY.grow(30).has_point(p):
			bug("ALLEY", "outside before the tutorial is done")
		if field_t > 1.5:
			if not M.hud.visible or not w.visible or M.fader.color.a > .02 or M.card_a > .02:
				bug("SCREEN", "hud %s world %s fader %.2f card %.2f" % [M.hud.visible, w.visible, M.fader.color.a, M.card_a])
			if Snd.cur != M.place_music():
				bug("MUSIC", "%s plays in %s, expected %s" % [Snd.cur, w.id, M.place_music()])
			if w.process_mode == Node.PROCESS_MODE_DISABLED:
				bug("SCREEN", "world is paused")
			if G.stage >= 4 and not G.has_temp:
				bug("STORY", "no TEMP at stage %d" % G.stage)
			if G.stage < 13 and w.goal_pos(true) == Vector2.INF and not (G.stage == 4 and w.id == "stacks"):
				bug("STORY", "no goal")
	else:
		field_t = 0
	# nothing on screen can be acted on
	if not free and M.btl == null and M.menu == null and not M.screens.visible and not (M.dlg.active and M.dlg.mode != ""):
		quiet_t += dt
		if quiet_t > 14:
			bug("FROZEN", "nothing to do: busy %s moving %s dlg %s" % [w.busy, M.moving, M.dlg.active])
	elif M.btl and str(M.btl.act.get("k", "")) != act_was:
		act_was = str(M.btl.act.get("k", ""))      # something new is happening
		quiet_t = 0
	elif M.btl and M.btl.menu == "" and M.btl.cues.is_empty() and not M.btl.frozen:
		quiet_t += dt
		if quiet_t > 25:
			bug("FROZEN", "fight %s stands still, act %s" % [M.btl.enc_id, M.btl.act])
	else:
		quiet_t = 0

## Buttons that leave the screen, or that sit on top of each other.
func _layout() -> void:
	var v := get_viewport().get_visible_rect().grow(1)
	for u in [M.menu, M.screens, M.btl, M.dlg]:
		if u == null or not is_instance_valid(u) or not u.visible:
			continue
		var s := "%s %s %d" % [u.get_script().get_global_name(), u.get("menu") if u is Battle else (u.get("tab") if u is CaseFile else u.get("mode")), u.hits.size()]
		if saw.has(s):
			continue
		if u.appear < 1:
			continue
		saw[s] = true
		for i in u.hits.size():
			var r: Rect2 = u.hits[i][0]
			if not v.encloses(r):
				bug("LAYOUT", "%s: button %d leaves the screen %s" % [s, i, r])
			for j in i:
				if r.grow(-3).intersects(u.hits[j][0]):
					bug("LAYOUT", "%s: buttons %d and %d overlap" % [s, j, i])

# ------------------------------------------------------------------ closing the app

func _kill() -> void:
	quits += 1
	stop_walking()
	for i in fingers:
		_send(fingers[i].p, false, i)
	fingers.clear()
	var polite := rng.randf() < .7
	var can: bool = M.world != null and M.btl == null and not M.world.busy and not M.moving
	if polite:
		M.notification(NOTIFICATION_APPLICATION_PAUSED)
	var was := JSON.stringify([G.stage, G.flags, G.items, G.clues, G.flag_gear, G.equipped, G.tokens, G.party, G.has_temp, G.map, G.pos.round(), G.bits])
	M.queue_free()
	remove_child(M)
	if polite and can:
		if not G.load_game():
			bug("SAVE", "cannot load what was just saved")
		var now := JSON.stringify([G.stage, G.flags, G.items, G.clues, G.flag_gear, G.equipped, G.tokens, G.party, G.has_temp, G.map, G.pos.round(), G.bits])
		if JSON.parse_string(now) != JSON.parse_string(was):
			bug("SAVE", "comes back different: %s / %s" % [was, now])
	G.reset()
	was_btl = false
	target = null
	path = []
	_boot()

# ------------------------------------------------------------------ screens and talk

func _screens() -> void:
	if t < next_tap or not M.screens.visible or M.screens.hits.is_empty():
		return
	next_tap = t + rng.randf_range(.3, .9)
	var s = M.screens
	match s.mode:
		"title":
			travelled = "load"
			tap(s.hits[0][0].get_center())
		"confirm":
			tap(s.hits[1][0].get_center())
		"over":
			losses += 1
			next_tap = t + 2
			tap(_any(s.hits))
		"bus":
			travelled = "bus"
			tap(_any(s.hits))
		_:
			tap(_any(s.hits) if rng.randf() < .6 else s.hits[0][0].get_center())

func _talk() -> void:
	var d = M.dlg
	if t < next_tap or d.mode == "":
		return
	if d.mode == "say":
		if me.reads and d.shown < d.line.length():
			return
		next_tap = t + rng.randf_range(.02, me.slow)
		tap(_any([]), .02)
	elif not d.hits.is_empty():
		next_tap = t + rng.randf_range(.1, .3 + me.slow)
		if d.choices.size() > 1 and String(d.choices[0][0]).begins_with("kill -9"):
			tap(d.hits[1 if me.edit else 0][0].get_center())
			return
		# now and then a thumb lands beside the buttons
		tap(_any(d.hits) if rng.randf() < .93 else _any([]))

func _menu() -> void:
	if t < next_tap or M.menu.hits.is_empty():
		return
	next_tap = t + rng.randf_range(.08, .5)
	menu_left -= 1
	if menu_left <= 0:
		if rng.randf() < .5:
			M.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
		else:
			tap(M.menu.hits[M.menu.TABS.size()][0].get_center())
		return
	if M.menu.tab == "set" and rng.randf() < .5:
		tap(M.menu.hits[rng.randi() % (M.menu.TABS.size() + 1)][0].get_center())
	else:
		tap(_any(M.menu.hits))

# ------------------------------------------------------------------ fights

func _battle(b) -> void:
	if not was_btl:
		was_btl = true
		fights += 1
		aims = {}
	if b.menu != "":
		aims = {}
		var s: String = b.menu + b.actor + b.only
		if s != sig:
			sig = s
			cmd_t = t + rng.randf_range(.5, .7 + me.slow * 2)
		if t < cmd_t or b.hits.is_empty() and not b.menu in ["target", "result", "spin"]:
			if me.mash and rng.randf() < .02:
				tap(_any([]))
			return
		cmd_t = t + rng.randf_range(.3, .9)
		if b.menu == "practice":
			menu_left -= 1
			if menu_left < -6:
				tap(b.hits[0][0].get_center())
				return
		if b.menu == "target":
			var f: Array = b.alive_foes()
			if not f.is_empty():
				tap(b.at(f[rng.randi() % f.size()]) if rng.randf() < .95 else _any([]))
			return
		if b.menu == "cmd" and b.only == "" and me.heals and rng.randf() < me.smart:
			var low: bool = b.alive_heroes().any(func(p): return G.party[p].hp < G.party[p].mhp * .35)
			var down: bool = b.alive_heroes().size() < b.heroes.size()
			if low and (G.count("hotfix") + G.count("servicepack")) > 0 or down and G.count("rollback") > 0:
				b.choose("items")
				return
		tap(_any(b.hits))
		return
	sig = ""
	if b.frozen:
		if not aims.has("frozen"):
			aims.frozen = t + rng.randf_range(.2, 1.2)
		if t > aims.frozen:
			aims.erase("frozen")
			var long := .06
			for c in b.cues:
				if c.len > 0 and c.res == "":
					long = b.secs(c.len) * 2.5 + .3
			tap(_any([]), long)
		return
	if me.mash and rng.randf() < .06:
		tap(_any([]))
		return
	if b.act.get("k", "") == "guess" and b.act.stop < 0 and b.beat > b.act.b0 + .7 and b.needle() > .75 and rng.randf() < .2:
		tap(_any([]))
	for c in b.cues:
		if c.res != "" or c.feint and rng.randf() < .9:
			continue
		if not c.has("aim"):
			c.aim = b.secs(c.b) + rng.randfn(0, me.skill) + G.settings.offset
			if rng.randf() < me.skill * .6 or c.feint and rng.randf() < .8:
				c.aim = 1e9
		if c.from < 0 and b.clock >= c.aim:
			for o in b.cues:
				if absf(o.b - c.b) < .05:
					o.aim = 1e9
			tap(_any([]), b.secs(c.len) + rng.randf_range(-.1, .2) if c.len > 0 else .06)
			break

# ------------------------------------------------------------------ walking about

func _roam(dt: float) -> void:
	var w = M.world
	var pl: Vector2 = w.player.position
	if was_btl:
		was_btl = false
		target = null
	target_t += dt
	if target == null or target is Object and (not is_instance_valid(target) or not target.visible):
		_choose()
		if target == null:
			return
	if target_t > 150:
		if detour:
			target = null
			return
		if not saw.has("slow%d" % G.stage):
			saw["slow%d" % G.stage] = true
			print("  slow: 150s on the way to the goal, stage %d from %s" % [G.stage, pl.round()])
		target_t = 0
		target = null
		return
	var g: Vector2 = target.position if target is Object else target
	var want = target if target is Object else null
	# hidden things need a ping; so does anybody who is being chased
	ping_t -= dt
	if ping_t <= 0:
		var why: bool = want and want.hidden_now() and pl.distance_to(g) < 240
		if rng.randf() < .001 + me.curious * .003:
			why = true
		for e in w.ents:
			if e.visible and e.d.t == "enemy" and e.position.distance_to(pl) < 130 and rng.randf() < .01:
				why = true
		if why:
			ping_t = 1.6
			stop_walking()
			for k in 12:
				var p := _any([])
				if not M.hud.hits.any(func(h): return h[0].has_point(p)):
					tap(p, .05)
					break
			afk = .2
			return
	if want and w.near == want and pl.distance_to(g) < 100:
		stop_walking()
		if t < next_tap:
			return
		next_tap = t + rng.randf_range(.5, .9)
		arrive_t += 1
		if arrive_t > 12:
			bug("BUBBLE", "tapping %s does nothing" % want.d.id)
			arrive_t = 0
			target = null
			return
		if M.hud.bub_a > .6:
			talks += 1
			tap(M.hud.bubble.get_center())
			if detour or want.d.t == "door":
				target_t = 200 if detour else 0
		return
	if want == null and pl.distance_to(g) < 20:
		target = null
		return
	if path.is_empty() or path_for.distance_to(g) > 30:
		path_for = g
		path = _solve(w, pl, g, 12.0 if want == null else (66.0 if arrive_t == 0 else 40.0))
		if path.is_empty():
			path = _solve(w, pl, g, 96.0)
			if want == null and path.size() == 1:
				target = null      # as close to that spot as anyone can stand
				path = []
				return
		if path.is_empty():
			_blocked(w, pl, g)
			return
	if w.m.get("sweep", false) and me.smart > .5:
		var cell := Maps.at(w.m, Vector2i((pl / Maps.CELL).floor()))
		if cell == "*" and w.sweep_wait < 1.8 and w.sweep_y < pl.y + 20:
			stop_walking()
			return
	while not path.is_empty() and pl.distance_to(path[0]) < 9:
		path.pop_front()
	if path.is_empty():
		stop_walking()
		arrive_t += dt
		if want and arrive_t > 2.5:
			if w.near and w.near != want:
				bug("BUBBLE", "%s hides behind %s" % [want.d.id, w.near.d.id])
				tap(M.hud.bubble.get_center())
			elif not want.hidden_now():
				bug("BUBBLE", "no bubble at %s, %dpx away" % [want.d.id, pl.distance_to(g)])
			arrive_t = 0
			target = null
		return
	_steer((path[0] - pl).normalized())
	stuck_t = stuck_t + dt if pl.distance_to(last_p) < 40 * dt else 0.0
	last_p = pl
	if stuck_t > 1.5:
		stuck_t = 0
		path = []
		if arrive_t < 20:
			arrive_t += .01
		target_t += 10

func _choose() -> void:
	var w = M.world
	path = []
	arrive_t = 0
	target_t = 0
	detour = false
	if G.stage >= errand_from and not errands.is_empty() and _errand(w):
		return
	if G.stage > 0 and left > 0 and (rng.randf() < me.curious or G.stage >= 13):
		left -= 1
		detour = true
		if rng.randf() < .25 and w.id == "city":
			var p := Vector2(rng.randf_range(230, 5380), rng.randf_range(120, 4280))
			if rng.randf() < .7:
				p = w.player.position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(100, 900)
			if _ok(w, Vector2i((p / S).round())):
				target = (p / S).round() * S
				return
		var o: Array = w.ents.filter(func(e): return e.visible and (e.can_use() or e.d.t == "bit") and e.d.s != "yard_switch")
		if w.id != "city" and rng.randf() < .3:
			target = Maps.marker(w.id, "X")
			return
		if not o.is_empty():
			# mostly what is close, sometimes the far side of town
			if rng.randf() < .75:
				o.sort_custom(func(a, b): return a.position.distance_squared_to(w.player.position) < b.position.distance_squared_to(w.player.position))
				o = o.slice(0, 7)
			target = o[rng.randi() % o.size()]
			if target.d.t == "bit":
				target = (target.position / S).round() * S
			return
	var g: Vector2 = w.goal_pos(true)
	if G.stage >= 13 and w.id != "city":
		g = Maps.marker(w.id, "X")
	if G.stage == 4 and w.id == "stacks":
		for x in [["frag1", "a"], ["frag2", "b"], ["frag3", "c"]]:
			if not G.flags.has(x[0]):
				g = Maps.marker("stacks", x[1])
				break
	if g == Vector2.INF:
		afk = 1.0
		return
	target = g
	for e in w.ents:
		if e.visible and e.d.t in ["npc", "obj", "door"] and not e.d.get("mute", false) and e.position.distance_to(g) < 40:
			if not (target is Object) or e.position.distance_to(g) < target.position.distance_to(g):
				target = e

## The next step towards the person or thing at the top of the list.
func _errand(w) -> bool:
	while not errands.is_empty():
		var j: Array = errands[0]
		tries += 1
		if tries > 14:
			tries = 0
			errands.pop_front()
			continue
		if j[0] == w.id:
			var e = w.find(j[1])
			tries = 0
			errands.pop_front()
			if e == null or not e.visible:
				continue
			target = e
		elif w.id != "city":
			target = Maps.marker(w.id, "X")
		else:
			target = w.find("door_" + j[0])
			if target == null or not target.visible:
				tries = 0
				errands.pop_front()
				continue
		detour = true
		return true
	return false

var blocked_n := 0

func _blocked(w, pl: Vector2, g: Vector2) -> void:
	# a gate is in the way: walk to a switch that can be reached, and flip it
	var sw: Array = w.ents.filter(func(e): return e.visible and e.d.s == "yard_switch" and not _solve(w, pl, e.position, 66).is_empty())
	if not sw.is_empty():
		target = sw[rng.randi() % sw.size()]
		detour = true
		return
	blocked_n += 1
	if not detour:
		if blocked_n > 3:
			bug("PATH", "no way from %s to %s" % [pl.round(), g.round()])
	target = null
	afk = 1.0      # looks round for a moment before trying something else

func _ok(w, c: Vector2i) -> bool:
	if not ground.has(w.id):
		ground[w.id] = {}
	var d: Dictionary = ground[w.id]
	if not d.has(c):
		d[c] = w.walkable(Vector2(c) * S, 18)
	return d[c]

func _solve(w, from: Vector2, to: Vector2, reach: float) -> Array:
	var u := Time.get_ticks_usec()
	var r := _solve2(w, from, to, reach)
	u = Time.get_ticks_usec() - u
	solve_us += u
	if u > 300000 and OS.has_environment("TRACE"):
		print("SOLVE %d ms %s from %s to %s reach %d found %d  target %s" % [u / 1000, w.id, from, to, reach, r.size(), target.d.id if target is Object else target])
	return r

func _solve2(w, from: Vector2, to: Vector2, reach: float) -> Array:
	var shut := {}
	for e in w.ents:
		if e.body and e.visible and e.position.distance_to(to) > 5:
			var rr: float = 43.0 if e.d.t == "gate" else e.r + 18
			for x in range(int((e.position.x - rr) / S) - 1, int((e.position.x + rr) / S) + 2):
				for y in range(int((e.position.y - rr) / S) - 1, int((e.position.y + rr) / S) + 2):
					var q: Vector2 = Vector2(x, y) * S - e.position
					if (maxf(absf(q.x), absf(q.y)) if e.d.t == "gate" else q.length()) < rr:
						shut[Vector2i(x, y)] = true
	if w.gate and G.stage == 0:
		for x in range(21, 24):
			for y in range(72, 81):
				shut[Vector2i(x, y)] = true
	var a := Vector2i((from / S).round())
	var b := Vector2i((to / S).round())
	var open := [[0.0, a]]
	var g := {a: 0.0}
	var came := {}
	var n := 0
	while not open.is_empty() and n < 60000:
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
			if g.has(q) and g[q] <= g[cur] + 1 or shut.has(q) or not _ok(w, q):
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
