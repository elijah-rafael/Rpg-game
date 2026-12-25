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
var aside := Vector2.ZERO  # how far they have stepped out of your way
var wide := 0.0         # how much room it takes up; 0 is walked through
var on := true          # should be here, as far as the story goes
var gone_t := 0.0       # when to come back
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
	if d.t == "gate" or d.look in ["body", "crate", "machine", "statue"]:
		wide = 24.0 if d.t == "gate" else r * .8

func wake(b: bool) -> void:
	visible = b
	process_mode = Node.PROCESS_MODE_INHERIT if b else Node.PROCESS_MODE_DISABLED

func hidden_now() -> bool:
	return not moved_on() and d.get("hidden", false) and revealed <= 0

## Some people step aside once you have dealt with them: "aside" is [flag, where to].
func moved_on() -> bool:
	return d.has("aside") and G.flags.has(d.aside[0])

func can_use() -> bool:
	return visible and d.t in ["npc", "obj", "door", "station"] and not d.get("mute", false) and not hidden_now()

func label() -> String:
	if d.has("name"):
		return d.name
	return d.look if d.t == "npc" else ""

func icon() -> String:
	match d.t:
		"npc": return "talk"
		"door": return "door"
		"station": return "train"
	return "door" if d.look == "door" else "look"

func _process(dt: float) -> void:
	t += dt
	revealed = maxf(0, revealed - dt)
	stun = maxf(0, stun - dt)
	bark_t = maxf(0, bark_t - dt)
	if d.t == "npc":
		_make_room(dt)
	if moved_on() and position != d.aside[1]:
		position = position.move_toward(d.aside[1], dt * 60)
	if d.t == "enemy" and not world.frozen():
		_enemy(dt)
	if world.on_screen(global_position, 160):
		queue_redraw()

## People you walk into take a step to the side, and come back when you have gone past.
func _make_room(dt: float) -> void:
	var off: Vector2 = position - world.player.position
	var want := Vector2.ZERO
	var need := r + 20.0
	if off.length() < need and not hidden_now():
		var way: Vector2 = world.move
		var side := off.normalized() if off.length() > 1 else Vector2.RIGHT
		if way.length() > .1:
			# out of the way, not along with you
			var n := way.normalized().orthogonal()
			side = n * (1.0 if n.dot(off) >= 0 else -1.0)
			need = sqrt(maxf(0, need * need - pow(off.dot(way.normalized()), 2)))
			want = side * maxf(0, need - absf(off.dot(n)))
		else:
			want = side * (need - off.length())
	aside = aside.lerp(want, 1 - exp(-dt * 11))

func _enemy(dt: float) -> void:
	if stun > 0:
		return
	var pl: Vector2 = world.player.position
	var to := pl - position
	think -= dt
	var see := 110.0 if G.gear("quiet") else 210.0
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
		return
	var fade := 1.0
	if d.get("hidden", false) and not moved_on():
		fade = clampf(revealed, 0, 1)
	match d.t:
		"npc":
			var bob := Vector2(0, sin(t * 1.6) * 1.6)
			Art.actor(self, bob + aside, look, r, t)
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
		"gate":
			var c := Color(d.col)
			draw_rect(Rect2(-24, -24, 48, 48), Color(c, .10))
			for i in 4:
				var x := -18 + i * 12
				Art.line(self, Vector2(x, -24), Vector2(x, 24), Color(c, .75 + .2 * sin(t * 2 + i)), 2)
		"bit":
			Art.halo(self, Vector2.ZERO, 40, Color("a0f0d0", .5 * fade))
			if d.col == "parity":
				Art.text(self, G.bold, Vector2(0, 9 + sin(t * 3) * 3), "1" if int(t * 2) % 2 else "0", 26, Color("a0f0d0", fade), 1)
			else:
				_find(fade)
		"door", "station":
			_door()
		"obj":
			_obj(fade)

## The words that belong to this, drawn by labels.gd over everything else, so that no building hides them.
func draw_words(ci: CanvasItem) -> void:
	match d.t:
		"npc":
			if bark_t > 0:
				_say(ci, bark)
		"enemy":
			if hidden_now() or stun > 0:
				return
			if bark_t > 0:
				Art.text(ci, G.disp, position + Vector2(0, -40), bark, 34, Color("ff3b52"), 1)
			else:
				var lv := Data.enc_level(d.enc, d.pick)
				Art.text(ci, G.bold, position + Vector2(0, -40), "Lv %d" % lv, 17, Color(Data.level_color(lv), .95), 1)
		"door":
			if world.id == "city" and not hidden_now() and label() != "":
				_door_name(ci)
		"station":
			Art.text(ci, G.disp, position + Vector2(0, 92), label(), 17, Color(world.door_color(self).lerp(Color.WHITE, .4), .9), 1)

func _say(ci: CanvasItem, s: String) -> void:
	var a := clampf(bark_t * 2, 0, 1)
	var w := G.font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 20
	var o: Vector2 = world.fit(position + Vector2(0, -r - 22), w / 2 + 6)
	var box := Rect2(o + Vector2(-w / 2, -20), Vector2(w, 29))
	ci.draw_rect(box, Color(.02, .03, .06, .88 * a))
	ci.draw_rect(box, Color(look.get("col", Color.WHITE), .5 * a), false, 1)
	Art.text(ci, G.font, o, s, 17, Color(1, 1, 1, .95 * a), 1)

## A street door has a small picture of what is inside: the name is on the roof (RoofSign). A hatch, or a door in a yard,
## has its name beside it, because no roof has it.
func _door_name(ci: CanvasItem) -> void:
	var out: Vector2 = d.get("out", Vector2.DOWN)
	var c: Color = world.door_color(self)
	var been: bool = G.flags.has("been_" + str(d.get("to", "")))
	if on_roof():
		if not Content.rooms.has(d.to):
			return
		var p := position + out * 44
		var box := Rect2(p - Vector2(15, 15), Vector2(30, 30))
		ci.draw_rect(box, Color(.02 + c.r * .05, .03 + c.g * .05, .06 + c.b * .05, .88))
		ci.draw_rect(box, Color(c, .45 if been else .95), false, 1.5 if been else 2.2)
		_kind(ci, Content.rooms[d.to].get("inside", "talk"), p, Color(c.lerp(Color.WHITE, .35), .6 if been else 1.0))
		return
	var nm := label()
	var size := 17
	var w := G.disp.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var o := Vector2(-w / 2, 32) if out.y > 0 else Vector2(-w / 2, -18)
	if absf(out.x) > .7:
		o = Vector2(16 if out.x > 0 else -16 - w, 7)
	ci.draw_rect(Rect2(position + o + Vector2(-7, -size - 1), Vector2(w + 14, size + 9)), Color(.02 + c.r * .05, .03 + c.g * .05, .06 + c.b * .05, .62))
	Art.text(ci, G.disp, position + o, nm, size, Color(c.lerp(Color.WHITE, .5), .98))

## Is this the street door of a building with its name on the roof?
func on_roof() -> bool:
	return d.t == "door" and d.m == "city" and d.has("out")

## A little picture of what goes on behind a door.
func _kind(ci: CanvasItem, kind: String, p: Vector2, c: Color) -> void:
	match kind:
		"shop":
			ci.draw_arc(p, 8, 0, TAU, 20, c, 2, true)
			ci.draw_rect(Rect2(p - Vector2(1.5, 5), Vector2(3, 10)), c)
		"rest":
			ci.draw_rect(Rect2(p + Vector2(-8, -2.5), Vector2(16, 5)), c)
			ci.draw_rect(Rect2(p + Vector2(-2.5, -8), Vector2(5, 16)), c)
		"fight":
			for s in [-1, 1]:
				ci.draw_line(p + Vector2(-7 * s, -7), p + Vector2(7 * s, 7), c, 2.6, true)
				ci.draw_line(p + Vector2(7 * s - 6 * s, 7), p + Vector2(7 * s, 1), c, 2, true)
		"puzzle":
			Art.text(ci, G.disp, p + Vector2(0, 8), "?", 23, c, 1)
		_:
			ci.draw_rect(Rect2(p - Vector2(8, 6), Vector2(16, 10)), c, false, 2)
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-4, 4), p + Vector2(2, 4), p + Vector2(-5, 10)]), c)

func _door() -> void:
	var c: Color = world.door_color(self)
	if d.t == "station":
		_station(c)
		return
	var out: Vector2 = d.get("out", Vector2.DOWN)
	var al := out.orthogonal()
	if d.m != "city" or not d.has("out"):
		Art.halo(self, out * 8, 84, Color(c, .30))
		draw_colored_polygon(PackedVector2Array([al * 26 - out * 10, -al * 26 - out * 10, -al * 26 + out * 4, al * 26 + out * 4]), Color(c, .28))
		Art.line(self, al * 26 + out * 5, -al * 26 + out * 5, c, 2.5)
		return
	# an open doorway: light falls out of it over the paving, under an awning with a lamp at each end
	var been: bool = G.flags.has("been_" + str(d.to))
	var warm := c.lerp(Color(1, .92, .78), .45)
	Art.halo(self, out * 34, 130, Color(c, .20 if been else .34))
	var k := .30 if been else .5
	draw_polygon(PackedVector2Array([al * 24, -al * 24, -al * 52 + out * 78, al * 52 + out * 78]), PackedColorArray([Color(warm, k), Color(warm, k), Color(warm, 0), Color(warm, 0)]))
	if d.has("hatch"):
		# two flaps, held open
		for s in [-1, 1]:
			var q: Vector2 = al * 22 * s
			draw_colored_polygon(PackedVector2Array([q, q + al * 16 * s + out * 6, q + al * 16 * s + out * 30, q + out * 24]), Color(c.r * .3, c.g * .3, c.b * .34))
			Art.line(self, q + out * 24, q + al * 16 * s + out * 30, c, 2)
		draw_colored_polygon(PackedVector2Array([al * 22 - out * 2, -al * 22 - out * 2, -al * 22 + out * 22, al * 22 + out * 22]), Color(.01, .012, .02))
		for i in 3:
			draw_line(al * 14 + out * (3 + i * 7), -al * 14 + out * (3 + i * 7), Color(c, .8 - i * .2), 2.5, true)
	else:
		draw_colored_polygon(PackedVector2Array([al * 20 + out * 17, -al * 20 + out * 17, -al * 20 + out * 33, al * 20 + out * 33]), Color(c.r * .22, c.g * .22, c.b * .26, .95))
		draw_polyline(PackedVector2Array([al * 20 + out * 17, al * 20 + out * 33, -al * 20 + out * 33, -al * 20 + out * 17]), Color(c, .5), 1.5, true)
		for i in 8:
			var a := al * (-40 + i * 10)
			var e := al * (-30 + i * 10)
			draw_colored_polygon(PackedVector2Array([a - out * 2, e - out * 2, e + out * 15, a + out * 15]), c if i % 2 == 0 else c.lerp(Color(.05, .06, .09), .78))
		Art.line(self, al * 40 + out * 15, -al * 40 + out * 15, c.lerp(Color.WHITE, .35), 2.5)
		for s in [-1, 1]:
			var q: Vector2 = al * 48 * s + out * 7
			Art.halo(self, q, 34, Color(1, .9, .7, .45))
			draw_circle(q, 4.5, Color(1, .95, .85))
	if not been:
		# somewhere you haven't been yet: small arrows run towards the door
		for i in 2:
			var u := fposmod(t * .7 + i * .5, 1.0)
			var q := out * (74 - 34 * u)
			var fade := sin(u * PI) * .9
			draw_polyline(PackedVector2Array([q + al * 11 + out * 8, q, q - al * 11 + out * 8]), Color(c.lerp(Color.WHITE, .4), fade), 3, true)

## A round of light in the paving under the line, and the lift that goes up through it.
func _station(c: Color) -> void:
	Art.halo(self, Vector2.ZERO, 170, Color(c, .22))
	draw_circle(Vector2.ZERO, 62, Color(.03, .04, .065, .92))
	draw_arc(Vector2.ZERO, 62, 0, TAU, 48, Color(c, .9), 3, true)
	draw_arc(Vector2.ZERO, 50, 0, TAU, 48, Color(c, .25), 1.5, true)
	for i in 3:
		var k := fposmod(t * .5 + i / 3.0, 1.0)
		draw_arc(Vector2.ZERO, 50 * (1 - k), 0, TAU, 36, Color(c, .35 * k), 2, true)
	for i in 4:
		var a := TAU * i / 4 + PI / 4
		draw_circle(Vector2.from_angle(a) * 62, 7, Color(.10, .12, .17))
		draw_circle(Vector2.from_angle(a) * 62, 3.5, Color(1, .92, .75))
	Art.text(self, G.disp, Vector2(0, 9), "TRAIN", 26, c.lerp(Color.WHITE, .5), 1)

func _obj(fade: float) -> void:
	match d.look:
		"door": _door()
		"body":
			# where somebody was: only the chalk line is left
			var c := Color(1, 1, 1, .85)
			Art.halo(self, Vector2.ZERO, 90, Color(1, 1, 1, .08))
			for i in 2:
				Art.arc(self, 9, 0, TAU, Color(c, .8), 2.5, Vector2(-14, -26))
			var p := PackedVector2Array([Vector2(-12, -16), Vector2(4, -8), Vector2(26, -20), Vector2(30, -12), Vector2(12, 4), Vector2(16, 18), Vector2(34, 28), Vector2(28, 36), Vector2(4, 26), Vector2(-8, 34), Vector2(-26, 40), Vector2(-28, 31), Vector2(-12, 22), Vector2(-14, 4), Vector2(-32, 2), Vector2(-32, -7), Vector2(-16, -8), Vector2(-20, -17)])
			for i in range(0, p.size()):
				var a := p[i]
				var b := p[(i + 1) % p.size()]
				draw_line(a, a.lerp(b, .72), Color(c, .75), 2.5, true)
		"badge":
			Art.halo(self, Vector2.ZERO, 40, Color("ffe27a", .5 * fade))
			Art.neon(self, Art.closed(Art.shape("shield", 11)), Color(Color("ffe27a"), fade), 2)
			Art.text(self, G.bold, Vector2(0, 6), "!", 15, Color(Color("ffe27a"), fade), 1)
		"box", "machine":
			var c := Color("8fb8e8")
			Art.halo(self, Vector2.ZERO, 70, Color(c, .2))
			draw_rect(Rect2(-22, -18, 44, 36), Color(.05, .065, .10))
			Art.neon(self, Art.closed(Build.rect(-22, -18, 44, 36)), c, 1.8, .6)
			for i in 3:
				draw_circle(Vector2(-12 + i * 12, 8), 2.5, [Color("62e08a"), Art.AMBER, Color("ff5060")][(int(t * 2) + i) % 3])
			draw_rect(Rect2(-15, -12, 30, 12), Color(c, .22))
		"screen":
			var c := Color("4fe0e6")
			Art.halo(self, Vector2.ZERO, 80, Color(c, .25))
			draw_rect(Rect2(-26, -20, 52, 36), Color(.02, .05, .07))
			Art.neon(self, Art.closed(Build.rect(-26, -20, 52, 36)), c, 1.8, .6)
			for i in 4:
				draw_line(Vector2(-20, -13 + i * 7), Vector2(-20 + 10 + fposmod(i * 17 + int(t * 3) * 7, 28), -13 + i * 7), Color(c, .6), 2)
		"flower":
			for i in 5:
				draw_circle(Vector2.from_angle(TAU * i / 5 + sin(t) * .1) * 9, 6, Color("ff8fd0", .85 * fade))
			draw_circle(Vector2.ZERO, 5, Color("ffe27a", fade))
			Art.halo(self, Vector2.ZERO, 40, Color("ff8fd0", .3 * fade))
		"statue":
			Art.halo(self, Vector2.ZERO, 80, Color("ffcf6b", .2))
			draw_circle(Vector2.ZERO, 26, Color(.07, .075, .10))
			draw_arc(Vector2.ZERO, 26, 0, TAU, 36, Color("ffcf6b", .6), 2, true)
			Art.actor(self, Vector2(0, -6), {"shape": d.get("shape", "oct"), "col": Color("c0a868"), "in": d.get("in", "one")}, 17, 0, {"shadow": false})
		"relay":
			var on_ := G.flags.has(d.get("flag", ""))
			var c := Color("62e08a") if on_ else Color("ff944d")
			Art.halo(self, Vector2.ZERO, 64, Color(c, .35))
			Art.neon(self, Art.closed(Art.poly(6, 16, t * (1.5 if on_ else .2))), c, 2.5)
			draw_circle(Vector2.ZERO, 5, c)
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
			var on := G.flags.has(d.get("flag", ""))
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

## The things people collect.
func _find(f: float) -> void:
	var b := Vector2(0, sin(t * 2.4) * 2)
	match d.col:
		"cats":
			Art.actor(self, b, {"shape": "cat", "col": Color(["ffb070", "c9a0ff", "8fd0ff", "ff9fb5", "b9e04f", "e8e0c8", "80ffb0", "ffcf6b"][absi(hash(d.id)) % 8]), "in": "cat"}, 14, t)
		"semis":
			Art.text(self, G.disp, b + Vector2(0, 14), ";", 44, Color("b9e04f", f), 1)
		"packets":
			# a message in a bottle
			draw_set_transform(b, .5)
			draw_colored_polygon(PackedVector2Array([Vector2(-14, -7), Vector2(6, -7), Vector2(10, -3), Vector2(18, -3), Vector2(18, 3), Vector2(10, 3), Vector2(6, 7), Vector2(-14, 7)]), Color("4fe0e6", .30 * f))
			draw_rect(Rect2(-10, -4, 14, 8), Color(1, .95, .8, .9 * f))
			draw_set_transform(Vector2.ZERO)
		"thumbs":
			draw_rect(Rect2(b - Vector2(12, 14), Vector2(24, 28)), Color(.92, .9, .84, f))
			draw_rect(Rect2(b - Vector2(9, 11), Vector2(18, 17)), Color(Color("ff9fb5"), f))
			draw_circle(b + Vector2(-3, -3), 3.5, Color(1, 1, 1, .8 * f))
			draw_circle(b + Vector2(4, -1), 3, Color(1, 1, 1, .8 * f))
		"eggs":
			draw_set_transform(b, 0, Vector2(.78, 1))
			draw_circle(Vector2.ZERO, 14, Color("d66bff", .85 * f))
			for i in 3:
				draw_line(Vector2(-13 + i, -5 + i * 5), Vector2(13 - i, -5 + i * 5), Color([Color("ffcf6b"), Color("4fe0e6"), Color("ff8fd0")][i], f), 2.5)
			draw_set_transform(Vector2.ZERO)
		"bugs":
			var c := Color("b9e04f", f)
			for i in 3:
				for s in [-1.0, 1.0]:
					draw_line(b + Vector2(0, -5 + i * 5), b + Vector2(s * 14, -9 + i * 8 + sin(t * 9 + i) * 2), c, 1.8, true)
			draw_set_transform(b, 0, Vector2(.7, 1))
			draw_circle(Vector2.ZERO, 11, Color(.05, .09, .05, f))
			draw_arc(Vector2.ZERO, 11, 0, TAU, 24, c, 2, true)
			draw_set_transform(Vector2.ZERO)
		"keys":
			var c := Color("ffcf6b", f)
			draw_arc(b + Vector2(-8, 0), 7, 0, TAU, 20, c, 3, true)
			draw_line(b + Vector2(-1, 0), b + Vector2(16, 0), c, 3)
			draw_line(b + Vector2(11, 0), b + Vector2(11, 7), c, 3)
			draw_line(b + Vector2(15, 0), b + Vector2(15, 6), c, 3)
