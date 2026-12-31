extends "res://tests/players.gd"
## For every start save: which people, things, doors, enemies and pieces are there at that point of the story.
##   godot --headless --path . res://tests/playtest/where.tscn -- OUT.json       (batch.py plans visits with it)
func _ready() -> void:
	set_process(false)
	G.testing = true
	Content.read()
	Puzzle.read()
	var out := {"ents": {}, "saves": {}, "blocks": Content.blocks.keys(), "answers": {}, "minigames": Puzzle.all.keys(), "rooms": Content.rooms.keys() + ["city"], "foes": Data.FOES.keys(), "encs": Data.ENC.keys(), "attacks": [], "phases": [],
		"flags": Data.FLAGS.keys(), "items": Data.ITEMS.keys(), "shops": Data.SHOPS.keys(), "friends": Battle.FRIENDS.keys(), "steps": Content.steps.map(func(s): return s.id), "cases": Content.case_ids, "tabs": CaseFile.TABS.map(func(x): return x[0])}
	for n in Data.FOES:
		for x in Data.FOES[n].atk: out.attacks.append(n + ": " + str(x[0]))
		for k in Data.FOES[n].ph.size(): out.phases.append("%s %d" % [n, k + 1])
	for l in Content.blocks: _answers(Content.tree(l), l, out.answers)
	for e in Data.entities(): out.ents[e.id] = {"t": e.t, "m": e.m, "s": e.s, "enc": e.get("enc", ""), "to": e.get("to", ""), "hidden": e.get("hidden", false), "mute": e.get("mute", false), "p": [e.p.x, e.p.y] if e.p is Vector2 else [], "c": e.c, "sec": ""}
	var dir := "res://tests/playtest/saves/"
	for f in DirAccess.get_files_at(dir):
		if f.begins_with("h_") or not f.ends_with(".json"): continue
		G.reset()
		DirAccess.copy_absolute(ProjectSettings.globalize_path(dir + f), ProjectSettings.globalize_path(G.SAVE))
		if not G.load_game(): continue
		var here := []
		for e in Data.entities():
			if G.cond(e.c) and (e.m == "city" or _open_to(e.m)): here.append(e.id)
		out.saves[f] = here
	var o := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	o.store_string(JSON.stringify(out))
	o.close()
	print("%d things, %d saves, %d blocks, %d answers" % [out.ents.size(), out.saves.size(), out.blocks.size(), out.answers.size()])
	get_tree().quit()

func _answers(b: Array, label: String, out: Dictionary) -> void:
	for x in b:
		match x[0]:
			"if":
				for arm in x[1]: _answers(arm[1], label, out)
			"ask":
				for a in x[2]:
					out[x[1] + " > " + a[0]] = label
					_answers(a[3], label, out)
			"clue":
				for a in x[2]: _answers(a[3], label, out)
