extends Node
## Entry point: title screen, starting/continuing a game, world (re)building, autosave,
## plus the --test and --shot command line modes used for automated checks.

var world: World
var rig: CameraRig
var ctrl: PlayerController
var ui: GameUI
var loading: Control
var mode := "title"
var autosave_t := 180.0
var args := {}

func _ready() -> void:
	get_tree().auto_accept_quit = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	ui = GameUI.new()
	add_child(ui)
	ui.title_action.connect(_on_title_action)
	_make_loading()
	if args.has("test"):
		Game.test_mode = true
		var t = load("res://tests/test_main.gd").new()
		add_child(t)
		t.run(self)
		return
	if args.has("run"):
		Game.test_mode = true
		var rn = load(str(args["run"])).new()
		add_child(rn)
		rn.run(self, args)
		return
	if args.has("soak"):
		Game.test_mode = true
		var sk = load("res://tests/soak.gd").new()
		add_child(sk)
		sk.run(self, args)
		return
	if args.has("shot"):
		Game.shot_mode = true
		var s = load("res://tests/shots.gd").new()
		add_child(s)
		s.run(self, args.get("shotdir", "user://shots"))
		return
	if args.has("fps"):
		add_child(load("res://probe/fps.gd").new())
	if args.has("gfx"):
		Game.graphics = int(args["gfx"])
	if args.has("quit_after"):
		get_tree().create_timer(float(args["quit_after"])).timeout.connect(func(): safe_quit())
	await show_title()
	if args.has("play"):
		await start_new()

func _make_loading() -> void:
	loading = ColorRect.new()
	(loading as ColorRect).color = Color(0.04, 0.03, 0.025)
	loading.set_anchors_preset(Control.PRESET_FULL_RECT)
	var l := Label.new()
	l.text = "Loading the vale..."
	l.add_theme_font_override("font", Game.font("title"))
	l.add_theme_font_size_override("font_size", 40)
	l.add_theme_color_override("font_color", Color(1, 0.84, 0.52))
	l.set_anchors_preset(Control.PRESET_CENTER)
	l.position = Vector2(800 - 220, 420)
	loading.add_child(l)
	loading.visible = false
	ui.root.add_child(loading)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		safe_quit()

## Waits for background navmesh bakes to finish before freeing the world (freeing it mid-bake
## can crash on exit).
func wait_nav_idle() -> void:
	if world and is_instance_valid(world) and world.navs:
		world.navs.stopping = true
		var t := 0
		while world.navs.busy > 0 and t < 300:
			await get_tree().process_frame
			t += 1

func safe_quit(code: int = 0) -> void:
	await wait_nav_idle()
	get_tree().quit(code)

func _clear_world() -> void:
	await wait_nav_idle()
	if ui:
		ui.detach_world()
	if ctrl:
		ctrl.queue_free()
		ctrl = null
	if rig:
		rig.queue_free()
		rig = null
	if world:
		world.queue_free()
		world = null
	Game.world = null

## Builds a fresh world from the current Game state. `save_world` is the world part of a save.
func build_world(save_world: Dictionary = {}, quick: bool = false) -> void:
	loading.visible = true
	loading.move_to_front()
	await _clear_world()
	await get_tree().process_frame
	await get_tree().process_frame
	world = World.new()
	world.name = "World"
	add_child(world)
	world.build_world(quick)
	rig = CameraRig.new()
	add_child(rig)
	rig.target = world.player
	world.cam = rig
	ctrl = PlayerController.new()
	ctrl.world = world
	ctrl.rig = rig
	ctrl.ui = ui
	add_child(ctrl)
	ui.attach_world(world, ctrl)
	if not save_world.is_empty():
		world.apply_save_state(save_world)
	rig.snap()
	world.bake_navigation()
	await get_tree().process_frame
	loading.visible = false

func show_title() -> void:
	mode = "title"
	Game.reset_run()
	if args.has("seed"):
		Game.world_seed = int(args["seed"])
	elif not Layout.generated:
		Game.world_seed = randi_range(1000, 999999)
	Game.time_of_day = 17.4
	await build_world()
	world.time_frozen = true
	ui.hud.visible = false
	ctrl.enabled = false
	rig.cinematic = true
	rig.cine_center = Layout.VILLAGE + Vector3(10, 2, -2)
	rig.cine_radius = 46.0
	rig.cine_height = 20.0
	rig.cine_t = 1.2
	for c in world.companions:
		c.ai_enabled = false
	for e in get_tree().get_nodes_in_group("enemies"):
		e.ai_enabled = false
	world.player.global_position = world.ground_point(Layout.VILLAGE + Vector3(2, 0, 4))
	world.veg.stream(world.player.global_position, 999, true)
	ui.show_title(Game.has_save())
	Audio.set_music("title")

## Starts a new game on world `seed_` (-1 = keep the seed of the world shown on the title screen).
func start_new(seed_: int = -1) -> void:
	mode = "play"
	ui.hide_title()
	var reuse := world != null and world.time_frozen and (seed_ < 0 or seed_ == Game.world_seed)
	if not reuse:
		Game.reset_run()
		if seed_ >= 0:
			Game.world_seed = seed_
		await build_world()
	else:
		Game.reset_run()
	Game.time_of_day = 8.5
	world.time_frozen = false
	world.player.global_position = world.ground_point(Layout.PLAYER_START)
	for e in get_tree().get_nodes_in_group("enemies"):
		e.ai_enabled = true
	for c in world.companions:
		c.ai_enabled = true
		c.global_position = world.ground_point(Layout.PLAYER_START + Vector3(randf_range(-2, 2), 0, 3))
	_enter_play()
	ui.notify("Welcome to Hearthvale. Speak with Elder Maren (the hooded woman by the big house).", Color(1, 0.9, 0.6))
	ui.notify("Press Esc → Controls for help. B builds on your plot east of the square. Space jumps.", Color(0.85, 0.85, 0.8))
	ui.notify("World seed: %d (M opens the map)." % Game.world_seed, Color(0.75, 0.8, 0.9))

func _enter_play() -> void:
	mode = "play"
	rig.cinematic = false
	rig.target = world.player
	rig.snap()
	ctrl.enabled = true
	ui.hud.visible = true
	ui._refresh_all()
	world.zone = ""
	autosave_t = 180.0

func load_game() -> bool:
	var d := Game.read_save()
	if d.is_empty():
		ui.notify("No saved game found.", Color(1, 0.5, 0.4))
		return false
	ui.hide_title()
	Game.reset_run()
	var w := Game.apply_save(d)
	await build_world(w)
	world.time_frozen = false
	_enter_play()
	ui.notify("Game loaded. Day %d." % Game.day, Color(0.7, 1, 0.7))
	return true

func _on_title_action(what: String) -> void:
	if what.begins_with("new:"):
		await start_new(int(what.substr(4)))
		return
	match what:
		"quit":
			await safe_quit()
		"new":
			await start_new()
		"continue", "load":
			await load_game()
		"title":
			await show_title()

func _process(delta: float) -> void:
	if mode != "play" or world == null or Game.test_mode or Game.shot_mode:
		return
	autosave_t -= delta
	if autosave_t <= 0.0 and not world.in_combat and not world.player.dead:
		autosave_t = 180.0
		if Game.save_game():
			ui.notify("Autosaved.", Color(0.6, 0.8, 0.6))
