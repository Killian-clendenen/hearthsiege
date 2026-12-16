extends Node
## v0.13.1 screenshots: wild boars, Seck-tainted boars, a named elite, shouting bandits,
## a goblin bolting, a troll charge, the dead courier's pose.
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

func spot_near(p: Vector3) -> Vector3:
	return w.ground_point(p)

func run(m, args: Dictionary) -> void:
	main = m
	dir = str(args.get("shotdir", "/tmp/shots_v17"))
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
	Game.time_of_day = 15.5
	w.time_frozen = true
	w.god_mode = true
	main.ctrl.enabled = false
	cam = main.rig.cam
	# an open meadow: the cleared pasture south of the village
	var c: Vector3 = w.story.spots["pasture"] + Vector3(0, 0, 0)
	w.teleport_party(spot_near(c + Vector3(-6, 0, 8)))
	await secs(2.0)
	for comp in w.companions:
		(comp as Actor).place_at(spot_near(c + Vector3(-30, 0, 30)))
	# 1) wild boars and a tainted boar
	var b1 := w.make_enemy("boar", c + Vector3(1.5, 0, 0), "shot_b1", false, 0.9)
	var b2 := w.make_enemy("boar", c + Vector3(-1.5, 0, 1.8), "shot_b2", false, 2.2)
	var tb := w.make_enemy("tainted_boar", c + Vector3(3.5, 0, 3.0), "shot_tb", false, -0.6)
	for a in [b1, b2, tb]:
		a.ai_enabled = false
		a.play("idle")
	await secs(1.5)
	look(c + Vector3(4.5, 2.2, 6.0), c + Vector3(1.0, 0.4, 1.0))
	await secs(0.5)
	await shot("01_wild_boars_and_tainted_boar")
	look(b1.global_position + Vector3(1.6, 0.9, 1.6), b1.global_position + Vector3(0, 0.45, 0))
	await secs(0.3)
	await shot("02_boar_closeup")
	for a in [b1, b2, tb]:
		a.queue_free()
	# 2) bandits shouting, one named elite
	var bc := c + Vector3(10, 0, -6)
	var p := w.player
	p.place_at(spot_near(bc + Vector3(0, 0, 6)))
	p.face_yaw = PI
	var e := w.make_enemy("bandit", bc + Vector3(-1.5, 0, 0), "shot_e", false, 0.0)
	Families.make_elite(e)
	var b3 := w.make_enemy("bandit", bc + Vector3(1.8, 0, -0.8), "shot_b3", false, 0.0)
	var ar := w.make_enemy("bandit_archer", bc + Vector3(3.6, 0, -2.5), "shot_ar", false, 0.0)
	for a in [e, b3, ar]:
		a.ai_enabled = false
		a.target = p
		a.face_towards(p.global_position, true)
		a.play("combat_idle")
	Families._last_bark_ms = -100000
	Families.bark(e, "human_aggro", true)
	Families.bark(b3, "human_melee", true)
	Families.bark(ar, "human_ranged", true)
	await secs(0.5)
	look(bc + Vector3(1.0, 2.6, 7.5), bc + Vector3(1.0, 1.2, -1.0))
	await secs(0.3)
	await shot("03_bandits_shout_tactics_elite")
	for a in [e, b3, ar]:
		a.queue_free()
	# 3) goblins: a cackle and a bolt
	var gc := c + Vector3(-12, 0, -8)
	var g1 := w.make_enemy("goblin", gc, "shot_g1", false, 0.0)
	var g2 := w.make_enemy("goblin", gc + Vector3(2.0, 0, 1.0), "shot_g2", false, 0.0)
	for a in [g1, g2]:
		a.ai_enabled = false
		a.target = p
	p.place_at(spot_near(gc + Vector3(0, 0, 5)))
	Families._last_bark_ms = -100000
	Families.bark(g1, "goblin_aggro", true)
	Families.bark(g2, "goblin_flee", true)
	g2.face_yaw = PI
	g2.play("run")
	await secs(0.5)
	look(gc + Vector3(2.5, 1.9, 5.0), gc + Vector3(1.0, 0.8, 0))
	await secs(0.3)
	await shot("04_goblins_cackle_and_bolt")
	for a in [g1, g2]:
		a.queue_free()
	# 4) the dead courier
	var cp: Vector3 = w.story.courier.global_position
	w.teleport_party(spot_near(cp + Vector3(6, 0, 6)))
	await secs(2.0)
	w.story.beacon.visible = false
	w.story.set_process(false)
	look(cp + Vector3(2.8, 2.4, 2.8), cp + Vector3(0, 0.2, 0))
	await secs(0.5)
	await shot("05_courier_death_pose")
	get_tree().quit()
