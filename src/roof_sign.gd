class_name RoofSign
extends Node2D
## A building's name on its roof, moving with the extrusion.

var base := Vector2.ZERO
var h := 0.0
var col := Color.WHITE
var lines: Array = []            # the name, broken into lines so that it fits the roof (tools/bake.gd)
var sz := 20
var b := {}

func setup(d: Dictionary) -> void:
	b = d
	h = d.z * (1.0 if d.z <= 125 or d.get("s", "") == "U" or d.name == "KERNEL" else 1.22)
	col = d.c
	base = d.at + d.sign[0]
	sz = d.sign[1]
	lines = d.sign[2]

## How much room a name takes on a roof.
static func room(l: Array, size: int) -> Vector2:
	var w := 0.0
	for q in l:
		w = maxf(w, G.disp.get_string_size(q, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
	return Vector2(w + 20, size * (1.35 + 1.05 * (l.size() - 1)))

func follow(c: Vector2) -> void:
	var off := base - c
	visible = absf(off.x) < 750 and absf(off.y) < 1250
	if visible:
		var k := 1.0 + h * .00105
		position = c + off * k
		scale = Vector2(k, k)

func _draw() -> void:
	var r := room(lines, sz)
	draw_rect(Rect2(-r / 2, r), Color(.015, .02, .04, .72))
	Art.halo(self, Vector2.ZERO, r.x * .6, Color(col, .16))
	for i in lines.size():
		Art.text(self, G.disp, Vector2(0, sz * (.32 + 1.05 * (i - (lines.size() - 1) / 2.0))), lines[i], sz, col.lerp(Color.WHITE, .35), 1)
