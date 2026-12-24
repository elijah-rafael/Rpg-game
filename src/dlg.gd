class_name Dlg
extends Ui
## Reads the story scripts in data/*.txt and plays them.

signal advanced
signal chosen(i: int)
signal finished

var blocks := {}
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

func _ready() -> void:
	for f in ["story1", "story2", "story3"]:
		var cur := ""
		for raw in FileAccess.get_file_as_string("res://data/%s.txt" % f).split("\n"):
			var s: String = raw.rstrip("\r")
			if s.begins_with("== "):
				cur = s.substr(3).strip_edges()
				blocks[cur] = []
			elif cur != "" and s.strip_edges() != "" and not s.begins_with("#"):
				blocks[cur].append(s)
	visible = false

func run(label: String) -> void:
	if not blocks.has(label):
		if label != "":
			push_error("no script: " + label)
		return
	var outer := not active
	active = true
	visible = true
	if outer:
		ended = false
		appear = 0
	await _play(label)
	if outer:
		active = false
		visible = false
		mode = ""
		G.main.world.refresh()
		finished.emit()

func _play(label: String) -> void:
	var b: Array = blocks[label]
	var i := 0
	while i < b.size():
		var s: String = b[i]
		i += 1
		if s.begins_with(":"):
			continue
		if s.begins_with("!"):
			var a := s.substr(1).split(" ", false)
			var cmd := a[0]
			var rest := s.substr(cmd.length() + 2)
			match cmd:
				"end": return
				"goto":
					i = _find(b, a[1])
				"if":
					if G.cond(" ".join(a.slice(1, a.size() - 1))):
						i = _find(b, a[a.size() - 1])
				"call":
					await _play(a[1])
				"ending":
					mode = ""
					await G.main.ending()
					return
				_:
					mode = ""
					await _cmd(cmd, a, rest)
			continue
		if s.begins_with("?"):
			prompt = s.substr(1).strip_edges()
			choices = []
			while i < b.size() and b[i].begins_with("- "):
				var c: String = b[i].substr(2)
				i += 1
				var k := c.rfind("->")
				var to := c.substr(k + 2).strip_edges()
				var txt := c.substr(0, k).strip_edges()
				var q := txt.rfind(" ?")
				if q > 0 and not txt.substr(q + 2).contains(" ") and txt.substr(q + 2) != "":
					if not G.cond(txt.substr(q + 2)):
						continue
					txt = txt.substr(0, q)
				choices.append([txt, to])
			mode = "pick"
			appear = 0
			var n: int = await chosen
			var target: String = choices[n][1]
			choices = []
			mode = ""
			if target == "end" and not b.has(":end"):
				return
			i = _find(b, target)
			continue
		if s.begins_with("*"):
			who = "*"
			line = s.substr(1).strip_edges()
		else:
			var k := s.find(": ")
			who = s.substr(0, k)
			line = s.substr(k + 2)
		shown = 0
		line_t = 0
		mode = "say"
		await advanced

func _find(b: Array, l: String) -> int:
	if l == "end" and not b.has(":end"):
		return b.size()
	var k := b.find(":" + l)
	if k < 0:
		push_error("no label " + l)
		return b.size()
	return k + 1

func _cmd(cmd: String, a: PackedStringArray, rest: String) -> void:
	var M = G.main
	match cmd:
		"set":
			G.flags[a[1]] = true
			M.world.refresh()
		"clr":
			G.flags.erase(a[1])
			M.world.refresh()
		"stage":
			G.stage = int(a[1])
			M.world.refresh()
			M.hud.objective_pulse()
			Snd.play("quest", -4)
			G.save_game()
		"obj": M.hud.objective_pulse()
		"clue":
			if not G.clues.has(a[1]):
				G.clues.append(a[1])
				M.toast("Case file: " + Data.CLUES[a[1]][0])
				Snd.play("clue", -5)
		"give":
			G.add_item(a[1], int(a[2]))
			if int(a[2]) > 0:
				M.toast("+%s  %s" % [a[2], Data.ITEMS[a[1]][0]])
				Snd.play("coin", -4)
		"gear":
			if not G.flag_gear.has(a[1]):
				G.flag_gear.append(a[1])
				if G.equipped.size() < G.slots():
					G.equipped.append(a[1])
				M.toast("New flag: " + Data.FLAGS[a[1]][0])
				Snd.play("quest", -4)
		"tokens":
			G.tokens = maxi(0, G.tokens + int(a[1]))
			M.toast("%+d tokens" % int(a[1]))
		"hint": M.hint(rest)
		"title":
			var p := rest.split("|")
			await M.title_card(p[0], p[1])
		"fade": await M.fade(1.0 if a[1] == "out" else 0.0, float(a[2]))
		"wait": await M.pause(float(a[1]))
		"sfx": Snd.play(a[1])
		"music": Snd.music(a[1] if a.size() > 1 else M.place_music())
		"shake": M.world.shake = float(a[1])
		"flash": M.flash()
		"heal": G.heal_all()
		"save": G.save_game()
		"join":
			G.has_temp = true
			G.party.temp.lv = maxi(G.party.temp.lv, G.party.trace.lv)
			M.level_to("temp", G.party.trace.lv)
			M.world.refresh()
		"battle":
			var r: String = await M.battle(a[1], "", -1, true)
			if r != "win":
				push_error("story battle ended with " + r)
		"warp":
			visible = false
			if a[2] == "@":
				await M.go(a[1], "@")
			else:
				await M.go(a[1], Vector2(float(a[2]), float(a[3])))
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
		"bits": M.toast("Parity bits found: %d" % G.bits)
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

func pick(i: int) -> void:
	if mode == "pick":
		mode = ""
		chosen.emit(i)

func _draw() -> void:
	begin()
	var v := view()
	var ins := inset() + 24
	if mode == "say":
		var h := 196.0
		var r := Rect2(ins, v.y - h - 22 + (1 - appear) * 30, v.x - ins * 2, h)
		if who == "*":
			# the narration box is literally TRACE's standard output
			var off := G.flags.has("quiet")
			var c := Color("7fb4e8")
			draw_rect(Rect2(0, v.y - h - 60, v.x, h + 60), Color(0, 0, 0, .35))
			Art.panel(self, r, c, Color(.012, .020, .038, .96))
			Art.text(self, G.font, r.position + Vector2(26, 30), "trace[4071] %s" % ("> /dev/null" if off else "stdout"), 14, Color(c, .55))
			if line != "":
				para(r.position + Vector2(26, 42), line.substr(0, int(shown)), r.size.x - 60, 24, Color(.72, .84, .97))
			else:
				if fmod(t, 1.0) < .5:
					draw_rect(Rect2(r.position + Vector2(26, 60), Vector2(12, 22)), Color(c, .5))
		else:
			var lk: Dictionary = Data.LOOK.get(who, Data.LOOK["PID"])
			var c: Color = lk.col
			draw_rect(Rect2(0, v.y - h - 60, v.x, h + 60), Color(0, 0, 0, .35))
			Art.panel(self, r, c)
			var pc := r.position + Vector2(104, h * .50)
			draw_line(r.position + Vector2(200, 24), r.position + Vector2(200, h - 24), Color(c, .25), 1.5)
			var talk := 1.0 + (.03 * sin(t * 22) if shown < line.length() else 0.0)
			Art.actor(self, pc, lk, 52, t, {"scale": Vector2(1, talk), "shadow": false})
			Art.text(self, G.disp, r.position + Vector2(224, 42), who, 24, c.lerp(Color.WHITE, .3))
			para(r.position + Vector2(224, 54), line.substr(0, int(shown)), r.size.x - 262, 24, Color(.93, .95, 1))
		if shown >= line.length() and fmod(t, .9) < .6:
			var q := r.end - Vector2(34, 26)
			draw_colored_polygon(PackedVector2Array([q + Vector2(-8, -5), q + Vector2(8, -5), q + Vector2(0, 7)]), Color(1, 1, 1, .8))
	elif mode == "pick":
		draw_rect(Rect2(0, 0, v.x, v.y), Color(0, 0, 0, .35 * appear))
		var bh := 66.0
		var tot := choices.size() * (bh + 12) + (64 if prompt != "" else 0)
		var y := v.y - tot - 34
		var w := minf(900, v.x - ins * 2)
		var x := (v.x - w) / 2
		if prompt != "":
			draw_rect(Rect2(x, y - 6, w, 54), Color(.02, .03, .05, .9))
			Art.text(self, G.disp, Vector2(v.x / 2, y + 30), prompt, 25, Color(1, 1, 1, .95), 1)
			y += 64
		for i in choices.size():
			btn(Rect2(x, y, w, bh), choices[i][0], pick.bind(i), Art.BLUE, 22, true, 0)
			y += bh + 12
