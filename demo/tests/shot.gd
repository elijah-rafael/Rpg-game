extends Node
# Screenshots: godot --path . res://tests/shot.tscn -- OUT_DIR SPEC...
# SPEC: title | map:x,y[:stage] | room:id[:stage] | battle:enc | menu:tab[:clues[:how far down, 0-1[:case, open or closed]]] | dlg:label
var M
var out := ""

func snap(n: String) -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n.replace(":", "_").replace(",", "_").replace("/", "_")])

func setup(st: int) -> void:
	G.stage = st
	G.has_temp = st >= 5
	for p in G.party:
		M.level_to(p, 1 + int(st * .7))
	G.heal_all()

func _ready() -> void:
	G.testing = true
	M = load("res://main.tscn").instantiate()
	add_child(M)
	var args := OS.get_cmdline_user_args()
	out = args[0]
	for a in args.slice(1):
		var k := a.split(":")
		match k[0]:
			"dots":
				# BREAK, with the enemy talking and with its name up
				M.weather.visible = false
				M.hud.visible = false
				for say in 3:
					G.reset()
					setup(4)
					for f in Battle.STATES:
						G.flags["st_" + f] = true
					var b := Battle.new()
					M._layer(7).add_child(b)
					b.start(k[1], "")
					M.fader.color.a = 0
					while b.menu != "cmd":
						await get_tree().process_frame
					b.choose("BREAK")
					await get_tree().create_timer(.3).timeout
					if b.menu == "target":
						b.choose(b.alive_foes()[0])
					while b.act.get("ticks", 0) < 1:
						await get_tree().process_frame
					if say == 1:
						b.say(b.act.f, "Great question! Let me tidy that up.")
					elif say == 2:
						b.pop(b.at(b.act.f) + Vector2(0, -b.act.f.r - 14), "GROWING", Color("b8a0ff"), 22, "BREAK frees it")
					while b.act.get("ticks", 0) < 2:
						await get_tree().process_frame
					await snap("dots_%s_%d" % [k[1], say])
					b.queue_free()
			"intro":
				G.reset()
				M.begin(false)
				await get_tree().create_timer(2.6).timeout
				await snap("intro1")
				while M.dlg.active and M.world.veil:
					M.dlg.tap_empty(Vector2.ZERO)
					await get_tree().create_timer(.3).timeout
					if M.dlg.mode == "" and M.world.veil:
						await get_tree().create_timer(1.1).timeout
						await snap("intro2")
						await get_tree().create_timer(2.5).timeout
				await snap("intro3")
			"title2":
				G.reset()
				G.has_temp = true
				G.save_game()
				M.fader.color.a = 0
				M.screens.open("title")
				await get_tree().create_timer(.6).timeout
				await snap(a)
				M.screens.visible = false
			"title":
				M.fader.color.a = 0
				M.screens.open("title")
				await get_tree().create_timer(.6).timeout
				await snap(a)
				M.screens.visible = false
			"map", "room":
				G.reset()
				setup(int(k[2]) if k.size() > 2 else 1)
				M.weather.visible = true
				M.hud.visible = true
				if k[0] == "map":
					var c := k[1].split(",")
					M._swap("city", Vector2(float(c[0]), float(c[1])))
				else:
					M._swap(k[1], "@")
				M.fader.color.a = 0
				M.world.busy = false
				M.world.safe_t = 99
				M.world.district_name = City.district(M.world.player.position)[0]
				if k.size() > 3:
					M.world.ping()
				await get_tree().create_timer(.5).timeout
				await snap(a)
			"battle":
				M.weather.visible = false
				M.hud.visible = false
				if M.world: M.world.visible = false
				var b := Battle.new()
				b.tint = City.CYAN
				M._layer(7).add_child(b)
				if k.size() > 2: setup(int(k[2]))
				if k.size() > 3 and k[3] != "coach":
					for f in Battle.STATES:
						G.flags["st_" + f] = true
				b.start(k[1], "")
				M.fader.color.a = 0
				if k.size() > 3:
					# hold on one menu instead of playing on
					await get_tree().create_timer(4.0).timeout
					b.choose(k[3])
					await get_tree().create_timer(.4).timeout
					await snap(a)
					b.queue_free()
					continue
				await get_tree().create_timer(2.0).timeout
				await snap(a)
				if b.menu == "cmd":
					b.choose("PING")
					for i in 3:
						await get_tree().create_timer(.3).timeout
						if b.menu == "target": b.choose(b.alive_foes()[0])
						await snap(a + "_p%d" % i)
				for i in 200:
					await get_tree().process_frame
					if not b.atk.is_empty():
						break
				await get_tree().create_timer(.7).timeout
				await snap(a + "_atk")
				b.queue_free()
				M.world.visible = true
				M.hud.visible = true
			"screen":
				M.fader.color.a = 0
				M.screens.open(k[1], {"id": "apt", "here": "/tmp", "story": false, "text": "Start a new case?", "sub": "This replaces your saved one.", "yes": "Start over", "no": "Keep it"})
				if k[1] == "term":
					M.screens.play_terminal("Everything is not fine. Please wake up.")
					await get_tree().create_timer(22).timeout
				await get_tree().create_timer(.4).timeout
				await snap(a)
				M.screens.visible = false
			"result":
				M.fader.color.a = 0
				for mode in ["result", "levelup", "spin"]:
					var b := Battle.new()
					M._layer(7).add_child(b)
					b.start("tmp1", "")
					b.over = true
					b.result = {"xp": 24, "tok": 11, "drop": "java", "ups": []}
					b.stats = {"perfect": 6, "good": 2, "miss": 0}
					b.roul = {"p": "trace", "stat": "pow", "n": 2, "stop": false}
					b.menu = mode
					await get_tree().create_timer(.9).timeout
					await snap("result_" + mode)
					b.queue_free()
			"pick":
				M.dlg.run(k[1])
				for i in 60:
					await get_tree().process_frame
					if M.dlg.mode == "say":
						M.dlg.shown = 999
						M.dlg.line_t = 1
						M.dlg.tap_empty(Vector2.ZERO)
				await get_tree().create_timer(.4).timeout
				await snap(a)
				M.dlg.active = false
				M.dlg.visible = false
			"skyway":
				# a tram crossing overhead: near the hero, then further off
				for y in [2640, 2420]:
					G.reset()
					setup(3)
					M._swap("city", Vector2(2800, y))
					M.hud.visible = true
					M.weather.visible = true
					M.fader.color.a = 0
					var tr = M.world.get_children().filter(func(n): return n is Traffic)[0]
					for c in tr.trams.slice(0, 4):
						c.s = 3000.0
					for i in 2:
						await get_tree().create_timer(.6).timeout
						await snap("sky%d_%d" % [y, i])
			"menu":
				if M.world:
					M.world.busy = false
				M.open_menu()
				G.clues = Data.CLUES.keys().slice(0, int(k[2]) if k.size() > 2 else 7)
				G.flag_gear = Data.FLAGS.keys()
				G.equipped = ["polite", "watch"]
				M.menu.tab = k[1]
				await get_tree().create_timer(.4).timeout
				if k.size() > 4:
					# a story in full swing: every side case at a different point
					G.stage = 10
					for f in ["ally_init", "orphan_with", "phil_known", "duck_known", "tcp_job", "letter_ok", "lp_done", "phished", "par_known", "par1"]:
						G.flags[f] = true
					G.bits = 7
					Cases.check(true)
					G.case_seen = {"phil": Cases.mark("phil"), "main": Cases.mark("main")}
					M.menu._shelve("closed" if k[4] == "closed" else "open")
					M.menu._read("" if k[4] in ["open", "closed"] else k[4])
					await get_tree().create_timer(.3).timeout
				if k.size() > 3:
					M.menu.scroll = M.menu.scroll_max * float(k[3])
				await snap(a)
				M.menu.close()
				await get_tree().create_timer(.1).timeout
			"dlg":
				M.dlg.run(k[1])
				await get_tree().create_timer(1.4).timeout
				await snap(a)
				M.dlg.active = false
				M.dlg.visible = false
	get_tree().quit()
