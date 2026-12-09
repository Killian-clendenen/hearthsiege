extends Node
## v0.7 attack audit: every hostile type is spawned near the hero and must detect, chase and
## damage them within a time limit; then each is spawned out of aggro range and poked to check
## it reacts to being hit. Run:  godot --headless res://main.tscn -- --run=res://probe/attack_audit.gd
const TYPES := ["wolf", "goblin", "goblin_scout", "goblin_guard", "chieftain", "bear", "troll", "werewolf",
	"skeleton", "skeleton_warrior", "skeleton_archer", "skeleton_mage", "boss", "orc_raider",
	"lizardman", "lizard_shaman", "bandit", "bandit_archer", "bandit_lord", "cultist", "cult_leader",
	"ogre", "giant", "dragon", "dark_elf", "dark_elf_mage", "dark_elf_archmage", "giant_spider", "broodmother"]

var w: World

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

func clear_area(c: Vector3) -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if (e as Actor).global_position.distance_to(c) < 70.0:
			e.queue_free()
	for n in get_tree().get_nodes_in_group("projectiles"):
		n.queue_free()

## Spawns `type` at `dist` m from the hero; returns [first damage time or -1, notes]
func trial(type: String, dist: float, poke: bool, limit: float) -> Array:
	var p := w.player
	var spot := p.global_position
	clear_area(spot)
	await get_tree().physics_frame
	var e := w.make_enemy(type, spot + Vector3(dist, 0, 0), "audit_" + type, false, -PI / 2.0)
	e.ai_enabled = true
	p.hp = p.max_hp
	var t := 0.0
	var first := -1.0
	var last_hp := p.hp
	var poked := false
	var saw_target := false
	var closest := 1e9
	while t < limit:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if poke and not poked and t > 0.3:
			poked = true
			e.take_damage(1.0, p, "ranged")
		if not is_instance_valid(e) or e.dead:
			break
		if e.target == p:
			saw_target = true
		closest = min(closest, e.dist_to(p))
		if p.hp < last_hp - 0.5 and first < 0.0:
			first = t
			break
		if p.hp < p.max_hp * 0.5:
			p.hp = p.max_hp
		last_hp = p.hp
		p.global_position = spot   # the hero stands still
	var note := "target=%s closest=%.1f state=%s anim=%s r=%.2f rng=%.1f" % [saw_target, closest, e.ai_state if is_instance_valid(e) else "?", e.cur_anim if is_instance_valid(e) else "?", e.radius if is_instance_valid(e) else 0.0, e.attack_range if is_instance_valid(e) else 0.0]
	if is_instance_valid(e):
		e.queue_free()
	return [first, note]

func run(main, args) -> void:
	Game.reset_run()
	Game.world_seed = 777
	await main.build_world({}, true)
	w = main.world
	w.time_frozen = true
	Game.time_of_day = 12.0
	Engine.time_scale = float(args.get("ts", "3"))
	var p := w.player
	for c in w.companions:
		c.ai_enabled = false
		c.global_position = w.ground_point(Layout.VILLAGE)
	var spot := wild_spot()
	p.stop()
	w.teleport_party(w.ground_point(spot) + Vector3.UP * 0.1)
	for c in w.companions:
		c.global_position = w.ground_point(Layout.VILLAGE)
	var tt := 0.0
	while tt < 30.0 and not w.navs.is_ready_at(p.global_position):
		await get_tree().physics_frame
		tt += get_physics_process_delta_time()
	print("AUDIT nav ready ", w.navs.is_ready_at(p.global_position))
	var only: String = args.get("only", "")
	var bad := 0
	for type in TYPES:
		if only != "" and not (type in only.split(",")):
			continue
		var a: Array = await trial(type, 7.0, false, 12.0)
		var b: Array = await trial(type, 28.0, true, 18.0)
		var ok_a: bool = float(a[0]) >= 0.0
		var ok_b: bool = float(b[0]) >= 0.0
		if not (ok_a and ok_b):
			bad += 1
		print("AUDIT %-16s near: %s  poked-from-28m: %s   | %s | %s" % [type,
			("hit after %.1fs" % float(a[0])) if ok_a else "NO DAMAGE", ("hit after %.1fs" % float(b[0])) if ok_b else "NO DAMAGE", a[1], b[1]])
	# passive wildlife: approach each animal and check it gets away
	for type in ["deer", "stag", "bird"]:
		clear_area(spot)
		p.global_position = w.ground_point(spot)
		await get_tree().physics_frame
		var an := w.make_enemy(type, p.global_position + Vector3(0, 0, -11), "audit", false)
		await get_tree().create_timer(0.3).timeout
		var d0 := an.dist_to(p)
		p.order_move(an.global_position)
		await get_tree().create_timer(4.0).timeout
		var gone := not is_instance_valid(an)
		var d1 := 99.0 if gone else an.dist_to(p)
		var fled := gone or an.flying or d1 > d0 + 3.0
		if not fled:
			bad += 1
		print("AUDIT %-16s flee: %s (%.1f m -> %.1f m%s)" % [type, "ok" if fled else "DID NOT FLEE", d0, d1, ", flew off" if (not gone and an.flying) else ""])
		p.stop()
		if is_instance_valid(an):
			an.queue_free()
	print("AUDIT done, %d failing" % bad)
	Engine.time_scale = 1.0
	main.safe_quit(0)
