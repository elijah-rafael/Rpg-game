class_name CaseFile
extends Ui
## The pause menu: clues, party, flags, items, city map, settings.

signal closed

var tab := "case"
const TABS := [["case", "CASE"], ["party", "PARTY"], ["flags", "FLAGS"], ["items", "ITEMS"], ["map", "MAP"], ["set", "SETTINGS"]]
var note := ""
var note_t := 0.0
var bgs := {}

func close() -> void:
	Snd.play("open", -8, .8)
	closed.emit()

func _process(dt: float) -> void:
	super(dt)
	note_t = maxf(0, note_t - dt)

func _draw() -> void:
	begin()
	var v := view()
	draw_rect(Rect2(Vector2.ZERO, v), Color(.008, .012, .024, .93 * appear))
	var ins := inset() + 22
	var w := (v.x - ins * 2 - 96) / TABS.size()
	for i in TABS.size():
		var r := Rect2(ins + i * w, 16, w - 8, 58)
		var on: bool = tab == TABS[i][0]
		btn(r, TABS[i][1], func():
			tab = TABS[i][0]
			scroll = 0, Art.BLUE if on else Color("5a6a88"), 19)
	btn(Rect2(v.x - ins - 82, 16, 82, 58), "X", close, Color("ff7080"), 24)
	var body := Rect2(ins, 92, v.x - ins * 2, v.y - 108)
	scroll_max = 0
	match tab:
		"case": _case(body)
		"party": _party(body)
		"flags": _flags(body)
		"items": _items(body)
		"map": _map(body)
		"set": _settings(body)
	if note_t > 0:
		var tw := G.font.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 40
		draw_rect(Rect2(v.x / 2 - tw / 2, v.y - 70, tw, 42), Color(.03, .06, .09, .95))
		Art.text(self, G.font, Vector2(v.x / 2, v.y - 42), note, 20, Color("a0ffd0"), 1)

func say(s: String) -> void:
	note = s
	note_t = 2.2

func _case(b: Rect2) -> void:
	Art.panel(self, Rect2(b.position, Vector2(b.size.x, 74)), Art.AMBER)
	Art.text(self, G.font, b.position + Vector2(22, 28), "OPEN QUESTION", 14, Color(Art.AMBER, .7))
	Art.text(self, G.bold, b.position + Vector2(22, 58), Data.GOALS[G.stage][0], 23, Color.WHITE)
	var y := b.position.y + 90 - scroll
	var list := G.clues.duplicate()
	list.reverse()
	if list.is_empty():
		Art.text(self, G.font, Vector2(b.get_center().x, y + 60), "No clues yet.", 20, Color(1, 1, 1, .5), 1)
	var cw := (b.size.x - 16) / 2
	var rows := int(ceil(list.size() / 2.0))
	for i in list.size():
		var r := Rect2(b.position.x + (i % 2) * (cw + 16), y + int(i / 2) * 142, cw, 130)
		if r.position.y < b.position.y + 78 or r.position.y > b.end.y:
			if r.end.y < b.position.y + 100 or r.position.y > b.end.y:
				continue
		if r.position.y < b.position.y + 76:
			continue
		var c: Array = Data.CLUES[list[i]]
		draw_rect(r, Color(.035, .05, .085, .95))
		draw_rect(r, Color(.5, .7, 1, .25), false, 1.2)
		draw_rect(Rect2(r.position, Vector2(4, r.size.y)), Color(Art.BLUE, .8))
		Art.text(self, G.bold, r.position + Vector2(20, 32), c[0], 20, Color("bfe0ff"))
		para(r.position + Vector2(20, 40), c[1], cw - 40, 16, Color(1, 1, 1, .78))
	scroll_max = maxf(0, rows * 142 + 90 - b.size.y)
	if scroll_max > 0:
		draw_rect(Rect2(b.end.x + 6, b.position.y + 90 + (b.size.y - 160) * scroll / scroll_max, 4, 60), Color(1, 1, 1, .3))

func _party(b: Rect2) -> void:
	var i := 0
	for p in G.who():
		var d: Dictionary = G.party[p]
		var c: Color = Data.LOOK[d.name].col
		var r := Rect2(b.position.x + i * (b.size.x / 2 + 6), b.position.y, b.size.x / 2 - 6, b.size.y - 10)
		Art.panel(self, r, c)
		Art.actor(self, r.position + Vector2(100, 104), Data.LOOK[d.name], 52, t)
		Art.text(self, G.disp, r.position + Vector2(190, 66), d.name, 34, Color.WHITE)
		Art.text(self, G.font, r.position + Vector2(190, 98), "level %d    next %d xp" % [d.lv, G.xp_next(d.lv) - d.xp], 18, Color(1, 1, 1, .7))
		Art.text(self, G.font, r.position + Vector2(190, 128), "investigator, PID 4071" if p == "trace" else "small language model, temp contract", 15, Color(1, 1, 1, .45))
		var rows := [["HP", "%d / %d" % [d.hp, d.mhp]], ["CYCLES", "%d / %d" % [d.cyc, d.mcyc]], ["POW", G.stat(p, "pow")], ["DEF", G.stat(p, "def")], ["SPD", G.stat(p, "spd")], ["NICE", G.stat(p, "nice")]]
		for k in rows.size():
			var q := r.position + Vector2(36, 216 + k * 44)
			draw_line(q + Vector2(0, 12), q + Vector2(r.size.x - 72, 12), Color(c, .15), 1)
			Art.text(self, G.font, q, rows[k][0], 21, Color(c.lerp(Color.WHITE, .3), .9))
			Art.text(self, G.bold, Vector2(r.end.x - 180, q.y), str(rows[k][1]), 23, Color.WHITE)
		i += 1

func _flags(b: Rect2) -> void:
	Art.text(self, G.font, b.position + Vector2(0, 22), "Command-line flags change how you both fight.  In use: %d of %d" % [G.equipped.size(), G.slots()], 18, Color(1, 1, 1, .7))
	if G.flag_gear.is_empty():
		Art.text(self, G.font, b.get_center(), "None yet. People give them to you when you help.", 20, Color(1, 1, 1, .5), 1)
	var cw := (b.size.x - 16) / 2
	for i in G.flag_gear.size():
		var id: String = G.flag_gear[i]
		var on := G.equipped.has(id)
		var r := Rect2(b.position.x + (i % 2) * (cw + 16), b.position.y + 42 + int(i / 2) * 94, cw, 82)
		btn(r, "", _toggle.bind(id), Color("80e0a0") if on else Color("5a6a88"))
		Art.text(self, G.bold, r.position + Vector2(20, 34), Data.FLAGS[id][0], 23, Color.WHITE)
		Art.text(self, G.font, r.position + Vector2(20, 62), Data.FLAGS[id][1], 15, Color(1, 1, 1, .7))
		if on:
			Art.text(self, G.bold, Vector2(r.end.x - 60, r.position.y + 34), "ON", 20, Color("80ffb0"))

func _toggle(id: String) -> void:
	if G.equipped.has(id):
		G.equipped.erase(id)
	elif G.equipped.size() < G.slots():
		G.equipped.append(id)
	else:
		say("Only %d at a time. Turn one off first." % G.slots())

func _items(b: Rect2) -> void:
	Art.text(self, G.bold, b.position + Vector2(0, 24), "%d tokens     parity bits %d" % [G.tokens, G.bits], 20, Art.AMBER)
	var i := 0
	for id in G.items:
		var r := Rect2(b.position.x, b.position.y + 42 + i * 78, b.size.x, 68)
		var use: bool = id in ["hotfix", "servicepack", "java"]
		btn(r, "", _use.bind(id) if use else func(): say(Data.ITEMS[id][1]), Color("80e0a0") if use else Color("5a6a88"))
		Art.text(self, G.bold, r.position + Vector2(20, 30), "%s  x%d" % [Data.ITEMS[id][0], G.items[id]], 21, Color.WHITE)
		Art.text(self, G.font, r.position + Vector2(20, 55), Data.ITEMS[id][1], 15, Color(1, 1, 1, .65))
		if use:
			Art.text(self, G.bold, Vector2(r.end.x - 90, r.position.y + 42), "USE", 20, Color("80ffb0"))
		i += 1
	if i == 0:
		Art.text(self, G.font, b.get_center(), "Empty pockets.", 20, Color(1, 1, 1, .5), 1)

func _use(id: String) -> void:
	var stat := "cyc" if id == "java" else "hp"
	var n: int = {"hotfix": 30, "servicepack": 80, "java": 14}[id]
	var best := ""
	for p in G.who():
		if G.party[p][stat] < G.party[p]["m" + stat] and (best == "" or G.party[p]["m" + stat] - G.party[p][stat] > G.party[best]["m" + stat] - G.party[best][stat]):
			best = p
	if best == "":
		say("Nobody needs that right now.")
		return
	G.party[best][stat] = mini(G.party[best]["m" + stat], G.party[best][stat] + n)
	G.add_item(id, -1)
	Snd.play("heal", -4)
	say("%s feels better." % G.party[best].name)

func _map(b: Rect2) -> void:
	var cb := City.BOUNDS
	var k := minf(b.size.x / cb.size.x, (b.size.y - 6) / cb.size.y)
	var o := b.position + Vector2((b.size.x - cb.size.x * k) / 2, 0) - cb.position * k
	for d in City.DISTRICTS:
		draw_rect(Rect2(o + d[1].position * k, d[1].size * k), Color(d[2], .07))
	for r in City.voids():
		draw_rect(Rect2(o + r.position * k, r.size * k), Color(.08, .25, .32, .6))
	for rd in City.roads():
		var p := PackedVector2Array()
		for q in rd[0]:
			p.append(o + q * k)
		draw_polyline(p, Color(.35, .45, .6, .35), maxf(2, rd[1] * k))
	if bgs.is_empty():
		var i := 0
		for x in City.buildings():
			var fp := Build.footprint(x)
			for j in fp.size():
				fp[j] += Vector2(x.x, x.y)
			bgs[i] = [fp, x.c]
			i += 1
	for x in bgs.values():
		var fp: PackedVector2Array = Transform2D(0, Vector2(k, k), 0, o) * x[0]
		draw_colored_polygon(fp, Color(x[1], .30))
	for p in City.pits():
		draw_circle(o + p[0] * k, p[1] * k, Color(.02, .02, .04))
		draw_arc(o + p[0] * k, p[1] * k, 0, TAU, 30, Color(City.MAG, .5), 1.5)
	for d in City.DISTRICTS:
		Art.text(self, G.disp, o + Vector2(d[1].get_center().x, d[1].position.y + 190) * k, d[0], 20, Color(d[2].lerp(Color.WHITE, .3), .95), 1)
	for s in City.BUS:
		draw_rect(Rect2(o + s[1] * k - Vector2(5, 5), Vector2(10, 10)), City.CYAN)
	if G.stage < 13 and G.stage >= 3:
		for x in City.BAD:
			if G.stage >= x[2]:
				draw_circle(o + x[0] * k, x[1] * k, Color(0, 0, 0, .9))
	for g in Data.GOALS[G.stage][1]:
		if g[0] == "city":
			draw_arc(o + g[1] * k, 9 + 3 * sin(t * 4), 0, TAU, 24, Art.AMBER, 3, true)
	var me: Vector2 = G.pos if G.map == "city" else Vector2(G.flags.get("ret_x", 2800), G.flags.get("ret_y", 1900))
	draw_circle(o + me * k, 6, Color.WHITE)
	draw_arc(o + me * k, 6 + fmod(t * 14, 16), 0, TAU, 24, Color(Art.BLUE, 1 - fmod(t * 14, 16) / 16), 2, true)

func _settings(b: Rect2) -> void:
	var y := b.position.y
	for s in [["music", "Music"], ["sfx", "Sound"]]:
		Art.text(self, G.bold, Vector2(b.position.x, y + 40), s[1], 22, Color.WHITE)
		for i in 6:
			var val := i / 5.0
			btn(Rect2(b.position.x + 330 + i * 92, y, 84, 60), str(i * 2), _setv.bind(s[0], val), Art.BLUE if absf(G.settings[s[0]] - val) < .11 else Color("5a6a88"), 20)
		y += 74
	for s in [["cues", "Timing rings", "Shows when to press. Turn off for the hard way."], ["assist", "Relaxed timing", "Wider windows, softer hits."], ["shake", "Screen shake", ""]]:
		Art.text(self, G.bold, Vector2(b.position.x, y + 32), s[1], 22, Color.WHITE)
		Art.text(self, G.font, Vector2(b.position.x, y + 54), s[2], 14, Color(1, 1, 1, .5))
		var on: bool = G.settings[s[0]]
		btn(Rect2(b.position.x + 530, y, 176, 60), "ON" if on else "OFF", _setv.bind(s[0], not on), Color("80e0a0") if on else Color("5a6a88"), 20)
		y += 74
	Art.text(self, G.bold, Vector2(b.position.x, y + 32), "Timing offset  %d ms" % int(G.settings.offset * 1000), 22, Color.WHITE)
	Art.text(self, G.font, Vector2(b.position.x, y + 54), "Raise it if good presses count as late.", 14, Color(1, 1, 1, .5))
	btn(Rect2(b.position.x + 530, y, 84, 60), "-", func(): _setv("offset", clampf(G.settings.offset - .01, -.05, .2)), Art.BLUE, 24)
	btn(Rect2(b.position.x + 622, y, 84, 60), "+", func(): _setv("offset", clampf(G.settings.offset + .01, -.05, .2)), Art.BLUE, 24)
	y += 84
	btn(Rect2(b.position.x, y, 260, 62), "Save now", func():
		G.save_game()
		say("Saved."), Color("80e0a0"))
	btn(Rect2(b.position.x + 276, y, 300, 62), "Save and quit to title", func():
		G.save_game()
		G.main.to_title(), Color("ff9080"), 19)

func _setv(k: String, val) -> void:
	G.settings[k] = val
	G.save_settings()
