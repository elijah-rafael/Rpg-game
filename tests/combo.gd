extends Node
# Does a combo stop when its target is down, and do the fallen leave the turn order?
# godot --headless --fixed-fps 60 --path . res://tests/combo.tscn
var M
var bad := 0

func check(ok: bool, s: String) -> void:
	print("  ok  " if ok else "BAD  ", s)
	if not ok: bad += 1

func _fight(enc: String) -> Battle:
	G.reset()
	G.has_temp = true
	for f in ["m_patch", "m_fork", "m_tee", "m_race", "m_sudo", "m_kill", "m_watch", "m_reason", "tut_solo", "tut_duo"] + Battle.STATES.keys().map(func(x): return "st_" + x):
		G.flags[f] = true
	for p in G.party: M.level_to(p, 10)
	G.heal_all()
	var b := Battle.new()
	add_child(b)
	b.start(enc, "first", 0)
	while b.menu != "cmd":
		await get_tree().process_frame
	b.menu = ""
	for f in b.foes:
		f.stun = 0
		b._set_state(f, "")
	return b

## Taps nothing; hits land anyway, only weaker. Returns the hits that were counted.
func _ours(id: String, one_left: bool) -> void:
	var b := await _fight("usr3")
	for f in b.foes: f.hp = 1 if f == b.foes[0] or not one_left else 9999
	var victim: Dictionary = b.foes[0]
	var t0 := b.beat
	b.actor = "trace"
	if Battle.SEQ.has(id): await b._do_pipe([id, id, "", 0], victim)
	else: await b._do_move(id, victim)
	var n: int = b.combo.bs.size()
	var hits: int = b.combo.res.size()
	check(not victim.alive, "%s takes them down" % id)
	check(not b.order.any(func(o): return o is Dictionary and o.id == victim.id), "   and out of the turn order")
	check(b.cues.is_empty(), "   nothing left to tap")
	if one_left and Battle.SEQ.has(id): check(hits == n, "   the rest goes to the other one: %d of %d hits" % [hits, n])
	else: check(hits < n or n == 1, "   %d of %d hits, %.1f beats" % [hits, n, b.beat - t0])
	b.free()

func _theirs(both: bool) -> void:
	var b := await _fight("usr3")
	G.party.trace.hp = 1
	if not both: G.party.temp.hp = G.party.temp.mhp
	else: G.party.temp.hp = 0
	b._tidy_order()
	await b._foe_turn(b.foes[0], ["test", "shot", .7, [[2, 0], [3, 0], [4, 0], [5, 0]]])
	var down := "trace" if G.party.trace.hp <= 0 else "temp"
	if both or down == "trace" and G.party.trace.hp <= 0:
		check(not b.order.has("trace") and b.combo.res.size() == 1, "their combo stops when TRACE is down, after %d of %d" % [b.combo.res.size(), b.combo.bs.size()])
	else:
		check(b.combo.res.size() == 4, "their combo went for TEMP, who is still up")
	b.free()

func _ready() -> void:
	G.testing = true
	M = load("res://main.tscn").instantiate()
	add_child(M)
	await get_tree().process_frame
	M.set_process(false)
	for id in ["PING", "PROMPT", "pipe", "race", "sudo", "tee"]:
		await _ours(id, false) if id in ["PING", "PROMPT"] else await _ours(id, true)
	# the last enemy standing
	for id in ["pipe", "fork", "sudo"]:
		await _last(id)
	await _theirs(true)
	await _theirs(false)
	print("COMBO TEST ", "ok" if bad == 0 else "%d problems" % bad)
	get_tree().quit(bad)

func _last(id: String) -> void:
	var b := await _fight("usr3")
	for f in b.foes: f.hp = 1
	b.actor = "trace"
	var victim: Dictionary = b.foes[0]
	await b._do_pipe([id, id, "", 0], victim)
	check(b.alive_foes().is_empty() and b.combo.res.size() < b.combo.bs.size(), "%s ends with the last enemy, after %d of %d" % [id, b.combo.res.size(), b.combo.bs.size()])
	b.free()
