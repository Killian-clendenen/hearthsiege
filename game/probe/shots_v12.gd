extends Node
## v0.9.0 screenshots: close-ups of the re-modelled monsters (goblins, wolves, troll, werewolf,
## skeletons and the Bone Warden, the dragon on the ground and in the air), plus the giant,
## the spiders and the dark elves for comparison.
## Run: godot res://main.tscn -- --run=res://probe/shots_v12.gd --shotdir=/abs/path

var main
var w: World
var dir := ""
var cam: Camera3D

func secs(t: float) -> void:
	await get_tree().create_timer(t).timeout

func shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir.path_join(name_ + ".png"))
	print("SHOT ", dir.path_join(name_ + ".png"))

func wild_spot() -> Vector3:
	for rd in Layout.roads:
		for pt in (rd["pts"] as PackedVector2Array):
			var p := Vector3(pt.x, 0, pt.y)
			if Layout.VILLAGE.distance_to(Vector3(p.x, Layout.VILLAGE.y, p.z)) < Layout.SAFE_R + 30.0:
				continue
			var clear := true
			for q in Layout.pois:
				if Vector2(q["pos"].x - p.x, q["pos"].z - p.z).length() < float(q["r"]) + 45.0:
					clear = false
					break
			if clear:
				return p
	return Layout.VILLAGE + Vector3(Layout.SAFE_R + 40.0, 0, 0)

func ground(p: Vector3) -> Vector3:
	return Vector3(p.x, w.terrain.height_at(p.x, p.z), p.z)

func clear_area(c: Vector3) -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if (e as Actor).global_position.distance_to(c) < 90.0:
			e.queue_free()
	for e in get_tree().get_nodes_in_group("wild"):
		if (e as Actor).global_position.distance_to(c) < 90.0:
			e.queue_free()

var spawned: Array = []

func spawn(type: String, p: Vector3) -> Actor:
	var e := w.make_enemy(type, ground(p), "shot_" + type, false, 0.0)
	e.ai_enabled = false
	spawned.append(e)
	return e

func clear_spawned() -> void:
	for e in spawned:
		if is_instance_valid(e):
			e.queue_free()
	spawned.clear()

## Puts the camera `dist` m from `at` along `yaw` (0 = from +z), `up` m above, looking at `look_h`.
func frame(at: Vector3, yaw: float, dist: float, up: float, look_h: float) -> void:
	var cp := at + Vector3(sin(yaw), 0, cos(yaw)) * dist + Vector3.UP * up
	cp.y = max(cp.y, w.terrain.height_at(cp.x, cp.z) + 0.6)
	cam.global_position = cp
	cam.look_at(at + Vector3.UP * look_h)

func face(e: Actor, yaw_off: float = 0.0) -> void:
	var d := cam.global_position - e.global_position
	e.face_yaw = atan2(d.x, d.z) + yaw_off
	if e.model:
		e.model.rotation.y = e.face_yaw + e.model_yaw_offset

func run(m, args: Dictionary) -> void:
	main = m
	dir = str(args.get("shotdir", "/tmp/shots_v12"))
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
	Game.time_of_day = 10.5
	w.time_frozen = true
	w.god_mode = true
	main.ctrl.enabled = false
	var p := w.player
	for c in w.companions:
		c.ai_enabled = false
	var spot := wild_spot()
	w.teleport_party(ground(spot) + Vector3(0, 0.3, 30.0))
	await secs(1.5)
	clear_area(spot)
	main.rig.manual = true
	cam = main.rig.cam
	await secs(0.5)
	var shots := [
		# [name, [[type, dx, dz], ...], cam yaw, dist, up, look_h, extra]
		["01_goblins", [["goblin", -1.4, 0.0], ["goblin_guard", 0.0, -0.6], ["goblin_scout", 1.4, 0.2]], 0.15, 3.3, 1.1, 0.75, ""],
		["02_wolves", [["wolf", -1.2, 0.0], ["wolf", 1.3, -0.9]], 0.6, 3.6, 1.2, 0.5, ""],
		["03_troll", [["troll", 0.0, 0.0]], 0.3, 5.4, 2.0, 1.9, ""],
		["04_werewolf", [["werewolf", 0.0, 0.0]], 0.35, 3.8, 1.6, 1.4, ""],
		["05_skeletons", [["skeleton", -2.0, 0.0], ["skeleton_warrior", -0.7, -0.5], ["skeleton_archer", 0.7, -0.4], ["skeleton_mage", 2.0, 0.0]], 0.1, 4.6, 1.4, 1.0, ""],
		["06_bone_warden", [["boss", 0.0, 0.0]], 0.25, 6.4, 2.6, 2.2, ""],
		["07_dragon", [["dragon", 0.0, 0.0]], 0.5, 13.0, 4.0, 3.0, ""],
		["08_dragon_strike", [["dragon", 0.0, 0.0]], -0.9, 11.0, 3.0, 3.2, "attack"],
		["09_dragon_flying", [["dragon", 0.0, 0.0]], 0.2, 14.0, 2.0, 4.0, "fly"],
		["10_giant", [["giant", 0.0, 0.0]], 0.3, 7.6, 2.8, 2.9, ""],
		["11_spiders", [["giant_spider", -2.2, 0.6], ["broodmother", 1.5, -2.0]], 0.4, 6.8, 2.6, 0.9, ""],
		["12_dark_elves", [["dark_elf", -0.9, 0.0], ["dark_elf_mage", 0.9, -0.3]], 0.2, 3.4, 1.2, 1.0, ""],
		["13_troll_swing", [["troll", 0.0, 0.0]], -0.7, 5.6, 1.8, 1.9, "attack"],
	]
	for s in shots:
		clear_spawned()
		await secs(0.2)
		var es: Array = []
		for t in s[1]:
			es.append(spawn(t[0], spot + Vector3(t[1], 0, t[2])))
		frame(ground(spot), s[2], s[3], s[4], s[5])
		await secs(0.6)
		for e in es:
			face(e, randf_range(-0.25, 0.25) if es.size() > 1 else -0.35)
		match str(s[6]):
			"attack":
				for e in es:
					(e as Actor).play("attack1" if not (e as Actor).heavy_weapon else "attack2h", 0.05, 1.0, true)
				await secs(0.55)
			"fly":
				# standing still the dragon would settle back to idle; hold it in flight
				for i in 60:
					for e in es:
						(e as Actor).play("run", 0.1)
					await secs(0.04)
			_:
				await secs(1.4)
		await shot(s[0])
	print("SHOTS DONE")
	main.safe_quit(0)
