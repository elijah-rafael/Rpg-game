class_name RoofSign
extends Node2D
## A building's name on its roof, moving with the extrusion.

var base := Vector2.ZERO
var h := 0.0
var col := Color.WHITE
var s := ""
var sz := 20
var b := {}

func setup(d: Dictionary) -> void:
	b = d
	base = Vector2(d.x, d.y)
	h = d.z * (1.0 if d.z <= 125 or d.get("s", "") == "U" else 1.22)
	col = d.c
	s = d.name
	var w: float = d.w * .74
	sz = 40
	while sz > 11 and G.disp.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > w:
		sz -= 1
	if d.get("s", "") == "U":
		base.y -= d.h * .30

func follow(c: Vector2) -> void:
	var off := base - c
	visible = absf(off.x) < 750 and absf(off.y) < 1250
	if visible:
		var k := 1.0 + h * .00105
		position = c + off * k
		scale = Vector2(k, k)

func _draw() -> void:
	var w := G.disp.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	draw_rect(Rect2(-w / 2 - 10, -sz * .7, w + 20, sz * 1.35), Color(.015, .02, .04, .72))
	Art.halo(self, Vector2.ZERO, w * .62, Color(col, .16))
	Art.text(self, G.disp, Vector2(0, sz * .32), s, sz, col.lerp(Color.WHITE, .35), 1)
	if s == "STEWARD":
		Art.text(self, G.bold, Vector2(0, sz * .32 + 34), "%d DAYS" % (211 if G.stage < 13 else 0), 20, Color(1, 1, 1, .9), 1)
		Art.text(self, G.font, Vector2(0, sz * .32 + 52), "without an incident", 12, Color(1, 1, 1, .6), 1)
