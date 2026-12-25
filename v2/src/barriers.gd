class_name Barriers
extends Node2D
## Yellow and black arrow boards on the rail of the motorway, across from every street that meets it.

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
		var w: float = g[2] + 6
		var a0 := up(at - al * w, 12)
		var b0 := up(at + al * w, 12)
		var a1 := up(at - al * w, 38) + on * 12
		var b1 := up(at + al * w, 38) + on * 12
		Art.halo(self, at - on * 14, w * 1.2, Color(YELLOW, .10))
		for s in [-.8, 0.0, .8]:
			draw_line(at + al * w * s, up(at + al * w * s, 14), Color(.16, .17, .2), 5)
		_quad(a0, b0, b1, a1, DARK)
		# arrows, pointing away from the middle both ways
		var n := int(w / 17)
		for i in n:
			for s in [-1.0, 1.0]:
				var q := func(u: float, v: float) -> Vector2:
					var x: float = .5 + s * clampf(u, 0, 1) / 2
					return a0.lerp(b0, x).lerp(a1.lerp(b1, x), v)
				var u0 := (i + .1) / n
				var d := .5 / n
				_quad(q.call(u0, 0), q.call(u0 + d, 0), q.call(u0 + d * 1.8, .5), q.call(u0 + d * .8, .5), YELLOW)
				_quad(q.call(u0 + d * .8, .5), q.call(u0 + d * 1.8, .5), q.call(u0 + d, 1), q.call(u0, 1), YELLOW)
		draw_polyline(PackedVector2Array([a0, b0, b1, a1, a0]), Color(YELLOW, .8), 1.5, true)
		for s in [-1.0, 1.0]:
			var lit := fposmod(t * 1.2 + s * .25, 1.0) < .5
			var p := up(at + al * w * s, 42) + on * 12
			if lit:
				Art.halo(self, p, 30, Color(YELLOW, .5))
			draw_circle(p, 4, YELLOW if lit else Color(.35, .28, .1))
