extends Node
# Finds people whose body cuts a street, an alley or a room in two: godot --headless --path . res://tests/block.tscn
# DOTFILE does it on purpose until you have talked to them. The others stand behind their own counter.
const FINE := ["dotfile", "nat", "grep", "init", "tokenizer"]
var bad := 0
func _ready():
	G.testing = true
	for st in [0, 2, 5, 9, 13]:
		G.stage = st
		for id in ["city"] + Maps.ALL.keys():
			if id != "city" and st != 5: continue
			var w := World.new(); add_child(w); w.build(id)
			var S := 11.0
			var bodies := []
			for e in w.ents:
				if e.body and e.visible and e.d.t != "gate": bodies.append([e.position, e.r * .8])
			for e in w.ents:
				if not (e.body and e.visible) or e.d.t == "gate" or FINE.has(e.d.id): continue
				var n := 12
				var free := {}
				for x in range(-n, n + 1):
					for y in range(-n, n + 1):
						var p: Vector2 = e.position + Vector2(x, y) * S
						if w.walkable(p, 17): free[Vector2i(x, y)] = true
				var cut := {}
				for c in free:
					var p: Vector2 = e.position + Vector2(c) * S
					if not bodies.any(func(b): return b[0].distance_to(p) < b[1] + 17): cut[c] = true
				# pieces of cut that belong to one piece of free
				var a = comps(free); var b = comps(cut)
				var per := {}
				for k in b:
					if b[k].size() < 14: continue
					var root = a_of(a, b[k][0])
					per[root] = per.get(root, 0) + 1
				for r in per:
					if per[r] > 1:
						bad += 1
						print("BLOCK stage ", st, " ", id, " ", e.d.id, " ", e.d.look, " ", e.position, " pieces ", per[r])
			remove_child(w); w.free()
	print("BLOCK TEST ", "ok" if bad == 0 else "FAILED")
	get_tree().quit()
func a_of(a, c):
	for k in a:
		if a[k].has(c): return k
	return -1
func comps(f):
	var seen := {}; var out := {}
	for s in f:
		if seen.has(s): continue
		var q := [s]; seen[s] = true; var l := []
		while not q.is_empty():
			var c = q.pop_back(); l.append(c)
			for d in [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]:
				if f.has(c+d) and not seen.has(c+d): seen[c+d]=true; q.append(c+d)
		out[s] = l
	return out
