class_name Terrain
extends Node3D
## Heightmap terrain built from the seeded Layout grids (2 m spacing): chunked meshes with a splat
## shader and per-vertex biome tint, one scaled HeightMapShape3D collider and the shared
## ground-control texture (r forest dirt, g road, b paving, a rock).

const CHUNK := 32
const BLEND := 8.0            # metres of slope blended around a levelled homesite

var w: int
var d: int
var heights := PackedFloat32Array()
var control_img: Image
var control_tex: ImageTexture
var material: ShaderMaterial
var step := Layout.STEP

func build() -> void:
	w = Layout.N
	d = Layout.N
	# v0.4: start from the generated heights and re-level every homesite the player has dug
	heights = Layout.heights_orig.duplicate() if Layout.heights_orig.size() == w * d else Layout.heights.duplicate()
	for hs in Game.flags.get("homesites", []):
		_flatten_heights(Rect2(float(hs["x"]), float(hs["z"]), float(hs["size"]), float(hs["size"])), float(hs["h"]), BLEND)
	Layout.heights = heights
	control_img = Layout.control
	control_tex = ImageTexture.create_from_image(control_img)
	_make_material()
	_build_meshes()
	_build_collision()

func tex(name: String) -> Texture2D:
	return load("res://assets/tex/%s.jpg" % name)

func _make_material() -> void:
	material = ShaderMaterial.new()
	material.shader = load("res://shaders/terrain.gdshader")
	material.set_shader_parameter("control", control_tex)
	material.set_shader_parameter("bounds", Vector4(Layout.X_MIN - step * 0.5, Layout.Z_MIN - step * 0.5, w * step, d * step))
	for pair in [["grass", "grass"], ["dirt", "forest"], ["road", "dirt"], ["pave", "path"], ["rock", "rock"]]:
		material.set_shader_parameter(pair[0] + "_a", tex(pair[1] + "_albedo"))
		material.set_shader_parameter(pair[0] + "_n", tex(pair[1] + "_normal"))

func hgrid(ix: int, iz: int) -> float:
	return heights[clampi(iz, 0, d - 1) * w + clampi(ix, 0, w - 1)]

## Bilinear height at a world position.
func height_at(x: float, z: float) -> float:
	if x < -1000.0:
		return Sea.island_height(x, z)   # v0.10: Skerrow Isle and its sea, far west of the map
	var fx := clampf((x - Layout.X_MIN) / step, 0.0, w - 1.001)
	var fz := clampf((z - Layout.Z_MIN) / step, 0.0, d - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var i := iz * w + ix
	return lerpf(lerpf(heights[i], heights[i + 1], tx), lerpf(heights[i + w], heights[i + w + 1], tx), tz)

func normal_at(x: float, z: float) -> Vector3:
	var hl := height_at(x - 1, z)
	var hr := height_at(x + 1, z)
	var hd := height_at(x, z - 1)
	var hu := height_at(x, z + 1)
	return Vector3(hl - hr, 2.0, hd - hu).normalized()

func weights_at(x: float, z: float) -> Color:
	var ix := clampi(int(round((x - Layout.X_MIN) / step)), 0, w - 1)
	var iz := clampi(int(round((z - Layout.Z_MIN) / step)), 0, d - 1)
	return control_img.get_pixel(ix, iz)

func _build_meshes() -> void:
	var cx := 0
	while cx < w - 1:
		var cz := 0
		while cz < d - 1:
			_chunk(cx, cz, mini(cx + CHUNK, w - 1), mini(cz + CHUNK, d - 1))
			cz += CHUNK
		cx += CHUNK

## Builds the render mesh for a grid rectangle (also used for navigation source geometry).
func grid_mesh(x0: int, z0: int, x1: int, z1: int, for_nav := false) -> ArrayMesh:
	var arr := grid_arrays(x0, z0, x1, z1, for_nav)
	var m := ArrayMesh.new()
	if (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() > 0:
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

## Raw surface arrays for a grid patch (used directly for navmesh source geometry, so the
## baker never has to read meshes back from the GPU).
func grid_arrays(x0: int, z0: int, x1: int, z1: int, for_nav := false) -> Array:
	var nx := x1 - x0 + 1
	var nz := z1 - z0 + 1
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	verts.resize(nx * nz)
	var norms := PackedVector3Array()
	var tans := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	if not for_nav:
		norms.resize(nx * nz)
		uvs.resize(nx * nz)
		tans.resize(nx * nz * 4)
		cols.resize(nx * nz)
	var i := 0
	for iz in range(z0, z1 + 1):
		for ix in range(x0, x1 + 1):
			var h := hgrid(ix, iz)
			verts[i] = Vector3(Layout.X_MIN + ix * step, h, Layout.Z_MIN + iz * step)
			if not for_nav:
				var dx := (hgrid(ix + 1, iz) - hgrid(ix - 1, iz)) / step
				var dz := (hgrid(ix, iz + 1) - hgrid(ix, iz - 1)) / step
				norms[i] = Vector3(-dx, 2.0, -dz).normalized()
				var t := Vector3(2.0, dx, 0).normalized()
				tans[i * 4] = t.x
				tans[i * 4 + 1] = t.y
				tans[i * 4 + 2] = t.z
				tans[i * 4 + 3] = 1.0
				uvs[i] = Vector2(ix, iz)
				cols[i] = Layout.tint[clampi(iz, 0, d - 1) * w + clampi(ix, 0, w - 1)]
			i += 1
	for iz in nz - 1:
		for ix in nx - 1:
			var a := iz * nx + ix
			var b := a + 1
			var c := a + nx
			var e := c + 1
			if for_nav:
				# leave deep water out of the walkable mesh
				if verts[a].y < Layout.WATER_Y - 0.4 and verts[b].y < Layout.WATER_Y - 0.4 and verts[c].y < Layout.WATER_Y - 0.4 and verts[e].y < Layout.WATER_Y - 0.4:
					continue
			idx.append_array([a, b, c, b, e, c])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	if not for_nav:
		arr[Mesh.ARRAY_NORMAL] = norms
		arr[Mesh.ARRAY_TANGENT] = tans
		arr[Mesh.ARRAY_TEX_UV] = uvs
		arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	return arr

func _chunk(x0: int, z0: int, x1: int, z1: int) -> void:
	var m := grid_mesh(x0, z0, x1, z1)
	m.surface_set_material(0, material)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.name = "Chunk_%d_%d" % [x0, z0]
	add_child(mi)

## v0.4: level a rectangle to height h with a smooth ramp of `blend` metres around it.
func _flatten_heights(r: Rect2, h: float, blend: float) -> Rect2i:
	var i0 := clampi(int(floor((r.position.x - blend - Layout.X_MIN) / step)), 0, w - 1)
	var i1 := clampi(int(ceil((r.end.x + blend - Layout.X_MIN) / step)), 0, w - 1)
	var j0 := clampi(int(floor((r.position.y - blend - Layout.Z_MIN) / step)), 0, d - 1)
	var j1 := clampi(int(ceil((r.end.y + blend - Layout.Z_MIN) / step)), 0, d - 1)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var x := Layout.X_MIN + i * step
			var z := Layout.Z_MIN + j * step
			var dx := maxf(maxf(r.position.x - x, x - r.end.x), 0.0)
			var dz := maxf(maxf(r.position.y - z, z - r.end.y), 0.0)
			var dist := sqrt(dx * dx + dz * dz)
			if dist > blend:
				continue
			var t := 1.0 - smoothstep(0.0, blend, dist)
			var k := j * w + i
			heights[k] = lerpf(heights[k], h, t)
	return Rect2i(i0, j0, i1 - i0, j1 - j0)

## Levels a homesite in the live world: heights, the render chunks it touches and the collider.
func flatten(r: Rect2, h: float) -> void:
	var g := _flatten_heights(r, h, BLEND)
	Layout.heights = heights
	var cx := 0
	while cx < w - 1:
		var cz := 0
		while cz < d - 1:
			var cr := Rect2i(cx, cz, CHUNK, CHUNK)
			if cr.grow(1).intersects(g):
				var old := get_node_or_null("Chunk_%d_%d" % [cx, cz])
				if old:
					old.name = "old_chunk"
					old.queue_free()
				_chunk(cx, cz, mini(cx + CHUNK, w - 1), mini(cz + CHUNK, d - 1))
			cz += CHUNK
		cx += CHUNK
	var body := get_node_or_null("TerrainBody")
	if body:
		var hs := (body.get_child(0) as CollisionShape3D).shape as HeightMapShape3D
		hs.map_data = heights

func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var hs := HeightMapShape3D.new()
	hs.map_width = w
	hs.map_depth = d
	hs.map_data = heights
	cs.shape = hs
	cs.scale = Vector3(step, 1, step)
	body.add_child(cs)
	body.position = Vector3(Layout.X_MIN + (w - 1) * step * 0.5, 0, Layout.Z_MIN + (d - 1) * step * 0.5)
	body.set_meta("terrain", true)
	add_child(body)
