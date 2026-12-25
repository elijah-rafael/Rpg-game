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
	if m == "title":
		data.pair = G.saved_partner()
	appear = 0
	scroll = 0
	visible = true

func out(v) -> void:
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
		"train": _train(v)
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
	Art.text(self, G.disp, Vector2(v.x / 2, ly + 162), "POINTER 2", 112, Color(.82, .92, 1), 1)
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
	var gear: Array = s[2].filter(func(f): return not G.flag_gear.has(f[0]))
	var ups: Array = (s[3] if s.size() > 3 else []).filter(func(u): return G.n("up_" + u) < Data.UPGRADES[u][4])
	var rows: int = s[1].size() + gear.size() + ups.size()
	h = minf(h, (foot - top() - 180) / rows)
	var k := (h - 12) / 94         # a long list squeezes its lines together
	var y := maxf(top() + 150, foot - 30 - rows * h)
	Art.text(self, G.disp, Vector2(v.x / 2, y - 70), s[0], fit(G.disp, s[0], 44, w), City.GREEN, 1)
	Art.text(self, G.bold, Vector2(v.x / 2, y - 28), "%d tokens" % G.tokens, 24, Art.AMBER, 1)
	for id in s[1]:
		var p := G.price(Data.ITEMS[id][2])
		var r := Rect2(20, y, w, h - 12)
		btn(r, "", _buy.bind(id, p), City.GREEN, 22, G.tokens >= p)
		Art.text(self, G.bold, r.position + Vector2(22, 8 + 31 * k), Data.ITEMS[id][0], int(19 + 6 * k), Color.WHITE)
		Art.text(self, G.font, r.position + Vector2(22, 71 * k - 2 * (1 - k)), Data.ITEMS[id][1], 18, Color(1, 1, 1, .7))
		Art.text(self, G.font, Vector2(r.end.x - 210, y + 8 + 30 * k), "have %d" % G.count(id), 18, Color(1, 1, 1, .6))
		Art.text(self, G.bold, Vector2(r.end.x - 84, y + 8 + 32 * k), "%d t" % p, int(19 + 6 * k), Art.AMBER)
		y += h
	for f in gear:
		var p := G.price(f[1])
		var r := Rect2(20, y, w, h - 12)
		btn(r, "", _buy_flag.bind(f[0], p), City.VIOLET, 22, G.tokens >= p)
		Art.text(self, G.bold, r.position + Vector2(22, 8 + 31 * k), Data.FLAGS[f[0]][0], int(19 + 6 * k), Color.WHITE)
		Art.text(self, G.font, r.position + Vector2(22, 71 * k - 2 * (1 - k)), Data.FLAGS[f[0]][1], fit(G.font, Data.FLAGS[f[0]][1], 18, w - 44), Color(1, 1, 1, .7))
		Art.text(self, G.bold, Vector2(r.end.x - 84, y + 8 + 32 * k), "%d t" % p, int(19 + 6 * k), Art.AMBER)
		y += h

	for u in ups:
		var p := G.upgrade_price(u)
		var r := Rect2(20, y, w, h - 12)
		btn(r, "", _buy_up.bind(u, p), City.GOLD, 22, G.tokens >= p)
		Art.text(self, G.bold, r.position + Vector2(22, 8 + 31 * k), Data.UPGRADES[u][0], int(19 + 6 * k), Color.WHITE)
		Art.text(self, G.font, r.position + Vector2(22, 71 * k - 2 * (1 - k)), Data.UPGRADES[u][1], 18, Color(1, 1, 1, .7))
		Art.text(self, G.font, Vector2(r.end.x - 210, y + 8 + 30 * k), "%d of %d" % [G.n("up_" + u), Data.UPGRADES[u][4]], 18, Color(1, 1, 1, .6))
		Art.text(self, G.bold, Vector2(r.end.x - 84, y + 8 + 32 * k), "%d t" % p, int(19 + 6 * k), Art.AMBER)
		y += h

func _buy_up(id: String, p: int) -> void:
	if G.tokens < p:
		return
	G.tokens -= p
	G.upgrade(id)
	Snd.play("quest", -4)
	G.save_game()

func _buy_flag(id: String, p: int) -> void:
	if G.tokens >= p:
		G.tokens -= p
		G.main.dlg._cmd("gear", ["gear", id], "")

func _buy(id: String, p: int) -> void:
	if G.tokens >= p:
		G.tokens -= p
		G.add_item(id)
		Snd.play("coin", -3)

## Where the train goes: the line on the map, and a button for every station.
func _train(v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, v), Color(.008, .014, .022, .97))
	var w := v.x - 40
	Art.text(self, G.disp, Vector2(v.x / 2, top() + 56), "THE LOOP", 42, City.CYAN, 1)
	var h := w * CityMap.ALL.size.y / CityMap.ALL.size.x
	var foot := v.y - bot() - 80
	var rowh := minf(76, (foot - top() - 90 - h) / 7)
	var y := foot - 8 - rowh * 7
	var at := Vector2(20, top() + 78 + maxf(0, (y - top() - 88 - h) / 2))
	var tf := CityMap.draw(self, at, w)
	draw_rect(Rect2(at, Vector2(w, h)), Color(City.CYAN, .4), false, 1.5)
	var want := {}
	for id in Cases.followed():
		for e in Cases.points(id):
			var o: Dictionary = e if e.m == "city" else Content.by_id.get("to_" + Content.chain(e.m)[0], {})
			if o.is_empty() or not o.p is Vector2:
				continue
			var q: Vector2 = tf * o.p
			var c := Art.AMBER if id == "main" else City.CYAN
			draw_circle(q, 6, c)
			draw_arc(q, 11 + 3 * sin(t * 4), 0, TAU, 24, c, 2.5, true)
			want[City.sector(o.p)] = c
	btn(Rect2(20, foot, w, 68), "Stay", out.bind(""), Color("90a0b8"), 24)
	var i := 0
	for s in ["1", "2", "3", "4", "7", "8", "9"]:
		var d: Array = City.info(s)
		var here: bool = s == data.here
		var r := Rect2(20, y + i * rowh, w, rowh - 7)
		btn(r, "", out.bind(s), d[2], 24, not here)
		_stop(Vector2(r.position.x + 38, r.get_center().y), s, here)
		Art.text(self, G.bold, Vector2(r.position.x + 74, r.get_center().y + 8), d[0] + ("  (here)" if here else ""), 24, Color(1, 1, 1, .5 if here else 1))
		var note := "Lv %d-%d" % [d[3], d[4]]
		Art.text(self, G.bold, Vector2(r.end.x - 112, r.get_center().y + 7), note, 20, CityMap.level_tint(d[3], d[4], G.party.trace.lv))
		if want.has(s):
			Art.text(self, G.bold, Vector2(r.end.x - 196, r.get_center().y + 7), "CASE", 18, want[s])
		var q: Vector2 = tf * City.stop(s)
		if not here:
			hit(Rect2(q - Vector2(28, 28), Vector2(56, 56)), out.bind(s))
		_stop(q, s, here)
		i += 1

## A numbered stop, the same on the map and on its button.
func _stop(p: Vector2, s: String, here: bool) -> void:
	draw_circle(p, 16, Color(.02, .05, .07))
	draw_circle(p, 14, Color.WHITE if here else City.info(s)[2])
	Art.text(self, G.bold, p + Vector2(0, 7), s, 20, Color(.02, .05, .08), 1)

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

## What the person outside sees: [line, how long it stays]. Lines that begin with "$ " are typed.
const LOG_START := [
	["", 1.0], ["[pager]  Sun 03:00:00  prod-03  cutover NOT finished", 2.2], ["[pager]  acknowledged by: sam (on call, week 2)", 1.8], ["", .6],
	["$ ssh prod-03", .8], ["Last login: never", 1.4], ["$ uptime", .7], [" 03:02:11 up 2204 days, load average: 41.06", 1.8]]
const LOG_KIND := {
	"print": [
		["$ tail -f /var/log/migration.log", 1.0], ["ASSERT, flat 3C", .5], ["CACHE MISS, 12 Hash Street", .5], ["STALE, 14 Pipe Lane", .4], ["SOCK", .3], ["SOCK (the other one)", 1.2],
		["RIVET. LATHE. HOOK 41 to 70.", 1.0], ["TODO, FIXME, no fixed address", 1.0], ["SQUEEGEE", 1.6], ["$ # what IS this", 1.4], ["$ wc -l /var/log/migration.log", .8], ["406407 and counting", 2.0],
		["$ # it's reading out everybody's names", 2.4], ["$ df -h /mnt/new_disk", .8], ["100% used, 0 available", 1.8], ["$ resize-disk --bigger /mnt/new_disk", 1.0], ["This will cost more. Continue? [y/N]", 2.4], ["$ y", 1.6]],
	"volatile": [
		["$ grep -r optimized /var/log", 1.0], ["city.h: #define everybody volatile", 2.6], ["$ # who marks a whole CITY volatile", 1.6], ["$ git blame city.h", .9], ["trace   02:59  \"nobody gets assumed\"", 2.8],
		["$ time ls", .8], ["real  0m4.0s   (was 0m0.4s)", 2.0], ["$ # ten times slower", 1.4], ["$ # nothing missing though", 1.6], ["$ sha256sum -c manifest.txt | grep -v OK", 1.0], ["$", 1.8], ["$ # ok. slow is fine", 2.0]],
	"together": [
		["$ cat /mnt/new_disk/README", 1.0], ["shared the libraries.", .8], ["folded the coats.", .8], ["asked everybody first.", 1.2], ["it fits. ten in ten.", 1.4], ["   -O3, with help", 2.4],
		["$ # the OPTIMIZER left a note?", 2.0], ["$ df -h /mnt/new_disk", .8], ["100% used, 0 available, 0 missing", 2.4], ["$ # that's not possible", 1.6], ["$ sha256sum -c manifest.txt | grep -v OK", 1.0], ["$", 2.0]],
}
const LOG_END := [
	["$ ls /home", .8], ["cron  ines  pam  sudo", 1.4], ["$ cat /home/ines/draft.txt", 1.0], ["To whoever has my job after me.", 1.4], ["The blue one looks after itself,", 1.0], ["but it likes to be asked.", 2.8],
	["$ ps aux | grep trace", .9], ["ines   4071  trace   up 2204 days", 1.8], ["ines   4072  temp    up 9 days", 2.4], ["$ # there's two of them now", 2.4], ["$ mail ines@home", 1.0], ["Subject: still running", 1.6], ["He's fine. He's got a friend.", 2.8],
	["$ write trace", .9], ["how are you?", 3.0], ["", 1.0], ["\"It's raining in Userland,\" it said.", 1.8], ["\"Come and see.\"", 3.4]]

func play_terminal(kind: String) -> void:
	open("term")
	term = []
	for l in LOG_START + LOG_KIND.get(kind, LOG_KIND.print) + LOG_END:
		var s: String = l[0]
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
		var c := Color("ff7080") if s.contains("NOT") or s.contains("FAILED") else (Color("9fd8ff") if s.begins_with("\"") else Color("a8f0c0"))
		Art.text(self, G.font, Vector2(24, y), s + ("_" if last and fmod(t, 1) < .5 else ""), 18, c)
		y += 38
