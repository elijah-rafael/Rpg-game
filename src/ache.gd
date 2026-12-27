class_name Ache
extends RefCounted
## What TRACE and TEMP mutter when they are badly hurt, in a small bubble over whoever says it, so that nobody forgets
## to rest or to use a patch. Soon after it gets worse, then once in a while. The lines are in data/hurt.txt.

static var pools := {}           # name -> [[[who, text], ...], ...]
static var said := []            # nothing is said twice before everything that fits has been said

var world
# these two last from one place to the next, or every door would set them off again
static var level := {}           # who -> how badly they were hurt the last time we looked
static var wait := 0.0
var talk: Array = []             # what is still to be said: [who, text]
var now := []                    # who, its lines, seconds left, seconds in all
static var last := ""

static func read() -> void:
	if not pools.is_empty():
		return
	var to := []
	for l in FileAccess.get_file_as_string("res://data/hurt.txt").split("\n"):
		l = l.strip_edges()
		if l.begins_with("=="):
			to = []
			pools[l.substr(2).strip_edges()] = to
		elif l != "" and not l.begins_with("#"):
			to.append(Array(l.split(" // ")).map(func(s): return ["trace" if s.begins_with("T:") else "temp", s.substr(2).strip_edges()]))

func step(dt: float) -> void:
	var worse := false
	var worst := 0
	for p in G.who():
		var h := G.hurt(p)
		if h > level.get(p, 0):
			worse = true
		level[p] = h
		worst = maxi(worst, h)
	if worse:
		wait = minf(wait, randf_range(2.0, 3.5)) if wait > 0 else randf_range(2.0, 3.5)
	if worst == 0 or world.busy or world.riding or world.in_alley():
		talk.clear()
		now.clear()
		return
	if world.frozen():
		return
	if not now.is_empty():
		now[2] -= dt
		if now[2] <= 0:
			now.clear()
		return
	if not talk.is_empty():
		var q: Array = talk.pop_front()
		var secs: float = 2.2 + q[1].length() * .055
		now = [q[0], Crowd.in_two(q[1]), secs, secs]
		return
	wait -= dt
	if wait <= 0:
		wait = randf_range(32, 48) if worst == 2 else randf_range(55, 85)
		talk = pick(worst).duplicate()

## Something that fits: about how they feel, or about what would help.
func pick(worst: int) -> Array:
	read()
	var from := []
	for p in G.who():
		if G.hurt(p) == worst:
			# each of these counts more than what is said about beds and shops
			for i in 2:
				from.append(p + str(worst))
	from.append("rest")
	from.append("item" if G.items.keys().any(func(i): return Data.HEALS.get(i, [0])[0] > 0) else "none")
	if City.sector(world.player.position) == "4" and world.id == "city":
		from.append("home")
	var fresh := func(x: String) -> Array:
		return pools[x].filter(func(l): return not said.has(l[0][1]) and l.all(func(q): return q[0] in G.who()))
	if from.all(func(x): return fresh.call(x).is_empty()):
		# everything has been said: all but the latest may be said again
		said = said.slice(-14)
	from = from.filter(func(x): return not fresh.call(x).is_empty())
	var other := from.filter(func(x): return x != last)
	if not other.is_empty():
		from = other
	last = from[randi() % from.size()]
	var fit: Array = fresh.call(last)
	var got: Array = fit[randi() % fit.size()]
	said.append(got[0][1])
	return got

## Drawn by labels.gd over everything else in the street. Under them when somebody's bubble is over them.
func draw(ci: CanvasItem) -> void:
	if now.is_empty():
		return
	var at: Vector2 = world.player.position
	if now[0] == "temp" and world.trail.size() > 17:
		at = world.trail[17]
	var a := minf(clampf(now[2] * 2, 0, 1), clampf((now[3] - now[2]) * 5, 0, 1))
	var c: Color = Art.hp_col(maxi(1, G.hurt(now[0])))
	var w := 0.0
	for l in now[1]:
		w = maxf(w, G.font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x)
	var h: float = 10 + 22 * now[1].size()
	var under: bool = world.near != null
	var o: Vector2 = world.fit(at, w / 2 + 18)
	var box := Rect2(o.x - w / 2 - 12, at.y + 40 if under else at.y - 40 - h, w + 24, h)
	ci.draw_rect(box, Color(.02, .03, .06, .92 * a))
	ci.draw_rect(box, Color(c, .85 * a), false, 1.6)
	var tip := Vector2(at.x, box.position.y if under else box.end.y)
	var d := -1.0 if under else 1.0
	ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(-7, 0), tip + Vector2(7, 0), tip + Vector2(0, 10 * d)]), Color(c, .85 * a))
	for i in now[1].size():
		Art.text(ci, G.font, Vector2(o.x, box.position.y + 22 + i * 22), now[1][i], 18, Color(1, 1, 1, a), 1)
