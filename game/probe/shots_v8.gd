extends Node
## v0.7 screenshots: intro card, arrival greeting, tutorial objective UI, first fight.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --rendering-driver vulkan --resolution 1600x900 res://main.tscn -- --run=res://probe/shots_v8.gd --shotdir=/abs

var main
var dir := ""

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func secs(t: float) -> void:
	await get_tree().create_timer(t).timeout

func shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := dir.path_join(name_ + ".png")
	img.save_png(path)
	print("SHOT ", path, " ", img.get_size())

func run(m, args: Dictionary) -> void:
	main = m
	dir = str(args.get("shotdir", "/tmp/shots_v8"))
	DirAccess.make_dir_recursive_absolute(dir)
	Engine.max_physics_steps_per_frame = 24
	Game.graphics = 2
	Game.hints_enabled = true
	Game.save_path = "user://shot_save.json"
	if not args.has("seed"):
		main.args["seed"] = "424242"
	await main.show_title()
	main.world.apply_graphics()
	await secs(2.0)
	main.start_new(Game.world_seed, true)
	var w: World = null
	var intro: IntroSequence = null
	for i in 600:
		await get_tree().process_frame
		for c in main.get_children():
			if c is IntroSequence:
				intro = c
		if intro:
			break
	w = main.world
	w.apply_graphics()
	# card 1 (wide over the vale) - let the camera drift and the text fade in
	await secs(4.5)
	await frames(5)
	await shot("01_intro_card")
	# card 4: the hero on the road
	intro._next()
	intro._next()
	intro._next()
	await secs(3.5)
	await shot("01b_intro_road")
	intro.skip()
	# arrival
	var ok: bool = false
	for i in 3000:
		await get_tree().process_frame
		if main.ui.dialog_panel.visible:
			ok = true
			break
	await secs(1.6)
	await shot("02_arrival_greeting")
	var opts = main.ui.dialog_opts.get_children()
	if opts.size() > 0:
		(opts[0] as Button).pressed.emit()
	await secs(1.5)
	# the square, step 1 objective + beacon + tip
	var p := w.player
	var elder: Actor = w.npcs["elder"]
	var spot := w.ground_point(elder.global_position + Vector3(6.0, 0, 9.0))
	p.place_at(spot + Vector3.UP * 0.1)
	var d := elder.global_position - p.global_position
	p.face_yaw = atan2(d.x, d.z)
	main.rig.want_yaw = atan2(-d.x, -d.z)
	main.rig.yaw = main.rig.want_yaw
	main.rig.snap()
	w.veg.stream(p.global_position, 999, true)
	await secs(2.0)
	await shot("03_tutorial_objective")
	# skip to the first fight
	main.ui._next_hint()
	while main.ui.hint_panel.visible:
		main.ui._next_hint()
	w.tutorial.advance("talk")
	w.tutorial.advance("move")
	for i in Game.INV_SIZE:
		var it = Game.inventory[i]
		if it != null and it["base"] in ["sword", "round_shield"]:
			Game.equip_from_inventory(i)
	for i in Game.INV_SIZE:
		var it = Game.inventory[i]
		if it != null and it["base"] in ["sword", "round_shield"]:
			Game.equip_from_inventory(i)
	await secs(0.5)
	var wh: Actor = w.tutorial.whelp
	main.ui._next_hint()
	while main.ui.hint_panel.visible and main.ui.hint_id != "tut_fight":
		main.ui._next_hint()
	if wh:
		w.god_mode = true
		p.place_at(w.ground_point(wh.global_position + Vector3(-2.5, 0, -2.0)) + Vector3.UP * 0.1)
		w.veg.stream(p.global_position, 999, true)
		p.order_attack(wh)
		var dd := wh.global_position - p.global_position
		main.rig.want_yaw = atan2(-dd.x, -dd.z) + 0.6
		main.rig.yaw = main.rig.want_yaw
		main.rig.snap()
		wh.max_hp = 400.0
		wh.hp = 400.0
		await secs(2.3)
		await shot("04_first_fight")
	print("SHOTS DONE")
	main.safe_quit(0)
