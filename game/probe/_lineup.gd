extends Node
var main
func secs(t: float) -> void:
	await get_tree().create_timer(t).timeout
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
	Game.time_of_day = 13.0
	w.time_frozen = true
	w.god_mode = true
	main.ctrl.enabled = false
	for c in w.companions:
		c.visible = false
		c.ai_enabled = false
	var p: Vector3 = w.player.global_position
	for t in ["green_slime", "giant_snake"]:
		var e: Actor = w.make_enemy(t, w.ground_point(p + Vector3(0, 0, -3.5)), "ln")
		e.ai_enabled = false
		var r: CameraRig = main.rig
		r.distance = 7.0
		await secs(2.0)
		for i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/ln_%s.png" % t)
		print("LN ", t)
		e.queue_free()
	get_tree().quit()
