class_name Terrain
extends Node3D
## Heightmap terrain: chunked meshes with a splat shader, one HeightMapShape3D collider and a
## ground-control texture that the shader, grass scatter and minimap all share.

const CHUNK := 40

var w: int
var d: int
var heights := PackedFloat32Array()
var control_img: Image
var control_tex: ImageTexture
var material: ShaderMaterial

func build() -> void:
	w = int(Layout.X_MAX - Layout.X_MIN) + 1
	d = int(Layout.Z_MAX - Layout.Z_MIN) + 1
	heights.resize(w * d)
	control_img = Image.create(w, d, false, Image.FORMAT_RGBA8)
	for iz in d:
		var z := Layout.Z_MIN + iz
		for ix in w:
			var x := Layout.X_MIN + ix
			heights[iz * w + ix] = Layout.height(x, z)
			var g := Layout.ground_weights(x, z)
			control_img.set_pixel(ix, iz, Color(g.x, g.y, g.z, 0))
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
	material.set_shader_parameter("bounds", Vector4(Layout.X_MIN - 0.5, Layout.Z_MIN - 0.5, w, d))
	for pair in [["grass", "grass"], ["dirt", "forest"], ["road", "dirt"], ["pave", "path"], ["rock", "rock"]]:
		material.set_shader_parameter(pair[0] + "_a", tex(pair[1] + "_albedo"))
		material.set_shader_parameter(pair[0] + "_n", tex(pair[1] + "_normal"))

func hgrid(ix: int, iz: int) -> float:
	return heights[clampi(iz, 0, d - 1) * w + clampi(ix, 0, w - 1)]

## Bilinear height at a world position.
func height_at(x: float, z: float) -> float:
	var fx := clampf(x - Layout.X_MIN, 0.0, w - 1.001)
	var fz := clampf(z - Layout.Z_MIN, 0.0, d - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var h00 := heights[iz * w + ix]
	var h10 := heights[iz * w + ix + 1]
	var h01 := heights[(iz + 1) * w + ix]
	var h11 := heights[(iz + 1) * w + ix + 1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)

func normal_at(x: float, z: float) -> Vector3:
	var hl := height_at(x - 1, z)
	var hr := height_at(x + 1, z)
	var hd := height_at(x, z - 1)
	var hu := height_at(x, z + 1)
	return Vector3(hl - hr, 2.0, hd - hu).normalized()

func weights_at(x: float, z: float) -> Color:
	var ix := clampi(int(round(x - Layout.X_MIN)), 0, w - 1)
	var iz := clampi(int(round(z - Layout.Z_MIN)), 0, d - 1)
	return control_img.get_pixel(ix, iz)

func _build_meshes() -> void:
	var cx := 0
	while cx < w - 1:
		var cz := 0
		while cz < d - 1:
			var ex := mini(cx + CHUNK, w - 1)
			var ez := mini(cz + CHUNK, d - 1)
			# skip chunks that are entirely inside the far rim (still render: they are the mountains)
			_chunk(cx, cz, ex, ez)
			cz += CHUNK
		cx += CHUNK

func _chunk(x0: int, z0: int, x1: int, z1: int) -> void:
	var nx := x1 - x0 + 1
	var nz := z1 - z0 + 1
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var tans := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	verts.resize(nx * nz)
	norms.resize(nx * nz)
	uvs.resize(nx * nz)
	tans.resize(nx * nz * 4)
	var i := 0
	for iz in range(z0, z1 + 1):
		for ix in range(x0, x1 + 1):
			var h := hgrid(ix, iz)
			verts[i] = Vector3(Layout.X_MIN + ix, h, Layout.Z_MIN + iz)
			var dx := hgrid(ix + 1, iz) - hgrid(ix - 1, iz)
			var dz := hgrid(ix, iz + 1) - hgrid(ix, iz - 1)
			norms[i] = Vector3(-dx, 2.0, -dz).normalized()
			var t := Vector3(2.0, dx, 0).normalized()
			tans[i * 4] = t.x
			tans[i * 4 + 1] = t.y
			tans[i * 4 + 2] = t.z
			tans[i * 4 + 3] = 1.0
			uvs[i] = Vector2(ix, iz)
			i += 1
	for iz in nz - 1:
		for ix in nx - 1:
			var a := iz * nx + ix
			var b := a + 1
			var c := a + nx
			var e := c + 1
			idx.append_array([a, b, c, b, e, c])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TANGENT] = tans
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, material)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.name = "Chunk_%d_%d" % [x0, z0]
	add_child(mi)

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
	body.add_child(cs)
	body.position = Vector3(Layout.X_MIN + (w - 1) * 0.5, 0, Layout.Z_MIN + (d - 1) * 0.5)
	body.set_meta("terrain", true)
	add_child(body)
