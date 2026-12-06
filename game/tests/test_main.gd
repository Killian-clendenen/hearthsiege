extends Node
## Automated gameplay test (v0.2). Run:  godot --headless res://main.tscn -- --test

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

func secs(t: float) -> void:
	await get_tree().create_timer(t).timeout

func go(at: Vector3) -> void:
	world.player.stop()
	world.teleport_party(world.ground_point(at) + Vector3.UP * 0.1)
	world.spawners.tick()
	await get_tree().physics_frame
	world.spawners.tick()

func nav_ready_here() -> bool:
	return await wait_until(func(): return world.navs.is_ready_at(world.player.global_position), 30.0)

## A spot in the wilds, on a road, far from the village and from every point of interest.
func wild_spot() -> Vector3:
	for rd in Layout.roads:
		for pt in (rd["pts"] as PackedVector2Array):
			var p := Vector3(pt.x, 0, pt.y)
			if Layout.VILLAGE.distance_to(Vector3(p.x, Layout.VILLAGE.y, p.z)) < Layout.SAFE_R + 30.0:
				continue
			var clear := true
			for q in Layout.pois:
				if Vector2(q["pos"].x - p.x, q["pos"].z - p.z).length() < float(q["r"]) + 45.0:
					clear = false
					break
			if clear:
				return p
	return Layout.VILLAGE + Vector3(Layout.SAFE_R + 40.0, 0, 0)

func hostiles_in_village() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		var a := e as Actor
		if not a.dead and a.team == Actor.Team.ENEMY and Layout.in_safe(a.global_position, 0.0):
			n += 1
	return n

func run(m) -> void:
	main = m
	Game.save_path = "user://test_save.json"
	Engine.time_scale = 3.0
	print("== Hearthsiege %s automated test ==" % Game.VERSION)
	Game.reset_run()
	Game.world_seed = 777
	await main.build_world({}, true)
	world = main.world
	world.time_frozen = true
	Game.time_of_day = 10.0
	main.ui.hud.visible = true
	var p := world.player
	for c in world.companions:
		c.ai_enabled = false
	await secs(0.5)

	# ---- 0. world generation
	print("[worldgen]")
	ok(Layout.X_MAX - Layout.X_MIN >= 800.0, "overworld is 800 m across (v0.1 was ~240 m)")
	var pois_a := []
	for q in Layout.pois:
		pois_a.append([q["id"], q["pos"].round()])
	var v_a := Layout.VILLAGE
	Layout.generate(778)
	var v_b := Layout.VILLAGE
	var moved := false
	for q in Layout.pois:
		if q["id"] == "goblins" and pois_a.any(func(x): return x[0] == "goblins" and x[1] != q["pos"].round()):
			moved = true
	Layout.generate(777)
	var same := true
	for i in Layout.pois.size():
		if i >= pois_a.size() or Layout.pois[i]["id"] != pois_a[i][0] or Layout.pois[i]["pos"].round() != pois_a[i][1]:
			same = false
	ok(same and Layout.VILLAGE == v_a, "same seed -> same world")
	ok(moved or v_b != v_a, "different seed -> different layout")
	var need := ["village", "plot", "goblins", "bearcave", "trolls", "werewolves", "crypt", "lake"]
	ok(need.all(func(k): return not Layout.poi(k).is_empty()), "all key places generated: " + ", ".join(need))
	ok(Layout.pois_of("wolfden").size() >= 2 and Layout.pois_of("deer").size() >= 3 and Layout.pois_of("birds").size() >= 3, "wolf dens, deer meadows and bird spots generated")
	var bad := []
	for q in Layout.pois:
		if q["kind"] in ["goblins", "bearcave", "trolls", "werewolves", "wolfden", "d_wolves", "d_goblins", "d_bear", "d_troll", "crypt"]:
			if Vector2(q["pos"].x - Layout.VILLAGE.x, q["pos"].z - Layout.VILLAGE.z).length() < Layout.SAFE_R + float(q["r"]) + 20.0:
				bad.append(q["id"])
	ok(bad.is_empty(), "every danger is well outside the village safe zone %s" % str(bad))
	var gd := Vector2(Layout.CAMP.x - Layout.VILLAGE.x, Layout.CAMP.z - Layout.VILLAGE.z).length()
	ok(gd > 150.0, "goblin village is its own place, %d m from Hearthvale" % int(gd))
	ok(Layout.road_dist(Layout.CAMP.x, Layout.CAMP.z) < 40.0 and Layout.road_dist(Layout.CRYPT.x, Layout.CRYPT.z) < 40.0, "roads lead to the goblin village and the crypt")
	ok(world.veg.trees.size() > 2000 and world.forage.size() > 100, "forests (%d trees) and forage (%d plants) placed" % [world.veg.trees.size(), world.forage.size()])

	# ---- 1. safe village (Dad: "All the goblins and wolves were in the beginning village")
	print("[safe village]")
	ok(hostiles_in_village() == 0, "no hostiles in the village at start")
	var homes_bad := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if Layout.in_safe((e as Actor).home, 0.0):
			homes_bad += 1
	ok(homes_bad == 0, "no creature has its home inside the village (v0.1 bug: home was the origin)")
	for c in world.companions:
		c.ai_enabled = true
	Engine.time_scale = 8.0
	var worst := 0
	var t := 0.0
	while t < 25.0:
		worst = max(worst, hostiles_in_village())
		await secs(0.5)
		t += 0.5
	Engine.time_scale = 3.0
	ok(worst == 0, "still no hostiles in the village after ~3 minutes of game time")
	# lure test: a wolf chasing the hero turns back at the village edge
	var edge_dir := (wild_spot() - Layout.VILLAGE)
	edge_dir.y = 0
	edge_dir = edge_dir.normalized()
	var wolf_l := world.make_enemy("wolf", Layout.VILLAGE + edge_dir * (Layout.SAFE_R + 18.0), "lure", false, 0.0, Layout.VILLAGE + edge_dir * (Layout.SAFE_R + 30.0), 20.0)
	await go(Layout.VILLAGE + edge_dir * (Layout.SAFE_R - 12.0))
	wolf_l.target = p
	wolf_l.ai_state = "chase"
	var closest := 1e9
	t = 0.0
	while t < 6.0:
		closest = min(closest, Vector2(wolf_l.global_position.x - Layout.VILLAGE.x, wolf_l.global_position.z - Layout.VILLAGE.z).length())
		await secs(0.1)
		t += 0.1
	ok(closest > Layout.SAFE_R - 4.0, "a chasing wolf turns back at the village edge (closest %.0f m, safe radius %.0f)" % [closest, Layout.SAFE_R])
	wolf_l.queue_free()
	for c in world.companions:
		c.ai_enabled = false

	# ---- 2. combat + loot
	print("[combat]")
	var start := wild_spot()
	await go(start)
	var wolf := world.make_enemy("wolf", world.player.global_position + Vector3(0, 0, -3), "test", false)
	var xp0 := float(Game.skills["melee"]["xp"])
	var lvl0 := int(Game.skills["melee"]["lvl"])
	p.order_attack(wolf)
	var killed: bool = await wait_until(func(): return wolf.dead or not is_instance_valid(wolf), 40.0)
	ok(killed, "hero kills a wolf in melee")
	ok(float(Game.skills["melee"]["xp"]) > xp0 or int(Game.skills["melee"]["lvl"]) > lvl0, "melee skill gained xp from fighting")
	var it := Game.make_item("axe", 1, 1, 2)
	var drop := world.drop_item(p.global_position + Vector3(1.2, 0, 0.8), it)
	p.order_interact(drop)
	var picked: bool = await wait_until(func(): return Game.count_item("axe") > 0, 15.0)
	ok(picked, "hero walks to and picks up dropped loot")
	var idx := -1
	for i in Game.INV_SIZE:
		if Game.inventory[i] != null and Game.inventory[i]["base"] == "axe":
			idx = i
	ok(idx >= 0 and Game.equip_from_inventory(idx), "equip the looted axe")
	var gold0 := Game.gold
	world.drop_gold(p.global_position, 25)
	ok(await wait_until(func(): return Game.gold >= gold0 + 25, 5.0), "gold is auto-collected")

	# ---- 3. jump
	print("[jump]")
	await go(start)
	await secs(0.4)
	var y0 := p.global_position.y
	var peak := [y0]
	p.jump()
	t = 0.0
	while t < 1.2:
		peak[0] = max(peak[0], p.global_position.y)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	ok(peak[0] - y0 > 0.8, "Space jump lifts the hero (%.2f m)" % (peak[0] - y0))
	ok(abs(p.global_position.y - y0) < 0.3 and p.is_on_floor(), "hero lands again")

	# ---- 4. hunting
	print("[hunting]")
	var deer := world.make_enemy("deer", p.global_position + Vector3(0, 0, -9), "test", false)
	await secs(0.3)
	var d0 := deer.global_position.distance_to(p.global_position)
	p.order_move(deer.global_position)
	await secs(1.6)
	ok(deer.global_position.distance_to(p.global_position) > d0 - 1.0 or deer.flee_t > 0.0, "deer bolts when the hero approaches")
	var bird := world.make_enemy("bird", p.global_position + Vector3(4, 0, 2), "test", false)
	await secs(0.2)
	p.order_move(bird.global_position)
	var flew: bool = await wait_until(func(): return not is_instance_valid(bird) or bird.flying, 6.0)
	ok(flew, "bird takes off when approached")
	p.stop()
	var stag := world.make_enemy("stag", p.global_position + Vector3(2, 0, -2), "test", false)
	stag.take_damage(99999.0, p, "ranged")
	await secs(0.3)
	var mats := {}
	for l in get_tree().get_nodes_in_group("loot"):
		if l is LootDrop and (l as LootDrop).item.size() > 0 and l.global_position.distance_to(stag.global_position) < 4.0:
			mats[(l as LootDrop).item["base"]] = true
	ok(mats.has("raw_meat") and mats.has("hide"), "a stag drops meat and leather (%s)" % str(mats.keys()))
	var bird2 := world.make_enemy("bird", p.global_position + Vector3(-3, 0, 2), "test", false)
	bird2.take_damage(99999.0, p, "ranged")
	await secs(0.3)
	var feathers := false
	for l in get_tree().get_nodes_in_group("loot"):
		if l is LootDrop and (l as LootDrop).item.get("base", "") == "feather":
			feathers = true
	ok(feathers, "birds drop feathers")
	var bear := world.make_enemy("bear", p.global_position + Vector3(6, 0, 0), "test", false)
	bear.take_damage(99999.0, p, "melee")
	await secs(0.3)
	var bones := false
	for l in get_tree().get_nodes_in_group("loot"):
		if l is LootDrop and (l as LootDrop).item.get("base", "") == "bone" and l.global_position.distance_to(bear.global_position) < 4.0:
			bones = true
	ok(bones, "bears drop bone (plus meat and leather)")
	for l in get_tree().get_nodes_in_group("loot"):
		l.queue_free()

	# ---- 5. trolls regenerate unless burned, werewolves come out at night
	print("[creatures]")
	var troll := world.make_enemy("troll", p.global_position + Vector3(0, 0, -14), "test", false)
	troll.ai_enabled = false
	troll.take_damage(150.0, p, "melee")
	var hp_a := troll.hp
	await secs(1.0)
	ok(troll.hp > hp_a, "troll regenerates (%.0f -> %.0f)" % [hp_a, troll.hp])
	troll.take_damage(40.0, p, "fire")
	var hp_b := troll.hp
	await secs(1.0)
	ok(troll.hp <= hp_b + 0.01 and troll.burn_t > 0.0, "fire stops troll regeneration")
	troll.queue_free()
	var ww: Dictionary = Layout.poi("werewolves")
	await go(ww["pos"] + Vector3(0, 0, 25))
	Game.time_of_day = 12.0
	world.spawners.tick()
	var sw: Dictionary = world.spawners.by_id["werewolves"]
	await secs(0.2)
	ok(sw["actors"].size() > 0 and sw["actors"].all(func(a): return a.enemy_type == "hermit"), "Moonfell Hollow has hermits by day")
	Game.time_of_day = 21.0
	world.spawners.tick()
	await secs(0.2)
	ok(sw["actors"].size() > 0 and sw["actors"].all(func(a): return a.enemy_type == "werewolf"), "they turn into werewolves at night")
	Game.time_of_day = 10.0
	world.spawners.tick()
	await secs(0.2)

	# ---- 6. respawn
	print("[respawn]")
	var den: Dictionary = Layout.pois_of("wolfden")[0]
	await go(den["pos"] + Vector3(0, 0, 30))
	world.god_mode = true
	var sd: Dictionary = world.spawners.by_id[den["id"]]
	var n_full: int = sd["actors"].size()
	ok(n_full >= 3, "wolf den populated (%d wolves) when the hero comes near" % n_full)
	var hm: Vector3 = sd["actors"][0].home
	ok(Vector2(hm.x - den["pos"].x, hm.z - den["pos"].z).length() < 20.0, "wolves live at their den in the woods")
	for a in sd["actors"].duplicate():
		a.take_damage(99999.0, p, "melee")
	await secs(0.3)
	world.spawners.tick()
	ok(sd["actors"].size() == 0, "den cleared")
	await go(den["pos"] + Vector3(0, 0, 100))
	world.spawners.tick()
	ok(sd["actors"].size() == 0, "no instant respawn")
	Game.play_time += 400.0
	world.spawners.tick()
	ok(sd["actors"].size() == n_full, "wolves respawn after a while when the hero is away (%d)" % sd["actors"].size())
	world.god_mode = false
	for l in get_tree().get_nodes_in_group("loot"):
		l.queue_free()

	# ---- 7. woodcutting + mining level up and yield more
	print("[gathering skills]")
	await go(start)
	var trees := []
	for n in world.grid_near(p.global_position, 120.0):
		if n is ResourceNode and (n as ResourceNode).kind == "tree" and not (n as ResourceNode).species.begins_with("dead"):
			trees.append(n)
	ok(trees.size() >= 2, "trees to chop near the road")
	if trees.size() >= 2:
		Game.skills["woodcutting"] = {"lvl": 1, "xp": 0.0}
		var w0 := Game.wood
		var t1: ResourceNode = trees[0]
		while is_instance_valid(t1) and t1.hp > 0:
			t1.hit(p)
		var gain1 := Game.wood - w0
		ok(float(Game.skills["woodcutting"]["xp"]) > 0.0 or int(Game.skills["woodcutting"]["lvl"]) > 1, "chopping raises Woodcutting")
		Game.skills["woodcutting"] = {"lvl": 15, "xp": 0.0}
		var w1 := Game.wood
		var t2: ResourceNode = trees[1]
		while is_instance_valid(t2) and t2.hp > 0:
			t2.hit(p)
		var gain2 := Game.wood - w1
		ok(gain2 > gain1, "higher Woodcutting yields more wood (%d -> %d)" % [gain1, gain2])
		ok(ResourceNode.swing_time("woodcutting") < 1.0, "and swings faster (%.2fs)" % ResourceNode.swing_time("woodcutting"))
	var rocks := []
	for n in world.grid_near(p.global_position, 200.0):
		if n is ResourceNode and (n as ResourceNode).kind == "rock":
			rocks.append(n)
	if rocks.size() > 0:
		var s0 := Game.stone
		var r1: ResourceNode = rocks[0]
		while is_instance_valid(r1) and r1.hp > 0:
			r1.hit(p)
		ok(Game.stone > s0 and float(Game.skills["mining"]["xp"]) > 0.0, "mining gives stone and Mining xp")

	# ---- 8. foraging + cooking + buffs + alchemy
	print("[forage/cook]")
	var fnode: ForageNode = null
	for f in world.forage:
		if f.kind == "berries":
			fnode = f
			break
	if fnode:
		await go(fnode.global_position + Vector3(1.5, 0, 0))
		var b0 := Game.count_item("berries")
		var got := fnode.pick(p)
		ok(got == "berries" and Game.count_item("berries") > b0, "pick berries from a bush")
		ok(fnode.pick(p) == "" and not fnode.ready_to_pick(), "bush needs time to regrow")
		Game.play_time += 400.0
		ok(fnode.ready_to_pick(), "bush regrows")
	var kinds := {}
	for f in world.forage:
		kinds[f.kind] = true
	ok(["herb", "berries", "mushroom", "moonpetal", "carrot", "apple"].all(func(k): return kinds.has(k)), "herbs, vegetables, fruit and mushrooms grow in the world (%s)" % str(kinds.keys()))
	var ui = main.ui
	Game.add_item(Game.make_item("raw_meat", 0, 3))
	Game.add_item(Game.make_item("carrot", 0, 2))
	Game.add_item(Game.make_item("turnip", 0, 1))
	Game.add_item(Game.make_item("herb", 0, 6))
	Game.add_item(Game.make_item("mushroom", 0, 2))
	ok(ui.cook(ui.COOKING[0]) and Game.count_item("roast_meat") == 1, "cook roast meat at the fire")
	ok(ui.cook(ui.COOKING[3]) and Game.count_item("hearty_stew") == 1, "cook hearty stew (meat, carrot, turnip)")
	ok(ui.COOKING.size() >= 6, "%d cooking recipes" % ui.COOKING.size())
	var mhp := Game.max_hp()
	p.spell_cd.clear()
	ok(p.drink("hearty_stew"), "eat the stew")
	ok(Game.max_hp() >= mhp + 39.0 and Game.buff_left("hearty") > 0.0, "stew gives a max-health buff")
	p.spell_cd.clear()
	p.drink("roast_meat")
	ok(Game.buff_mod("hp_regen") > 0.0, "roast meat gives health regen")
	await secs(0.6)
	ok(ui.buff_box.get_child_count() >= 2, "buff icons show on the HUD")
	Game.play_time += 1000.0
	Game.tick_buffs()
	ok(Game.buff_left("hearty") <= 0.0 and Game.max_hp() < mhp + 1.0, "buffs expire")
	var greater0 := Game.count_item("potion_greater")
	var rg: Array = []
	for r in ui.RECIPES:
		if r[2] == "potion_greater":
			rg = r
	ok(not rg.is_empty() and ui.craft(rg) and Game.count_item("potion_greater") == greater0 + 2, "brew greater health potions from herbs + mushroom")
	Game.add_item(Game.make_item("hide", 0, 5))
	Game.add_item(Game.make_item("bone", 0, 4))
	Game.add_item(Game.make_item("feather", 0, 2))
	Game.wood += 5
	for want_b in ["hunter_leathers", "bone_hatchet", "bolts"]:
		var rr: Array = []
		for r in ui.RECIPES:
			if r[2] == want_b:
				rr = r
		ok(not rr.is_empty() and ui.craft(rr) and Game.count_item(want_b) >= 1, "craft %s from hunting spoils" % want_b)

	# ---- 9. quests (goblin village)
	print("[quests]")
	Game.start_quest("goblins")
	Game.start_quest("hearth")
	await go(Layout.CAMP + Basis(Vector3.UP, world.camp_gate_yaw) * Vector3(0, 0, 40))
	world.god_mode = true
	var camp_n := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if (e as Actor).group_id == "camp":
			camp_n += 1
			if camp_n == 1:
				ok(Vector2(e.home.x - Layout.CAMP.x, e.home.z - Layout.CAMP.z).length() < 26.0, "camp goblin lives inside the goblin village")
	ok(camp_n == 6, "6 raiders at the goblin village")
	var g0 := Game.gold
	for e in get_tree().get_nodes_in_group("enemies"):
		var a := e as Actor
		if not a.dead and (a.group_id == "camp" or a.group_id == "chief"):
			a.take_damage(99999.0, p, "melee")
	await secs(0.5)
	ok(Game.quest_state("goblins") == "done", "goblin quest completed")
	ok(Game.quest_state("warden") == "active", "follow-up quest unlocked")
	ok(Game.gold >= g0 + 150, "quest reward gold paid")
	world.god_mode = false
	for l in get_tree().get_nodes_in_group("loot"):
		l.queue_free()

	# ---- 10. building: step up onto the floor, front AND back doors
	print("[building]")
	var b := world.build
	var r1: Array = b.check(b.player_lot, "wall", {"i": 0, "j": 0, "side": 0, "level": 0})
	ok(not r1[0], "wall without foundation is rejected (%s)" % r1[1])
	await go(Layout.PLOT_CENTER + Vector3(-16, 0, 16))
	Game.add_resources(500, 500)
	Game.add_gold(1000)
	var fails: Array = world.build_demo_house(2, 2, true, true)
	if not fails.is_empty():
		print("    placement failures: ", fails)
	ok(fails.is_empty(), "furnished house with front and back doors placed through normal rules")
	var lot := b.player_lot
	var doors := []
	for pc in lot.pieces.values():
		if pc.def_id == "door":
			doors.append(pc)
			if not pc.door_open:
				pc.interact(p)
	ok(doors.size() == 2, "two doors")
	var steps_n := 0
	for pc in lot.pieces.values():
		if pc.def_id == "door_wall" and pc.find_child("DoorSteps", false, false) != null:
			steps_n += 1
	ok(steps_n == 2, "both exterior doorways get steps")
	var o := lot.origin
	var inside := o + Vector3(2 * 4 + 6.0, 0, 2 * 4 + 4.0)
	var front_out := o + Vector3(2 * 4 + 6.0, 0, 4 * 4 + 3.0)
	var back_out := o + Vector3(2 * 4 + 6.0, 0, 2 * 4 - 3.0)
	await go(front_out)
	world.request_nav_rebake()
	await secs(1.0)
	await nav_ready_here()
	await secs(0.5)
	p.order_move(inside)
	var got_in: bool = await wait_until(func(): return p.global_position.distance_to(inside) < 1.4 and p.global_position.y > o.y - 0.1, 20.0)
	ok(got_in, "walk in through the front door (click-to-move)")
	p.order_move(back_out)
	var got_out: bool = await wait_until(func(): return Vector2(p.global_position.x - back_out.x, p.global_position.z - back_out.z).length() < 1.4, 20.0)
	ok(got_out, "walk out through the BACK door (Dad: couldn't use a back door)")
	p.order_move(inside)
	got_in = await wait_until(func(): return p.global_position.distance_to(inside) < 1.4, 20.0)
	ok(got_in, "and back in through the back door")
	# a bare foundation with no steps: auto step-up / WASD-style direct move
	var r_f: Array = b.check(lot, "foundation", {"i": 0, "j": 5, "level": 0})
	var fnd := b.place("foundation", {"i": 0, "j": 5, "level": 0})
	ok(fnd != null, "place a lone foundation (%s)" % ("ok" if r_f[0] else r_f[1]))
	if fnd:
		var top := o.y
		var ground_y := world.ground_height(o + Vector3(2, 0, 5 * 4 + 6.5))
		await go(o + Vector3(2, 0, 5 * 4 + 6.5))
		await secs(0.3)
		p.has_move = false
		var onto := o + Vector3(2, 0, 5 * 4 + 2)
		var t2 := 0.0
		while t2 < 4.0 and p.global_position.distance_to(onto) > 0.8:
			p.wasd_dir = (onto - p.global_position) * Vector3(1, 0, 1)
			p.wasd_dir = p.wasd_dir.normalized()
			await get_tree().physics_frame
			t2 += get_physics_process_delta_time()
		p.wasd_dir = Vector3.ZERO
		ok(p.global_position.y > top - 0.1, "walking straight at a %.2f m foundation steps up onto it (y %.2f, top %.2f)" % [top - ground_y, p.global_position.y, top])

	# ---- 11. garden bed
	print("[garden]")
	var gpos := o + Vector3(3.5, 0, 2.5)
	gpos.y = world.ground_height(gpos) + 0.02
	var cpos := o + Vector3(4.0, 0, 6.5)
	cpos.y = world.ground_height(cpos) + 0.02
	var gr: Array = b.check(lot, "garden", {"pos": gpos, "yaw": 0.0})
	var gb := b.place("garden", {"pos": gpos, "yaw": 0.0})
	ok(gb != null, "garden bed placed on open plot ground (%s)" % ("ok" if gr[0] else gr[1]))
	if gb:
		Game.add_item(Game.make_item("carrot", 0, 1))
		while Game.count_item("seeds") > 0:
			Game.remove_one("seeds")
		gb.garden_use()
		ok(gb.data.get("crop", "") != "", "plant a crop")
		Game.play_time += 500.0
		ok(gb.garden_ready(), "crop grows over time")
		var c0 := Game.count_item(gb.data["crop"])
		var crop: String = gb.data["crop"]
		gb.garden_use()
		ok(Game.count_item(crop) > c0, "harvest the crop")
	var cr: Array = b.check(lot, "campfire", {"pos": cpos, "yaw": 0.0})
	var cf := b.place("campfire", {"pos": cpos, "yaw": 0.0})
	ok(cf != null and cf.is_interactive(), "campfire placed (outdoor cooking) (%s)" % ("ok" if cr[0] else cr[1]))

	# ---- 12. crypt: stairs both ways, containers, unstuck, boss, exit portal
	print("[crypt]")
	await go(Layout.crypt_outside())
	ok(world.zone != "dungeon", "outside the crypt mouth")
	world.god_mode = true
	for c in world.companions:
		c.ai_enabled = true
	var hall := Layout.cw(0, -40, Layout.crypt_floor)
	await nav_ready_here()
	await secs(0.5)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.global_position.distance_to(hall) < 40.0:
			e.queue_free()
	p.order_move(hall)
	var down: bool = await wait_until(func(): return p.global_position.distance_to(hall) < 2.0, 25.0)
	ok(down and world.zone == "dungeon", "walk down the crypt stairs (y %.1f, floor %.1f)" % [p.global_position.y, Layout.crypt_floor])
	await secs(0.5)
	var up_to := Layout.crypt_outside()
	p.order_move(up_to)
	var up: bool = await wait_until(func(): return p.global_position.distance_to(up_to) < 2.0, 25.0)
	ok(up and p.global_position.y > Layout.crypt_top - 0.6, "and walk back UP the stairs (Dad: couldn't get back up)")
	var comp_up: bool = await wait_until(func(): return world.companions.all(func(c): return c.global_position.y > Layout.crypt_top - 1.5), 12.0)
	ok(comp_up, "companions follow back up")
	var urn: TreasureChest = null
	var n_cont := 0
	for n in world.get_children():
		if n is TreasureChest and Layout.in_dungeon(n.global_position.x, n.global_position.z, 0.5):
			n_cont += 1
			if (n as TreasureChest).kind == "urn" and urn == null:
				urn = n
	ok(n_cont >= 20, "%d lootable containers in the crypt (v0.1 had 3 chests)" % n_cont)
	var n_world := 0
	for n in world.get_children():
		if n is TreasureChest and not Layout.in_dungeon(n.global_position.x, n.global_position.z, 0.5):
			n_world += 1
	ok(n_world >= 10, "%d more containers out in the world" % n_world)
	if urn:
		await go(urn.global_position + Vector3(1.2, 0, 0))
		var loot0 := get_tree().get_nodes_in_group("loot").size()
		urn.interact(p)
		await secs(0.5)
		ok(urn.opened and Game.flags.get("chest_" + urn.chest_id, false), "smash an urn")
		ok(get_tree().get_nodes_in_group("loot").size() > loot0, "it spills loot")
	var dest := world.unstuck()
	ok(dest.distance_to(Layout.crypt_outside()) < 3.0 and world.zone != "dungeon", "Unstuck from inside the crypt puts you at its entrance")
	await go(Layout.cw(0, -84, Layout.crypt_floor))
	await secs(0.3)
	var boss: Actor = world.boss
	ok(boss != null and not boss.dead, "Bone Warden exists in the throne room")
	if boss:
		p.order_attack(boss)
		ok(await wait_until(func(): return world.boss_active, 20.0), "boss engages and shows boss bar")
		boss.take_damage(boss.hp - boss.max_hp * 0.6, p, "melee")
		ok(await wait_until(func(): return get_tree().get_nodes_in_group("enemies").any(func(e): return e.group_id == "boss_adds"), 10.0), "boss summons skeletons below 66% health")
		boss.take_damage(99999.0, p, "melee")
		await secs(0.3)
		ok(Game.quest_state("warden") == "done", "killing the Warden completes the final quest")
		ok(await wait_until(func(): return world.exit_portal != null and is_instance_valid(world.exit_portal), 6.0), "an exit portal opens after the boss")
		if world.exit_portal:
			world.exit_portal.cool = 0.0
			world.exit_portal.interact(p)
			await secs(0.3)
			ok(p.global_position.distance_to(Layout.crypt_outside()) < 4.0, "the portal takes the party back to the surface")
	world.god_mode = false

	# ---- 13. save / load round trip (incl. v0.2 state)
	print("[save/load]")
	var n_pieces: int = b.player_lot.pieces.size()
	var gold_s := Game.gold
	var wc_s := int(Game.skills["woodcutting"]["lvl"])
	var seed_s := Game.world_seed
	Game.add_item(Game.make_item("berry_tart", 0, 1))
	p.spell_cd.clear()
	p.drink("berry_tart")
	var pt_s := Game.play_time
	var sp_s: Dictionary = Game.flags.get("sp_" + den["id"], {}).duplicate(true)
	var forage_s: int = Game.flags.get("forage", {}).size()
	ok(Game.save_game(), "save_game writes the file")
	Game.reset_run()
	Game.world_seed = 5
	var d := Game.read_save()
	var wd := Game.apply_save(d)
	await main.build_world(wd, true)
	world = main.world
	b = world.build
	ok(Game.world_seed == seed_s and Layout.seed_value == seed_s, "world seed restored (%d)" % Game.world_seed)
	ok(b.player_lot.pieces.size() == n_pieces, "house restored (%d pieces)" % b.player_lot.pieces.size())
	ok(Game.gold == gold_s and int(Game.skills["woodcutting"]["lvl"]) == wc_s, "gold and woodcutting level restored")
	ok(Game.play_time >= pt_s - 1.0 and Game.buff_left("inspired") > 0.0, "play time and active buffs restored")
	var sp_l: Dictionary = Game.flags.get("sp_" + den["id"], {})
	ok(bool(sp_l.get("perm", false)) == bool(sp_s.get("perm", false)) and sp_l.get("times", []).size() == sp_s.get("times", []).size() and Game.flags.get("forage", {}).size() == forage_s, "spawner and forage state restored (%s vs %s, forage %d vs %d)" % [JSON.stringify(sp_s), JSON.stringify(sp_l), forage_s, Game.flags.get("forage", {}).size()])
	ok(Game.quest_state("goblins") == "done" and Game.quest_state("warden") == "done", "quest states restored")
	var camp_alive := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if (e as Actor).group_id == "camp" or (e as Actor).group_id == "chief":
			camp_alive += 1
	ok(camp_alive == 0, "cleared goblin village stays cleared right after loading")
	ok(world.exit_portal != null, "exit portal is still there after loading")

	# ---- 14. UI flows
	print("[ui]")
	ui = main.ui
	world.talk(world.npcs["tobin"])
	ok(ui.dialog_panel.visible, "talking to Tobin opens dialogue")
	ui.close_dialog()
	world.talk(world.npcs["hunter"])
	ok(ui.dialog_panel.visible and "Deer" in ui.dialog_text.text, "Hunter Wren explains hunting")
	ui.close_dialog()
	ui.open_shop()
	ok(ui.windows["shop"].visible and ui.shop_stock.size() > 0, "shop opens with stock")
	ui.close_window("shop")
	ok(ui.minimap.map_tex != null and ui.minimap.map_tex.get_width() == Layout.N, "minimap baked for the whole world")

	# ---- 15. death + respawn
	print("[death]")
	var pl := world.player
	pl.take_damage(99999.0, null, "melee")
	ok(pl.dead, "hero can die")
	world.respawn()
	ok(not pl.dead, "hero respawns")

	print("== RESULT: %d passed, %d failed ==" % [passed, failed])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	Engine.time_scale = 1.0
	main.safe_quit(0 if failed == 0 else 1)
