extends RefCounted
## Bugs on purpose, to see whether the testers notice. Only ever loaded by play.gd with "plant:NAME".
##   wall     the hero walks through walls          pay   a won fight pays one token too few
##   freeze   talks never end after the third line  save  the last item is forgotten when saving
##   crash    using the bag reads something that is not there

static func put(what: String) -> void:
	var file: String = {"wall": "world", "pay": "battle", "freeze": "dlg", "save": "g", "crash": "menu"}[what]
	var s: GDScript = load("res://src/%s.gd" % file)
	var was := s.source_code if s.source_code != "" else FileAccess.get_file_as_string("res://src/%s.gd" % file)
	var now := was
	match what:
		"wall": now = was.replace("var p := push_out(was + step)", "var p := was + step").replace("if not walkable(p, 12):", "if false:")
		"pay": now = was.replace("G.tokens += tok\n", "G.tokens += tok - 1\n")
		"freeze": now = was.replace("elif line_t > .12:", "elif line_t > .12 and randf() < 0.0:")
		"save": now = was.replace("\"tokens\": tokens, \"party\"", "\"tokens\": tokens - 7, \"party\"")
		"crash": now = was.replace("var h := G.heals(id)", "var h := G.heals(id + \"x\")")
	assert(now != was)
	s.source_code = now
	var e := s.reload(true)
	print("PLANTED %s: %s" % [what, error_string(e)])
