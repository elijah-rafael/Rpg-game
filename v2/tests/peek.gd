extends Node
## Pictures of places:  peek.tscn -- /tmp/out  x,y,zoom  room:bar  map  train ...
var out := ""

func _ready() -> void:
	G.testing = true
	var a := OS.get_cmdline_user_args()
	out = a[0]
	var main = load("res://main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	G.reset()
	G.step = 3
	main.weather.visible = true
	main.hud.visible = true
	main.fader.color.a = 0
	var i := 0
	for q in a.slice(1):
		if q.begins_with("room:"):
			main._swap(q.substr(5), "@")
			await _wait(8)
		elif q == "map" or q == "log":
			main.open_menu()
			main.menu.tab = "map" if q == "map" else "case"
			await _wait(4)
		elif q == "train":
			main.screens.open("train", {"here": "4"})
			await _wait(4)
		elif q.begins_with("overview"):
			main._swap("city", Vector2(8000, 9000))
			main.world.zoom = .075
			main.world.cam.zoom = Vector2(.075, .075)
			main.world.cam.position = Vector2(8050, 6600)
			main.world.view.update(0, true)
			main.world.set_process(false)
			main.world.bmat.set_shader_parameter("cam", main.world.cam.position)
			main.world.view.set_process(false)
			await _wait(4)
		else:
			var n: PackedStringArray = q.split(",")
			var p := Vector2(float(n[0]), float(n[1]))
			main.menu = main.menu
			main._swap("city", p)
			if n.size() > 2:
				main.world.set_process(false)
				main.world.zoom = float(n[2])
				main.world.cam.zoom = Vector2(main.world.zoom, main.world.zoom)
				main.world.cam.position = p
				main.world.view.update(0, true)
				main.world.bmat.set_shader_parameter("cam", p)
				main.world.view.follow(p)
			await _wait(8)
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [out, i])
		if main.world:
			main.world.set_process(true)
		i += 1
	get_tree().quit()

func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
