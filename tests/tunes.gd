extends Node
## Which song plays where: every room and every sector has one that exists, and none is left over.
func _ready() -> void:
	Content.read()
	var n := {}
	var bad := []
	for id in Content.rooms:
		var s := Tunes.room(id, Content.rooms[id].music)
		n[s] = n.get(s, 0) + 1
	var all := []
	for l in Tunes.STREET.values(): all.append_array(l)
	for s in all: n[s] = n.get(s, 0)
	for s in ["title", "alley", "morning", "battle", "battle_2", "battle_3", "battle_boss", "battle_boss_2", "battle_final"]: n[s] = n.get(s, 0)
	var length := 0.0
	for s in n:
		var st = load("res://assets/audio/%s.ogg" % s) if ResourceLoader.exists("res://assets/audio/%s.ogg" % s) else null
		if st == null: bad.append("no song " + s)
		else:
			length += st.get_length()
			if s.begins_with("battle"):
				var beats: float = st.get_length() * (140.0 if s == "battle_final" else (132.0 if "boss" in s else 124.0)) / 60
				if absf(beats - roundf(beats)) > .02: bad.append("%s does not end on a beat: %.3f" % [s, beats])
	for f in DirAccess.get_files_at("res://assets/audio"):
		if f.ends_with(".ogg") and not f.begins_with("s_") and not n.has(f.get_basename()): bad.append("never played: " + f)
	print("%d songs, %.0f minutes, rooms: %s" % [n.size(), length / 60, n])
	print("TUNES ", "ok" if bad.is_empty() else str(bad))
	get_tree().quit()
