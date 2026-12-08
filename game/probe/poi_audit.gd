extends Node
## v0.7: walks the hero into every creature group (spawners, landmark interiors, a raid and
## each wandering band) and records, per creature type, whether it aggroed and dealt damage.
## Run:  godot --headless res://main.tscn -- --run=res://probe/poi_audit.gd
var w: World
var dealt := {}      # type -> damage dealt to the party
var aggro := {}      # type -> true
var seen := {}       # type -> count

func _on_hurt(amount: float, src: Actor) -> void:
	if src != null and src.team == Actor.Team.ENEMY:
		dealt[src.enemy_type] = float(dealt.get(src.enemy_type, 0.0)) + amount

func watch(secs: float, center: Vector3, refill := true) -> void:
	var t := 0.0
	while t < secs:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		for e in get_tree().get_nodes_in_group("enemies"):
			var a := e as Actor
			if a.global_position.distance_to(center) > 60.0:
				continue
			seen[a.enemy_type] = true
			if a.target != null and is_instance_valid(a.target) and a.target.team == Actor.Team.PARTY:
				aggro[a.enemy_type] = true
		if refill:
			for a in [w.player] + w.companions:
				var ac := a as Actor
				if ac.dead:
					ac.revive(ac.global_position)
				if ac.hp < ac.max_hp * 0.6:
					ac.hp = ac.max_hp

func run(main, args) -> void:
	Game.reset_run()
	Game.world_seed = int(args.get("seed", "777"))
	await main.build_world({}, true)
	w = main.world
	w.time_frozen = true
	Engine.time_scale = 3.0
	var p := w.player
	for a in [p] + w.companions:
		(a as Actor).hurt.connect(_on_hurt)
	var stops := []
	for s in w.spawners.list:
		var ty: Array = s["types"]
		if Creatures.is_wild(String(ty[0])):
			continue
		stops.append(["spawner " + String(s["id"]), s["center"], String(s.get("night", "")) != ""])
	for st in stops:
		Game.time_of_day = 22.0 if st[2] else 12.0
		p.stop()
		var c: Vector3 = st[1]
		w.teleport_party(w.ground_point(c + Vector3(0, 0, 6)) + Vector3.UP * 0.1)
		w.spawners.tick()
		await get_tree().physics_frame
		w.spawners.tick()
		await watch(10.0, c)
		print("POI %s done: aggro %s dealt %s" % [st[0], str(aggro.keys()), str(dealt)])
	# landmark interiors
	for iid in w.landmarks.sites.keys():
		Game.time_of_day = 12.0
		w.landmarks.enter(iid, false)
		await get_tree().create_timer(0.5).timeout
		var sp: Vector3 = w.player.global_position
		var tw := 0.0
		while tw < 20.0 and not w.navs.is_ready_at(sp):
			await get_tree().physics_frame
			tw += get_physics_process_delta_time()
		# walk to each interior group
		for s in w.spawners.list:
			if not String(s["id"]).begins_with("int_" + iid) and String(s.get("group", "")) != "int_" + iid:
				continue
			p.order_move(s["center"])
			await watch(8.0, s["center"])
		print("POI interior %s done: aggro %s dealt %s" % [iid, str(aggro.keys()), str(dealt)])
		w.landmarks.leave(false)
		await get_tree().create_timer(0.3).timeout
	# raid + wandering bands
	var gate_out := Layout.VILLAGE + Vector3(0, 0, Layout.SAFE_R - 20.0)
	w.teleport_party(w.ground_point(Layout.VILLAGE + Vector3(0, 0, 10)) + Vector3.UP * 0.1)
	for kind in ["goblins", "skeletons", "orcs", "lizardmen"]:
		var r: Dictionary = w.encounters.start_raid(kind)
		if r.is_empty():
			continue
		var from: Vector3 = r["from"]
		await watch(25.0, Layout.VILLAGE)
		print("POI raid %s done: aggro %s dealt %s" % [kind, str(aggro.keys()), str(dealt)])
		for a in get_tree().get_nodes_in_group("raiders"):
			a.queue_free()
		w.encounters.raid = {}
	var spot := Layout.VILLAGE + Vector3(Layout.SAFE_R + 60.0, 0, 0)
	for kind in ["bandits", "cultists", "ogres", "giant", "dragon"]:
		w.teleport_party(w.ground_point(spot) + Vector3.UP * 0.1)
		await get_tree().create_timer(0.5).timeout
		var e: Dictionary = w.encounters.spawn(kind, w.ground_point(spot + Vector3(14, 0, 0)))
		await watch(14.0, spot)
		print("POI band %s done: aggro %s dealt %s" % [kind, str(aggro.keys()), str(dealt)])
		for a in e.get("actors", []):
			if is_instance_valid(a):
				a.queue_free()
	print("POI SUMMARY")
	for t in seen.keys():
		print("POI   %-16s aggro=%s dealt=%.0f" % [t, aggro.has(t), float(dealt.get(t, 0.0))])
	main.safe_quit(0)
