class_name CaseFile
extends Ui
## The pause menu: clues, party, flags, items, city map, settings.

signal closed

var tab := "case"
const TABS := [["case", "CASE"], ["party", "PARTY"], ["flags", "FLAGS"], ["items", "ITEMS"], ["map", "MAP"], ["set", "SETTINGS"]]
var note := ""
var note_t := 0.0
var bgs := {}
var pane: Control                # the clue list, clipped so nothing can spill over its edges
var cards: Array = []            # [clue id, height]
var cards_w := 0.0

const HEAD := 112.0              # the open question sits above the clue list

func close() -> void:
	Snd.play("open", -8, .8)
	closed.emit()

func _ready() -> void:
	pane = Control.new()
	pane.clip_contents = true
	pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pane.draw.connect(_draw_clues)
	add_child(pane)
	_layout()

func _process(dt: float) -> void:
	_layout()
	super(dt)
	note_t = maxf(0, note_t - dt)
	pane.queue_redraw()

func tabs_y() -> float:
	return view().y - bot() - 238

func body() -> Rect2:
	return Rect2(18, top() + 18, view().x - 36, tabs_y() - top() - 36)

## Sizes the clue list for the tab, the screen and however many clues there are.
func _layout() -> void:
	var b := body()
	pane.visible = tab == "case"
	pane.position = b.position + Vector2(0, HEAD)
	pane.size = b.size - Vector2(0, HEAD)
	scroll_max = 0
	if tab != "case":
		scroll = 0
		return
	if cards.size() != G.clues.size() or cards_w != b.size.x:
		cards.clear()
		cards_w = b.size.x
		for id in G.clues:
			cards.push_front([id, G.font.get_multiline_string_size(Data.CLUES[id][1], HORIZONTAL_ALIGNMENT_LEFT, b.size.x - 44, 19).y + 66])
	var total := -12.0
	for c in cards:
		total += c[1] + 12
	scroll_max = maxf(0, total - pane.size.y)
	scroll = clampf(scroll, 0, scroll_max)

func _draw() -> void:
	begin()
	var v := view()
	draw_rect(Rect2(Vector2.ZERO, v), Color(.008, .012, .024, .95 * appear))
	var ins := 18.0
	var w := v.x - ins * 2
	# tabs sit at the bottom, under the thumb
	var ty := tabs_y()
	for i in TABS.size():
		var r := Rect2(ins + (i % 3) * (w + 10) / 3, ty + int(i / 3) * 74, (w + 10) / 3 - 10, 64)
		var on: bool = tab == TABS[i][0]
		btn(r, TABS[i][1], func():
			tab = TABS[i][0]
			scroll = 0
			fling = 0
			_layout(), Art.BLUE if on else Color("5a6a88"), 21)
	btn(Rect2(ins, ty + 148, w, 74), "Back to the city" if G.map == "city" else "Back", close, Color("ff7080"), 23)
	var area := body()
	match tab:
		"case": _case(area)
		"party": _party(area)
		"flags": _flags(area)
		"items": _items(area)
		"map": _map(area)
		"set": _settings(area)
	if note_t > 0:
		var ns := fit(G.font, note, 20, w - 40)
		var tw := G.font.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, ns).x + 40
		draw_rect(Rect2(v.x / 2 - tw / 2, ty - 62, tw, 46), Color(.03, .06, .09, .97))
		Art.text(self, G.font, Vector2(v.x / 2, ty - 32), note, ns, Color("a0ffd0"), 1)

func say(s: String) -> void:
	note = s
	note_t = 2.2

func _case(b: Rect2) -> void:
	var goal: String = Data.GOALS[G.stage][0]
	Art.panel(self, Rect2(b.position, Vector2(b.size.x, 92)), Art.AMBER)
	Art.text(self, G.font, b.position + Vector2(22, 32), "OPEN QUESTION", 16, Color(Art.AMBER, .8))
	var cs := "%d clue%s" % [cards.size(), "" if cards.size() == 1 else "s"]
	Art.text(self, G.font, Vector2(b.end.x - 22 - G.font.get_string_size(cs, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x, b.position.y + 32), cs, 16, Color(1, 1, 1, .6))
	Art.text(self, G.bold, b.position + Vector2(22, 68), goal, fit(G.bold, goal, 25, b.size.x - 44), Color.WHITE)
	if scroll_max > 0:
		var y0 := b.position.y + HEAD
		var h := pane.size.y
		var bar := maxf(50, h * h / (h + scroll_max))
		draw_rect(Rect2(b.end.x + 6, y0, 4, h), Color(1, 1, 1, .07))
		draw_rect(Rect2(b.end.x + 6, y0 + (h - bar) * scroll / scroll_max, 4, bar), Color(Art.BLUE, .8))

func _draw_clues() -> void:
	var w := pane.size.x
	if cards.is_empty():
		Art.text(pane, G.font, Vector2(w / 2, 60), "No clues yet.", 20, Color(1, 1, 1, .5), 1)
	var y := -scroll
	for x in cards:
		var c: Array = Data.CLUES[x[0]]
		var r := Rect2(1, y, w - 2, x[1])
		y += x[1] + 12
		if r.end.y < 0 or r.position.y > pane.size.y:
			continue
		pane.draw_rect(r, Color(.035, .05, .085, .95))
		pane.draw_rect(r, Color(.5, .7, 1, .25), false, 1.2)
		pane.draw_rect(Rect2(r.position, Vector2(4, r.size.y)), Color(Art.BLUE, .8))
		Art.text(pane, G.bold, r.position + Vector2(22, 34), c[0], 22, Color("bfe0ff"))
		pane.draw_multiline_string(G.font, r.position + Vector2(22, 63), c[1], HORIZONTAL_ALIGNMENT_LEFT, w - 44, 19, -1, Color(1, 1, 1, .8))
	# cards fade out at an edge that has more behind it
	var bg := Color(.008, .012, .024)
	for i in 14:
		var a := 1 - i / 14.0
		if scroll > 2:
			pane.draw_rect(Rect2(0, i * 3, w, 3), Color(bg, a * minf(1, scroll / 40)))
		if scroll < scroll_max - 2:
			pane.draw_rect(Rect2(0, pane.size.y - i * 3 - 3, w, 3), Color(bg, a * minf(1, (scroll_max - scroll) / 40)))

func _party(b: Rect2) -> void:
	var i := 0
	var h := minf(500, (b.size.y - 16) / 2)
	for p in G.who():
		var d: Dictionary = G.party[p]
		var c: Color = Data.LOOK[d.name].col
		var r := Rect2(b.position.x, b.position.y + i * (h + 16), b.size.x, h)
		Art.panel(self, r, c)
		Art.actor(self, r.position + Vector2(96, 92), Data.LOOK[d.name], 50, t)
		Art.text(self, G.disp, r.position + Vector2(186, 62), d.name, 36, Color.WHITE)
		Art.text(self, G.font, r.position + Vector2(186, 96), "level %d    next %d xp" % [d.lv, G.xp_next(d.lv) - d.xp], 20, Color(1, 1, 1, .75))
		Art.text(self, G.font, r.position + Vector2(186, 126), "investigator, PID 4071" if p == "trace" else "small language model, temp contract", 17, Color(1, 1, 1, .5))
		var rows := [["HP", "%d / %d" % [d.hp, d.mhp]], ["CYCLES", "%d / %d" % [d.cyc, d.mcyc]], ["POW", G.stat(p, "pow")], ["DEF", G.stat(p, "def")], ["SPD", G.stat(p, "spd")], ["PRI", G.stat(p, "nice")]]
		var step := minf(50, (h - 190) / 5)
		for k in rows.size():
			var q := r.position + Vector2(36, 182 + k * step)
			draw_line(q + Vector2(0, 11), q + Vector2(r.size.x - 72, 11), Color(c, .15), 1)
			Art.text(self, G.font, q, rows[k][0], 22, Color(c.lerp(Color.WHITE, .3), .9))
			Art.text(self, G.bold, Vector2(r.end.x - 190, q.y), str(rows[k][1]), 24, Color.WHITE)
		i += 1

func _flags(b: Rect2) -> void:
	Art.text(self, G.bold, b.position + Vector2(0, 24), "In use: %d of %d" % [G.equipped.size(), G.slots()], 22, Color.WHITE)
	Art.text(self, G.font, b.position + Vector2(0, 52), "Flags change how you both fight. Tap one to switch it.", 18, Color(1, 1, 1, .7))
	if G.flag_gear.is_empty():
		Art.text(self, G.font, b.get_center(), "None yet. People give them to you when you help.", 19, Color(1, 1, 1, .5), 1)
	var fh := minf(94, (b.size.y - 70) / 10)
	for i in G.flag_gear.size():
		var id: String = G.flag_gear[i]
		var on := G.equipped.has(id)
		var r := Rect2(b.position.x, b.position.y + 70 + i * fh, b.size.x, fh - 10)
		btn(r, "", _toggle.bind(id), Color("80e0a0") if on else Color("5a6a88"))
		Art.text(self, G.bold, r.position + Vector2(20, fh * .36), Data.FLAGS[id][0], 23, Color.WHITE)
		Art.text(self, G.font, r.position + Vector2(20, fh * .69), Data.FLAGS[id][1], fit(G.font, Data.FLAGS[id][1], 18, r.size.x - 140), Color(1, 1, 1, .7))
		toggle(Vector2(r.end.x - 100, r.get_center().y), on, id)

func _toggle(id: String) -> void:
	if G.equipped.has(id):
		G.equipped.erase(id)
	elif G.equipped.size() < G.slots():
		G.equipped.append(id)
	else:
		say("Only %d at a time. Turn one off first." % G.slots())

func _items(b: Rect2) -> void:
	Art.text(self, G.bold, b.position + Vector2(0, 24), "%d tokens     parity bits %d" % [G.tokens, G.bits], 22, Art.AMBER)
	var i := 0
	for id in G.items:
		var r := Rect2(b.position.x, b.position.y + 46 + i * 92, b.size.x, 80)
		var use: bool = id in ["hotfix", "servicepack", "java"]
		btn(r, "", _use.bind(id) if use else func(): say(Data.ITEMS[id][1]), Color("80e0a0") if use else Color("5a6a88"))
		Art.text(self, G.bold, r.position + Vector2(20, 33), "%s  x%d" % [Data.ITEMS[id][0], G.items[id]], 23, Color.WHITE)
		Art.text(self, G.font, r.position + Vector2(20, 62), Data.ITEMS[id][1], 18, Color(1, 1, 1, .7))
		if use:
			Art.text(self, G.bold, Vector2(r.end.x - 62, r.position.y + 33), "USE", 20, Color("80ffb0"))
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
	var k := b.size.x / cb.size.x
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
		Art.text(self, G.disp, o + Vector2(d[1].get_center().x, d[1].position.y + 190) * k, d[0], 19, Color(d[2].lerp(Color.WHITE, .3), .95), 1)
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
	# under the map: what the marks mean, and where to go next
	var y := o.y + cb.end.y * k + 44
	Art.text(self, G.font, Vector2(b.position.x, y), "NEXT", 16, Color(Art.AMBER, .8))
	var goal: String = Data.GOALS[G.stage][0]
	y += 10 + para(Vector2(b.position.x, y + 8), goal, b.size.x, 23, Color.WHITE, G.bold)
	for x in [[Color.WHITE, "You"], [Art.AMBER, "Where the case leads"], [City.CYAN, "System Bus stop"]]:
		y += 38
		draw_circle(Vector2(b.position.x + 10, y - 7), 6, x[0])
		Art.text(self, G.font, Vector2(b.position.x + 32, y), x[1], 19, Color(1, 1, 1, .75))

func _settings(b: Rect2) -> void:
	var y := b.position.y
	var x := b.position.x
	var gray := Color("5a6a88")
	for s in [["music", "Music"], ["sfx", "Sound"]]:
		Art.text(self, G.bold, Vector2(x, y + 26), s[1], 23, Color.WHITE)
		var bw := (b.size.x + 10) / 6
		for i in 6:
			var val := i / 5.0
			btn(Rect2(x + i * bw, y + 40, bw - 10, 64), str(i * 2), _setv.bind(s[0], val), Art.BLUE if absf(G.settings[s[0]] - val) < .09 else gray, 21)
		y += 126
	for s in [["cues", "Timing rings", "Show when to press"], ["assist", "Relaxed timing", "Wider windows, softer hits"], ["shake", "Screen shake", "Rumble on big hits"]]:
		Art.text(self, G.bold, Vector2(x, y + 28), s[1], 23, Color.WHITE)
		Art.text(self, G.font, Vector2(x, y + 55), s[2], 17, Color(1, 1, 1, .55))
		var on: bool = G.settings[s[0]]
		hit(Rect2(x, y - 6, b.size.x, 78), _setv.bind(s[0], not on))
		toggle(Vector2(b.end.x - 100, y + 33), on, s[0])
		y += 84
	Art.text(self, G.bold, Vector2(x, y + 28), "Timing offset  %d ms" % int(round(G.settings.offset * 1000)), 23, Color.WHITE)
	Art.text(self, G.font, Vector2(x, y + 55), "Raise it if good presses count as late", 17, Color(1, 1, 1, .55))
	btn(Rect2(b.end.x - 184, y, 87, 66), "-", func(): _setv("offset", clampf(G.settings.offset - .01, -.05, .2)), Art.BLUE, 26)
	btn(Rect2(b.end.x - 87, y, 87, 66), "+", func(): _setv("offset", clampf(G.settings.offset + .01, -.05, .2)), Art.BLUE, 26)
	y += 100
	btn(Rect2(x, y, b.size.x * .4, 70), "Save now", func():
		G.save_game()
		say("Saved."), Color("80e0a0"))
	btn(Rect2(x + b.size.x * .4 + 12, y, b.size.x * .6 - 12, 70), "Save and quit to title", func():
		G.save_game()
		G.main.to_title(), Color("ff9080"), 21)

func _setv(k: String, val) -> void:
	G.settings[k] = val
	G.save_settings()
