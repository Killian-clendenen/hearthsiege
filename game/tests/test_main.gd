extends Node
## Automated gameplay test. Run:  godot --headless res://main.tscn -- --test

var main
var world: World
var passed := 0
var failed := 0

func ok(cond: bool, what: String) -> void:
	if cond:
		passed += 1
		print("  PASS  ", what)
	else:
		failed += 1
		print("  FAIL  ", what)

func wait_until(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	return cond.call()

func run(m) -> void:
	main = m
	Game.save_path = "user://test_save.json"
	Engine.time_scale = 3.0
	print("== Hearthsiege automated test ==")
	Game.reset_run()
	await main.build_world({}, true)
	world = main.world
	world.time_frozen = true
	main.ui.hud.visible = true
	var p := world.player
	for c in world.companions:
		c.ai_enabled = false
	await get_tree().create_timer(0.5).timeout

	# ---- 1. combat kill
	print("[combat]")
	var start := world.ground_point(Vector3(20, 0, -40))
	p.global_position = start
	var wolf := world.make_enemy("wolf", start + Vector3(0, 0, -3), "test", false)
	var xp0 := float(Game.skills["melee"]["xp"])
	var lvl0 := int(Game.skills["melee"]["lvl"])
	p.order_attack(wolf)
	var killed: bool = await wait_until(func(): return wolf.dead or not is_instance_valid(wolf), 40.0)
	ok(killed, "hero kills a wolf in melee")
	ok(float(Game.skills["melee"]["xp"]) > xp0 or int(Game.skills["melee"]["lvl"]) > lvl0, "melee skill gained xp from fighting")
	ok(Game.kills >= 1, "kill counter increased")

	# ---- 2. loot pickup + equip
	print("[loot]")
	var it := Game.make_item("axe", 1, 1, 2)
	var drop := world.drop_item(p.global_position + Vector3(1.2, 0, 0.8), it)
	p.order_interact(drop)
	var picked: bool = await wait_until(func(): return Game.count_item("axe") > 0, 15.0)
	if not picked:
		print("    debug: dead=%s hp=%.0f pos=%s drop_valid=%s interact=%s" % [p.dead, p.hp, p.global_position, is_instance_valid(drop), p.interact_target])
	ok(picked, "hero walks to and picks up dropped loot")
	var idx := -1
	for i in Game.INV_SIZE:
		if Game.inventory[i] != null and Game.inventory[i]["base"] == "axe":
			idx = i
	ok(idx >= 0 and Game.equip_from_inventory(idx), "equip the looted axe")
	ok(Game.equipment["weapon"] != null and Game.equipment["weapon"]["base"] == "axe", "axe is in the weapon slot")
	ok(p.attach_r != null and p.attach_r.get_child_count() > 0, "weapon model attached to the hero's hand")
	var hp_before := Game.max_hp()
	Game.equipment["armor"] = Game.make_item("mail", 0)
	Game.equipment_changed.emit()
	ok(Game.armor() >= 10, "equipping mail raises armor")
	ok(p.model.find_child("Knight_Cape", true, false) != null and p.model.find_child("Knight_Cape", true, false).visible, "mail shows the cape on the character")
	var gold0 := Game.gold
	world.drop_gold(p.global_position, 25)
	var got_gold: bool = await wait_until(func(): return Game.gold >= gold0 + 25, 5.0)
	ok(got_gold, "gold is auto-collected")

	# ---- 3. skill levelling
	print("[skills]")
	var ml := int(Game.skills["combat_magic"]["lvl"])
	var leveled := [false]
	var cb := func(s, _l): if s == "combat_magic": leveled[0] = true
	Game.skill_level_up.connect(cb)
	Game.add_skill_xp("combat_magic", Game.xp_to_next(ml) + 1.0)
	ok(int(Game.skills["combat_magic"]["lvl"]) == ml + 1 and leveled[0], "combat magic levels up and emits signal")
	p.mana = p.max_mana
	var wolf2 := world.make_enemy("wolf", p.global_position + Vector3(0, 0, -8), "test2", false)
	var cmxp := float(Game.skills["combat_magic"]["xp"])
	ok(p.use_ability("fireball", wolf2, wolf2.global_position), "cast fireball")
	var burned: bool = await wait_until(func(): return float(Game.skills["combat_magic"]["xp"]) > cmxp, 6.0)
	ok(burned, "fireball hit grants combat magic xp")

	# ---- 4. quest completion
	print("[quests]")
	Game.start_quest("goblins")
	Game.start_quest("hearth")
	ok(Game.quest_state("goblins") == "active", "goblin quest started")
	var g0 := Game.gold
	for e in get_tree().get_nodes_in_group("enemies"):
		var a := e as Actor
		if not a.dead and (a.group_id == "camp" or a.group_id == "chief"):
			a.take_damage(99999.0, p, "melee")
	await get_tree().create_timer(0.5).timeout
	ok(Game.quest_progress("goblins", "camp_goblins") >= 6, "camp goblin counter reached 6")
	ok(Game.quest_state("goblins") == "done", "goblin quest completed")
	ok(Game.quest_state("warden") == "active", "follow-up quest unlocked")
	ok(Game.gold >= g0 + 150, "quest reward gold paid")

	# ---- 5. build placement validity
	print("[building]")
	var b := world.build
	var r1: Array = b.check(b.player_lot, "wall", {"i": 0, "j": 0, "side": 0, "level": 0})
	ok(not r1[0], "wall without foundation is rejected (%s)" % r1[1])
	var r2: Array = b.check(b.player_lot, "foundation", {"i": 9, "j": 0, "level": 0})
	ok(not r2[0], "foundation outside the plot is rejected (%s)" % r2[1])
	p.global_position = world.ground_point(Layout.PLOT_CENTER + Vector3(-16, 0, 14))
	var fails: Array = world.build_demo_house()
	if not fails.is_empty():
		print("    placement failures: ", fails)
	ok(fails.is_empty(), "full furnished house placed through normal rules")
	var r3: Array = b.check(b.player_lot, "door", {"i": 2, "j": 2, "side": 0, "level": 0})
	ok(not r3[0], "door in a plain wall is rejected (%s)" % r3[1])
	var r4: Array = b.check(b.player_lot, "roof", {"i": 6, "j": 6, "level": 0})
	ok(not r4[0], "floating roof is rejected (%s)" % r4[1])
	Game.wood = 0
	Game.stone = 0
	Game.gold = 0
	Game.resources_changed.emit()
	var r5: Array = b.check(b.player_lot, "foundation", {"i": 0, "j": 6, "level": 0})
	ok(not r5[0] and r5[1] == "Not enough materials", "placement blocked without materials")
	var lamp: BuildPiece = null
	var chest: BuildPiece = null
	var bed: BuildPiece = null
	var floor_p: BuildPiece = null
	for pc in b.player_lot.pieces.values():
		match pc.def_id:
			"lamp": lamp = pc
			"chest": chest = pc
			"bed": bed = pc
			"timber_floor": floor_p = pc
	ok(b.remove(lamp) == "" and Game.gold == 15, "removing a lamp refunds its cost")
	ok(b.remove(floor_p) != "", "can't remove a foundation that supports walls")
	ok(Game.quest_progress("hearth", "walls") >= 4 and Game.quest_progress("hearth", "roof") >= 2 and Game.quest_progress("hearth", "door") == 1, "hearth quest counts walls, roof and door")
	var door: BuildPiece = null
	for pc in b.player_lot.pieces.values():
		if pc.def_id == "door":
			door = pc
	door.interact(p)
	ok(door.door_open, "door opens")

	# ---- 6. chest storage
	print("[chest]")
	Game.add_item(Game.make_item("ring", 2, 1, 3))
	var ri := -1
	for i in Game.INV_SIZE:
		if Game.inventory[i] != null and Game.inventory[i]["base"] == "ring":
			ri = i
	ok(Game.chest_store(chest.data["items"], ri), "store a ring in the chest")
	ok(Game.count_item("ring") == 0 and chest.data["items"].any(func(x): return x != null and x["base"] == "ring"), "ring moved from pack to chest")
	ok(b.remove(chest) != "", "non-empty chest can't be removed")
	Game.add_item(Game.make_item("potion_health", 0, 2))
	var pi := -1
	for i in Game.INV_SIZE:
		if Game.inventory[i] != null and Game.inventory[i]["base"] == "potion_health":
			pi = i
	Game.chest_store(chest.data["items"], pi)
	var ci := -1
	for i in chest.data["items"].size():
		if chest.data["items"][i] != null and chest.data["items"][i]["base"] == "potion_health":
			ci = i
	ok(ci >= 0 and Game.chest_take(chest.data["items"], ci) and Game.count_item("potion_health") >= 2, "take potions back out of the chest")

	# ---- 7. bed: sleep to morning + respawn point
	print("[bed]")
	Game.time_of_day = 22.0
	var day0 := Game.day
	world.sleep_in_bed(bed)
	ok(Game.time_of_day < 8.0 and Game.day == day0 + 1, "sleeping at night skips to morning")
	ok(Game.has_bed_respawn and Game.respawn_point.distance_to(bed.global_position) < 4.0, "bed sets the respawn point")
	ok(Game.quest_state("hearth") == "done", "A Hearth of Your Own completed")

	# ---- 8. save / load round trip
	print("[save/load]")
	var n_pieces: int = b.player_lot.pieces.size()
	var gold_s := Game.gold
	var melee_s := int(Game.skills["melee"]["lvl"])
	var cm_s := int(Game.skills["combat_magic"]["lvl"])
	var weapon_s: String = Game.equipment["weapon"]["name"]
	ok(Game.save_game(), "save_game writes the file")
	Game.reset_run()
	ok(Game.gold != gold_s or Game.quest_state("goblins") == "inactive", "state reset before load")
	var d := Game.read_save()
	var wd := Game.apply_save(d)
	await main.build_world(wd, true)
	world = main.world
	b = world.build
	ok(b.player_lot.pieces.size() == n_pieces, "house restored (%d pieces)" % b.player_lot.pieces.size())
	var chest2: BuildPiece = null
	for pc in b.player_lot.pieces.values():
		if pc.def_id == "chest":
			chest2 = pc
	ok(chest2 != null and chest2.data["items"].any(func(x): return x != null and x["base"] == "ring"), "chest contents restored")
	ok(Game.gold == gold_s and int(Game.skills["combat_magic"]["lvl"]) == cm_s and int(Game.skills["melee"]["lvl"]) == melee_s, "gold and skills restored")
	ok(Game.equipment["weapon"] != null and Game.equipment["weapon"]["name"] == weapon_s, "equipment restored")
	ok(Game.quest_state("goblins") == "done" and Game.quest_state("hearth") == "done" and Game.quest_state("warden") == "active", "quest states restored")
	ok(Game.has_bed_respawn, "bed respawn restored")
	var camp_alive := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if (e as Actor).group_id == "camp":
			camp_alive += 1
	ok(camp_alive == 0, "cleared camp stays cleared")

	# ---- 9. UI flows: dialogue, shop, crafting
	print("[ui]")
	var ui = main.ui
	world.talk(world.npcs["tobin"])
	ok(ui.dialog_panel.visible, "talking to Tobin opens dialogue")
	ui.open_shop()
	ok(ui.windows["shop"].visible and ui.shop_stock.size() > 0, "shop opens with stock")
	Game.gold = 500
	var potions0 := Game.count_item("potion_health")
	ui._buy(0)
	ok(Game.count_item("potion_health") == potions0 + 1 and Game.gold < 500, "buy a potion from the shop")
	Game.wood = 50
	Game.stone = 50
	ok(ui.craft(ui.RECIPES[2]), "craft a shield at the bench")
	ui.close_window("shop")
	ui.close_window("inventory")

	# ---- 10. death + respawn at the bed
	print("[death]")
	var pl := world.player
	pl.take_damage(99999.0, null, "melee")
	ok(pl.dead, "hero can die")
	world.respawn()
	ok(not pl.dead and pl.global_position.distance_to(Game.respawn_point) < 4.0, "hero respawns at the bed")

	# ---- 11. boss fight mechanics
	print("[boss]")
	world.god_mode = true
	pl.global_position = world.ground_point(Vector3(0, 0, -280))
	for c in world.companions:
		c.ai_enabled = true
		c.global_position = world.ground_point(Vector3(1, 0, -278))
	var boss: Actor = world.boss
	ok(boss != null and not boss.dead, "Bone Warden exists in the throne room")
	pl.order_attack(boss)
	var engaged: bool = await wait_until(func(): return world.boss_active, 20.0)
	ok(engaged, "boss engages and shows boss bar")
	boss.take_damage(boss.hp - boss.max_hp * 0.6, pl, "melee")
	var summoned: bool = await wait_until(func(): return get_tree().get_nodes_in_group("enemies").any(func(e): return e.group_id == "boss_adds"), 10.0)
	ok(summoned, "boss summons skeletons below 66% health")
	boss.take_damage(99999.0, pl, "melee")
	await get_tree().create_timer(0.3).timeout
	ok(Game.quest_state("warden") == "done", "killing the Warden completes the final quest")
	world.god_mode = false

	print("== RESULT: %d passed, %d failed ==" % [passed, failed])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	Engine.time_scale = 1.0
	get_tree().quit(0 if failed == 0 else 1)
