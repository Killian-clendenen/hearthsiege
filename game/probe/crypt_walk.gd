extends Node
func run(main, _args) -> void:
	Game.reset_run()
	Game.world_seed = 777
	await main.build_world({}, true)
	var w: World = main.world
	w.time_frozen = true
	Engine.time_scale = 3.0
	var p := w.player
	p.stop()
	w.teleport_party(w.ground_point(Layout.crypt_outside()) + Vector3.UP * 0.1)
	var t := 0.0
	while t < 30.0 and not w.navs.is_ready_at(p.global_position):
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	print("nav ready ", w.navs.is_ready_at(p.global_position), " after ", t)
	var hall := Layout.cw(0, -40, Layout.crypt_floor)
	w.god_mode = true
	Game.time_of_day = 10.0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.global_position.distance_to(hall) < 40.0:
			e.queue_free()
	await get_tree().create_timer(0.5).timeout
	var path := NavigationServer3D.map_get_path(p.get_world_3d().navigation_map, p.global_position, hall, true)
	print("path pts ", path.size(), " end ", path[path.size() - 1] if path.size() > 0 else Vector3.ZERO, " hall ", hall)
	for c in w.companions:
		c.ai_enabled = true
	p.order_move(hall)
	for k in 24:
		await get_tree().create_timer(0.5).timeout
		print("t", k, " pos ", p.global_position, " vel ", p.velocity)
	main.safe_quit(0)
