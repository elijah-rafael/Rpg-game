extends Node
# renders the launcher icons: godot --path . res://tests/icon.tscn
func _ready() -> void:
	for spec in [["icon", 512, 1.0, true], ["icon_fg", 432, .56, false], ["icon_bg", 432, 1.0, true]]:
		var n: int = spec[1]
		var sv := SubViewport.new()
		sv.size = Vector2i(n, n)
		sv.transparent_bg = not spec[3]
		sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(sv)
		var d := Node2D.new()
		d.draw.connect(func():
			if spec[3]:
				d.draw_rect(Rect2(0, 0, n, n), Color("0a1020"))
				for i in 9:
					d.draw_line(Vector2(0, i * n / 8.0), Vector2(n, i * n / 8.0), Color(.3, .5, .9, .10), 2)
					d.draw_line(Vector2(i * n / 8.0, 0), Vector2(i * n / 8.0, n), Color(.3, .5, .9, .10), 2)
			if spec[0] != "icon_bg":
				Art.actor(d, Vector2(n, n) / 2, Data.LOOK["TRACE"], n * .36 * spec[2], 5.6, {"shadow": false}))
		sv.add_child(d)
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		sv.get_texture().get_image().save_png("res://assets/%s.png" % spec[0])
	get_tree().quit()
