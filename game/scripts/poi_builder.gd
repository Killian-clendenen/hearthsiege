class_name PoiBuilder
## Builds the generated points of interest: the goblin village, bear cave, troll camp,
## Moonfell Hollow, wolf dens, lesser dangers, the crypt (with its stairway, roof and
## exit portal), lootable containers and foraging spots.

static var w: World

static func build_all(world: World, rng: RandomNumberGenerator) -> void:
	w = world
	_goblin_village(rng)
	var bc := Layout.poi("bearcave")
	if not bc.is_empty():
		_bear_cave(bc, rng)
	var tc := Layout.poi("trolls")
	if not tc.is_empty():
		_troll_camp(tc, rng)
	var ww := Layout.poi("werewolves")
	if not ww.is_empty():
		_moonfell(ww, rng)
	for p in Layout.pois_of("wolfden"):
		_den(p, rng, true)
	for k in ["d_wolves", "d_bear"]:
		for p in Layout.pois_of(k):
			_den(p, rng, k == "d_wolves")
	for p in Layout.pois_of("d_goblins"):
		_scout_camp(p, rng)
	for p in Layout.pois_of("d_troll"):
		_troll_lair(p, rng)
	_crypt()

# ------------------------------------------------------------------ helpers
static func _face_road(c: Vector3) -> float:
	## Yaw (rotation of local +z) pointing at the nearest road, falling back to the village.
	var best := Vector2.INF
	var bd := 1e9
	var c2 := Vector2(c.x, c.z)
	for rd in Layout.roads:
		for pt in (rd["pts"] as PackedVector2Array):
			var d := pt.distance_to(c2)
			if d < bd and d > 8.0:
				bd = d
				best = pt
	var dir := (best - c2) if bd < 90.0 else Vector2(Layout.VILLAGE.x - c.x, Layout.VILLAGE.z - c.z)
	return atan2(dir.x, dir.y)

static func _l(c: Vector3, yaw: float, lx: float, lz: float) -> Vector3:
	var v := Basis(Vector3.UP, yaw) * Vector3(lx, 0, lz)
	return Vector3(c.x + v.x, 0, c.z + v.z)

static func _mi(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, shadows := true) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	if not shadows:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m

static func _body(parent: Node3D, shape: Shape3D, pos: Vector3, yaw := 0.0) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = shape
	b.add_child(cs)
	b.position = pos
	b.rotation.y = yaw
	parent.add_child(b)
	return b

static func container(id: String, kind: String, lvl: int, pos: Vector3, yaw: float) -> TreasureChest:
	var tc := TreasureChest.new()
	tc.setup(id, lvl, Game.flags.get("chest_" + id, false), kind)
	w.add_child(tc)
	tc.global_position = Vector3(pos.x, w.terrain.height_at(pos.x, pos.z) if pos.y == 0.0 else pos.y, pos.z)
	tc.rotation.y = yaw
	return tc

static func _bonfire(c: Vector3, s: float, sound := true) -> void:
	var bon := w.prop("nature", "bonfire", c.x, c.z, 0.0, s, false)
	var fire := Fx.fire(s / 4.0, true, 3.5)
	fire.position = Vector3(0, 0.08, 0)
	fire.scale = Vector3.ONE / s
	bon.add_child(fire)
	if sound:
		var snd := AudioStreamPlayer3D.new()
		snd.stream = Audio.streams.get("amb_fire")
		if snd.stream is AudioStreamOggVorbis:
			(snd.stream as AudioStreamOggVorbis).loop = true
		snd.unit_size = 6.0
		snd.max_distance = 35.0
		snd.autoplay = true
		snd.bus = "SFX"
		snd.position = Vector3(c.x, w.terrain.height_at(c.x, c.z) + 0.5, c.z)
		w.add_child(snd)

## Round hut: wattle wall, conical thatch roof and a dark doorway facing `face_yaw`.
static func _hut(c: Vector3, r: float, face_yaw: float, wall_tint := Color(0.75, 0.62, 0.45)) -> Node3D:
	var n := Node3D.new()
	w.add_child(n)
	n.position = Vector3(c.x, w.terrain.height_at(c.x, c.z) - 0.1, c.z)
	n.rotation.y = face_yaw
	var wall := CylinderMesh.new()
	wall.top_radius = r
	wall.bottom_radius = r * 1.05
	wall.height = 2.3
	wall.radial_segments = 14
	_mi(n, wall, Assets.pbr("wood", 0.6, wall_tint), Vector3(0, 1.15, 0))
	var roof := CylinderMesh.new()
	roof.top_radius = 0.08
	roof.bottom_radius = r * 1.35
	roof.height = r * 1.1
	roof.radial_segments = 14
	_mi(n, roof, w.build.mats["thatch"], Vector3(0, 2.3 + r * 0.55, 0))
	var door := BoxMesh.new()
	door.size = Vector3(1.1, 1.8, 0.2)
	_mi(n, door, Assets.flat(Color(0.03, 0.025, 0.02)), Vector3(0, 0.9, r * 1.0), false)
	var frame := BoxMesh.new()
	frame.size = Vector3(1.4, 0.16, 0.3)
	_mi(n, frame, w.build.mats["timber"], Vector3(0, 1.85, r * 1.0))
	var cyl := CylinderShape3D.new()
	cyl.radius = r * 1.05
	cyl.height = 3.0
	var b := StaticBody3D.new()
	b.collision_layer = 1
	var cs := CollisionShape3D.new()
	cs.shape = cyl
	cs.position.y = 1.5
	b.add_child(cs)
	n.add_child(b)
	return n

static func _post_mesh() -> Array:
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.2
	cyl.bottom_radius = 0.24
	cyl.height = 3.2
	cyl.radial_segments = 7
	var tip := CylinderMesh.new()
	tip.top_radius = 0.0
	tip.bottom_radius = 0.2
	tip.height = 0.6
	tip.radial_segments = 7
	var bark := Assets.pbr("bark", 0.5, Color(0.8, 0.7, 0.6))
	cyl.material = bark
	tip.material = bark
	return [[cyl, Transform3D(Basis(), Vector3(0, 1.6, 0))], [tip, Transform3D(Basis(), Vector3(0, 3.5, 0))]]

# ------------------------------------------------------------------ goblin village
static func _goblin_village(rng: RandomNumberGenerator) -> void:
	var c := Layout.CAMP
	var gy := _face_road(c)
	w.camp_gate_yaw = gy
	var R := 22.0
	# palisade ring of sharpened logs with a gate towards the road
	var xf := []
	var n := int(TAU * R / 0.48)
	var seg_start := -1
	var pts := []
	for i in n:
		var a := i * TAU / n
		var lv := Vector3(sin(a), 0, cos(a))
		var gate: bool = abs(wrapf(a, -PI, PI)) < 0.17
		if gate:
			continue
		var p := _l(c, gy, lv.x * R, lv.z * R)
		var h := w.terrain.height_at(p.x, p.z)
		xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1, rng.randf_range(0.85, 1.1), 1)), Vector3(p.x, h - 0.3, p.z)))
		pts.append(p)
	Assets.scatter_meshes(w, _post_mesh(), xf, true, 220.0)
	# colliders: one box per 8 posts
	var k := 0
	while k < pts.size() - 1:
		var e: int = min(k + 8, pts.size() - 1)
		var a: Vector3 = pts[k]
		var b: Vector3 = pts[e]
		if a.distance_to(b) < 6.0:
			var mid := (a + b) * 0.5
			var bs := BoxShape3D.new()
			bs.size = Vector3(a.distance_to(b) + 0.5, 3.6, 0.6)
			_body(w, bs, Vector3(mid.x, w.terrain.height_at(mid.x, mid.z) + 1.5, mid.z), atan2(-(b.z - a.z), b.x - a.x))
		k = e
	# gate towers and banners
	for sx in [-1.0, 1.0]:
		var gp := _l(c, gy, sx * 4.0, R)
		var tw := BoxMesh.new()
		tw.size = Vector3(1.2, 4.6, 1.2)
		var t := Node3D.new()
		w.put(t, gp.x, gp.z, gy)
		_mi(t, tw, Assets.pbr("bark", 0.6, Color(0.7, 0.6, 0.5)), Vector3(0, 2.3, 0))
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.2, 4.6, 1.2)
		_body(t, bs, Vector3(0, 2.3, 0))
		w.prop("hex", "flag_red", gp.x, gp.z, gy, 9.0, false, 4.4)
	var arch := Node3D.new()
	var ap := _l(c, gy, 0, R)
	w.put(arch, ap.x, ap.z, gy)
	var beam := BoxMesh.new()
	beam.size = Vector3(9.2, 0.4, 0.5)
	_mi(arch, beam, w.build.mats["timber"], Vector3(0, 4.0, 0))
	# central fire and the huts
	_bonfire(c, 6.0)
	var hut_a := [0.9, 1.75, 2.6, -0.9, -1.75, -2.6]
	for i in hut_a.size():
		var a: float = hut_a[i]
		var p := _l(c, gy, sin(a) * 13.5, cos(a) * 13.5)
		_hut(p, 2.4, gy + a + PI, Color(0.72, 0.6, 0.45) * rng.randf_range(0.85, 1.05))
	# chieftain's hut at the back, larger, with a skull banner
	var ch := _l(c, gy, 0, -15.0)
	_hut(ch, 3.6, gy, Color(0.6, 0.45, 0.35))
	w.prop("dungeon", "banner_shield_red", _l(c, gy, -2.2, -10.4).x, _l(c, gy, -2.2, -10.4).z, gy, 1.0, false)
	container("gob_chief_chest", "treasure", 3, _l(c, gy, 3.0, -10.6), gy + PI)
	# camp clutter + lootable crates and barrels
	w.prop("hex", "weaponrack", _l(c, gy, -4, 5).x, _l(c, gy, -4, 5).z, gy + 0.4, 6.0)
	w.prop("dungeon", "crates_stacked", _l(c, gy, 8, -4).x, _l(c, gy, 8, -4).z, gy, 0.8)
	w.prop("dungeon", "sword_shield_broken", _l(c, gy, 2.5, 3.5).x, _l(c, gy, 2.5, 3.5).z, 0.6, 0.8, false)
	w.prop("nature", "wood_log", _l(c, gy, 0, 4.2).x, _l(c, gy, 0, 4.2).z, gy + PI * 0.5, 0.45)
	w.prop("nature", "wood_log", _l(c, gy, -4, -1).x, _l(c, gy, -4, -1).z, gy + 0.3, 0.45)
	container("gob_crate1", "crate", 2, _l(c, gy, 9.5, 6.0), gy + 0.3)
	container("gob_crate2", "crate", 2, _l(c, gy, -9.0, 7.0), gy - 0.4)
	container("gob_barrel1", "barrel", 2, _l(c, gy, 7.0, -8.5), 0.0)
	container("gob_barrel2", "barrel", 2, _l(c, gy, -7.5, -8.0), 0.0)
	container("gob_bones", "bone_pile", 2, _l(c, gy, -15.0, -4.0), 0.0)
	var sp := _l(c, gy, 5.5, R + 4.0)
	w._sign(sp.x, sp.z, "GOBLIN\nVILLAGE", gy)

# ------------------------------------------------------------------ bear cave
static func _bear_cave(p: Dictionary, rng: RandomNumberGenerator) -> void:
	var c: Vector3 = p["pos"]
	var fy := _face_road(c)
	var rockm := Assets.pbr("rock", 0.25, Color(0.55, 0.52, 0.5))
	# the hill the cave is dug into
	var mound := Node3D.new()
	var mp := _l(c, fy, 0, -7.0)
	w.put(mound, mp.x, mp.z, fy)
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 20
	sm.rings = 10
	var hill := _mi(mound, sm, rockm, Vector3(0, -0.4, 0))
	hill.scale = Vector3(9.0, 6.0, 8.0)
	var mouth := BoxMesh.new()
	mouth.size = Vector3(4.6, 3.2, 0.4)
	_mi(mound, mouth, Assets.flat(Color(0.015, 0.012, 0.01)), Vector3(0, 1.3, 7.6), false)
	# steep-sided collider: nothing (bears included) can walk up onto the hill (v0.3.1)
	var ss := CylinderShape3D.new()
	ss.radius = 7.2
	ss.height = 12.0
	var hb := _body(mound, ss, Vector3(0, 0.0, -0.8))
	hb.set_meta("no_climb", true)
	hb.add_to_group("no_climb")
	for i in 7:
		var a := -1.3 + i * 0.43
		var rp := _l(c, fy, sin(a) * 9.5, -7.0 + cos(a) * 7.5)
		w.prop("nature", "rocks_dark", rp.x, rp.z, rng.randf() * TAU, rng.randf_range(0.8, 1.3), true, -0.4)
	container("bearcave_bones", "bone_pile", 2, _l(c, fy, -3.0, 1.0), 0.6)
	container("bearcave_bones2", "bone_pile", 3, _l(c, fy, 3.5, -0.5), 2.0)
	var sp := _l(c, fy, 6.0, 9.0)
	w._sign(sp.x, sp.z, "BEAR\nCAVE", fy)

# ------------------------------------------------------------------ troll camp
static func _troll_camp(p: Dictionary, rng: RandomNumberGenerator) -> void:
	var c: Vector3 = p["pos"]
	var fy := _face_road(c)
	_bonfire(c, 9.0)
	for i in 3:
		var a := PI * 0.6 + i * 0.6
		var tp := _l(c, fy, sin(a) * 10.0, cos(a) * 10.0)
		w.prop("nature", "tent", tp.x, tp.z, fy + a + PI, 0.34)
	for i in 6:
		var a := i * TAU / 6.0 + 0.3
		var rp := _l(c, fy, sin(a) * 15.0, cos(a) * 15.0)
		if abs(wrapf(a, -PI, PI)) < 0.6:
			continue
		w.prop("nature", "rocks_dark", rp.x, rp.z, rng.randf() * TAU, rng.randf_range(0.9, 1.4), true, -0.5)
	var seat := _l(c, fy, -4.0, -3.0)
	w.prop("nature", "rock_2", seat.x, seat.z, 0.4, 1.8)
	container("troll_hoard", "treasure", 4, _l(c, fy, 2.0, -8.5), fy)
	container("troll_bones1", "bone_pile", 3, _l(c, fy, 5.0, 2.0), 0.3)
	container("troll_bones2", "bone_pile", 3, _l(c, fy, -6.0, 4.0), 1.3)
	var sp := _l(c, fy, 4.0, 17.0)
	w._sign(sp.x, sp.z, "TROLL\nCAMP\n(trolls fear fire)", fy)

static func _troll_lair(p: Dictionary, rng: RandomNumberGenerator) -> void:
	var c: Vector3 = p["pos"]
	_bonfire(c, 6.0, false)
	for i in 4:
		var a := i * TAU / 4.0 + rng.randf()
		w.prop("nature", "rocks_dark", c.x + cos(a) * 8.0, c.z + sin(a) * 8.0, rng.randf() * TAU, 0.9, true, -0.5)
	container(p["id"] + "_chest", "chest", 3, c + Vector3(3, 0, -2), rng.randf() * TAU)

# ------------------------------------------------------------------ moonfell hollow
static func _moonfell(p: Dictionary, rng: RandomNumberGenerator) -> void:
	var c: Vector3 = p["pos"]
	var stone := Assets.pbr("stone", 0.5, Color(0.6, 0.62, 0.66))
	for i in 9:
		var a := i * TAU / 9.0
		var sp := c + Vector3(cos(a), 0, sin(a)) * 9.0
		var st := Node3D.new()
		w.put(st, sp.x, sp.z, -a, 1.0, -0.3)
		var bm := BoxMesh.new()
		bm.size = Vector3(1.1, rng.randf_range(2.4, 3.4), 0.6)
		var m := _mi(st, bm, stone, Vector3(0, bm.size.y * 0.5, 0))
		m.rotation.z = rng.randf_range(-0.08, 0.08)
		var bs := BoxShape3D.new()
		bs.size = bm.size
		_body(st, bs, Vector3(0, bm.size.y * 0.5, 0))
	var altar := Node3D.new()
	w.put(altar, c.x, c.z)
	var ab := BoxMesh.new()
	ab.size = Vector3(2.2, 0.8, 1.2)
	_mi(altar, ab, stone, Vector3(0, 0.4, 0))
	var moon := OmniLight3D.new()
	moon.light_color = Color(0.55, 0.65, 1.0)
	moon.light_energy = 3.5
	moon.omni_range = 22.0
	moon.position = Vector3(0, 2.5, 0)
	altar.add_child(moon)
	for i in 3:
		var a := 0.5 + i * TAU / 3.0
		var hp := c + Vector3(cos(a), 0, sin(a)) * 19.0
		_hut(hp, 2.0, atan2(c.x - hp.x, c.z - hp.z), Color(0.5, 0.5, 0.55))
		container("moon_urn%d" % i, "urn", 3, c + Vector3(cos(a + 0.35), 0, sin(a + 0.35)) * 17.0, 0.0)
	for i in 7:
		var a := rng.randf() * TAU
		var r := rng.randf_range(24.0, 30.0)
		w.prop("nature", "dead_tree_1" if i % 2 == 0 else "dead_tree_2", c.x + cos(a) * r, c.z + sin(a) * r, rng.randf() * TAU, rng.randf_range(0.8, 1.1), false)
	container("moon_chest", "chest", 4, c + Vector3(0, 0, -2.2), 0.0)
	var sgp := c + Vector3(0, 0, 12.0)
	w._sign(sgp.x + 3.0, sgp.z, "MOONFELL\nHOLLOW\nbeware the night", 0.0)

# ------------------------------------------------------------------ dens and camps
static func _den(p: Dictionary, rng: RandomNumberGenerator, wolves: bool) -> void:
	var c: Vector3 = p["pos"]
	for i in 5:
		var a := rng.randf() * TAU
		var r := rng.randf_range(5.0, 9.0)
		w.prop("nature", "rocks_pair" if i % 2 == 0 else "rocks_dark", c.x + cos(a) * r, c.z + sin(a) * r, rng.randf() * TAU, rng.randf_range(0.6, 1.0) * (1.0 if wolves else 1.3), true, -0.3)
	container(p["id"] + "_bones", "bone_pile", 2, c + Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-2, 2)), rng.randf() * TAU)

static func _scout_camp(p: Dictionary, rng: RandomNumberGenerator) -> void:
	var c: Vector3 = p["pos"]
	_bonfire(c, 4.5, false)
	w.prop("nature", "tent", c.x + 5.0, c.z - 2.0, rng.randf() * TAU, 0.22)
	w.prop("nature", "wood_log", c.x - 2.5, c.z + 1.0, 0.5, 0.4)
	container(p["id"] + "_crate", "crate", 2, c + Vector3(-3.5, 0, -3.0), 0.4)

# ------------------------------------------------------------------ crypt
static func _crypt() -> void:
	var P := Layout
	var fy := P.crypt_floor
	var cells := {}
	for r in P.CRYPT_TEMPLATE:
		var x: float = r[0]
		while x < r[2]:
			var z: float = r[1]
			while z < r[3]:
				cells[Vector2i(int(floor(x / 4.0)), int(floor(z / 4.0)))] = true
				z += 4.0
			x += 4.0
	w.dungeon_cells = cells
	var root := Node3D.new()
	root.name = "Crypt"
	w.add_child(root)
	var basis := P.crypt_basis
	var floors := ["floor_tile_large", "floor_tile_large", "floor_tile_large", "floor_tile_large_rocks", "floor_dirt_large"]
	var xf := {}
	for c in cells.keys():
		if c.y * 4 >= -12:
			continue   # the stairway section has its own steps
		var f: String = floors[abs(hash(c)) % floors.size()]
		if not xf.has(f):
			xf[f] = []
		xf[f].append(Transform3D(basis * Basis(Vector3.UP, (abs(hash(c * 3)) % 4) * PI * 0.5), P.cw(c.x * 4 + 2, c.y * 4 + 2, fy + 0.02)))
	for f in xf:
		Assets.scatter(root, Assets.model_path("dungeon", f), xf[f], false)
	# stairway: 16 stone steps from the surface down to the crypt floor
	var stone := Assets.pbr("stone", 0.5, Color(0.62, 0.6, 0.58))
	var steps := 16
	for k in steps:
		var z0 := -k * (P.RAMP_LEN / steps)
		var top := lerpf(P.crypt_top, fy, float(k) / steps)
		var bm := BoxMesh.new()
		bm.size = Vector3(8.0, 0.7, P.RAMP_LEN / steps + 0.02)
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.material_override = stone
		mi.basis = basis
		mi.position = P.cw(0, z0 - bm.size.z * 0.5, top - 0.33)
		root.add_child(mi)
	# walls on every boundary edge (the entrance edge stays open)
	var walls := ["wall", "wall", "wall", "wall_cracked", "wall", "wall_pillar"]
	var wall_xf := {}
	var torch_count := 0
	var dirs := [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]
	for c in cells.keys():
		for dv in dirs:
			var nb: Vector2i = c + dv
			if cells.has(nb):
				continue
			var center := Vector2(c.x * 4 + 2, c.y * 4 + 2)
			var e := center + Vector2(dv.x, dv.y) * 2.0
			if e.y > -1.0:
				continue
			var lyaw := 0.0 if dv.y != 0 else PI * 0.5
			var inward := -Vector3(dv.x, 0, dv.y)
			var wname: String = walls[abs(hash(c + dv * 7)) % walls.size()]
			if not wall_xf.has(wname):
				wall_xf[wname] = []
			var wp := P.cw(e.x, e.y, fy)
			var wb := basis * Basis(Vector3.UP, lyaw)
			wall_xf[wname].append(Transform3D(wb, wp))
			# taller collider so nothing can be pushed over the wall top near the stairs
			var bs := BoxShape3D.new()
			bs.size = Vector3(4.2, 6.0, 1.0)
			var b := _body(root, bs, wp + Vector3.UP * 3.0)
			b.basis = wb
			torch_count += 1
			if torch_count % 2 == 0 and e.y < -12.0:
				var wi := basis * inward
				var t := Assets.model("dungeon", "torch_mounted")
				t.position = wp + wi * 0.5 + Vector3.UP * 2.3
				t.rotation.y = atan2(wi.x, wi.z)
				root.add_child(t)
				var f := Fx.fire(0.45, true, 3.2)
				f.position = t.position + Vector3.UP * 0.55 + wi * 0.12
				root.add_child(f)
				var lt: OmniLight3D = f.get_child(1)
				lt.omni_range = 12.0
				lt.light_color = Color(1.0, 0.62, 0.32)
				if torch_count % 9 == 0:
					lt.set_meta("shadow", true)
					lt.set_meta("always", true)
					w.night_lights.append(lt)
	for wn in wall_xf:
		Assets.scatter(root, Assets.model_path("dungeon", wn), wall_xf[wn], true)
	# pillars on outer corners to hide seams
	var pxf := []
	var corners := {}
	for c in cells.keys():
		for cx in [0, 1]:
			for cz in [0, 1]:
				var v := Vector2i(c.x + cx, c.y + cz)
				var n := 0
				for ox in [-1, 0]:
					for oz in [-1, 0]:
						if cells.has(Vector2i(v.x + ox, v.y + oz)):
							n += 1
				if (n == 1 or n == 3) and v.y * 4 < -1:
					pxf.append(Transform3D(basis, P.cw(v.x * 4, v.y * 4, fy)))
	Assets.scatter(root, Assets.model_path("dungeon", "pillar"), pxf, true)
	# roof slabs over every room: earth on top (walkable on the mound), dark inside
	var roofm := Assets.pbr("forest", 0.35, Color(0.62, 0.6, 0.5))
	for r in P.CRYPT_TEMPLATE:
		var x0: float = r[0] - 1.0
		var x1: float = r[2] + 1.0
		var z0: float = r[1] - 1.0
		var z1: float = min(r[3] + 1.0, -P.RAMP_LEN)
		if z1 <= z0:
			continue
		var bm := BoxMesh.new()
		bm.size = Vector3(x1 - x0, 0.7, z1 - z0)
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.material_override = roofm
		mi.basis = basis
		mi.position = P.cw((x0 + x1) * 0.5, (z0 + z1) * 0.5, P.crypt_top)
		root.add_child(mi)
		w.crypt_roofs.append(mi)
		var b := StaticBody3D.new()
		b.collision_layer = 64
		b.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = bm.size
		cs.shape = bs
		b.add_child(cs)
		b.basis = basis
		b.position = mi.position
		root.add_child(b)
	# low parapets along the open stairway so nobody wanders into the pit by accident
	for sx in [-5.2, 5.2]:
		var pm := BoxMesh.new()
		pm.size = Vector3(0.6, 0.9, P.RAMP_LEN)
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		mi.material_override = stone
		mi.basis = basis
		mi.position = P.cw(sx, -P.RAMP_LEN * 0.5, P.crypt_top + 0.35)
		root.add_child(mi)
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.6, 1.6, P.RAMP_LEN)
		var b := _body(root, bs, mi.position + Vector3.UP * 0.35)
		b.basis = basis
	# entrance dressing
	for sx in [-5.2, 5.2]:
		var pp := P.cw(sx, 1.0)
		w.prop("dungeon", "pillar_decorated", pp.x, pp.z, P.crypt_yaw(0.0), 1.0)
		var ef := Fx.fire(0.6, true, 3.0)
		var fp := P.cw(sx, 2.6)
		w.put(ef, fp.x, fp.z, 0, 1.0, 2.6)
	var sg := P.cw(-7.5, 5.0)
	w._sign(sg.x, sg.z, "HOLLOWMERE\nCRYPT", P.crypt_yaw(0.3))
	# room dressing (old absolute crypt coords + 196 = crypt-local z)
	var deco := [
		["barrel_large", -14, -34, 0.0], ["barrel_small_stack", -13.5, -37, 0.4], ["box_stacked", 14, -54, 0.2],
		["rubble_half", 12, -35, 1.0], ["sword_shield_broken", -6, -48, 0.3], ["pillar_decorated", -8, -44, 0.0], ["pillar_decorated", 8, -44, 0.0],
		["trunk_large_A", -57, -32, 1.57], ["shelves", -58, -50, 1.57], ["candle_triple", -50, -30.5, 0.0],
		["rubble_large", -44, -58, 0.4], ["table_long_decorated_A", 42, -34, 0.0], ["stool", 40.5, -36, 0.0], ["shelf_small_candles", 50.5, -30, -1.57],
		["banner_triple_blue", 42, -28.6, 0.0], ["coin_stack_large", 46, -54, 0.0], ["pillar", 36, -42, 0.0], ["pillar", 48, -42, 0.0],
		["pillar_decorated", -12, -80, 0.0], ["pillar_decorated", 12, -80, 0.0], ["pillar_decorated", -12, -94, 0.0], ["pillar_decorated", 12, -94, 0.0],
		["banner_red", -6, -103.4, 0.0], ["banner_red", 6, -103.4, 0.0], ["banner_shield_red", 0, -103.4, 0.0], ["rubble_half", -16, -100, 0.7],
		["candle_triple", -2.5, -101, 0.0], ["candle_triple", 2.5, -101, 0.0], ["barrel_small", -17, -74, 0.0],
	]
	for d in deco:
		var nm: String = d[0]
		var wp := P.cw(d[1], d[2])
		var dp := w.prop("dungeon", nm, wp.x, wp.z, P.crypt_yaw(d[3]), 1.0, not (nm.begins_with("candle") or nm.begins_with("banner") or nm.begins_with("coin") or nm.begins_with("sword")))
		Assets.cutaway(dp)
	for bp in [Vector2(-9, -87), Vector2(9, -87), Vector2(0, -76)]:
		var wp := P.cw(bp.x, bp.y)
		var br := w.prop("dungeon", "column", wp.x, wp.z, 0.0, 1.0)
		Assets.cutaway(br)
		var bf := Fx.fire(1.0, true, 4.0)
		bf.position = Vector3(0, 1.6, 0)
		br.add_child(bf)
		var lt: OmniLight3D = bf.get_child(1)
		lt.omni_range = 16.0
		lt.light_color = Color(1.0, 0.68, 0.38)
	# walls and pillars between the camera and the party dither away (v0.3)
	Assets.cutaway(root)
	# soft shadowless fill light in every room so the crypt is readable between torches (v0.3)
	for r in P.CRYPT_TEMPLATE:
		var rw: float = r[2] - r[0]
		var rd: float = r[3] - r[1]
		var fl := OmniLight3D.new()
		fl.light_color = Color(1.0, 0.74, 0.5)
		fl.light_energy = 0.85
		fl.omni_range = maxf(rw, rd) * 0.72 + 5.0
		fl.omni_attenuation = 0.7
		fl.shadow_enabled = false
		fl.light_specular = 0.1
		fl.position = P.cw((r[0] + r[2]) * 0.5, minf((r[1] + r[3]) * 0.5, -20.0), fy + 3.6)
		fl.name = "CryptFill"
		fl.add_to_group("crypt_fill")
		root.add_child(fl)
	# treasure chests (as in v0.1) plus urns, sarcophagi and bone piles to search
	var loot := [
		["ossuary", "treasure", Vector2(-56, -44), PI * 0.5, 3], ["chapel", "treasure", Vector2(48, -50), -PI * 0.5, 4], ["throne", "treasure", Vector2(0, -100.5), 0.0, 5],
		["c_urn1", "urn", Vector2(-3.0, -16), 0.0, 2], ["c_urn2", "urn", Vector2(3.0, -17), 0.0, 2], ["c_urn3", "urn", Vector2(-3.0, -29), 0.0, 2], ["c_urn4", "urn", Vector2(3.0, -28), 0.0, 2],
		["c_sarc1", "sarcophagus", Vector2(-12, -52.5), 0.0, 3], ["c_sarc2", "sarcophagus", Vector2(12, -52.5), 0.0, 3],
		["c_bones1", "bone_pile", Vector2(-13, -35), 0.4, 2], ["c_bones2", "bone_pile", Vector2(13, -36), 1.2, 2],
		["c_bones3", "bone_pile", Vector2(-58, -32), 0.0, 3], ["c_bones4", "bone_pile", Vector2(-39, -57), 0.8, 3],
		["c_urn5", "urn", Vector2(-58, -58), 0.0, 3], ["c_urn6", "urn", Vector2(-39, -30), 0.0, 3], ["c_urn7", "urn", Vector2(-26, -46.5), 0.0, 2],
		["c_sarc3", "sarcophagus", Vector2(36, -31), PI * 0.5, 3], ["c_urn8", "urn", Vector2(50, -30), 0.0, 3], ["c_urn9", "urn", Vector2(34, -54), 0.0, 3],
		["c_bones5", "bone_pile", Vector2(24, -38), 0.0, 3], ["c_urn10", "urn", Vector2(-3, -64), 0.0, 3], ["c_urn11", "urn", Vector2(3, -66), 0.0, 3],
		["c_sarc4", "sarcophagus", Vector2(-17, -82), PI * 0.5, 4], ["c_sarc5", "sarcophagus", Vector2(17, -82), PI * 0.5, 4],
		["c_urn12", "urn", Vector2(-17, -101), 0.0, 4], ["c_urn13", "urn", Vector2(17, -101), 0.0, 4], ["c_bones6", "bone_pile", Vector2(-15, -90), 0.5, 4],
	]
	for t in loot:
		container(t[0], t[1], t[4], P.cw(t[2].x, t[2].y, fy), P.crypt_yaw(t[3]))
	if Game.flags.get("boss_dead", false):
		open_exit_portal(false)

## Glowing portal in the throne room that takes the party back to the crypt entrance.
static func open_exit_portal(fx := true) -> void:
	if w.exit_portal and is_instance_valid(w.exit_portal):
		return
	var portal := ExitPortal.new()
	w.add_child(portal)
	portal.global_position = Layout.cw(0, -90, Layout.crypt_floor)
	portal.rotation.y = Layout.crypt_yaw(0.0)
	w.exit_portal = portal
	if fx:
		Fx.burst(portal.global_position + Vector3.UP * 1.5, Color(0.5, 0.8, 1.0), 40, 4.0, 0.3, 1.0, -1.0)
		Game.notify.emit("A portal shimmers open in the throne room - it leads back to the surface.", Color(0.6, 0.85, 1.0))

# ------------------------------------------------------------------ foraging
static func build_forage(world: World, rng: RandomNumberGenerator) -> void:
	w = world
	var B := Layout.Biome
	var table := {
		B.MEADOW: [["herb", 3], ["carrot", 2], ["turnip", 2], ["berries", 2], ["apple", 1], ["pumpkin", 1], ["wheat", 1]],
		B.FOREST: [["berries", 4], ["mushroom", 3], ["herb", 2], ["apple", 1]],
		B.DEEP: [["mushroom", 4], ["moonpetal", 2], ["berries", 1]],
		B.HILLS: [["herb", 3], ["berries", 2], ["turnip", 1]],
		B.MARSH: [["herb", 2], ["mushroom", 2], ["moonpetal", 1]],
	}
	var idx := 0
	var tries := 0
	var target := 260 if not w.build_quick else 120
	while idx < target and tries < 6000:
		tries += 1
		var x := rng.randf_range(Layout.X_MIN + 25.0, Layout.X_MAX - 25.0)
		var z := rng.randf_range(Layout.Z_MIN + 25.0, Layout.Z_MAX - 25.0)
		var roll := rng.randi()
		if Layout.height(x, z) < Layout.WATER_Y + 0.3 or not w.clear_spot(x, z, 1.0, 3.5):
			continue
		if w.terrain.normal_at(x, z).y < 0.8:
			continue
		var opts: Array = table[Layout.biome_at(x, z)]
		var tot := 0
		for o in opts:
			tot += int(o[1])
		var pick := roll % tot
		var kind: String = opts[0][0]
		for o in opts:
			pick -= int(o[1])
			if pick < 0:
				kind = o[0]
				break
		_forage_at(kind, x, z, idx)
		idx += 1
	# Moonfell Hollow always has moonpetal; a wheat field and pumpkin patch by the windmill
	var ww := Layout.poi("werewolves")
	if not ww.is_empty():
		for i in 5:
			var a := i * TAU / 5.0 + 0.3
			_forage_at("moonpetal", ww["pos"].x + cos(a) * 5.0, ww["pos"].z + sin(a) * 5.0, idx)
			idx += 1
	var wm := Layout.WINDMILL
	for i in 6:
		_forage_at("wheat", wm.x + 8.0 + (i % 3) * 2.2, wm.z - 3.0 + (i / 3) * 2.2, idx)
		idx += 1
	for i in 3:
		_forage_at("pumpkin", wm.x - 8.0 + i * 2.4, wm.z + 7.0, idx)
		idx += 1

static func _forage_at(kind: String, x: float, z: float, idx: int) -> ForageNode:
	var f := ForageNode.new()
	f.setup(kind, idx)
	f.position = Vector3(x, w.terrain.height_at(x, z) - (0.05 if kind != "carrot" else 0.0), z)
	w.add_child(f)
	w.forage.append(f)
	return f
