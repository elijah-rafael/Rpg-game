extends Node
# Saves and settings with every part missing or broken, one after the other, and touches the phone takes away.
# Overwrites user://save.json, so only run it on a test machine.
# godot --headless --fixed-fps 60 --path . res://tests/damaged.tscn

var bad := 0

func ok(what: String, yes: bool) -> void:
	if not yes:
		bad += 1
		print("FAIL ", what)

func put(f: String, s: String) -> void:
	var h := FileAccess.open(f, FileAccess.WRITE)
	h.store_string(s)
	h.close()

func _ready() -> void:
	G.testing = true
	G.reset()
	G.stage = 9
	G.has_temp = true
	G.map = "office"
	G.pos = Maps.marker("office", "@")
	G.tokens = 55
	G.save_game()
	var good: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(G.SAVE))
	var n := 0
	for k in good:
		for v in [null, "what", -3, [], {}, "missing"]:
			var d := good.duplicate(true)
			d[k] = v
			if v is String and v == "missing": d.erase(k)
			put(G.SAVE, JSON.stringify(d))
			n += 1
			G.saved_partner()
			var r = G.load_game()
			ok("%s = %s: %s" % [k, v, r], r is bool and (r or k in ["party", "stage"]))
			if r: ok("%s = %s: nobody without health, a real place" % [k, v], G.party.trace.hp > 0 and G.party.temp.hp > 0 and (G.map == "city" or Maps.ALL.has(G.map)) and (k == "tokens" or G.tokens == 55))
	for s in ["", "{", "[]", "{\"music\": null, \"offset\": \"x\", \"cues\": 7}", "{\"music\": 99, \"offset\": 50}"]:
		put(G.CONF, s)
		G.settings = {"music": 0.8, "sfx": 0.8, "cues": true, "offset": 0.03, "shake": true, "assist": false}
		G._ready()
		ok("settings " + s, G.settings.music is float and G.settings.music <= 1 and G.settings.offset is float and G.settings.offset <= .2 and G.settings.cues is bool)
	DirAccess.remove_absolute(G.CONF)
	# touches
	var u := Ui.new()
	add_child(u)
	var got := [0]
	u.hit(Rect2(0, 0, 200, 200), func(): got[0] += 1)
	touch(u, true, 0)
	touch(u, false, 0, true)
	ok("a touch the phone takes away presses nothing", got[0] == 0)
	touch(u, true, 1)
	u.visible = false
	for i in 3: await get_tree().process_frame
	u.visible = true
	touch(u, true, 0)
	touch(u, false, 0)
	ok("a screen closed under a finger can be used again", got[0] == 1)
	print("DAMAGED TEST %s, %d saves" % ["ok" if bad == 0 else "%d problems" % bad, n])
	get_tree().quit(1 if bad else 0)

func touch(u: Ui, on: bool, i: int, gone := false) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.pressed = on
	e.canceled = gone
	e.position = Vector2(100, 100)
	u._input(e)
