extends Node
# Nobody gets stuck on the Kernel's island: early, late and after the crossing you can come and go, an arrow shows the
# boat, and the tower only opens for the last chapter. xvfb-run godot --path . res://tests/ferry.tscn -- [OUT]
var M
var bad := 0
var out := ""

func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("BAD ", what)

func talk(id: String, answer: String) -> void:
	var e = M.world.find(id)
	check(e != null and e.visible, "%s is there" % id)
	if e == null or not e.visible:
		return
	M.world.interact(e)
	var k := 0
	while k < 1500 and (k < 5 or M.dlg.active or M.moving or M.world.busy):
		k += 1
		if M.dlg.active and M.dlg.mode == "pick":
			for i in M.dlg.choices.size():
				if M.dlg.choices[i][0].contains(answer):
					M.dlg.pick(i)
					break
		elif M.dlg.active:
			M.dlg.shown = 9999
			M.dlg.line_t = 1
			M.dlg.tap_empty(Vector2.ZERO)
		await get_tree().process_frame
	check(k < 1500, "%s comes to an end" % id)

func isle() -> bool:
	return City.on_isle(M.world.player.position)

func snap(n: String) -> void:
	if out != "":
		for i in 40: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, n])

func _ready() -> void:
	G.testing = true
	Content.read()
	if OS.get_cmdline_user_args().size():
		out = OS.get_cmdline_user_args()[0]
	for at in ["cron", "crossing", "rings"]:
		G.reset()
		G.step = Content.index_of(at)
		G.flags = {"alley_clear": true, "seen_body": true}
		if at == "rings": G.flags["crossed"] = true
		# a save that was made on the island
		G.map = "city"
		G.pos = Vector2(8200, 7350)
		M = load("res://main.tscn").instantiate()
		add_child(M)
		M.screens.visible = false
		M.begin(true)
		for i in 60: await get_tree().process_frame
		var late: bool = at == "rings"
		check(isle(), "a save on the island starts there")
		check(late or M.world.goal("main")[1] == "boat to THE DOCKS", "the arrow points to the boat")
		await snap(at + "_isle")
		await talk("islequay" if late else "isleboat", "Back")
		check(not isle() and M.world.walkable(M.world.player.position), "the boat goes back, %s" % at)
		await snap(at + "_docks")
		if at == "crossing":
			await talk("cityboat", "x")
			check(not isle(), "no ferry on the last night")
			await talk("quay", "Take")
		else:
			await talk("quay2" if late else "cityboat", "Take")
		check(isle() and M.world.walkable(M.world.player.position), "the boat goes over, %s" % at)
		var door = M.world.find("to_ring3")
		check(door != null and door.visible, "the tower has a door")
		if at == "cron":
			M.world.player.position = door.position + Vector2(-40, 90)
			await snap("door")
			await talk("ringguard", "Good")
		await talk("to_ring3", "")
		check((M.world.id == "ring3") == (at != "cron"), "the door is %s" % ("shut" if at == "cron" else "open"))
		if at == "crossing": check(G.flags.has("crossed"), "crossed")
		M.queue_free()
		await get_tree().process_frame
	print("FERRY TEST ", "ok" if bad == 0 else "%d problems" % bad)
	get_tree().quit(bad)
