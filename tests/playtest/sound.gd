extends Node
## The engine can crash in its sound thread when the volume of something that plays is set (godot issue 124217). So the game
## sets it only while a song fades in or out. This sets off as many frames as an hour of music has, as fast as it can.
##   godot --headless --path . res://tests/playtest/sound.tscn

func _ready() -> void:
	G.testing = true
	G.settings.music = .8
	Snd.music("title")
	for i in 90: Snd._process(1.0 / 60)
	var full: float = Snd.mus.volume_db
	var n = Snd.get("set_n")
	for k in 60:
		for i in 3600: Snd._process(0.0)
		await get_tree().process_frame
	var ok: bool = n != null and Snd.set_n == n and Snd.mus.playing and is_equal_approx(Snd.mus.volume_db, full)
	print("ok   the volume stays alone while a song plays" if ok else "FAIL the volume is set again and again while a song plays")
	# and it still follows the slider and the fade
	G.settings.music = .4
	Snd._process(0.0)
	var half: bool = absf(Snd.mus.volume_db - full - linear_to_db(.5)) < .01
	Snd.music("bar")
	Snd._process(.4)
	var fades: bool = Snd.old.playing and Snd.old.volume_db < full and Snd.mus.volume_db < Snd._vol()
	for i in 90: Snd._process(1.0 / 60)
	print("ok   the slider and the fade still work" if half and fades and not Snd.old.playing and absf(Snd.mus.volume_db - Snd._vol()) < .01 else "FAIL the slider or the fade")
	print("SOUND TEST done")
	get_tree().quit(0 if ok and half and fades else 1)
