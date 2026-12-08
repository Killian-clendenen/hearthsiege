extends Node
## v0.8.0 screenshots: quest turn-in, dismantling bench, Tobin's back room, paid training.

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
	dir = str(args.get("shotdir", "/tmp/shots_v10"))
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
	# 1. handing Hessa her locket
	var he: Actor = w.npcs["hessa"]
	Game.start_quest("locket")
	Game.add_item(Game.make_item("heirloom_locket", 0))
	w.teleport_party(w.ground_point(he.global_position + Vector3(0, 0, 2.6)) + Vector3.UP * 0.1)
	for c in w.companions:
		c.place_at(w.ground_point(he.global_position + Vector3(-6, 0, 6)))
	p.face_towards(he.global_position, true)
	main.rig.target = p
	look(0.35, -16.0, 5.5)
	await secs(2.0)
	w.talk(he)
	await secs(0.6)
	await shot("01_hessa_turn_in")
	main.ui.close_dialog()
	Game.turn_in("locket")
	# 2. the dismantling bench in the yard
	var lot = w.build.player_lot
	Game.add_resources(100, 100)
	Game.add_gold(500)
	var yard: Vector3 = w.ground_point(lot.origin + Vector3(lot.w * 4.0 + 6.0, 0, 6.0))
	var db = w.build.place("salvage", {"pos": yard, "yaw": 0.0, "level": 0})
	w.teleport_party(w.ground_point(yard + Vector3(0, 0, 3.2)) + Vector3.UP * 0.1)
	for c in w.companions:
		c.place_at(w.ground_point(yard + Vector3(-8, 0, 8)))
	p.face_towards(yard, true)
	look(0.6, -24.0, 6.0)
	await secs(2.0)
	await shot("02_dismantling_bench")
	for b in ["steel_plate", "iron_shield", "silver_dagger", "bronze_helm"]:
		Game.add_item(Game.make_item(b, 1))
	if db:
		db.interact(p)
	await secs(0.6)
	await shot("03_dismantle_tab")
	main.ui.close_window("crafting")
	# 3. Tobin's back room
	Game.flags["unlock_tobin_backroom"] = true
	var tb: Actor = w.npcs["tobin"]
	w.teleport_party(w.ground_point(tb.global_position + Vector3(0, 0, 2.6)) + Vector3.UP * 0.1)
	look(0.3, -18.0, 6.0)
	await secs(1.5)
	main.ui.shop_stock.clear()
	main.ui.open_shop()
	await secs(0.6)
	await shot("04_tobin_back_room")
	main.ui.close_window("shop")
	main.ui.close_window("inventory")
	# 4. training with Captain Hale
	var ha: Actor = w.npcs["hale"]
	Game.quests["castle"]["state"] = "active"
	w.teleport_party(w.ground_point(ha.global_position + Vector3(0, 0, 2.6)) + Vector3.UP * 0.1)
	look(0.3, -16.0, 5.5)
	await secs(1.5)
	w._training_dialog(ha, ["melee", "ranged"])
	await secs(0.5)
	await shot("05_hale_training")
	print("SHOTS DONE")
	main.safe_quit(0)
