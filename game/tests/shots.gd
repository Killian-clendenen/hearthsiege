extends Node
## Scripted screenshot tour (v0.2). Run with a real GPU/software Vulkan:
##   godot --rendering-driver vulkan res://main.tscn -- --shot --shotdir=/abs/path [--only=name,name]

var main
var dir := ""
var world: World
var only := []

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func secs(t: float) -> void:
	await get_tree().create_timer(t).timeout

func want(name_: String) -> bool:
	return only.is_empty() or name_ in only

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

## Teleport the party (streams vegetation/navmesh/spawners around the new spot).
## Camera behind the hero, looking towards a world point.
func camat(target: Vector3, pitch_deg: float, dist: float) -> void:
	var d := world.player.global_position - target
	cam(rad_to_deg(atan2(d.x, d.z)), pitch_deg, dist)

func go(at: Vector3, yaw: float = PI) -> void:
	var p := world.player
	p.stop()
	world.teleport_party(world.ground_point(at) + Vector3.UP * 0.1)
	p.face_yaw = yaw
	p.model.rotation.y = yaw
	world.spawners.tick()
	await frames(3)
	world.spawners.tick()

func clear_hostiles(r: float) -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.global_position.distance_to(world.player.global_position) < r:
			e.queue_free()

func freeze_ai(on: bool) -> void:
	for a in get_tree().get_nodes_in_group("actors"):
		if a != world.player:
			a.ai_enabled = not on

func run(m, d: String) -> void:
	main = m
	dir = d
	var o: String = m.args.get("only", "")
	if o != "":
		only = Array(o.split(","))
	DirAccess.make_dir_recursive_absolute(dir)
	Engine.max_physics_steps_per_frame = 24
	Engine.physics_jitter_fix = 0.0
	Game.graphics = 2
	Game.save_path = "user://shot_save.json"
	if not m.args.has("seed"):
		m.args["seed"] = "424242"
	await main.show_title()
	world = main.world
	world.apply_graphics()
	await secs(3.0)
	await frames(10)
	if want("01_title"):
		await shot("01_title")
	if want("02_new_game_seed"):
		main.ui._open_new_game()
		await frames(4)
		await shot("02_new_game_seed")
		main.ui.newgame_root.visible = false
	await main.start_new(Game.world_seed)
	world = main.world
	world.apply_graphics()
	main.ctrl.enabled = false
	Game.time_of_day = 10.0
	world.time_frozen = true
	world.god_mode = true
	var V := Layout.VILLAGE
	# ---- village start: no monsters anywhere near (Dad: "All the goblins and wolves were in the beginning village")
	await go(Layout.PLAYER_START, PI * 0.8)
	cam(150, -40, 34)
	await secs(2.5)
	await frames(10)
	if want("03_village_start_safe"):
		await shot("03_village_start_safe")
	# ---- generated map + minimap
	if want("04_generated_map"):
		main.ui.map_root.visible = true
		await frames(6)
		await shot("04_generated_map")
		main.ui.map_root.visible = false
	# ---- goblin village
	var gv := Layout.CAMP
	var gy := world.camp_gate_yaw
	await go(gv + Basis(Vector3.UP, gy) * Vector3(0, 0, 34), gy + PI)
	freeze_ai(true)
	cam(rad_to_deg(gy) , -50, 46)
	await secs(2.5)
	await frames(10)
	if want("05_goblin_village"):
		await shot("05_goblin_village")
	freeze_ai(false)
	# ---- creatures
	Game.time_of_day = 13.0
	world._update_daylight(0.0, true)
	var bc := Layout.poi("bearcave")
	if not bc.is_empty() and want("06_bear_cave"):
		await go(bc["pos"] + Vector3(0, 0, 0), PI)
		var yaw := PoiBuilder._face_road(bc["pos"])
		await go(bc["pos"] + Basis(Vector3.UP, yaw) * Vector3(0, 0, 16), yaw + PI)
		freeze_ai(true)
		cam(rad_to_deg(yaw), -38, 24)
		await secs(2.0)
		await frames(8)
		await shot("06_bear_cave")
		freeze_ai(false)
	var tc := Layout.poi("trolls")
	if not tc.is_empty() and want("07_troll_camp"):
		var yaw2 := PoiBuilder._face_road(tc["pos"])
		await go(tc["pos"] + Basis(Vector3.UP, yaw2) * Vector3(0, 0, 14), yaw2 + PI)
		freeze_ai(true)
		cam(rad_to_deg(yaw2), -36, 24)
		await secs(2.0)
		await frames(8)
		await shot("07_troll_camp")
		freeze_ai(false)
	var ww := Layout.poi("werewolves")
	if not ww.is_empty() and want("08_werewolves_night"):
		Game.time_of_day = 21.2
		world._update_daylight(0.0, true)
		await go(ww["pos"] + Vector3(0, 0, 15), PI)
		world.spawners.tick()
		await frames(3)
		freeze_ai(true)
		cam(0, -40, 24)
		await secs(2.0)
		await frames(8)
		await shot("08_werewolves_night")
		freeze_ai(false)
		Game.time_of_day = 13.0
		world._update_daylight(0.0, true)
		world.spawners.tick()
	# ---- hunting: deer and birds + their drops
	var deer := Layout.pois_of("deer")
	if not deer.is_empty() and want("09_hunting"):
		await go(deer[0]["pos"] + Vector3(0, 0, 14), PI)
		await secs(1.0)
		var animals := []
		var pp := world.player.global_position
		for k in 4:
			var ap := pp + Vector3(-5 + k * 3.4, 0, -6 - (k % 2) * 2.5)
			animals.append(world.make_enemy(["deer", "stag", "deer", "bird"][k], world.ground_point(ap), "shot", false, PI * 0.5 + k))
		freeze_ai(true)
		var first: Actor = animals[0]
		first.take_damage(9999, world.player, "ranged")
		cam(10, -42, 18)
		await secs(1.6)
		await frames(5)
		await shot("09_hunting")
		freeze_ai(false)
	# ---- foraging
	if want("10_foraging"):
		var best: ForageNode = null
		for f in world.forage:
			if f.kind == "berries" and Layout.biome_at(f.global_position.x, f.global_position.z) == Layout.Biome.FOREST:
				best = f
				break
		if best:
			await go(best.global_position + Vector3(1.6, 0, 1.6), PI * 1.25)
			cam(30, -40, 12)
			await secs(1.2)
			await frames(6)
			await shot("10_foraging")
	# ---- house with step-up door and back door
	var b := world.build
	Game.start_quest("goblins")
	Game.start_quest("hearth")
	Game.add_resources(600, 600)
	Game.add_gold(2000)
	var lot := b.player_lot
	await go(lot.origin + Vector3(14, 0, 24), PI)
	var fails := world.build_demo_house(2, 2, true, true)
	print("demo house failures: ", fails)
	b.place("garden", {"pos": lot.origin + Vector3(6.0, 0.02, 20.5), "yaw": 0.0})
	b.place("campfire", {"pos": lot.origin + Vector3(21.0, 0.02, 20.0), "yaw": 0.0})
	for p in lot.pieces.values():
		if p.def_id == "garden":
			p.data["crop"] = "pumpkin"
			p.data["planted"] = Game.play_time - 9999.0
			p.refresh_garden()
	Game.time_of_day = 16.8
	world._update_daylight(0.0, true)
	await go(lot.origin + Vector3(12, 0, 23.5), 0.0)
	cam(20, -30, 22)
	await secs(1.5)
	await frames(10)
	if want("11_house_front_steps"):
		await shot("11_house_front_steps")
	await go(lot.origin + Vector3(14, 0, 3.0), PI)
	cam(200, -34, 18)
	await secs(1.0)
	await frames(8)
	if want("12_house_back_door"):
		await shot("12_house_back_door")
	# ---- cooking UI at the hearth
	for it in [["raw_meat", 5], ["carrot", 3], ["turnip", 2], ["berries", 6], ["wheat", 2], ["apple", 3], ["herb", 6], ["mushroom", 4], ["pumpkin", 1], ["hide", 6], ["bone", 6], ["feather", 6], ["moonpetal", 2], ["hardwood", 3], ["gem", 2]]:
		Game.add_item(Game.make_item(it[0], 0, it[1]))
	Game.add_item(Game.make_item("hearty_stew", 0, 1))
	Game.add_item(Game.make_item("berry_tart", 0, 1))
	world.player.drink("hearty_stew")
	world.player.spell_cd.clear()
	world.player.drink("berry_tart")
	Game.time_of_day = 20.5
	world._update_daylight(0.0, true)
	await go(lot.origin + Vector3(8 + 6.0, 0, 8 + 4.6), PI * 1.25)
	cam(25, -58, 12)
	var fp: BuildPiece = null
	for p in lot.pieces.values():
		if p.def_id == "fireplace":
			fp = p
	main.ui.open_cooking(fp)
	await secs(1.0)
	await frames(6)
	if want("13_cooking_ui"):
		await shot("13_cooking_ui")
	main.ui.close_window("cooking")
	# ---- alchemy + skills
	main.ui.open_crafting(null)
	main.ui.craft_tab = "Alchemy"
	main.ui._refresh_crafting()
	Game.add_skill_xp("woodcutting", 300)
	Game.add_skill_xp("mining", 150)
	main.ui.open_window("character")
	await frames(8)
	if want("14_alchemy_skills"):
		await shot("14_alchemy_skills")
	main.ui.close_window("crafting")
	main.ui.close_window("character")
	# ---- v0.3: new furniture and decor inside the house, lit at night
	if want("19_home_decor"):
		var decor := ["wall_torch", "wall_torch", "candles", "rug_oval", "couch", "picture", "stool", "books", "keg", "bed_single"]
		for id in decor:
			var done := false
			for tries in 40:
				var pos := lot.origin + Vector3(8.6 + randf() * 10.8, 0, 8.6 + randf() * 6.8)
				pos.y = lot.origin.y
				var yaw: float = [0.0, PI * 0.5, PI, -PI * 0.5][randi() % 4]
				if b.check(lot, id, {"pos": pos, "yaw": yaw})[0]:
					b.place(id, {"pos": pos, "yaw": yaw})
					done = true
					break
			print("decor ", id, " placed=", done)
		Game.time_of_day = 21.5
		world._update_daylight(0.0, true)
		await go(lot.origin + Vector3(14.0, 0, 12.0), PI * 1.25)
		cam(25, -60, 15)
		await secs(1.5)
		await frames(8)
		await shot("19_home_decor")
	# ---- v0.3: quest board in the square
	if want("20_quest_board") and world.quest_board:
		Game.time_of_day = 10.5
		world._update_daylight(0.0, true)
		var qb: Node3D = world.quest_board
		var front := qb.global_position + qb.global_transform.basis.z * 3.2
		await go(front, qb.rotation.y + PI)
		cam(rad_to_deg(qb.rotation.y) + 30, -30, 11)
		Game.accept_bounty("b_wolves")
		Game.add_progress("b_wolves", "wolf", 2)
		await secs(1.0)
		world.open_quest_board()
		await frames(8)
		await shot("20_quest_board")
		main.ui.close_board()
	# ---- v0.4: smelter + forge in the yard, metal gear, a carried torch at dusk
	if want("21_forge_yard") or want("22_forge_ui"):
		var yard := world.ground_point(lot.origin + Vector3(lot.w * 4.0 + 5.0, 0, 8.0))
		b.place("smelter", {"pos": yard, "yaw": -PI * 0.5})
		b.place("forge", {"pos": world.ground_point(yard + Vector3(0.5, 0, 5.0)), "yaw": -PI * 0.5})
		b.place("torch_post", {"pos": world.ground_point(yard + Vector3(-2.5, 0, 2.5)), "yaw": 0.0})
		for it in [["iron_mail", 1], ["steel_helm", 1], ["iron_sword", 1], ["torch", 3], ["lantern", 1], ["everglow", 1],
				["copper_ore", 8], ["tin_ore", 4], ["iron_ore", 10], ["coal", 12], ["silver_ore", 4], ["bronze_ingot", 6], ["iron_ingot", 10], ["steel_ingot", 6], ["silver_ingot", 2], ["ruby", 1], ["sapphire", 1], ["bronze_pick", 1], ["iron_shovel", 1]]:
			Game.add_item(Game.make_item(it[0], 0, it[1]))
		for base in ["iron_mail", "steel_helm", "iron_sword"]:
			for i in Game.INV_SIZE:
				if Game.inventory[i] != null and Game.inventory[i]["base"] == base:
					Game.equip_from_inventory(i)
					break
		Game.equipment["shield"] = null
		Game.equipment_changed.emit()
		world.player.toggle_light("torch")
		Game.time_of_day = 19.4
		world._update_daylight(0.0, true)
		await go(yard + Vector3(-3.5, 0, 2.0), PI * 0.6)
		cam(250, -30, 13)
		await secs(1.5)
		await frames(8)
		if want("21_forge_yard"):
			await shot("21_forge_yard")
		var fpc: BuildPiece = null
		for pc in lot.pieces.values():
			if pc.def_id == "forge":
				fpc = pc
		main.ui.open_crafting(fpc)
		main.ui.craft_tab = "Armour"
		main.ui._refresh_crafting()
		await frames(6)
		if want("22_forge_ui"):
			await shot("22_forge_ui")
		main.ui.close_window("crafting")
		world.player.toggle_light("torch")
	# ---- v0.4: ore vein out in the wilds
	if want("23_ore_vein"):
		var vein: OreVein = null
		for v in world.ore_veins:
			if (v as OreVein).ore == "silver_ore":
				vein = v
		if vein == null and not world.ore_veins.is_empty():
			vein = world.ore_veins[0]
		if vein:
			Game.time_of_day = 11.0
			world._update_daylight(0.0, true)
			await go(vein.global_position + Vector3(4.0, 0, 3.0), PI * 1.3)
			clear_hostiles(40.0)
			freeze_ai(true)
			cam(53, -32, 11)
			await secs(1.5)
			await frames(8)
			await shot("23_ore_vein")
			freeze_ai(false)
	# ---- v0.4: a levelled homesite out in the wilds with a new cottage going up
	if want("24_homesite"):
		var hs := Vector3.INF
		for ring in [140.0, 170.0, 200.0, 230.0]:
			for k in 24:
				var a := k * TAU / 24.0
				var c := b.homesite_center(Layout.VILLAGE + Vector3(cos(a) * ring, 0, sin(a) * ring))
				c.y = Layout.height(c.x, c.z)
				if b.homesite_reason(c) == "":
					hs = c
					break
			if hs != Vector3.INF:
				break
		if hs != Vector3.INF:
			Game.time_of_day = 15.5
			world._update_daylight(0.0, true)
			await go(hs + Vector3(0, 0, 14), PI)
			var hl: BuildSystem.BuildLot = world.make_homesite(hs)
			await frames(4)
			for i in 3:
				for j in 2:
					b.place("foundation", {"i": 1 + i, "j": 1 + j, "level": 0}, hl)
			for i in 3:
				b.place("stone_wall" if i != 1 else "window_wall", {"i": 1 + i, "j": 1, "side": 0, "level": 0}, hl)
			for j in 2:
				b.place("wall", {"i": 1, "j": 1 + j, "side": 1, "level": 0}, hl)
			b.place("campfire", {"pos": world.ground_point(hs + Vector3(4.0, 0, 9.0)), "yaw": 0.0}, hl)
			b.place("torch_post", {"pos": world.ground_point(hs + Vector3(-6.0, 0, 9.0)), "yaw": 0.0}, hl)
			await go(hs + Vector3(2.0, 0, 13.0), PI)
			clear_hostiles(60.0)
			cam(20, -42, 34)
			await secs(2.0)
			await frames(10)
			await shot("24_homesite")
	# ---- v0.4: the Everglow Orb lights the woods at night
	if want("25_everglow_night"):
		Game.add_item(Game.make_item("everglow", 0, 1))
		world.player.toggle_light("everglow")
		Game.time_of_day = 23.0
		world._update_daylight(0.0, true)
		await go(Layout.VILLAGE + Vector3(70, 0, 60), PI)
		clear_hostiles(40.0)
		cam(30, -35, 14)
		await secs(1.5)
		await frames(8)
		await shot("25_everglow_night")
		world.player.toggle_light("everglow")
	# ---- v0.5: landmarks, interiors, secrets, raids, wandering threats, the party window
	var lm: Landmarks = world.landmarks
	if want("30_castle") and lm.sites.has("keep"):
		Game.time_of_day = 16.5
		world._update_daylight(0.0, true)
		var st: Dictionary = lm.sites["keep"]
		var od := Basis(Vector3.UP, float(st["yaw"])) * Vector3(0, 0, 1)
		var at: Vector3 = st["stand"] + od * 30.0
		await go(at, float(st["yaw"]) + PI)
		clear_hostiles(60.0)
		camat(st["poi"]["pos"], -34, 40)
		await secs(2.0)
		await frames(10)
		await shot("30_castle")
	if want("31_cemetery") and lm.sites.has("catacombs"):
		Game.time_of_day = 18.9
		world._update_daylight(0.0, true)
		var st2: Dictionary = lm.sites["catacombs"]
		var od2 := Basis(Vector3.UP, float(st2["yaw"])) * Vector3(0, 0, 1)
		await go(st2["stand"] + od2 * 14.0, float(st2["yaw"]) + PI)
		clear_hostiles(60.0)
		camat(st2["stand"], -30, 22)
		await secs(2.0)
		await frames(10)
		await shot("31_cemetery")
	if want("32_catacombs") or want("33_secret_room"):
		lm.enter("catacombs", false)
		await secs(1.0)
		world.spawners.tick()
		await go(lm.cell_pos("catacombs", 1.0, 6.2), 0.0)
		freeze_ai(true)
		cam(200, -52, 17)
		await secs(2.0)
		await frames(10)
		if want("32_catacombs"):
			await shot("32_catacombs")
		freeze_ai(false)
		clear_hostiles(200.0)
		lm.secret_walls["catacombs"].open()
		await secs(1.8)
		await go(lm.cell_pos("catacombs", 7.0, 9.2), 0.0)
		cam(180, -50, 13)
		await secs(1.5)
		await frames(10)
		if want("33_secret_room"):
			await shot("33_secret_room")
		lm.leave(false)
		await secs(0.5)
	if want("34_cave_captive"):
		lm.enter("cave", false)
		await secs(1.0)
		world.spawners.tick()
		await go(lm.cell_pos("cave", 6.0, 6.0), PI * 0.5)
		freeze_ai(true)
		cam(250, -45, 14)
		await secs(2.0)
		await frames(10)
		await shot("34_cave_captive")
		freeze_ai(false)
		lm.leave(false)
		await secs(0.5)
	if want("39_keep_throne"):
		lm.enter("keep", false)
		await secs(1.0)
		world.spawners.tick()
		await go(lm.cell_pos("keep", 1.0, 9.0), 0.0)
		freeze_ai(true)
		cam(190, -40, 16)
		await secs(2.0)
		await frames(10)
		await shot("39_keep_throne")
		freeze_ai(false)
		clear_hostiles(300.0)
		main.ui.hide_boss()
		lm.leave(false)
		await secs(0.5)
	# ---- v0.6 model comparison shots (same scene in v0.5 and v0.6)
	if want("41_village_people"):
		Game.time_of_day = 10.5
		world._update_daylight(0.0, true)
		var vp := Layout.VILLAGE + Vector3(2, 0, 14)
		await go(vp, PI)
		var fw := Vector3(0, 0, -1)
		var row := 0
		for key in ["tobin", "marta", "elder", "guard", "oswin"]:
			if world.npcs.has(key):
				var n: Actor = world.npcs[key]
				n.place_at(world.ground_point(vp + fw * 4.5 + Vector3(-4.0 + row * 2.0, 0, -(row % 2) * 0.8)))
				n.face_yaw = 0.0
				if n.model:
					n.model.rotation.y = 0.0
				row += 1
		for i in world.companions.size():
			var c: Actor = world.companions[i]
			c.place_at(world.ground_point(vp + Vector3(-1.6 + i * 3.2, 0, 0.6)))
		freeze_ai(true)
		camat(vp + fw * 3.0, -18, 9.5)
		await secs(1.5)
		await frames(10)
		await shot("41_village_people")
		freeze_ai(false)
	if want("40_lineup"):
		Game.time_of_day = 11.0
		world._update_daylight(0.0, true)
		var gdir := Vector3(Layout.GATES[0][1].x, 0, Layout.GATES[0][1].y).normalized()
		var lp := Layout.VILLAGE + gdir * (Layout.SAFE_R + 26.0)
		await go(lp, 0.0)
		clear_hostiles(60.0)
		var side := gdir.cross(Vector3.UP).normalized()
		var lineup := ["goblin", "orc_raider", "lizardman", "bandit", "cultist", "skeleton_warrior", "ogre", "giant"]
		var made := []
		for i in lineup.size():
			var at: Vector3 = lp + gdir * (9.0 + (4.0 if lineup[i] in ["ogre", "giant"] else 0.0)) + side * (-10.5 + i * 3.0)
			var e: Actor = world.make_enemy(lineup[i], world.ground_point(at), "shot", false)
			e.face_yaw = atan2(-gdir.x, -gdir.z)
			e.rotation.y = e.face_yaw
			made.append(e)
		freeze_ai(true)
		await frames(3)
		for e in made:
			(e as Actor).face_yaw = atan2(-gdir.x, -gdir.z)
			if (e as Actor).model:
				(e as Actor).model.rotation.y = atan2(-gdir.x, -gdir.z)
		camat(lp + gdir * 9.0, -14, 15)
		await secs(1.5)
		await frames(10)
		await shot("40_lineup")
		for e in made:
			if is_instance_valid(e):
				(e as Node).queue_free()
		freeze_ai(false)
	if want("35_party_window"):
		for it in [["greataxe", 2], ["crossbow", 1], ["mail", 1], ["helm", 1], ["potion_health", 0]]:
			Game.add_item(Game.make_item(it[0], it[1], 3 if it[0] == "potion_health" else 1))
		var bryn: Actor = world.companions[0]
		for base in ["greataxe", "crossbow", "mail", "helm"]:
			for i in Game.INV_SIZE:
				if Game.inventory[i] != null and Game.inventory[i]["base"] == base:
					Party.equip(bryn, i)
					break
		for i in Game.INV_SIZE:
			if Game.inventory[i] != null and Game.inventory[i]["base"] == "potion_health":
				Party.give(bryn, i)
				break
		Game.time_of_day = 11.0
		world._update_daylight(0.0, true)
		await go(Layout.VILLAGE + Vector3(4, 0, 12), PI)
		cam(30, -35, 12)
		main.ui.party_sel = 0
		main.ui.open_window("party")
		await secs(1.0)
		await frames(6)
		await shot("35_party_window")
		main.ui.close_window("party")
	if want("36_raid"):
		Game.time_of_day = 17.5
		world._update_daylight(0.0, true)
		var r: Dictionary = world.encounters.start_raid("orcs")
		var gate: Vector3 = Layout.VILLAGE + Vector3(Layout.GATES[0][1].x, 0, Layout.GATES[0][1].y) * 0.75
		await go(gate, 0.0)
		var kr := 0
		for a in r["actors"]:
			(a as Actor).place_at(world.ground_point(gate + Vector3(-6 + kr * 2.5, 0, -9 - (kr % 2) * 2.0)))
			(a as Actor).face_yaw = 0.0
			kr += 1
		freeze_ai(true)
		cam(160, -32, 16)
		await secs(2.0)
		await frames(10)
		await shot("36_raid")
		freeze_ai(false)
		for a in r["actors"]:
			if is_instance_valid(a):
				(a as Actor).queue_free()
		world.encounters.raid = {}
	if want("37_dragon") or want("38_giant"):
		Game.time_of_day = 12.0
		world._update_daylight(0.0, true)
		# stand on a road and put the monsters further along it, where no trees grow
		var ws := Vector3.INF
		var ahead := Vector3.INF
		for rd in Layout.roads:
			var pts: PackedVector2Array = rd["pts"]
			for ip in range(pts.size()):
				var q := Vector3(pts[ip].x, 0, pts[ip].y)
				if Layout.v2(q).distance_to(Layout.v2(Layout.VILLAGE)) > 150 and Layout.biome_at(q.x, q.z) == 0:
					for jp in range(ip + 1, pts.size()):
						if pts[jp].distance_to(pts[ip]) > 14.0:
							ws = q
							ahead = Vector3(pts[jp].x, 0, pts[jp].y)
							break
				if ws != Vector3.INF:
					break
			if ws != Vector3.INF:
				break
		if ws == Vector3.INF:
			ws = Layout.VILLAGE + Vector3(150, 0, 0)
			ahead = ws + Vector3(0, 0, 14)
		await go(ws, 0.0)
		clear_hostiles(80.0)
		var fwd := (ahead - ws).normalized()
		if want("37_dragon"):
			var ed: Dictionary = world.encounters.spawn("dragon", world.ground_point(ahead))
			freeze_ai(true)
			camat(ahead, -24, 20)
			await secs(2.0)
			await frames(10)
			await shot("37_dragon")
			for a in ed.get("actors", []):
				(a as Node).queue_free()
			freeze_ai(false)
		if want("38_giant"):
			var e2: Dictionary = world.encounters.spawn("giant", world.ground_point(ahead))
			var e3: Dictionary = world.encounters.spawn("ogres", world.ground_point(ahead - fwd * 5.0 + fwd.cross(Vector3.UP) * 4.0))
			freeze_ai(true)
			camat(ahead, -24, 18)
			await secs(2.0)
			await frames(10)
			await shot("38_giant")
			for a in e2.get("actors", []) + e3.get("actors", []):
				(a as Node).queue_free()
			freeze_ai(false)
	# ---- crypt: stairs down + back up
	Game.time_of_day = 12.0
	world._update_daylight(0.0, true)
	var outside := Layout.crypt_outside()
	await go(outside + Basis(Vector3.UP, Layout.crypt_yaw(0.0)) * Vector3(0, 0, 4), Layout.crypt_yaw(PI))
	cam(rad_to_deg(Layout.crypt_yaw(0.0)) + 25, -42, 26)
	await secs(2.0)
	await frames(8)
	if want("15_crypt_stairs"):
		await shot("15_crypt_stairs")
	await go(Layout.cw(0, -44, Layout.crypt_floor), Layout.crypt_yaw(PI))
	freeze_ai(true)
	cam(rad_to_deg(Layout.crypt_yaw(0.0)) + 20, -55, 20)
	await secs(2.5)
	await frames(10)
	if want("16_crypt_containers"):
		await shot("16_crypt_containers")
	freeze_ai(false)
	# ---- boss down -> exit portal
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.global_position.distance_to(world.player.global_position) < 40 and not e.is_boss:
			e.queue_free()
	await go(Layout.cw(0, -84, Layout.crypt_floor), Layout.crypt_yaw(PI))
	await secs(0.5)
	if world.boss:
		world.boss.take_damage(999999, world.player, "melee")
	await secs(4.5)
	cam(rad_to_deg(Layout.crypt_yaw(0.0)) + 15, -45, 16)
	await frames(10)
	if want("17_crypt_exit_portal"):
		await shot("17_crypt_exit_portal")
	# ---- combat vista in the woods
	Game.time_of_day = 15.0
	world._update_daylight(0.0, true)
	var den := Layout.pois_of("wolfden")
	if not den.is_empty() and want("18_combat"):
		await go(den[0]["pos"] + Vector3(0, 0, 12), PI)
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.global_position.distance_to(world.player.global_position) < 30:
				e.target = world.player
				e.ai_state = "chase"
		cam(25, -42, 16)
		await secs(2.5)
		await frames(5)
		await shot("18_combat")
	print("SHOTS DONE")
	main.safe_quit()
