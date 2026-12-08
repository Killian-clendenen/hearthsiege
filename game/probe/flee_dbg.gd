extends Node
func run(main, _args) -> void:
	Game.reset_run()
	Game.world_seed = 777
	await main.build_world({}, true)
	var w: World = main.world
	w.time_frozen = true
	Engine.time_scale = 2.0
	var p := w.player
	for c in w.companions:
		c.ai_enabled = false
	var spot := Layout.VILLAGE + Vector3(Layout.SAFE_R + 60.0, 0, 0)
	w.teleport_party(w.ground_point(spot) + Vector3.UP * 0.1)
	var t := 0.0
	while t < 20.0 and not w.navs.is_ready_at(p.global_position):
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	var an := w.make_enemy("deer", p.global_position + Vector3(0, 0, -11), "audit", false)
	await get_tree().create_timer(0.3).timeout
	p.order_move(an.global_position)
	for k in 10:
		await get_tree().create_timer(0.4).timeout
		print("FLEE t=%d d=%.1f flee_t=%.1f has_move=%s vel=%.1f mt=%s pos=%s anim=%s ai=%s pm=%d" % [k, an.dist_to(p), an.flee_t, an.has_move, Vector2(an.velocity.x, an.velocity.z).length(), an.move_target, an.global_position, an.cur_anim, an.ai_enabled, an.process_mode])
	main.safe_quit(0)
