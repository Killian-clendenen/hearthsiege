class_name Vegetation
extends Node3D
## Trees, rocks, grass and ground details for the procedural world. Trees and rocks are placed
## once per seed into ~100 m MultiMesh cells (so far cells are culled), each with a clickable
## ResourceNode collider. Grass and small details are streamed in 32/64 m chunks around the player.

const CELL := 100.0
const GRASS_CHUNK := 32.0
const DETAIL_CHUNK := 64.0
const B := Layout.Biome

var world: World
var trees: Array = []      # {pos, type, scale, yaw, alive, mm, mm_i, body}
var rocks: Array = []
var _faded := {}           # tree type -> [[mesh, local]] with camera-fade materials
var _grass_mesh: ArrayMesh
var grass_chunks := {}     # Vector2i -> Node3D
var detail_chunks := {}
var _queue: Array = []
var quick := false

const TREE_SETS := {
	0: ["tree_1", "tree_2", "tree_3", "tree_4", "tree_5"],
	1: ["tree_1", "tree_2", "tree_3", "tree_4", "tree_5", "pine_1", "pine_2", "pine_3", "pine_4", "pine_5"],
	2: ["pine_1", "pine_2", "pine_3", "pine_4", "pine_5", "pine_2", "pine_4", "twisted_tree", "dead_tree_1"],
	3: ["pine_1", "pine_2", "pine_3", "pine_4", "pine_5"],
	4: ["dead_tree_1", "dead_tree_2", "twisted_tree", "tree_3", "dead_tree_1"],
}
const DENSITY := {0: 0.05, 1: 0.42, 2: 0.74, 3: 0.12, 4: 0.2}
## Per-biome ground detail: [cumulative chance, model, min scale, max scale]
const DETAIL_TABLE := {
	0: [[0.3, "flowers", 0.5, 0.8], [0.45, "flower_group", 0.5, 0.8], [0.58, "bush_flowers", 0.5, 0.9], [0.68, "bush", 0.5, 0.9], [0.88, "grass_wispy", 0.6, 1.0], [1.0, "clover", 0.6, 1.0]],
	1: [[0.22, "fern", 0.18, 0.3], [0.36, "bush", 0.6, 1.0], [0.5, "mushrooms", 0.8, 1.4], [0.66, "grass_wispy", 0.6, 1.0], [0.76, "plant_curl", 0.25, 0.4], [0.88, "pebble", 1.0, 2.0], [1.0, "clover", 0.6, 1.0]],
	2: [[0.34, "fern", 0.2, 0.32], [0.46, "bush", 0.6, 1.0], [0.62, "mushrooms", 0.8, 1.4], [0.7, "mushroom_shelf", 0.6, 1.0], [0.8, "plant_curl", 0.25, 0.4], [0.92, "pebble", 1.0, 2.0]],
	3: [[0.4, "pebble", 1.2, 2.4], [0.6, "grass_wispy", 0.5, 0.9], [0.7, "rocks_pair", 0.3, 0.5], [0.85, "bush_3", 0.4, 0.7]],
	4: [[0.45, "grass_tall", 0.8, 1.4], [0.62, "mushrooms", 0.8, 1.2], [0.8, "fern", 0.2, 0.3], [0.9, "plant_curl", 0.25, 0.4]],
}
const ROCK_P := {0: 0.025, 1: 0.035, 2: 0.04, 3: 0.2, 4: 0.01}

func cell_of(x: float, z: float) -> Vector2i:
	return Vector2i(int(floor((x - Layout.X_MIN) / CELL)), int(floor((z - Layout.Z_MIN) / CELL)))

func build_static(rng: RandomNumberGenerator) -> void:
	_build_trees(rng)
	_build_rocks(rng)

func _tree_meshes(t: String) -> Array:
	if _faded.has(t):
		return _faded[t]
	var out := []
	for m in Assets.meshes_of("res://assets/nature/%s.glb" % t):
		var mesh := (m[0] as Mesh).duplicate() as Mesh
		for i in mesh.get_surface_count():
			var mat = mesh.surface_get_material(i)
			if mat is BaseMaterial3D:
				var m2 := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
				m2.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
				m2.distance_fade_min_distance = 6.0
				m2.distance_fade_max_distance = 13.0
				mesh.surface_set_material(i, m2)
		out.append([mesh, m[1]])
	_faded[t] = out
	return out

func _build_trees(rng: RandomNumberGenerator) -> void:
	var groups := {}     # "cx_cz_type" -> [xforms, indices]
	var step := 6.0 if not quick else 9.0
	var harvested := {}
	for i in Game.flags.get("harvested_trees", []):
		harvested[int(i)] = true
	var x := Layout.X_MIN + 30.0
	while x < Layout.X_MAX - 30.0:
		var z := Layout.Z_MIN + 30.0
		while z < Layout.Z_MAX - 30.0:
			var px := x + rng.randf_range(-2.6, 2.6)
			var pz := z + rng.randf_range(-2.6, 2.6)
			var roll := rng.randf()
			var pick := rng.randi()
			var s := rng.randf_range(1.0, 1.5)
			var yaw := rng.randf() * TAU
			z += step
			var b := Layout.biome_at(px, pz)
			var dens: float = DENSITY[b] + Layout.noise(px * 0.6, pz * 0.6) * 0.5
			if roll > dens:
				continue
			if not world.clear_spot(px, pz, 2.5, 6.0):
				continue
			var h := Layout.height(px, pz)
			if h < Layout.WATER_Y + 0.15:
				continue
			if world.terrain.normal_at(px, pz).y < 0.74:
				continue
			var set_: Array = TREE_SETS[b]
			var t: String = set_[pick % set_.size()]
			if t.begins_with("dead"):
				s *= 0.7
			elif t == "twisted_tree":
				s *= 0.85
			var idx := trees.size()
			var c := cell_of(px, pz)
			var key := "%d_%d_%s" % [c.x, c.y, t]
			if not groups.has(key):
				groups[key] = [[], []]
			var alive := not harvested.has(idx)
			var pos := Vector3(px, h - 0.15, pz)
			trees.append({"pos": pos, "type": t, "scale": s, "yaw": yaw, "alive": alive, "mm_i": groups[key][0].size(), "key": key})
			groups[key][0].append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * (s if alive else 0.0)), pos))
			if alive:
				var rb := ResourceNode.new()
				rb.kind = "tree"
				rb.index = idx
				rb.species = t
				rb.collision_layer = 1 | 32
				rb.collision_mask = 0
				var cs := CollisionShape3D.new()
				var cyl := CylinderShape3D.new()
				cyl.radius = 0.45 * s
				cyl.height = 5.0
				cs.shape = cyl
				cs.position.y = 2.5
				rb.add_child(cs)
				rb.position = Vector3(px, h, pz)
				add_child(rb)
				trees[idx]["body"] = rb
		x += step
	var mms := {}
	for key in groups:
		var t: String = (key as String).split("_", true, 2)[2]
		mms[key] = Assets.scatter_meshes(self, _tree_meshes(t), groups[key][0], true, 230.0)
	for tr in trees:
		tr["mm"] = mms[tr["key"]]

func _build_rocks(rng: RandomNumberGenerator) -> void:
	var rock_types := ["rock_1", "rock_2", "rocks_dark"]
	var groups := {}
	var hr := {}
	for i in Game.flags.get("harvested_rocks", []):
		hr[int(i)] = true
	var spots := []
	# guaranteed stone near the village for the first house
	for i in 8:
		var a := rng.randf() * TAU
		var p := Vector2(Layout.VILLAGE.x, Layout.VILLAGE.z) + Vector2(cos(a), sin(a)) * rng.randf_range(52, 84)
		spots.append(p)
	var x := Layout.X_MIN + 40.0
	while x < Layout.X_MAX - 40.0:
		var z := Layout.Z_MIN + 40.0
		while z < Layout.Z_MAX - 40.0:
			var p := Vector2(x + rng.randf_range(-4, 4), z + rng.randf_range(-4, 4))
			var roll := rng.randf()
			z += 10.0
			if roll < float(ROCK_P[Layout.biome_at(p.x, p.y)]):
				spots.append(p)
		x += 10.0
	for p in spots:
		var t: String = rock_types[rng.randi() % rock_types.size()]
		var sc := rng.randf_range(0.6, 0.95) if t != "rocks_dark" else rng.randf_range(0.45, 0.6)
		var yaw := rng.randf() * TAU
		if not world.clear_spot(p.x, p.y, 3.0, 5.0):
			continue
		var h := Layout.height(p.x, p.y)
		if h < Layout.WATER_Y + 0.2:
			continue
		var idx := rocks.size()
		var alive := not hr.has(idx)
		var c := cell_of(p.x, p.y)
		var key := "%d_%d_%s" % [c.x, c.y, t]
		if not groups.has(key):
			groups[key] = []
		var pos := Vector3(p.x, h - 0.2, p.y)
		rocks.append({"pos": pos, "type": t, "scale": sc, "yaw": yaw, "alive": alive, "mm_i": groups[key].size(), "key": key})
		groups[key].append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * (sc if alive else 0.0)), pos))
		if alive:
			var rb := ResourceNode.new()
			rb.kind = "rock"
			rb.index = idx
			rb.species = t
			rb.hp = 4
			rb.yield_min = 2
			rb.yield_max = 4
			rb.collision_layer = 1 | 32
			rb.collision_mask = 0
			var cs := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = 1.3 * sc * (1.6 if t == "rocks_dark" else 1.0)
			cyl.height = 2.0
			cs.shape = cyl
			cs.position.y = 1.0
			rb.add_child(cs)
			rb.position = Vector3(p.x, h, p.y)
			add_child(rb)
			rocks[idx]["body"] = rb
	var mms := {}
	for key in groups:
		var t: String = (key as String).split("_", true, 2)[2]
		mms[key] = Assets.scatter(self, "res://assets/nature/%s.glb" % t, groups[key], true, 200.0)
	for r in rocks:
		r["mm"] = mms[r["key"]]

# ------------------------------------------------------------------ streamed grass & details
func _grass() -> ArrayMesh:
	if _grass_mesh:
		return _grass_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for b in 9:
		var a := rng.randf() * TAU
		var off := Vector3(rng.randf_range(-0.22, 0.22), 0, rng.randf_range(-0.22, 0.22))
		var hgt := rng.randf_range(0.35, 0.75)
		var wid := rng.randf_range(0.05, 0.08)
		var bend := Vector3(cos(a + 1.3), 0, sin(a + 1.3)) * rng.randf_range(0.05, 0.22)
		var side := Vector3(cos(a), 0, sin(a)) * wid
		for sgm in 3:
			var t0 := float(sgm) / 3
			var t1 := float(sgm + 1) / 3
			var c0 := off + Vector3.UP * hgt * t0 + bend * t0 * t0
			var c1 := off + Vector3.UP * hgt * t1 + bend * t1 * t1
			var w0 := 1.0 - t0 * 0.85
			var w1 := 1.0 - t1 * 0.85
			var p := [c0 - side * w0, c0 + side * w0, c1 - side * w1, c1 + side * w1]
			var nrm := side.cross(Vector3.UP).normalized()
			for v in [[0, t0], [1, t0], [2, t1], [1, t0], [3, t1], [2, t1]]:
				st.set_normal(nrm)
				st.set_uv(Vector2(0, v[1]))
				st.add_vertex(p[v[0]])
	_grass_mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/grass.gdshader")
	_grass_mesh.surface_set_material(0, mat)
	return _grass_mesh

func _chunk_rng(c: Vector2i, salt: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([Layout.seed_value, c.x, c.y, salt])
	return r

## v0.13: story props (the sheep remains, the courier, reading tables) keep the grass off them.
var bare_spots: Array = []   # [Vector2 centre, radius]

func _ground_ok(x: float, z: float, margin: float) -> bool:
	for b in bare_spots:
		if Vector2(x, z).distance_to(b[0]) < float(b[1]) + margin:
			return false
	if Layout.plot_rect().grow(margin).has_point(Vector2(x, z)):
		return false
	if Layout.dungeon_dist(x, z) < 3.0 + margin:
		return false
	for lot in world.build.lots:
		if lot.contains_xz(Vector3(x, 0, z), margin):
			return false
	return true

func _make_grass_chunk(c: Vector2i) -> Node3D:
	var root := Node3D.new()
	var rng := _chunk_rng(c, 1)
	var x0 := c.x * GRASS_CHUNK
	var z0 := c.y * GRASS_CHUNK
	var per := 2.2 if not quick else 0.3
	var n := int(GRASS_CHUNK * GRASS_CHUNK * per)
	var xf := []
	for i in n:
		var x := x0 + rng.randf() * GRASS_CHUNK
		var z := z0 + rng.randf() * GRASS_CHUNK
		var r1 := rng.randf()
		var s := rng.randf_range(0.7, 1.35)
		var yaw := rng.randf() * TAU
		var sy := rng.randf_range(0.8, 1.3)
		var w := world.terrain.weights_at(x, z)
		var b := Layout.biome_at(x, z)
		var grassw: float = 1.0 - max(w.r * 1.3, max(w.g * 2.0, max(w.b * 2.0, w.a * 1.6)))
		if b == B.HILLS:
			grassw *= 0.55
		if grassw < 0.35 or r1 > grassw:
			continue
		var h := world.terrain.height_at(x, z)
		if h < Layout.WATER_Y + 0.2:
			continue
		if not _ground_ok(x, z, 0.3):
			continue
		if world.terrain.normal_at(x, z).y < 0.8:
			continue
		s *= 1.0 + Layout.noise(x * 3.0, z * 3.0) * 0.4
		if b == B.MEADOW:
			s *= 1.1
		xf.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s * sy, s)), Vector3(x, h - 0.02, z)))
	if xf.size() > 0:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _grass()
		mm.instance_count = xf.size()
		for i in xf.size():
			mm.set_instance_transform(i, xf[i])
		mm.visible_instance_count = int(xf.size() * Game.grass_density())
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = [45.0, 70.0, 100.0][Game.graphics]
		mmi.visibility_range_end_margin = 12.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		mmi.add_to_group("grass")
		root.add_child(mmi)
	return root

func _make_detail_chunk(c: Vector2i) -> Node3D:
	var root := Node3D.new()
	var rng := _chunk_rng(c, 2)
	var kinds := {}
	var x0 := c.x * DETAIL_CHUNK
	var z0 := c.y * DETAIL_CHUNK
	for i in 300:
		var x := x0 + rng.randf() * DETAIL_CHUNK
		var z := z0 + rng.randf() * DETAIL_CHUNK
		var r := rng.randf()
		var yaw := rng.randf() * TAU
		var r2 := rng.randf()
		var h := world.terrain.height_at(x, z)
		if h < Layout.WATER_Y + 0.3:
			continue
		var w := world.terrain.weights_at(x, z)
		if w.g > 0.3 or w.b > 0.3:
			continue
		if not _ground_ok(x, z, 1.0):
			continue
		var b := Layout.biome_at(x, z)
		var k := ""
		var s := 1.0
		for row in DETAIL_TABLE[b]:
			if r < float(row[0]):
				k = row[1]
				s = lerpf(row[2], row[3], r2)
				break
		if k == "bush":
			k = "bush_%d" % (1 + int(r2 * 7) % 3)
		if k == "":
			continue
		if k.begins_with("bush") and Vector2(x - Layout.VILLAGE.x, z - Layout.VILLAGE.z).length() < 16.0:
			continue
		if not kinds.has(k):
			kinds[k] = []
		kinds[k].append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Vector3(x, h - 0.05, z)))
	for k in kinds:
		var big: bool = k.begins_with("bush") or k == "fern" or k == "rocks_pair"
		for pair in Assets.scatter(root, "res://assets/nature/%s.glb" % k, kinds[k], big, [50.0, 80.0, 120.0][Game.graphics] * (1.6 if big else 1.0)):
			(pair[0] as Node).add_to_group("detail")
	return root

## Keeps grass/detail chunks loaded around `p`. Builds at most a couple of chunks per call.
func stream(p: Vector3, budget: int = 2, immediate := false) -> void:
	var gr: float = [60.0, 80.0, 110.0][Game.graphics]
	var dr: float = [70.0, 100.0, 140.0][Game.graphics]
	_stream_set(grass_chunks, GRASS_CHUNK, gr, p, true)
	_stream_set(detail_chunks, DETAIL_CHUNK, dr, p, false)
	_queue.sort_custom(func(a, b): return a[2] < b[2])
	var n := 0
	while not _queue.is_empty() and (immediate or n < budget):
		var q: Array = _queue.pop_front()
		var dict: Dictionary = grass_chunks if q[0] else detail_chunks
		if dict.has(q[1]) and dict[q[1]] == null:
			var node := _make_grass_chunk(q[1]) if q[0] else _make_detail_chunk(q[1])
			add_child(node)
			dict[q[1]] = node
			n += 1
	_queue.clear()

func _stream_set(dict: Dictionary, size: float, radius: float, p: Vector3, is_grass: bool) -> void:
	var c0 := Vector2i(int(floor((p.x - radius) / size)), int(floor((p.z - radius) / size)))
	var c1 := Vector2i(int(floor((p.x + radius) / size)), int(floor((p.z + radius) / size)))
	for cx in range(c0.x, c1.x + 1):
		for cz in range(c0.y, c1.y + 1):
			var c := Vector2i(cx, cz)
			var center := Vector2((cx + 0.5) * size, (cz + 0.5) * size)
			var d := center.distance_to(Vector2(p.x, p.z))
			if d > radius + size * 0.7:
				continue
			if not dict.has(c):
				dict[c] = null
			if dict[c] == null:
				_queue.append([is_grass, c, d])
	for c in dict.keys():
		var center := Vector2((c.x + 0.5) * size, (c.y + 0.5) * size)
		if center.distance_to(Vector2(p.x, p.z)) > radius + size * 1.6:
			if dict[c] != null:
				dict[c].queue_free()
			dict.erase(c)

## Drops streamed chunks (e.g. after building changes the plot or graphics settings change).
func reset_stream() -> void:
	for d in [grass_chunks, detail_chunks]:
		for c in d:
			if d[c] != null:
				d[c].queue_free()
		d.clear()
