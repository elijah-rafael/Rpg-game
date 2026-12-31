extends Node
## Updating from an older version: a save made by the old code itself must come through whole.
##   make OUT     run inside a copy of the old version (copy this file and update.tscn into its tests/playtest): saves at ten points
##   check DIR    run in the new version: DIR/*.json next to DIR/*.want (what the old version held in its hands)
##   godot --headless --path . res://tests/playtest/update.tscn -- make|check DIR

func _ready() -> void:
	G.testing = true
	Content.read()
	var a := OS.get_cmdline_user_args()
	if a[0] == "make": _make(a[1])
	else: _check(a[1])

func _hold() -> Dictionary:
	return {"step": Content.steps[G.step].id if G.step < Content.steps.size() else "end", "tokens": G.tokens, "items": G.items, "clues": G.clues, "flag_gear": G.flag_gear, "equipped": G.equipped, "flags": G.flags, "vars": G.vars,
		"party": G.party, "has_temp": G.has_temp, "map": G.map, "playtime": G.playtime, "beaten": G.beaten}

func _make(out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var n := Content.steps.size()
	# every flag that the scripts of this version can set
	var all := {}
	for f in DirAccess.get_files_at("res://data"):
		if not f.ends_with(".txt"): continue
		for l in FileAccess.get_file_as_string("res://data/" + f).split("\n"):
			var w := l.strip_edges().split(" ", false)
			if w.size() > 1 and w[0] == "!set": all[w[1]] = true
	var keys := all.keys()
	for i in 10:
		seed(i)
		G.reset()
		G.step = 1 + i * (n - 2) / 9
		G.has_temp = i > 1
		G.tokens = 137 * i + 11
		G.flags["walked"] = true
		for k in keys: if randf() < i / 9.0: G.flags[k] = true
		for k in Data.ITEMS: if randf() < .6: G.items[k] = 1 + randi() % 7
		G.clues = Content.clues.keys().slice(0, i * 6)
		for f in Data.FLAGS: if randf() < i / 9.0: G.flag_gear.append(f)
		for u in Data.UPGRADES: if randf() < .5: G.upgrade(u)
		G.equipped = G.flag_gear.slice(0, G.slots())
		for e in Content.ents: if e.get("t") == "foe" and randf() < .4: G.beaten[e.id] = 1
		var lv := 1 + i * 3
		for p in G.party:
			while G.party[p].lv < lv and G.has_method("grow"): G.call("grow", p)
			G.party[p].hp = maxi(1, G.party[p].mhp - 7)
		G.playtime = 1000.0 * i
		G.map = "city" if i % 2 == 0 else "office"
		G.pos = City.stop(City.stops().keys()[i % 7]) if G.map == "city" else Maps.marker("office", "@")
		var want := JSON.stringify(_hold())
		G.save_game()
		DirAccess.copy_absolute(ProjectSettings.globalize_path(G.SAVE), "%s/%02d.json" % [out, i])
		var f := FileAccess.open("%s/%02d.want" % [out, i], FileAccess.WRITE)
		f.store_string(want)
	print("UPDATE made ", out)
	get_tree().quit()

func _check(dir: String) -> void:
	var bad := 0
	var seen := 0
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".want"): continue
		seen += 1
		var w: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/" + f))
		DirAccess.copy_absolute(dir + "/" + f.replace(".want", ".json"), ProjectSettings.globalize_path(G.SAVE))
		G.reset()
		var lost := []
		if not G.load_game(): lost.append("does not load")
		else:
			var h: Dictionary = JSON.parse_string(JSON.stringify(_hold()))
			for k in ["step", "tokens", "has_temp", "map", "playtime"]: if h[k] != w[k]: lost.append("%s %s is now %s" % [k, w[k], h[k]])
			for k in ["items", "vars", "beaten"]:
				for x in w[k]: if h[k].get(x) != w[k][x]: lost.append("%s %s: %s is now %s" % [k, x, w[k][x], h[k].get(x)])
			for k in ["clues", "flag_gear", "equipped"]:
				for x in w[k]: if not x in h[k]: lost.append("%s %s is gone" % [k, x])
			for x in w.flags: if w.flags[x] and not h.flags.get(x, false): lost.append("flag %s" % x)
			for p in w.party: for x in w.party[p]:
				if x in ["lv", "mhp", "mcyc", "pow", "def", "spd"] and h.party[p].get(x, 0) < w.party[p][x]: lost.append("%s %s %s is now %s" % [p, x, w.party[p][x], h.party[p].get(x)])
		if not lost.is_empty():
			bad += 1
			print("LOST ", dir.get_file(), " ", f, " ", lost.size(), ": ", lost.slice(0, 6))
	print("UPDATE %s: %d saves, %d with something lost" % [dir.get_file(), seen, bad])
	get_tree().quit(1 if bad else 0)
