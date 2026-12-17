class_name Skerrow
extends Node3D
## v0.10: out on the Grey Sea. Captain Marrow's passage on the Gull, the giant squid that takes
## hold of her on the first crossing, and Skerrow Isle: Blackwake's pirate camp, his hoard on the
## crown of the isle and a wreck the Drowned Ones haunt. Everything lives far west of the map
## (Sea.ISLAND, x < -1000) and is built once with the world.

const SHIP_SCALE := 1.35
const DECK_H := 2.05 * SHIP_SCALE      # sloop deck above its keel line
const SHIP_Y := Layout.WATER_Y - 1.6    # keel line: the deck stands ~1.2 m above the sea
const SAIL_SPEED := 9.0
const GRID := 2.0

var world: World
var harbor: Harbor
var I := Sea.ISLAND
var ship: Node3D
var helm: ShipBoard
var voyaging := false
var squid: Actor
var dock_stand := Vector3.ZERO
var moor_pos := Vector3.ZERO
var start_pos := Vector3.ZERO
var ambush_pos := Vector3.ZERO
var camp := Vector3.ZERO
var crown := Vector3.ZERO
var wreck := Vector3.ZERO
var wreck_land := Vector3.ZERO
var trail: Array = []           # [PackedVector2Array] island paths
var island_body: StaticBody3D
var _phase := ""                # "", "sail", "fight", "after", "return"
var _party: Array = []
var _boarding := false         # between paying Marrow and the fade-in at sea

func build() -> void:
	var sr_s := Sea.shore_r(I.x, I.z + 10.0)
	var sr_w := Sea.shore_r(I.x - 10.0, I.z)
	camp = I + Vector3(4.0, 0, 6.0)
	crown = I + Vector3(-2.0, 0, -34.0)
	wreck = I + Vector3(-sr_w - 3.0, 0, 8.0)
	wreck_land = I + Vector3(-sr_w + 16.0, 0, 4.0)
	var land_s := I + Vector3(0, 0, sr_s - 4.0)
	for k in 40:
		if Sea.island_height(land_s.x, land_s.z) > Layout.WATER_Y + 1.2:
			break
		land_s.z -= 1.0
	trail = [PackedVector2Array([Vector2(land_s.x, land_s.z), Vector2(camp.x - 2.0, camp.z + 14.0), Vector2(camp.x, camp.z)]),
		PackedVector2Array([Vector2(camp.x, camp.z), Vector2(crown.x + 6.0, crown.z + 18.0), Vector2(crown.x, crown.z + 6.0)]),
		PackedVector2Array([Vector2(camp.x, camp.z), Vector2(I.x - 30.0, I.z + 10.0), Vector2(wreck_land.x, wreck_land.z)])]
	_build_ground()
	_build_sea()
	_build_jetty(land_s, sr_s)
	_build_ship()
	_build_camp()
	_build_crown()
	_build_wreck()
	_scatter()

func trail_dist(x: float, z: float) -> float:
	var d := 1e9
	for t in trail:
		d = minf(d, Layout.poly_dist(Vector2(x, z), t))
	return d

# ================================================================== the isle
func _build_ground() -> void:
	var ext := Sea.ISLAND_R + 44.0
	var n := int(ext * 2.0 / GRID) + 1
	var x0 := I.x - ext
	var z0 := I.z - ext
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var tans := PackedFloat32Array()
	verts.resize(n * n); norms.resize(n * n); uvs.resize(n * n); cols.resize(n * n); tans.resize(n * n * 4)
	var hs := PackedFloat32Array()
	hs.resize(n * n)
	for iz in n:
		for ix in n:
			hs[iz * n + ix] = Sea.island_height(x0 + ix * GRID, z0 + iz * GRID)
	var ctl := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var nz := FastNoiseLite.new()
	nz.seed = 99
	nz.frequency = 0.05
	for iz in n:
		for ix in n:
			var i := iz * n + ix
			var x := x0 + ix * GRID
			var z := z0 + iz * GRID
			var h := hs[i]
			var dx := (hs[iz * n + mini(ix + 1, n - 1)] - hs[iz * n + maxi(ix - 1, 0)]) / (2.0 * GRID)
			var dz := (hs[mini(iz + 1, n - 1) * n + ix] - hs[maxi(iz - 1, 0) * n + ix]) / (2.0 * GRID)
			verts[i] = Vector3(x, h, z)
			norms[i] = Vector3(-dx * 2.0, 2.0, -dz * 2.0).normalized()
			var t := Vector3(2.0, dx * 2.0, 0).normalized()
			tans[i * 4] = t.x; tans[i * 4 + 1] = t.y; tans[i * 4 + 2] = t.z; tans[i * 4 + 3] = 1.0
			uvs[i] = Vector2(ix, iz)
			var slope := Vector2(dx, dz).length()
			var nn := nz.get_noise_2d(x, z)
			var col := Color(0.82, 0.92, 0.66).lerp(Color(0.74, 0.86, 0.6), clampf(nn + 0.5, 0, 1))
			var beach := 1.0 - smoothstep(0.9, 1.9, h + nn * 0.3)
			col = col.lerp(Color(1.05, 0.98, 0.78), beach)
			cols[i] = col
			var rock := clampf(smoothstep(0.5, 0.95, slope) + smoothstep(12.0, 15.0, h) * 0.6, 0.0, 1.0)
			var dirt := clampf(beach * 0.75 + smoothstep(0.25, 0.55, nn) * 0.5, 0.0, 1.0)
			var road := 1.0 - smoothstep(1.4, 3.2, trail_dist(x, z) + nn * 0.8)
			for c in [camp, crown]:
				road = maxf(road, 1.0 - smoothstep(8.0, 13.0, Vector2(x - c.x, z - c.z).length()))
			ctl.set_pixel(ix, iz, Color(dirt, road * 0.9, 0.0, rock))
	var idx := PackedInt32Array()
	var faces := PackedVector3Array()
	for iz in n - 1:
		for ix in n - 1:
			var a := iz * n + ix
			var b := a + 1
			var c := a + n
			var e := c + 1
			idx.append_array([a, b, c, b, e, c])
			if maxf(maxf(hs[a], hs[b]), maxf(hs[c], hs[e])) > Layout.WATER_Y - 1.6:
				faces.append_array([verts[a], verts[b], verts[c], verts[b], verts[e], verts[c]])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TANGENT] = tans
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := world.terrain.material.duplicate() as ShaderMaterial
	mat.set_shader_parameter("control", ImageTexture.create_from_image(ctl))
	mat.set_shader_parameter("bounds", Vector4(x0 - GRID * 0.5, z0 - GRID * 0.5, n * GRID, n * GRID))
	var mi := MeshInstance3D.new()
	mi.name = "SkerrowGround"
	mi.mesh = m
	mi.material_override = mat
	add_child(mi)
	island_body = StaticBody3D.new()
	island_body.collision_layer = 1
	island_body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.set_faces(faces)
	cs.shape = sh
	island_body.add_child(cs)
	add_child(island_body)

func _build_sea() -> void:
	var water := MeshInstance3D.new()
	water.name = "GreySea"
	var pm := PlaneMesh.new()
	pm.size = Vector2(Sea.SEA_HALF * 2.0 + 400.0, Sea.SEA_HALF * 2.0 + 400.0)
	pm.subdivide_width = 24
	pm.subdivide_depth = 24
	water.mesh = pm
	water.material_override = world.water_mat
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	water.global_position = Vector3(I.x, Layout.WATER_Y, I.z)
	var bed := MeshInstance3D.new()
	var bm := PlaneMesh.new()
	bm.size = pm.size
	bed.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.12, 0.16, 0.18)
	bmat.roughness = 1.0
	bed.material_override = bmat
	add_child(bed)
	bed.global_position = Vector3(I.x, Layout.WATER_Y - 11.5, I.z)

func _build_jetty(land: Vector3, sr: float) -> void:
	var a := Vector3(land.x, Sea.island_height(land.x, land.z) + 0.05, land.z)
	var end_y := Layout.WATER_Y + 1.05
	var b := Vector3(I.x, end_y, I.z + sr + 16.0)
	harbor.deck(a, b, 2.8)
	harbor.deck(b + Vector3(-2.5, 0, 0), b + Vector3(2.5, 0, 0), 3.0)   # a short head for the gangway
	dock_stand = b + Vector3(-0.8, 0.1, -2.0)
	moor_pos = Vector3(I.x + 5.2, SHIP_Y, I.z + sr + 12.0)
	start_pos = moor_pos + Vector3(0, 0, 270.0)
	ambush_pos = moor_pos + Vector3(0, 0, 150.0)
	var bb := ShipBoard.new()
	bb.sk = self
	bb.mode = "home"
	add_child(bb)
	bb.global_position = b + Vector3(1.6, 0.0, 0.0)
	for s in [-1.0, 1.0]:
		harbor._pier_lamp(Vector3(b.x + s * 1.2, end_y, b.z - 1.5))

# ================================================================== the Gull at sea
func _build_ship() -> void:
	ship = Node3D.new()
	ship.name = "GullAtSea"
	add_child(ship)
	var model := Assets.inst("res://assets/sea/sloop.glb")
	model.scale = Vector3.ONE * SHIP_SCALE
	ship.add_child(model)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	ship.add_child(body)
	var boxes := [
		[Vector3(4.4, 0.4, 11.8), Vector3(0, DECK_H - 0.2, -2.7)],       # deck
		[Vector3(2.6, 0.4, 2.8), Vector3(0, DECK_H - 0.2, 4.5)],         # foredeck
		[Vector3(0.25, 1.4, 11.8), Vector3(2.35, DECK_H + 0.7, -2.7)],   # rails
		[Vector3(0.25, 1.4, 11.8), Vector3(-2.35, DECK_H + 0.7, -2.7)],
		[Vector3(0.25, 1.4, 2.8), Vector3(1.45, DECK_H + 0.7, 4.5)],
		[Vector3(0.25, 1.4, 2.8), Vector3(-1.45, DECK_H + 0.7, 4.5)],
		[Vector3(4.4, 1.4, 0.25), Vector3(0, DECK_H + 0.7, -8.7)],
		[Vector3(2.6, 1.4, 0.25), Vector3(0, DECK_H + 0.7, 6.0)],
		[Vector3(9.0, 3.0, 20.0), Vector3(0, DECK_H - 1.9, -1.5)],        # hull below the deck (keeps the sea out of nav)
	]
	for bx in boxes:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = bx[0]
		cs.shape = bs
		cs.position = bx[1]
		body.add_child(cs)
	# the last box is only there for nav sources; it must not stick out of the hull for walkers
	(body.get_child(body.get_child_count() - 1) as CollisionShape3D).shape.size = Vector3(4.0, 2.4, 14.0)
	helm = ShipBoard.new()
	helm.sk = self
	helm.mode = "helm"
	ship.add_child(helm)
	helm.position = Vector3(0, DECK_H, -7.6)
	_moor()

func _moor() -> void:
	ship.global_position = moor_pos
	ship.rotation.y = PI          # bow (+z in the model) to the north, towards the isle
	ship.visible = true   # v0.10.1: the Gull is always at the jetty when she is not at sea
	helm.set_active(false)

func deck_point(local: Vector3) -> Vector3:
	return ship.global_transform * Vector3(local.x, DECK_H + 0.08, local.z)

const SPOTS := [Vector3(0.9, 0, -4.0), Vector3(-0.9, 0, -3.2), Vector3(0.9, 0, -6.2), Vector3(-0.9, 0, -6.6), Vector3(0, 0, -1.2)]

# ================================================================== the voyage
func can_sail() -> bool:
	return not voyaging and not _boarding and not harbor.riding

## Marrow's passage: the party boards the Gull out at sea and she sails to the isle. On the first
## crossing the squid rises halfway and the voyage waits until it is dead.
func start_voyage() -> void:
	if NetSession.is_client():
		Game.notify.emit("In co-op only the host can charter the Gull for now.", Color(1, 0.7, 0.5))
		return
	if not can_sail():
		return
	_boarding = true
	_party = [world.player] + world.companions.filter(func(c): return not (c as Actor).waiting and not (c as Actor).garrison)
	world.ui.fade_through(func():
		_boarding = false
		voyaging = true
		ship.visible = true
		ship.global_position = start_pos
		ship.rotation.y = PI
		_board()
		_sail_to(ambush_pos if Game.quest_state("squid") != "done" else moor_pos, Game.quest_state("squid") != "done"))

func _board() -> void:
	var ctrl = _ctrl()
	if ctrl:
		ctrl.enabled = false
	for i in _party.size():
		var a := _party[i] as Actor
		a.stop()
		a.velocity = Vector3.ZERO
		a.on_boat = true
		a.set_physics_process(false)
		a.global_position = deck_point(SPOTS[i % SPOTS.size()])
		a.rotation.y = ship.rotation.y
		a.face_yaw = ship.rotation.y
		a.play(a.idle_anim(), 0.2)
	world.cam.target = ship
	world._update_zone(0.0)

func _land_party() -> void:
	for a in _party:
		if is_instance_valid(a):
			(a as Actor).on_boat = false
			(a as Actor).set_physics_process(true)
	world.cam.target = world.player
	var ctrl = _ctrl()
	if ctrl:
		ctrl.enabled = true

func _ctrl():
	var main = world.get_parent()
	return main.get("ctrl") if main else null

func _sail_to(dest: Vector3, ambush: bool) -> void:
	_phase = "sail"
	Game.notify.emit("The Gull makes sail for Skerrow Isle...  (Esc skips)", Color(0.75, 0.9, 1.0))
	var t := 0.0
	while voyaging and is_instance_valid(ship):
		var dt := get_process_delta_time()
		t += dt
		var pos := ship.global_position
		var d := Vector2(dest.x - pos.x, dest.z - pos.z).length()
		var step := SAIL_SPEED * dt
		if d <= step or Input.is_action_just_pressed("ui_cancel") or t > 60.0:
			ship.global_position = Vector3(dest.x, SHIP_Y, dest.z)
			break
		ship.global_position = pos + Vector3(dest.x - pos.x, 0, dest.z - pos.z) / d * step
		ship.global_position.y = SHIP_Y + sin(t * 1.1) * 0.12
		ship.rotation.z = sin(t * 0.8) * 0.025
		for i in _party.size():
			if is_instance_valid(_party[i]):
				(_party[i] as Actor).global_position = deck_point(SPOTS[i % SPOTS.size()])
		await get_tree().process_frame
	if not voyaging:
		return
	ship.rotation.z = 0.0
	ship.global_position.y = SHIP_Y
	for i in _party.size():
		if is_instance_valid(_party[i]):
			(_party[i] as Actor).global_position = deck_point(SPOTS[i % SPOTS.size()])
	if ambush:
		_ambush()
	else:
		_arrive()

func _arrive() -> void:
	_phase = ""
	world.ui.fade_through(func():
		_land_party()
		_moor()
		ship.visible = true
		Game.flags["skerrow_visited"] = true
		world.teleport_party(dock_stand)
		voyaging = false
		Game.notify.emit("Skerrow Isle", Color(0.85, 0.95, 1.0)))

func _ambush() -> void:
	_phase = "fight"
	_land_party()
	world.shake(0.9)
	Audio.play_at("creature_roar_01", ship.global_position, 6.0)
	Fx.burst(deck_point(Vector3(-6.0, 0, -2.0)), Color(0.75, 0.9, 1.0), 60, 9.0, 0.4, 1.4, -9.0, false)
	Game.notify.emit("The Gull lurches to a stop - something huge has the keel!", Color(1.0, 0.7, 0.5))
	Game.start_quest("squid")
	# it rises off the port side (the ship's local -x)
	var p := ship.global_transform * Vector3(-7.4, 0, -2.4)
	squid = world.make_enemy("giant_squid", Vector3(p.x, Layout.WATER_Y - 0.2, p.z), "squid", false, 0.0)
	squid.global_position = Vector3(p.x, Layout.WATER_Y - 0.2, p.z)
	if squid.model:
		squid.model.position.y = -0.9
	squid.set_meta("loot_at", deck_point(Vector3(-0.6, 0, -2.6)))
	squid.face_towards(ship.global_position, true)
	squid.target = world.player
	squid.ai_state = "chase"
	world.navs.invalidate(Rect2(ship.global_position.x - 20.0, ship.global_position.z - 20.0, 40.0, 40.0))

## Boss specials (World.boss_summon): arms slam down across the deck and the drowned climb aboard.
func squid_special(b: Actor, n: int) -> void:
	world.shake(0.8)
	for o in get_tree().get_nodes_in_group("party"):
		var pa := o as Actor
		if pa.dead:
			continue
		var sp := pa.global_position + Vector3(randf_range(-1.0, 1.0), 0, randf_range(-1.0, 1.0))
		Fx.burst(sp + Vector3.UP * 0.3, Color(0.8, 0.92, 1.0), 40, 6.0, 0.3, 1.0, -9.0, false)
		if pa.flat_dist(sp) < 2.2:
			pa.take_damage(randf_range(b.dmg_min, b.dmg_max) * 0.5, b, "melee")
	if ship == null:
		return
	for i in maxi(n - 1, 1):
		var dp := deck_point(Vector3(-1.4 + i * 1.4, 0, -6.0 + i * 1.2))
		var e := world.make_enemy("drowned", dp, "squid", false, randf() * TAU)
		e.global_position = dp
		e.target = world.player
		e.ai_state = "chase"
		Fx.burst(dp + Vector3.UP * 0.6, Color(0.6, 0.85, 0.75), 24, 3.0, 0.25, 0.8, -6.0, false)
	Game.notify.emit("Drowned Ones haul themselves over the rail!", Color(0.7, 1.0, 0.85))

func on_squid_died(a: Actor) -> void:
	Game.set_progress("squid", "squid", 1)
	if a.model:
		var tw := a.create_tween()
		tw.tween_property(a.model, "position:y", a.model.position.y - 9.0, 4.0).set_trans(Tween.TRANS_SINE)
	Fx.burst(a.global_position + Vector3.UP, Color(0.75, 0.9, 1.0), 60, 8.0, 0.4, 1.4, -9.0, false)
	Game.notify.emit("The Thing Below sinks into the deep. Gather its spoils, then take the helm to sail on.", Color(0.8, 1.0, 0.85))
	_phase = "after"
	helm.set_active(true)

func on_helm() -> void:
	if _phase == "after":
		helm.set_active(false)
		_party = [world.player] + world.companions.filter(func(c): return not (c as Actor).waiting and not (c as Actor).garrison and not (c as Actor).dead)
		_board()
		_sail_to(moor_pos, false)

## Back to Stoneford from the isle's jetty: a short sail out, then the long crossing in a fade.
func sail_home() -> void:
	if not can_sail():
		return
	voyaging = true
	_phase = "return"
	_party = [world.player] + world.companions.filter(func(c): return not (c as Actor).waiting and not (c as Actor).garrison)
	ship.visible = true
	_board()
	var t := 0.0
	var turn := 0.0
	while t < 6.0 and voyaging and not Input.is_action_just_pressed("ui_cancel"):
		var dt := get_process_delta_time()
		t += dt
		turn = minf(turn + dt * 0.35, 1.0)
		ship.rotation.y = lerp_angle(PI, 0.0, smoothstep(0.0, 1.0, turn))
		var fwd := ship.global_transform.basis.z
		ship.global_position += fwd * SAIL_SPEED * 0.7 * dt
		ship.global_position.y = SHIP_Y + sin(t * 1.1) * 0.12
		for i in _party.size():
			if is_instance_valid(_party[i]):
				(_party[i] as Actor).global_position = deck_point(SPOTS[i % SPOTS.size()])
		await get_tree().process_frame
	world.ui.fade_through(func():
		_land_party()
		_moor()
		ship.visible = true
		voyaging = false
		_phase = ""
		world.teleport_party(harbor.marrow_stand())
		Game.notify.emit("Stoneford", Color(0.85, 0.95, 1.0)))

func _process(_delta: float) -> void:
	# the party fell and woke at home mid-voyage: call it off
	if voyaging and world.player and not Sea.in_island_area(world.player.global_position):
		abort()

func abort() -> void:
	voyaging = false
	_phase = ""
	if squid and is_instance_valid(squid):
		squid.queue_free()
	squid = null
	for o in get_tree().get_nodes_in_group("enemies"):
		var e := o as Actor
		if e.group_id == "squid" and not e.dead:
			e.queue_free()
	world.boss_active = false
	if world.ui:
		world.ui.hide_boss()
	_land_party()
	_moor()

# ================================================================== camp, crown, wreck
func _prop(dir: String, nm: String, p: Vector3, yaw := 0.0, s := 1.0, collide := true, y_off := 0.0) -> Node3D:
	world.ox = 0.0
	world.oz = 0.0
	return world.prop(dir, nm, p.x, p.z, yaw, s, collide, y_off)

func _build_camp() -> void:
	var c := camp
	_prop("hex", "tent", c + Vector3(-7, 0, -5), 0.8, 7.0)
	_prop("hex", "tent", c + Vector3(-8, 0, 6), 2.2, 7.0)
	_prop("hex", "tent", c + Vector3(7, 0, -6), -0.6, 7.0)
	_prop("hex", "crate_A_big", c + Vector3(3, 0, 7), 0.3, 5.0)
	_prop("hex", "crate_B_small", c + Vector3(4.2, 0, 8), 1.0, 5.0)
	_prop("dungeon", "barrel_large", c + Vector3(-3, 0, 8.5), 0.0, 0.8)
	_prop("dungeon", "barrel_large", c + Vector3(-2, 0, 9.4), 0.0, 0.8)
	_prop("hex", "flag_red", c + Vector3(6, 0, 4), 0.0, 6.0, false)
	var fire := Fx.fire(1.1)
	world.ox = 0.0
	world.oz = 0.0
	world.put(fire, c.x, c.z)
	_chest("skerrow_camp", "chest", 5, c + Vector3(-9.5, 0, 0.5), PI * 0.5)

func _build_crown() -> void:
	var c := crown
	for i in 8:
		var a := i * TAU / 8.0 + 0.4
		if absf(angle_difference(a, PI * 0.5)) < 0.55:
			continue   # the path comes up from the camp in the south
		_prop("nature", "rocks_dark", c + Vector3(cos(a) * 9.5, 0, sin(a) * 9.5), randf() * TAU, 1.1, true, -0.5)
	_prop("dungeon", "chest_gold", c + Vector3(-2.5, 0, -3.0), 0.4, 1.0)
	_prop("dungeon", "chest_gold", c + Vector3(2.8, 0, -3.4), -0.3, 1.0)
	_prop("hex", "flag_red", c + Vector3(0, 0, -5.5), 0.0, 7.0, false)
	_chest("skerrow_hoard", "treasure", 6, c + Vector3(0.2, 0, -3.6), 0.0)
	var fire := Fx.fire(0.8)
	world.ox = 0.0
	world.oz = 0.0
	world.put(fire, c.x + 3.0, c.z + 3.0)

func _build_wreck() -> void:
	var w := Assets.inst("res://assets/sea/pirate_ship.glb")
	add_child(w)
	w.scale = Vector3.ONE * 0.8
	w.global_position = Vector3(wreck.x, Layout.WATER_Y - 3.2, wreck.z)
	w.rotation = Vector3(0.12, 0.35, 0.42)
	var b := Assets.box_body(w, Vector3(9.0, 4.0, 24.0), Vector3(0, 2.0, 0))
	b.set_meta("hull", true)
	_chest("skerrow_wreck", "chest", 5, wreck_land + Vector3(-6.0, 0, 3.0), 1.2)
	for i in 4:
		_prop("dungeon", "barrel_large", wreck_land + Vector3(-9.0 + i * 1.7, 0, -4.0 + (i % 2) * 2.5), randf() * TAU, 0.8)

func _chest(id: String, kind: String, lvl: int, p: Vector3, yaw: float) -> void:
	var tc := TreasureChest.new()
	tc.setup(id, lvl, Game.flags.get("chest_" + id, false), kind)
	add_child(tc)
	tc.global_position = Vector3(p.x, Sea.island_height(p.x, p.z), p.z)
	tc.rotation.y = yaw

func _scatter() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1717
	var trees := ["tree_1", "tree_2", "tree_3", "pine_2", "pine_4", "tree_5", "tree_4"]   # no twisted (red-leaved) trees
	var placed := 0
	for k in 900:
		if placed >= 70:
			break
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * Sea.ISLAND_R
		var x := I.x + cos(a) * r
		var z := I.z + sin(a) * r
		var h := Sea.island_height(x, z)
		if h < 1.8 or h > 13.0 or trail_dist(x, z) < 4.5 or not _clear(x, z, 14.0):
			continue
		var t: String = trees[rng.randi() % trees.size()]
		var s := rng.randf_range(0.9, 1.35)
		_prop("nature", t, Vector3(x, 0, z), rng.randf() * TAU, s, false, -0.15)
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.45 * s
		cyl.height = 5.0
		cs.shape = cyl
		cs.position.y = 2.5
		body.add_child(cs)
		add_child(body)
		body.global_position = Vector3(x, h, z)
		placed += 1
	for k in 34:
		var a := rng.randf() * TAU
		var r := Sea.shore_r(I.x + cos(a), I.z + sin(a)) * rng.randf_range(0.82, 1.02)
		var x := I.x + cos(a) * r
		var z := I.z + sin(a) * r
		if not _clear(x, z, 10.0) or trail_dist(x, z) < 4.0:
			continue
		_prop("nature", "rocks_dark" if k % 3 != 0 else "rock_1", Vector3(x, 0, z), rng.randf() * TAU, rng.randf_range(0.8, 1.5), true, -0.5)
	for k in 60:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * Sea.ISLAND_R * 0.9
		var x := I.x + cos(a) * r
		var z := I.z + sin(a) * r
		if Sea.island_height(x, z) < 1.4 or trail_dist(x, z) < 2.0 or not _clear(x, z, 9.0):
			continue
		_prop("nature", ["grass_tall", "fern", "grass_tall", "fern"][k % 4], Vector3(x, 0, z), rng.randf() * TAU, rng.randf_range(0.7, 1.1) * (0.25 if k % 4 == 1 else 1.0), false)

func _clear(x: float, z: float, r: float) -> bool:
	for c in [camp, crown, wreck_land]:
		if Vector2(x - c.x, z - c.z).length() < r + 4.0:
			return false
	return Vector2(x - dock_stand.x, z - dock_stand.z).length() > 26.0 or dock_stand == Vector3.ZERO

# ================================================================== spawners and hooks
func add_spawners(sp: Spawners) -> void:
	sp.add("sk_camp", ["pirate", "pirate", "pirate_gunner"], camp, 22.0, 6, 900.0, {"spread": 7.0, "group": "skerrow"})
	sp.add("sk_crown", ["pirate", "pirate_gunner"], crown + Vector3(0, 0, 6.0), 14.0, 2, 900.0, {"spread": 3.0, "group": "blackwake"})
	sp.add("sk_captain", ["pirate_captain"], crown + Vector3(0, 0, 1.0), 16.0, 1, 0.0, {"spread": 0.5, "group": "blackwake"})
	sp.add("sk_wreck", ["drowned", "drowned", "drowned_brute"], wreck_land, 18.0, 4, 900.0, {"spread": 6.0, "group": "wreck"})

func on_actor_died(a: Actor) -> void:
	match a.enemy_type:
		"giant_squid":
			on_squid_died(a)
		"pirate_captain":
			Game.flags["blackwake_dead"] = true
			Game.set_progress("skerrow", "blackwake", 1)
			if not Game.flags.get("got_saltmere_strongbox", false) and Game.count_item("saltmere_strongbox") == 0:
				world.drop_item(a.global_position + Vector3(0.8, 0, 0.6), Game.make_item("saltmere_strongbox", 0))
				Game.notify.emit("Blackwake falls. Something heavy and iron-bound slips from his coat...", Color(1.0, 0.85, 0.5))

class ShipBoard extends StaticBody3D:
	var sk: Skerrow
	var mode := "home"      # "home": the isle's jetty; "helm": at sea after the squid
	var active := true
	func _ready() -> void:
		collision_layer = 8
		collision_mask = 0
		if active:
			add_to_group("interactable")
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.6, 1.6, 1.6)
		cs.shape = bs
		cs.position.y = 0.8
		add_child(cs)
	func set_active(on: bool) -> void:
		active = on
		if on and not is_in_group("interactable"):
			add_to_group("interactable")
		elif not on and is_in_group("interactable"):
			remove_from_group("interactable")
	func interact_name() -> String:
		return "Sail back to Stoneford" if mode == "home" else "Take the helm: sail on to Skerrow"
	func interact_reach() -> float:
		return 3.0
	func interact(_by: Actor) -> void:
		if mode == "home":
			sk.sail_home()
		else:
			sk.on_helm()
