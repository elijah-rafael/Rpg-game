class_name Hud
extends Ui
## Floating stick, speech bubble, objective, and the case file button.

var stick_id := -1
var origin := Vector2.ZERO
var stick := Vector2.ZERO
var moved := false
var press_t := 0.0
var bubble := Rect2()
var bub_a := 0.0
var pulse := 0.0
var place := ""
var place_sub := ""
var place_t := 0.0
const SHOWN := 4                 # pop-ups at a time
var toasts: Array = []           # [text, seconds left]
var tip := ""
var tip_t := 0.0

const REACH := 88.0
const REACHABLE := 104.0         # how near somebody has to be to be tapped without having the bubble
var beside_taps: Array = []
var idle := 0.0                  # how long since anything new turned up in the alley
var found := -1
var cheer_t := -1.0             # since a new level went off in the street, or -1
var cheers := false              # there is one to celebrate, as soon as nobody is talking
var asked := false               # the hint about the ping is up, and stays up until it has been done
var waved := false               # show a finger tapping

func objective_pulse() -> void:
	pulse = 4.0

var place_c := Color.WHITE

func show_place(a: String, b: String, c := Color.WHITE) -> void:
	place = a
	place_c = c
	place_sub = b
	place_t = 3.2

## A new level from something other than a fight.
func cheer() -> void:
	cheers = true

func handles() -> bool:
	return visible and G.main.world != null and not G.main.world.busy and not G.main.moving

func release() -> void:
	stick_id = -1
	stick = Vector2.ZERO
	if G.main.world:
		G.main.world.move = Vector2.ZERO

func _input(e: InputEvent) -> void:
	if not handles():
		if stick_id >= 0:
			release()
		if visible and G.main.world and G.main.world.riding and e is InputEventScreenTouch and e.pressed:
			G.main.world.rides.skip = true
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			for h in hits:
				if h[0].has_point(e.position):
					Snd.play("tick", -8)
					h[1].call()
					get_viewport().set_input_as_handled()
					return
			if stick_id < 0:
				stick_id = e.index
				origin = e.position
				stick = Vector2.ZERO
				moved = false
				press_t = t
		elif e.index == stick_id:
			var quick: bool = not moved and t - press_t < .35 and not e.canceled
			release()
			if quick:
				G.main.world.ping()
	elif e is InputEventScreenDrag and e.index == stick_id:
		var d: Vector2 = e.position - origin
		if d.length() > 14:
			moved = true
		if d.length() > REACH:
			# the pad follows a thumb that slides away
			origin = e.position - d.normalized() * REACH
			d = e.position - origin
		stick = d / REACH
		G.main.world.move = Vector2.ZERO if d.length() < 12 else stick.normalized() * clampf((d.length() - 6) / (REACH * .62), .25, 1)

func _process(dt: float) -> void:
	super(dt)
	pulse = maxf(0, pulse - dt)
	place_t = maxf(0, place_t - dt)
	tip_t = maxf(0, tip_t - dt)
	if visible and handles():
		for x in toasts.slice(0, SHOWN):
			x[1] -= dt
	toasts = toasts.filter(func(x): return x[1] > 0)
	var w = G.main.world
	if cheers and visible and handles() and w:
		cheers = false
		cheer_t = 0.0
		Snd.play("fanfare", -5)
	elif cheer_t >= 0:
		cheer_t += dt
		if cheer_t > 3.4 or not handles():
			cheer_t = -1.0
	_teach(w, dt)
	bub_a = move_toward(bub_a, 1.0 if w and w.near and handles() else 0.0, dt * 7)
	if w and stick_id < 0 and handles() and not G.testing:
		# keyboard, for desktop testing only
		var k := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
		w.move = k.limit_length(1)

## The alley is the tutorial: one short line at a time, until the player does it.
func _teach(w, dt: float) -> void:
	waved = false
	if w == null or not w.in_alley():
		asked = false
		return
	if not handles():
		return
	var n: int = Cases.parts("main").filter(func(j): return j[1]).size()
	idle += dt
	if n != found:
		found = n
		idle = 0
	if w.move.length() > .1:
		G.flags["walked"] = true
	var s := ""
	var badge = w.find("badge")
	# the ping comes last: when everything else is ticked, when the story speaks of it, or when nothing happens for a while
	if n == 3 or idle > 14 or G.flags.has("told_ping"):
		asked = true
	if G.flags.has("clue_badge"):
		asked = false
	if not G.flags.has("walked"):
		s = "Drag to walk."
	elif n == 0 and w.near:
		s = "Tap the bubble."
	elif badge and badge.visible and badge.revealed > 0:
		s = "There. Pick it up."
	elif asked:
		s = "Tap an empty spot to ping for hidden things."
		waved = stick_id < 0
	if s != "":
		tip = s
		tip_t = 1.0

func _draw() -> void:
	begin()
	var v := view()
	var w = G.main.world
	if w == null:
		return
	var ins := 16.0
	var tp := top() + 14
	var free: bool = not w.busy
	if w.riding and not w.rides.skip:
		Art.text(self, G.font, Vector2(v.x / 2, v.y - bot() - 40), "tap to skip", 17, Color(1, 1, 1, .55), 1)
	if free:
		# what to do next, for every case that has an arrow
		var hot := clampf(pulse, 0, 1)
		var gw := v.x - ins * 2 - 140
		var y0 := tp
		var on := Cases.followed()
		for id in on:
			var g := Cases.now(id)
			if id != "main" or w.in_alley():
				for j in Cases.parts(id):
					g += "\n%s %s" % ["[x]" if j[1] else "[ ]", j[0]] if w.in_alley() else "\n" + j[0]
			var gh := G.font.get_multiline_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, gw, 20).y
			var tw := minf(gw, G.font.get_multiline_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, gw, 20).x + 4)
			draw_rect(Rect2(ins, y0, tw + 32, gh + 16), Color(.02, .03, .055, .72))
			draw_rect(Rect2(ins, y0, 4, gh + 16), Color(_tint(id), .6 + .4 * hot))
			para(Vector2(ins + 18, y0 + 5), g, gw, 20, Color(1, 1, 1, .85).lerp(_tint(id), hot * (.5 + .5 * sin(t * 8))))
			y0 += gh + 22
		# case file
		var br := Rect2(v.x - ins - 80, tp, 80, 80)
		Art.panel(self, br, Color("8fb8e8"), Color(.03, .045, .08, .85), 10)
		for i in 3:
			draw_rect(Rect2(br.position + Vector2(23, 25 + i * 13), Vector2(34, 4)), Color(.8, .9, 1, .85))
		hit(br.grow(10), G.main.open_menu)
		for id in on:
			_goal_arrow(w, v, id)
	if w.near and handles():
		# somebody else within reach can be tapped as well: two who stand close together must not hide one another.
		# After the bubble, because whichever comes first is asked first
		var close: Array = w.ents.filter(func(e): return e == w.near or e.can_use() and e.position.distance_to(w.player.position) - (e.r - 21) < REACHABLE and w.reaches(w.player.position, e))
		for e in close:
			beside_taps.append([_body(w, e, close), func(): w.interact(e)])
	if bub_a > 0 and w.near:
		_bubble(w)
	hits.append_array(beside_taps)
	if bub_a > 0 and w.near and handles():
		# between the bubble and the one it belongs to there is nobody else to mean
		hit(bubble.grow(16).merge(_body(w, w.near, [])), func(): w.interact(w.near))
	beside_taps.clear()
	if stick_id >= 0 and (moved or t - press_t > .18):
		draw_circle(origin, REACH, Color(.3, .6, 1, .06))
		draw_arc(origin, REACH, 0, TAU, 48, Color(.5, .75, 1, .35), 2, true)
		draw_arc(origin, REACH * .5, 0, TAU, 36, Color(.5, .75, 1, .12), 1.5, true)
		var kp := origin + stick.limit_length(1) * REACH
		draw_circle(kp, 34, Color(.35, .65, 1, .20))
		Art.neon(self, Art.closed(Transform2D(0, kp) * Art.shape("square", 26)), Art.BLUE, 2)
	if cheer_t >= 0:
		var a := clampf((3.4 - cheer_t) * 2, 0, 1)
		var cols := G.who().map(func(p): return Data.LOOK[G.party[p].name].col)
		var o: Vector2 = w.to_screen(w.player.position)
		Cheer.behind(self, o, 150, cheer_t, cols, a * .8)
		Cheer.bits(self, o, 120, cheer_t, cols)
		Cheer.words(self, G.disp, o + Vector2(0, -118), "LEVEL %d" % G.party.trace.lv, 64, cheer_t, .15, Color(Cheer.GOLD, a))
	if place_t > 0:
		var a := minf(1, minf(place_t, (3.2 - place_t) * 3))
		Art.text(self, G.disp, Vector2(v.x / 2, tp + 170), place, fit(G.disp, place, 48, v.x - 60), Color(1, 1, 1, .9 * a), 1)
		if place_c == Color.WHITE:
			Art.text(self, G.font, Vector2(v.x / 2, tp + 202), place_sub, 19, Color(Color(.8, .9, 1).lerp(Color.WHITE, .25), .9 * a), 1)
		else:
			# a warning, not to be missed
			var ww := G.disp.get_string_size(place_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x + 36
			var wr := Rect2(v.x / 2 - ww / 2, tp + 184, ww, 42)
			draw_rect(wr, Color(.10, .015, .025, .9 * a))
			draw_rect(wr, Color(place_c, a * (.7 + .3 * sin(t * 8))), false, 2)
			Art.text(self, G.disp, Vector2(v.x / 2, tp + 216), place_sub, 32, Color(place_c, a), 1)
	var y := tp + 230
	for x in toasts.slice(0, SHOWN):
		var a := clampf(x[1], 0, 1)
		var tw := minf(v.x - 100, G.font.get_string_size(x[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 2)
		var th := G.font.get_multiline_string_size(x[0], HORIZONTAL_ALIGNMENT_CENTER, tw, 20).y
		var r := Rect2(v.x / 2 - tw / 2 - 18, y, tw + 36, th + 14)
		draw_rect(r, Color(.02, .035, .06, .92 * a))
		draw_rect(r, Color("7fe0b0", .6 * a), false, 1.5)
		draw_multiline_string(G.font, r.position + Vector2(18, 7 + G.font.get_ascent(20)), x[0], HORIZONTAL_ALIGNMENT_CENTER, tw, 20, -1, Color(.85, 1, .93, a))
		y += r.size.y + 7
	if waved and free:
		# a finger, tapping
		var o := Vector2(v.x / 2, v.y - bot() - 190)
		for i in 2:
			var k := fposmod(t * .8 + i * .5, 1.0)
			draw_arc(o, 18 + 70 * k, 0, TAU, 40, Color(Art.BLUE, .8 * (1 - k)), 3, true)
		draw_circle(o, 15 + 3 * sin(t * 5), Color(.85, .94, 1, .85))
	if tip_t > 0 and free:
		var a := clampf(tip_t, 0, 1)
		var tw := v.x - 60
		var th := G.font.get_multiline_string_size(tip, HORIZONTAL_ALIGNMENT_CENTER, tw - 40, 20).y
		var r := Rect2(v.x / 2 - tw / 2, v.y - bot() - th - 70, tw, th + 28)
		draw_rect(r, Color(.03, .05, .09, .88 * a))
		draw_rect(r, Color(Art.BLUE, .5 * a), false, 1.5)
		draw_multiline_string(G.font, r.position + Vector2(20, 32), tip, HORIZONTAL_ALIGNMENT_CENTER, tw - 40, 20, -1, Color(.85, .93, 1, a))

var beside := 1.0                # which side of a door the bubble is on, where it can't be above it

## Where the middle of the bubble goes, and which way its point sticks out. The point always touches what it is about.
func bubble_at(w, e: Ent) -> Array:
	var z: float = w.zoom
	var p: Vector2 = w.to_screen(e.position) + Vector2(0, -e.r - 62)
	var tip := Vector2.DOWN
	if e.on_roof():
		# a street door: on top of the little picture in front of it, or on the lintel if the door faces down the screen
		var pic: Vector2 = w.to_screen(e.position + e.d.out * 44)
		p = pic - Vector2(0, 15 * z + 42)
		var low := p.y
		if e.d.out.y > .5:
			p.y = minf(low, w.to_screen(e.position).y - 42)
		# not on the name of the house: lower, or beside the picture, on the side where the hero isn't
		var under := _name_end(w, p)
		if under > -INF:
			p.y = maxf(p.y, under + 38)
			if p.y > low or _name_end(w, Vector2(p.x, low)) > -INF:
				var off: float = w.player.position.x - (e.position + e.d.out * 44).x
				if absf(off) > 12:
					beside = -signf(off)
				var gap := Vector2(15 * z + 60, 3)
				if _name_end(w, pic + gap * Vector2(beside, 1)) > -INF:
					beside = -beside
				p = pic + gap * Vector2(beside, 1)
				tip = Vector2(-beside, 0)
	return [Vector2(clampf(p.x, 80, get_viewport_rect().size.x - 80), maxf(p.y, top() + 190)), tip]

## The lower edge of the name on a roof that a bubble here would cover, or -INF if there is none.
func _name_end(w, p: Vector2) -> float:
	for l: RoofSign in w.view.roofs.values():
		var m: Vector2 = RoofSign.room(l.lines, l.sz) * l.scale.x * w.zoom
		var o: Vector2 = w.to_screen(l.position)
		if l.visible and Rect2(o - m / 2, m).intersects(Rect2(p - Vector2(46, 34), Vector2(92, 62))):
			return o.y + m.y / 2
	return -INF

func _bubble(w) -> void:
	var e: Ent = w.near
	var spot := bubble_at(w, e)
	var tip: Vector2 = spot[1]
	var p: Vector2 = spot[0] + tip * (sin(t * 3) * 3 - 3)
	var k := .6 + .4 * bub_a
	var c: Color = e.look.get("col", w.door_color(e)) if e.d.t == "npc" else (Art.BLUE if e.d.t == "obj" else w.door_color(e))
	var r := Rect2(p - Vector2(46, 34) * k, Vector2(92, 62) * k)
	bubble = r
	Art.halo(self, p, 90, Color(c, .22 * bub_a))
	Art.panel(self, r, c, Color(.04, .06, .10, .96 * bub_a), 10)
	var edge := Vector2(p.x, r.end.y) if tip.y > 0 else Vector2(r.get_center().x + tip.x * r.size.x / 2, r.get_center().y)
	draw_colored_polygon(PackedVector2Array([edge - tip.orthogonal() * 9, edge + tip.orthogonal() * 9, edge + tip * 12]), Color(c, .9 * bub_a))
	var o := p + Vector2(0, -3)
	var wh := Color(1, 1, 1, bub_a)
	match e.icon():
		"talk":
			for i in 3:
				draw_circle(o + Vector2((i - 1) * 18, sin(t * 5 - i * .8) * 2.5), 5, wh)
		"look":
			draw_arc(o + Vector2(-3, -3), 11, 0, TAU, 24, wh, 3, true)
			draw_line(o + Vector2(5, 5), o + Vector2(14, 14), wh, 4, true)
		"door":
			draw_polyline(PackedVector2Array([o + Vector2(-10, 14), o + Vector2(-10, -14), o + Vector2(10, -14), o + Vector2(10, 14)]), wh, 3)
			draw_circle(o + Vector2(4, 2), 2.5, wh)
		"train":
			draw_rect(Rect2(o + Vector2(-17, -11), Vector2(34, 20)), wh, false, 3)
			draw_circle(o + Vector2(-9, 13), 4, wh)
			draw_circle(o + Vector2(9, 13), 4, wh)
	var nm := e.label()
	if nm != "" and not e.on_roof():
		var tw := G.font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var nx := clampf(p.x, tw / 2 + 12, get_viewport_rect().size.x - tw / 2 - 12)
		draw_rect(Rect2(nx - tw / 2 - 7, r.position.y - 25, tw + 14, 21), Color(.02, .03, .05, .8 * bub_a))
		Art.text(self, G.font, Vector2(nx, r.position.y - 9), nm, 15, Color(c.lerp(Color.WHITE, .4), bub_a), 1)
	if handles():
		hit(r, func(): w.interact(e))          # its edge counts too, but only after the others within reach (above)

## Where a finger means e and not one of the others: its own symbol, up to halfway to the next one.
func _body(w, e: Ent, others: Array) -> Rect2:
	var c: Vector2 = w.to_screen(e.position)
	var a := c - Vector2(36, 36)
	var b := c + Vector2(36, 36)
	for o in others:
		var d: Vector2 = (w.to_screen(o.position) - c) / 2
		if o == e or d.length() < 4:
			continue
		if absf(d.x) >= absf(d.y):
			if d.x > 0: b.x = minf(b.x, c.x + d.x)
			else: a.x = maxf(a.x, c.x + d.x)
		else:
			if d.y > 0: b.y = minf(b.y, c.y + d.y)
			else: a.y = maxf(a.y, c.y + d.y)
	return Rect2(a, b - a)

func _tint(id: String) -> Color:
	return Art.AMBER if id == "main" else City.CYAN

func _goal_arrow(w, v: Vector2, id: String) -> void:
	var q: Array = w.goal(id)
	if q.is_empty():
		return
	var g: Vector2 = q[0]
	var s: Vector2 = w.to_screen(g)
	var c := v / 2
	var c2 := Color(_tint(id), .85)
	if Rect2(30, top() + 110, v.x - 60, v.y - top() - bot() - 150).has_point(s):
		var o := s + Vector2(0 if id == "main" else 18, -52 - absf(sin(t * 3)) * 6)
		if w.near == null or w.near.position.distance_to(g) > 60:
			draw_colored_polygon(PackedVector2Array([o + Vector2(-9, -8), o + Vector2(9, -8), o + Vector2(0, 6)]), c2)
			if q[1] != "":
				var half := G.bold.get_string_size(q[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x / 2 + 8
				Art.text(self, G.bold, Vector2(clampf(o.x, half, v.x - half), o.y - 16), q[1], 17, c2, 1)
		return
	var d := (s - c)
	var lim := v / 2 - Vector2(48, 60)
	var k := minf(lim.x / maxf(absf(d.x), .01), lim.y / maxf(absf(d.y), .01))
	var p := c + d * k
	p.y = clampf(p.y, top() + 190, v.y - bot() - (150 if tip_t > 0 else 64))
	if id != "main":
		p += Vector2(0, 62) if absf(d.x) > absf(d.y) and G.follow_main else Vector2.ZERO
	var a := d.angle()
	draw_circle(p, 24, Color(.03, .04, .07, .75))
	draw_arc(p, 24, 0, TAU, 28, Color(c2, .5), 1.5, true)
	draw_colored_polygon(PackedVector2Array([p + Vector2.from_angle(a) * 15, p + Vector2.from_angle(a + 2.5) * 11, p + Vector2.from_angle(a - 2.5) * 11]), c2)
	var note: String = q[1] if q[1] != "" else "%dm" % int(w.player.position.distance_to(g) / 24)
	if place_t > 0 and p.y < top() + 270:
		return   # the name of the place is being shown there
	var nw := G.font.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x / 2
	Art.text(self, G.font, Vector2(clampf(p.x, nw + 8, v.x - nw - 8), p.y + 41), note, 14, Color(c2, .9), 1)
