extends Node
## v0.19.0 screenshots: the new monsters, the marsh, Mother Grisel's coven, Act II.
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

func cam(face: float, dist := 0.0) -> void:
	var r: CameraRig = main.rig
	w.player.face_yaw = face
	w.player.rotation.y = face
	r.yaw = face + PI
	r.want_yaw = face + PI
	if dist > 0.0:
		r.distance = dist
	r._manual_turn_t = 3.0

func run(m, args: Dictionary) -> void:
	main = m
	dir = str(args.get("shotdir", "/tmp/shots_v23"))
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
	var spots: Array = Layout.marsh_spots(10, 55.0)
	print("MARSH spots ", spots.size(), " biome counts")
	var at: Vector3 = spots[1] if spots.size() > 1 else Layout.VILLAGE + Vector3(150, 0, 150)
	w.teleport_party(at + Vector3.UP * 0.3)
	await secs(3.0)
	# 1: a line-up of the new creatures
	for c in w.companions:
		(c as Actor).ai_enabled = false
	var types := ["giant_bat", "bog_wasp", "giant_snake", "green_slime", "green_hag"]
	var made: Array = []
	for i in types.size():
		var p: Vector3 = w.player.global_position + Vector3(-6.0 + i * 3.0, 0, -6.0)
		var e := w.make_enemy(types[i], w.ground_point(p), "shots")
		e.ai_enabled = false
		e.rotation.y = 0.0
		made.append(e)
	cam(PI, 0.0)
	main.rig.distance = 10.0
	await secs(2.5)
	calm()
	await shot("01_new_monsters_lineup")
	# 2: a fight in the marsh (slimes regenerate unless burned)
	for c in w.companions:
		(c as Actor).ai_enabled = true
	for e in made:
		(e as Actor).ai_enabled = true
	w.god_mode = true
	await secs(3.0)
	await shot("02_marsh_fight")
	for e in made:
		if is_instance_valid(e):
			(e as Actor).queue_free()
	# 3: Mother Grisel's coven
	Game.flags["act1_done"] = true
	await secs(1.2)
	var a2: Act2 = w.act2
	Game.set_progress("act2", "causeway", 1)
	Game.set_progress("act2", "hags", 3)
	a2._on_step()
	w.teleport_party(a2.coven + Vector3(0, 0.3, 7.0))
	await secs(3.0)
	cam(PI, 0.0)
	main.rig.distance = 13.0
	await secs(2.0)
	calm()
	await shot("03_mother_grisel_coven")
	# 4: bats in the cave (over the shoulder)
	var lm: Landmarks = w.landmarks
	lm.enter("cave", false)
	await secs(1.0)
	w.teleport_party(lm.cell_pos("cave", -4.0, 7.0) + Vector3.UP * 0.2)
	cam(-PI * 0.5)
	await secs(2.5)
	await shot("04_cave_bats")
	lm.leave(false)
	await secs(0.5)
	# 5: the quest journal
	main.ui.open_window("quests")
	await secs(1.0)
	await shot("05_act2_journal")
	get_tree().quit()
