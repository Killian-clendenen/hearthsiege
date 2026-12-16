extends Node
## v0.15.0 screenshots: a fortified home, a field workbench outpost, a siege in progress, the bench upgrade UI.
var main
var w: World
var dir := ""
var cam: Camera3D

func secs(t: float) -> void:
	await get_tree().create_timer(t).timeout

func shot(name_: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name_ + ".png"))
	print("SHOT ", dir.path_join(name_ + ".png"))

func look(from: Vector3, at: Vector3) -> void:
	main.rig.manual = true
	cam.global_position = from
	cam.look_at(at)

func wild() -> Vector3:
	for rd in Layout.roads:
		for pt in (rd["pts"] as PackedVector2Array):
			var p := Vector3(pt.x, 0, pt.y)
			if Layout.VILLAGE.distance_to(Vector3(p.x, Layout.VILLAGE.y, p.z)) < Layout.SAFE_R + 60.0:
				continue
			var clear := true
			for q in Layout.pois:
				if Vector2(q["pos"].x - p.x, q["pos"].z - p.z).length() < float(q["r"]) + 50.0:
					clear = false
					break
			if clear:
				return p
	return Layout.VILLAGE + Vector3(200, 0, 0)

func put(id: String, c: Vector3, yaw := 0.0) -> BuildPiece:
	var b := w.build
	for r in [0.0, 1.0, 2.0, 3.0, 4.0]:
		for k in 8:
			var a := k * TAU / 8.0
			var sl := {"pos": w.ground_point(c + Vector3(cos(a), 0, sin(a)) * r), "yaw": yaw, "level": 0}
			if b.check(b.player_lot, id, sl)[0]:
				return b.place(id, sl)
			if r == 0.0:
				break
	print("could not place ", id, " near ", c)
	return null

func clear_trees(c: Vector3, r: float) -> void:
	for n in w.grid_near(c, r):
		if n is Node3D and is_instance_valid(n) and not (n is Actor):
			(n as Node3D).queue_free()

func run(m, args: Dictionary) -> void:
	main = m
	dir = str(args.get("shotdir", "/tmp/shots_v19"))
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
	cam = main.rig.cam
	Game.wood = 2000
	Game.stone = 2000
	Game.gold = 3000
	Game.add_item(Game.make_item("iron_ingot", 0, 60))
	Game.flags["home_tier"] = 4
	var c := wild() + Vector3(20, 0, 20)
	w.teleport_party(w.ground_point(c + Vector3(0, 0, 4)))
	await secs(3.0)
	clear_trees(c, 26.0)
	await secs(0.5)
	main.ctrl.enabled = false
	var wb := put("workbench", c)
	var o := wb.global_position
	# a ring of walls: palisades west/north, ramparts east, a gate south, towers at corners
	for i in 4:
		put("palisade", o + Vector3(-12, 0, -8 + i * 4.0), PI * 0.5)
		put("palisade", o + Vector3(-6 + i * 4.0, 0, -12), 0.0)
	for i in 4:
		put("rampart", o + Vector3(12, 0, -6 + i * 4.0), PI * 0.5)
	put("wood_gate", o + Vector3(-6, 0, 12), 0.0)
	put("iron_gate", o + Vector3(4, 0, 12), 0.0)
	put("palisade", o + Vector3(-10, 0, 12), 0.0)
	put("palisade", o + Vector3(9, 0, 12), 0.0)
	put("watchtower", o + Vector3(-11, 0, -11))
	put("stone_tower", o + Vector3(12, 0, 13))
	for p in [Vector3(-6, 0, 16), Vector3(-2, 0, 17), Vector3(4, 0, 16.5)]:
		put("spikes", o + p)
	put("bear_trap", o + Vector3(0, 0, 15.5))
	var chest_s := {"pos": w.ground_point(o + Vector3(-3, 0, 1.5)), "yaw": 0.0, "level": 0}
	w.build.spawn(w.build.player_lot, "chest", chest_s)
	put("campfire", o + Vector3(2, 0, 4))
	put("torch_post", o + Vector3(-4, 0, 9))
	await secs(2.0)
	for comp in w.companions:
		(comp as Actor).place_at(w.ground_point(o + Vector3(2, 0, 2)))
	look(o + Vector3(-8, 24, 38), o + Vector3(0, 0, 2))
	await secs(1.0)
	await shot("01_fortified_home_keep")
	look(o + Vector3(-3, 4.5, 24), o + Vector3(0, 2.0, 10))
	await secs(0.5)
	await shot("02_gates_towers_traps")
	# siege in progress
	w.player.global_position = w.ground_point(o + Vector3(0, 0, 4))
	var raid := w.siege.start_home_raid()
	for a in raid["actors"]:
		(a as Actor).global_position = w.ground_point(o + Vector3(randf_range(-8, 8), 0, randf_range(16, 22)))
	await secs(9.0)
	look(o + Vector3(10, 8, 34), o + Vector3(0, 1.0, 14))
	await secs(0.3)
	await shot("03_siege_breakers_at_the_gate")
	await secs(4.0)
	look(o + Vector3(-14, 6, 28), o + Vector3(-2, 1.5, 13))
	await secs(0.3)
	await shot("04_siege_damage_bars")
	for a in raid["actors"]:
		if is_instance_valid(a):
			(a as Actor).queue_free()
	w.siege.home_raid = {}
	# a field workbench outpost far off
	var c2 := c + Vector3(70, 0, -40)
	w.teleport_party(w.ground_point(c2 + Vector3(0, 0, 6)))
	await secs(3.0)
	clear_trees(c2, 14.0)
	await secs(0.3)
	var wb2 := put("workbench", c2)
	if wb2:
		var o2 := wb2.global_position
		put("palisade", o2 + Vector3(-4, 0, -5), 0.0)
		put("palisade", o2 + Vector3(0, 0, -5), 0.0)
		put("palisade", o2 + Vector3(4, 0, -5), 0.0)
		put("campfire", o2 + Vector3(3, 0, 3))
		put("torch_post", o2 + Vector3(-3, 0, 3))
		put("watchtower", o2 + Vector3(7, 0, 1))
		await secs(2.0)
		look(o2 + Vector3(-6, 6, 14), o2 + Vector3(1, 0.5, -1))
		await secs(0.5)
		await shot("05_field_workbench_outpost")
	# bench upgrade UI
	Game.flags["home_tier"] = 2
	Game.add_item(Game.make_item("hide", 0, 10))
	main.ui.open_crafting(wb)
	await secs(1.0)
	await shot("06_bench_upgrade_ui")
	main.ui.close_window("crafting")
	main.ui.toggle_build(true)
	main.ui.build_cat = "Defense"
	main.ui._refresh_build_palette()
	await secs(1.0)
	await shot("07_build_defense_tab")
	get_tree().quit()
