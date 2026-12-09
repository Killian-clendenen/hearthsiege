extends Node
## v0.11 co-op loopback test: run one Godot as the host and another as a client on 127.0.0.1.
##   godot --headless res://main.tscn -- --run=res://tests/net_loop.gd --role=host --port=7781
##   godot --headless res://main.tscn -- --run=res://tests/net_loop.gd --role=client --port=7781
## (scripts/net_test.sh starts both). Optional --shotdir=/abs/dir takes screenshots from each side.

var main
var role := "host"
var port := 7781
var seed_ := 4242
var shotdir := ""
var passed := 0
var failed := 0
var t0 := 0

func check(name_: String, ok: bool, info := "") -> void:
	if ok:
		passed += 1
		print("[%s] PASS %s %s" % [role, name_, info])
	else:
		failed += 1
		print("[%s] FAIL %s %s" % [role, name_, info])

func secs(t: float) -> void:
	await get_tree().create_timer(t).timeout

## Waits until cond() is true or `limit` seconds pass. Returns cond().
func until(cond: Callable, limit: float) -> bool:
	var t := 0.0
	while not cond.call() and t < limit:
		await get_tree().process_frame
		t += get_process_delta_time()
	return cond.call()

func shot(name_: String) -> void:
	if shotdir == "":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(shotdir.path_join(name_ + ".png"))
	print("SHOT ", shotdir.path_join(name_ + ".png"))

func finish() -> void:
	print("== NET RESULT [%s] == %d passed, %d failed" % [role, passed, failed])
	await main.safe_quit(1 if failed > 0 else 0)

func run(m, args: Dictionary) -> void:
	main = m
	role = str(args.get("role", "host"))
	port = int(args.get("port", "7781"))
	seed_ = int(args.get("seed", "4242"))
	shotdir = str(args.get("shotdir", ""))
	if shotdir != "":
		Game.test_mode = false   # keep the HUD and notifications as a player sees them
		DirAccess.make_dir_recursive_absolute(shotdir)
	get_tree().create_timer(400.0).timeout.connect(func():
		check("finished before the watchdog", false)
		finish())
	if role == "host":
		await _host()
	else:
		await _client()

# ------------------------------------------------------------------ host
func _host() -> void:
	var net: NetSession = main.net
	net.my_name = "Killian"
	if shotdir != "":
		Game.world_seed = seed_
		await main.show_title()
		main.ui._open_coop()
		main.ui.coop_name.text = "Killian"
		await secs(1.5)
		await shot("00_coop_menu")
		main.ui.coop_root.visible = false
	await main.start_new(seed_)
	var w: World = main.world
	w.god_mode = true
	for c in w.companions:
		(c as Actor).ai_enabled = false   # the client should land the blows in this test
	var err := net.host(port)
	check("host listens on %d" % port, err == OK)
	print("NET HOSTING")
	check("client joins", await until(func(): return net.player_count() == 2, 150.0))
	var pid: int = net.players.keys()[0] if not net.players.is_empty() else 0
	check("client name arrives", pid != 0 and net.players[pid]["name"] == "Tester")
	check("client stand-in appears", await until(func(): return net.puppets.has(pid) and is_instance_valid(net.puppets[pid]), 10.0))
	if not net.puppets.has(pid):
		await finish()
		return
	var pup: Actor = net.puppets[pid]
	var start := pup.global_position
	check("client's moves show up", await until(func(): return pup.global_position.distance_to(start) > 3.0, 25.0), "moved %.1f m" % pup.global_position.distance_to(start))
	check("client stand-in is in the party group", pup.is_in_group("party"))
	# a wolf goes for the client's hero
	await secs(1.0)
	var wolf := w.make_enemy("wolf", pup.global_position + Vector3(5, 0, 0), "net_test")
	wolf.ignore_safe = true
	wolf.target = pup
	wolf.ai_state = "chase"
	var hp0 := wolf.hp
	if shotdir != "":
		w.player.order_move(pup.global_position + Vector3(-3.5, 0, 2.5))   # stand by the friend for the picture
	var killer := ["?"]
	wolf.died.connect(func(_a): killer[0] = str(wolf.last_attacker.name) if wolf.last_attacker != null and is_instance_valid(wolf.last_attacker) else "none")
	await secs(3.0)
	await shot("02_host_view_fight")
	check("client's blows land on the host's wolf", await until(func(): return net.stats["hits_applied"] > 0, 40.0), "hits %d" % net.stats["hits_applied"])
	check("wolf's bites go to the client", await until(func(): return net.stats["hurt_forwarded"] > 0, 30.0), "bites %d" % net.stats["hurt_forwarded"])
	check("wolf dies to the client", await until(func(): return not is_instance_valid(wolf) or wolf.dead, 60.0), "hp0 %.0f, last attacker %s" % [hp0, killer[0]])
	check("kill XP shared with the client", await until(func(): return net.stats["xp_shared"] > 0, 5.0))
	# clear the wolf's own drops so the test knows exactly what is on the ground
	await secs(0.5)
	for l in get_tree().get_nodes_in_group("loot"):
		l.queue_free()
	await secs(0.5)
	var at := pup.global_position
	w.drop_item(at + Vector3(1.2, 0, 0), Game.make_item("potion_health", 0, 1))
	w.drop_gold(at + Vector3(-1.2, 0, 0), 25)
	var p0: int = net.stats["pickups"]
	check("client picks up both drops", await until(func(): return net.stats["pickups"] >= p0 + 2, 30.0), "pickups %d" % net.stats["pickups"])
	await secs(0.5)
	check("picked-up drops are gone on the host", get_tree().get_nodes_in_group("loot").filter(func(l): return not l.is_queued_for_deletion()).is_empty())
	check("chat from the client arrives", await until(func(): return net.chat_log.any(func(c): return c[1] == "hello from the client"), 30.0))
	var bad: Array = w.build_demo_house()
	check("host builds a cottage", bad.is_empty(), str(bad))
	net.send_chat("welcome aboard")
	check("client leaves cleanly", await until(func(): return net.players.is_empty(), 60.0))
	await secs(0.5)
	check("stand-in removed when the client leaves", not is_instance_valid(pup) or pup.is_queued_for_deletion())
	await finish()

# ------------------------------------------------------------------ client
func _client() -> void:
	var net: NetSession = main.net
	net.my_name = "Tester"
	NetSession.char_path = "user://character_test.json"
	if FileAccess.file_exists(NetSession.char_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(NetSession.char_path))
	main.join_game("127.0.0.1", port)
	check("welcomed into the host's world", await until(func(): return net.welcomed, 150.0))
	if not net.welcomed:
		await finish()
		return
	var w: World = main.world
	check("same world seed as the host", Game.world_seed == seed_, str(Game.world_seed))
	check("no companions on the client", w.companions.is_empty())
	check("no local creatures on the client", get_tree().get_nodes_in_group("enemies").all(func(e): return (e as Actor).net_mirror))
	check("host's hero appears", await until(func(): return net.puppets.has(1) and is_instance_valid(net.puppets[1]), 10.0))
	check("creatures mirrored from the host", await until(func(): return not net.mirrors.is_empty(), 20.0), "%d mirrors" % net.mirrors.size())
	var p: Hero = w.player
	p.order_move(p.global_position + Vector3(6, 0, 0))
	await secs(4.0)
	var found := []
	await until(func():
		for m in net.mirrors.values():
			if is_instance_valid(m) and (m as Actor).enemy_type == "wolf" and not (m as Actor).dead and (m as Actor).global_position.distance_to(p.global_position) < 30.0:
				found.append(m)
				return true
		return false, 30.0)
	var wolf: Actor = found[0] if not found.is_empty() else null
	check("host's wolf mirrored here", wolf != null)
	if wolf == null:
		await finish()
		return
	var xp0 := 0.0
	for s in Game.skills:
		xp0 += float(Game.skills[s]["xp"]) + 1000.0 * int(Game.skills[s]["lvl"])
	var g0 := Game.gold
	var pots0 := Game.count_item("potion_health") if Game.has_method("count_item") else -1
	var t := 0.0
	while is_instance_valid(wolf) and not wolf.dead and t < 60.0:
		if p.target != wolf:
			p.order_attack(wolf)
		if t > 2.0 and t < 2.2:
			await shot("01_client_view_fight")
		await get_tree().process_frame
		t += get_process_delta_time()
	check("wolf death seen on the client", not is_instance_valid(wolf) or wolf.dead)
	check("wolf's bites hurt the client", net.stats["hurt_forwarded"] > 0, "hp %.0f/%.0f" % [p.hp, p.max_hp])
	check("blows were sent to the host", net.stats["hits_sent"] > 0, str(net.stats["hits_sent"]))
	await secs(1.0)
	var xp1 := 0.0
	for s in Game.skills:
		xp1 += float(Game.skills[s]["xp"]) + 1000.0 * int(Game.skills[s]["lvl"])
	check("kill XP reached the client", net.stats["xp_shared"] > 0 and xp1 > xp0)
	# the host drops a potion and 25 gold at our feet
	check("host's drops appear", await until(func(): return net.loot_mirrors.values().filter(func(l): return is_instance_valid(l)).size() >= 2, 30.0))
	await shot("03_client_loot")
	for l in net.loot_mirrors.values():
		if is_instance_valid(l) and (l as LootDrop).gold == 0:
			(l as LootDrop).interact(p)
	check("gold picked up (auto)", await until(func(): return Game.gold >= g0 + 25, 15.0), "%d -> %d" % [g0, Game.gold])
	check("potion granted to whoever picked it up", await until(func(): return net.stats["pickups"] >= 2, 15.0))
	if pots0 >= 0:
		check("potion is in the pack", Game.count_item("potion_health") == pots0 + 1)
	net.send_chat("hello from the client")
	check("host's chat arrives", await until(func(): return net.chat_log.any(func(c): return c[1] == "welcome aboard"), 30.0))
	await shot("04_client_chat")
	check("host's new cottage arrives", await until(func(): return int(net.stats.get("house_syncs", 0)) > 0 and w.build.player_lot.pieces.size() > 10, 20.0), "%d pieces" % w.build.player_lot.pieces.size())
	check("character saved on the client", net.save_character() and FileAccess.file_exists(NetSession.char_path))
	var saved = JSON.parse_string(FileAccess.get_file_as_string(NetSession.char_path))
	check("character file holds the hero", typeof(saved) == TYPE_DICTIONARY and saved.get("name") == "Tester" and int(saved.get("gold", 0)) == Game.gold)
	# a fresh session reloads it
	var gold_now := Game.gold
	Game.reset_run()
	check("character reloads", net.load_character() and Game.gold == gold_now)
	net.leave()
	check("client back offline", not NetSession.active())
	await finish()
