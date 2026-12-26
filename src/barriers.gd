class_name Barriers
extends Node2D
## Yellow and black boards round whatever nobody should walk into: building sites, holes in the paving, the quarantine.

const K := .00105
const YELLOW := Color("ffd23f")
const DARK := Color(.05, .05, .06)

var world
var t := 0.0

func _ready() -> void:
	z_index = 2

func _process(dt: float) -> void:
	t += dt
	visible = City.d.hazards.any(func(g): return world.on_screen(g[0], 120))
	if visible:
		queue_redraw()

func up(p: Vector2, z: float) -> Vector2:
	return p + (p - world.cam.position) * z * K

func _draw() -> void:
	for g in City.d.hazards:
		if not world.on_screen(g[0], 120):
			continue
		var at: Vector2 = g[0]
		var al: Vector2 = g[1].orthogonal()
		# the board always reads from left to right and stands upright on the screen
		if al.x < -.1 or absf(al.x) <= .1 and al.y < 0:
			al = -al
		var w: float = g[2]
		var a0 := up(at - al * w, 9)
		var b0 := up(at + al * w, 9)
		# its height shows upwards, or to the side if it runs up the screen. It leans no further away from the middle of
		# the screen than its lower edge does: at some spots that would fold the board into nothing
		var rise := Vector2(0, -17) if absf(al.x) > .5 else Vector2(-13, 0)
		var a1 := a0 + rise
		var b1 := b0 + rise
		Art.halo(self, at, w * 1.5, Color(YELLOW, .07))
		for s in [-.8, .8]:
			draw_line(at + al * w * s, up(at + al * w * s, 10), Color(.16, .17, .2), 4)
			draw_line(at + al * w * s - g[1] * 9, at + al * w * s + g[1] * 9, Color(.16, .17, .2), 4)
		draw_colored_polygon(PackedVector2Array([a0, b0, b1, a1]), DARK)
		var n := maxi(2, int(w / 8))
		for i in n:
			var u := (i + .1) / n
			var v := u + .5 / n
			var d := .45 / n
			draw_colored_polygon(PackedVector2Array([a0.lerp(b0, u), a0.lerp(b0, v), a1.lerp(b1, minf(1, v + d)), a1.lerp(b1, minf(1, u + d))]), YELLOW)
		draw_polyline(PackedVector2Array([a0, b0, b1, a1, a0]), Color(YELLOW, .8), 1.2, true)
		var p := b1.lerp(a1, .06) + rise * .3
		var lit := fposmod(t * 1.1 + at.x * .013, 1.0) < .5
		if lit:
			Art.halo(self, p, 24, Color(YELLOW, .5))
		draw_circle(p, 3.5, YELLOW if lit else Color(.35, .28, .1))
