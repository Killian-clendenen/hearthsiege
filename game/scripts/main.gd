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
var net: NetSession
var updater: Updater

func _ready() -> void:
	get_tree().auto_accept_quit = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	net = NetSession.new()
	net.name = "Net"
	net.main = self
	add_child(net)
	updater = Updater.new()
	updater.name = "Updater"
	add_child(updater)
	ui = GameUI.new()
	ui.updater = updater
	add_child(ui)
	updater.checked.connect(func(info): ui.show_update(info))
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
	# v0.12: back up the saves the first time a new version starts; tidy old versions
	Updater.first_launch_backup()
	if Updater.can_self_update():
		Updater.prune_old_versions()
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
	if net:
		net.leave()   # a client's hero is saved on the way out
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
	if not Game.test_mode and not Game.shot_mode and not args.has("no_update_check"):
		updater.check()   # in the background; the menu shows "Update to vX" if there is one

## Starts a new game on world `seed_` (-1 = keep the seed of the world shown on the title screen).
func start_new(seed_: int = -1, story := false) -> void:
	if net and NetSession.is_client():
		net.leave()
	mode = "play"
	ui.hide_title()
	var reuse := world != null and world.time_frozen and (seed_ < 0 or seed_ == Game.world_seed)
	if not reuse:
		Game.reset_run(story)
		if seed_ >= 0:
			Game.world_seed = seed_
		await build_world()
	else:
		Game.reset_run(story)
	Game.time_of_day = 8.5
	if not Game.shot_mode:
		Game.flags["ramp"] = true   # v0.7: a gentle first day (see Game.early_ramp)
	world.time_frozen = false
	world.player.global_position = world.ground_point(Layout.PLAYER_START)
	for e in get_tree().get_nodes_in_group("enemies"):
		e.ai_enabled = true
	for c in world.companions:
		c.ai_enabled = true
		c.global_position = world.ground_point(Layout.PLAYER_START + Vector3(randf_range(-2, 2), 0, 3))
	world.player.refresh_stats(true)
	if story:
		Game.flags["tut"] = {"step": -1}
		world.tutorial._place_waiting_companions()
		_enter_play()
		await play_story()
		return
	_enter_play()
	ui.notify("Welcome to Hearthvale. Speak with Lady Ilse Vey (the dark-haired woman by the big hall).", Color(1, 0.9, 0.6))
	ui.notify("Press Esc → Controls for help. B builds on your plot east of the square. Space jumps.", Color(0.85, 0.85, 0.8))
	ui.notify("World seed: %d (M opens the map)." % Game.world_seed, Color(0.75, 0.8, 0.9))

## v0.7: the story intro, then a calm daylight arrival at the north gate where Captain Hale
## greets the hero, then the tutorial chain. `skip_intro` jumps straight to the arrival.
func play_story(skip_intro := false) -> void:
	mode = "intro"
	ctrl.enabled = false
	world.god_mode = true
	if not skip_intro:
		var intro := IntroSequence.new()
		intro.world = world
		intro.rig = rig
		add_child(intro)
		intro.start()
		await intro.finished
	await arrival()

func arrival() -> void:
	mode = "intro"
	ctrl.enabled = false
	world.god_mode = true
	var p := world.player
	var start := world.ground_point(IntroSequence.arrival_start())
	world.teleport_party(start + Vector3.UP * 0.1)
	var dest := world.ground_point(Layout.VILLAGE + Vector3(2.0, 0, -31.0))
	var d := dest - start
	rig.manual = false
	rig.cinematic = false
	rig.target = p
	rig.want_yaw = atan2(-d.x, -d.z)
	rig.pitch = deg_to_rad(-28.0)
	rig.want_distance = 11.0
	rig.snap()
	ui.hud.visible = true
	ui.show_zone("Hearthvale")
	for e in get_tree().get_nodes_in_group("enemies"):
		e.ai_enabled = true
	p.face_yaw = atan2(d.x, d.z)
	p.order_move(dest)
	var t := 0.0
	while t < 16.0 and p.flat_dist(dest) > 2.5:
		await get_tree().process_frame
		t += get_process_delta_time()
		if t > 1.0 and p.velocity.length() < 0.05 and fmod(t, 1.0) < 0.05:
			p.order_move(dest)
	p.stop()
	var hale: Actor = world.npcs.get("hale")
	var tw := create_tween()
	tw.tween_property(rig, "pitch", deg_to_rad(-40.0), 1.2)
	rig.want_distance = 10.0
	if hale:
		hale.face_towards(p.global_position, true)
		hale.play("talk", 0.2, 1.0, true)
		p.face_towards(hale.global_position, true)
	ui.open_dialog("Captain Hale", "Easy, traveller - ah. You'll be the sellsword from the letters. Captain Hale, Hearthvale watch. You picked a fine morning for it: the road's been quiet since dawn, and the goblins keep to their hills while the sun's up.\n\nLady Ilse Vey will want to see you straight away. She's in the square, by the big house. Follow the golden light - and welcome to Hearthvale.",
		[["Thank you, Captain.", func(): ui.close_dialog()]])
	while ui.dialog_panel.visible:
		await get_tree().process_frame
	var tw2 := create_tween()
	tw2.tween_property(rig, "pitch", deg_to_rad(-48.0), 1.5)
	rig.want_distance = 14.0
	world.god_mode = false
	ctrl.enabled = true
	mode = "play"
	world.tutorial.begin()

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
	if net and NetSession.is_client():
		net.leave()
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
	if what.begins_with("host:"):
		var hp := what.split(":")
		await host_game(int(hp[1]), hp.size() > 2 and hp[2] == "load")
		return
	if what.begins_with("join:"):
		var jp := what.split(":")
		join_game(jp[1], int(jp[2]))
		return
	if what.begins_with("new:"):
		var parts := what.split(":")
		await start_new(int(parts[1]), parts.size() > 2 and parts[2] == "story")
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
	if NetSession.is_client():
		return   # the client's hero is saved by NetSession; the world belongs to the host
	autosave_t -= delta
	if autosave_t <= 0.0 and not world.in_combat and not world.player.dead:
		autosave_t = 180.0
		if Game.save_game():
			ui.notify("Autosaved.", Color(0.6, 0.8, 0.6))

# ================================================================== v0.11 co-op
## Hosts the saved game (or a new world when there is none / `use_save` is false) for 1-3 friends.
func host_game(port: int, use_save: bool) -> bool:
	if use_save and Game.has_save():
		if not await load_game():
			return false
	else:
		await start_new()
	var err := net.host(port)
	if err != OK:
		ui.notify("Could not host on port %d (error %d). Is another game using it?" % [port, err], Color(1, 0.5, 0.4))
		return false
	ui.notify("Hosting co-op on port %d. Friends choose Co-op > Join and type your IP (your Tailscale IP works from anywhere)." % port, Color(0.75, 0.9, 1.0))
	for ip in IP.get_local_addresses():
		if ip.count(".") == 3 and not ip.begins_with("127.") and not ip.begins_with("169.254"):
			ui.notify("Your address: %s" % ip, Color(0.75, 0.9, 1.0))
	return true

func join_game(ip: String, port: int) -> void:
	ui.hide_title()
	loading.visible = true
	loading.move_to_front()
	var err := net.join(ip, port)
	if err != OK:
		on_net_dropped("Could not start the connection (error %d)." % err)

## Called by NetSession once the host has said hello: build the host's world around our own hero.
func client_enter(seed_: int, tod: float, day_: int, house: Dictionary, at: Vector3) -> void:
	mode = "play"
	Game.reset_run()
	net.load_character()
	Game.world_seed = seed_
	await build_world()
	Game.time_of_day = tod
	Game.day = day_
	# the host runs the creatures; this side keeps only what the host sends
	for e in get_tree().get_nodes_in_group("enemies"):
		if not (e as Actor).net_mirror:
			e.queue_free()
	for e in get_tree().get_nodes_in_group("wild"):
		if not (e as Actor).net_mirror:
			e.queue_free()
	world.drop_recruits()
	for c in world.companions:
		(c as Actor).queue_free()
	world.companions.clear()
	for i in range(1, ui.party_frames.size()):
		ui.party_frames[i]["actor"] = null
		ui.party_frames[i]["panel"].visible = false
	world.party_changed.emit()
	if not house.is_empty():
		var lo: Array = house.get("lot_origin", [world.build.player_lot.origin.x, world.build.player_lot.origin.y, world.build.player_lot.origin.z])
		world.build.deserialize(house.get("house", []), world.build.player_lot.origin - Vector3(float(lo[0]), float(lo[1]), float(lo[2])))
		var hp_arr: Array = house.get("homesite_pieces", [])
		for i in mini(hp_arr.size(), world.build.homesite_lots.size()):
			world.build.deserialize(hp_arr[i], Vector3.ZERO, world.build.homesite_lots[i])
	world.player.refresh_stats(true)
	world.player.global_position = world.ground_point(at) + Vector3.UP * 0.1
	Game.respawn_point = world.ground_point(at)
	world.navs.update(world.player.global_position)
	world.veg.reset_stream()
	world.veg.stream(world.player.global_position, 999, true)
	world.time_frozen = false
	_enter_play()

func on_net_dropped(why: String) -> void:
	loading.visible = false
	if mode == "play" and world:
		await show_title()
	ui._open_coop(why)
	ui.notify(why, Color(1, 0.6, 0.5))
