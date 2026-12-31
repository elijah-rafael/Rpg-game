class_name Screens
extends Ui
## Title, shop, tram, game over and the ending terminal: one small screen each.

signal chose(v)

var mode := ""
var data := {}
var answered := false
var term: Array = []
var cur := ""
var term_full := ""
var paint_t := 0.0

func open(m: String, d := {}) -> void:
	mode = m
	data = d
	answered = false
	if m == "title":
		data.pair = G.saved_partner()
	appear = 0
	scroll = 0
	visible = true

## One answer for each question: a second finger or the back button in the same instant must not answer the next one.
func out(v) -> void:
	if answered: return
	answered = true
	hits.clear()
	chose.emit.call_deferred(v)

func _draw() -> void:
	begin()
	scroll_max = 0
	var v := view()
	match mode:
		"title": _title(v)
		"confirm": _confirm(v)
		"shop": _shop(v)
		"bus": _bus(v)
		"over": _over(v)
		"term": _term(v)

func _title(v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, v), Color(.014, .019, .034))
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var hz := v.y * .56
	Art.halo(self, Vector2(v.x * .5, hz), v.x * .9, Color(City.ROSE, .10))
	Art.halo(self, Vector2(v.x * .74, hz - 60), v.x * .6, Color(City.CYAN, .12))
	for layer in 3:
		var x := -40.0 - fmod(t * (3 + layer * 4), 60)
		rng.seed = 100 + layer
		while x < v.x + 60:
			var w := rng.randf_range(50, 130)
			var h := rng.randf_range(110, 430) * (1.0 - layer * .22)
			var c: Color = [City.VIOLET, City.CYAN, City.ROSE, City.TEAL][rng.randi() % 4]
			var sh := .022 + layer * .010
			draw_rect(Rect2(x, hz - h, w, h), Color(sh, sh * 1.25, sh * 2.0))
			draw_line(Vector2(x, hz - h), Vector2(x + w, hz - h), Color(c, .14 + layer * .14), 1.5)
			for i in int(w * h / 1100):
				var q := Vector2(x + 7 + rng.randi_range(0, int(w - 18) / 11) * 11, hz - h + 10 + rng.randi_range(0, int(h - 16) / 14) * 14)
				var a := rng.randf()
				if a < .6:
					draw_rect(Rect2(q, Vector2(5, 8)), Color(c.lerp(Color(1, .8, .5), a), .10 + layer * .12))
			x += w + rng.randf_range(2, 16)
	draw_rect(Rect2(0, hz, v.x, v.y - hz), Color(.018, .024, .040))
	draw_line(Vector2(0, hz), Vector2(v.x, hz), Color(City.CYAN, .4), 2)
	for i in 26:
		var x := v.x * rng.randf()
		draw_line(Vector2(x, hz + 6), Vector2(x, hz + rng.randf_range(24, 120)), Color([City.ROSE, City.CYAN, City.GOLD][i % 3], .06), rng.randf_range(3, 12))
	var hp := Vector2(v.x * .5, hz + 54)
	Art.halo(self, hp, 240, Color(Art.BLUE, .16))
	var pr := fmod(t * .35, 1.0)
	draw_set_transform(hp, 0, Vector2(1, .45))
	draw_arc(Vector2.ZERO, 60 + pr * 520, 0, TAU, 80, Color(Art.BLUE, (1 - pr) * .5), 3, true)
	draw_set_transform(Vector2.ZERO)
	if data.get("pair", false):
		var tp := hp + Vector2(78, 6)
		Art.halo(self, tp, 190, Color(Data.LOOK["TEMP"].col, .16))
		var lk: Dictionary = Data.LOOK["TEMP"].duplicate()
		lk.ctx = .4
		Art.actor(self, tp + Vector2(0, sin(t * 1.7) * 3), lk, 40, t)
		hp.x -= 62
	Art.actor(self, hp, Data.LOOK["TRACE"], 46, t)
	var ly := top() + v.y * .10
	Art.halo(self, Vector2(v.x / 2, ly + 40), 420, Color(Art.BLUE, .10))
	Art.text(self, G.disp, Vector2(v.x / 2, ly + 60), "DANGLING", 112, Color(.82, .92, 1), 1)
	Art.text(self, G.disp, Vector2(v.x / 2, ly + 162), "POINTER", 112, Color(.82, .92, 1), 1)
	var tag := Rect2(v.x / 2 - 70, ly + 186, 140, 44)
	draw_rect(tag, Color(.02, .03, .055, .8))
	draw_rect(tag, Art.AMBER, false, 2)
	Art.text(self, G.disp, tag.get_center() + Vector2(0, 11), "DEMO", 30, Art.AMBER, 1)
	var y := v.y - bot() - v.y * .07 - (188 if G.has_save() else 92)
	if G.has_save():
		btn(Rect2(v.x / 2 - 230, y, 460, 84), "CONTINUE", out.bind("continue"), Art.BLUE, 30)
		y += 98
	btn(Rect2(v.x / 2 - 230, y, 460, 84), "NEW CASE", out.bind("new"), City.ROSE, 30)
	Art.text(self, G.font, Vector2(20, v.y - bot() - 6), "v" + str(ProjectSettings.get_setting("application/config/version")), 14, Color(1, 1, 1, .35))

func _confirm(v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, v), Color(.01, .015, .03, .97))
	Art.text(self, G.disp, Vector2(v.x / 2, v.y / 2 - 90), data.text, 32, Color.WHITE, 1)
	Art.text(self, G.font, Vector2(v.x / 2, v.y / 2 - 50), data.sub, 19, Color(1, 1, 1, .65), 1)
	btn(Rect2(v.x / 2 - 230, v.y / 2, 460, 84), data.yes, out.bind(true), City.ROSE)
	btn(Rect2(v.x / 2 - 230, v.y / 2 + 100, 460, 84), data.no, out.bind(false), Art.BLUE)

func _shop(v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, v), Color(.008, .014, .022, .95))
	var s: Array = Data.SHOPS[data.id]
	var w := v.x - 40
	var foot := v.y - bot() - 100
	btn(Rect2(20, foot, w, 84), "Done", out.bind(0), Color("90a0b8"), 25)
	var h := 106.0
	# the list grows up from the button, within reach of a thumb
	var y := maxf(top() + 150, foot - 30 - s[1].size() * h)
	Art.text(self, G.disp, Vector2(v.x / 2, y - 70), s[0], fit(G.disp, s[0], 44, w), City.GREEN, 1)
	Art.text(self, G.bold, Vector2(v.x / 2, y - 28), "%d tokens" % G.tokens, 24, Art.AMBER, 1)
	for id in s[1]:
		var p := G.price(Data.ITEMS[id][2])
		var r := Rect2(20, y, w, h - 12)
		btn(r, "", _buy.bind(id, p), City.GREEN, 22, G.tokens >= p)
		Art.text(self, G.bold, r.position + Vector2(22, 39), Data.ITEMS[id][0], 25, Color.WHITE)
		Art.text(self, G.font, r.position + Vector2(22, 71), Data.ITEMS[id][1], 18, Color(1, 1, 1, .7))
		Art.text(self, G.font, Vector2(r.end.x - 210, y + 38), "have %d" % G.count(id), 18, Color(1, 1, 1, .6))
		Art.text(self, G.bold, Vector2(r.end.x - 84, y + 40), "%d t" % p, 25, Art.AMBER)
		y += h

func _buy(id: String, p: int) -> void:
	if G.tokens >= p:
		G.tokens -= p
		G.add_item(id)
		Snd.play("coin", -3)

func _bus(v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, v), Color(.008, .014, .022, .95))
	var w := v.x - 40
	var foot := v.y - bot() - 80
	btn(Rect2(20, foot, w, 68), "Stay", out.bind(-1), Color("90a0b8"), 24)
	var rows := City.BUS.size()
	var y := foot - 14 - rows * 72
	for i in rows:
		var here: bool = City.BUS[i][0] == data.here
		var r := Rect2(20, y + i * 72, w, 64)
		btn(r, City.BUS[i][0] + ("   (you are here)" if here else ""), out.bind(i), City.CYAN, 24, not here)
		_stop(Vector2(r.position.x + 40, r.get_center().y), i, here)
	# the map takes what is left above, as large as it fits
	var y0 := top() + 74
	Art.text(self, G.disp, Vector2(v.x / 2, top() + 56), "SYSTEM BUS", 42, City.CYAN, 1)
	var ratio := City.BOUNDS.size.y / City.BOUNDS.size.x
	var mw := minf(w, (y - 22 - y0) / ratio)
	var at := Vector2((v.x - mw) / 2, y0 + (y - 22 - y0 - mw * ratio) / 2)
	draw_rect(Rect2(at, Vector2(mw, mw * ratio)), Color(.02, .03, .05))
	var tf := CityMap.draw(self, at, mw, true)
	draw_rect(Rect2(at, Vector2(mw, mw * ratio)), Color(City.CYAN, .4), false, 1.5)
	for g in Cases.points():
		if g[0] == "city":
			var q: Vector2 = tf * g[1]
			draw_circle(q, 7, Art.AMBER)
			draw_arc(q, 12 + 3 * sin(t * 4), 0, TAU, 24, Art.AMBER, 2.5, true)
			Art.text(self, G.bold, Vector2(clampf(q.x, at.x + 34, at.x + mw - 34), q.y - 18), "case", 16, Art.AMBER, 1)
	for i in rows:
		var here: bool = City.BUS[i][0] == data.here
		var q: Vector2 = tf * City.BUS[i][1]
		if here:
			draw_arc(q, 18 + fmod(t * 16, 20), 0, TAU, 32, Color(1, 1, 1, 1 - fmod(t * 16, 20) / 20), 2.5, true)
		else:
			hit(Rect2(q - Vector2(30, 30), Vector2(60, 60)), out.bind(i))
		_stop(q, i, here)

## A numbered stop, the same on the map and on its button.
func _stop(p: Vector2, i: int, here: bool) -> void:
	draw_circle(p, 17, Color(.02, .05, .07))
	draw_circle(p, 15, Color.WHITE if here else City.CYAN)
	Art.text(self, G.bold, p + Vector2(0, 7), str(i + 1), 20, Color(.02, .05, .08), 1)

func _over(v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, v), Color(.02, .008, .014, .96))
	Art.text(self, G.disp, Vector2(v.x / 2, v.y * .28), "PROCESS", 84, Color("ff6070"), 1)
	Art.text(self, G.disp, Vector2(v.x / 2, v.y * .28 + 76), "TERMINATED", 84, Color("ff6070"), 1)
	cpara(v.y * .28 + 110, "trace.service: main process exited, code=killed. Restart policy: on-failure.", v.x - 100, 20, Color(1, 1, 1, .7))
	var y := v.y - bot() - 330
	btn(Rect2(40, y, v.x - 80, 84), "Restart the fight", out.bind("retry"), Art.BLUE, 24)
	btn(Rect2(40, y + 98, v.x - 80, 84), "Restart with relaxed timing", out.bind("assist"), City.GREEN, 24)
	if not data.story:
		btn(Rect2(40, y + 196, v.x - 80, 84), "Wake up at the office", out.bind("home"), Color("90a0b8"), 24)

# ------------------------------------------------------------------ the ending

const LOG := [
	["", 1.0], ["[pager]  03:00:00  CRITICAL  prod-03", .5], ["[pager]  \"%s\"", 2.2], ["[pager]  acknowledged by: ines", 2.0], ["", .8],
	["Last login: 211 days ago", 1.4], ["$ uptime", .8], [" 03:04:12 up 1204 days, load average: 0.42, 0.40, 0.38", 1.6],
	["$ ls -la /var/backups", .8], ["-rw-r--r-- 1 root root 0  backup.tar", 2.4], ["$ oh no", 1.0], ["bash: oh: command not found", 1.8],
	["$ smartctl -H /dev/sda", .8], ["SMART overall-health self-assessment test result: FAILED!", 2.2], ["$ who approved this", 1.0], ["bash: syntax error: nobody did", 1.8],
	["$ rsync -aHAX --info=progress2 / /mnt/new_disk/", 1.2], ["  100%   everything.   to-chk=0/406407", 2.6], ["$ sha256sum -c manifest.txt | grep -v OK", 1.0], ["$", 1.6],
	["$ # nothing missing", 1.6], ["$ crontab -e      # removed ninety-one \"|| true\"", 1.8], ["$ tail -f /var/log/trace.log", 1.2], ["\"It was raining in /tmp. It is always raining in /tmp.\"", 2.6],
	["$ # who wrote this?", 2.4], ["$ # leave it running", 2.8]]

func play_terminal(msg: String) -> void:
	open("term")
	term = []
	for l in LOG:
		var s: String = l[0]
		if s.contains("%s"):
			s = s % msg
		if s.begins_with("$ "):
			cur = "$ "
			for ch in s.substr(2):
				cur += ch
				Snd.play("key", -9, randf_range(.9, 1.1))
				await get_tree().create_timer(randf_range(.03, .09)).timeout
			await get_tree().create_timer(.25).timeout
			term.append(cur)
			cur = ""
		else:
			term.append(s)
		await get_tree().create_timer(l[1]).timeout
	await get_tree().create_timer(1.0).timeout

func _term(v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, v), Color(.006, .010, .012))
	var lines := term + [cur]
	var room := int((v.y - top() - bot() - 80) / 38)
	lines = lines.slice(maxi(0, lines.size() - room))
	var y := top() + 60
	for i in lines.size():
		var last := i == lines.size() - 1
		var s: String = lines[i]
		var c := Color("ff7080") if s.contains("CRITICAL") or s.contains("FAILED") else (Color("9fd8ff") if s.begins_with("\"It") else Color("a8f0c0"))
		Art.text(self, G.font, Vector2(24, y), s + ("_" if last and fmod(t, 1) < .5 else ""), 18, c)
		y += 38
