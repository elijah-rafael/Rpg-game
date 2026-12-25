class_name Barriers
extends Node2D
## Yellow and black, across the few streets that run on past the edge of the map.

const K := .00105
const YELLOW := Color("ffd23f")
const DARK := Color(.05, .05, .06)

var world
var t := 0.0

func _ready() -> void:
	z_index = 8

func _process(dt: float) -> void:
	t += dt
	visible = City.d.gates.any(func(g): return world.on_screen(g[0], 220))
	if visible:
		queue_redraw()

func up(p: Vector2, z: float) -> Vector2:
	return p + (p - world.cam.position) * z * K

func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([a, b, c, d]), col)

func _draw() -> void:
	for g in City.d.gates:
		if not world.on_screen(g[0], 220):
			continue
		var at: Vector2 = g[0]
		var on: Vector2 = g[1]
		var al := on.orthogonal()
		var w: float = g[2]
		# stripes on the ground in front of it
		var x := -w
		while x < w - 30:
			_quad(at + al * x - on * 12, at + al * (x + 16) - on * 12, at + al * (x + 34) - on * 48, at + al * (x + 18) - on * 48, Color(YELLOW, .5))
			x += 34
		draw_line(at - al * w - on * 52, at + al * w - on * 52, Color(YELLOW, .6), 3)
		Art.halo(self, at - on * 30, w * 1.3, Color(YELLOW, .10))
		# two boards on posts, one behind the other
		for row in 2:
			var o: Vector2 = at + on * row * 40
			_quad(o - al * w, o + al * w, o + al * w + on * 10, o - al * w + on * 10, Color(0, 0, 0, .4))
			for z in [[10.0, 26.0], [34.0, 50.0]]:
				var a0 := up(o - al * w, z[0]); var b0 := up(o + al * w, z[0])
				var a1 := up(o - al * w, z[1]) + on * 9; var b1 := up(o + al * w, z[1]) + on * 9
				_quad(a0, b0, b1, a1, DARK)
				var n := int(w * 2 / 22)
				for i in range(0, n, 2):
					var u := float(i) / n
					var v := float(i + 1) / n
					_quad(a0.lerp(b0, u), a0.lerp(b0, v), a1.lerp(b1, minf(1, v + .4 / n)), a1.lerp(b1, minf(1, u + .4 / n)), YELLOW)
				draw_polyline(PackedVector2Array([a0, b0, b1, a1, a0]), Color(YELLOW, .8), 1.5, true)
			var posts := int(w / 45) * 2
			for i in posts + 1:
				var p := o + al * lerpf(-w, w, float(i) / posts)
				draw_line(p, up(p, 58) + on * 9, Color(.16, .17, .2), 6)
				var lit := fposmod(t * 1.2 + i * .5 + row * .25, 1.0) < .5
				var q := up(p, 60) + on * 9
				if lit:
					Art.halo(self, q, 36, Color(YELLOW, .5))
				draw_circle(q, 5, YELLOW if lit else Color(.35, .28, .1))
		var a := al.angle()
		if a > PI / 2 + .01: a -= PI
		if a < -PI / 2 + .01: a += PI
		draw_set_transform(at - on * 76, a)
		Art.text(self, G.disp, Vector2(0, 4), "DANGER", 24, Color(YELLOW, .95), 1)
		Art.text(self, G.disp, Vector2(0, 22), "end of address space", 13, Color(YELLOW, .75), 1)
		draw_set_transform(Vector2.ZERO)
