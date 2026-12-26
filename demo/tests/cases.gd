extends Node
# Opens and closes every side case by talking to the people the case log points at, with fights won at once:
# godot --headless --path . --fixed-fps 60 res://tests/cases.tscn
var M
var bad := 0

func check(ok: bool, what: String) -> void:
	print("ok   " if ok else "FAIL ", what)
	if not ok:
		bad += 1

## Runs a script to its end, picking answers at random.
func talk(label: String) -> void:
	var over := [false]
	M.dlg.finished.connect(func(): over[0] = true, CONNECT_ONE_SHOT)
	M.dlg.run(label)
	var n := 0
	while not over[0] and n < 20000:
		n += 1
		if M.screens.visible:
			M.screens.out(0)
		elif M.dlg.mode == "say":
			M.dlg.shown = 999
			M.dlg.line_t = 1
			M.dlg.tap_empty(Vector2.ZERO)
		elif M.dlg.mode == "pick":
			M.dlg.pick(randi() % M.dlg.choices.size())
		await get_tree().process_frame
	check(over[0], "'%s' ends" % label) if not over[0] else null

func _ready() -> void:
	G.testing = true
	seed(5)
	var fake := GDScript.new()
	fake.source_code = "extends \"res://src/main.gd\"\nfunc battle(_a: String, _b := \"\", _c := -1, _d := false, _e := \"\") -> String:\n\tawait get_tree().process_frame\n\treturn \"win\"\n"
	fake.reload()
	M = load("res://main.tscn").instantiate()
	M.set_script(fake)
	add_child(M)
	for s in Cases.SIDE:
		G.reset()
		G.stage = 5
		G.has_temp = true
		G.tokens = 100
		var id: String = s[0]
		var ents := Data.entities()
		var giver: Array = ents.filter(func(e): return e.t == "npc" and e.look == s[2] and G.cond(e.c))
		check(not giver.is_empty(), "%s: %s is somewhere" % [id, s[2]])
		if giver.is_empty():
			continue
		M._swap(giver[0].m, giver[0].p if giver[0].p is Vector2 else "@")
		for i in 12:
			if Cases.state(id) == "":
				await talk(giver[0].s)
		check(Cases.state(id) != "", "%s: talking to %s opens it" % [id, s[2]])
		G.bits = 20 if id == "parity" else 0
		for i in 60:
			if Cases.state(id) != "open":
				break
			for p in Cases.points(id):
				for e in Data.entities():
					if typeof(e.p) != typeof(p[1]):
						continue
					var same: bool = e.p == p[1] if e.p is String else (e.p as Vector2).distance_to(p[1]) < 30
					if e.t in ["npc", "obj"] and e.m == p[0] and same and G.cond(e.c) and e.s != "":
						if M.world.id != p[0]:
							M._swap(p[0], G.START if p[0] == "city" else "@")
						await talk(e.s)
		check(Cases.state(id) == "closed", "%s: following the log closes it" % id)
	print("CASES TEST ", "ok" if bad == 0 else "%d FAILED" % bad)
	get_tree().quit(1 if bad else 0)
