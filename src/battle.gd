class_name Battle
extends Ui
## Turn-based fights with timed presses, after Superstar Saga: tap anywhere
## as your hits land for more, tap as theirs land to block or counter.
## Every impact is scheduled on the beat of the battle music.

signal picked(v)
signal done(result: String)

const PERFECT := .070
const GOOD := .150

var foes: Array = []
var heroes := {}
var order: Array = []         # who acts next, first to last; it only ever goes round
var line := {}                # where each of them is drawn
var bpm := 124.0
var clock := 0.0
var beat := 0.0
var cues: Array = []
var lock := 0.0
var holding := -1             # the finger that is down, for HOLD
var pops: Array = []
var parts: Array = []
var menu := ""
var answered := false
var actor := ""
var over := false
var is_boss := false
var streak := 0
var mult := 1.0
var banner := ""
var banner_t := 0.0
var atk := {}             # the enemy attack being shown
var act := {}             # the hero action being shown
var shake := 0.0
var tint := Color.WHITE
var dry := true
var retry := true
var alive_once := {}        # --keep-alive, spent
var gone := []              # moves that have been optimised out
var used_moves := {}        # how often each was used, so that somebody can take the rarest away
var called := {}            # friends who have already helped in this fight
var boost := 0
var last_lock: Dictionary = {}
var result := {}
var stats := {"perfect": 0, "good": 0, "miss": 0}
var rounds := 0
var flash_a := 1.0
var phase := 1
var enc_id := ""
var bub_say := ""
var bub_t := 0.0
var bub_foe: Dictionary = {}
var roul := {}
var left := 0               # turns until everybody has had one
var combo := {}             # the move on screen, hit by hit: {id, n, res, at}
var tutor := false
var mercy := 1.0
var first_duo := false
var aim := ""               # the move being pointed at a target
var grade := {}             # how the last attacking press went, until a damage number picks it up
var verdict := {}           # how the last tap went, shown big for a moment
var fx: Array = []          # shields and counter rings on the partners
var ripples: Array = []     # where the screen was tapped
var missed_at := -9.0       # when a moment last went by with no tap
var coaching := false       # lessons: nobody can be knocked out, and time bends
var practice := false       # opened from settings: nothing here counts
var pace := 2               # 0 stops at each moment until you tap, 1 slows down for it, 2 is full speed
var frozen := false         # stopped, waiting for that tap
var only := ""              # the one choice a lesson leaves open
var coach := []             # [title, text, can it be skipped]
var coach_at := 0.0
var slips := 0
var lesson := ""
var seen := {}
var note := ""
static var last_pace := 0

# ------------------------------------------------------------------ states
# What an enemy is up to. It shows on them, it changes as they take turns, and every attack meets it differently.

## id: [label, colour, what to do about it, lesson]
const STATES := {
	"shield": ["SHIELDED", Color("ff944d"), "BREAK cracks it", "PING bounces off. BREAK cracks it."],
	"run": ["RUNNING", Color("7fd0ff"), "PING catches it", "BREAK can't catch it. PING can."],
	"crypt": ["ENCRYPTED", Color("c8a0ff"), "PING decodes it", "Hard to hurt. PING decodes it."],
	"charge": ["CHARGING", Color("ff5060"), "BREAK stops it", "A huge hit is coming. BREAK stops it."],
	"loop": ["LOOPING", Color("8fff70"), "PROMPT ends it", "It acts twice. PROMPT ends the loop."],
	"mutex": ["LOCKED", Color("ff8fe0"), "pipes unlock it", "Hit it together: any pipe opens it."],
	"open": ["WIDE OPEN", Color("ffe27a"), "hit it hard", "Its guard is down. Hit it hard!"],
}
const OPEN := 1.35

## How much of its strength an attack keeps against each state. Not listed: all of it.
const CLASH := {
	"PING": {"shield": 0.0, "crypt": .8, "loop": .6, "mutex": .4},
	"BREAK": {"run": 0.0, "crypt": .35, "loop": .6, "mutex": .4},
	"PROMPT": {"shield": .7, "run": .7, "crypt": .7, "mutex": .4},
	"REASON": {"shield": .6, "run": .8, "crypt": .8, "mutex": .4},
	"GUESS": {},
	"pipe": {"shield": .25, "run": .35, "crypt": .25},
	"fork": {"shield": .3, "run": .6, "crypt": .3},
	"race": {"shield": .3, "crypt": .3},
	"tee": {"shield": .3, "run": .5, "crypt": .3},
	"sudo": {},
	"kill": {},
}
## What ends a state, given good enough timing.
const ANSWER := {"PING": ["run", "crypt"], "BREAK": ["shield", "charge"], "PROMPT": ["loop"], "REASON": ["loop"],
	"pipe": ["mutex"], "tee": ["mutex"], "fork": ["mutex"], "race": ["run", "mutex"], "GUESS": ["shield", "run", "crypt", "charge", "loop"],
	"sudo": ["shield", "run", "crypt", "charge", "loop", "mutex"], "kill": ["shield", "run", "crypt", "charge", "loop", "mutex"]}

func state_of(f: Dictionary) -> String:
	return "open" if f.open > 0 else f.st

static func clash(id: String, st: String) -> float:
	return OPEN if st == "open" and id != "" else CLASH.get(id, {}).get(st, 1.0)

## q: 0 missed, 1 good, 2 perfect. A guess has to be spot on.
static func answers(id: String, st: String, q: int) -> bool:
	return ANSWER.get(id, []).has(st) and q >= (2 if id == "GUESS" else 1)

func _open_up(f: Dictionary) -> void:
	var was: String = f.st
	if was == "" or not f.alive:
		return
	f.st = ""
	f.open = (1 if was == "charge" else 2) + (1 if G.gear("trap") else 0)
	if was == "charge":
		f.stun = 1
	pop(at(f) + Vector2(0, -f.r - 14), {"shield": "SHIELD CRACKED", "run": "CAUGHT", "crypt": "DECODED", "charge": "STOPPED", "loop": "LOOP BROKEN", "mutex": "UNLOCKED"}[was], STATES.open[1], 32)
	burst(at(f), STATES[was][1], 22)
	Snd.play("reveal", -2)

## After its turn an enemy recovers, or moves on to the next thing it does.
func _advance(f: Dictionary) -> void:
	if f.open > 0:
		f.open -= 1
		if f.open > 0:
			return
	var m: Array = f.d.get("modes", [])
	if m.is_empty() or not f.alive:
		return
	f.mi += 1
	_set_state(f, m[f.mi % m.size()])

func _set_state(f: Dictionary, st: String) -> void:
	if st == f.st:
		return
	f.st = st
	if st != "":
		f.flash = .6
		Snd.play("tell", -10, .8)

const C_PERFECT := Color("9ff0ff")
const C_GOOD := Color("a8e890")
const C_MISS := Color("ff7a7a")

# ------------------------------------------------------------------ set-up

func start(enc: String, how: String, pick := -1) -> void:
	enc_id = enc
	tutor = enc == "scrubber_first"
	first_duo = G.has_temp and not G.flags.has("tut_duo")
	is_boss = Data.BOSSES.has(enc)
	if G.gear("warm"):
		mult = 1.2
	var pool: Array = Data.ENC[enc]
	var names: Array = pool[pick] if pick >= 0 else pool[randi() % pool.size()]
	for i in names.size():
		_add_foe(names[i], i, names.size())
	for p in G.who():
		heroes[p] = {"id": p, "off": Vector2.ZERO, "flash": 0.0, "hurt": 0.0, "sq": Vector2.ONE}
	var last := enc in ["o3", "scheduler"]
	bpm = 140.0 if last else (132.0 if is_boss else 124.0)
	Snd.music(Tunes.fight(G.main.world, is_boss, last), true)
	_run(how)

## The practice room: a target that never breaks, and every move you know so far.
func start_practice() -> void:
	practice = true
	coaching = true
	enc_id = "practice"
	_add_foe("mock", 0, 1)
	for p in G.who():
		heroes[p] = {"id": p, "off": Vector2.ZERO, "flash": 0.0, "hurt": 0.0, "sq": Vector2.ONE}
	Snd.music("battle", true)
	_practice()

func _add_foe(n: String, i: int, count: int) -> void:
	var d: Dictionary = Data.FOES[n].duplicate(true)
	# after a lost fight the other side is not what it was either: down to two thirds after three tries
	d.hp = maxi(1, int(d.hp * lerpf(1.0, mercy, .7)))
	d.mh = d.hp
	# some things can only be answered by somebody who is not here
	if d.has("modes") and not G.has_temp:
		d.modes = d.modes.filter(func(x): return not x in ["loop", "mutex"])
	var same := foes.filter(func(x): return x.n == n).size() + 1
	foes.append({"st": "", "mi": 0, "open": 0, "mark": 0, "ph": 0, "pow0": d.pow, "no": same, "n": n, "d": d, "hp": d.hp, "mhp": d.hp, "slot": i, "count": count, "off": Vector2.ZERO, "flash": 0.0, "alive": true, "fade": 1.0, "stun": 0, "tell": "", "r": float(d.r) * 1.45, "id": "foe%d" % foes.size()})
	var m: Array = d.get("modes", [])
	if not m.is_empty():
		foes[-1].st = m[0]

## The arena: enemies up the screen, partners side by side below them, each above their own button.
func home(who) -> Vector2:
	var v := view()
	var y0 := top()
	var h := v.y - y0 - bot()
	if who is String:
		# leave room below for the status card and the buttons
		var y := minf(y0 + h * .605, v.y - bot() - 496)
		if heroes.size() == 1:
			return Vector2(v.x * .40, y)
		return Vector2(v.x * (.27 if who == "trace" else .73), y)
	var n: int = who.count
	if n == 1:
		return Vector2(v.x * .56, y0 + h * .355)
	if n == 2:
		return Vector2(v.x * (.30 if who.slot == 0 else .70), y0 + h * (.375 if who.slot == 0 else .33))
	return Vector2(v.x * [.22, .50, .78][who.slot % 3], y0 + h * [.385, .315, .385][who.slot % 3])

func at(who) -> Vector2:
	return home(who) + (heroes[who].off if who is String else who.off)

func alive_foes() -> Array:
	return foes.filter(func(f): return f.alive)

func alive_heroes() -> Array:
	return heroes.keys().filter(func(p): return G.party[p].hp > 0)

# ------------------------------------------------------------------ time

func _process(dt: float) -> void:
	super(dt)
	var real := dt
	if pace < 2:
		dt = _bend(dt)
	clock += dt
	var spb := 60.0 / bpm
	var mp := Snd.music_pos()
	if mp >= 0 and not G.testing and pace == 2:
		var diff := fposmod(mp - clock + spb / 2, spb) - spb / 2
		clock += diff * minf(1, dt * 2.5)
	beat = clock / spb
	banner_t = maxf(0, banner_t - dt)
	bub_t = maxf(0, bub_t - dt)
	flash_a = maxf(0, flash_a - dt * 2.2)
	shake = maxf(0, shake - dt * 30)
	for p in pops:
		p.t += dt
	pops = pops.filter(func(p): return p.t < POP)
	_stack()
	for x in fx:
		x.t += dt
	fx = fx.filter(func(x): return x.t < .5)
	if not verdict.is_empty():
		verdict.t += real
		if verdict.t > .9:
			verdict = {}
	for x in ripples:
		x.t += real
	ripples = ripples.filter(func(x): return x.t < .5)
	for p in parts:
		p.t += dt
		p.p += p.v * dt
		p.v *= 1 - dt * 3
	parts = parts.filter(func(p): return p.t < p.l)
	for h in heroes.values():
		h.flash = maxf(0, h.flash - dt * 5)
		h.hurt = maxf(0, h.hurt - dt * 3)
	for f in foes:
		f.flash = maxf(0, f.flash - dt * 5)
		if not f.alive:
			f.fade = maxf(0, f.fade - dt * 1.8)
	_check_cues()
	_animate()

## Lessons slow down around each moment, or stop dead on it until there is a tap.
func _bend(dt: float) -> float:
	var stop := INF
	for c in cues:
		if c.res == "":
			if absf(c.b - beat) < .9:
				dt *= .4
				break
	if act.get("k", "") == "guess" and act.stop < 0:
		dt *= .5
		if beat < act.b0 + 1.02:
			stop = secs(act.b0 + 1)
	for c in cues:
		if c.res == "" and not c.feint and c.from < 0:
			stop = minf(stop, secs(c.b) + G.settings.offset)
	frozen = pace == 0 and clock + dt >= stop
	return maxf(0, stop - clock) if frozen else dt

func until(b: float) -> void:
	while beat < b and not over:
		await get_tree().process_frame

## An attack knows its cues, and what a cue calls knows the attack: neither would ever leave the memory without this.
func _forget() -> void:
	for h in atk.get("hits", []):
		h.cue.clear()
	atk = {}

func _exit_tree() -> void:
	_forget()

func next_beat(lead := .4) -> float:
	return ceil(beat + lead)

func secs(b: float) -> float:
	return b * 60.0 / bpm

# ------------------------------------------------------------------ timed presses

func window(base: float) -> float:
	return base * (1.25 if G.gear("verbose") else 1.0) * (1.7 if G.settings.assist else 1.0)

func cue(who: String, b: float, cb: Callable, o := {}) -> Dictionary:
	var c := {"who": who, "b": b, "cb": cb, "res": "", "at": o.get("at", who), "feint": o.get("feint", false), "len": o.get("len", 0.0), "from": -1.0, "born": beat, "atk": o.get("atk", false)}
	cues.append(c)
	return c

## One tap, anywhere, counts for whoever's moment it is. If both have to act together it counts for both.
func press(_who := "") -> void:
	# (while a lesson has stopped the clock, a lock from an earlier tap would never run out)
	if clock < lock and not frozen:
		return
	var now: float = clock - G.settings.offset
	var best = null
	for c in cues:
		if c.res == "" and c.from < 0:
			var d := absf(now - secs(c.b))
			if d < .30 and (best == null or d < absf(now - secs(best.b))):
				best = c
	if best != null and pace == 0 and not best.feint and secs(best.b) - now > window(GOOD):
		best = null
	if best == null:
		_idle_tap(now)
		return
	var together := cues.filter(func(c): return c.res == "" and c.from < 0 and absf(c.b - best.b) < .05 and c.feint == best.feint)
	for c in together:
		heroes[c.who].sq = Vector2(1.12, .9)
	if best.feint:
		for c in together:
			_resolve(c, "bait", "FAKE")
		lock = clock + .42
		return
	if best.len > 0:
		for c in together:
			c.from = now
		return
	var off := now - secs(best.b)
	var r := "perfect" if absf(off) <= window(PERFECT) else ("good" if absf(off) <= window(GOOD) else "miss")
	for c in together:
		_resolve(c, r, "TOO EARLY" if off < 0 else "TOO LATE", off)
	if r == "miss":
		lock = clock + .12

## A tap with no moment to match: say so, if one is close enough for the player to have meant it.
func _idle_tap(now: float) -> void:
	lock = clock + .2
	Snd.play("tick", -14)
	if clock - missed_at < .4:
		_judge("TOO LATE", C_MISS, .3)
		return
	for c in cues:
		if c.res == "" and not c.feint and c.from < 0 and c.b > beat:
			_judge("TOO EARLY", Color("ffb060"), now - secs(c.b))
			return

func _judge(w: String, c: Color, off = null) -> void:
	verdict = {"w": w, "c": c, "t": 0.0, "off": off}
	if not ripples.is_empty() and ripples[-1].t < .1:
		ripples[-1].c = c

func release_btn() -> void:
	for c in cues:
		if c.res == "" and c.len > 0 and c.from >= 0:
			if clock - G.settings.offset < secs(c.b + c.len) - .16:
				_resolve(c, "miss", "LET GO")

func _check_cues() -> void:
	var now: float = clock - G.settings.offset
	for c in cues:
		if c.res != "":
			continue
		if c.feint:
			if now > secs(c.b) + .16:
				_resolve(c, "calm")
		elif c.len > 0:
			if c.from < 0 and now > secs(c.b) + window(GOOD):
				_resolve(c, "miss")
			elif c.from >= 0 and now >= secs(c.b + c.len):
				_resolve(c, "perfect" if absf(c.from - secs(c.b)) < .26 else "good")
		elif now > secs(c.b) + window(GOOD):
			_resolve(c, "miss")
	cues = cues.filter(func(c): return c.res == "")

## Starts the row of dots at the foot of the screen: one for every hit of what is coming.
func _count(hits: Array, big_last := false) -> void:
	var bs := []
	for h in hits:
		var b: float = h.b if h is Dictionary else h
		if bs.is_empty() or absf(bs[-1] - b) > .05: bs.append(b)
	combo = {"bs": bs, "res": {}, "big": big_last, "born": t}

func _counted(c: Dictionary, r: String) -> void:
	if combo.is_empty() or c.feint:
		return
	for i in combo.bs.size():
		# PING decides on its next hit only when the last one has landed, so its dots go by order, not by time
		if combo.bs[i] < 0 and not combo.res.has(i) or absf(combo.bs[i] - c.b) < .05:
			var was: String = combo.res.get(i, "perfect")
			combo.res[i] = r if QUAL.get(r, 0) < QUAL.get(was, 0) else was
			return

## `why` says what went wrong when a press counts as a miss.
func _resolve(c: Dictionary, r: String, why := "NO TAP", off = null) -> void:
	if c.res != "":
		return
	c.res = r
	c.why = why
	_counted(c, r)
	if r == "miss" and not c.atk and retry and G.gear("retry"):
		retry = false
		r = "good"
		pop(at(c.who) + Vector2(0, -82), "RETRIED", Color("a0ffd0"), 24, "--retry")
	var p: Vector2 = at(c.at) if c.at is String or c.at is Dictionary else c.at
	var word := ""
	var col := C_MISS
	match r:
		"perfect":
			streak += 1
			stats.perfect += 1
			mult = minf(1.6, mult + tempo(c.who, 2))
			word = "PERFECT"
			col = C_PERFECT
			Snd.play("perfect", -3)
			burst(p, C_PERFECT, 14)
		"good":
			streak += 1
			stats.good += 1
			mult = minf(1.6, mult + tempo(c.who, 1))
			word = "BLOCKED" if c.atk else "GOOD"
			col = C_GOOD
			Snd.play("good", -5)
		"miss":
			streak = 0
			stats.miss += 1
			slips += 1
			mult = 1.0
			word = why
			if why == "NO TAP":
				missed_at = clock
			if not c.atk:
				Snd.play("whiff", -9)
		"bait":
			streak = 0
			mult = 1.0
			slips += 1
			word = "FAKE"
			col = Color("ffb060")
			pop(p + Vector2(0, -66), "IT WAS A FAKE", col, 24)
	if word != "":
		_judge(word, col, off)
		if not c.atk:
			grade = {"w": word if r != "miss" else "MISSED: " + why, "c": col, "at": clock}
	c.cb.call(r)

# ------------------------------------------------------------------ effects

const POP := 1.3

## A floating number or word, with an optional small line above it saying why.
func pop(p: Vector2, s: String, c: Color, size := 30, tag := "", tag_col := Color.WHITE) -> void:
	var w := G.disp.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var h := size * .95
	if tag != "":
		w = maxf(w, G.disp.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG).x)
		h += TAG + 4
	p.x = clampf(p.x, w / 2 + 12, maxf(w / 2 + 12, view().x - w / 2 - 12))
	pops.append({"p": p, "s": s, "c": c, "t": 0.0, "z": size, "tag": tag, "tc": tag_col, "w": w + 10, "h": h, "y": p.y})

const TAG := 21

## The newest text takes its spot; anything older that is in the way moves up.
func _stack() -> void:
	var put: Array = []
	for i in range(pops.size() - 1, -1, -1):
		var p: Dictionary = pops[i]
		var y: float = p.p.y - 26 * sqrt(p.t / POP)
		var again := true
		while again:
			again = false
			for q in put:
				if absf(q.p.x - p.p.x) < (q.w + p.w) / 2 and y > q.want - q.h and y - p.h < q.want:
					y = q.want - q.h - 3
					again = true
		p.want = y
		p.y = y if p.t < .02 else lerpf(p.y, y, .55)
		put.append(p)

func burst(p: Vector2, c: Color, n := 12) -> void:
	for i in n:
		parts.append({"p": p, "v": Vector2.from_angle(randf() * TAU) * randf_range(80, 330), "c": c, "t": 0.0, "l": randf_range(.3, .7), "z": randf_range(3, 7)})

func say(f: Dictionary, s: String) -> void:
	bub_foe = f
	bub_say = s
	bub_t = maxf(2.6, 1.4 + s.length() * .055)

## Damage before luck; what the menus promise and what lands are both built on this.
func dmg_base(pw: float, df: float, m: float) -> float:
	return pw * m * 12.0 / (12.0 + df)

func dmg_calc(pw: float, df: float, m: float) -> int:
	return maxi(1, int(round(dmg_base(pw, df, m) * randf_range(.93, 1.07))))

func power(by: String) -> float:
	return G.stat(by, "pow") * (1.12 if G.gear("sudo") else 1.0) * (1.1 if G.gear("enterprise") else 1.0) * (1.3 if boost > 0 else 1.0)

## `id` is the move and `q` how well it was timed: together they decide what the target's state does to it.
func hurt_foe(f: Dictionary, by: String, m: float, crit_ok := true, tag := "", id := "", q := 0) -> void:
	if not f.alive or f.hp <= 0:
		return
	m *= mult * (WATCHED if f.mark > 0 else 1.0) * (1.2 if G.gear("parallel") and PIPES.has(id) else 1.0)
	var tc := C_PERFECT
	if not grade.is_empty() and clock - grade.at < .2 and tag == "":
		tag = grade.w
		tc = grade.c
	var k := clash(id, state_of(f))
	m *= k
	if k < .9 and q > 0:
		tag = "WEAK: " + STATES[f.st][0]
		tc = STATES[f.st][1]
	if f.d.get("lock", false) and alive_foes().size() > 1:
		if last_lock == f:
			m *= .3
			tag = "WEAK: hit the other one"
			tc = Color("e0b0ff")
		last_lock = f
	var crit := crit_ok and randf() < .03 + G.stat(by, "nice") * .006
	if crit:
		m *= 2.3 if G.gear("werror") else 1.6
		tag = "CRITICAL"
		tc = Color("ffe27a")
	var n := dmg_calc(power(by), f.d.def, m)
	f.hp = maxi(1, f.hp - n) if coaching else f.hp - n
	f.flash = 1.0
	shake = maxf(shake, 5 + (6 if crit else 0))
	pop(at(f) + Vector2(0, -f.r - 14), str(n), Color("ffe27a") if crit else Color.WHITE, 48 if crit else 40, tag, tc)
	burst(at(f), f.d.look.col, 10)
	Snd.play("hit", -4, randf_range(.95, 1.1))
	if f.hp <= 0:
		f.hp = 0
		f.alive = false
		burst(at(f), f.d.look.col, 34)
		Snd.play("die", -3)
		_fallen(f)
	elif answers(id, f.st, q):
		_open_up(f)
	if id == "BREAK" and q > 0 and f.d.get("grow", false) and f.d.pow > f.pow0 and f.alive:
		f.d.pow = f.pow0
		pop(at(f) + Vector2(0, -f.r - 14), "FREED", Color("b8a0ff"), 28, "it stops growing")

## Good timing speeds up the clock. A faster program gets more out of it.
func tempo(p: String, q: int) -> float:
	return [0.0, .5, 1.0][q] * minf(.10, .04 + .0025 * G.stat(p, "spd"))

func hurt_hero(p: String, f: Dictionary, m: float, r: String, why := "") -> void:
	if G.party[p].hp <= 0:
		return
	if r == "perfect":
		return
	if r == "good":
		m *= .5 if G.gear("noroot") else .3
	elif dry and G.gear("dryrun"):
		dry = false
		pop(at(p) + Vector2(0, -82), "NO DAMAGE", Color("a0ffd0"), 26, "--dry-run")
		return
	var n := dmg_calc(f.d.pow, G.stat(p, "def"), m * (.85 if G.settings.assist else 1.4) * mercy)
	if n >= G.party[p].hp and G.gear("keepalive") and not alive_once.has(p) and not coaching:
		alive_once[p] = true
		n = G.party[p].hp - 1
		pop(at(p) + Vector2(0, -120), "STILL ALIVE", Color("a0ffd0"), 26, "--keep-alive")
	G.party[p].hp = maxi(1 if coaching else 0, G.party[p].hp - n)
	if r == "good":
		fx.append({"k": "block", "p": p, "t": 0.0})
		shake = maxf(shake, 3)
		pop(at(p) + Vector2(0, -82), "-%d" % n, Color("ffc0b0"), 30, "BLOCKED", C_GOOD)
	else:
		fx.append({"k": "hit", "p": p, "t": 0.0})
		heroes[p].hurt = 1.0
		shake = maxf(shake, 12)
		pop(at(p) + Vector2(0, -82), "-%d" % n, Color("ff5060"), 44, "HIT" if why == "" else "HIT: " + why, C_MISS)
	Snd.play("hurt" if r == "miss" else "block", -3)
	if G.party[p].hp <= 0:
		pop(at(p) + Vector2(0, -82), "CRASHED", Color("ff4050"), 28)
		Snd.play("die", -2, .7)
		_fallen(p)

# ------------------------------------------------------------------ what a move is worth

## Expected damage to f as [every press missed, every press good, every press perfect], leaving out luck.
## Empty when the move cannot hurt f at all.
func forecast(id: String, f: Dictionary) -> Array:
	if clash(id, state_of(f)) == 0:
		return []
	var out := []
	for q in 3:
		var s := {"m": mult, "sum": 0.0, "last": last_lock == f, "st": state_of(f)}
		var step := func(ps: Array) -> void:
			for p in ps:
				s.m = 1.0 if q == 0 else minf(1.6, s.m + tempo(p, q))
		var land := func(by: String, k: float) -> void:
			var weak: bool = f.d.get("lock", false) and alive_foes().size() > 1 and s.last
			s.last = true
			s.sum += maxf(1, dmg_base(power(by), f.d.def, k * s.m * clash(id, s.st) * (.3 if weak else 1.0) * (WATCHED if f.mark > 0 else 1.0) * (1.2 if G.gear("parallel") and PIPES.has(id) else 1.0)))
			if answers(id, s.st, q):
				s.st = "open"
		var sc: float = [0.0, .7, 1.0][q]
		var lead := "trace" if power("trace") >= power("temp") else "temp"
		match id:
			"PING":
				for i in (1 + echoes() if q > 0 else 1):
					step.call(["trace"])
					land.call("trace", (1.0 if i == 0 else .7) * (1.25 if q == 2 else 1.0))
			"BREAK":
				step.call(["trace"])
				land.call("trace", break_mul(["miss", "good", "perfect"][q]))
			"PROMPT":
				for i in 3:
					step.call(["temp"])
					land.call("temp", PROMPT[["miss", "good", "perfect"][q]])
			"GUESS":
				if q != 1: step.call(["temp"])
				land.call("temp", guess_mul([0.0, .7, 1.0][q]))
			"pipe":
				for w in ["trace", "temp", "trace", "temp", "trace", "temp"]:
					step.call([w])
					land.call(w, PIPE[0] + PIPE[1] * sc)
				step.call(["trace", "temp"])
				land.call(lead, PIPE[2] + PIPE[3] * sc)
			"race":
				for i in 3:
					step.call(["trace", "temp"])
					land.call(lead, RACE[0] + RACE[1] * sc)
			"fork":
				for w in ["trace", "temp", "trace", "temp", "trace"]:
					step.call([w])
					land.call(w, .10 + .12 * sc)
				step.call(["trace", "temp"])
				land.call(lead, (.6 + .30 * (7 if q > 0 else 0)) * (.6 + .4 * sc))
			"kill":
				step.call(["trace", "temp"])
				land.call(lead, KILL[0] + KILL[1] * sc)
			"WATCH":
				step.call(["trace"])
				land.call("trace", WATCH[q])
			"REASON":
				for i in 5: step.call(["temp"])
				land.call("temp", reason_mul(5 if q == 2 else (4 if q == 1 else 0)))
			"tee":
				for w in ["trace", "temp", "trace", "temp"]:
					step.call([w])
					land.call(w, TEE[0] + TEE[1] * sc)
				step.call(["trace", "temp"])
				land.call(lead, TEE[2] + TEE[3] * sc)
			"sudo":
				for i in 4:
					step.call(["trace", "temp"])
					land.call(lead, SUDO[0] + SUDO[1] * sc)
		out.append(int(round(s.sum)))
	return out

func heal_amount(p: String, sc: float, both: bool) -> int:
	return int((4 + G.party[p].lv * 1.6) * (.3 + sc * (1.0 if not both else 1.8)))

## The two lines shown on a move: what good timing is worth, and what a miss is worth.
func odds(id: String, targets: Array) -> Array:
	if id == "patch":
		var a := []
		for sc in [0.0, .7, 1.0]:
			a.append(4 * heal_amount(actor, sc, false) + heal_amount(actor, sc, true))
		return ["HEAL %s" % span(a[1], a[2]), "MISS %d" % a[0]]
	var lo := 99999
	var hi := 0
	var m0 := 99999
	var m1 := 0
	for f in targets:
		var a := forecast(id, f)
		if a.is_empty():
			continue
		lo = mini(lo, a[1])
		hi = maxi(hi, a[2])
		m0 = mini(m0, a[0])
		m1 = maxi(m1, a[0])
	if hi == 0:
		return ["NO DAMAGE", "it bounces back" if id == "PING" else "too fast"]
	return ["HIT %s" % span(lo, hi), "MISS %s" % span(m0, m1)]

## The line under a move's name: what it does about the enemies in front of you. [text, is it good news]
func matchup(id: String, targets: Array) -> Array:
	var bad := ""
	for f in targets:
		var st := state_of(f)
		if ANSWER.get(id, []).has(st) and id != "GUESS":
			return [{"shield": "cracks the shield", "run": "catches runners", "crypt": "decodes it", "charge": "stops the charge", "loop": "ends the loop", "mutex": "opens the lock"}[st], 1]
		if clash(id, st) <= .6:
			bad = {"shield": "weak: shielded", "run": "weak: too fast", "crypt": "weak: encrypted", "loop": "weak: looping", "mutex": "weak: locked"}[st]
	if id == "GUESS" and targets.any(func(f): return f.st != ""):
		return ["ignores all that", 1]
	return [bad, -1]

static func span(a: int, b: int) -> String:
	return str(a) if a == b else "%d-%d" % [a, b]

# ------------------------------------------------------------------ the loop

func _run(how: String) -> void:
	banner = ""
	await until(beat + 1.4)
	if tutor and not G.flags.has("tut_solo"):
		await _guide(["PING", "BREAK", "BLOCK"])
		G.flags["tut_solo"] = true
		# it has taken a few already
		foes[0].hp = int(foes[0].mhp * .6)
		set_banner("Now finish it!", 2.2)
	elif first_duo:
		G.flags["tut_duo"] = true
		if await _explain("Two of you", "TEMP fights beside you now. Try its moves first?", true) != "skip":
			first_duo = false
			await _guide(["PROMPT", "GUESS", "pipe", "BLOCK"])
			set_banner("Now for real!", 2.2)
	if over:
		return
	pace = 1 if tutor else 2
	_line_up(how == "first")
	if how == "first":
		set_banner("INTERRUPT: you moved first", 1.6)
		for f in foes:
			hurt_foe(f, "trace", .8, false)
			f.stun = 1
		await until(beat + 2.5)
	elif how == "ambush":
		set_banner("Caught from behind", 1.6)
		for p in alive_heroes():
			hurt_hero(p, foes[0], .5, "miss")
		await until(beat + 2.5)
	left = 0
	while not over:
		if _check_end():
			return
		_tidy_order()
		if left <= 0:
			left = order.size()
			_new_round()
		left -= 1
		var who = order[0]
		if who is String:
			await _hero_turn(who)
		else:
			await _foe_turn(who)
			if who.st == "loop" and who.alive and not alive_heroes().is_empty() and not over:
				await _foe_turn(who, last_atk, true)
			_advance(who)
		if over:
			return
		# whoever acted goes to the back of the line
		order.erase(who)
		if _standing(who):
			order.append(who)
		if _check_end():
			return
		await _phases()

## Fastest first. From here on the line only ever moves round, so what you see is what will happen.
func _line_up(first: bool) -> void:
	var a := []
	for p in alive_heroes():
		a.append([G.stat(p, "spd") + randf() * 2.5 + (100 if first else 0), p])
	for f in alive_foes():
		a.append([f.d.spd + randf() * 2.5, f])
	a.sort_custom(func(x, y): return x[0] > y[0])
	order = a.map(func(x): return x[1])

## The fallen leave the line; anybody new, or back on their feet, joins at the end.
func _tidy_order() -> void:
	order = order.filter(_standing)
	for w in alive_heroes() + alive_foes():
		if not order.any(func(o): return typeof(o) == typeof(w) and is_same(o, w) or o is String and w is String and o == w):
			order.append(w)

func _standing(who) -> bool:
	return G.party[who].hp > 0 if who is String else who.alive

## Whoever goes down leaves the turn order there and then, and nobody goes on hitting them: what is left of a combo is
## called off, theirs or ours.
func _fallen(who) -> void:
	for i in order.size():
		if is_same(order[i], who) or who is String and order[i] is String and order[i] == who:
			if i <= left:
				left -= 1
			order.remove_at(i)
			break
	if who is String:
		_call_off(func(c): return c.who == who)
	else:
		_call_off(func(c): return c.atk and not atk.is_empty() and is_same(atk.f, who))
		# team moves carry on with the next enemy, if there is one
		if alive_foes().is_empty() or is_same(act.get("f"), who) and act.k in ["ping", "prompt"]:
			_call_off(func(c): return not c.atk)

func _call_off(which: Callable) -> void:
	for c in cues:
		if c.res == "" and which.call(c):
			c.res = "off"

func _new_round() -> void:
	rounds += 1
	if rounds == 1:
		return
	if boost > 0:
		boost -= 1
	for f in alive_foes():
		f.mark = maxi(0, f.mark - 1)
	for f in alive_foes():
		if f.d.get("grow", false):
			f.d.pow += 1 + f.d.lv / 9
			f.hp = mini(f.hp + f.d.mh / 14, f.d.mh * 3 / 2)
			f.mhp = maxi(f.mhp, f.hp)
			f.r = minf(f.r + 4, 60)
			pop(at(f) + Vector2(0, -f.r - 14), "GROWING", Color("b8a0ff"), 22, "BREAK frees it")

func _check_end() -> bool:
	if alive_foes().is_empty():
		_win()
		return true
	if alive_heroes().is_empty():
		over = true
		set_banner("SEGMENTATION FAULT", 3)
		_finish_after("lose", 1.6)
		return true
	return false

func _finish_after(r: String, s: float) -> void:
	await get_tree().create_timer(s).timeout
	done.emit(r)

## Bosses change their mind part of the way through; data/foes.txt says when and how.
func _phases() -> void:
	for f in alive_foes():
		if f.ph >= f.d.ph.size() or f.hp > f.mhp * f.d.ph[f.ph].at:
			continue
		var x: Dictionary = f.d.ph[f.ph]
		f.ph += 1
		phase += 1
		say(f, x.say)
		shake = 12
		Snd.play("join", -4)
		f.d.pow = int(f.d.pow * float(x.o.get("pow", 1)))
		f.pow0 = f.d.pow
		if x.o.has("heal"):
			var n := int(f.mhp * float(x.o.heal))
			f.hp = mini(f.mhp, f.hp + n)
			pop(at(f) + Vector2(0, -f.r - 14), "+%d" % n, Color("80ffb0"), 34, "REVERTED")
		if x.o.has("add"):
			var more: PackedStringArray = x.o.add.split(",")
			f.count = 3
			f.slot = 1
			for i in more.size():
				_add_foe(more[i], i * 2, 3)
		_plan(f, x.modes.filter(func(m): return G.has_temp or not m in ["loop", "mutex"]))
		await until(beat + 4.5)
		if x.o.has("gone"):
			await _optimise_out()

## The last fight takes away whatever you use least.
func _optimise_out() -> void:
	var a := ["PING", "BREAK", "WATCH", "PROMPT", "GUESS", "REASON"].filter(func(m): return not gone.has(m) and (moves("trace") + moves("temp")).any(func(q): return q[0] == m))
	# everybody keeps at least two
	for p in ["trace", "temp"]:
		if moves(p).size() <= 2:
			a = a.filter(func(m): return not moves(p).any(func(q): return q[0] == m))
	if a.is_empty():
		return
	a.sort_custom(func(x, y): return used_moves.get(x, 0) < used_moves.get(y, 0))
	gone.append(a[0])
	flash_a = .7
	Snd.play("kill", -3)
	await _explain("%s: <optimized out>" % a[0], "O3 took it out. You used it %s, so in O3's opinion nobody will notice." % (["never", "once", "twice"][used_moves.get(a[0], 0)] if used_moves.get(a[0], 0) < 3 else "%d times, less than anything else" % used_moves[a[0]]))

func _plan(f: Dictionary, modes: Array) -> void:
	f.d.modes = modes
	f.mi = 0
	if f.open == 0:
		_set_state(f, modes[0])

func set_banner(s: String, secs_: float) -> void:
	banner = s
	banner_t = secs_

# ------------------------------------------------------------------ our turn

func moves(p: String) -> Array:
	var a := ["PING", "BREAK"] if p == "trace" else ["PROMPT", "GUESS"]
	if p == "trace" and G.flags.has("m_watch"):
		a.append("WATCH")
	if p == "temp" and G.flags.has("m_reason"):
		a.append("REASON")
	a = a.map(func(m): return [m, gist(m)])
	return a.filter(func(m): return not gone.has(m[0]))

func pipes() -> Array:
	var a := []
	var c: int = (-2 if G.gear("cache") else 0) + G.party.trace.lv / 6
	if G.has_temp:
		for x in [["pipe", "trace | temp", "", 4], ["patch", "patch -p1", "m_patch", 6], ["fork", "fork()", "m_fork", 7],
			["tee", "trace | tee temp", "m_tee", 9], ["race", "trace & temp", "m_race", 10], ["sudo", "sudo !!", "m_sudo", 18], ["kill", "kill -9", "m_kill", 26]]:
			if x[2] == "" or G.flags.has(x[2]):
				a.append([x[0], x[1], gist(x[0]), maxi(1, x[3] + c)])
	return a

func _hero_turn(p: String) -> void:
	actor = p
	if G.gear("watch"):
		G.party[p].hp = mini(G.party[p].mhp, G.party[p].hp + 3 + G.party[p].mhp / 40)
	if G.gear("background"):
		G.party[p].cyc = mini(G.party[p].mcyc, G.party[p].cyc + 2)
	Snd.play("turn", -10)
	if not practice:
		for f in alive_foes():
			var st := state_of(f)
			if st != "" and not G.flags.has("st_" + st):
				G.flags["st_" + st] = true
				await _explain(STATES[st][0], STATES[st][3], false, st)
				break
	while true:
		menu = "cmd"
		var c = await picked
		if c == "REASON":
			menu = ""
			await _do_move(c, {})
			break
		elif c in ["PING", "BREAK", "PROMPT", "GUESS", "WATCH"]:
			aim = c
			var f = await _target()
			if f == null:
				continue
			menu = ""
			await _do_move(c, f)
			break
		elif c == "pipes":
			menu = "pipes"
			var x = await picked
			if x is String and x == "back":
				continue
			var f2 = null
			if x[0] in ["pipe", "race", "kill", "tee", "sudo"]:
				aim = x[0]
				f2 = await _target()
				if f2 == null:
					continue
			menu = ""
			G.party[p].cyc -= x[3]
			await _do_pipe(x, f2)
			break
		elif c == "items":
			menu = "items"
			var it = await picked
			if it == "back":
				continue
			menu = ""
			if not await _use(it):
				continue
			break
		elif c == "flee":
			menu = ""
			if is_boss:
				set_banner("No exit handler for this one", 1.2)
				continue
			if randf() < .55 + rounds * .12:
				set_banner("exit 0", 1.0)
				Snd.play("flee", -4)
				over = true
				await get_tree().create_timer(.7).timeout
				done.emit("flee")
				return
			set_banner("Process is busy", 1.0)
			await until(beat + 2)
			break
	menu = ""
	actor = ""
	act = {}
	await until(beat + 1.0)

func _do_move(c: String, f: Dictionary) -> void:
	used_moves[c] = used_moves.get(c, 0) + 1
	combo = {}
	match c:
		"WATCH": await _do_watch(f)
		"REASON": await _do_reason()
		"PING": await _do_ping(f)
		"BREAK": await _do_break(f)
		"PROMPT": await _do_prompt(f)
		"GUESS": await _do_guess(f)

func _target():
	var a := alive_foes()
	if a.size() == 1:
		return a[0]
	menu = "target"
	var f = await picked
	if f is String:
		return null
	return f

func _wait_cue(c: Dictionary) -> String:
	while c.res == "" and not over:
		await get_tree().process_frame
	return c.res

const QUAL := {"miss": 0, "good": 1, "perfect": 2}
const BREAK := {"perfect": 2.5, "good": 1.8, "miss": .5}
const PIPE := [.22, .30, .5, 1.0]       # each tap: missed, plus for timing; then the last one
const RACE := [.5, 1.25]
const KILL := [1.5, 6.5]
const PIPES := ["pipe", "fork", "race", "kill", "tee", "sudo"]
const TEE := [.18, .24, .4, .7]
const SUDO := [.6, 1.35]
const WATCHED := 1.35
const WATCH := [.3, .8, 1.1]
const PROMPT := {"perfect": .74, "good": .56, "miss": .28}

func echoes() -> int:
	return 1 + (1 if G.party.trace.lv >= 5 else 0) + (1 if G.gear("recursive") else 0)

func break_mul(r: String) -> float:
	# keeps up with PING, which gains an echo at the same level
	return BREAK[r] * (1.25 if G.party.trace.lv >= 5 else 1.0)

func guess_mul(v: float) -> float:
	return .25 + 2.0 * pow(v, 1.6)

func _do_ping(f: Dictionary) -> void:
	var b := next_beat()
	var more := echoes()
	act = {"k": "ping", "f": f, "b0": b, "b1": b + 2, "back": false}
	Snd.play_at("ping", secs(b) - clock)
	if f.st == "shield":
		await until(b + 2)
		pop(at(f) + Vector2(0, -f.r - 14), "REFLECTED", Color("ff944d"), 28, "it's coming back")
		Snd.play("block")
		act = {"k": "ping", "f": f, "b0": b + 2, "b1": b + 4, "back": true}
		var c := cue("trace", b + 4, func(r):
			if r == "miss":
				hurt_hero("trace", f, .5, "miss")
			else:
				pop(at("trace") + Vector2(0, -82), "DEFLECTED", C_PERFECT, 26))
		await _wait_cue(c)
		await until(b + 5)
		return
	var m := 1.0
	var t0 := b
	_count(range(more + 1).map(func(i): return -1.0 - i))
	for i in more + 1:
		var c := cue("trace", t0 + 2 if i == 0 else t0 + 1, func(_r): pass, {"at": f})
		var r := await _wait_cue(c)
		hurt_foe(f, "trace", m * (1.25 if r == "perfect" else 1.0), true, "", "PING", QUAL[r])
		if r == "miss" or not f.alive:
			break
		if i < more:
			t0 = c.b
			act = {"k": "ping", "f": f, "b0": t0, "b1": t0 + 1, "back": false, "echo": true}
			Snd.play("ping", -7, 1.12 + i * .12)
		m = .7
	await until(beat + .8)

func _do_break(f: Dictionary) -> void:
	var b := next_beat() + 1
	act = {"k": "break", "f": f, "b0": b, "ticks": 0}
	for i in 3:
		await until(b + i)
		act.ticks = i + 1
		Snd.play("ticker", -4, 1 + i * .06)
	var c := cue("trace", b + 3, func(_r): pass, {"at": f})
	_count([c], true)
	var r := await _wait_cue(c)
	act.ticks = 4
	if f.st == "run":
		pop(at(f) + Vector2(0, -f.r - 14), "NO DAMAGE", Color("7fd0ff"), 28, "too fast")
		Snd.play("whiff", -4)
	else:
		hurt_foe(f, "trace", break_mul(r), true, "", "BREAK", QUAL[r])
		if r == "perfect":
			Snd.play("smash", -3)
			shake = 14
	await until(beat + 1)

func _do_prompt(f: Dictionary) -> void:
	var b := next_beat()
	var seq := [b + 2, b + 3, b + 3.5]
	act = {"k": "prompt", "f": f, "seq": seq}
	var cs := []
	for s in seq:
		cs.append(cue("temp", s, func(r):
			act.n = act.get("n", 0) + mini(1, QUAL[r])
			hurt_foe(f, "temp", PROMPT[r], true, "", "PROMPT", QUAL[r])
			if not f.alive: act.seq = [], {"at": f}))
	_count(cs)
	await _wait_cue(cs[2])
	if act.get("n", 0) > 0 and not coaching:
		# cached tokens: whoever is lower on Cycles gets them
		var hs := alive_heroes()
		hs.sort_custom(func(x, y): return G.party[x].cyc < G.party[y].cyc)
		var p: String = hs[0]
		G.party[p].cyc = mini(G.party[p].mcyc, G.party[p].cyc + act.n)
		pop(at(p) + Vector2(0, -82), "+%d CYC" % act.n, Color("a0c8ff"), 28)
	await until(beat + .8)

## A watchpoint: a light hit, and from then on everything that lands on them does more.
func _do_watch(f: Dictionary) -> void:
	var b := next_beat()
	act = {"k": "watch", "f": f, "b0": b, "b1": b + 2.5}
	for i in 3:
		Snd.play_at("ticker", secs(b + i * .75) - clock)
	var c := cue("trace", b + 2.5, func(_r): pass, {"at": f})
	_count([c])
	var r := await _wait_cue(c)
	hurt_foe(f, "trace", WATCH[QUAL[r]], true, "", "WATCH", QUAL[r])
	if r != "miss" and f.alive:
		f.mark = 4 if r == "perfect" else 3
		pop(at(f) + Vector2(0, -f.r - 14), "WATCHED", Color("9fe0ff"), 30, "everything does more")
	await until(beat + 1)

func reason_mul(ok: int) -> float:
	return .25 + .06 * ok * ok

## One step after another, each a little quicker. The conclusion hits everybody.
func _do_reason() -> void:
	var b := next_beat()
	var seq := [b + 1, b + 2, b + 2.75, b + 3.5, b + 4]
	act = {"k": "reason", "seq": seq, "ok": 0, "b0": b}
	var cs := []
	for s in seq:
		cs.append(cue("temp", s, func(r):
			if r != "miss": act.ok += 1, {"at": "temp"}))
	_count(cs)
	await _wait_cue(cs[4])
	await until(b + 4.8)
	var q := 2 if act.ok == 5 else (1 if act.ok >= 3 else 0)
	for f in alive_foes():
		hurt_foe(f, "temp", reason_mul(act.ok), true, "THEREFORE" if act.ok > 2 else "NON SEQUITUR", "REASON", q)
	Snd.play("smash", -5)
	shake = 10
	await until(beat + 1)

const CLAIMS := ["The square root of a bug is another bug.", "This was fixed in 1987.", "I have checked, and it's a feature.", "According to a paper I just made up...", "There are three Rs in 'segfault'.", "I tested this on my own machine. I don't have one."]

func _do_guess(f: Dictionary) -> void:
	var b := next_beat()
	set_banner("TEMP: \"%s\"" % CLAIMS[randi() % CLAIMS.size()], 3.0)
	act = {"k": "guess", "f": f, "b0": b, "stop": -1.0}
	await until(b)
	while act.stop < 0 and beat < b + 6:
		await get_tree().process_frame
	var v: float = act.stop if act.stop >= 0 else .15
	act.stop = v
	if v > .92:
		streak += 1
		mult = minf(1.6, mult + tempo("temp", 2))
		_judge("TRUE!", C_PERFECT)
		Snd.play("perfect")
	elif v < .4:
		streak = 0
		mult = 1.0
		slips += 1
		_judge("TOO LOW", C_MISS)
	else:
		_judge("PLAUSIBLE", C_GOOD)
	await until(beat + 1)
	grade = {"w": "ACTUALLY TRUE", "c": C_PERFECT, "at": clock} if v > .92 else ({"w": "HALLUCINATED", "c": C_MISS, "at": clock} if v < .4 else {"w": "PLAUSIBLE", "c": C_GOOD, "at": clock})
	hurt_foe(f, "temp", guess_mul(v), true, "", "GUESS", 2 if v > .92 else (0 if v < .4 else 1))
	await until(beat + 1)

## The team moves, tap by tap: [who, beat]
const SEQ := {
	"pipe": [["trace", 1], ["temp", 2], ["trace", 3], ["temp", 3.5], ["trace", 4], ["temp", 5], ["both", 6]],
	"patch": [["temp", 1], ["temp", 2], ["trace", 2.5], ["temp", 3], ["both", 4]],
	"fork": [["trace", 1], ["temp", 2], ["trace", 2.5], ["temp", 3], ["trace", 3.5], ["both", 5]],
	"race": [["both", 1], ["both", 2.5], ["both", 4]],
	"kill": [["both", 4]],
	"tee": [["trace", 1], ["temp", 2], ["trace", 2.5], ["temp", 3], ["both", 4.5]],
	"sudo": [["both", 1], ["both", 2], ["both", 2.75], ["both", 3.5]],
}

## A move as dots in time: [beat, kind]. 1 a hit, 2 a big hit, 0 a tick to count along with, 3 a press to hold, -1 a fake.
func beats_of(id: String) -> Array:
	match id:
		"PING": return range(1 + echoes()).map(func(i): return [i, 1])
		"BREAK": return [[0, 0], [1, 0], [2, 0], [3, 2]]
		"PROMPT": return [[0, 1], [1, 1], [1.5, 1]]
		"WATCH": return [[0, 1]]
		"REASON": return [[0, 1], [1, 1], [1.75, 1], [2.5, 1], [3, 1]]
		"BLOCK": return [[0, 1], [1, 1]] if G.has_temp else [[0, 1]]
		"HOLD": return [[0, 3]]
		"FAKE": return [[0, -1], [2, 1]]
		"kill": return [[0, 0], [1, 0], [2, 0], [3, 0], [4, 2]]
		"shield", "charge": return beats_of("BREAK")
		"run", "crypt": return beats_of("PING")
		"loop": return beats_of("PROMPT")
		"mutex": return beats_of("pipe")
	if SEQ.has(id):
		return SEQ[id].map(func(s): return [s[1] - 1, 2 if s[0] == "both" else 1])
	return []

## What it does, in as few words as there are.
func gist(id: String) -> String:
	match id:
		"PING": return "%d hits" % (1 + echoes())
		"BREAK": return "1 big hit"
		"PROMPT": return "3 hits, +Cycles"
		"GUESS": return "1 wild hit"
		"WATCH": return "1 hit, marks it"
		"REASON": return "5 taps, hits all"
		"pipe": return "7 hits"
		"patch": return "heals both"
		"fork": return "hits all"
		"tee": return "5 hits, heals both"
		"race": return "3 big hits"
		"sudo": return "4 big hits"
		"kill": return "1 huge hit"
	return ""

func needle() -> float:
	return .5 - .5 * cos((beat - act.b0) * PI * 1.0)

func _do_pipe(x: Array, f) -> void:
	var b := next_beat() + 1
	set_banner("$ " + x[1], 2.2)
	var seq: Array = SEQ[x[0]]
	act = {"k": "pipe", "id": x[0], "f": f, "b0": b, "ok": 0, "n": 0, "seq": seq}
	var all: Array = []
	var ok := {"n": 0, "p": 0}
	for s in seq:
		var who: String = s[0]
		var tb: float = b + s[1]
		var pair := {"n": 0, "score": 0.0, "need": 1}
		var ws := [who]
		if who == "both":
			ws = alive_heroes()
			pair.need = ws.size()
		for w in ws:
			if G.party[w].hp <= 0:
				continue
			all.append(cue(w, tb, func(r):
				pair.n += 1
				var sc: float = {"perfect": 1.0, "good": .7, "miss": 0.0}[r]
				pair.score += sc
				if r != "miss":
					ok.n += 1
				if pair.n >= pair.need:
					_pipe_hit(x[0], f, w, who == "both", pair.score / pair.need, ok.n), {"at": w}))
	_count(all, true)
	for i in 4 if x[0] == "kill" else 0:
		await until(b + i)
		Snd.play("ticker", -2, .8 - i * .05)
	for c in all:
		await _wait_cue(c)
	await until(beat + 1.2)

func _pipe_hit(id: String, f, w: String, both: bool, sc: float, okn: int) -> void:
	if both:
		# together they hit as hard as the stronger of the two
		w = "trace" if power("trace") >= power("temp") else "temp"
	var q := 0 if sc < .35 else (2 if sc > .95 else 1)
	match id:
		"pipe":
			var ff = f if f.alive else (alive_foes()[0] if not alive_foes().is_empty() else null)
			if ff:
				hurt_foe(ff, w, (PIPE[0] + PIPE[1] * sc) if not both else (PIPE[2] + PIPE[3] * sc), true, "", id, q)
		"race", "sudo":
			var ff = f if f.alive else (alive_foes()[0] if not alive_foes().is_empty() else null)
			var k: Array = RACE if id == "race" else SUDO
			if ff:
				hurt_foe(ff, w, k[0] + k[1] * sc, true, "", id, q)
		"tee":
			var ff = f if f.alive else (alive_foes()[0] if not alive_foes().is_empty() else null)
			if ff:
				hurt_foe(ff, w, (TEE[0] + TEE[1] * sc) if not both else (TEE[2] + TEE[3] * sc), true, "", id, q)
			if both:
				for p in alive_heroes():
					var n := heal_amount(p, sc, true) * 2
					G.party[p].hp = mini(G.party[p].mhp, G.party[p].hp + n)
					pop(at(p) + Vector2(0, -82), "+%d" % n, Color("80ffb0"), 32)
		"fork":
			if both:
				for ff in alive_foes():
					hurt_foe(ff, w, (.6 + .30 * okn) * (.6 + .4 * sc), true, "", id, q)
			else:
				for ff in alive_foes():
					hurt_foe(ff, w, .10 + .12 * sc, false, "", id, q)
		"kill":
			hurt_foe(f, w, KILL[0] + KILL[1] * sc, true, "", id, q)
			flash_a = .8
			Snd.play("kill")
		"patch":
			for p in alive_heroes():
				var n := heal_amount(p, sc, both)
				G.party[p].hp = mini(G.party[p].mhp, G.party[p].hp + n)
				pop(at(p) + Vector2(0, -82), "+%d" % n, Color("80ffb0"), 32)
			Snd.play("heal", -6)

## Friends who will come when called, once in every fight: [their condition, name, what they do]
const FRIENDS := {
	"cron": ["f_cron", "Call CRON", "Everybody else waits a turn. It is 03:00 somewhere."],
	"fsck": ["f_fsck", "Call SISTER FSCK", "Heals both of you by half, and picks up the fallen."],
	"oom": ["f_oom", "Call OOM KILLER", "Hits whoever has the most HP. Hard."],
	"make": ["f_make", "Call FOREMAN", "Four hands, one hammer: cracks every state there is."],
	"udp": ["f_udp", "Call UDP", "Throws a lot of things. Some of them arrive."],
	"o1": ["f_o1", "Call O1", "Nothing fancy. Mends both of you by a third, +15 Cycles each."],
	"volatile": ["f_volatile", "Call VOLATILE", "Nobody can predict it, least of all them. +20 Cycles each."],
}

func _call(id: String) -> void:
	called[id] = true
	set_banner(FRIENDS[id][1].substr(5) + " is here", 2.0)
	Snd.play("join", -3)
	await until(beat + 1.5)
	var big := maxf(power("trace"), power("temp"))
	match id:
		"cron":
			for f in alive_foes():
				f.stun = 1
				pop(at(f) + Vector2(0, -f.r - 14), "SCHEDULED", Color("ffcf6b"), 28, "for later")
		"fsck":
			for p in heroes:
				var n: int = G.party[p].mhp / 2
				G.party[p].hp = mini(G.party[p].mhp, G.party[p].hp + n)
				pop(at(p) + Vector2(0, -82), "+%d" % n, Color("80ffb0"), 36)
		"oom":
			var a := alive_foes()
			a.sort_custom(func(x, y): return x.hp > y.hp)
			_friend_hit(a[0], big * 3.4)
		"make":
			for f in alive_foes():
				if f.st != "": _open_up(f)
				_friend_hit(f, big * .8)
		"udp":
			for i in 6:
				var a := alive_foes()
				if a.is_empty(): break
				var f: Dictionary = a[randi() % a.size()]
				if randf() < .7: _friend_hit(f, big * .8)
				else: pop(at(f) + Vector2(0, -f.r - 14), "LOST", Color(1, 1, 1, .7), 24)
				await until(beat + .5)
		"o1":
			for p in alive_heroes():
				var n: int = G.party[p].mhp / 3
				G.party[p].hp = mini(G.party[p].mhp, G.party[p].hp + n)
				G.party[p].cyc = mini(G.party[p].mcyc, G.party[p].cyc + 15)
				pop(at(p) + Vector2(0, -82), "+%d" % n, Color("80ffb0"), 34)
		"volatile":
			for p in alive_heroes():
				G.party[p].cyc = mini(G.party[p].mcyc, G.party[p].cyc + 20)
				pop(at(p) + Vector2(0, -82), "+20", Color("a0c8ff"), 34, "CYCLES")
			mult = 1.6
	await until(beat + 2)

func _friend_hit(f: Dictionary, pw: float) -> void:
	var n := dmg_calc(pw, f.d.def, 1.0)
	f.hp = maxi(0, f.hp - n)
	f.flash = 1.0
	shake = 10
	pop(at(f) + Vector2(0, -f.r - 14), str(n), Color.WHITE, 42)
	burst(at(f), f.d.look.col, 16)
	Snd.play("smash", -4)
	if f.hp <= 0:
		f.alive = false
		Snd.play("die", -3)
		_fallen(f)

func _use(it: String) -> bool:
	if FRIENDS.has(it):
		await _call(it)
		return true
	var tgt := actor
	match it:
		"hotfix", "servicepack", "lts", "patchset":
			var h := G.heals(it)
			for p in alive_heroes():
				if G.party[p].mhp - G.party[p].hp > G.party[tgt].mhp - G.party[tgt].hp:
					tgt = p
			for p in alive_heroes() if h[2] else [tgt]:
				G.party[p].hp = mini(G.party[p].mhp, G.party[p].hp + h[0])
				pop(at(p) + Vector2(0, -40), "+%d" % h[0], Color("80ffb0"), 38)
		"java", "doublejava":
			var n: int = G.heals(it)[1]
			for p in alive_heroes():
				if G.party[p].mcyc - G.party[p].cyc > G.party[tgt].mcyc - G.party[tgt].cyc:
					tgt = p
			G.party[tgt].cyc = mini(G.party[tgt].mcyc, G.party[tgt].cyc + n)
			pop(at(tgt) + Vector2(0, -82), "+%d" % n, Color("a0c8ff"), 38, "CYCLES")
		"rollback":
			var ok := false
			for p in heroes:
				if G.party[p].hp <= 0:
					G.party[p].hp = G.party[p].mhp / 2
					pop(at(p) + Vector2(0, -40), "ROLLED BACK", Color("80ffb0"), 28)
					ok = true
					break
			if not ok:
				set_banner("Nobody has crashed", 1.2)
				return false
		"overclock":
			boost = 4
			pop(at(actor) + Vector2(0, -40), "OVERCLOCKED", Color("ffb545"), 28)
	G.add_item(it, -1)
	Snd.play("heal", -4)
	await until(beat + 2)
	return true

# ------------------------------------------------------------------ their turn

const CHARGED := 1.8

var last_atk := []

func _foe_turn(f: Dictionary, forced := [], again := false) -> void:
	if f.stun > 0:
		f.stun -= 1
		pop(at(f) + Vector2(0, -f.r - 14), "INTERRUPTED", Color("9ad0ff"), 26, "loses a turn")
		await until(beat + 1.6)
		return
	var list: Array = f.d.atk
	var a: Array = forced if not forced.is_empty() else list[randi() % list.size()]
	last_atk = a
	var blow := .8 if again else 1.0
	if again:
		pop(at(f) + Vector2(0, -f.r - 14), "AGAIN", STATES.loop[1], 26)
	if f.st == "charge" and forced.is_empty():
		# what it was winding up for: its heaviest attack, and more
		for x in list:
			if x[2] > a[2]:
				a = x
		blow = CHARGED
	var hs := alive_heroes()
	var t0: String = hs[randi() % hs.size()]
	var t1: String = t0
	for p in hs:
		if p != t0:
			t1 = p
	set_banner(a[0] if blow <= 1.0 else a[0].to_upper() + "!", 1.6)
	# the tell: a pulse in the colour of whoever is about to be hit
	var firsts: int = a[3][0][1]
	if firsts == -1 and a[3].size() > 1:
		firsts = a[3][1][1]
	f.tell = "both" if firsts == 2 else (t1 if firsts == 1 else t0)
	Snd.play("tell", -8)
	var b := next_beat(.5)
	atk = {"f": f, "k": a[1], "b0": b, "hits": []}
	var all := []
	for h in a[3]:
		var who := [t0]
		if h[1] == 1: who = [t1]
		elif h[1] == 2: who = hs
		var feint: bool = h[1] == -1
		var ln: float = h[2] if h.size() > 2 else 0.0
		var rec := {"b": b + h[0], "who": who, "feint": feint, "len": ln, "res": {}, "cue": {}}
		atk.hits.append(rec)
		for w in who:
			rec.cue[w] = cue(w, b + h[0], func(r): _hit_cb(r, f, w, a, rec, ln, blow), {"feint": feint, "len": ln, "atk": true})
			all.append(rec.cue[w])
	_count(all.filter(func(c): return not c.feint))
	for c in all:
		await _wait_cue(c)
	await until(beat + .9)
	for c in cues:
		c.res = "x"
	_forget()
	f.tell = ""
	await until(beat + .5)

func _hit_cb(r: String, f: Dictionary, w: String, a: Array, rec: Dictionary, ln: float, blow := 1.0) -> void:
	rec.res[w] = r
	if r == "calm" or r == "bait":
		return
	if not f.alive:
		return
	if r == "miss" and a.size() > 4 and a[4] != "" and not coaching:
		_effect(a[4], f, w)
	hurt_hero(w, f, a[2] * blow * (1.5 if ln > 0 else 1.0), r, rec.cue[w].get("why", "") if rec.cue.has(w) else "")
	if r == "perfect" and G.party[w].hp > 0:
		fx.append({"k": "counter", "p": w, "t": 0.0})
		if ln > 0:
			G.party[w].cyc = mini(G.party[w].mcyc, G.party[w].cyc + 2)
			pop(at(w) + Vector2(0, -82), "ABSORBED", C_PERFECT, 28, "+2 CYCLES", Color("a0c8ff"))
		else:
			heroes[w].flash = 1.0
			pop(at(w) + Vector2(0, -82), "COUNTER", C_PERFECT, 30, "NO DAMAGE", C_GOOD)
			hurt_foe(f, w, 1.1 if G.gear("mirror") else .55, false, "COUNTER")

## What some attacks do on top, if nobody stops them.
func _effect(e: String, f: Dictionary, w: String) -> void:
	match e:
		"drain":
			if not G.gear("lockfile"):
				var n: int = mini(G.party[w].cyc, 3 + f.d.lv / 4)
				G.party[w].cyc -= n
				pop(at(w) + Vector2(0, -130), "-%d CYC" % n, Color("a0c8ff"), 24)
		"heal":
			var n := int(f.mhp * .06)
			f.hp = mini(f.mhp, f.hp + n)
			pop(at(f) + Vector2(0, -f.r - 14), "+%d" % n, Color("80ffb0"), 28)
		"lag":
			if not G.gear("lockfile") and order.has(w):
				order.erase(w)
				order.append(w)
				pop(at(w) + Vector2(0, -130), "LAG", Color("c0b0a0"), 24, "acts later")

# ------------------------------------------------------------------ lessons

## id: [title, what to know, one line to keep in view while trying it]. The dots in the panel (beats_of) say the rest.
const LESSONS := {
	"PING": ["PING", "Tap every time the ring closes. Miss, and it stops.", "Tap when the ring closes"],
	"BREAK": ["BREAK", "Three ticks, then one big tap.", "One, two, three, TAP"],
	"BLOCK": ["BLOCK", "Your turn to be hit. Same ring, same tap. Dead on time, and you hit back.", "Tap when the ring closes on you"],
	"HOLD": ["HOLD", "Press, and don't let go until the circle is full.", "Press and hold"],
	"FAKE": ["FAKES", "No ring, no tap. Wait for the real one.", "Wait for the ring"],
	"shield": ["SHIELDED", STATES.shield[3], "One, two, three, TAP"],
	"run": ["RUNNING", STATES.run[3], "Tap when the ring closes"],
	"crypt": ["ENCRYPTED", STATES.crypt[3], "Tap when the ring closes"],
	"charge": ["CHARGING", STATES.charge[3], "One, two, three, TAP"],
	"PROMPT": ["PROMPT", "One, then two quick ones. Every hit gives back a Cycle.", "One... two-three"],
	"GUESS": ["GUESS", "Stop the needle as far right as you dare.", "Tap when the needle is far right"],
	"pipe": ["PIPES", "Attack together, one tap a beat. It costs Cycles, the blue bar.", "One tap a beat, a big one at the end"],
	"patch": ["patch -p1", "Every tap mends you both.", "One tap a beat"],
	"fork": ["fork()", "Hits everybody. More taps, bigger finish.", "One tap a beat"],
	"loop": ["LOOPING", STATES.loop[3], "One... two-three"],
	"mutex": ["LOCKED", STATES.mutex[3], "One tap a beat"],
	"WATCH": ["WATCH", "A light hit that marks the target. After that, everything hurts it more.", "Tap when the ring closes"],
	"REASON": ["REASON", "Five taps, quicker and quicker. Then it hits everybody.", "Five taps, quicker and quicker"],
	"tee": ["trace | tee temp", "Hits one of them, mends both of you.", "One tap a beat"],
	"sudo": ["sudo !!", "Nothing stops it. Not even a shield.", "Four taps"],
	"race": ["trace & temp", "Three strikes, side by side.", "Three taps"],
	"kill": ["kill -9", "Four slow ticks, then the biggest hit there is.", "One, two, three, four, TAP"],
}

func _explain(title: String, text: String, skip := false, id := "") -> String:
	coach = [title, text, skip, id]
	coach_at = t
	menu = "coach"
	var r = await picked
	menu = ""
	return str(r)

func _guide(ids: Array) -> void:
	coaching = true
	var hp := foes.map(func(f): return f.hp)
	var sts := foes.map(func(f): return f.st)
	for f in foes:
		f.st = ""
	var was: Dictionary = G.party.duplicate(true)
	for id in ids:
		lesson = id
		if over:
			return
		await _explain(LESSONS[id][0], LESSONS[id][1], false, id)
		pace = 0
		var x = null
		if not id in ["BLOCK", "HOLD", "FAKE"]:
			# find it in the menu once, so the menu is familiar too
			actor = "temp" if id in ["PROMPT", "GUESS"] else "trace"
			only = id if id != "pipe" else "pipes"
			while menu != "" or x == null:
				menu = "cmd"
				if await picked != only:
					continue
				if only != "pipes":
					x = id
				else:
					menu = "pipes"
					var y = await picked
					if y is Array:
						x = y
				if x != null:
					menu = ""
			only = ""
		while not await _drill(id) and not over:
			note = "Almost! Again."
		note = ""
		set_banner("Got it! Now in time", 1.8)
		pace = 1
		for i in 4:
			if await _drill(id) or over:
				break
			note = "So close! Again." if i < 3 else ""
		note = ""
	lesson = ""
	coaching = false
	pace = 2
	mult = 1.0
	streak = 0
	stats = {"perfect": 0, "good": 0, "miss": 0}
	G.party = was
	for i in foes.size():
		foes[i].hp = hp[i]
		foes[i].st = sts[i]
		foes[i].open = 0

## Runs one move or one incoming attack; true if every tap was good.
func _drill(id: String) -> bool:
	slips = 0
	lesson = id
	var f: Dictionary = alive_foes()[0]
	var duo := alive_heroes().size() > 1
	match id:
		"BLOCK": await _foe_turn(f, ["unit test", "shot", .8, [[3, 0], [4, 1]]] if duo else ["unit test", "charge", 1.0, [[3, 0]]])
		"HOLD": await _foe_turn(f, ["load test", "beam", 1.0, [[3, 3, 1.5]]])
		"FAKE": await _foe_turn(f, ["flaky test", "drop", .9, [[2, -1], [4, 0]]])
		"shield", "run", "crypt", "charge":
			f.st = id
			actor = "trace"
			await until(beat + 1)
			await _do_move("BREAK" if id in ["shield", "charge"] else "PING", f)
			f.st = ""
			f.open = 0
			f.stun = 0
		"loop", "mutex":
			f.st = id
			actor = "temp"
			await until(beat + 1)
			if id == "loop":
				await _do_prompt(f)
			else:
				await _do_pipe(pipes()[0], f)
			f.st = ""
			f.open = 0
		"PING", "BREAK", "PROMPT", "GUESS", "WATCH", "REASON":
			actor = "temp" if id in ["PROMPT", "GUESS", "REASON"] else "trace"
			await _do_move(id, f)
		_:
			actor = "trace"
			await _do_pipe(pipes().filter(func(x): return x[0] == id)[0], f)
	actor = ""
	act = {}
	await until(beat + .6)
	for p in heroes:
		G.party[p].hp = G.party[p].mhp
		G.party[p].cyc = G.party[p].mcyc
	f.hp = f.mhp
	mult = 1.0
	return slips == 0

func drills() -> Array:
	var a := ["PING", "BREAK"]
	if G.has_temp:
		a = moves("trace").map(func(m): return m[0]) + moves("temp").map(func(m): return m[0])
		for x in pipes():
			a.append(x[0])
	return a + ["BLOCK", "HOLD", "FAKE", "shield", "run", "crypt", "charge"] + (["loop", "mutex"] if G.has_temp else [])

func _practice() -> void:
	pace = last_pace
	await until(beat + 1)
	while true:
		menu = "practice"
		var x = await picked
		if x is int:
			pace = x
			last_pace = x
			continue
		menu = ""
		if x == "done":
			break
		if not seen.has(x):
			seen[x] = true
			await _explain(LESSONS[x][0], LESSONS[x][1], false, x)
		note = ""
		note = "Clean. Every tap was good." if await _drill(x) else "Not quite. Try it again."
	over = true
	done.emit("practice")

# ------------------------------------------------------------------ winning

func _win() -> void:
	over = true
	set_banner("exit 0", 2)
	var got := Battle.worth(foes.map(func(f): return f.d), stats.miss == 0 and stats.perfect + stats.good > 1)
	var xp: int = got[0]
	var tok: int = got[1]
	var lv: int = G.party.trace.lv
	if G.testing: G.main.tally("fought", xp)
	G.tokens += tok
	var drop := ""
	if randf() < (.9 if is_boss else .22):
		drop = [["hotfix", "java"], ["hotfix", "java", "servicepack"], ["servicepack", "java", "rollback"], ["servicepack", "doublejava", "lts"], ["lts", "doublejava", "patchset"]][clampi(lv / 6, 0, 4)].pick_random()
		G.add_item(drop)
	await get_tree().create_timer(1.1).timeout
	Snd.music("")
	Snd.play("win", -3)
	for p in G.who():
		if G.party[p].hp <= 0:
			G.party[p].hp = 1
	var d: Dictionary = G.party.trace
	result = {"xp": xp, "tok": tok, "drop": drop, "t0": t, "bar": {"lv": int(d.lv), "xp": int(d.xp), "rang": int(d.lv)}}
	var ups := G.earn(xp)
	menu = "result"
	await picked
	for i in ups:
		roul = {"lv": int(d.lv) - ups + i + 1, "stat": "", "n": 0, "t0": t, "stop": -1.0}
		menu = "levelup"
		flash_a = .7
		Snd.play("fanfare", -3)
		roul.stat = await picked
		menu = "spin"
		await picked
		var s: String = roul.stat
		var n: int = roul.n * (2 if s == "mhp" else 1)
		for p in G.who():
			G.party[p][s] += n
			if s == "mhp": G.party[p].hp += n
			if s == "mcyc": G.party[p].cyc += n
		roul.stop = t
		Snd.play("coin")
		await get_tree().create_timer(1.4).timeout
	menu = ""
	done.emit("win")

# ------------------------------------------------------------------ input

func _tap(p: Vector2, finger := 0) -> void:
	holding = finger
	ripples.append({"p": p, "t": 0.0, "c": Color(.6, .7, .85)})
	if act.get("k", "") == "guess":
		if act.stop < 0 and beat > act.b0:
			act.stop = needle()
	else:
		press()

func _input(e: InputEvent) -> void:
	if not handles():
		return
	if e is InputEventScreenTouch:
		if e.pressed and menu == "":
			_tap(e.position, e.index)
			get_viewport().set_input_as_handled()
			return
		if not e.pressed and e.index == holding:
			holding = -1
			release_btn()
	super(e)

## The app goes to the background: a held button is let go, since its finger never comes up here.
func let_go() -> void:
	super()
	if holding >= 0:
		holding = -1
		release_btn()

func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_echo() or not e is InputEventKey or menu != "":
		return
	if e.keycode == KEY_SPACE:
		if e.pressed: _tap(view() * Vector2(.5, .8), 99)
		else: release_btn()

func tap_empty(p: Vector2) -> void:
	match menu:
		"target":
			for f in alive_foes():
				if p.distance_to(at(f)) < f.r + 46:
					choose(f)
					return
			choose("back")
		"coach":
			if t - coach_at > .45 and not coach[2]:
				choose("ok")
		"result":
			# the first tap fills the bars at once, the next one goes on
			if t - result.t0 < 2.1:
				result.t0 = t - 9.0
			else:
				choose("ok")
		"levelup":
			# a tap skips the party and brings the choice at once
			roul.t0 = minf(roul.t0, t - 1.3)
		"spin":
			choose("ok")
		"pipes", "items":
			choose("back")

func choose(v) -> void:
	if answered:
		return
	answered = true
	Snd.play("tick", -8)
	_answer.call_deferred(v)

## One answer per question: a second finger in the same instant must not answer the next one too.
func _answer(v) -> void:
	answered = false
	hits.clear()
	picked.emit(v)

# ------------------------------------------------------------------ motion

func _animate() -> void:
	for h in heroes.values():
		h.off = h.off.lerp(Vector2.ZERO, .18)
		h.sq = h.sq.lerp(Vector2.ONE, .2)
	for f in foes:
		f.off = f.off.lerp(Vector2.ZERO, .16)
	if act.get("k", "") == "break" and menu == "":
		var k := clampf(beat - act.b0 + 1, 0, 1)
		var spot: Vector2 = at(act.f) - home("trace") + Vector2(0, act.f.r + 78)
		var lunge := 0.0
		if act.ticks >= 4:
			lunge = 34.0
		heroes.trace.off = spot * smoothstep(0, 1, k) - Vector2(0, lunge - 14 * maxf(0, act.ticks - 1) * (1 if act.ticks < 4 else 0))
	if act.get("k", "") == "pipe" and act.id != "patch":
		var tgt: Vector2 = at(act.f) if act.f else Vector2(view().x * .5, view().y * .37)
		for s in act.seq:
			var k: float = beat - (act.b0 + s[1])
			if k > -.35 and k < .25:
				var ws: Array = heroes.keys() if s[0] == "both" else [s[0]]
				for w in ws:
					var p := 1 - absf(k) / .35
					heroes[w].off = (tgt - home(w)) * .72 * clampf(p, 0, 1)
	if not atk.is_empty() and atk.k == "charge":
		var f: Dictionary = atk.f
		var best := Vector2.ZERO
		for h in atk.hits:
			var k: float = beat - h.b
			if k > -1.0 and k < .5:
				var tp: Vector2 = home(h.who[0]) - home(f) - Vector2(0, f.r + 34)
				var reach := clampf(1 + k, 0, 1)
				reach = reach * reach * reach if k <= 0 else 1 - k * 1.4
				if h.feint:
					reach = minf(reach, .45) if k <= 0 else .45 - k
				best = tp * maxf(reach, 0)
		f.off = best if best != Vector2.ZERO else f.off

# ------------------------------------------------------------------ drawing

func _draw() -> void:
	begin()
	var v := view()
	_backdrop(v)
	var so := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake if G.settings.shake else Vector2.ZERO
	draw_set_transform(so)
	for f in foes:
		if f.fade > 0:
			_foe(f)
	for p in heroes:
		_hero(p)
	_effects(v)
	for c in cues:
		_cue(c)
	draw_set_transform(Vector2.ZERO)
	for p in parts:
		draw_rect(Rect2(p.p, Vector2(p.z, p.z)), Color(p.c, 1 - p.t / p.l))
	for p in pops:
		var k := 1 - .167 * minf(1, p.t * 9)
		var q := Vector2(p.p.x, p.y)
		var a := clampf((1 - p.t / POP) * 3, 0, 1)
		if p.tag != "":
			var tq := q - Vector2(0, p.z * .95)
			Art.text(self, G.disp, tq + Vector2(1.5, 1.5), p.tag, TAG, Color(0, 0, 0, a * .8), 1)
			Art.text(self, G.disp, tq, p.tag, TAG, Color(p.tc, a), 1)
		Art.swell(self, G.disp, q + Vector2(2, 2), p.s, int(p.z * 1.2), k, Color(0, 0, 0, a * .8))
		Art.swell(self, G.disp, q, p.s, int(p.z * 1.2), k, Color(p.c, a))
	_status(v)
	match menu:
		"cmd": _menu_cmd(v)
		"pipes": _menu_pipes(v)
		"items": _menu_items(v)
		"target":
			Art.text(self, G.disp, Vector2(v.x / 2, v.y - bot() - 130), "Tap a target", 36, Color.WHITE, 1)
			Art.text(self, G.font, Vector2(v.x / 2, v.y - bot() - 92), "or tap empty space to go back", 19, Color(1, 1, 1, .6), 1)
			for f in alive_foes():
				draw_arc(at(f), f.r + 22 + sin(t * 6) * 4, 0, TAU, 40, Color(1, 1, 1, .8), 2.5, true)
				var od := odds(aim, [f])
				var q := at(f) + Vector2(0, f.r + 92)
				draw_rect(Rect2(q.x - 72, q.y - 8, 144, 62), Color(.02, .03, .055, .9))
				Art.text(self, G.bold, q + Vector2(0, 16), od[0], fit(G.bold, od[0], 22, 134), C_GOOD if od[0] != "NO DAMAGE" else C_MISS, 1)
				Art.text(self, G.bold, q + Vector2(0, 43), od[1], fit(G.bold, od[1], 19, 134), C_MISS, 1)
		"result": _menu_result(v)
		"levelup", "spin": _menu_level(v)
		"coach": _menu_coach(v)
		"practice": _menu_practice(v)
	if menu == "":
		_timing(v)
	if tutor or first_duo or coaching:
		_tutor(v)
	if flash_a > 0:
		draw_rect(Rect2(Vector2.ZERO, v), Color(.75, .88, 1, flash_a * .8))

func _backdrop(v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, v), Color(.018, .024, .042))
	var pulse := pow(1 - fposmod(beat, 1.0), 3)
	var hz := top() + (v.y - top() - bot()) * .20
	Art.halo(self, Vector2(v.x / 2, hz), v.x * .9, Color(tint, .13))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(enc_id)
	var x := -20.0
	while x < v.x:
		var w := rng.randf_range(46, 120)
		var h := rng.randf_range(40, 170)
		draw_rect(Rect2(x, hz - h, w - 6, h), Color(.040, .053, .086))
		draw_line(Vector2(x, hz - h), Vector2(x + w - 6, hz - h), Color(tint, .32), 1.5)
		for i in int(w * h / 900):
			var q := Vector2(x + 6 + rng.randi_range(0, int(w - 20) / 9) * 9, hz - h + 9 + rng.randi_range(0, int(h - 14) / 11) * 11)
			draw_rect(Rect2(q, Vector2(4, 6)), Color(tint.lerp(Color(1, .8, .5), rng.randf()), .35))
		x += w
	draw_rect(Rect2(0, hz, v.x, v.y - hz), Color(.036, .048, .078))
	Art.halo(self, Vector2(v.x * .5, v.y * .62), 400, Color(Art.BLUE, .13))
	Art.halo(self, Vector2(v.x * .5, v.y * .36), 420, Color(tint, .13))
	draw_line(Vector2(0, hz), Vector2(v.x, hz), Color(tint, .55), 2)
	for i in 25:
		var k := (i - 12) / 12.0
		draw_line(Vector2(v.x / 2 + k * v.x * .55, hz), Vector2(v.x / 2 + k * v.x * 2.6, v.y), Color(tint, .18), 1.5)
	for i in 9:
		var k := pow((i + fposmod(beat * .25, 1.0)) / 9.0, 2.2)
		draw_line(Vector2(0, hz + k * (v.y - hz)), Vector2(v.x, hz + k * (v.y - hz)), Color(tint, .10 + .13 * k + pulse * .06), 1.5)
	draw_rect(Rect2(0, v.y - 270 - bot(), v.x, 270 + bot()), Color(0, 0, 0, .30))

func _hero(p: String) -> void:
	var h: Dictionary = heroes[p]
	var lk: Dictionary = Data.LOOK[G.party[p].name]
	var pos := at(p)
	if G.party[p].hp <= 0:
		Art.actor(self, pos + Vector2(0, 14), lk, 40, 0, {"rot": 1.3, "dim": .35, "hurt": 2})
		return
	if actor == p:
		draw_arc(pos + Vector2(0, 44), 66, 0, TAU, 40, Color(lk.col, .5 + .3 * sin(t * 5)), 2.5, true)
	var bob := sin(beat * PI) * 3
	var j := Vector2(randf_range(-6, 6), 0) if h.hurt > .4 else Vector2.ZERO
	Art.actor(self, pos + Vector2(0, bob) + j, lk, 60, t, {"scale": h.sq, "flash": h.flash * .7, "hurt": G.hurt(p)})
	for x in fx:
		if x.p != p:
			continue
		var k: float = x.t / .5
		match x.k:
			"block":
				# a shield, up between them and the enemy
				for i in 2:
					draw_arc(pos, 70 + i * 11, -PI * .85, -PI * .15, 30, Color(C_GOOD, 1 - k), 7 - i * 3, true)
			"counter":
				draw_arc(pos, 56 + 70 * sqrt(k), 0, TAU, 48, Color(C_PERFECT, 1 - k), 8 * (1 - k) + 1, true)
				draw_arc(pos, 66, 0, TAU, 48, Color(1, 1, 1, .9 * (1 - k)), 4, true)
			"hit":
				for i in 4:
					var d := Vector2.from_angle(PI / 4 + i * PI / 2)
					draw_line(pos + d * (34 + 30 * k), pos + d * (78 + 30 * k), Color("ff5060", 1 - k), 7, true)

func _foe(f: Dictionary) -> void:
	var pos := at(f)
	var lk: Dictionary = f.d.look.duplicate()
	lk.col = Color(lk.col, f.fade)
	var st := state_of(f) if f.alive else ""
	var float_y := 0.0
	if st == "run":
		# never quite where you just looked
		float_y = -12.0 + sin(t * 3 + f.slot) * 6
		var dash := Vector2(sin(t * 7 + f.slot) * f.r * .45, float_y)
		for i in 3:
			Art.actor(self, pos + dash * Vector2(1 - (i + 1) * .75, 1), lk, f.r, t, {"dim": .75 - i * .2, "shadow": false})
		pos.x += dash.x
	elif st == "charge":
		pos += Vector2(randf_range(-2, 2), randf_range(-2, 2))
		Art.halo(self, pos, f.r * (2.6 + .5 * sin(t * 9)), Color(STATES.charge[1], .55))
	var fl: float = f.flash * .8
	if f.tell != "" and beat < atk.get("b0", 0) + 1.2:
		var tc: Color = Color.WHITE if f.tell == "both" else Data.LOOK[G.party[f.tell].name].col
		Art.halo(self, pos, f.r * 3.6, Color(tc, .5 + .3 * sin(t * 20)))
		draw_arc(pos + Vector2(0, float_y), f.r + 16, 0, TAU, 40, Color(tc, .9), 4, true)
	Art.actor(self, pos + Vector2(0, float_y), lk, f.r, t, {"flash": fl, "rot": sin(beat * PI) * .05 + (1 - f.fade) * 2})
	_draw_state(f, st, pos + Vector2(0, float_y))
	if f.mark > 0 and f.alive:
		var wc := Color("9fe0ff")
		for i in 4:
			var d := Vector2.from_angle(PI / 4 + i * PI / 2)
			var e: Vector2 = pos + d * (f.r + 34)
			draw_line(e, e - Vector2(signf(d.x) * 18, 0), wc, 3)
			draw_line(e, e - Vector2(0, signf(d.y) * 18), wc, 3)
	pos = at(f)
	if f.alive:
		var w := maxf(70, f.r * 1.9)
		var q := pos + Vector2(-w / 2, f.r + 20)
		draw_rect(Rect2(q, Vector2(w, 7)), Color(1, 1, 1, .12))
		draw_rect(Rect2(q, Vector2(w * f.hp / f.mhp, 7)), Color("ff5f6f"))
		Art.text(self, G.bold, pos + Vector2(0, f.r + 48), "%d/%d" % [f.hp, f.mhp] if not practice else "cannot break", 18, Color("ffb0b8"), 1)
		if st != "":
			Art.text(self, G.disp, pos + Vector2(0, f.r + 74), STATES[st][0], 23, STATES[st][1], 1)
		if menu in ["cmd", "target"] or rounds == 0 and menu == "":
			var nm := title_of(f)
			var ls := "Lv %d" % f.d.lv
			var nw := G.font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
			var lw := G.bold.get_string_size(ls, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x if f.d.lv > 0 else 0.0
			var q2 := pos + Vector2(0, -f.r - 34)
			q2.x = clampf(q2.x, (nw + lw) / 2 + 22, view().x - (nw + lw) / 2 - 22)
			draw_rect(Rect2(q2.x - (nw + lw) / 2 - 14, q2.y - 21, nw + lw + 28, 30), Color(.02, .03, .055, .75))
			Art.text(self, G.font, q2 - Vector2((nw + lw) / 2 + 5, 0), nm, 19, Color(1, 1, 1, .9))
			if lw > 0:
				Art.text(self, G.bold, q2 + Vector2((nw - lw) / 2 + 5, 0), ls, 21, Data.level_color(f.d.lv))
	if bub_t > 0 and bub_foe == f:
		# long lines go on below: a phone is narrow
		var tw := minf(G.font.get_string_size(bub_say, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 2, minf(520, view().x - 72))
		var th := G.font.get_multiline_string_size(bub_say, HORIZONTAL_ALIGNMENT_LEFT, tw, 19).y
		var r := Rect2(pos.x - tw / 2 - 16, pos.y - f.r - 55 - th, tw + 32, th + 19)
		r.position.x = clampf(r.position.x, 12, maxf(12, view().x - r.size.x - 12))
		Art.panel(self, r, f.d.look.col)
		para(r.position + Vector2(16, 8), bub_say, tw, 19, Color.WHITE)

## The four ticks of BREAK go over anything written above the enemy, and stay up there once they had to move.
func _dots_y(f: Dictionary) -> float:
	var y: float = at(f).y - f.r - 44
	if rounds == 0:
		y = minf(y, at(f).y - f.r - 82)       # its name
	if bub_t > 0 and bub_foe == f:
		y = minf(y, at(f).y - f.r - 104)
	for p in pops:
		if absf(p.p.x - at(f).x) < p.w / 2 + 64 and p.y < at(f).y + f.r and p.y - p.h - 20 < y + 20 and p.y > y - 20:
			y = minf(y, p.y - p.h - 24)
	act.dots = minf(act.get("dots", y), y)
	return maxf(act.dots, top() + 96)

## Two of a kind get numbers, here and in the turn order.
func title_of(f: Dictionary) -> String:
	return f.d.name + (" %d" % f.no if foes.filter(func(x): return x.n == f.n).size() > 1 else "")

func _draw_state(f: Dictionary, st: String, pos: Vector2) -> void:
	if st == "":
		return
	var c: Color = STATES[st][1]
	var rr: float = f.r + 16
	match st:
		"shield":
			for i in 6:
				var a := -PI / 2 + i * TAU / 6 + t * .4
				draw_arc(pos, rr, a + .07, a + TAU / 6 - .07, 10, Color(c, .9), 6, true)
			draw_circle(pos, rr, Color(c, .10))
		"crypt":
			# it is in there somewhere
			draw_circle(pos, rr, Color(.03, .02, .07, .72))
			for i in 9:
				var a := i * TAU / 9 + t * (.5 if i % 2 else -.35)
				var q := pos + Vector2.from_angle(a) * rr * (.45 + .4 * (i % 3) / 2.0)
				Art.text(self, G.bold, q + Vector2(0, 7), "0123456789abcdef"[(int(t * 6) + i * 5) % 16], 20, Color(c, .95), 1)
			draw_arc(pos, rr, 0, TAU, 40, Color(c, .8), 2.5, true)
		"charge":
			for i in 3:
				var k := fposmod(t * .9 + i / 3.0, 1.0)
				draw_arc(pos, rr + 60 * (1 - k), 0, TAU, 40, Color(c, k * .9), 3, true)
		"loop":
			for i in 2:
				var a := t * 3 + i * PI
				draw_arc(pos, rr + 4, a, a + 2.4, 24, Color(c, .9), 5, true)
				var e := pos + Vector2.from_angle(a + 2.4) * (rr + 4)
				var d := Vector2.from_angle(a + 2.4 + PI / 2)
				draw_colored_polygon(PackedVector2Array([e + d * 14, e + d.orthogonal() * 10, e - d.orthogonal() * 10]), c)
		"mutex":
			draw_circle(pos, rr, Color(c, .08))
			for s in [-1.0, 1.0]:
				draw_rect(Rect2(pos.x + s * rr - 13, pos.y - 6, 26, 24), Color(.06, .03, .07))
				draw_rect(Rect2(pos.x + s * rr - 13, pos.y - 6, 26, 24), c, false, 3)
				draw_arc(pos + Vector2(s * rr, -6), 9, PI, TAU, 14, c, 3, true)
			draw_arc(pos, rr, .4, PI - .4, 24, Color(c, .8), 4, true)
			draw_arc(pos, rr, PI + .4, TAU - .4, 24, Color(c, .8), 4, true)
		"open":
			for i in 10:
				var a := i * TAU / 10 + t * .8
				draw_arc(pos, rr, a, a + .3, 5, Color(c, .8), 3, true)

func _effects(v: Vector2) -> void:
	var blue := Art.BLUE
	if act.get("k", "") == "ping" and beat >= act.b0 and beat < act.b1 + .3:
		var k: float = clampf((beat - act.b0) / (act.b1 - act.b0), 0, 1)
		var a := at("trace")
		var b := at(act.f)
		if act.back:
			var q := a
			a = b
			b = q
		if act.has("echo"):
			draw_arc(b, 20 + 70 * sin(k * PI), 0, TAU, 40, Color(blue, .8), 3, true)
		else:
			var d := a.distance_to(b) * k
			var ang := (b - a).angle()
			for i in 3:
				if d - i * 16 > 10:
					draw_arc(a, d - i * 16, ang - .42, ang + .42, 30, Color(blue, .85 - i * .27), 5 - i, true)
	if act.get("k", "") == "break":
		var p := Vector2(at(act.f).x, _dots_y(act.f))
		for i in 4:
			var on: bool = i < act.ticks
			var q := p + Vector2((i - 1.5) * 30, 0)
			draw_circle(q, 9 if i < 3 else 12, Color("ff4a5f") if on else Color(.25, .1, .13))
			draw_arc(q, 13 if i < 3 else 17, 0, TAU, 20, Color("ff4a5f", .7), 2, true)
	if act.get("k", "") == "prompt":
		for s in act.seq:
			var k: float = 1 - (s - beat) / 1.2
			if k > 0 and k < 1:
				var q := at("temp").lerp(at(act.f), k) + Vector2(0, -60 * sin(k * PI))
				Art.halo(self, q, 40, Color(Art.AMBER, .5))
				Art.text(self, G.bold, q + Vector2(0, 9), "tok", 22, Art.AMBER, 1)
	if act.get("k", "") == "watch" and beat >= act.b0:
		var k: float = clampf((beat - act.b0) / 2.5, 0, 1)
		var q := at(act.f)
		var rr: float = act.f.r + 150 - 116 * k
		for i in 4:
			var d := Vector2.from_angle(PI / 4 + i * PI / 2)
			draw_line(q + d * rr, q + d * rr - Vector2(signf(d.x) * 26, 0), Color("9fe0ff"), 4)
			draw_line(q + d * rr, q + d * rr - Vector2(0, signf(d.y) * 26), Color("9fe0ff"), 4)
	if act.get("k", "") == "reason":
		var q := at("temp") + Vector2(-60, -120)
		for i in 5:
			var on: bool = i < act.ok
			draw_circle(q + Vector2(i * 30, 0), 9, Art.AMBER if on else Color(.25, .18, .08))
			draw_arc(q + Vector2(i * 30, 0), 13, 0, TAU, 20, Color(Art.AMBER, .7), 2, true)
			if i > 0:
				draw_line(q + Vector2(i * 30 - 17, 0), q + Vector2(i * 30 - 13, 0), Art.AMBER, 2)
	if act.get("k", "") == "guess":
		var q := at("temp") + Vector2(0, -108)
		var val: float = act.stop if act.stop >= 0 else (needle() if beat >= act.b0 else 0.0)
		draw_arc(q, 62, PI, TAU, 30, Color(1, 1, 1, .2), 12, true)
		draw_arc(q, 62, TAU - .32, TAU, 8, Color("ffe27a"), 12, true)
		draw_arc(q, 62, PI, PI + PI * val, 30, Color(Art.AMBER, .7), 12, true)
		draw_line(q, q + Vector2.from_angle(PI + PI * val) * 58, Color.WHITE, 4, true)
		Art.text(self, G.bold, q + Vector2(0, 26), "confidence %d%%" % int(80 + val * 19.9), 17, Color.WHITE, 1)
	if act.get("k", "") == "pipe":
		draw_line(home("trace"), home("temp") if heroes.has("temp") else home("trace"), Color(1, 1, 1, .25), 6)
		if act.id == "fork":
			for f in alive_foes():
				draw_arc(at(f), f.r + 30 - 20 * fposmod(beat, 1), 0, TAU, 30, Color("a0ffd0", .5), 3, true)
	if atk.is_empty():
		return
	var f: Dictionary = atk.f
	var c: Color = f.d.look.col
	for h in atk.hits:
		var k: float = beat - h.b
		for w in h.who:
			if h.cue[w].res == "off":
				continue
			var tp := home(w)
			match atk.k:
				"shot":
					if k > -1.3 and k < 0:
						var u := 1 + k / 1.3
						if h.feint and u > .55:
							burst(at(f).lerp(tp, .55), c, 1)
							continue
						var q := at(f).lerp(tp, u) + Vector2(0, -40 * sin(u * PI))
						Art.halo(self, q, 46, Color(c, .6))
						draw_set_transform(q, t * 9)
						draw_rect(Rect2(-9, -9, 18, 18), c.lerp(Color.WHITE, .5))
						draw_set_transform(Vector2.ZERO)
				"drop":
					if k > -1.6 and k < .12:
						var u := clampf(1 + k / 1.6, 0, 1)
						if h.feint: u = minf(u, .55)
						draw_circle(tp + Vector2(0, 34), 40 * u, Color(c, .22))
						var q := tp + Vector2(0, -380 * (1 - u * u) - 12)
						if h.feint and k > -.3:
							continue
						draw_rect(Rect2(q - Vector2(34, 24), Vector2(68, 48)), Color(.06, .06, .10))
						draw_rect(Rect2(q - Vector2(34, 24), Vector2(68, 48)), c, false, 3)
						draw_line(q + Vector2(-34, -12), q + Vector2(34, -12), c, 3)
				"wave":
					if k > -1.6 and k < .4 and w == h.who[0]:
						var u := 1 + k / 1.6
						if h.feint and u > .6:
							continue
						var hy := lerpf(at(f).y, home("trace").y, u)
						for i in 5:
							draw_line(Vector2(20, hy - i * 13 + 16), Vector2(v.x - 20, hy - i * 13 - 16), Color(c, .8 - i * .15), 6 - i)
				"beam":
					var a := at(f)
					if k > -2 and k < 0:
						draw_line(a, tp, Color(c, .25 + .25 * sin(t * 30)), 2)
					elif k >= 0 and k < h.len:
						draw_line(a, tp, Color(c, .25), 44)
						draw_line(a, tp, Color(c.lerp(Color.WHITE, .5), .85), 14 + 6 * sin(t * 40))

func _cue(c: Dictionary) -> void:
	if c.feint or not G.settings.cues:
		return
	var p: Vector2 = at(c.at)
	if c.atk:
		p = home(c.who)
	var k: float = c.b - beat
	var col: Color = Data.LOOK[G.party[c.who].name].col.lerp(Color.WHITE, .25)
	if k < 1.5 and k > -.4:
		var kk := maxf(k, 0)
		var r0 := 58.0
		draw_arc(p, r0, 0, TAU, 40, Color(col, .55), 3, true)
		draw_arc(p, r0 + kk * 74, 0, TAU, 48, Color(col, clampf(1.5 - k, 0, 1)), 4.5, true)
	if c.len > 0 and k <= 0:
		var u: float = clampf((beat - c.b) / c.len, 0, 1)
		draw_arc(p, 70, -PI / 2, -PI / 2 + TAU * u, 48, Color.WHITE, 8, true)
		Art.text(self, G.disp, p + Vector2(0, -88), "HOLD", 30, Color.WHITE, 1)
	elif c.len > 0 and k < 1.5:
		Art.text(self, G.disp, p + Vector2(0, -88), "HOLD", 30, Color(1, 1, 1, .7), 1)

func _tutor(v: Vector2) -> void:
	var s := ""
	if menu in ["coach", "practice", "result", "levelup", "spin"] or over:
		return
	if only != "":
		s = "Tap %s" % ("PIPES" if only == "pipes" and menu == "cmd" else ("the pipe" if only == "pipes" else only))
	elif coaching and lesson != "":
		s = note if note != "" and act.is_empty() and atk.is_empty() else LESSONS[lesson][2]
	elif not atk.is_empty():
		s = LESSONS.BLOCK[2]
	elif act.has("k"):
		s = LESSONS[act.id if act.k == "pipe" else act.k.to_upper()][2]
	if s == "":
		return
	var w := v.x - 48
	var h := G.bold.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_CENTER, w - 40, 26).y
	var r := Rect2(24, top() + 140, w, h + 24)
	draw_rect(r, Color(.03, .05, .09, .9))
	draw_rect(r, Color(Art.BLUE, .55), false, 1.5)
	draw_multiline_string(G.bold, r.position + Vector2(20, 34), s, HORIZONTAL_ALIGNMENT_CENTER, w - 40, 26, -1, Color(.86, .94, 1))

## The dots of a move, spaced as they fall, centred on p.
func pips(p: Vector2, id: String, step: float, z: float, c: Color) -> void:
	var a := beats_of(id)
	if a.is_empty():
		if id == "GUESS":
			# not a rhythm but a gamble
			draw_rect(Rect2(p.x - step * 2, p.y - z * .5, step * 4, z), Color(c, .3))
			draw_rect(Rect2(p.x + step * 1.4, p.y - z * .5, step * .6, z), Color("ffe27a"))
		return
	var x0: float = p.x - a[-1][0] * step / 2
	for d in a:
		_pip(Vector2(x0 + d[0] * step, p.y), d[1], z, c)

func _pip(q: Vector2, kind: int, z: float, c: Color) -> void:
	match kind:
		0: draw_arc(q, z * .6, 0, TAU, 16, Color(c, .55), maxf(1.5, z * .2), true)
		1: draw_circle(q, z, c)
		2: draw_circle(q, z * 1.7, c)
		3:
			draw_circle(q, z, c)
			draw_line(q, q + Vector2(z * 6, 0), Color(c, .6), z)
		-1:
			for s in [-1, 1]:
				draw_line(q + Vector2(-z, -z * s), q + Vector2(z, z * s), Color(c, .5), maxf(1.5, z * .3), true)

## The move plays itself in the panel, over and over: rings close, dots light up when it is time to tap.
func _demo(r: Rect2, id: String) -> void:
	var c: Color = Art.AMBER if id in ["PROMPT", "GUESS", "REASON", "loop"] else (C_GOOD if id in ["BLOCK", "HOLD", "FAKE"] else (Color("c8a0ff") if SEQ.has(id) or id == "mutex" else Art.BLUE))
	c = c.lerp(Color.WHITE, .2)
	draw_rect(r, Color(1, 1, 1, .04))
	var mid := r.get_center()
	var a := beats_of(id)
	if a.is_empty():
		var u := .5 - .5 * cos((t - coach_at) * 2.6)
		var bar := Rect2(r.position.x + 60, mid.y - 9, r.size.x - 120, 18)
		draw_rect(bar, Color(c, .25))
		draw_rect(Rect2(bar.end.x - bar.size.x * .14, bar.position.y, bar.size.x * .14, 18), Color("ffe27a"))
		draw_rect(Rect2(bar.position.x + bar.size.x * u - 4, bar.position.y - 16, 8, 50), Color.WHITE)
		if u > .88:
			Art.text(self, G.disp, Vector2(bar.end.x - bar.size.x * .07, bar.position.y - 22), "TAP", 26, Color("ffe27a"), 1)
		return
	var most: float = a[-1][0]
	var step := minf(120, (r.size.x - 150) / maxf(1, most))
	var now := fposmod((t - coach_at) * 1.9, most + 3.2) - 1.4
	var x0 := mid.x - most * step / 2 - (40 if id == "HOLD" else 0)
	for d in a:
		var q := Vector2(x0 + d[0] * step, mid.y + 12)
		var k: float = d[0] - now
		var hit := k <= 0 and now < most + 1.4
		var z := 13.0
		_pip(q, d[1], z, Color(c, 1.0 if hit else .38))
		if d[1] > 0 and k > 0 and k < 1:
			draw_arc(q, z * (1.7 if d[1] == 2 else 1.0) + 5 + 38 * k, 0, TAU, 40, Color(c, 1 - k * .7), 3.5, true)
		if d[1] > 0 and hit and k > -.42:
			Art.halo(self, q, 90, Color(c, .7))
			Art.text(self, G.disp, q + Vector2(0, -34), "HOLD" if d[1] == 3 else "TAP", 26 if d[1] < 2 else 34, Color.WHITE, 1)
		if d[1] == 3 and now > d[0]:
			draw_arc(q, 30, -PI / 2, -PI / 2 + TAU * clampf(now - d[0], 0, 1), 40, Color.WHITE, 5, true)

func _menu_coach(v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, v), Color(.008, .012, .024, .62))
	var w := v.x - 48
	var id: String = coach[3]
	var show := 132.0 if id != "" and (LESSONS.has(id) or STATES.has(id)) and id != "open" else 0.0
	var th := G.font.get_multiline_string_size(coach[1], HORIZONTAL_ALIGNMENT_LEFT, w - 56, 26).y
	var h := th + 178.0 + show
	var r := Rect2(24, v.y - bot() - h - 24, w, h)
	var tone: Color = STATES[id][1] if STATES.has(id) else Art.BLUE
	Art.panel(self, r, tone, Color(.03, .045, .08, .98))
	Art.text(self, G.disp, r.position + Vector2(28, 56), coach[0], 40, Color.WHITE if tone == Art.BLUE else tone.lerp(Color.WHITE, .3))
	var g := gist({"shield": "BREAK", "charge": "BREAK", "run": "PING", "crypt": "PING", "loop": "PROMPT", "mutex": "pipe"}.get(id, id))
	if STATES.has(id) and show > 0:
		g = {"shield": "BREAK", "charge": "BREAK", "run": "PING", "crypt": "PING", "loop": "PROMPT", "mutex": "PIPES"}[id]
		g = "use " + g
	Art.text(self, G.disp, Vector2(r.end.x - 28 - G.disp.get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x, r.position.y + 54), g, 30, Color("ffe27a"))
	if show > 0:
		_demo(Rect2(r.position + Vector2(20, 76), Vector2(w - 40, show - 14)), id)
	para(r.position + Vector2(28, 76 + show), coach[1], w - 56, 26, Color(.86, .93, 1))
	var bh := 62.0
	var y := r.end.y - bh - 14
	if coach[2]:
		btn(Rect2(r.position.x + 14, y, w * .62 - 20, bh), "Show me", choose.bind("ok"), Art.BLUE, 24)
		btn(Rect2(r.position.x + w * .62 + 2, y, w * .38 - 16, bh), "Skip", choose.bind("skip"), Color("90a0b8"), 22)
	else:
		btn(Rect2(r.position.x + 14, y, w - 28, bh), "Go on", func(): tap_empty(Vector2.ZERO), Art.BLUE, 24)

func _menu_practice(v: Vector2) -> void:
	draw_rect(Rect2(0, top() + 100, v.x, v.y), Color(.008, .012, .024, .55))
	var ids := drills()
	var rows := int(ceil(ids.size() / 2.0))
	var w := v.x - 32
	var h := 78.0 if rows < 7 else 64.0
	var foot := v.y - bot() - 86
	var y := foot - 14 - rows * (h + 10)
	draw_rect(Rect2(0, y - 220, v.x, v.y), Color(.014, .02, .036, .93))
	draw_line(Vector2(0, y - 220), Vector2(v.x, y - 220), Color(Art.BLUE, .5), 2)
	btn(Rect2(16, foot, w, 74), "Done", choose.bind("done"), Color("ff7080"), 24)
	for i in ids.size():
		var id: String = ids[i]
		var c: Color = Art.BLUE
		if id in ["PROMPT", "GUESS", "REASON"]: c = Art.AMBER
		elif id in ["BLOCK", "HOLD", "FAKE"]: c = C_GOOD
		elif STATES.has(id): c = STATES[id][1]
		elif not id in ["PING", "BREAK", "WATCH"]: c = Color("c8a0ff")
		var nm: String = "trace | temp" if id == "pipe" else ("vs " + LESSONS[id][0] if STATES.has(id) else LESSONS[id][0])
		btn(Rect2(16 + (i % 2) * (w + 10) / 2, y + int(i / 2) * (h + 10), (w - 10) / 2, h), nm, choose.bind(id), c, 24)
	y -= 84
	for i in 3:
		btn(Rect2(16 + i * (w + 10) / 3, y, (w + 10) / 3 - 10, 66), ["Stops for you", "Slow", "Full speed"][i], choose.bind(i), Art.BLUE if pace == i else Color("5a6a88"), 19)
	Art.text(self, G.disp, Vector2(18, y - 84), "Combat practice", 38, Color.WHITE)
	var sub := note if note != "" else "Nothing here counts: no XP, and nothing is used up."
	Art.text(self, G.font, Vector2(18, y - 50), sub, fit(G.font, sub, 20, w), C_GOOD if note.begins_with("Clean") else Color(1, 1, 1, .75))
	Art.text(self, G.font, Vector2(18, y - 14), "Pick a speed, then a move.", 17, Color(1, 1, 1, .5))

## The foot of the screen during a move: whose moment is next, and how the last tap went.
## It is only for reading. Taps count wherever they land.
func _timing(v: Vector2) -> void:
	var y0 := v.y - bot() - 262
	var cx := v.x / 2
	var next = null
	for c in cues:
		if c.res == "" and (next == null or c.b < next.b):
			next = c
	var word := ""
	var col := Color.WHITE
	var near := 0.0
	if act.get("k", "") == "guess" and act.stop < 0 and beat >= act.b0:
		word = "TAP TO STOP"
		col = Art.AMBER
		near = needle()
	elif next != null:
		var both := cues.filter(func(c): return c.res == "" and absf(c.b - next.b) < .05).size() > 1
		col = Color.WHITE if both else Data.LOOK[G.party[next.who].name].col
		near = 0.0 if next.feint else clampf(1 - absf(next.b - beat) * 1.6, 0, 1)
		word = "TAP" if not next.atk else "BLOCK"
		if next.len > 0:
			word = "HOLD" if next.from < 0 else "KEEP HOLDING"
	if not combo.is_empty() and (not cues.is_empty() or act.get("k", "") == "ping" or act.get("k", "") == "break"):
		# one dot for every hit: what is still to come, and how the others went
		var n: int = combo.bs.size()
		for i in n:
			var q := Vector2(cx + (i - (n - 1) / 2.0) * 34, y0 + 14)
			var big: float = 13.0 if combo.big and i == n - 1 else 9.0
			if combo.res.has(i):
				draw_circle(q, big, {"perfect": C_PERFECT, "good": C_GOOD}.get(combo.res[i], C_MISS))
			else:
				draw_arc(q, big, 0, TAU, 24, Color(1, 1, 1, .75), 2.5, true)
	if word != "":
		if near > 0:
			Art.halo(self, Vector2(cx, y0 + 62), 200 + 160 * near, Color(col, .28 * near))
		var sz := 54 + 14 * near
		if frozen:
			word = "TAP NOW" if word == "TAP" else word
			sz = 66 + 5 * sin(t * 8)
			for i in 2:
				var k := fposmod(t * .9 + i * .5, 1.0)
				draw_arc(Vector2(cx, y0 + 62), 60 + 210 * k, 0, TAU, 60, Color(col, .5 * (1 - k)), 3, true)
		Art.swell(self, G.disp, Vector2(cx, y0 + 80), word, 68, sz / 68, col.lerp(Color.WHITE, .3 + .5 * near))
		if G.party.trace.lv < 3 or coaching:
			Art.text(self, G.font, Vector2(cx, y0 + 108), "anywhere on the screen", 17, Color(1, 1, 1, .4), 1)
	for x in ripples:
		var k: float = x.t / .5
		draw_circle(x.p, 30, Color(x.c, .35 * (1 - k)))
		draw_arc(x.p, 34 + 60 * sqrt(k), 0, TAU, 40, Color(x.c, 1 - k), 6 * (1 - k) + 1, true)
	if verdict.is_empty():
		return
	var a := clampf((.9 - verdict.t) * 5, 0, 1)
	var c: Color = verdict.c
	# the edges of the screen light up too, so it reads without looking down
	var e := clampf(1 - verdict.t / .45, 0, 1)
	for i in 7:
		draw_rect(Rect2(Vector2.ONE * (i * 5 + 2), v - Vector2.ONE * (i * 10 + 4)), Color(c, e * (.75 - i * .1)), false, 5)
	var big := 60 + int(16 * maxf(0, 1 - verdict.t * 8))
	draw_rect(Rect2(cx - 250, y0 + 122, 500, 74), Color(.02, .03, .05, .7 * a))
	Art.text(self, G.disp, Vector2(cx, y0 + 180), verdict.w, big, Color(c, a), 1)
	if verdict.off == null:
		return
	# where the tap fell: early on the left, late on the right
	var by := y0 + 222
	var bw := 210.0
	var px := func(sec: float) -> float: return cx + clampf(sec / .30, -1, 1) * bw
	draw_rect(Rect2(cx - bw, by - 5, bw * 2, 10), Color(C_MISS, .28 * a))
	draw_rect(Rect2(px.call(-window(GOOD)), by - 5, px.call(window(GOOD)) - px.call(-window(GOOD)), 10), Color(.16, .32, .17, a))
	draw_rect(Rect2(px.call(-window(PERFECT)), by - 5, px.call(window(PERFECT)) - px.call(-window(PERFECT)), 10), Color(C_PERFECT, .75 * a))
	Art.text(self, G.font, Vector2(cx - bw - 40, by + 6), "early", 17, Color(1, 1, 1, .6 * a), 1)
	Art.text(self, G.font, Vector2(cx + bw + 34, by + 6), "late", 17, Color(1, 1, 1, .6 * a), 1)
	var mx: float = px.call(verdict.off)
	draw_rect(Rect2(mx - 3, by - 17, 6, 34), Color(1, 1, 1, a))

func _status(v: Vector2) -> void:
	var tp := top() + 14
	# each partner's card sits under them, above their button
	var cy := home("trace").y + 112
	var w := (v.x - 48) / 2
	for p in heroes:
		var d: Dictionary = G.party[p]
		var c: Color = Data.LOOK[d.name].col
		var hurt := G.hurt(p)
		var r := Rect2(16 if p == "trace" else 32 + w, cy, w, 96)
		Art.panel(self, r, c, Color(.02, .03, .055, .88), 8)
		Art.text(self, G.disp, r.position + Vector2(16, 31), "%s  %d" % [d.name, d.lv], 21, c.lerp(Color.WHITE, .4))
		for i in 2:
			var now: int = d.cyc if i else d.hp
			var most: int = d.mcyc if i else d.mhp
			var bc := Color("7fb0ff") if i else Art.hp_col(hurt)
			var y := r.position.y + 56 + i * 26
			var bx := r.position.x + 62
			var bw := w - 62 - (90 if most < 100 else 112)
			Art.text(self, G.bold, Vector2(r.position.x + 16, y), "CYC" if i else "HP", 18, bc)
			draw_rect(Rect2(bx, y - 11, bw, 9), Color(1, 1, 1, .10))
			draw_rect(Rect2(bx, y - 11, bw * now / most, 9), bc)
			var hs := "%d/%d" % [now, most]
			Art.text(self, G.bold, Vector2(r.end.x - 14 - G.bold.get_string_size(hs, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x, y), hs, 19, Color.WHITE if i or hurt == 0 else Art.hp_col(hurt))
	# everybody still standing, in the order they will act
	Art.text(self, G.font, Vector2(20, tp + 14), "turn order", 16, Color(1, 1, 1, .6))
	for i in order.size():
		var o = order[i]
		var foe := not (o is String)
		var key: String = o.id if foe else o
		var want := 42.0 + i * 54 + (8 if i > 0 else 0)
		var x: float = lerpf(line.get(key, want), want, .16)
		line[key] = x
		# going to the back means passing under the others
		var q := Vector2(x, tp + 48 + 26 * clampf((want - x) / 90, 0, 1))
		var lk: Dictionary = o.d.look if foe else Data.LOOK[G.party[o].name]
		var now := i == 0 and absf(want - x) < 20
		if now:
			draw_circle(q, 27, Color(lk.col, .22))
			draw_arc(q, 27, 0, TAU, 36, Color.WHITE, 2.5, true)
		Art.neon(self, Art.closed(Transform2D(0, q) * Art.shape(lk.shape, 16 if now else 13)), Color(lk.col, 1.0 if now else .85), 2, .6)
		if foe and foes.filter(func(f): return f.n == o.n).size() > 1:
			Art.text(self, G.bold, q + Vector2(0, 6), str(o.no), 16, Color.WHITE, 1)
		draw_rect(Rect2(q.x - 13, q.y + 21 if not now else q.y + 32, 26, 3), Color("ff5f6f") if foe else Art.BLUE)
	if mult > 1.01:
		var cx := v.x - 110
		Art.text(self, G.disp, Vector2(cx, tp + 34), "CLOCK x%.2f" % mult, 25, Color("9ff0ff"), 1)
		draw_rect(Rect2(cx - 80, tp + 46, 160, 5), Color(1, 1, 1, .12))
		draw_rect(Rect2(cx - 80, tp + 46, 160 * (mult - 1) / .6, 5), Color("9ff0ff"))
	if banner_t > 0 and banner != "":
		var a := clampf(banner_t * 2.5, 0, 1)
		var bs := fit(G.disp, banner, 27, v.x - 90)
		var tw := G.disp.get_string_size(banner, HORIZONTAL_ALIGNMENT_LEFT, -1, bs).x + 44
		var by := tp + 92
		draw_rect(Rect2(v.x / 2 - tw / 2, by, tw, 44), Color(.02, .03, .05, .88 * a))
		draw_line(Vector2(v.x / 2 - tw / 2, by + 44), Vector2(v.x / 2 + tw / 2, by + 44), Color(tint, .7 * a), 2)
		Art.text(self, G.disp, Vector2(v.x / 2, by + 31), banner, bs, Color(1, 1, 1, a), 1)

func _menu_cmd(v: Vector2) -> void:
	var c: Color = Data.LOOK[G.party[actor].name].col
	var opts := []
	for m in moves(actor):
		opts.append([m[0], m[1], m[0], true, c])
	var can_pipe := G.has_temp and alive_heroes().size() > 1
	opts.append(["PIPES", "uses cycles" if can_pipe else ("needs two" if G.has_temp else "needs a partner"), "pipes", can_pipe, Color("c8a0ff")])
	var fr := friends().size()
	opts.append(["ITEMS", "%d kinds" % usable().size() if fr == 0 else "or call a friend", "items", fr > 0 or not usable().is_empty(), Color("80e0a0")])
	opts.append(["EXIT", "no" if is_boss else "leave", "flee", not is_boss, Color("90a0b8")])
	if only != "":
		for o in opts:
			o[3] = o[2] == only
	# two big attacks, then the three quieter options underneath
	var gap := 12.0
	var full := v.x - 32
	var y := v.y - bot() - 270
	var nb := opts.size() - 3
	for i in opts.size():
		var o: Array = opts[i]
		var big := i < nb
		var w := (full - gap * (nb - 1)) / nb if big else (full - gap * 2) / 3
		var h := 172.0 if big else 86.0
		var r := Rect2(16 + (i if big else i - nb) * (w + gap), y if big else y + 172 + gap, w, h)
		btn(r, "", choose.bind(o[2]), o[4], 26, o[3])
		var cx := r.get_center().x
		Art.text(self, G.disp, Vector2(cx, r.position.y + (46 if big else 41)), o[0], (36 if nb == 2 else 32) if big else 27, Color(1, 1, 1, .95 if o[3] else .35), 1)
		if not big or matchup(o[2], alive_foes())[0] == "":
			Art.text(self, G.bold if big else G.font, Vector2(cx, r.position.y + (91 if big else 67)), o[1], fit(G.font, o[1], 20 if big else 16, w - 16), Color(1, 1, 1, .85 if o[3] else .3), 1)
		if big:
			pips(Vector2(cx, r.position.y + 62), o[2], 22, 5.5, Color(o[4].lerp(Color.WHITE, .4), 1.0 if o[3] else .3))
			# worth knowing before you choose
			var od := odds(o[2], alive_foes())
			var mu := matchup(o[2], alive_foes())
			if mu[0] != "":
				Art.text(self, G.bold, Vector2(cx, r.position.y + 91), mu[0], fit(G.bold, mu[0], 19, w - 16), STATES.open[1] if mu[1] > 0 else C_MISS, 1)
			draw_line(Vector2(r.position.x + 24, r.position.y + 102), Vector2(r.end.x - 24, r.position.y + 102), Color(1, 1, 1, .14), 1)
			Art.text(self, G.bold, Vector2(cx, r.position.y + 132), od[0], fit(G.bold, od[0], 27, w - 14), C_GOOD if od[0] != "NO DAMAGE" else C_MISS, 1)
			Art.text(self, G.bold, Vector2(cx, r.position.y + 157), od[1], 17, Color(C_MISS, .8), 1)

func usable() -> Array:
	return Data.ITEMS.keys().filter(func(k): return G.count(k) > 0 and (Data.HEALS.has(k) or k in ["rollback", "overclock"]))

func friends() -> Array:
	return FRIENDS.keys().filter(func(k): return G.flags.has(FRIENDS[k][0]) and not called.has(k)) if not practice else []

func _menu_list(v: Vector2, rows: Array) -> void:
	draw_rect(Rect2(Vector2.ZERO, v), Color(0, 0, 0, .55))
	var w := v.x - 32
	var foot := v.y - bot() - 86
	btn(Rect2(16, foot, w, 74), "Back", choose.bind("back"), Color("90a0b8"), 24)
	# a full bag and a lot of friends: thinner rows, so that the first ones stay on the screen
	var h := minf(90, (foot - 14 - top() - 10) / maxi(1, rows.size()) - 10)
	var y := foot - 14 - rows.size() * (h + 10)
	for r in rows:
		var q := Rect2(16, y, w, h)
		btn(q, "", choose.bind(r[3]), r[4], 22, r[5])
		var a := 1.0 if r[5] else .4
		Art.text(self, G.bold, q.position + Vector2(22, h * .42), r[0], 25, Color(1, 1, 1, a))
		Art.text(self, G.font, q.position + Vector2(22, h * .77), r[1], fit(G.font, r[1], 18, q.size.x - 44), Color(1, 1, 1, .68 * a))
		Art.text(self, G.bold, Vector2(q.end.x - 96, y + h * .42), r[2], 21, Color(r[4].lerp(Color.WHITE, .3), a))
		y += h + 10

func _menu_pipes(v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, v), Color(0, 0, 0, .72))
	var have: int = G.party[actor].cyc
	var blue := Color("7fb0ff")
	var w := v.x - 32
	var h := 112.0
	var foot := v.y - bot() - 86
	btn(Rect2(16, foot, w, 74), "Back", choose.bind("back"), Color("90a0b8"), 24)
	var list := pipes()
	var y := foot - 14 - list.size() * (h + 10)
	var top_ := y - 100
	Art.panel(self, Rect2(16, top_, w, 88), blue, Color(.03, .045, .08, .97))
	Art.text(self, G.disp, Vector2(38, top_ + 40), "%s'S CYCLES" % G.party[actor].name, 26, blue.lerp(Color.WHITE, .4))
	var hs := "%d / %d" % [have, G.party[actor].mcyc]
	Art.text(self, G.disp, Vector2(v.x - 38 - G.disp.get_string_size(hs, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x, top_ + 42), hs, 32, Color.WHITE)
	para(Vector2(38, top_ + 52), "Energy for team moves. PROMPT and Java give it back.", w - 44, 17, Color(1, 1, 1, .75))
	for p in list:
		var q := Rect2(16, y, w, h)
		var ok: bool = have >= p[3]
		var c := Color("c8a0ff")
		btn(q, "", choose.bind(p), c, 22, ok)
		var a := 1.0 if ok else .4
		Art.text(self, G.bold, q.position + Vector2(22, 36), p[1], 25, Color(1, 1, 1, a))
		var cs := "%d CYC" % p[3] if ok else "needs %d CYC" % p[3]
		Art.text(self, G.bold, Vector2(q.end.x - 22 - G.bold.get_string_size(cs, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x, y + 36), cs, 22, blue if ok else C_MISS)
		var mu := matchup(p[0], alive_foes()) if p[0] != "patch" else ["", 0]
		Art.text(self, G.font, q.position + Vector2(22, 64), p[2] if mu[0] == "" else mu[0], 17, Color(1, 1, 1, .68 * a) if mu[0] == "" else Color(STATES.open[1] if mu[1] > 0 else C_MISS, a))
		pips(Vector2(q.end.x - 100, y + 74), p[0], 24, 5.5, Color(c.lerp(Color.WHITE, .4), a))
		var od := odds(p[0], alive_foes())
		Art.text(self, G.bold, q.position + Vector2(22, 95), od[0] + (" each" if p[0] in ["fork", "patch"] else ""), 21, Color(C_GOOD, a))
		Art.text(self, G.bold, q.position + Vector2(w * .42, 95), od[1], 18, Color(C_MISS, a * .8))
		y += h + 10

func _menu_items(v: Vector2) -> void:
	var rows := []
	for k in usable():
		rows.append([Data.ITEMS[k][0], Data.ITEMS[k][1], "x%d" % G.count(k), k, Color("80e0a0"), true])
	for k in friends():
		rows.append([FRIENDS[k][1], FRIENDS[k][2], "once", k, Art.AMBER, true])
	_menu_list(v, rows)

## [experience, tokens] for beating these.
static func worth(who: Array, clean: bool) -> Array:
	var xp := 0
	var tok := 0
	for d in who:
		# beating somebody far below you teaches you nothing: whoever does every side case stays two or three levels ahead
		# of the story, not ten (counted with tests/bot.tscn quick all)
		var above: int = d.lv - int(G.party.trace.lv)
		xp += int(d.xp * clampf(1.0 + above * (.12 if above > 0 else .2), .08, 1.5))
		tok += int(d.tok)
	xp = maxi(1, xp)
	if G.gear("debug"): xp = int(xp * 1.25)
	if G.gear("greedy"): tok = int(tok * 1.5)
	if clean: xp = int(xp * 1.2)
	return [xp, tok]

## How far a level bar has got by now: [level, experience in it, experience it takes, just reached this level].
func _filling(b: Dictionary) -> Array:
	var left: float = result.xp * clampf((t - result.t0 - .5) / 1.6, 0, 1)
	var lv: int = b.lv
	var have: float = b.xp + left
	while lv < G.TOP and have >= G.xp_next(lv):
		have -= G.xp_next(lv)
		lv += 1
	return [lv, have, G.xp_next(lv), lv > b.lv]

func _menu_result(v: Vector2) -> void:
	var tall: float = 366.0 + (36 if result.drop != "" else 0)
	var r := Rect2(v.x / 2 - 320, v.y * .42 - tall / 2, 640, tall)
	Art.panel(self, r, Color("80e0a0"))
	Art.text(self, G.disp, Vector2(v.x / 2, r.position.y + 62), "PROCESS COMPLETED", 42, Color.WHITE, 1)
	var y := r.position.y + 112
	Art.text(self, G.disp, Vector2(v.x / 2, y), "+%d XP     +%d tokens" % [result.xp, result.tok], 30, Color(.85, .95, 1), 1)
	y += 34
	if stats.miss == 0 and stats.perfect + stats.good > 1:
		Art.text(self, G.font, Vector2(v.x / 2, y), "clean run: +20% XP", 19, Color("80e0a0"), 1)
	else:
		Art.text(self, G.font, Vector2(v.x / 2, y), "perfect %d   good %d   missed %d" % [stats.perfect, stats.good, stats.miss], 19, Color(1, 1, 1, .6), 1)
	y += 46
	var both := G.who()
	var b: Dictionary = result.bar
	var q := _filling(b)
	if q[0] > b.rang:
		b.rang = q[0]
		Snd.play("levelup", -8)
	var c: Color = Data.LOOK["TRACE"].col
	for i in both.size():
		Art.actor(self, Vector2(r.position.x + 58 + i * 58, y + 24), Data.LOOK[G.party[both[i]].name], 24, t, {"hurt": G.hurt(both[i])})
	var x := r.position.x + 44 + both.size() * 58
	var w := r.end.x - 34 - x
	Art.text(self, G.bold, Vector2(x, y + 6), "level %d" % q[0], 23, Color.WHITE)
	if q[3]:
		var s := "LEVEL UP"
		Art.text(self, G.disp, Vector2(r.end.x - 34, y + 6), s, 24, Color(Art.AMBER, .7 + .3 * sin(t * 9)), 2)
	var box := Rect2(x, y + 18, w, 20)
	draw_rect(box, Color(1, 1, 1, .10))
	if q[0] >= G.TOP:
		draw_rect(box, Color(c, .9))
		Art.text(self, G.font, Vector2(x, y + 62), "top level", 18, Color(1, 1, 1, .7))
	else:
		# what was there before is darker than what this fight has added
		var part := clampf(q[1] / q[2], 0, 1)
		var old: float = 0.0 if q[3] else clampf(float(b.xp) / q[2], 0, 1)
		draw_rect(Rect2(box.position, Vector2(w * part, 20)), c.lerp(Color.WHITE, .35))
		draw_rect(Rect2(box.position, Vector2(w * old, 20)), Color(c.r * .62, c.g * .62, c.b * .62))
		Art.halo(self, box.position + Vector2(w * part, 10), 26, Color(c, .5))
		Art.text(self, G.font, Vector2(x, y + 62), "%d / %d XP" % [int(q[1]), q[2]], 18, Color(1, 1, 1, .75))
		Art.text(self, G.font, Vector2(r.end.x - 34, y + 62), "%d to level %d" % [ceili(q[2] - q[1]), q[0] + 1], 18, Color(1, 1, 1, .75), 2)
	draw_rect(box, Color(c, .8), false, 1.5)
	y += 104
	if result.drop != "":
		Art.text(self, G.font, Vector2(v.x / 2, y), "found: " + Data.ITEMS[result.drop][0], 21, Color(.85, .95, 1), 1)
	Art.text(self, G.font, Vector2(v.x / 2, r.end.y - 18), "tap to go on", 19, Color(1, 1, 1, .4 + .3 * sin(t * 4)), 1)

const STATS := [["mhp", "HP"], ["mcyc", "CYC"], ["pow", "POW"], ["def", "DEF"], ["spd", "SPD"], ["nice", "PRI"]]

func _menu_level(v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, v), Color(.008, .012, .024, .92))
	var s: float = t - roul.t0
	var who := G.who()
	var cols := who.map(func(p): return Data.LOOK[G.party[p].name].col)
	var c: Color = cols[0]
	var y0 := v.y - bot() - 900
	var mid := Vector2(v.x / 2, y0)
	Cheer.behind(self, mid, 230, s, cols)
	for i in who.size():
		var h := Cheer.hop(s if roul.stop < 0 else t - roul.stop, i * .12)
		Art.actor(self, mid + Vector2((i - (who.size() - 1) / 2.0) * 190, -h[0] * 62), Data.LOOK[G.party[who[i]].name], 66, t, {"scale": h[1], "hurt": G.hurt(who[i])})
	Cheer.words(self, G.disp, mid + Vector2(0, 166), "LEVEL UP", 84, s, .22, Cheer.GOLD)
	Cheer.words(self, G.disp, mid + Vector2(0, 214), "VERSION %d.0" % roul.lv, 38, s, .55, Color.WHITE)
	if menu == "levelup":
		var on := smoothstep(.95, 1.25, s)
		if on > 0:
			var more: bool = roul.lv in [6, 15, 24]
			Art.text(self, G.font, mid + Vector2(0, 258), "Everything went up a little%s. Pick a bonus%s." % [", and you can use one more flag" if more else "", " for you both" if who.size() > 1 else ""], 20, Color(1, 1, 1, .8 * on), 1)
			for i in 6:
				var r := Rect2(16 + (i % 2) * (v.x - 20) / 2, y0 + 300 + int(i / 2) * 150 + (1 - on) * (60 + i * 30), (v.x - 44) / 2, 136)
				btn(r, "", choose.bind(STATS[i][0]), c)
				Art.text(self, G.disp, r.position + Vector2(28, 82), STATS[i][1], 38, Color.WHITE)
				for k in who.size():
					Art.text(self, G.bold, Vector2(r.end.x - 26, r.position.y + (82 if who.size() == 1 else 60 + k * 42)), str(G.party[who[k]][STATS[i][0]]), 34, cols[k].lerp(Color.WHITE, .3), 2)
			Art.text(self, G.font, Vector2(v.x / 2, y0 + 790), "PRI is priority: more critical hits, better shop prices", 18, Color(1, 1, 1, .45 * on), 1)
	else:
		var still: bool = roul.stop >= 0
		if not still:
			roul.n = [1, 2, 3, 2, 4, 1, 2, 3][int(t * 9) % 8]
		var nm := ""
		for x in STATS:
			if x[0] == roul.stat:
				nm = x[1]
		Art.swell(self, G.disp, Vector2(v.x / 2, y0 + 450), "%s  +%d" % [nm, roul.n * (2 if roul.stat == "mhp" else 1)], 110, Cheer.slam(t - roul.stop) if still else 1.0, Cheer.GOLD if still else c.lerp(Color.WHITE, .4))
		if not still:
			Art.text(self, G.font, Vector2(v.x / 2, y0 + 530), "tap to stop it", 26, Color(1, 1, 1, .6), 1)
		elif who.size() > 1:
			Art.text(self, G.bold, Vector2(v.x / 2, y0 + 530), "for both of you", 26, Color(1, 1, 1, .8), 1)
	Cheer.bits(self, mid, 150, s if roul.stop < 0 else t - roul.stop, cols)
