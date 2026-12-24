class_name CaseFile
extends Ui
## The pause menu: clues, party, flags, items, city map, settings.

signal closed

var tab := "case"
const TABS := [["case", "CASES"], ["party", "PARTY"], ["flags", "FLAGS"], ["items", "ITEMS"], ["map", "MAP"], ["set", "SETTINGS"]]
var note := ""
var note_t := 0.0
var pane: Control                # the case log, clipped so nothing can spill over its edges
var shelf := "open"              # open or closed cases
var case := ""                   # the case being read, or "" for the list
var rows: Array = []             # what the pane shows: [kind, height, ...]
var rows_for := ""
var list_scroll := 0.0

const HEAD := 82.0               # the buttons above the log

## While the screen is changing over to practice or the title, taps wait.
func handles() -> bool:
	return super() and not G.main.moving

func close() -> void:
	Snd.play("open", -8, .8)
	closed.emit()

func _ready() -> void:
	pane = Control.new()
	pane.clip_contents = true
	pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pane.draw.connect(_draw_log)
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

## Goes one step back; false when there is nowhere left to go back to.
func back() -> bool:
	if tab == "case" and case != "":
		_read("")
		return true
	return false

func _read(id: String) -> void:
	if id != "":
		list_scroll = scroll
		G.case_seen[id] = Cases.mark(id)
	case = id
	fling = 0
	_layout()
	scroll = 0.0 if id != "" else minf(list_scroll, scroll_max)

func _shelve(s: String) -> void:
	shelf = s
	scroll = 0
	fling = 0

func _follow(id: String) -> void:
	G.follow = "main" if G.follow == id else id
	if id != "main" and G.follow == "main":
		say("The arrow points to the main case again.")
	else:
		say("The arrow now points to this case.")

func _high(s: String, w: float, size: int, f: Font = null) -> float:
	return (f if f else G.font).get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, w, size).y

## Lays the log out as a stack of blocks for this tab, screen and state of the cases.
func _layout() -> void:
	var b := body()
	pane.visible = tab == "case"
	pane.position = b.position + Vector2(0, HEAD)
	pane.size = b.size - Vector2(0, HEAD)
	scroll_max = 0
	if tab != "case":
		scroll = 0
		return
	var key := "%s|%s|%s|%d|%d|%d|%s" % [case, shelf, b.size.x, G.stage, G.flags.size(), G.clues.size(), [G.bits, G.items.has("duck"), G.case_order]]
	if key != rows_for:
		rows_for = key
		rows = _index() if case == "" else _pages(case)
	var total := 0.0
	for r in rows:
		total += r[1]
	scroll_max = maxf(0, total - pane.size.y)
	scroll = clampf(scroll, 0, scroll_max)

## The list: the main case, then side cases.
func _index() -> Array:
	var w := pane.size.x
	var a := []
	var ids := Cases.list(shelf)
	a.append(["head", 44, "MAIN CASE"])
	if ids.has("main"):
		a.append(["case", 118 + _high(Cases.now("main") if shelf == "open" else Cases.MAIN[-1][1], w - 150, 19), "main"])
	else:
		a.append(["text", 64, "Closed. The city stays open." if shelf == "open" else "Still open.", 19, .5])
	a.append(["head", 52, "SIDE CASES"])
	for id in ids:
		if id != "main":
			a.append(["case", 118 + _high(Cases.now(id), w - 150, 19), id])
	if ids.size() - int(ids.has("main")) == 0:
		var s := "None at the moment." if shelf == "open" else "None closed yet."
		a.append(["text", 50, s, 19, .5])
	if shelf == "open":
		var n := Cases.unheard()
		if n > 0 and G.stage > 0:
			var s := "%d %s in the city could use a detective. Talk to people." % [n, "more person" if n == 1 else "more people"]
			a.append(["text", 26 + _high(s, w - 8, 18), s, 18, .45])
	return a

## One case, split into its details.
func _pages(id: String) -> Array:
	var w := pane.size.x
	var a := []
	var open := Cases.state(id) == "open"
	var k := Cases.step(id)
	var about: String = Cases.ABOUT if id == "main" else Cases.side(id)[4]
	a.append(["title", 128 + _high(about, w - 44, 19), id, about])
	if open:
		var parts := Cases.parts(id)
		a.append(["now", 74 + _high(Cases.now(id), w - 44, 23, G.bold) + parts.size() * 32 + (8 if parts.size() else 0), Cases.now(id), parts])
	elif id != "main":
		var s := Cases.side(id)
		a.append(["end", 60 + _high(s[6], w - 44, 19) + (34 if s[7] != "" else 0), s[6], s[7]])
	if id == "main":
		var ch := ""
		for i in range(k - 1, -1, -1):
			if Cases.MAIN[i][0] != ch:
				ch = Cases.MAIN[i][0]
				a.append(["head", 52, "CHAPTER " + ch])
			a.append(["done", 24 + _high(Cases.MAIN[i][1], w - 62, 19), Cases.MAIN[i][1]])
	else:
		var st: Array = Cases.side(id)[5]
		if k > 0:
			a.append(["head", 52, "DONE"])
		for i in range(k - 1, -1, -1):
			a.append(["done", 24 + _high(st[i][0], w - 62, 19), st[i][0]])
	var ev := Cases.evidence(id)
	if not ev.is_empty():
		a.append(["head", 52, "EVIDENCE  (%d)" % ev.size()])
		for i in range(ev.size() - 1, -1, -1):
			var c: Array = Data.CLUES[ev[i]]
			a.append(["clue", 78 + _high(c[1], w - 44, 19), c])
	return a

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
			case = ""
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
	if case == "":
		var w := (b.size.x - 10) / 2
		for i in 2:
			var id: String = ["open", "closed"][i]
			btn(Rect2(b.position.x + i * (w + 10), b.position.y, w, 64), "%s  %d" % [id.to_upper(), Cases.list(id).size()], _shelve.bind(id), Art.AMBER if shelf == id else Color("5a6a88"), 21)
	else:
		btn(Rect2(b.position.x, b.position.y, 200, 64), "<  All cases", _read.bind(""), Art.BLUE, 20)
		if Cases.state(case) == "open":
			var on := Cases.following() == case
			var r := Rect2(b.end.x - 260, b.position.y, 260, 64)
			Art.text(self, G.bold, r.position + Vector2(20, 40), "Follow", 20, Color(1, 1, 1, .9))
			toggle(Vector2(r.end.x - 100, r.get_center().y), on, "follow_" + case)
			if case != "main" or not on:
				hit(r, _follow.bind(case))
	# taps land on whatever part of a case is inside the window
	var y := pane.position.y - scroll
	for x in rows:
		if x[0] == "case":
			var r := Rect2(pane.position.x, y, pane.size.x, x[1] - 14).intersection(pane.get_rect())
			if r.size.y > 20:
				hit(r, _read.bind(x[2]))
		y += x[1]
	if scroll_max > 0:
		var h := pane.size.y
		var bar := maxf(50, h * h / (h + scroll_max))
		draw_rect(Rect2(b.end.x + 6, pane.position.y, 4, h), Color(1, 1, 1, .07))
		draw_rect(Rect2(b.end.x + 6, pane.position.y + (h - bar) * scroll / scroll_max, 4, bar), Color(Art.BLUE, .8))

func _wrap(p: Vector2, s: String, w: float, size: int, col: Color, f: Font = null) -> void:
	pane.draw_multiline_string(f if f else G.font, p + Vector2(0, size), s, HORIZONTAL_ALIGNMENT_LEFT, w, size, -1, col)

func _tick(p: Vector2, done: bool, c: Color) -> void:
	pane.draw_rect(Rect2(p, Vector2(20, 20)), Color(c, .16 if done else .05))
	pane.draw_rect(Rect2(p, Vector2(20, 20)), Color(c, .9 if done else .5), false, 1.5)
	if done:
		pane.draw_polyline(PackedVector2Array([p + Vector2(4, 10), p + Vector2(9, 15), p + Vector2(17, 4)]), c, 3, true)

func _tint(id: String) -> Color:
	if id == "main":
		return Art.AMBER
	return Data.LOOK[Cases.side(id)[2]].col

func _card(r: Rect2, c: Color, fill := .06) -> void:
	pane.draw_rect(r, Color(.02 + c.r * fill, .03 + c.g * fill, .055 + c.b * fill, .97))
	pane.draw_rect(r, Color(c, .35), false, 1.2)
	pane.draw_rect(Rect2(r.position, Vector2(4, r.size.y)), Color(c, .9))

func _face(id: String, p: Vector2, r: float) -> void:
	Art.actor(pane, p, Data.LOOK["CANARY" if id == "main" else Cases.side(id)[2]], r, t, {"shadow": false})
	pane.draw_set_transform(Vector2.ZERO)

func _draw_log() -> void:
	var w := pane.size.x
	var green := Color("80e0a0")
	var y := -scroll
	for x in rows:
		var p := Vector2(1, y)
		y += x[1]
		if y < 0 or p.y > pane.size.y:
			continue
		match x[0]:
			"head":
				Art.text(pane, G.font, p + Vector2(2, x[1] - 16), x[2], 16, Color(.65, .78, 1, .8))
				var tw := G.font.get_string_size(x[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
				pane.draw_line(p + Vector2(tw + 16, x[1] - 21), Vector2(w - 2, p.y + x[1] - 21), Color(.65, .78, 1, .18), 1)
			"text":
				_wrap(p + Vector2(4, 8), x[2], w - 8, x[3], Color(1, 1, 1, x[4]))
			"case":
				var id: String = x[2]
				var open := Cases.state(id) == "open"
				var c := _tint(id)
				var r := Rect2(p, Vector2(w - 2, x[1] - 14))
				_card(r, c if open else c.lerp(Color(.4, .45, .55), .6), .09 if id == "main" else .05)
				_face(id, r.position + Vector2(54, 54), 25)
				Art.text(pane, G.bold, r.position + Vector2(104, 38), Cases.title(id), fit(G.bold, Cases.title(id), 24, w - 230), Color.WHITE)
				if Cases.is_new(id):
					var q := r.position + Vector2(r.size.x - 62, 30)
					pane.draw_rect(Rect2(q - Vector2(24, 13), Vector2(48, 24)), Color(Art.BLUE, .9))
					Art.text(pane, G.bold, q + Vector2(0, 5), "NEW", 15, Color(.02, .04, .08), 1)
				var s: String = Cases.MAIN[-1][1] if id == "main" and not open else Cases.now(id)
				_wrap(r.position + Vector2(104, 50), s, w - 150, 19, Color(1, 1, 1, .82))
				# how far along it is
				var n := Cases.steps(id)
				var k := Cases.step(id)
				var by := r.end.y - 26
				var seg := minf(46, (w - 330) / n)
				for i in n:
					pane.draw_rect(Rect2(r.position.x + 104 + i * seg, by, seg - 4, 6), Color(c, .95) if i < k else Color(1, 1, 1, .14))
				var tag := "" if open else "CLOSED"
				if open and Cases.following() == id:
					tag = "FOLLOWING"
				if tag != "":
					Art.text(pane, G.bold, Vector2(r.end.x - 22 - G.bold.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x, by + 9), tag, 15, Color(c if open else green, .95))
				var a := Vector2(r.end.x - 24, r.position.y + 66)
				pane.draw_polyline(PackedVector2Array([a + Vector2(-6, -9), a + Vector2(3, 0), a + Vector2(-6, 9)]), Color(1, 1, 1, .5), 2.5, true)
			"title":
				var id: String = x[2]
				var open := Cases.state(id) == "open"
				_face(id, p + Vector2(48, 48), 32)
				Art.text(pane, G.disp, p + Vector2(104, 44), Cases.title(id), fit(G.disp, Cases.title(id), 34, w - 250), Color.WHITE)
				Art.text(pane, G.font, p + Vector2(104, 72), "Main case" if id == "main" else "Side case, for " + Cases.side(id)[2], 17, Color(_tint(id).lerp(Color.WHITE, .2), .9))
				# a rubber stamp, not quite straight
				var c := Art.AMBER if open else green
				pane.draw_set_transform(p + Vector2(w - 70, 38), -.10)
				pane.draw_rect(Rect2(-58, -21, 116, 42), Color(c, .10))
				pane.draw_rect(Rect2(-58, -21, 116, 42), Color(c, .85), false, 3)
				Art.text(pane, G.disp, Vector2(0, 9), "OPEN" if open else "CLOSED", 26, Color(c, .95), 1)
				pane.draw_set_transform(Vector2.ZERO)
				_wrap(p + Vector2(4, 98), x[3], w - 44, 19, Color(1, 1, 1, .75))
			"now":
				var r := Rect2(p, Vector2(w - 2, x[1] - 12))
				_card(r, Art.AMBER, .10)
				Art.text(pane, G.font, r.position + Vector2(22, 30), "NOW", 16, Color(Art.AMBER, .9))
				_wrap(r.position + Vector2(22, 38), x[2], w - 44, 23, Color.WHITE, G.bold)
				var py: float = r.end.y - 14 - x[3].size() * 32
				for q in x[3]:
					_tick(Vector2(r.position.x + 24, py + 4), q[1], green if q[1] else Color.WHITE)
					Art.text(pane, G.font, Vector2(r.position.x + 58, py + 21), q[0], 19, Color(1, 1, 1, .55 if q[1] else .92))
					py += 32
			"end":
				var r := Rect2(p, Vector2(w - 2, x[1] - 12))
				_card(r, green, .08)
				Art.text(pane, G.font, r.position + Vector2(22, 30), "HOW IT ENDED", 16, Color(green, .9))
				_wrap(r.position + Vector2(22, 36), x[2], w - 44, 19, Color(1, 1, 1, .92))
				if x[3] != "":
					Art.text(pane, G.bold, Vector2(r.position.x + 22, r.end.y - 14), "Paid: " + x[3], fit(G.bold, "Paid: " + x[3], 18, w - 44), Art.AMBER)
			"done":
				_tick(p + Vector2(8, 5), true, green)
				_wrap(p + Vector2(44, 2), x[2], w - 62, 19, Color(1, 1, 1, .72))
			"clue":
				var r := Rect2(p, Vector2(w - 2, x[1] - 12))
				_card(r, Art.BLUE, .03)
				Art.text(pane, G.bold, r.position + Vector2(22, 34), x[2][0], 22, Color("bfe0ff"))
				_wrap(r.position + Vector2(22, 44), x[2][1], w - 44, 19, Color(1, 1, 1, .8))
	# blocks fade out at an edge that has more behind it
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
	var tf := CityMap.draw(self, b.position, b.size.x)
	var k := tf.x.x
	var o := tf.origin
	for s in City.BUS:
		draw_rect(Rect2(o + s[1] * k - Vector2(5, 5), Vector2(10, 10)), City.CYAN)
	if G.stage < 13 and G.stage >= 3:
		for x in City.BAD:
			if G.stage >= x[2]:
				draw_circle(o + x[0] * k, x[1] * k, Color(0, 0, 0, .9))
	for id in Cases.list("open"):
		for g in Cases.points(id):
			if g[0] == "city":
				if id == "main":
					draw_arc(o + g[1] * k, 9 + 3 * sin(t * 4), 0, TAU, 24, Art.AMBER, 3, true)
				else:
					draw_arc(o + g[1] * k, 7, 0, TAU, 20, Color("ff8fd0"), 2.5, true)
	var me: Vector2 = G.pos if G.map == "city" else Data.street_door(G.map)
	draw_circle(o + me * k, 6, Color.WHITE)
	draw_arc(o + me * k, 6 + fmod(t * 14, 16), 0, TAU, 24, Color(Art.BLUE, 1 - fmod(t * 14, 16) / 16), 2, true)
	# under the map: what the marks mean, and where to go next
	var y := o.y + cb.end.y * k + 44
	Art.text(self, G.font, Vector2(b.position.x, y), "NEXT", 16, Color(Art.AMBER, .8))
	var goal := Cases.now(Cases.following())
	y += 10 + para(Vector2(b.position.x, y + 8), goal, b.size.x, 23, Color.WHITE, G.bold)
	for x in [[Color.WHITE, "You"], [Art.AMBER, "Main case"], [Color("ff8fd0"), "Side cases"], [City.CYAN, "System Bus stop"]]:
		y += 38
		draw_circle(Vector2(b.position.x + 10, y - 7), 6, x[0])
		Art.text(self, G.font, Vector2(b.position.x + 32, y), x[1], 19, Color(1, 1, 1, .75))

func _settings(b: Rect2) -> void:
	var y := b.position.y
	var x := b.position.x
	var gray := Color("5a6a88")
	btn(Rect2(x, y, b.size.x, 74), "", G.main.practice, Art.BLUE)
	Art.text(self, G.bold, Vector2(x + 22, y + 32), "Combat practice", 23, Color.WHITE)
	Art.text(self, G.font, Vector2(x + 22, y + 58), "Try every move%s. No XP, nothing used up." % (" with TEMP" if G.has_temp else ""), 17, Color(1, 1, 1, .7))
	y += 100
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
