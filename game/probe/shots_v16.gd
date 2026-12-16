extends Node
## v0.13.0 screenshots (A Tale of Vael): title, intro cards, Lady Ilse Vey, a Seck-tainted wolf,
## the courier, a lore book, the journal and codex, four companions.
## Run: godot res://main.tscn -- --run=res://probe/shots_v16.gd --shotdir=/abs/path [--only=intro|world]

var main
var w: World
var dir := ""
var cam: Camera3D
var only := ""

func secs(t: float) -> void:
	await get_tree().create_timer(t).timeout

func shot(name_: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir.path_join(name_ + ".png"))
	print("SHOT ", dir.path_join(name_ + ".png"))

func look(from: Vector3, at: Vector3) -> void:
	main.rig.manual = true
	cam.global_position = from
	cam.look_at(at)

func run(m, args: Dictionary) -> void:
	main = m
	dir = str(args.get("shotdir", "/tmp/shots_v16"))
	only = str(args.get("only", ""))
	DirAccess.make_dir_recursive_absolute(dir)
	Engine.max_physics_steps_per_frame = 24
	Game.graphics = 2
	Game.hints_enabled = false
	Game.save_path = "user://shot_save.json"
	main.args["seed"] = "424242"
	await main.show_title()
	main.world.apply_graphics()
	if only == "" or only == "intro":
		await secs(2.5)
		await shot("00_title")
		main.start_new(Game.world_seed, true)
		var intro: IntroSequence = null
		for i in 600:
			await get_tree().process_frame
			for c in main.get_children():
				if c is IntroSequence:
					intro = c
			if intro:
				break
		main.world.apply_graphics()
		await secs(4.5)
		await shot("01_intro_kingdom")
		intro._next()
		await secs(4.5)
		await shot("02_intro_seck_war")
		intro._next()
		await secs(4.5)
		await shot("03_intro_fracture")
		get_tree().quit()
		return
	await main.start_new(Game.world_seed)
	w = main.world
	w.apply_graphics()
	Game.time_of_day = 16.5
	w.time_frozen = true
	w.god_mode = true
	main.ctrl.enabled = false
	cam = main.rig.cam
	var st: Story = w.story
	Game.start_quest("goblins")
	await secs(1.5)
	# Lady Ilse Vey with the Act I hint
	var ilse: Actor = w.npcs["elder"]
	w.teleport_party(w.ground_point(ilse.global_position + Vector3(0, 0, 3.2)))
	await secs(1.5)
	w.player.face_towards(ilse.global_position, true)
	main.rig.manual = false
	await secs(0.6)
	var d := (w.player.global_position - ilse.global_position)
	d.y = 0
	d = d.normalized()
	var rt := Vector3(d.z, 0, -d.x)
	look(ilse.global_position + d * 4.6 + rt * 2.0 + Vector3(0, 2.2, 0), ilse.global_position + Vector3(0, 1.3, 0))
	w.talk(ilse)
	await secs(1.0)
	await shot("04_lady_ilse_vey")
	w.ui.close_dialog()
	# the sheep remains and the tainted pack (dusk for the glow)
	Game.time_of_day = 17.8
	var pas: Vector3 = st.spots["pasture"]
	w.teleport_party(w.ground_point(pas + Vector3(4, 0, 4)))
	await secs(2.0)
	st.remains.interact(w.player)
	w.ui.close_dialog()
	await secs(0.5)
	st.set_process(false)
	st.beacon.visible = false
	var tw: Actor = st.tainted[0]
	for t in st.tainted:
		(t as Actor).ai_enabled = false
	var spot := w.ground_point(pas + Vector3(8, 0, -2))
	tw.place_at(spot + Vector3.UP * 0.1)
	tw.face_yaw = PI * 0.25
	(st.tainted[3] as Actor).place_at(w.ground_point(spot + Vector3(-4.5, 0, -3)) + Vector3.UP * 0.1)
	(st.tainted[1] as Actor).place_at(w.ground_point(spot + Vector3(3.5, 0, -2.5)) + Vector3.UP * 0.1)
	await secs(1.5)
	look(spot + Vector3(6.0, 4.6, 7.5), spot + Vector3(-0.5, 0.6, -1.5))
	await secs(0.6)
	await shot("05_seck_tainted_beasts")
	look(tw.global_position + Vector3(2.4, 2.1, 2.8), tw.global_position + Vector3(0, 0.6, 0))
	await secs(0.4)
	await shot("06_seck_tainted_wolf")
	for t in st.tainted.duplicate():
		(t as Actor).take_damage(99999.0, w.player)
	await secs(0.5)
	# the courier on the old eastern road
	Game.time_of_day = 11.0
	var cp: Vector3 = st.courier.global_position
	w.teleport_party(w.ground_point(cp + Vector3(5, 0, 5)))
	await secs(2.0)
	st.beacon.visible = false
	look(cp + Vector3(3.2, 3.4, 3.2), cp + Vector3(0, 0.2, 0))
	await secs(0.5)
	await shot("07_dead_courier")
	st.courier.interact(w.player)
	await secs(0.6)
	await shot("08_circle_letter")
	w.ui.close_lore()
	# a lore book on its reading table, then open
	var bk: Node3D = st.books["charter"]
	w.teleport_party(w.ground_point(bk.global_position + Vector3(2.5, 0, 2.5)))
	await secs(2.0)
	var bd := Layout.VILLAGE - bk.global_position
	bd.y = 0
	bd = bd.normalized()
	look(bk.global_position + bd * 3.0 + Vector3(0.6, 1.9, 0), bk.global_position + Vector3(0, 0.8, 0))
	await secs(0.5)
	await shot("09_lore_book_table")
	bk.interact(w.player)
	await secs(0.6)
	await shot("10_lore_book_open")
	w.ui.close_lore()
	for id in ["eira", "fracture", "meister"]:
		Lore.mark_found(id)
	# the journal: Act I and the codex
	main.rig.manual = false
	w.ui.open_window("quests")
	w.ui.quest_sel = "act1"
	w.ui._refresh_quests()
	await secs(0.6)
	await shot("11_journal_act1")
	w.ui.quest_sel = "__codex"
	w.ui._refresh_quest_detail()
	await secs(0.4)
	await shot("12_journal_codex")
	w.ui.toggle_window("quests")
	# four companions
	w.recruit(w.recruits["Garran"])
	w.recruit(w.recruits["Snikket"])
	w.teleport_party(w.ground_point(Layout.VILLAGE + Vector3(2, 0, 14)))
	w.player.face_yaw = 0.0
	await secs(2.5)
	var pp := w.player.global_position
	look(pp + Vector3(0, 3.2, 7.5), pp + Vector3(0, 1.0, -1.5))
	await secs(0.5)
	await shot("13_four_companions")
	get_tree().quit()
