extends Node
## Pictures of places:  peek.tscn -- /tmp/out  x,y,zoom  room:bar  map  train  tab:case,col ...
## bare: from here on only the ground, without buildings and people
var out := ""
var left: PackedStringArray = []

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
		elif q.begins_with("hp:"):
			# hp:.4,.2 how much TRACE and TEMP have left, from here on (TEMP comes along if it has a number); no picture
			var n := q.substr(3).split(",")
			left = n
			G.has_temp = n.size() > 1
			G.flags["alley_clear"] = true
			for k in n.size():
				var d: Dictionary = G.party[["trace", "temp"][k]]
				d.hp = maxi(1, int(d.mhp * float(n[k])))
			continue
		elif q == "behind":
			# TEMP a few steps behind
			var w = main.world
			w.trail.clear()
			for k in 60: w.trail.append(w.player.position + Vector2(0, k * 3.2))
			await _wait(4)
		elif q.begins_with("talk:"):
			main.dlg.run(q.substr(5))   # talk:officecouch
			await get_tree().create_timer(1.5).timeout
			await _wait(1)
		elif q.begins_with("cheer:"):
			main.hud.cheer()
			await get_tree().create_timer(float(q.substr(6))).timeout
			await _wait(1)
		elif q == "say":
			# whatever they mutter next
			main.world.ache.wait = .01
			await _wait(24)
		elif q.begins_with("step:"):
			G.step = Content.index_of(q.substr(5))
			continue
		elif q.begins_with("have:"):
			# have:cats=3 before whatever comes next; no picture
			G.vars[q.substr(5).get_slice("=", 0)] = int(q.get_slice("=", 1))
			G.case_order.append(q.substr(5).get_slice("=", 0))
			continue
		elif q.begins_with("tab:"):
			# tab:set  tab:party  tab:case,cats
			if main.board.visible: main.board.close()
			if main.menu == null: main.open_menu()
			main.menu.tab = q.substr(4).get_slice(",", 0)
			main.menu.case = ""
			if q.ends_with(",col") or q.ends_with(",side"):
				main.menu.shelf = q.get_slice(",", 1)
			elif "," in q:
				main.menu.case = q.get_slice(",", 1)
			await _wait(6)
		elif q.begins_with("board"):
			# board  board,assert (the pin that is tapped)  board:.9 (seconds after it opened, with everything new)
			main.set_meta("look", true)
			if main.board.visible: main.board.close()
			main.open_board()
			main.board.read = q.get_slice(",", 1) if "," in q else ""
			await get_tree().create_timer(float(q.get_slice(":", 1)) if ":" in q else 12.0).timeout
			await _wait(2)
		elif q.begins_with("chapter:"):
			main.set_meta("look", true)
			if main.board.visible: main.board.close()
			main.chapter(int(q.substr(8)))
			await get_tree().create_timer(2.0).timeout
			await _wait(2)
			main.card_done = true
		elif q.begins_with("puz:"):
			main.set_meta("look", true)
			var z := Puzzle.new()
			main._layer(9).add_child(z)
			z.start(q.substr(4), [])
			await _wait(4)
			z.name = "shown"
			_later(z)
		elif q.begins_with("fight:"):
			var n := q.substr(6).split(",")
			G.has_temp = n.size() < 3 or n[2] in ["won", "level", "spin", "stopped", "coach", "do", "pipes"]
			for f in ["m_patch", "m_fork", "m_tee", "m_race", "m_watch", "m_reason", "tut_solo", "tut_duo"] + Battle.STATES.keys().map(func(x): return "st_" + x):
				G.flags[f] = true
			main.level_to("trace", int(n[1]) if n.size() > 1 else 10)
			main.level_to("temp", int(n[1]) if n.size() > 1 else 10)
			G.heal_all()
			for k in left.size():
				var d: Dictionary = G.party[["trace", "temp"][k]]
				d.hp = maxi(1, int(d.mhp * float(left[k])))
			var b := Battle.new()
			main._layer(7).add_child(b)
			b.tint = Art.BLUE
			b.start(n[0], "first" if n.size() > 2 else "", 0)
			await get_tree().create_timer(3.0).timeout
			while n.size() > 2 and b.menu != "cmd": await get_tree().process_frame
			if n.size() > 2 and n[2] == "won":
				b.over = true
				G.party.trace.xp = 20
				b._win()
				await get_tree().create_timer(float(n[3])).timeout
			if n.size() > 3 and n[2] in ["level", "spin", "stopped"]:
				# fight:usr1,3,level,1.5  a new level, so many seconds after it went off
				b.over = true
				G.party.trace.xp = G.xp_next(G.party.trace.lv) - 1
				b._win()
				while b.menu != "result": await get_tree().process_frame
				await _wait(3)
				b.choose("ok")
				while b.menu != "levelup": await get_tree().process_frame
				if n[2] != "level":
					b.choose("pow")
					await _wait(3)
					b.menu = "spin"     # the fight that was cut short is still asking for a move
					if n[2] == "stopped": b.choose("ok")
				await get_tree().create_timer(float(n[3])).timeout
				b.menu = "levelup" if n[2] == "level" else "spin"
			if n.size() > 3 and n[2] == "coach":
				# fight:usr1,3,coach,PING  the panel of a lesson
				b._explain(b.LESSONS[n[3]][0], b.LESSONS[n[3]][1], false, n[3])
				await get_tree().create_timer(1.6).timeout
			elif n.size() > 2 and n[2] == "pipes":
				b.menu = "pipes"
			elif n.size() > 4 and n[2] == "do":
				# fight:usr1,3,do,PROMPT,1.8  in the middle of a move
				b.actor = "temp" if n[3] in ["PROMPT", "GUESS"] else "trace"
				b.menu = ""
				if n[3] == "foe": b.foes[0].stun = 0
				if n[3] == "foe": b._foe_turn(b.foes[0])
				elif b.SEQ.has(n[3]): b._do_pipe(b.pipes().filter(func(x): return x[0] == n[3])[0], b.foes[0])
				else: b._do_move(n[3], b.foes[0])
				await get_tree().create_timer(float(n[4])).timeout
			await _wait(2)
			_later(b)
		elif q.begins_with("shop:"):
			G.tokens = 900
			main.screens.open("shop", {"id": q.substr(5)})
			await _wait(4)
		elif q.begins_with("end:"):
			main.screens.play_terminal(q.substr(4))
			await get_tree().create_timer(9.0).timeout
			await _wait(1)
		elif q.begins_with("ride:"):
			# ride:4,8,SECONDS: a picture on the way
			var n := q.substr(5).split(",")
			if main.world == null or not main.world.riding:
				main._swap("city", City.stop(n[0]) + Vector2(0, 80))
				G.flags["alley_clear"] = true
				main.world.ride(n[0], n[1])
			await get_tree().create_timer(float(n[2])).timeout
			await _wait(1)
		elif q.begins_with("meet:"):
			# meet:-1.2  two trains, so many seconds before or after they are level with each other
			G.flags["alley_clear"] = true
			var tr = main.world.traffic if main.world and main.world.id == "city" else null
			if tr == null:
				main._swap("city", City.stop("4"))
				tr = main.world.traffic
			var when: float = .37 * tr.L / tr.BACK / (tr.SPEED * 1.9)
			var spot: Vector2 = tr.at(when * tr.SPEED - 156)[0]
			main.world.player.position = main.world.free_spot(spot + Vector2(330, 0))
			main.world.cam.position = spot
			main.world.bmat.set_shader_parameter("cam", spot)
			main.world.set_process(false)
			main.world.view.update(0, true)
			main.world.clock = when + float(q.substr(5))
			await _wait(3)
		elif q.begins_with("hole:"):
			main._swap("city", City.d.bad[int(q.substr(5))][0] + Vector2(120, 0))
			await _wait(4)
		elif q == "lanes":
			# no light runs past the last kerb
			var out := 0
			var n := 0
			for l in main.world.view.lanes:
				n += 1
				for p in l[0]:
					if not Rect2(165, 165, 16000, 12870).has_point(p): out += 1
			print("LANES %d here, %d points outside the city" % [n, out])
		elif q == "bare":
			bare = true
			continue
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
				if bare:
					# only the ground: every road without the houses beside it
					for m in main.world.view.find_children("*", "", true, false):
						if m is CanvasItem and m.z_index >= 9: m.hide()
					for e in main.world.find_children("*", "Node2D", true, false):
						if e is Ent: e.hide()
			await _wait(8)
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [out, i])
		if _shown:
			_shown.queue_free()
			_shown = null
		if main.world:
			main.world.set_process(true)
		i += 1
	get_tree().quit()

var bare := false
var _shown = null
func _later(n) -> void:
	_shown = n

func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
