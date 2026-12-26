extends Node
# Pictures of the title screen: tests/title.tscn -- OUT 0.1,1.2,4
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var main = load("res://main.tscn").instantiate()
	add_child(main)
	var t := 0.0
	for s in a[1].split(","):
		while main.screens.art.t < float(s):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [a[0], s])
	get_tree().quit()
