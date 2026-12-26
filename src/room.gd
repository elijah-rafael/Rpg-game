class_name Room
extends Node2D
## Floor of an interior: tiles, light pads, rugs and pools of light under the furniture.

var m: Dictionary

func _draw() -> void:
	var c := Color(m.col)
	var f := Color("#" + m.floor)
	var s := Maps.CELL
	var sz := Maps.size(m)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(m.name)
	for y in sz.y:
		for x in sz.x:
			var ch := Maps.at(m, Vector2i(x, y))
			if ch == " ":
				continue
			var r := Rect2(x * s, y * s, s, s)
			var k := rng.randf_range(1.25, 1.75)
			draw_rect(r, Color(f.r * k, f.g * k, f.b * k))
			if rng.randf() < .10:
				draw_rect(r.grow(-9), Color(c, .035))
			if rng.randf() < .12:
				draw_line(r.position + Vector2(0, s / 2), r.position + Vector2(s, s / 2), Color(c, .06), 1.5)
	for x in sz.x + 1:
		draw_line(Vector2(x * s, 0), Vector2(x * s, sz.y * s), Color(c, .035), 1)
	for y in sz.y + 1:
		draw_line(Vector2(0, y * s), Vector2(sz.x * s, y * s), Color(c, .035), 1)
	for y in sz.y:
		for x in sz.x:
			var ch := Maps.at(m, Vector2i(x, y))
			if ch == " ":
				draw_rect(Rect2(x * s, y * s, s, s), Color(.02, .027, .05))
			var p := Vector2(x + .5, y + .5) * s
			match ch:
				"*":
					draw_rect(Rect2(x * s + 2, y * s + 2, s - 4, s - 4), Color(1, 1, .85, .16))
					Art.halo(self, p, 70, Color(1, 1, .8, .14))
				"<", ">", "^", "v":
					# a belt: it runs, and so do you
					var d := Maps.belt(ch)
					draw_rect(Rect2(x * s + 1, y * s + 1, s - 2, s - 2), Color(.03, .035, .05))
					for i in 3:
						var q := p + d * (i * 16 - 18)
						draw_polyline(PackedVector2Array([q - d * 7 + d.orthogonal() * 12, q, q - d * 7 - d.orthogonal() * 12]), Color(Art.AMBER, .55), 3)
				"~":
					draw_rect(Rect2(x * s, y * s, s, s), Color(c, .10))
					draw_line(Vector2(x * s, y * s + s / 2), Vector2(x * s + s, y * s + s / 2), Color(c, .2), 1)
				"P":
					draw_set_transform(p)
					tree(self, 24, c)
					draw_set_transform(Vector2.ZERO)
				"X":
					Art.halo(self, p + Vector2(0, 10), 100, Color(c, .45))
					draw_rect(Rect2(x * s + 4, y * s, s - 8, s), Color(c, .20))
					var up := -1.0 if y == 0 else 1.0   # arrows point out of the room
					for i in 3:
						draw_line(p + Vector2(-9, (-10 + i * 9) * up), p + Vector2(0, (-2 + i * 9) * up), Color(1, 1, 1, .5), 2)
						draw_line(p + Vector2(9, (-10 + i * 9) * up), p + Vector2(0, (-2 + i * 9) * up), Color(1, 1, 1, .5), 2)
				"T", "=":
					Art.halo(self, p, 90, Color(c, .10))
				"O":
					Art.halo(self, p, 120, Color(c, .13))
				"S", "h":
					Art.halo(self, p + Vector2(0, 16), 70, Color(c, .09))
	# a few ceiling lights
	for y in range(2, sz.y - 1, 5):
		for x in range(3, sz.x - 1, 6):
			if Maps.at(m, Vector2i(x, y)) != " ":
				Art.halo(self, Vector2(x + .5, y + .5) * s, 210, Color(c, .10))

static func tree(ci: CanvasItem, r: float, c: Color) -> void:
	# a syntax tree, seen from above
	Art.halo(ci, Vector2.ZERO, r * 2.2, Color(c, .16))
	ci.draw_circle(Vector2.ZERO, r, Color(c.r * .07, c.g * .09, c.b * .08, .9))
	for i in 5:
		var a := TAU * i / 5 + r
		var p := Vector2.from_angle(a) * r * .55
		ci.draw_line(Vector2.ZERO, p, Color(c, .6), 2, true)
		for k in [-.45, .45]:
			var q := Vector2.from_angle(a + k) * r * .95
			ci.draw_line(p, q, Color(c, .45), 1.4, true)
			ci.draw_circle(q, 3.2, Color(c, .85))
		ci.draw_circle(p, 3.6, Color(c, .9))
	ci.draw_circle(Vector2.ZERO, 4.5, c)
