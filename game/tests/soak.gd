extends Node
## Soak test (v0.2): tours every point of interest, fights, cycles day/night and respawns,
## and reports frame times, actor counts and leaks.
## Run:  godot --headless res://main.tscn -- --soak [--seed=N] [--loops=2]

var main
var world: World
var frames: Array[float] = []
var last_us := 0

func secs(t: float) -> void:
	await get_tree().create_timer(t).timeout

func _process(_d: float) -> void:
	var now := Time.get_ticks_usec()
	if last_us > 0:
		frames.append((now - last_us) / 1000.0)
	last_us = now

func run(m, args: Dictionary) -> void:
	main = m
	Game.save_path = "user://soak_save.json"
	var loops := int(args.get("loops", 2))
	Game.reset_run()
	Game.world_seed = int(args.get("seed", 31337))
	print("== Hearthsiege %s soak test, seed %d ==" % [Game.VERSION, Game.world_seed])
	await main.build_world({}, true)
	world = main.world
	world.god_mode = true
	var p := world.player
	var orphans0 := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var max_actors := 0
	var kills := 0
	var worst := {}
	for loop in loops:
		for q in Layout.pois:
			var at: Vector3 = q["pos"]
			if q["id"] == "crypt":
				at = Layout.crypt_outside()
			Game.time_of_day = 22.0 if q["kind"] == "werewolves" else fmod(8.0 + loop * 7.0, 24.0)
			p.stop()
			world.teleport_party(world.ground_point(at) + Vector3.UP * 0.1)
			world.spawners.tick()
			frames.clear()
			var t := 0.0
			while t < 8.0:
				var best: Actor = null
				var bd := 25.0
				for e in get_tree().get_nodes_in_group("enemies"):
					var a := e as Actor
					if a and not a.dead and a.team == Actor.Team.ENEMY and a.global_position.distance_to(p.global_position) < bd:
						bd = a.global_position.distance_to(p.global_position)
						best = a
				if best:
					if best.global_position.distance_to(p.global_position) < 3.0:
						best.take_damage(60.0, p)
						if best.dead:
							kills += 1
					p.order_attack(best)
				await secs(0.5)
				t += 0.5
			max_actors = maxi(max_actors, get_tree().get_nodes_in_group("enemies").size())
			var fs := frames.duplicate()
			fs.sort()
			if fs.size() > 4:
				var p95: float = fs[int(fs.size() * 0.95)]
				var key := "%s" % q["id"]
				worst[key] = maxf(worst.get(key, 0.0), p95)
		# skip time so respawns happen, then save/load round trip
		Game.play_time += 1200.0
		world.spawners.tick()
		Game.save_game()
		await secs(0.5)
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) - orphans0
	var mem := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var ks := worst.keys()
	ks.sort_custom(func(a, b): return worst[a] > worst[b])
	print("SOAK worst p95 frame ms by POI:")
	for k in ks.slice(0, 6):
		print("  %-14s %.1f" % [k, worst[k]])
	print("SOAK kills %d, max enemies alive %d, orphan nodes %+d, static mem %.0f MB, hero alive %s" % [kills, max_actors, orphans, mem, str(not p.dead)])
	var ok_ := not p.dead and orphans < 500
	print("== SOAK %s ==" % ("PASSED" if ok_ else "FAILED"))
	main.safe_quit(0 if ok_ else 1)
