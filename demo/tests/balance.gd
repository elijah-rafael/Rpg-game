extends Node
# Is there one attack that is always best? Plays every fight many times with different habits and compares them.
# godot --headless --fixed-fps 60 --path . res://tests/balance.tscn -- [FIGHTS_EACH] [SKILL] [only this encounter]
# Prints the turns the party needed (fewer is better), the share of its health it lost, and fights lost.

const HABITS := ["pipes", "ping", "break", "guess", "button", "reads"]
# encounter, story stage, party level when most people get there, partner or not
const WHERE := [["tmp1", 2, 2, false], ["tmp2", 4, 2, true], ["dev1", 4, 3, true], ["dev2", 4, 3, true], ["stk1", 4, 2, true], ["stk2", 4, 2, true], ["logrotate", 4, 2, true],
	["port1", 5, 3, true], ["port2", 5, 4, true], ["yard1", 5, 3, true], ["yard2", 5, 3, true], ["firewall", 5, 3, true], ["heap1", 6, 4, true], ["heap2", 6, 5, true], ["deadlock", 5, 4, true], ["printjob", 6, 5, true],
	["oom", 6, 4, true], ["gc1", 7, 5, true], ["gc2", 7, 6, true], ["collector", 7, 6, true], ["subs", 12, 8, true], ["subagents", 9, 7, true], ["steward", 12, 9, true]]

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

func _ready() -> void:
	G.testing = true
	G.settings.merge({"cues": true, "offset": .03, "assist": false}, true)   # whatever was last played with
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if a.size() else 6
	if a.size() > 1:
		skill = float(a[1])
	M = load("res://main.tscn").instantiate()
	add_child(M)
	await get_tree().process_frame
	M.set_process(false)
	for l in M.layers.values():
		l.visible = false
	print("%-10s %s" % ["", "".join(HABITS.map(func(h): return "%-19s" % h))])
	var sum := {}
	var moves := {}
	for w in WHERE:
		if a.size() > 2 and a[2] != w[0]:
			continue
		var s := "%-10s" % w[0]
		for h in HABITS:
			habit = h
			var tot := 0
			var lost := 0
			var hurt := 0.0
			for i in n:
				seed(i * 101 + 7)
				await _fight(w)
				tot += turns
				lost += 1 if done == "lose" else 0
				var hp := 0.0
				var mh := 0.0
				for p in G.who():
					hp += G.party[p].hp if done != "lose" else 0
					mh += G.party[p].mhp
				hurt += 1 - hp / mh
			var x := tot / float(n)
			if not sum.has(h): sum[h] = [0.0, 0.0, 0]
			sum[h][0] += x
			sum[h][1] += hurt / n
			sum[h][2] += lost
			s += "%5.1f %3d%% %s" % [x, 100 * hurt / n, ("lost %d/%d" % [lost, n]).rpad(9) if lost else "         "]
			if h == "reads":
				for k in used: moves[k] = moves.get(k, 0) + used[k]
			used = {}
		print(s)
	print("total      ", sum)
	print("what reading the enemy uses: ", moves)
	get_tree().quit()

func _fight(w: Array) -> void:
	G.reset()
	G.stage = w[1]
	G.has_temp = w[3]
	for f in ["tut_solo", "tut_duo", "st_shield", "st_run", "st_crypt", "st_charge", "st_open"]:
		G.flags[f] = true
	for p in G.party:
		var l0: int = G.party[p].lv
		M.level_to(p, w[2])
		for i in w[2] - l0:
			G.party[p][["pow", "mhp", "def", "mcyc"][i % 4]] += [2, 4, 2, 2][i % 4]
	G.heal_all()
	turns = 0
	last = ""
	b = Battle.new()
	b.visible = false
	add_child(b)
	b.start(w[0], "", -1)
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
			var c := _pick()
			aim = c
			var k: String = c[0]
			used[k] = used.get(k, 0) + 1
			b.choose(k if k == k.to_upper() else "pipes")
		"pipes":
			b.choose(b.pipes().filter(func(x): return x[0] == aim[0])[0])
		"target": b.choose(aim[1])
		"levelup": b.choose("pow")
		_: b.choose("ok")

var aim := []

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
	match habit:
		"pipes": return ["pipe" if _afford("pipe") else ("PING" if tr else "PROMPT"), f]
		"ping": return ["PING" if tr else "PROMPT", f]
		"break": return ["BREAK" if tr else "PROMPT", f]
		"guess": return ["PING" if tr else "GUESS", f]
		"button":
			# whatever shows the biggest number
			var best := ["PING" if tr else "PROMPT", f, -1.0]
			for x in fs:
				for id in (["PING", "BREAK"] if tr else ["PROMPT", "GUESS"]) + ["pipe", "race", "fork", "kill"].filter(_afford):
					var v := _worth(id, x) * (fs.size() if id == "fork" else 1)
					if v > best[2]: best = [id, x, v]
			return best
	# reads the enemy: opens it up, and spends cycles once it is open
	var list := ["race", "pipe", "kill", "fork"].filter(_afford)
	for x in fs:
		if b.state_of(x) == "charge" and tr: return ["BREAK", x]
	for x in fs:
		if b.state_of(x) == "open" and not list.is_empty(): return [list[0], x]
	for x in fs:
		if b.state_of(x) == "run" and tr or b.state_of(x) == "crypt" and tr: return ["PING", x]
		if b.state_of(x) == "shield" and tr: return ["BREAK", x]
	if fs.size() > 2 and list.has("fork"): return ["fork", f]
	for x in fs:
		if b.state_of(x) == "" and list.has("pipe"): return ["pipe", x]
	if tr: return ["BREAK", f]
	return ["PROMPT" if G.party.temp.cyc < 10 or G.party.trace.cyc < 6 else "GUESS", f]
