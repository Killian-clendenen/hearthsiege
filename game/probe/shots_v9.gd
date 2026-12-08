extends Node
## v0.7.1 screenshots: sword idle stance, ogre legs, combat feedback + target frame, guards in a raid.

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
	dir = str(args.get("shotdir", "/tmp/shots_v9"))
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
	# 1. idle with a sword, beside Guard Aldric
	var g: Actor = w.npcs["guard"]
	w.teleport_party(w.ground_point(g.global_position + Vector3(-2.2, 0, 1.0)) + Vector3.UP * 0.1)
	for c in w.companions:
		c.ai_enabled = false
		c.place_at(w.ground_point(g.global_position + Vector3(-5, 0, 4)))
	p.face_yaw = PI * 0.15
	look(PI * 0.15, -22.0, 6.5)
	await secs(3.0)
	await shot("01_idle_sword_stance")
	# 2. the ogre, close
	var spot := Layout.VILLAGE + Vector3(Layout.SAFE_R + 40.0, 0, 0)
	w.teleport_party(w.ground_point(spot) + Vector3.UP * 0.1)
	for c in w.companions:
		c.place_at(w.ground_point(spot + Vector3(-20, 0, 0)))
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.global_position.distance_to(spot) < 60.0:
			e.queue_free()
	await secs(1.0)
	var og := w.make_enemy("ogre", spot + Vector3(6, 0, 0), "shot", false, -PI / 2)
	main.rig.target = og
	look(-PI * 0.5 + 0.5, -14.0, 9.0)
	await secs(2.6)
	await shot("02_ogre_walk")
	# 3. combat feedback: the hero fights a goblin; target frame, numbers, red edges
	og.queue_free()
	main.rig.target = p
	var gob := w.make_enemy("goblin", spot + Vector3(2.5, 0, 1.0), "shot", false)
	gob.max_hp = 900.0
	gob.hp = 900.0
	p.order_attack(gob)
	look(PI * 0.3, -32.0, 10.0)
	await secs(2.2)
	main.ui.hurt_flash(1.0)
	await get_tree().process_frame
	await shot("03_combat_feedback")
	gob.queue_free()
	# 4. raid at the north gate: the guards fight
	for k in ["guard", "hale"]:
		w.npcs[k].ai_enabled = true
	Game.start_quest("goblins")
	var gate: Array = Layout.GATES[0]
	var inner := Layout.VILLAGE + Vector3(gate[0].x, 0, gate[0].y)
	w.teleport_party(w.ground_point(inner + Vector3(6, 0, 6)) + Vector3.UP * 0.1)
	var rd: Dictionary = w.encounters.start_raid("goblins")
	for a in rd["actors"]:
		(a as Actor).place_at(w.ground_point(g.home + Vector3(randf_range(-5, 5), 0, -6 + randf_range(-2, 2))))
	look(PI * 0.9, -38.0, 18.0)
	main.rig.target = g
	await secs(3.5)
	await shot("04_guards_hold_the_gate")
	print("SHOTS DONE")
	main.safe_quit(0)
