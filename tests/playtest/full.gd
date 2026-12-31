extends Node
## A phone without any room left: what was saved before must still be there. full.sh makes a tiny disk for it.
##   godot --headless --path . res://tests/playtest/full.tscn -- fill|after

func _ready() -> void:
	G.testing = true
	Content.read()
	if "after" in OS.get_cmdline_user_args():
		var good: bool = is_equal_approx(G.settings.get("music", -1.0), .3) and G.load_game() and G.tokens == 777
		print("%s after a restart the old settings and the old save are there (music %s, tokens %d)" % ["ok  " if good else "FAIL", G.settings.get("music"), G.tokens])
		get_tree().quit(0 if good else 1)
		return
	G.reset()
	G.settings.music = .3
	G.save_settings()
	G.tokens = 777
	G.save_game()
	# fill the disk to the last byte
	var f := FileAccess.open("user://junk", FileAccess.WRITE)
	var kb := PackedByteArray()
	kb.resize(1024)
	kb.fill(65)
	for i in 1 << 20:
		if not f.store_buffer(kb): break
		f.flush()
		if f.get_error() != OK: break
	f.close()
	for i in 5:
		G.settings.music = .9
		G.save_settings()
		G.tokens = 5
		G.save_game()
	print("disk filled, saved again")
	get_tree().quit()
