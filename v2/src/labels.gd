class_name Labels
extends Node2D
## Words that have to be readable wherever you stand: the names of doors, what people say in the street, the levels of
## enemies, and the names of streets where a building leans across them. Drawn over all the buildings.

const Z := 3830                  # over the last building (Stack), under the monorail (Traffic)

var world
var over: Array = []             # per street name: how much of it a building hides, 0..1
var turn := 0

var signs: Array = []            # where the names of doors are, so that they don't cover each other

func _ready() -> void:
	if world.id == "city":
		over.resize(City.d.names.size())
		over.fill(0.0)

func _process(dt: float) -> void:
	visible = not world.riding
	if world.id == "city" and visible:
		turn += 1
		for i in over.size():
			var q: Array = City.d.names[i]
			if world.on_screen(q[0], 260):
				if (turn + i) % 6 == 0:
					over[i] = move_toward(over[i], 1.0 if hidden(q) else 0.0, dt * 6 * 4)
			else:
				over[i] = 0.0
	queue_redraw()

## Does a building stand between the camera and any part of this name?
func hidden(q: Array) -> bool:
	var c: Vector2 = world.cam.position
	var w := G.disp.get_string_size(q[1], HORIZONTAL_ALIGNMENT_LEFT, -1, q[2]).x / 2
	var al := Vector2.from_angle(q[4])
	var at := [q[0], q[0] + al * w * .8, q[0] - al * w * .8]
	for k in world.view.chunks:
		for i in world.view.chunks[k].ids:
			var b: Dictionary = City.d.b[i]
			if b.at.distance_squared_to(q[0]) > 810000:
				continue
			for p in at:
				if covers(b, p, c):
					return true
	return false

## A point is behind a building if some height of the building, leaning away from the camera, lies over it.
static func covers(b: Dictionary, p: Vector2, c: Vector2) -> bool:
	for h in [0.0, .25, .5, .75, 1.0]:
		if Geometry2D.is_point_in_polygon(c + (p - c) / (1 + b.high * h * .00105), b.fp):
			return true
	return false

func _draw() -> void:
	signs.clear()
	if world.id == "city":
		for i in over.size():
			if over[i] > .01:
				var q: Array = City.d.names[i]
				var w := G.disp.get_string_size(q[1], HORIZONTAL_ALIGNMENT_LEFT, -1, q[2]).x
				draw_set_transform(q[0], q[4])
				draw_rect(Rect2(-w / 2 - 12, -q[2] * .62, w + 24, q[2] * 1.24), Color(.02, .03, .06, .62 * over[i]))
				Art.text(self, G.disp, Vector2(0, q[2] * .35), q[1], q[2], Color(q[3].lerp(Color.WHITE, .25), .85 * over[i]), 1)
		draw_set_transform(Vector2.ZERO)
	var first := []
	for e in world.ents:
		if e.visible and world.on_screen(e.global_position, 260):
			if e.bark_t > 0:
				first.append(e)
			else:
				e.draw_words(self)
	if world.crowd and world.crowd.visible:
		world.crowd.draw_saying(self)
	for e in first:
		e.draw_words(self)
