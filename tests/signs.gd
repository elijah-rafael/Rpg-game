extends Node
## Stands in front of every street door and looks: is the name on the roof on the screen, and can you see the door?
func _ready():
	City.read(); Content.read()
	var all: Array = City.d.b
	var named: Array = all.filter(func(b): return b.name != "")
	var bad := {}
	var n := 0
	for id in City.d.doors:
		var dr: Array = City.d.doors[id]
		var p: Vector2 = dr[0] - dr[1] * 40
		var b = null
		for x in named:
			if Geometry2D.is_point_in_polygon(p, x.fp): b = x
		if b == null: print("BAD no building at door ", id); continue
		n += 1
		var near: Array = all.filter(func(x): return x != b and x.at.distance_to(dr[0]) < 1500)
		for back in [70.0, 160.0]:
			var c: Vector2 = dr[0] + dr[1] * back
			for x in near + [b]:
				var hid := 0
				for s in [-20, 0, 20]:
					if Labels.covers(x, dr[0] + dr[1] * 8 + dr[1].orthogonal() * s, c): hid += 1
				if hid > 0: print("BAD door ", b.name, " hidden at ", back, " by ", x.name, x.at.round(), " ", hid)
			if back > 70: continue
			var h: float = b.z * (1.0 if b.z <= 125 or b.s == "U" else 1.22)
			var k := 1 + h * .00105
			var at: Vector2 = c + (b.at + b.sign[0] - c) * k
			var r := RoofSign.room(b.sign[2], b.sign[1]) / 2 * k
			if absf(at.x - c.x) + r.x > 362 or absf(at.y - c.y) + r.y > 640: print("BAD name off screen from the door ", b.name, " ", (at - c).round(), " ", r.round())
			for x in near:
				if x.high <= h: continue
				var hid := 0
				for q in [Vector2.ZERO, r * Vector2(-1, 0), r * Vector2(1, 0), r * Vector2(0, -1), r * Vector2(0, 1)]:
					var pt: Vector2 = at + q * .9
					if Geometry2D.is_point_in_polygon(c + (pt - c) / (1 + x.high * .00105), x.fp) : hid += 1
				if hid > 0: print("BAD name ", b.name, " behind ", x.name, x.at.round(), " ", hid)
	print("looked at ", n)
	get_tree().quit()
