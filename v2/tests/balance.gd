extends Node
# Plays every encounter several times at the level it was made for, with different habits, and compares them.
# godot --headless --fixed-fps 60 --path . res://tests/balance.tscn -- [FIGHTS_EACH] [SKILL] [PART/PARTS] [only this encounter]
# Prints the turns the party needed, the share of its health it lost, and fights lost.

const HABITS := ["button", "reads", "plain"]
## when each move is learned, by level
const LEARN := {"m_patch": 6, "m_fork": 9, "m_watch": 11, "m_tee": 13, "m_reason": 16, "m_race": 19, "m_sudo": 26, "m_kill": 28}

var M
var b: Battle
var habit := ""
var skill := .07
var turns := 0
var used := {}
var done := ""
var last := ""
var last_t := 0.0
var t := 0.0
var aim := []

func _ready() -> void:
	G.testing = true
	G.settings.merge({"cues": true, "offset": .03, "assist": false}, true)
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if a.size() else 3
	if a.size() > 1: skill = float(a[1])
	var part := [0, 1]
	if a.size() > 2: part = [int(a[2].get_slice("/", 0)), int(a[2].get_slice("/", 1))]
	M = load("res://main.tscn").instantiate()
	add_child(M)
	await get_tree().process_frame
	M.set_process(false)
	for l in M.layers.values():
		l.visible = false
	var k := -1
	for enc in Data.ENC:
		k += 1
		if k % part[1] != part[0] or a.size() > 3 and not enc in a[3].split(","):
			continue
		var s := "%-14s" % enc
		for h in HABITS:
			habit = h
			var tot := 0
			var lost := 0
			var hurt := 0.0
			for i in n:
				seed(i * 101 + 7)
				await _fight(enc, i)
				tot += turns
				lost += 1 if done == "lose" else 0
				var hp := 0.0
				var mh := 0.0
				for p in G.who():
					hp += G.party[p].hp if done != "lose" else 0
					mh += G.party[p].mhp
				hurt += 1 - hp / mh
			s += "%s %5.1f %3d%% %s" % [h, tot / float(n), 100 * hurt / n, ("lost %d/%d" % [lost, n]).rpad(9) if lost else "         "]
			if h == "button": s += JSON.stringify(used).replace("\"", "").rpad(60)
			used = {}
		print(s)
	get_tree().quit()

func _fight(enc: String, i: int) -> void:
	G.reset()
	var pool: Array = Data.ENC[enc]
	var pick := i % pool.size()
	var lv := Data.enc_level(enc, pick)
	var solo: bool = Data.FOES[pool[pick][0]].has("solo") or lv < 5 and enc in ["usr1", "usr2", "usr3", "peephole", "deadstore"]
	G.has_temp = not solo
	for f in ["tut_solo", "tut_duo"] + Battle.STATES.keys().map(func(x): return "st_" + x):
		G.flags[f] = true
	for f in LEARN:
		if lv >= LEARN[f]: G.flags[f] = true
	for p in G.party:
		var l0: int = G.party[p].lv
		M.level_to(p, maxi(lv, l0))
		for j in maxi(0, lv - l0):
			G.party[p][["pow", "mhp", "def", "mcyc", "spd"][j % 5]] += [2, 4, 2, 2, 2][j % 5]
	G.heal_all()
	turns = 0
	last = ""
	b = Battle.new()
	b.visible = false
	add_child(b)
	b.start(enc, "", pick)
	done = await b.done
	b.queue_free()
	b = null
	await get_tree().process_frame

func _process(dt: float) -> void:
	t += dt
	if b == null or not is_instance_valid(b):
		return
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
	if b.menu == "" or b.menu == last and t - last_t < .1:
		return
	last = b.menu
	last_t = t
	match b.menu:
		"cmd":
			turns += 1
			aim = _pick()
			var k: String = aim[0]
			used[k] = used.get(k, 0) + 1
			b.choose(k if k == k.to_upper() else "pipes")
		"pipes": b.choose(b.pipes().filter(func(x): return x[0] == aim[0])[0])
		"target": b.choose(aim[1])
		"levelup": b.choose("pow")
		_: b.choose("ok")

func _afford(id: String) -> bool:
	if b.alive_heroes().size() < 2: return false
	for x in b.pipes():
		if x[0] == id: return G.party[b.actor].cyc >= x[3]
	return false

func _worth(id: String, f: Dictionary) -> float:
	var a := b.forecast(id, f)
	return 0.0 if a.is_empty() else (a[1] + a[2]) / 2.0

# [move, target]
func _pick() -> Array:
	var fs := b.alive_foes()
	var f: Dictionary = fs[0]
	var tr := b.actor == "trace"
	var mine: Array = b.moves(b.actor).map(func(m): return m[0]).filter(func(m): return m != "WATCH")
	var low := b.alive_heroes().any(func(p): return G.party[p].hp < G.party[p].mhp * .35)
	if habit != "plain" and low and _afford("patch"): return ["patch", f]
	if habit == "plain":
		return [mine[turns % mini(2, mine.size())], f]
	var states := fs.map(func(x): return b.state_of(x))
	if habit == "reads":
		var open := states.has("open") or states.has("")
		for x in fs:
			if b.state_of(x) == "charge" and tr: return ["BREAK", x]
		for x in fs:
			var st := b.state_of(x)
			if st in ["run", "crypt"] and tr: return ["PING", x]
			if st == "shield" and tr: return ["BREAK", x]
			if st == "loop" and not tr: return ["PROMPT", x]
			if st == "mutex" and _afford("pipe"): return ["pipe", x]
		if not open: return [mine[0], f]
	# whatever shows the biggest number
	var best := [mine[0], f, -1.0]
	for x in fs:
		for id in mine + Battle.PIPES.filter(_afford):
			var v := _worth(id, x) * (fs.size() if id in ["fork", "REASON"] else 1)
			if v > best[2]: best = [id, x, v]
	return best
