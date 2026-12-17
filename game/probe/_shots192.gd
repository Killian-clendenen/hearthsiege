extends Node
var main
func secs(t: float) -> void:
	await get_tree().create_timer(t).timeout
func shot(n: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/s192_%s.png" % n)
	print("SHOT ", n)
func tp(w, at: Vector3) -> void:
	w.player.stop()
	w.teleport_party(w.ground_point(at) + Vector3.UP * 0.1)
	await secs(4.0)
func run(m, args: Dictionary) -> void:
	main = m
	Game.graphics = 1
	Game.hints_enabled = false
	Game.save_path = "user://shot_save.json"
	main.args["seed"] = "424242"
	await main.show_title()
	await main.start_new(Game.world_seed)
	var w = main.world
	w.apply_graphics()
	Game.time_of_day = 12.0
	w.time_frozen = true
	w.god_mode = true
	main.ctrl.enabled = false
	for c in w.companions:
		c.visible = false
		c.ai_enabled = false
	var r: CameraRig = main.rig
	var p: Vector3 = w.player.global_position
	var a: Actor = w.make_enemy("green_slime", w.ground_point(p + Vector3(-1.6, 0, -3.5)), "ln")
	var b: Actor = w.make_enemy("giant_snake", w.ground_point(p + Vector3(1.6, 0, -3.5)), "ln")
	a.ai_enabled = false
	b.ai_enabled = false
	r.distance = 7.5
	await secs(2.0)
	await shot("01_slime_and_viper")
	a.queue_free()
	b.queue_free()
	var B: Act2b = w.act2b
	Game.flags["act1_done"] = true
	Game.flags["act2a_done"] = true
	Game.quests["act2"]["state"] = "done"
	await secs(1.5)
	r.distance = 13.0
	await tp(w, B.waystation + Vector3(0, 0, 9))
	await shot("02_waystation")
	B.on_waystation()
	w.ui.close_lore()
	await secs(0.5)
	B.boss.ai_enabled = false
	r.distance = 16.0
	await tp(w, B.hpass + (B.hpass - B.gate).normalized() * 7.0)
	B.boss.global_position = w.ground_point(B.hpass)
	B.boss.ai_enabled = false
	for bt in B.bats:
		if is_instance_valid(bt):
			bt.queue_free()
	await secs(1.5)
	await shot("03_stonemaw")
	B.boss.take_damage(999999.0, w.player, "fire")
	for bt in B.bats:
		if is_instance_valid(bt):
			bt.queue_free()
	await secs(1.0)
	for l in get_tree().get_nodes_in_group("loot"):
		l.queue_free()
	Game.add_item(Game.make_item("warden_seal", 0))
	B.on_stone()
	w.ui.close_lore()
	r.distance = 16.0
	await tp(w, B.gate - (B.gate - B.hpass).normalized() * 8.0)
	await secs(2.0)
	await shot("04_greyhaven_gate")
	await tp(w, p)
	w.open_quest_board()
	await secs(1.0)
	await shot("05_radiant_board")
	get_tree().quit()
