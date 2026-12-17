extends Node
## v0.19.1 screenshots: the deep levels, their puzzles and bosses.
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

func calm() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		(e as Actor).ai_enabled = false

func cam(face: float) -> void:
	var r: CameraRig = main.rig
	w.player.face_yaw = face
	w.player.rotation.y = face
	r.yaw = face + PI
	r.want_yaw = face + PI
	r._manual_turn_t = 3.0

func at(iid: String, cx: float, cz: float, face: float) -> void:
	var lm: Landmarks = w.landmarks
	lm.enter(iid, false)
	await secs(0.8)
	w.teleport_party(lm.cell_pos(iid, cx - 0.5, cz - 0.5) + Vector3.UP * 0.2)
	cam(face)
	await secs(2.5)
	calm()

func run(m, args: Dictionary) -> void:
	main = m
	dir = str(args.get("shotdir", "/tmp/shots_v24"))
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
	Game.time_of_day = 15.0
	w.time_frozen = true
	w.god_mode = true
	main.ctrl.enabled = false
	var lm: Landmarks = w.landmarks
	# 1: the catacombs' east crypt hall and its three levers
	await at("catacombs", 14.5, 6.0, PI)
	await shot("01_catacombs_lever_hall")
	# 2: the Deep Ossuary, all four braziers lit, the sealed door open
	await at("ossuary", 0.5, 7.0, 0.0)
	for b in get_tree().get_nodes_in_group("braziers"):
		if lm.built["ossuary"].is_ancestor_of(b):
			b.interact(w.player)
	await secs(2.0)
	await shot("02_ossuary_braziers")
	# 3: the Ossuary King in the Vault of the Ninth
	await at("bone_vault", 0.5, 15.0, 0.0)
	for e in get_tree().get_nodes_in_group("enemies"):
		if (e as Actor).enemy_type == "ossuary_king":
			(e as Actor).ai_enabled = true
	await secs(2.0)
	calm()
	await shot("03_ossuary_king")
	# 4: the keep's new barracks hall
	await at("keep", 8.0, 6.0, -PI * 0.5)
	await shot("04_keep_barracks")
	# 5: the Glowing Deep's carved stones
	await at("deep_cave", -10.0, 8.0, -PI * 0.5)
	await shot("05_glowing_deep_stones")
	get_tree().quit()
