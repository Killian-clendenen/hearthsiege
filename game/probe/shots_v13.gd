extends Node
## v0.10.0 screenshots: the coast and the Saltrun, Saltmere and its pier, a rowboat ride, the
## cove pirates, the Drowned Ones, the voyage and the giant squid, and Skerrow Isle.
## Run: godot res://main.tscn -- --run=res://probe/shots_v13.gd --shotdir=/abs/path [--only=a,b]

var main
var w: World
var dir := ""
var cam: Camera3D
var only := []

func secs(t: float) -> void:
	await get_tree().create_timer(t).timeout

func shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir.path_join(name_ + ".png"))
	print("SHOT ", dir.path_join(name_ + ".png"))

func ground(p: Vector3) -> Vector3:
	return Vector3(p.x, w.terrain.height_at(p.x, p.z), p.z)

func look(from: Vector3, at: Vector3) -> void:
	cam.global_position = from
	cam.look_at(at)

var spawned: Array = []
func spawn(type: String, p: Vector3, yaw := 0.0) -> Actor:
	var e := w.make_enemy(type, p, "shot_" + type, false, yaw)
	e.ai_enabled = false
	spawned.append(e)
	return e

func clear_spawned() -> void:
	for e in spawned:
		if is_instance_valid(e):
			e.queue_free()
	spawned.clear()

func want(n: String) -> bool:
	return only.is_empty() or n in only

func run(m, args: Dictionary) -> void:
	main = m
	dir = str(args.get("shotdir", "/tmp/shots_v13"))
	if args.has("only"):
		only = str(args["only"]).split(",")
	DirAccess.make_dir_recursive_absolute(dir)
	Engine.max_physics_steps_per_frame = 24
	Game.graphics = 2
	Game.hints_enabled = false
	Game.save_path = "user://shot_save.json"
	main.args["seed"] = "424242"
	await main.show_title()
	await main.start_new(Game.world_seed)
	w = main.world
	w.apply_graphics()
	Game.time_of_day = 10.5
	w.time_frozen = true
	w.god_mode = true
	main.ctrl.enabled = false
	cam = main.rig.cam
	var h := w.harbor
	var P := Layout.PORT
	var x0 := h.pier_x0
	var pz := h.pz
	if want("01_saltmere"):
		w.teleport_party(w.ground_point(P + Vector3(-4, 1, 6)))
		await secs(2.0)
		main.rig.manual = true
		look(Vector3(P.x - 34, 14, pz + 26), Vector3(P.x + 14, 0, pz - 2))
		await secs(1.2)
		await shot("01_saltmere")
		main.rig.manual = false
	if want("02_pier"):
		w.teleport_party(h.docks["saltmere"]["stand"] + Vector3.UP * 0.3)
		await secs(2.0)
		main.rig.manual = true
		look(Vector3(x0 + 10, 7, pz + 18), Vector3(x0 + 40, 1.5, pz - 2))
		await secs(1.0)
		await shot("02_pier_and_ship")
		main.rig.manual = false
	if want("03_river"):
		var rp := Layout.RIVER_PTS
		var mid := rp[rp.size() / 2]
		var r2 := rp[rp.size() / 2 + 3]
		var dirv := (r2 - mid).normalized()
		var side := Vector2(-dirv.y, dirv.x)
		var cpos := mid + side * 16.0 - dirv * 10.0
		w.teleport_party(w.ground_point(Vector3(cpos.x, 5, cpos.y)))
		await secs(2.0)
		main.rig.manual = true
		look(Vector3(cpos.x, w.terrain.height_at(cpos.x, cpos.y) + 7.0, cpos.y), Vector3(r2.x, -0.5, r2.y))
		await secs(1.0)
		await shot("03_saltrun_river")
		main.rig.manual = false
	if want("04_bridge"):
		var bn: Node3D = null
		for c in h.get_children():
			if c is Node3D and c.get_child_count() > 2 and (c as Node3D).global_position.distance_to(P) > 60.0 and not (c is Harbor.BoatBoard):
				bn = c
				break
		if bn:
			var bp := bn.global_position
			w.teleport_party(w.ground_point(bp + Vector3(8, 3, 8)))
			await secs(2.0)
			main.rig.manual = true
			look(bp + Vector3(14, 6, 12), bp)
			await secs(1.0)
			await shot("04_bridge")
			main.rig.manual = false
	if want("05_coast"):
		var cz := pz + (40.0 if Layout.COVE.z < pz else -40.0)
		var cx := Layout.coast_x(cz)
		w.teleport_party(w.ground_point(Vector3(cx - 14, 2, cz)))
		await secs(2.0)
		main.rig.manual = true
		look(Vector3(cx - 22, 6, cz + 4), Vector3(cx + 40, -1, cz - 10))
		await secs(1.0)
		await shot("05_saltshore")
		main.rig.manual = false
	if want("06_ride"):
		w.teleport_party(h.docks["saltmere"]["stand"] + Vector3.UP * 0.3)
		await secs(1.5)
		h.ride("saltmere", "reedford")
		await secs(4.5)
		if h.ride_boat:
			for sk in h.ride_boat.find_children("*", "Skeleton3D", true, false):
				var id: int = (sk as Skeleton3D).find_bone("pelvis")
				if id >= 0:
					print("SEAT ", h.ride_boat.to_local(sk.global_transform * sk.get_bone_global_pose(id).origin))
		await shot("06_rowboat_ride")
		while h.riding:
			await secs(0.5)
		await secs(1.5)
		await shot("07_reedford_landing")
	if want("08_cove"):
		var c := Layout.COVE
		var sx := Layout.coast_x(c.z)
		w.teleport_party(w.ground_point(Vector3(c.x - 22.0, 2, c.z)))
		await secs(3.0)
		main.rig.manual = true
		look(Vector3(c.x - 30.0, w.terrain.height_at(c.x - 30.0, c.z) + 9.0, c.z + 14.0), Vector3(sx, 0.5, c.z - 4.0))
		await secs(1.0)
		await shot("08_cove_pirates")
		main.rig.manual = false
	if want("09_drowned"):
		var sp: Dictionary = {}
		for s2 in w.spawners.list:
			if str(s2["id"]).begins_with("shore_drowned"):
				sp = s2
				break
		if not sp.is_empty():
			Game.time_of_day = 22.5
			var c2: Vector3 = sp["center"]
			w.teleport_party(w.ground_point(c2 + Vector3(-18, 2, 0)))
			await secs(3.0)
			main.rig.manual = true
			look(w.player.global_position + Vector3(-5, 4, 6), w.player.global_position + Vector3(8, 0.5, -3))
			await secs(1.0)
			await shot("09_drowned_at_night")
			main.rig.manual = false
			Game.time_of_day = 10.5
			await secs(1.0)
	var sk := h.skerrow
	if want("10_voyage"):
		w.teleport_party(h.marrow_stand())
		await secs(1.0)
		sk.start_voyage()
		await secs(5.0)
		main.rig.manual = true
		var sp2 := sk.ship.global_position
		look(sp2 + Vector3(-16, 9, 14), sp2 + Vector3(0, 2, -2))
		await secs(0.3)
		await shot("10_voyage")
		main.rig.manual = false
		var t := 0.0
		while sk._phase != "fight" and t < 40.0:
			await secs(0.5)
			t += 0.5
		await secs(2.5)
		if sk.squid:
			var q := sk.squid.global_position
			var shp := sk.ship.global_position
			main.rig.manual = true
			look(shp + (shp - q).normalized() * 14.0 + Vector3(0, 9, 8), (q + shp) * 0.5 + Vector3(0, 2.5, 0))
			await secs(0.5)
			await shot("11_giant_squid")
			await secs(2.0)
			look(shp + (shp - q).normalized() * 6.0 + Vector3(0, 4.5, -7), q + Vector3(0, 3.5, 0))
			await secs(0.6)
			await shot("12_squid_fight")
			main.rig.manual = false
			sk.squid.take_damage(999999.0, w.player)
			await secs(3.0)
			sk.on_helm()
			t = 0.0
			while sk.voyaging and t < 60.0:
				await secs(0.5)
				t += 0.5
			await secs(1.5)
	if want("13_jetty"):
		w.teleport_party(sk.dock_stand)
		await secs(2.0)
		main.rig.manual = true
		look(sk.dock_stand + Vector3(14, 7, 16), sk.dock_stand + Vector3(-4, 2, -30))
		await secs(1.0)
		await shot("13_skerrow_jetty")
		main.rig.manual = false
	if want("14_camp"):
		var c3 := sk.camp
		w.teleport_party(w.ground_point(c3 + Vector3(0, 3, 22)))
		await secs(3.0)
		main.rig.manual = true
		look(c3 + Vector3(4, w.terrain.height_at(c3.x, c3.z) + 9.0, 26), c3 + Vector3(0, w.terrain.height_at(c3.x, c3.z) + 1.0, 0))
		await secs(1.0)
		await shot("14_blackwake_camp")
		main.rig.manual = false
	if want("15_crown"):
		var c4 := sk.crown
		var ch := w.terrain.height_at(c4.x, c4.z)
		w.teleport_party(w.ground_point(c4 + Vector3(0, 3, 16)))
		await secs(3.0)
		main.rig.manual = true
		look(c4 + Vector3(5, ch + 6.0, 15), c4 + Vector3(0, ch + 1.2, -2))
		await secs(1.0)
		await shot("15_blackwake_and_hoard")
		main.rig.manual = false
	if want("16_wreck"):
		var c5 := sk.wreck_land
		var wh := w.terrain.height_at(c5.x, c5.z)
		w.teleport_party(w.ground_point(c5 + Vector3(14, 3, 4)))
		await secs(3.0)
		main.rig.manual = true
		look(c5 + Vector3(18, wh + 8.0, 12), sk.wreck + Vector3(6, 0.5, 0))
		await secs(1.0)
		await shot("16_wreck_drowned")
		main.rig.manual = false
	if want("17_isle"):
		main.rig.manual = true
		look(Sea.ISLAND + Vector3(150, 90, 170), Sea.ISLAND + Vector3(0, 0, 10))
		await secs(1.5)
		await shot("17_skerrow_isle")
		main.rig.manual = false
	print("SHOTS DONE")
	main.safe_quit(0)
