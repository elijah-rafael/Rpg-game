class_name Ui
extends Control
## Small immediate-mode kit: screens draw themselves each frame and register tap areas as they go.

static var draw_every := 1       # automated tests skip frames nobody looks at
static var notch := Vector2.ZERO # and pretend that there is a camera at the top and a bar at the bottom, in our units

var hits: Array = []
var down := -1
var down_pos := Vector2.ZERO
var held := Vector2.ZERO
var held_rect := Rect2()
var t := 0.0
var scroll := 0.0
var scroll_max := 0.0
var dragging := false
var appear := 0.0
var ready_at := 0.0              # a press before this moment was meant for what was there before, or for a button that still moves
var down_at := 0.0
var fling := 0.0                 # leftover scroll speed after a flick
var knobs := {}                  # switch id -> how far across its knob is

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(dt: float) -> void:
	t += dt
	appear = minf(1, appear + dt * 5)
	if down >= 0 and not handles():
		let_go()              # closed under a finger: that finger comes up somewhere else, and the next one has to count
	if down < 0 and fling != 0:
		scroll = clampf(scroll + fling * dt, 0, scroll_max)
		fling = move_toward(fling * (1 - minf(1, dt * 3.2)), 0, 30 * dt)
	if Engine.get_process_frames() % draw_every == 0:
		queue_redraw()

func view() -> Vector2:
	return get_viewport_rect().size

## Room to leave for a camera notch or the gesture bar, in our units.
static func _safe(bottom: bool) -> float:
	if OS.get_name() != "Android":
		return notch.y if bottom else notch.x
	var win := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	if win.x <= 0 or win.y <= 0 or safe.size.y <= 0:
		return 0.0
	var px: float = win.y - safe.end.y if bottom else safe.position.y
	return clampf(px / minf(win.x / 720.0, win.y / 1280.0), 0, 130)

static func top() -> float:
	return _safe(false)

static func bot() -> float:
	# always leave a little for the gesture bar
	return maxf(14, _safe(true))

## Largest size up to `size` at which s fits in w.
static func fit(f: Font, s: String, size: int, w: float) -> int:
	while size > 10 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > w:
		size -= 1
	return size

## Centred paragraph; returns its height.
func cpara(y: float, s: String, w: float, size: int, col: Color, f: Font = null) -> float:
	if f == null:
		f = G.font
	draw_multiline_string(f, Vector2((view().x - w) / 2, y + size), s, HORIZONTAL_ALIGNMENT_CENTER, w, size, -1, col)
	return f.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_CENTER, w, size).y

func begin() -> void:
	hits.clear()

func hit(r: Rect2, cb: Callable) -> void:
	hits.append([r, cb])

func btn(r: Rect2, s: String, cb: Callable, col := Color("4aa8ff"), size := 22, on := true, align := 1) -> void:
	var press := held_rect == r and down >= 0 and not dragging
	var c := col if on else Color(col.r * .45, col.g * .45, col.b * .45)
	Art.panel(self, r.grow(-2 if press else 0), c, Color(c.r * .10, c.g * .11, c.b * .14, .96) if not press else Color(c.r * .3, c.g * .3, c.b * .3, .97), 10)
	var y := r.position.y + r.size.y / 2 + size * .36
	var tc := Color(1, 1, 1, .95 if on else .4)
	if align == 1:
		Art.text(self, G.bold, Vector2(r.get_center().x, y), s, size, tc, 1)
	else:
		Art.text(self, G.bold, Vector2(r.position.x + 20, y), s, size, tc, 0, r.size.x - 30)
	if on and cb.is_valid():
		hits.append([r, cb])

## A sliding switch, 88 wide, starting at p: knob right and lit is on, knob left and grey is off.
func toggle(p: Vector2, on: bool, id: String) -> void:
	var k: float = lerpf(knobs.get(id, 1.0 if on else 0.0), 1.0 if on else 0.0, .3)
	knobs[id] = k
	var c := Color("5a6a88").lerp(Color("62e08a"), k)
	var a := p + Vector2(20, 0)
	var b := p + Vector2(68, 0)
	for x in [[20.0, c], [17.0, Color(.02, .03, .05).lerp(Color(.10, .36, .20), k)]]:
		draw_circle(a, x[0], x[1], true, -1, true)
		draw_circle(b, x[0], x[1], true, -1, true)
		draw_rect(Rect2(a.x, a.y - x[0], 48, x[0] * 2), x[1])
	Art.text(self, G.bold, p + Vector2(32 if on else 57, 6), "ON" if on else "OFF", 16, Color(1, 1, 1, .95 if on else .6), 1)
	draw_circle(a.lerp(b, k), 13, Color(.55, .62, .74).lerp(Color.WHITE, k), true, -1, true)

## Wrapped paragraph; returns its height.
func para(p: Vector2, s: String, w: float, size: int, col: Color, f: Font = null, max_lines := -1) -> float:
	if f == null:
		f = G.font
	draw_multiline_string(f, p + Vector2(0, size), s, HORIZONTAL_ALIGNMENT_LEFT, w, size, max_lines, col)
	return f.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, w, size, max_lines).y

## Forgets the finger that is down.
func let_go() -> void:
	down = -1
	dragging = false
	fling = 0

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		let_go()

func handles() -> bool:
	return visible and is_inside_tree()

func _input(e: InputEvent) -> void:
	if not handles():
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			if down < 0:
				down = e.index
				down_at = t
				down_pos = e.position
				held = e.position
				dragging = false
				fling = 0
				held_rect = Rect2()
				for i in range(hits.size() - 1, -1, -1):
					if hits[i][0].has_point(e.position):
						held_rect = hits[i][0]
						break
		elif e.index == down:
			down = -1
			# the phone takes a touch away when the hand swipes home or a call comes in: that is not a tap
			if not dragging and not e.canceled:
				_up(e.position)
		get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag:
		if e.index == down:
			if not dragging and e.position.distance_to(down_pos) > 18:
				dragging = scroll_max > 0 or held_rect.size == Vector2.ZERO
			if dragging:
				scroll = clampf(scroll - e.relative.y, 0, scroll_max)
				fling = clampf(lerpf(fling, -e.velocity.y, .5), -3500, 3500)
			held = e.position
		get_viewport().set_input_as_handled()

## What lies on top at p: its number in hits, or -1.
func _at(p: Vector2) -> int:
	for i in range(hits.size() - 1, -1, -1):
		if hits[i][0].has_point(p):
			return i
	return -1

## A finger comes up at p. It only counts for what it went down on; one that slid somewhere else presses nothing.
func _up(p: Vector2) -> void:
	if down_at < ready_at:
		return
	if _at(p) == _at(down_pos):
		tap(p)
	elif p.distance_to(down_pos) <= 18:
		tap(down_pos)             # a thumb that rolled a little over the edge of a button

func tap(p: Vector2) -> void:
	for i in range(hits.size() - 1, -1, -1):
		if hits[i][0].has_point(p):
			var cb: Callable = hits[i][1]
			if not cb.is_valid():
				return             # a puzzle that has just been solved
			Snd.play("tick", -8)
			cb.call()
			return
	tap_empty(p)

func tap_empty(_p: Vector2) -> void:
	pass
