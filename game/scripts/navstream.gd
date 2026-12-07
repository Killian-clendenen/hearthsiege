class_name NavStream
extends Node
## Streams navigation-mesh tiles around the player. Each 48 m tile is baked asynchronously from
## hand-built source geometry: the terrain grid for that tile plus box/cylinder stand-ins for the
## static colliders found there (houses, rocks, trees, walls). Far tiles are dropped again, so the
## big procedural map never needs one huge bake.

const TILE := 48.0
const RADIUS := 2          # tiles kept in each direction around the player
const BORDER := 3.2

var world: World
var tiles := {}            # Vector2i -> {region, baking, dirty}
var busy := 0
var stopping := false     # set before the world is freed so no new bakes start
var ready_tiles := 0
var _box_cache := {}

const IKEY := 10000         # interiors (x > 1000) bake as one region each: key (IKEY + n, 0)

func tile_of(p: Vector3) -> Vector2i:
	if p.x > 1000.0:
		return Vector2i(IKEY + int(round((p.x - Landmarks.IX) / 420.0)), 0)
	return Vector2i(int(floor(p.x / TILE)), int(floor(p.z / TILE)))

## Ground rectangle a tile covers (an interior key covers its whole interior).
func tile_rect(t: Vector2i) -> Rect2:
	if t.x >= IKEY:
		return Rect2(Landmarks.IX + (t.x - IKEY) * 420.0 - 60.0, -60.0, 180.0, 180.0)
	return Rect2(t.x * TILE, t.y * TILE, TILE, TILE)

func _ready() -> void:
	var map := world.get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, 0.4)
	NavigationServer3D.map_set_cell_height(map, 0.25)

func is_ready_at(p: Vector3) -> bool:
	var t := tile_of(p)
	return tiles.has(t) and tiles[t]["baked"]

## Called every frame with the player position.
func update(p: Vector3) -> void:
	if stopping:
		return
	var c := tile_of(p)
	var want := []
	if c.x >= IKEY:
		want.append(c)
	for dx in range(-RADIUS, RADIUS + 1):
		for dz in range(-RADIUS, RADIUS + 1):
			if c.x >= IKEY:
				break
			want.append(Vector2i(c.x + dx, c.y + dz))
	want.sort_custom(func(a, b): return (a - c).length_squared() < (b - c).length_squared())
	for t in want:
		if busy >= 2:
			break
		if not tiles.has(t):
			_start_tile(t)
		elif tiles[t]["dirty"] and not tiles[t]["baking"]:
			_bake(t)
	for t in tiles.keys():
		if abs(t.x - c.x) > RADIUS + 1 or abs(t.y - c.y) > RADIUS + 1:
			if not tiles[t]["baking"]:
				tiles[t]["region"].queue_free()
				tiles.erase(t)

## Marks tiles overlapping a rectangle for rebaking (after building on the plot).
func invalidate(r: Rect2) -> void:
	for t in tiles:
		var tr := tile_rect(t).grow(BORDER)
		if tr.intersects(r):
			tiles[t]["dirty"] = true

func _start_tile(t: Vector2i) -> void:
	var nr := NavigationRegion3D.new()
	var nm := NavigationMesh.new()
	nm.cell_size = 0.4
	nm.cell_height = 0.25
	nm.agent_radius = 0.4
	nm.agent_height = 2.0
	nm.agent_max_climb = 0.5
	nm.agent_max_slope = 46.0
	# interiors: border 0 so tile seams through rooms stay walkable
	var rr := tile_rect(t)
	# an interior is baked whole, so it needs no border for seams
	nm.border_size = 0.0 if t.x >= IKEY else BORDER
	nm.filter_baking_aabb = AABB(Vector3(rr.position.x, -60, rr.position.y), Vector3(rr.size.x, 160, rr.size.y))
	nr.navigation_mesh = nm
	world.add_child(nr)
	tiles[t] = {"region": nr, "baking": false, "dirty": true, "baked": false}
	if t.x >= IKEY:
		# an interior was usually built this very frame: let its bodies reach the physics space
		tiles[t]["baking"] = true
		busy += 1
		await get_tree().physics_frame
		await get_tree().physics_frame
		busy -= 1
		if not tiles.has(t) or tiles[t]["region"] != nr:
			return
		tiles[t]["baking"] = false
	_bake(t)

func _bake(t: Vector2i) -> void:
	var rec: Dictionary = tiles[t]
	rec["dirty"] = false
	rec["baking"] = true
	busy += 1
	var nr: NavigationRegion3D = rec["region"]
	var src := build_source(t)
	NavigationServer3D.bake_from_source_geometry_data_async(nr.navigation_mesh, src, func():
		busy -= 1
		if not is_instance_valid(nr):
			return
		rec["baking"] = false
		rec["baked"] = true
		nr.navigation_mesh = nr.navigation_mesh
		ready_tiles += 1)

func _box(size: Vector3) -> Array:
	var k := "%.2f_%.2f_%.2f" % [size.x, size.y, size.z]
	if not _box_cache.has(k):
		var b := BoxMesh.new()
		b.size = size
		_box_cache[k] = b.get_mesh_arrays()
	return _box_cache[k]

func build_source(t: Vector2i) -> NavigationMeshSourceGeometryData3D:
	var src := NavigationMeshSourceGeometryData3D.new()
	var rs := tile_rect(t)
	var x0 := rs.position.x - BORDER - 2.0
	var z0 := rs.position.y - BORDER - 2.0
	var x1 := rs.end.x + BORDER + 2.0
	var z1 := rs.end.y + BORDER + 2.0
	var st := Layout.STEP
	var i0 := clampi(int(floor((x0 - Layout.X_MIN) / st)), 0, Layout.N - 1)
	var i1 := clampi(int(ceil((x1 - Layout.X_MIN) / st)), 0, Layout.N - 1)
	var j0 := clampi(int(floor((z0 - Layout.Z_MIN) / st)), 0, Layout.N - 1)
	var j1 := clampi(int(ceil((z1 - Layout.Z_MIN) / st)), 0, Layout.N - 1)
	if i1 > i0 and j1 > j0:
		var ta: Array = world.terrain.grid_arrays(i0, j0, i1, j1, true)
		if (ta[Mesh.ARRAY_INDEX] as PackedInt32Array).size() > 0:
			src.add_mesh_array(ta, Transform3D.IDENTITY)
	# static colliders in the tile
	var space := world.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(x1 - x0, 140, z1 - z0)
	q.shape = bs
	q.transform = Transform3D(Basis(), Vector3((x0 + x1) * 0.5, 10, (z0 + z1) * 0.5))
	q.collision_mask = 1 | 16 | 64
	q.collide_with_areas = false
	var seen := {}
	for r in space.intersect_shape(q, 2048):
		var col = r["collider"]
		if col == null or seen.has(col) or not (col is StaticBody3D):
			continue
		seen[col] = true
		var body := col as StaticBody3D
		if body.has_meta("terrain") or body.has_meta("piece"):
			continue
		for cs in body.get_children():
			if not (cs is CollisionShape3D) or cs.disabled or cs.shape == null:
				continue
			var xf: Transform3D = (cs as CollisionShape3D).global_transform
			var sh: Shape3D = cs.shape
			if sh is BoxShape3D:
				src.add_mesh_array(_box((sh as BoxShape3D).size), xf)
			elif sh is CylinderShape3D:
				var c := sh as CylinderShape3D
				src.add_mesh_array(_box(Vector3(c.radius * 1.7, c.height, c.radius * 1.7)), xf)
			elif sh is CapsuleShape3D:
				var c2 := sh as CapsuleShape3D
				src.add_mesh_array(_box(Vector3(c2.radius * 1.7, c2.height, c2.radius * 1.7)), xf)
			elif sh is SphereShape3D:
				var r2: float = (sh as SphereShape3D).radius * 1.6
				src.add_mesh_array(_box(Vector3(r2, r2, r2)), xf)
			elif sh is ConcavePolygonShape3D:
				src.add_faces((sh as ConcavePolygonShape3D).get_faces(), xf)
			elif sh is ConvexPolygonShape3D:
				var pts := (sh as ConvexPolygonShape3D).points
				if pts.size() > 0:
					var bb := AABB(pts[0], Vector3.ZERO)
					for pt in pts:
						bb = bb.expand(pt)
					src.add_mesh_array(_box(bb.size), xf * Transform3D(Basis(), bb.get_center()))
	return src
