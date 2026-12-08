extends Node
## v0.8.1 screenshots: the Underhalls, the turning stones, the spider lair and both bosses.

var main
var dir := ""

func secs(t: float) -> void:
	await get_tree().create_timer(t).timeout

func shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir.path_join(name_ + ".png"))
	print("SHOT ", dir.path_join(name_ + ".png"))

func look(from_yaw: float, pitch_deg: float, dist: float) -> void:
	var r: CameraRig = main.rig
	r.want_yaw = from_yaw
	r.yaw = from_yaw
	r.pitch = deg_to_rad(pitch_deg)
	r.want_distance = dist
	r.distance = dist
	r.snap()

func run(m, args: Dictionary) -> void:
	main = m
	dir = str(args.get("shotdir", "/tmp/shots_v11"))
	DirAccess.make_dir_recursive_absolute(dir)
	Engine.max_physics_steps_per_frame = 24
	Game.graphics = 2
	Game.hints_enabled = false
	Game.save_path = "user://shot_save.json"
	main.args["seed"] = "424242"
	await main.show_title()
	await main.start_new(Game.world_seed)
	var w: World = main.world
	w.apply_graphics()
	Game.time_of_day = 10.0
	w.time_frozen = true
	w.god_mode = true
	main.ctrl.enabled = false
	var p := w.player
	for c in w.companions:
		c.ai_enabled = false
	var lm: Landmarks = w.landmarks
	Game.flags["unlock_deep_catacombs"] = true
	Game.flags["secret_catacombs"] = true
	# 1. the stairway in the catacombs' hidden room
	lm.enter("catacombs", false)
	await secs(0.5)
	w.teleport_party(lm.cell_pos("catacombs", 7.3, 10.7) + Vector3.UP * 0.2)
	p.face_yaw = -PI * 0.5
	look(PI * 0.5 - 0.35, -36.0, 7.0)
	await secs(2.0)
	await shot("01_stairs_into_darkness")
	# 2. the Underhalls: dark elves
	lm.enter("underhalls", false)
	await secs(0.5)
	w.teleport_party(lm.cell_pos("underhalls", 0.5, 5.2) + Vector3.UP * 0.2)
	w.spawners.tick()
	look(PI, -30.0, 11.0)
	await secs(3.0)
	await shot("02_underhalls_dark_elves")
	# 3. the turning stones
	for e in get_tree().get_nodes_in_group("enemies"):
		if (e as Actor).group_id == "int_underhalls" and (e as Actor).enemy_type != "dark_elf_archmage":
			(e as Actor).queue_free()
	w.teleport_party(lm.cell_pos("underhalls", -8.4, 8.6) + Vector3.UP * 0.2)
	p.face_yaw = -PI * 0.5
	look(PI * 0.5 + 0.15, -34.0, 7.0)
	await secs(1.5)
	await shot("03_turning_stones")
	# 4. Malyth the Shadow-Weaver
	w.teleport_party(lm.cell_pos("underhalls", 8.0, 14.4) + Vector3.UP * 0.2)
	w.spawners.tick()
	await secs(0.5)
	var arch: Actor = null
	for e in get_tree().get_nodes_in_group("enemies"):
		if (e as Actor).enemy_type == "dark_elf_archmage":
			arch = e
	if arch:
		main.rig.target = arch
	look(PI + 0.3, -26.0, 6.5)
	await secs(2.5)
	await shot("04_archmage")
	main.rig.target = p
	# 5. the spider lair
	lm.enter("spider_lair", false)
	await secs(0.5)
	w.teleport_party(lm.cell_pos("spider_lair", 0.5, 5.4) + Vector3.UP * 0.2)
	w.spawners.tick()
	look(0.0, -40.0, 12.0)
	await secs(3.0)
	await shot("05_spider_lair_webs")
	# 6. the Broodmother
	w.teleport_party(lm.cell_pos("spider_lair", 8.5, 12.4) + Vector3.UP * 0.2)
	w.spawners.tick()
	await secs(0.5)
	var bm: Actor = null
	for e in get_tree().get_nodes_in_group("enemies"):
		if (e as Actor).enemy_type == "broodmother":
			bm = e
	if bm:
		main.rig.target = bm
	look(0.4, -22.0, 9.0)
	await secs(2.5)
	await shot("06_broodmother")
	print("SHOTS DONE")
	main.safe_quit(0)
