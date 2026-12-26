extends Node
# Does anything on the title screen jump? tests/title_loop.tscn -- SECONDS OUT (with a display)
# Steps the picture a thirtieth of a second at a time and looks for a place that changes far more than it did just before
# and just after: that is something that appears or vanishes instead of moving.
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var art := TitleArt.new()
	add_child(art)
	art.set_process(false)
	art.seen = true
	art.start(get_viewport().get_visible_rect().size, false)
	art.t = 4.0
	var last: Image
	var worst := []
	for i in int(float(a[0]) * 30):
		art.t += 1 / 30.0
		art.over.queue_redraw()
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.resize(90, 200, Image.INTERPOLATE_BILINEAR)
		if last:
			var p := im.get_data()
			var q := last.get_data()
			var sum := 0
			for k in p.size():
				sum += absi(p[k] - q[k])
			worst.append([sum, snappedf(art.t, .01)])
		last = im
	var jumps := []
	for i in range(2, worst.size() - 2):
		var near: int = maxi(maxi(worst[i - 2][0], worst[i - 1][0]), maxi(worst[i + 1][0], worst[i + 2][0]))
		jumps.append([snappedf(worst[i][0] / float(near + 1), .01), worst[i][1], worst[i][0]])
	jumps.sort_custom(func(x, y): return x[0] > y[0])
	print("TITLE LOOP biggest jumps [times its neighbours, when, how much]: ", jumps.slice(0, 8))
	get_tree().quit()
