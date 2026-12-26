class_name Ent
extends Node2D
## Anything in the world you can meet, open, pick up or bump into.

var d: Dictionary
var world
var look := {}
var t := randf() * 10.0
var r := 21.0
var revealed := 0.0     # hidden things stay visible for a while after a ping
var stun := 0.0
var home := Vector2.ZERO
var vel := Vector2.ZERO
var think := 0.0
var chasing := false
var bark := ""
var bark_t := 0.0
var body: StaticBody2D
var used_auto := false

func setup(def: Dictionary, w, p: Vector2) -> void:
	d = def
	world = w
	position = p
	home = p
	if def.has("aside") and G.flags.has(def.aside[0]):
		position = def.aside[1]
	r = d.get("r", 21.0)
	if Data.LOOK.has(d.look):
		look = Data.LOOK[d.look]
	if d.t == "enemy":
		var pool: Array = Data.ENC[d.enc]
		d.pick = randi() % pool.size()
		look = Data.FOES[pool[d.pick][0]].look
	if d.t == "npc" or d.t == "gate" or (d.t == "obj" and d.look in ["CANARY", "crate"]):
		body = StaticBody2D.new()
		var cs := CollisionShape2D.new()
		if d.t == "gate":
			var rs := RectangleShape2D.new()
			rs.size = Vector2(50, 50)
			cs.shape = rs
		else:
			var c := CircleShape2D.new()
			c.radius = r * .8
			cs.shape = c
		body.add_child(cs)
		add_child(body)

func hidden_now() -> bool:
	return not moved_on() and d.get("hidden", false) and revealed <= 0

## Some people step aside once you have dealt with them: "aside" is [flag, where to].
func moved_on() -> bool:
	return d.has("aside") and G.flags.has(d.aside[0])

func can_use() -> bool:
	return visible and d.t in ["npc", "obj", "door", "bus"] and not d.get("mute", false) and not hidden_now()

func label() -> String:
	if d.has("name"):
		return d.name
	return d.look if d.t == "npc" else ""

func icon() -> String:
	match d.t:
		"npc": return "talk"
		"door": return "door"
		"bus": return "bus"
	return "door" if d.look == "door" else "look"

func _process(dt: float) -> void:
	t += dt
	revealed = maxf(0, revealed - dt)
	stun = maxf(0, stun - dt)
	bark_t = maxf(0, bark_t - dt)
	if moved_on() and position != d.aside[1]:
		position = position.move_toward(d.aside[1], dt * 60)
	if d.t == "enemy" and not world.frozen():
		_enemy(dt)
	if world.on_screen(global_position, 160):
		queue_redraw()

func _enemy(dt: float) -> void:
	if stun > 0:
		return
	var pl: Vector2 = world.player.position
	var to := pl - position
	think -= dt
	var see := 210.0
	if world.safe_t > 0:
		see = 0
	if to.length() < see and home.distance_to(position) < 420:
		if not chasing:
			chasing = true
			bark = "!"
			bark_t = .7
			Snd.play("alert", -10)
		vel = vel.lerp(to.normalized() * 150, dt * 4)
	else:
		chasing = false
		if think <= 0:
			think = randf_range(1.2, 3.0)
			vel = (home - position) * .5 if position.distance_to(home) > 90 else Vector2.from_angle(randf() * TAU) * randf_range(0, 46)
			vel = vel.limit_length(90)
	var n := position + vel * dt
	if world.walkable(n, 18):
		position = n
	elif world.walkable(Vector2(n.x, position.y), 18):
		position.x = n.x
	elif world.walkable(Vector2(position.x, n.y), 18):
		position.y = n.y
	else:
		vel = -vel * .4
	if to.length() < 40:
		world.touch_enemy(self)

func _draw() -> void:
	if hidden_now():
		if d.t == "npc" and bark_t > 0:
			_say(bark)
		return
	var fade := 1.0
	if d.get("hidden", false) and not moved_on():
		fade = clampf(revealed, 0, 1)
	match d.t:
		"npc":
			var bob := Vector2(0, sin(t * 1.6) * 1.6)
			Art.actor(self, bob, look, r, t)
			if bark_t > 0:
				_say(bark)
		"enemy":
			var c := Color("ff3b52")
			if stun > 0:
				Art.actor(self, Vector2(sin(t * 40) * 1.5, 0), look, 22, 0, {"dim": .55})
				Art.arc(self, 32, t * 5, t * 5 + 4, Color(Art.BLUE, .8), 2)
			else:
				Art.halo(self, Vector2.ZERO, 74, Color(c, .16 + .05 * sin(t * 3)))
				Art.actor(self, Vector2(0, sin(t * 4) * 2), look, 22, t, {"rot": sin(t * 2.4) * .12})
				Art.arc(self, 33, t * .8, t * .8 + 1.2, Color(c, .55), 1.5)
				Art.arc(self, 33, t * .8 + PI, t * .8 + PI + 1.2, Color(c, .55), 1.5)
			if bark_t > 0:
				Art.text(self, G.disp, Vector2(0, -40), bark, 34, c, 1)
			else:
				var lv := Data.enc_level(d.enc, d.pick)
				Art.text(self, G.bold, Vector2(0, -40), "Lv %d" % lv, 17, Color(Data.level_color(lv), .95), 1)
		"gate":
			var c := Color(d.col)
			draw_rect(Rect2(-24, -24, 48, 48), Color(c, .10))
			for i in 4:
				var x := -18 + i * 12
				Art.line(self, Vector2(x, -24), Vector2(x, 24), Color(c, .75 + .2 * sin(t * 2 + i)), 2)
		"bit":
			Art.halo(self, Vector2.ZERO, 40, Color("a0f0d0", .5 * fade))
			Art.text(self, G.bold, Vector2(0, 9 + sin(t * 3) * 3), "1" if int(t * 2) % 2 else "0", 26, Color("a0f0d0", fade), 1)
		"door", "bus":
			_door()
		"obj":
			_obj(fade)

func _say(s: String) -> void:
	var a := clampf(bark_t * 2, 0, 1)
	var w := G.font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 20
	draw_rect(Rect2(-w / 2, -r - 40, w, 26), Color(.02, .03, .06, .85 * a))
	draw_rect(Rect2(-w / 2, -r - 40, w, 26), Color(look.get("col", Color.WHITE), .5 * a), false, 1)
	Art.text(self, G.font, Vector2(0, -r - 22), s, 15, Color(1, 1, 1, .9 * a), 1)

func _door() -> void:
	var c: Color = world.door_color(self)
	if d.t == "bus":
		Art.halo(self, Vector2.ZERO, 90, Color("4fe0e6", .22))
		draw_rect(Rect2(-60, -14, 120, 28), Color(.03, .05, .08, .9))
		Art.neon(self, PackedVector2Array([Vector2(-60, -14), Vector2(60, -14), Vector2(60, 14), Vector2(-60, 14), Vector2(-60, -14)]), Color("4fe0e6"), 1.5)
		Art.text(self, G.disp, Vector2(0, 7), "BUS", 20, Color("bff6f8"), 1)
		return
	Art.halo(self, Vector2(0, 8), 84, Color(c, .30))
	var nm := label()
	var ink := Color(c.lerp(Color.WHITE, .4), .95)
	var side: float = d.get("side", 0.0)
	if side != 0:
		# in a wall that faces east (1) or west (-1): the name goes on the street side, clear of the building
		draw_rect(Rect2(-10 if side > 0 else -4, -26, 14, 52), Color(c, .28))
		Art.line(self, Vector2(5 * side, -26), Vector2(5 * side, 26), c, 2.5)
		if world.id == "city" and nm != "":
			var w := G.disp.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			Art.text(self, G.disp, Vector2(16 if side > 0 else -16 - w, 6), nm, 17, ink)
		return
	draw_rect(Rect2(-26, -10, 52, 14), Color(c, .28))
	Art.line(self, Vector2(-26, 5), Vector2(26, 5), c, 2.5)
	if world.id == "city" and nm != "":
		Art.text(self, G.disp, Vector2(0, 32), nm, 17, ink, 1)

func _obj(fade: float) -> void:
	match d.look:
		"door": _door()
		"CANARY":
			Art.halo(self, Vector2.ZERO, 90, Color("ffe27a", .10))
			draw_circle(Vector2(6, 6), 34, Color(0, 0, 0, .35))
			draw_arc(Vector2.ZERO, 40, 0, TAU, 30, Color(1, 1, 1, .20), 1.5, true)
			Art.actor(self, Vector2.ZERO, look, 20, 0, {"rot": 1.9, "shadow": false, "dim": .8})
			for i in 5:
				var p := Vector2(-22 + i * 13, 20 + (i * 7) % 11)
				draw_rect(Rect2(p, Vector2(4, 4)), Color("ffe27a", .35))
		"tag":
			Art.halo(self, Vector2.ZERO, 30, Color(1, 1, 1, .25))
			draw_set_transform(Vector2.ZERO, .3)
			draw_rect(Rect2(-13, -8, 26, 16), Color("d8d2c0"))
			Art.text(self, G.bold, Vector2(0, 6), "0", 15, Color("222222"), 1)
			draw_set_transform(Vector2.ZERO)
		"token":
			Art.halo(self, Vector2.ZERO, 46, Color(1, 1, 1, .5 * fade))
			Art.neon(self, Art.closed(Art.poly(6, 11, t * .4)), Color(1, 1, 1, fade), 2)
		"duck":
			Art.halo(self, Vector2.ZERO, 44, Color("ffe04a", .4))
			var b := Vector2(0, sin(t * 1.4) * 3)
			draw_circle(b, 11, Color("ffd83a"))
			draw_circle(b + Vector2(7, -9), 7, Color("ffe468"))
			draw_colored_polygon(PackedVector2Array([b + Vector2(13, -10), b + Vector2(21, -7), b + Vector2(13, -5)]), Color("ff9030"))
		"paper":
			Art.halo(self, Vector2.ZERO, 50, Color("bfffe0", .35 * fade))
			draw_rect(Rect2(-12, -15, 24, 30), Color(.82, .94, .88, .95 * fade))
			for i in 5:
				draw_line(Vector2(-8, -9 + i * 5), Vector2(8 - (i * 5) % 9, -9 + i * 5), Color(.1, .3, .25, .8 * fade), 1.5)
		"switch":
			var on := G.flags.has("yard_flip")
			var c := Color("36b8b0") if on else Color("ff944d")
			Art.halo(self, Vector2.ZERO, 60, Color(c, .4))
			draw_rect(Rect2(-16, -16, 32, 32), Color(.04, .05, .08))
			Art.neon(self, Art.closed(Build.rect(-16, -16, 32, 32)), c, 2)
			draw_rect(Rect2(-9, -9 if on else 1, 18, 8), c)
		"seal":
			var c := Color("cfe6ff")
			Art.halo(self, Vector2.ZERO, 70, Color(c, .35))
			Art.neon(self, Art.closed(Art.poly(8, 18, t * .3)), c, 2)
			Art.neon(self, Art.closed(Art.poly(8, 9, -t * .5)), c, 1.5)
		"crate":
			Art.halo(self, Vector2.ZERO, 90, Color(1, 1, 1, .25))
			draw_rect(Rect2(-24, -24, 48, 48), Color(.08, .1, .14))
			Art.neon(self, Art.closed(Build.rect(-24, -24, 48, 48)), Color.WHITE, 2)
			Art.neon(self, Art.closed(Art.poly(6, 10)), Color.WHITE, 1.5)
		"board":
			draw_rect(Rect2(-40, -26, 80, 44), Color(.10, .08, .07))
			Art.neon(self, Art.closed(Build.rect(-40, -26, 80, 44)), Color("c9a27a"), 1.5, .5)
			var n: int = mini(G.clues.size(), 9)
			var pts := PackedVector2Array()
			for i in n:
				pts.append(Vector2(-30 + (i * 23) % 62, -18 + (i * 13) % 30))
			if n > 1:
				draw_polyline(pts, Color("ff4a5f", .7), 1.2, true)
			for q in pts:
				draw_rect(Rect2(q - Vector2(3, 4), Vector2(7, 8)), Color("e8e0c8"))
		_:
			Art.halo(self, Vector2.ZERO, 34 + sin(t * 2) * 4, Color(1, 1, 1, .16))
			draw_arc(Vector2.ZERO, 7, 0, TAU, 14, Color(1, 1, 1, .5), 1.5, true)
