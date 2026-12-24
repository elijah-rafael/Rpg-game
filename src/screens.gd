class_name Screens
extends Ui
## Title, shop, tram, game over and the ending terminal: one small screen each.

signal chose(v)

var mode := ""
var data := {}
var term: Array = []
var cur := ""
var term_full := ""
var paint_t := 0.0

func open(m: String, d := {}) -> void:
	mode = m
	data = d
	appear = 0
	scroll = 0
	visible = true

func out(v) -> void:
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
	var hz := v.y * .74
	Art.halo(self, Vector2(v.x * .5, hz), v.x * .55, Color(City.ROSE, .10))
	Art.halo(self, Vector2(v.x * .74, hz - 60), v.x * .3, Color(City.CYAN, .12))
	for layer in 3:
		var x := -40.0 - fmod(t * (3 + layer * 4), 60)
		rng.seed = 100 + layer
		while x < v.x + 60:
			var w := rng.randf_range(50, 130)
			var h := rng.randf_range(90, 340) * (1.0 - layer * .22)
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
	Art.actor(self, hp, Data.LOOK["TRACE"], 46, t)
	Art.halo(self, Vector2(v.x / 2, 150), 520, Color(Art.BLUE, .10))
	Art.text(self, G.disp, Vector2(v.x / 2, 168), "DANGLING POINTER", 88, Color(.82, .92, 1), 1)
	Art.text(self, G.font, Vector2(v.x / 2, 212), "a reference to something that is no longer there", 20, Color(.6, .78, 1, .75), 1)
	var y := 262.0
	if G.has_save():
		btn(Rect2(v.x / 2 - 170, y, 340, 70), "CONTINUE", out.bind("continue"), Art.BLUE, 26)
		y += 84
	btn(Rect2(v.x / 2 - 170, y, 340, 70), "NEW CASE", out.bind("new"), City.ROSE, 26)
	Art.text(self, G.font, Vector2(inset() + 20, v.y - 18), "v" + str(ProjectSettings.get_setting("application/config/version")), 14, Color(1, 1, 1, .35))

func _confirm(v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, v), Color(.01, .015, .03, .97))
	Art.text(self, G.disp, Vector2(v.x / 2, v.y / 2 - 90), data.text, 32, Color.WHITE, 1)
	Art.text(self, G.font, Vector2(v.x / 2, v.y / 2 - 50), data.sub, 19, Color(1, 1, 1, .65), 1)
	btn(Rect2(v.x / 2 - 290, v.y / 2, 280, 74), data.yes, out.bind(true), City.ROSE)
	btn(Rect2(v.x / 2 + 10, v.y / 2, 280, 74), data.no, out.bind(false), Art.BLUE)

func _shop(v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, v), Color(.008, .014, .022, .93))
	var s: Array = Data.SHOPS[data.id]
	Art.text(self, G.disp, Vector2(v.x / 2, 60), s[0], 38, City.GREEN, 1)
	Art.text(self, G.bold, Vector2(v.x / 2, 94), "%d tokens" % G.tokens, 21, Art.AMBER, 1)
	var y := 118.0
	var w := minf(860, v.x - 80)
	for id in s[1]:
		var p := G.price(Data.ITEMS[id][2])
		var r := Rect2((v.x - w) / 2, y, w, 80)
		btn(r, "", _buy.bind(id, p), City.GREEN, 22, G.tokens >= p)
		Art.text(self, G.bold, r.position + Vector2(22, 36), Data.ITEMS[id][0], 23, Color.WHITE)
		Art.text(self, G.font, r.position + Vector2(22, 62), Data.ITEMS[id][1], 16, Color(1, 1, 1, .65))
		Art.text(self, G.font, Vector2(r.end.x - 230, y + 48), "have %d" % G.count(id), 16, Color(1, 1, 1, .55))
		Art.text(self, G.bold, Vector2(r.end.x - 100, y + 50), "%d t" % p, 24, Art.AMBER)
		y += 90
	btn(Rect2(v.x / 2 - 110, v.y - 82, 220, 64), "Done", out.bind(0), Color("90a0b8"))

func _buy(id: String, p: int) -> void:
	if G.tokens >= p:
		G.tokens -= p
		G.add_item(id)
		Snd.play("coin", -3)

func _bus(v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, v), Color(.008, .014, .022, .9))
	Art.text(self, G.disp, Vector2(v.x / 2, 90), "SYSTEM BUS", 40, City.CYAN, 1)
	Art.text(self, G.font, Vector2(v.x / 2, 126), "All stops. Everything in this town goes through here eventually.", 18, Color(1, 1, 1, .6), 1)
	var y := 160.0
	for i in City.BUS.size():
		var here: bool = City.BUS[i][0] == data.here
		btn(Rect2(v.x / 2 - 260, y, 520, 68), City.BUS[i][0] + ("   (you are here)" if here else ""), out.bind(i), City.CYAN, 23, not here)
		y += 80
	btn(Rect2(v.x / 2 - 110, v.y - 82, 220, 64), "Stay", out.bind(-1), Color("90a0b8"))

func _over(v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, v), Color(.02, .008, .014, .95))
	Art.text(self, G.disp, Vector2(v.x / 2, v.y * .26), "PROCESS TERMINATED", 52, Color("ff6070"), 1)
	Art.text(self, G.font, Vector2(v.x / 2, v.y * .26 + 44), "trace.service: main process exited, code=killed. Restart policy: on-failure.", 18, Color(1, 1, 1, .65), 1)
	btn(Rect2(v.x / 2 - 230, v.y * .45, 460, 72), "Restart the fight", out.bind("retry"), Art.BLUE)
	btn(Rect2(v.x / 2 - 230, v.y * .45 + 86, 460, 72), "Restart with relaxed timing", out.bind("assist"), City.GREEN, 21)
	if not data.story:
		btn(Rect2(v.x / 2 - 230, v.y * .45 + 172, 460, 72), "Wake up at the office", out.bind("home"), Color("90a0b8"), 21)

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
	lines = lines.slice(maxi(0, lines.size() - 17))
	var y := 60.0
	for i in lines.size():
		var last := i == lines.size() - 1
		var s: String = lines[i]
		var c := Color("ff7080") if s.contains("CRITICAL") or s.contains("FAILED") else (Color("9fd8ff") if s.begins_with("\"It") else Color("a8f0c0"))
		Art.text(self, G.font, Vector2(inset() + 60, y), s + ("_" if last and fmod(t, 1) < .5 else ""), 22, c)
		y += 36
