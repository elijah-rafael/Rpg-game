class_name Credits
extends Ui
## Who made the game, what you may do with it, and the licences of what it is built with. Opens over the title.
## The words are in data/credits.txt. The licence texts come from the engine itself, so they always fit the version in use.

signal closed

const HEAD := 0
const NAME := 1
const TEXT := 2
const SMALL := 3
const BUTTON := 4
const SPACE := 5
const M := 44.0                  # margin left and right
const TOP := 196.0               # where the page begins, under the title

var page := ""                   # "" the credits, "all" the licence texts
var rows: Array = []             # [kind, text, y, height]
var tall := 0.0
var wide := 0.0
var kept := 0.0                  # how far down the credits were when the licences opened
var body := Control.new()        # the text: cut off at the edges of the page

func _init() -> void:
	super()
	visible = false
	body.clip_contents = true
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.draw.connect(_page)
	add_child(body)

## Never takes a touch while the title it lies on is away.
func handles() -> bool:
	return super() and is_visible_in_tree()

func open() -> void:
	kept = 0
	_show("")
	visible = true

func _show(p: String) -> void:
	let_go()
	page = p
	scroll = kept if p == "" else 0.0
	appear = 0
	wide = 0                    # _draw lays it out

## One page back: the button at the bottom, and the phone's own.
func back() -> void:
	if page != "":
		_show("")
		return
	let_go()
	visible = false
	closed.emit()

func _licences() -> void:
	kept = scroll
	_show("all")

func _draw() -> void:
	begin()
	var v := view()
	var foot := v.y - bot() - 100
	var from := top() + TOP
	if wide != v.x:
		wide = v.x
		_lay(v.x - 2 * M)
	scroll_max = maxf(0, tall - (foot - 24 - from))
	scroll = clampf(scroll, 0, scroll_max)
	body.position = Vector2(0, from)
	body.size = Vector2(v.x, foot - 24 - from)
	body.modulate.a = appear
	body.queue_redraw()
	draw_rect(Rect2(Vector2.ZERO, v), Color("060914"))
	Art.halo(self, Vector2(v.x / 2, top() + 90), 420, Color(Art.BLUE, .16))
	var name := "DANGLING POINTER" if page == "" else "LICENCES"
	var under := "© 2027 Mislav Mijatović. All rights reserved." if page == "" else "Of the engine, the fonts and everything in them"
	Art.text(self, G.disp, Vector2(v.x / 2, top() + 98), name, 50, City.CYAN, 1)
	Art.text(self, G.font, Vector2(v.x / 2, top() + 140), under, 20, Color(1, 1, 1, .8), 1)
	draw_line(Vector2(M, from - 18), Vector2(v.x - M, from - 18), Color(City.CYAN, .35), 1.5)
	if page == "":
		for r in rows:
			if r[0] == BUTTON:
				var b := Rect2(M, from + r[2] - scroll, v.x - 2 * M, r[3])
				var seen := b.intersection(Rect2(body.position, body.size))
				if seen.has_area():
					hit(seen, _licences)
	btn(Rect2(20, foot, v.x - 40, 84), "Back", back, Color("90a0b8"), 25)

## Only what is on the screen is drawn: the licences are some hundred screens long.
func _page() -> void:
	var h := body.size.y
	var w := body.size.x - 2 * M
	for r in rows:
		var y: float = r[2] - scroll
		if y > h: break
		if y + r[3] < 0: continue
		match r[0]:
			HEAD: Art.text(body, G.disp, Vector2(M, y + 28), r[1], 28, City.ROSE)
			NAME: Art.text(body, G.bold, Vector2(M, y + 23), r[1], 23, Color.WHITE)
			TEXT, SMALL:
				var s := 20 if r[0] == TEXT else 17
				body.draw_multiline_string(G.font, Vector2(M, y + s), r[1], HORIZONTAL_ALIGNMENT_LEFT, w, s, -1, Color(1, 1, 1, .82 if r[0] == TEXT else .66))
			BUTTON:
				var b := Rect2(M, y, w, r[3])
				Art.panel(body, b, Color(Art.BLUE, .8), Color(.03, .06, .11, .96), 10)
				Art.text(body, G.bold, Vector2(w / 2 + M, y + r[3] / 2 + 8), r[1], 22, Color(1, 1, 1, .95), 1)
	# the text fades out where the page is cut
	for i in 10:
		var a := .9 * (1 - i / 10.0)
		if scroll > 2: body.draw_rect(Rect2(0, i * 4, body.size.x, 4), Color(.024, .035, .078, a * minf(1, scroll / 40)))
		if scroll < scroll_max - 2: body.draw_rect(Rect2(0, h - i * 4 - 4, body.size.x, 4), Color(.024, .035, .078, a * minf(1, (scroll_max - scroll) / 40)))
	if scroll_max > 0:
		var bar := maxf(50, h * h / (h + scroll_max))
		body.draw_rect(Rect2(body.size.x - 14, (h - bar) * scroll / scroll_max, 4, bar), Color(Art.BLUE, .8))

func _lay(w: float) -> void:
	rows.clear()
	tall = 6
	if page == "":
		_credits(w)
	else:
		_all(w)
	tall += 30

func _add(kind: int, s: String, w: float) -> void:
	var h := 0.0
	match kind:
		HEAD: h = 46
		NAME: h = 34
		BUTTON: h = 76
		TEXT, SMALL: h = G.font.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, w, 20 if kind == TEXT else 17).y
	rows.append([kind, s, tall, h])
	tall += h + [0, 0, 14, 12, 14][kind]

func _credits(w: float) -> void:
	for l in FileAccess.get_file_as_string("res://data/credits.txt").split("\n", false):
		if l.begins_with("#"):
			continue
		elif l.begins_with("== "):
			tall += 26 if rows.size() else 0
			_add(HEAD, l.substr(3), w)
		elif l.begins_with("* "):
			_add(NAME, l.substr(2).get_slice(" | ", 0), w)
			_add(TEXT, l.get_slice(" | ", 1), w)
		elif l.begins_with("> "):
			_add(SMALL, l.substr(2), w)
		elif l == "[licences]":
			_add(BUTTON, "Full licence texts", w)
		else:
			_add(TEXT, l, w)

func _all(w: float) -> void:
	_add(HEAD, "GODOT ENGINE", w)
	_text(Engine.get_license_text(), w)
	tall += 26
	_add(HEAD, "FONTS", w)
	_text(FileAccess.get_file_as_string("res://assets/fonts/OFL.txt"), w)
	tall += 26
	_add(HEAD, "PARTS OF THE ENGINE", w)
	_add(SMALL, "Every part the engine can contain. Some of them are not used on a phone.", w)
	for c in Engine.get_copyright_info():
		_add(NAME, c.name, w)
		var who: Array[String] = []
		for p in c.parts:
			for x in p.copyright:
				if not "© " + x in who: who.append("© " + x)
			if not "Licence: " + p.license in who: who.append("Licence: " + p.license)
		_add(SMALL, "\n".join(who), w)
	_add(NAME, "AndroidX, Kotlin, kotlinx.coroutines", w)
	_add(SMALL, "© The Android Open Source Project\n© JetBrains s.r.o. and Kotlin contributors\nLicence: Apache-2.0", w)
	_add(NAME, "LLVM libc++", w)
	_add(SMALL, "© LLVM Project contributors\nLicence: Apache-2.0 with LLVM exceptions", w)
	var texts := Engine.get_license_info()
	for id in texts:
		tall += 26
		_add(HEAD, id, w)
		_text(texts[id], w)

## Licences come cut into lines for a wide screen. The words stay the same, the lines fit this one.
func _text(s: String, w: float) -> void:
	for p in s.replace("\r", "").split("\n\n", false):
		var o := ""
		for l in p.split("\n"):
			var x := l.strip_edges()
			if x == "" or x.lstrip("-=*") == "":
				continue
			var item := x.left(2) in ["- ", "* "] or x.begins_with("Copyright") or x.begins_with("http")
			o += ("" if o == "" else "\n" if item else " ") + x
		if o != "":
			_add(SMALL, o, w)
