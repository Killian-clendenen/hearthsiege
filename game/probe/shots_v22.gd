extends Node
## v0.18.0 screenshots: traps spotted and highlighted, poison, gloves and boots, the cave ceiling.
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

func look(from: Vector3, face: float) -> void:
	w.teleport_party(from + Vector3.UP * 0.2)
	calm()
	w.player.face_yaw = face
	w.player.rotation.y = face
	var r: CameraRig = main.rig
	r.yaw = face + PI
	r.want_yaw = face + PI
	r._manual_turn_t = 3.0
	await secs(2.5)

func find_trap(kind: String) -> Trap:
	var lm: Landmarks = w.landmarks
	for iid in Landmarks.PLANS.keys():
		lm.enter(iid, false)
		await secs(0.6)
		for t in get_tree().get_nodes_in_group("traps"):
			var tt := t as Trap
			if lm.built[iid].is_ancestor_of(tt) and tt.armed and tt.kind == kind:
				print("TRAP ", kind, " in ", iid)
				return tt
		lm.leave(false)
		await secs(0.4)
	return null

func run(m, args: Dictionary) -> void:
	main = m
	dir = str(args.get("shotdir", "/tmp/shots_v22"))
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
	var gl: Dictionary = Game.make_item("thief_gloves", 2, 1, 4)
	var bt: Dictionary = Game.make_item("travel_boots", 2, 1, 4)
	Game.equipment["gloves"] = gl
	Game.equipment["boots"] = bt
	Game.skills["thievery"]["lvl"] = 8
	Game.equipment_changed.emit()
	Game.stats_changed.emit()
	await secs(0.5)
	# 1: the cave with its new rock ceiling (over the shoulder, looking along the cavern)
	var lm: Landmarks = w.landmarks
	lm.enter("cave", false)
	await secs(0.8)
	main.rig.ots_pitch = deg_to_rad(2.0)
	await look(lm.cell_pos("cave", 4.0, 6.5), -PI * 0.5)
	await shot("01_cave_rock_ceiling")
	main.rig.ots_pitch = deg_to_rad(-17.0)
	lm.leave(false)
	await secs(0.5)
	# 2: a spotted tripwire across a passage
	var trip := await find_trap("tripwire")
	if trip:
		trip.spot()
		var b := trip.global_transform.basis
		await look(trip.global_position - b.z * 3.2, atan2(b.z.x, b.z.z))
		await shot("02_tripwire_spotted")
		w.god_mode = false
		w.player.hp = w.player.max_hp
		trip.trigger(w.player)
		await secs(0.75)
		await shot("03_rockfall")
		w.god_mode = true
		lm.leave(false)
		await secs(0.5)
	# 4: a spotted pressure plate with the disarm prompt
	var plate := await find_trap("plate")
	if plate:
		plate.spot()
		await look(plate.global_position + Vector3(0, 0, 2.0), PI)
		await shot("04_pressure_plate_disarm_prompt")
		w.god_mode = false
		w.player.hp = w.player.max_hp
		Game.equipment["gloves"] = null
		w.player.apply_poison(6.0, 10.0)
		await secs(1.6)
		await shot("05_poisoned")
		w.player.cure_poison()
		Game.equipment["gloves"] = gl
		w.god_mode = true
		lm.leave(false)
		await secs(0.5)
	# 6: character sheet: Gloves and Boots on the paper doll, Perception & Thievery
	for i in 3:
		Game.add_item(Game.roll_loot(6, 0.9) if i > 0 else Game.make_item("iron_gauntlets", 1, 1, 4))
	Game.add_item(Game.make_item("steel_greaves", 2, 1, 5))
	Game.add_item(Game.make_item("antidote", 0, 3))
	main.ui.open_window("inventory")
	main.ui.open_window("character")
	Game.inventory_changed.emit()
	Game.equipment_changed.emit()
	await secs(1.0)
	await shot("06_gloves_boots_thievery")
	get_tree().quit()
