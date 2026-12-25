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
				"~":
					draw_rect(Rect2(x * s, y * s, s, s), Color(c, .10))
					draw_line(Vector2(x * s, y * s + s / 2), Vector2(x * s + s, y * s + s / 2), Color(c, .2), 1)
				"P":
					draw_set_transform(p)
					Decor.tree(self, 24, c)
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
