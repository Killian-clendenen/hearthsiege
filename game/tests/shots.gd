extends Node
## Scripted screenshot tour. Run with a real GPU/software Vulkan:
##   godot --rendering-driver vulkan res://main.tscn -- --shot --shotdir=/abs/path

var main
var dir := ""
var world: World

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func secs(t: float) -> void:
	var start := Time.get_ticks_msec()
	await get_tree().create_timer(t).timeout

func shot(name_: String) -> void:
	print("t=", Time.get_ticks_msec() / 1000, "s taking ", name_)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := dir.path_join(name_ + ".png")
	img.save_png(path)
	print("SHOT ", path, " ", img.get_size())

func cam(yaw_deg: float, pitch_deg: float, dist: float) -> void:
	var r: CameraRig = main.rig
	r.want_yaw = deg_to_rad(yaw_deg)
	r.yaw = r.want_yaw
	r.pitch = deg_to_rad(pitch_deg)
	r.want_distance = dist
	r.distance = dist
	r.snap()

func place_party(at: Vector3, yaw: float = PI) -> void:
	var p := world.player
	p.stop()
	p.global_position = world.ground_point(at)
	p.face_yaw = yaw
	p.model.rotation.y = yaw
	var i := 0
	for c in world.companions:
		c.ai_enabled = true
		c.dead = false
		c.global_position = world.ground_point(world.formation_slot(i))
		c.face_yaw = yaw
		i += 1

func run(m, d: String) -> void:
	main = m
	dir = d
	DirAccess.make_dir_recursive_absolute(dir)
	Engine.max_physics_steps_per_frame = 24
	Engine.physics_jitter_fix = 0.0
	Game.graphics = 2
	Game.save_path = "user://shot_save.json"
	# ---- title
	await main.show_title()
	world = main.world
	world.apply_graphics()
	await secs(3.0)   # icons render + fade in
	await frames(10)
	await shot("01_title")
	# ---- village by day
	await main.start_new()
	world = main.world
	world.apply_graphics()
	main.ctrl.enabled = false
	Game.time_of_day = 10.0
	world.time_frozen = true
	place_party(Vector3(3, 0, 2), PI * 0.8)
	cam(150, -32, 20)
	await secs(2.0)
	await frames(20)
	await shot("02_village")
	# ---- big map
	main.ui.map_root.visible = true
	await frames(6)
	await shot("13_map")
	main.ui.map_root.visible = false
	# ---- combat with the party (wolf pack on the forest road)
	Game.time_of_day = 14.0
	Game.equipment["helmet"] = Game.make_item("helm", 1)
	Game.equipment["armor"] = Game.make_item("mail", 2)
	Game.equipment["weapon"] = Game.make_legendary("axe")
	Game.equipment["shield"] = null
	Game.equipment_changed.emit()
	world.player.refresh_stats(true)
	place_party(Vector3(0, 0, -80), PI)
	world.god_mode = true
	cam(25, -42, 15)
	var wolves := []
	for i in 4:
		wolves.append(world.make_enemy("wolf", world.player.global_position + Vector3(randf_range(-3, 3), 0, -7 - i), "shotwolves", false))
	for w in wolves:
		w.target = world.player
		w.ai_state = "chase"
	world.player.order_attack(wolves[0])
	await secs(2.0)
	await frames(5)
	await shot("03_combat_party")
	# ---- magic: fireball + heal
	Game.equipment["weapon"] = Game.make_legendary("staff")
	Game.equipment_changed.emit()
	world.player.refresh_stats(true)
	world.player.spell_cd.clear()
	var tgt: Actor = null
	for w in get_tree().get_nodes_in_group("enemies"):
		if not w.dead and w.global_position.distance_to(world.player.global_position) < 25:
			tgt = w
	if tgt == null:
		tgt = world.make_enemy("goblin", world.player.global_position + Vector3(0, 0, -9), "shotgob", false)
	world.player.face_towards(tgt.global_position, true)
	world.player.use_ability("fireball", tgt, tgt.global_position)
	await secs(0.35)
	world.player.spell_cd.clear()
	world.player.mana = world.player.max_mana
	world.player.use_ability("fireball", tgt, tgt.global_position + Vector3(2, 0, 0))
	await secs(0.25)
	await shot("04_magic")
	await secs(0.6)
	await shot("04b_magic_impact")
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.group_id.begins_with("shot") or e.global_position.distance_to(world.player.global_position) < 60:
			e.queue_free()
	await frames(2)
	# ---- forest road vista
	place_party(Vector3(4, 0, -56), PI)
	cam(15, -24, 30)
	await secs(1.0)
	await frames(6)
	await shot("12_forest_road")
	# ---- inventory + character
	for it in [Game.make_legendary("staff"), Game.roll_loot(4, 1.0), Game.roll_loot(3, 0.6), Game.make_item("tower_shield", 2, 1, 3), Game.make_item("ring", 1, 1, 2), Game.make_item("amulet", 2, 1, 3), Game.make_item("greatsword", 1, 1, 2), Game.make_item("potion_health", 0, 4)]:
		Game.add_item(it)
	Game.equipment["weapon"] = Game.make_legendary("axe")
	Game.equipment["ring"] = Game.make_item("ring", 2, 1, 3)
	Game.equipment["amulet"] = Game.make_item("amulet", 1, 1, 2)
	Game.equipment_changed.emit()
	Game.add_skill_xp("melee", 400)
	Game.add_skill_xp("combat_magic", 150)
	Game.add_skill_xp("nature_magic", 60)
	for w in get_tree().get_nodes_in_group("enemies"):
		if w.global_position.distance_to(world.player.global_position) < 40:
			w.queue_free()
	await frames(3)
	place_party(Vector3(4, 0, 8), PI * 0.8)
	cam(160, -38, 14)
	main.ui.open_window("inventory")
	main.ui.open_window("character")
	await secs(0.8)
	await frames(5)
	await shot("05_inventory")
	main.ui.close_window("inventory")
	main.ui.close_window("character")
	# ---- build mode ghost
	var b := world.build
	Game.start_quest("goblins")
	Game.start_quest("hearth")
	Game.add_resources(400, 400)
	Game.add_gold(1000)
	var lot := b.player_lot
	for i in 3:
		for j in 2:
			b.place("timber_floor", {"i": 2 + i, "j": 2 + j, "level": 0})
	b.place("stone_wall", {"i": 2, "j": 2, "side": 0, "level": 0})
	b.place("window_wall", {"i": 3, "j": 2, "side": 0, "level": 0})
	b.place("window_wall", {"i": 2, "j": 2, "side": 1, "level": 0})
	b.place("wall", {"i": 2, "j": 3, "side": 1, "level": 0})
	place_party(lot.origin + Vector3(14, 0, 22), PI)
	cam(25, -45, 21)
	main.ui.toggle_build(true)
	b.select("window_wall")
	var gp: Vector3 = lot.origin + Vector3(4 * 4 + 2, 0.1, 2 * 4 + 0.1)
	b.update_ghost(gp, Vector3.UP, null, true)
	await frames(8)
	await shot("06_build_ghost_valid")
	b.select("door")
	b.update_ghost(lot.origin + Vector3(3 * 4 + 2, 0.1, 2 * 4 + 0.1), Vector3.UP, null, true)
	await frames(6)
	await shot("06b_build_ghost_invalid")
	main.ui.toggle_build(false)
	# ---- finished house exterior (rebuild via the demo builder)
	for p in lot.pieces.values().duplicate():
		lot.pieces.erase(p.key)
		p.queue_free()
	await frames(2)
	var fails := world.build_demo_house()
	print("demo house failures: ", fails)
	Game.time_of_day = 17.6
	world._update_daylight(0.0, true)
	place_party(lot.origin + Vector3(14, 0, 21.5), 0.0)
	cam(35, -24, 21)
	await secs(1.5)
	await frames(10)
	await shot("07_house_exterior")
	# ---- interior at night
	Game.time_of_day = 21.5
	world._update_daylight(0.0, true)
	place_party(lot.origin + Vector3(8 + 6.0, 0, 8 + 4.6), PI * 1.25)
	for c in world.companions:
		c.ai_enabled = false
	world.companions[0].global_position = world.ground_point(lot.origin + Vector3(8 + 4.0, 0, 8 + 5.5))
	world.companions[1].global_position = world.ground_point(lot.origin + Vector3(8 + 8.0, 0, 8 + 5.8))
	await frames(4)
	cam(25, -58, 12)
	await secs(1.2)
	await frames(10)
	await shot("08_house_interior")
	# ---- night in the village
	Game.time_of_day = 22.5
	world._update_daylight(0.0, true)
	place_party(Vector3(-2, 0, -4), PI * 0.6)
	cam(140, -30, 22)
	await secs(1.5)
	await frames(10)
	await shot("11_night")
	# ---- crypt
	Game.time_of_day = 13.0
	Game.equipment["weapon"] = Game.make_legendary("axe")
	Game.equipment_changed.emit()
	world.player.refresh_stats(true)
	place_party(Vector3(0, 0, -236), PI)
	world.zone = "dungeon"
	world._update_daylight(0.0, true)
	cam(20, -55, 17)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.global_position.distance_to(world.player.global_position) < 22:
			e.wake()
	await secs(3.0)
	await frames(10)
	await shot("09_dungeon")
	# ---- boss
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.global_position.distance_to(world.player.global_position) < 30 and not e.is_boss:
			e.take_damage(99999, world.player, "melee")
	place_party(Vector3(0, 0, -276), PI)
	cam(15, -50, 19)
	if world.boss:
		world.boss.wake()
		world.player.order_attack(world.boss)
	await secs(5.0)
	await frames(10)
	await shot("10_boss")
	world.player.spell_cd.clear()
	world.player.mana = world.player.max_mana
	if world.boss:
		world.player.use_ability("fireball", world.boss, world.boss.global_position)
	await secs(0.4)
	await shot("10b_boss_fire")
	print("SHOTS DONE")
	get_tree().quit()
