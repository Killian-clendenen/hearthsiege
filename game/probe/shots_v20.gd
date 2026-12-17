extends Node
## v0.16.0 screenshots: the home garrison (hired guards, a ballista, Bryn on Guard home), the Hale hire
## dialog, an offline raid report, the party window, new recruits and cleaned-up cave props.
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
	dir = str(args.get("shotdir", "/tmp/shots_v20"))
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
	Game.add_item(Game.make_item("hide", 0, 20))
	Game.flags["home_tier"] = 3
	var c := wild() + Vector3(20, 0, 20)
	w.teleport_party(w.ground_point(c + Vector3(0, 0, 4)))
	await secs(3.0)
	clear_trees(c, 26.0)
	await secs(0.5)
	main.ctrl.enabled = false
	var wb := put("workbench", c)
	var o := wb.global_position
	for i in 4:
		put("palisade", o + Vector3(-12, 0, -8 + i * 4.0), PI * 0.5)
		put("palisade", o + Vector3(-6 + i * 4.0, 0, -12), 0.0)
		put("rampart", o + Vector3(12, 0, -6 + i * 4.0), PI * 0.5)
	put("wood_gate", o + Vector3(-2, 0, 12), 0.0)
	put("palisade", o + Vector3(-7, 0, 12), 0.0)
	put("palisade", o + Vector3(3, 0, 12), 0.0)
	put("watchtower", o + Vector3(-11, 0, -11))
	put("watchtower", o + Vector3(11, 0, 13))
	var bal := put("ballista", o + Vector3(-6, 0, 8), 0.0)
	put("ballista", o + Vector3(5, 0, 8), 0.0)
	put("campfire", o + Vector3(2, 0, 2))
	await secs(1.0)
	for i in 5:
		w.siege.hire_guard()
	# Bryn and Elara on Guard home
	for comp in w.companions:
		(comp as Actor).ai_enabled = true
		Party.set_stance(comp, "home")
	w.player.global_position = w.ground_point(o + Vector3(0, 0, -4))
	await secs(4.0)
	look(o + Vector3(-10, 22, 36), o + Vector3(0, 0, 2))
	await secs(1.0)
	await shot("01_garrisoned_home")
	if bal:
		look(bal.global_position + Vector3(-4.5, 3.0, -5.5), bal.global_position + Vector3(0, 1.0, 1.0))
		await secs(0.5)
		await shot("02_ballista_crew")
	# a raid with you standing back: the garrison does the work
	var raid := w.siege.start_home_raid()
	for a in raid["actors"]:
		(a as Actor).global_position = w.ground_point(o + Vector3(randf_range(-8, 8), 0, randf_range(24, 30)))
	await secs(7.0)
	look(o + Vector3(14, 9, 34), o + Vector3(0, 1.0, 16))
	await secs(0.3)
	await shot("03_garrison_fights_raid")
	for a in raid["actors"]:
		if is_instance_valid(a):
			(a as Actor).queue_free()
	w.siege.home_raid = {}
	Game.flags["home_raid_active"] = false
	# offline raid report
	var res := w.siege.resolve_offline_raid()
	print("OFFLINE RAID ", res)
	main.ui.open_crafting(wb)
	await secs(1.0)
	await shot("04_raid_report_at_bench")
	main.ui.close_window("crafting")
	# party window with Guard home
	main.ui.open_window("party")
	main.ui.party_sel = 0
	main.ui._refresh_party()
	await secs(0.8)
	await shot("05_party_window_guard_home")
	main.ui.close_window("party")
	# Hale's hire dialog + the new recruits in the village
	for comp in w.companions:
		Party.set_stance(comp, "aggressive")
	w.teleport_party(w.ground_point(Layout.VILLAGE + Vector3(-2, 0, -21)))
	await secs(2.5)
	var hale: Actor = w.npcs["hale"]
	w.talk(hale)
	await secs(0.3)
	w._hale_guards(hale)
	await secs(0.6)
	await shot("06_hale_hires_guards")
	main.ui.close_dialog()
	var k: Actor = w.recruits["Kestra"]
	look(k.global_position + Vector3(2.5, 2.2, 4.5), k.global_position + Vector3(0, 1.2, 0))
	await secs(0.6)
	await shot("07_kestra_for_hire")
	var wy: Actor = w.recruits["Wynn"]
	look(wy.global_position + Vector3(-3.0, 2.2, 3.5), wy.global_position + Vector3(0, 1.2, 0))
	await secs(0.6)
	await shot("08_wynn_for_hire")
	# cave props: seated on the floor, solid, corridors clear
	var lm: Landmarks = w.landmarks
	lm.enter("cave", false)
	await secs(0.8)
	w.teleport_party(lm.cell_pos("cave", 1.5, 2.5) + Vector3.UP * 0.2)
	for e in get_tree().get_nodes_in_group("enemies"):
		(e as Actor).queue_free()
	main.rig.manual = false
	var r: CameraRig = main.rig
	r.want_yaw = PI * 0.75
	r.yaw = PI * 0.75
	r.pitch = deg_to_rad(-38.0)
	r.want_distance = 9.0
	r.distance = 9.0
	r.snap()
	await secs(2.5)
	await shot("09_cave_props")
	get_tree().quit()
