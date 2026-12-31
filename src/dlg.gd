class_name Dlg
extends Ui
## Reads the story scripts in data/*.txt and plays them.

signal advanced
signal chosen(i: int)
signal finished

var owner_ := ""
var active := false
var who := ""
var line := ""
var shown := 0.0
var choices: Array = []
var prompt := ""
var mode := ""          # "say", "pick" or "" while a command runs
var blip := 0.0
var redo := ""
var ended := false
var fast := false
var line_t := 0.0
var called_off := false     # a fight in the story was left: nothing of this conversation happened

func _ready() -> void:
	visible = false

func run(label: String) -> void:
	if not Content.blocks.has(label):
		if label != "":
			push_error("no script: " + label)
		return
	var outer := not active
	active = true
	visible = true
	if outer:
		ended = false
		appear = 0
	owner_ = Content.owner_of.get(label, "")
	var ch := G.ch()
	var before := G.snap() if outer else {}
	var toasts: Array = G.main.hud.toasts.duplicate(true) if outer else []
	await _play(Content.tree(label))
	if outer:
		if called_off:
			called_off = false
			G.unsnap(before)
			G.main.hud.toasts = toasts
			G.main.hint("You can try this fight again later. New levels and better items help.")
		visible = false
		mode = ""
		if G.ch() > ch and Content.recaps.has(G.ch()):
			await G.main.chapter(G.ch())
		active = false
		G.main.world.refresh()
		finished.emit()

## Runs a block. True when the script asked to stop here.
func _play(b: Array) -> bool:
	for x in b:
		match x[0]:
			"say":
				who = x[1] if x[1] != "" else owner_
				if who == "":
					who = "*"
				if who == "TEMP" and not G.has_temp and not G.flags.has("temp_near"):
					continue      # not here to say it
				line = _fill(x[2])
				shown = 0
				line_t = 0
				mode = "say"
				await advanced
			"cmd":
				match x[1]:
					"end": return true
					"run":
						var was := owner_
						owner_ = Content.owner_of.get(x[2][1], owner_)
						var stop: bool = await _play(Content.tree(x[2][1]))
						owner_ = was
						if stop: return true
					_:
						mode = ""
						await _cmd(x[1], x[2], x[3])
						if called_off: return true
			"if":
				for arm in x[1]:
					if arm[0] == "" or G.cond(arm[0]):
						if await _play(arm[1]):
							return true
						break
			"ask":
				if await _ask(x):
					return true
			"clue":
				if await _show(x):
					return true
	return false

## A question. Answers marked -* come back to it, and are not offered twice in one conversation.
func _ask(x: Array) -> bool:
	var used := {}
	while true:
		choices = []
		var arms := []
		for a in x[2]:
			if G.cond(a[1]) and not used.has(a[4]):
				choices.append([_fill(a[0]), ""])
				arms.append(a)
		if arms.is_empty():
			return false
		prompt = _fill(x[1])
		mode = "pick"
		asked_at = t
		appear = 0
		scroll = 0
		var i: int = await chosen
		choices = []
		mode = ""
		if await _play(arms[i][3]):
			return true
		if not arms[i][2]:
			return false
		used[arms[i][4]] = true
	return false

const FEW := 5                   # clues on offer when somebody asks to see one

## The clues to choose from, newest first: those the question has an answer for, and the newest of the others.
func _few(arms: Array) -> Array:
	var known := []
	for a in arms: known.append_array(a[0].split(" "))
	var all: Array = G.clues.duplicate()
	all.reverse()
	var named := all.filter(func(c): return c in known)
	var rest := all.filter(func(c): return not c in known).slice(0, maxi(0, FEW - named.size()))
	return all.filter(func(c): return c in named or c in rest)

## "Show me what you've got": the player picks something out of the case file.
func _show(x: Array) -> bool:
	while true:
		choices = []
		var ids := []
		for id in _few(x[2]):
			ids.append(id)
			choices.append([Content.clues[id][0], Content.clues[id][1]])
		ids.append("")
		choices.append(["Say nothing", ""])
		prompt = _fill(x[1])
		mode = "pick"
		asked_at = t
		appear = 0
		scroll = 0
		var i: int = await chosen
		choices = []
		mode = ""
		var arm = null
		for a in x[2]:
			if ids[i] in a[0].split(" ") or (a[0] == "else" and arm == null):
				arm = a
		if arm == null:
			return false
		if await _play(arm[3]):
			return true
		if not arm[2] or ids[i] == "":
			return false
	return false

## {cats} in a line is a counter.
func _fill(s: String) -> String:
	while true:
		var a := s.find("{")
		var b := s.find("}", a)
		if a < 0 or b < 0:
			return s
		var k := s.substr(a + 1, b - a - 1)
		s = s.substr(0, a) + (str(Content.total(k.substr(3))) if k.begins_with("of:") else str(G.n(k))) + s.substr(b + 1)
	return s

func _cmd(cmd: String, a: PackedStringArray, rest: String) -> void:
	var M = G.main
	match cmd:
		"set":
			G.flags[a[1]] = true
			M.world.refresh()
			Cases.check()
		"clr":
			G.flags.erase(a[1])
			M.world.refresh()
		"next":
			if a.size() > 1 and G.step + 1 != Content.index_of(a[1]):
				# something done at the wrong time must not move the story to the wrong place
				push_error("the main case is at %d and can't go to %s" % [G.step, a[1]])
				return
			G.step += 1
			M.world.refresh()
			Cases.check()
			M.hud.objective_pulse()
			Snd.play("quest", -4)
			G.save_game()
		"add":
			G.vars[a[1]] = G.n(a[1]) + int(a[2])
			M.world.refresh()
			Cases.check()
		"ending":
			await M.ending(a[1])
		"puzzle":
			G.flags.erase("won")
			visible = false
			if await M.puzzle(a[1], a.slice(2)):
				G.flags["won"] = true
			visible = true
		"timer": M.world.timer(a[1], float(a[2]))
		"xp": M.gain_xp(int(a[1]))
		"upgrade":
			G.upgrade(a[1])
			M.toast("%s: %s" % [Data.UPGRADES[a[1]][0], Data.UPGRADES[a[1]][1]])
			Snd.play("quest", -4)
		"follower":
			G.flags.erase("follower")
			G.vars.erase("follower")
			if a.size() > 1:
				G.vars["follower"] = rest.replace("_", " ")
		"part":
			G.has_temp = false
			M.world.refresh()
		"obj": M.hud.objective_pulse()
		"clue":
			if not G.clues.has(a[1]):
				G.clues.append(a[1])
				M.toast("Clue: " + Content.clues[a[1]][0])
				Snd.play("clue", -5)
		"give":
			G.add_item(a[1], int(a[2]))
			Cases.check()
			if int(a[2]) > 0:
				M.toast("+%s  %s" % [a[2], Data.ITEMS[a[1]][0]])
				Snd.play("coin", -4)
		"gear":
			if not G.flag_gear.has(a[1]):
				G.flag_gear.append(a[1])
				if G.equipped.size() < G.slots():
					G.equipped.append(a[1])
				M.toast("New flag: %s. %s" % [Data.FLAGS[a[1]][0], Data.FLAGS[a[1]][1]])
				Snd.play("quest", -4)
			else:
				# found twice: the second one is worth money
				var worth: int = 60 + 20 * int(G.party.trace.lv)
				G.tokens += worth
				M.toast("You have %s already: +%d tokens" % [Data.FLAGS[a[1]][0], worth])
		"learn":
			G.flags["m_" + a[1]] = true
			M.toast("New move: " + {"watch": "WATCH", "reason": "REASON", "patch": "patch -p1", "fork": "fork()", "tee": "trace | tee temp", "race": "trace & temp", "sudo": "sudo !!", "kill": "kill -9"}[a[1]])
			Snd.play("quest", -4)
		"friend":
			G.flags["f_" + a[1]] = true
			M.toast("In fights, under ITEMS: " + Battle.FRIENDS[a[1]][1])
			Snd.play("quest", -4)
		"tokens":
			G.tokens = maxi(0, G.tokens + int(a[1]))
			M.toast("%+d tokens" % int(a[1]))
		"hint": M.hint(rest)
		"board":
			visible = false
			await M.open_board()
			visible = true
		"fade": await M.fade(1.0 if a[1] == "out" else 0.0, float(a[2]))
		"alone": M.world.alone()
		"street": await M.world.street(float(a[1]))
		"wait": await M.pause(float(a[1]))
		"sfx": Snd.play(a[1])
		"music": Snd.music(a[1] if a.size() > 1 else M.place_music())
		"shake": M.world.shake = float(a[1])
		"flash": M.flash()
		"heal":
			G.heal_all()
			M.toast("Rested: HP and Cycles are full")
			Snd.play("heal", -6)
		"save": G.save_game()
		"join":
			G.has_temp = true
			G.flags.erase("temp_near")
			G.level_with()
			G.party.temp.hp = G.party.temp.mhp
			G.party.temp.cyc = G.party.temp.mcyc
			M.world.refresh()
		"battle":
			var r: String = await M.battle(a[1], "", -1, true, a[2] if a.size() > 2 else "")
			called_off = r != "win"
		"warp":
			visible = false
			if "," in a[2]:
				# a place in the city
				await M.go(a[1], Vector2(float(a[2].get_slice(",", 0)), float(a[2].get_slice(",", 1))))
			elif a[2] == "@":
				await M.go(a[1], "@")
			else:
				await M.go(a[1], a[2])
			visible = true
		"spawn":
			var e = M.world.find(a[1])
			if e:
				e.set_meta("force", true)
				M.world.refresh()
		"shop":
			visible = false
			await M.shop(a[1])
			visible = true
		"roll":
			G.flags.erase("roll")
			if randi() % 100 < int(a[1]):
				G.flags["roll"] = true
		_: push_error("unknown command " + cmd)

func _process(dt: float) -> void:
	super(dt)
	if mode == "say":
		line_t += dt
		if shown < line.length():
			shown += dt * 58
			blip -= dt
			if blip <= 0 and line != "":
				blip = .055
				Snd.voice(who)

func handles() -> bool:
	return visible and active and mode != ""

func _unhandled_key_input(e: InputEvent) -> void:
	if handles() and e.is_pressed() and mode == "say":
		tap_empty(Vector2.ZERO)

func tap_empty(_p: Vector2) -> void:
	if mode == "say":
		if shown < line.length():
			shown = line.length()
		elif line_t > .12:
			mode = ""
			advanced.emit()

## Whoever taps their way quickly through the lines must not give an answer with the tap that was meant for the line before.
const NOTICE := .35
var asked_at := -9.0

func tap(p: Vector2) -> void:
	if mode != "pick" or t - asked_at > NOTICE:
		super(p)

func pick(i: int) -> void:
	if mode == "pick":
		mode = ""
		hits = []                  # the next question may come at once: this tap is not for that one
		chosen.emit(i)

func _draw() -> void:
	begin()
	var v := view()
	var ins := 16.0
	var foot := v.y - bot() - 16
	if mode == "say":
		var tx := v.x - ins * 2 - 56
		var th := G.font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, tx, 25).y
		var told := who == "*"
		var head := 48.0 if told else 104.0
		var h := maxf(270, head + th + 44)
		var r := Rect2(ins, foot - h + (1 - appear) * 30, v.x - ins * 2, h)
		draw_rect(Rect2(0, foot - h - 40, v.x, v.y - foot + h + 40), Color(0, 0, 0, .35))
		if told:
			# the narration box is literally TRACE's standard output
			var off := G.flags.has("quiet")
			var c := Color("7fb4e8")
			Art.panel(self, r, c, Color(.012, .020, .038, .96))
			Art.text(self, G.font, r.position + Vector2(28, 34), "trace[4071] %s" % ("> /dev/null" if off else "stdout"), 16, Color(c, .6))
			if line != "":
				para(r.position + Vector2(28, head), line.substr(0, int(shown)), tx, 25, Color(.72, .84, .97))
			elif fmod(t, 1.0) < .5:
				draw_rect(Rect2(r.position + Vector2(28, 66), Vector2(12, 22)), Color(c, .5))
		else:
			var lk: Dictionary = Data.LOOK.get(who, Data.LOOK["PID"])
			var c: Color = lk.col
			Art.panel(self, r, c)
			# the speaker stands on the top edge of the box, next to their name
			var pc := r.position + Vector2(76, 30)
			var talk := 1.0 + (.03 * sin(t * 22) if shown < line.length() else 0.0)
			draw_circle(pc, 66, Color(.02, .03, .055, .96))
			draw_arc(pc, 66, 0, TAU, 48, Color(c, .55), 2, true)
			Art.actor(self, pc, lk, 40, t, {"scale": Vector2(1, talk), "shadow": false, "hurt": G.hurt_look(who)})
			var room := r.size.x - 160 - 28
			Art.text(self, G.disp, r.position + Vector2(160, 54), who, fit(G.disp, who, 30, room), c.lerp(Color.WHITE, .3))
			draw_line(r.position + Vector2(160, 70), Vector2(r.end.x - 28, r.position.y + 70), Color(c, .22), 1.5)
			para(r.position + Vector2(28, head), line.substr(0, int(shown)), tx, 25, Color(.93, .95, 1))
		if shown >= line.length() and fmod(t, .9) < .6:
			var q := r.end - Vector2(34, 24)
			draw_colored_polygon(PackedVector2Array([q + Vector2(-10, -6), q + Vector2(10, -6), q + Vector2(0, 8)]), Color(1, 1, 1, .8))
	elif mode == "pick":
		draw_rect(Rect2(0, 0, v.x, v.y), Color(0, 0, 0, .35 * appear))
		var w := v.x - ins * 2
		var hs := []
		var tot := 0.0
		for c in choices:
			var ch := G.bold.get_multiline_string_size(c[0], HORIZONTAL_ALIGNMENT_LEFT, w - 48, 23).y
			if c[1] != "":
				ch += 8 + G.font.get_multiline_string_size(c[1], HORIZONTAL_ALIGNMENT_LEFT, w - 48, 17).y
			hs.append(maxf(78, ch + 38))
			tot += hs[-1] + 12
		var ph := 0.0
		if prompt != "":
			ph = G.disp.get_multiline_string_size(prompt, HORIZONTAL_ALIGNMENT_CENTER, w - 40, 27).y + 32
		var room := foot - top() - 60 - ph
		scroll_max = maxf(0, tot - room)
		scroll = clampf(scroll, 0, scroll_max)
		var y0 := foot - minf(tot, room)
		var y := y0 - scroll
		for i in choices.size():
			var r := Rect2(ins, y, w, hs[i])
			if r.position.y > y0 - 10 and r.end.y < foot + 6:
				btn(r, "", pick.bind(i), Art.BLUE)
				var h0: float = para(r.position + Vector2(24, 18 if choices[i][1] != "" or hs[i] > 78 else 22), choices[i][0], w - 48, 23, Color.WHITE, G.bold)
				if choices[i][1] != "":
					para(r.position + Vector2(24, 24 + h0), choices[i][1], w - 48, 17, Color(1, 1, 1, .65))
			y += hs[i] + 12
		if scroll_max > 0:
			Art.text(self, G.font, Vector2(v.x / 2, foot + 12), "drag for more", 15, Color(1, 1, 1, .5), 1)
		if prompt != "":
			draw_rect(Rect2(ins, y0 - ph - 14, w, ph), Color(.02, .03, .05, .94))
			cpara(y0 - ph - 2, prompt, w - 40, 27, Color(1, 1, 1, .95), G.disp)
