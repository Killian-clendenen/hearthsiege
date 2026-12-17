extends Node
## v0.17.0 screenshots: organic caves, chamfered halls, the over-the-shoulder camera, torch shadows,
## party frames for every follower.
var main
var w: World
var dir := ""

func secs(t: float) -> void:
	await get_tree().create_timer(t).timeout

func shot(name_: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name_ + ".png"))
	print("SHOT ", dir.path_join(name_ + ".png"))

func at(iid: String, cx: float, cz: float, face: float) -> void:
	var lm: Landmarks = w.landmarks
	if lm.inside != iid:
		lm.enter(iid, false)
		await secs(0.8)
	w.teleport_party(lm.cell_pos(iid, cx, cz) + Vector3.UP * 0.2)
	for e in get_tree().get_nodes_in_group("enemies"):
		if (e as Actor).global_position.distance_to(w.player.global_position) < 14.0:
			(e as Actor).ai_enabled = false
	w.player.face_yaw = face
	w.player.rotation.y = face
	var r: CameraRig = main.rig
	r.yaw = face + PI
	r.want_yaw = face + PI
	r._manual_turn_t = 3.0
	await secs(2.5)

func run(m, args: Dictionary) -> void:
	main = m
	dir = str(args.get("shotdir", "/tmp/shots_v21"))
	DirAccess.make_dir_recursive_absolute(dir)
	Engine.max_physics_steps_per_frame = 24
	Game.graphics = 2
	Game.hints_enabled = false
	Game.save_path = "user://shot_save.json"
	main.args["seed"] = "424242"
	await main.show_title()
	await main.start_new(Game.world_seed)
	w = main.world
	w.apply_graphics()
	Game.time_of_day = 16.0
	w.time_frozen = true
	w.god_mode = true
	main.ctrl.enabled = false
	# everyone in the party so the frames fill up
	for n in ["Garran", "Snikket", "Kestra", "Wynn"]:
		if w.recruits.has(n):
			w.recruit(w.recruits[n], true)
	await secs(1.0)
	await at("cave", 0.5, 5.6, PI)          # entering the big cavern
	await shot("01_cave_over_the_shoulder")
	await at("cave", 4.0, 6.5, -PI * 0.5)
	await shot("02_cave_passage_varied_width")
	await at("spider_lair", 0.5, 2.0, PI)
	await shot("03_spider_lair_organic")
	await at("catacombs", 1.0, 6.5, PI)
	await shot("04_catacombs_torch_shadows")
	await at("keep", 1.0, 6.0, PI)
	await shot("05_keep_hall_chamfered")
	# overhead for comparison: the same cave from the old camera
	var r: CameraRig = main.rig
	r.ots_enabled = false
	await at("cave", 0.5, 6.0, PI)
	await secs(1.0)
	await shot("06_cave_overhead_for_comparison")
	r.ots_enabled = true
	get_tree().quit()
