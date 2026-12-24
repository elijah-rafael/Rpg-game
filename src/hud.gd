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
var toasts: Array = []
var tip := ""
var tip_t := 0.0

const REACH := 88.0

func objective_pulse() -> void:
	pulse = 4.0

func show_place(a: String, b: String) -> void:
	place = a
	place_sub = b
	place_t = 3.2

func handles() -> bool:
	return visible and not G.main.world.busy and not G.main.moving

func release() -> void:
	stick_id = -1
	stick = Vector2.ZERO
	if G.main.world:
		G.main.world.move = Vector2.ZERO

func _input(e: InputEvent) -> void:
	if not handles():
		if stick_id >= 0:
			release()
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
			var quick := not moved and t - press_t < .35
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
	for x in toasts:
		x[1] -= dt
	toasts = toasts.filter(func(x): return x[1] > 0)
	var w = G.main.world
	bub_a = move_toward(bub_a, 1.0 if w and w.near and handles() else 0.0, dt * 7)
	if w and stick_id < 0 and handles() and not G.testing:
		# keyboard, for desktop testing only
		var k := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
		w.move = k.limit_length(1)

func _draw() -> void:
	begin()
	var v := view()
	var w = G.main.world
	if w == null:
		return
	var ins := 16.0
	var tp := top() + 14
	var free: bool = not w.busy
	if free:
		# objective
		var g: String = Data.GOALS[G.stage][0]
		var gw := minf(v.x - ins * 2 - 140, G.font.get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 4)
		var gh := G.font.get_multiline_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, gw, 20).y
		var hot := clampf(pulse, 0, 1)
		draw_rect(Rect2(ins, tp, gw + 32, gh + 46), Color(.02, .03, .055, .72))
		draw_rect(Rect2(ins, tp, 4, gh + 46), Color(Art.AMBER, .6 + .4 * hot))
		para(Vector2(ins + 18, tp + 7), g, gw, 20, Color(1, 1, 1, .85).lerp(Art.AMBER, hot * (.5 + .5 * sin(t * 8))))
		Art.text(self, G.font, Vector2(ins + 18, tp + gh + 34), "%d tokens" % G.tokens, 16, Color(Art.AMBER, .8))
		var hx := ins + 142
		for p in G.who():
			var c: Color = Data.LOOK[G.party[p].name].col
			draw_rect(Rect2(hx, tp + gh + 25, 74, 6), Color(c, .2))
			draw_rect(Rect2(hx, tp + gh + 25, 74.0 * G.party[p].hp / G.party[p].mhp, 6), Color(c, .85))
			hx += 86
		# case file
		var br := Rect2(v.x - ins - 80, tp, 80, 80)
		Art.panel(self, br, Color("8fb8e8"), Color(.03, .045, .08, .85), 10)
		for i in 3:
			draw_rect(Rect2(br.position + Vector2(23, 25 + i * 13), Vector2(34, 4)), Color(.8, .9, 1, .85))
		hit(br.grow(10), G.main.open_menu)
		_goal_arrow(w, v)
	if bub_a > 0 and w.near:
		_bubble(w)
	if stick_id >= 0 and (moved or t - press_t > .18):
		draw_circle(origin, REACH, Color(.3, .6, 1, .06))
		draw_arc(origin, REACH, 0, TAU, 48, Color(.5, .75, 1, .35), 2, true)
		draw_arc(origin, REACH * .5, 0, TAU, 36, Color(.5, .75, 1, .12), 1.5, true)
		var kp := origin + stick.limit_length(1) * REACH
		draw_circle(kp, 34, Color(.35, .65, 1, .20))
		Art.neon(self, Art.closed(Transform2D(0, kp) * Art.shape("square", 26)), Art.BLUE, 2)
	if place_t > 0:
		var a := minf(1, minf(place_t, (3.2 - place_t) * 3))
		Art.text(self, G.disp, Vector2(v.x / 2, tp + 170), place, fit(G.disp, place, 48, v.x - 60), Color(1, 1, 1, .9 * a), 1)
		Art.text(self, G.font, Vector2(v.x / 2, tp + 202), place_sub, 19, Color(.7, .85, 1, .7 * a), 1)
	var y := tp + 230
	for x in toasts:
		var a := clampf(x[1], 0, 1)
		var ts := fit(G.font, x[0], 19, v.x - 70)
		var tw := G.font.get_string_size(x[0], HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x
		draw_rect(Rect2(v.x / 2 - tw / 2 - 16, y, tw + 32, 34), Color(.02, .035, .06, .88 * a))
		draw_rect(Rect2(v.x / 2 - tw / 2 - 16, y, tw + 32, 34), Color("7fe0b0", .5 * a), false, 1)
		Art.text(self, G.font, Vector2(v.x / 2, y + 23), x[0], ts, Color(.85, 1, .93, a), 1)
		y += 40
	if tip_t > 0 and free:
		var a := clampf(tip_t, 0, 1)
		var tw := v.x - 60
		var th := G.font.get_multiline_string_size(tip, HORIZONTAL_ALIGNMENT_CENTER, tw - 40, 20).y
		var r := Rect2(v.x / 2 - tw / 2, v.y - bot() - th - 70, tw, th + 28)
		draw_rect(r, Color(.03, .05, .09, .88 * a))
		draw_rect(r, Color(Art.BLUE, .5 * a), false, 1.5)
		draw_multiline_string(G.font, r.position + Vector2(20, 32), tip, HORIZONTAL_ALIGNMENT_CENTER, tw - 40, 20, -1, Color(.85, .93, 1, a))

func _bubble(w) -> void:
	var e: Ent = w.near
	var p: Vector2 = w.to_screen(e.position) + Vector2(0, -e.r - 62 + sin(t * 3) * 3)
	p.y = maxf(p.y, top() + 190)
	p.x = clampf(p.x, 80, get_viewport_rect().size.x - 80)
	var k := .6 + .4 * bub_a
	var c: Color = e.look.get("col", w.door_color(e)) if e.d.t == "npc" else (Art.BLUE if e.d.t == "obj" else w.door_color(e))
	var r := Rect2(p - Vector2(46, 34) * k, Vector2(92, 62) * k)
	bubble = r
	Art.halo(self, p, 90, Color(c, .22 * bub_a))
	Art.panel(self, r, c, Color(.04, .06, .10, .96 * bub_a), 10)
	draw_colored_polygon(PackedVector2Array([Vector2(p.x - 9, r.end.y), Vector2(p.x + 9, r.end.y), Vector2(p.x, r.end.y + 12)]), Color(c, .9 * bub_a))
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
		"bus":
			draw_rect(Rect2(o + Vector2(-17, -11), Vector2(34, 20)), wh, false, 3)
			draw_circle(o + Vector2(-9, 13), 4, wh)
			draw_circle(o + Vector2(9, 13), 4, wh)
	var nm := e.label()
	if nm != "":
		var tw := G.font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_rect(Rect2(p.x - tw / 2 - 7, r.position.y - 25, tw + 14, 21), Color(.02, .03, .05, .8 * bub_a))
		Art.text(self, G.font, Vector2(p.x, r.position.y - 9), nm, 15, Color(c.lerp(Color.WHITE, .4), bub_a), 1)
	if handles():
		var body := Rect2(w.to_screen(e.position) - Vector2(36, 36), Vector2(72, 72))
		hit(r.grow(16).merge(body), func(): w.interact(e))

func _goal_arrow(w, v: Vector2) -> void:
	var g: Vector2 = w.goal_pos()
	if g == Vector2.INF:
		return
	var s: Vector2 = w.to_screen(g)
	var c := v / 2
	var c2 := Color(Art.AMBER, .85)
	if Rect2(30, top() + 110, v.x - 60, v.y - top() - bot() - 150).has_point(s):
		var q := s + Vector2(0, -52 - absf(sin(t * 3)) * 6)
		if w.near == null or w.near.position.distance_to(g) > 60:
			draw_colored_polygon(PackedVector2Array([q + Vector2(-9, -8), q + Vector2(9, -8), q + Vector2(0, 6)]), c2)
		return
	var d := (s - c)
	var lim := v / 2 - Vector2(48, 60)
	var k := minf(lim.x / maxf(absf(d.x), .01), lim.y / maxf(absf(d.y), .01))
	var p := c + d * k
	p.y = clampf(p.y, top() + 150, v.y - bot() - 64)
	var a := d.angle()
	draw_circle(p, 24, Color(.03, .04, .07, .75))
	draw_arc(p, 24, 0, TAU, 28, Color(c2, .5), 1.5, true)
	draw_colored_polygon(PackedVector2Array([p + Vector2.from_angle(a) * 15, p + Vector2.from_angle(a + 2.5) * 11, p + Vector2.from_angle(a - 2.5) * 11]), c2)
	var dist := int(w.player.position.distance_to(g) / 24)
	Art.text(self, G.font, p + Vector2(0, 40), "%dm" % dist, 13, Color(c2, .8), 1)
