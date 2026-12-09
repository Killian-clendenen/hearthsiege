class_name Assets
## Model loading helpers: cached PackedScenes, mesh extraction for MultiMesh scattering and
## materials made from the staged PBR textures.

static var _scenes := {}
static var _meshes := {}
static var _mats := {}

static func scene(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = load(path)
	return _scenes[path]

static func inst(path: String) -> Node3D:
	if path.begins_with("human:"):
		return Humans.build(path.substr(6))
	if path.begins_with("ual:"):
		# v0.9: detailed monsters re-rigged onto the humans' skeleton, so they share the
		# Universal Animation Library clips (walks, swings, spells, deaths)
		var n: Node3D = scene("res://assets/monsters/%s.glb" % path.substr(4)).instantiate()
		var ap := AnimationPlayer.new()
		ap.name = "AnimationPlayer"
		n.add_child(ap)
		ap.add_animation_library("", Humans.library())
		_monster_mats(n)
		return n
	if path.begins_with("res://assets/monsters/") or path.begins_with("res://assets/sea/"):
		var m: Node3D = scene(path).instantiate()
		_monster_mats(m)
		return m
	return scene(path).instantiate()

## The v0.9 monster GLBs come out of Blender marked fully metallic, which turns their skin
## into a tinted mirror of the sky (red-brown skeletons); make the shared materials matte once.
static func _monster_mats(n: Node) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		for i in mesh.get_surface_count():
			var mat = mesh.surface_get_material(i)
			if mat is StandardMaterial3D and mat.metallic > 0.5:
				mat.metallic = 0.0
				mat.metallic_specular = 0.35
				mat.roughness = 0.82

static func model(dir: String, name: String) -> Node3D:
	var p := "res://assets/%s/%s.glb" % [dir, name]
	if not ResourceLoader.exists(p):
		p = "res://assets/%s/%s.gltf" % [dir, name]
	return inst(p)

static func model_path(dir: String, name: String) -> String:
	var p := "res://assets/%s/%s.glb" % [dir, name]
	if not ResourceLoader.exists(p):
		p = "res://assets/%s/%s.gltf" % [dir, name]
	return p

## Returns [[Mesh, Transform3D], ...] for every MeshInstance3D in a model (transforms relative to root).
static func meshes_of(path: String) -> Array:
	if _meshes.has(path):
		return _meshes[path]
	var n: Node3D = inst(path)
	var out := []
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D.IDENTITY
		var p: Node = mi
		while p != n and p != null:
			if p is Node3D:
				t = (p as Node3D).transform * t
			p = p.get_parent()
		out.append([(mi as MeshInstance3D).mesh, t])
	n.free()
	_meshes[path] = out
	return out

static func aabb_of(path: String) -> AABB:
	var a := AABB()
	var first := true
	for m in meshes_of(path):
		var b: AABB = (m[1] as Transform3D) * (m[0] as Mesh).get_aabb()
		a = b if first else a.merge(b)
		first = false
	return a

## One MultiMeshInstance3D per sub-mesh of the model, sharing the instance transforms.
static func scatter(parent: Node, path: String, xforms: Array, shadows: bool = true, vis_end: float = 0.0) -> Array:
	return scatter_meshes(parent, meshes_of(path), xforms, shadows, vis_end)

## Same as scatter() but with pre-resolved [mesh, local_xform] pairs (lets callers share
## modified meshes, e.g. trees with camera-fade materials, across many chunks).
static func scatter_meshes(parent: Node, meshes: Array, xforms: Array, shadows: bool = true, vis_end: float = 0.0) -> Array:
	var out := []
	if xforms.is_empty():
		return out
	for m in meshes:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m[0]
		mm.instance_count = xforms.size()
		for i in xforms.size():
			mm.set_instance_transform(i, (xforms[i] as Transform3D) * (m[1] as Transform3D))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if vis_end > 0.0:
			mmi.visibility_range_end = vis_end
			mmi.visibility_range_end_margin = 10.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		parent.add_child(mmi)
		out.append([mmi, m[1]])
	return out

## PBR material from staged textures (albedo/normal/rough[/ao]).
static func pbr(name: String, uv_scale: float = 1.0, tint: Color = Color.WHITE, triplanar: bool = true) -> StandardMaterial3D:
	var key := "%s_%s_%s_%s" % [name, uv_scale, tint.to_html(), triplanar]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/tex/%s_albedo.jpg" % name)
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = load("res://assets/tex/%s_normal.jpg" % name)
	if ResourceLoader.exists("res://assets/tex/%s_rough.jpg" % name):
		m.roughness_texture = load("res://assets/tex/%s_rough.jpg" % name)
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GRAYSCALE
	if ResourceLoader.exists("res://assets/tex/%s_ao.jpg" % name):
		m.ao_enabled = true
		m.ao_texture = load("res://assets/tex/%s_ao.jpg" % name)
		m.ao_light_affect = 0.4
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if triplanar:
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * uv_scale
	else:
		m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	_mats[key] = m
	return m

static func flat(c: Color, rough: float = 0.8, emission: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emission
	return m

## Set every mesh in a node tree to cast or not cast shadows.
static func set_shadows(n: Node, on: bool) -> void:
	for mi in n.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## A static box collider child.
static func box_body(parent: Node3D, size: Vector3, offset: Vector3 = Vector3.ZERO, layer: int = 1) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = offset
	b.add_child(cs)
	parent.add_child(b)
	return b

static func cyl_body(parent: Node3D, radius: float, height: float, layer: int = 1) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = radius
	s.height = height
	cs.shape = s
	cs.position.y = height * 0.5
	b.add_child(cs)
	parent.add_child(b)
	return b

## Swaps the opaque materials under `n` for the cutaway shader (dithers out geometry between
## the camera and the hero while the cut is on, i.e. in the crypt).
static var _cut_mats := {}
static func cutaway(n: Node) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh and mi.material_override == null:
			for i in mi.mesh.get_surface_count():
				var cm := _cut_mat(mi.get_active_material(i))
				if cm:
					mi.set_surface_override_material(i, cm)
	elif n is MultiMeshInstance3D:
		var mmi := n as MultiMeshInstance3D
		var mm := mmi.multimesh
		if mm and mm.mesh and mmi.material_override == null:
			var mesh: Mesh = mm.mesh.duplicate()
			var changed := false
			for i in mesh.get_surface_count():
				var cm := _cut_mat(mesh.surface_get_material(i))
				if cm:
					mesh.surface_set_material(i, cm)
					changed = true
			if changed:
				mm.mesh = mesh
	for c in n.get_children():
		cutaway(c)

static func _cut_mat(m: Material) -> Material:
	if not (m is BaseMaterial3D):
		return null
	var b := m as BaseMaterial3D
	if b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or b.emission_enabled:
		return null
	if _cut_mats.has(b):
		return _cut_mats[b]
	var s := ShaderMaterial.new()
	s.shader = load("res://shaders/cutaway.gdshader")
	s.set_shader_parameter("albedo_col", b.albedo_color)
	s.set_shader_parameter("use_tex", b.albedo_texture != null)
	if b.albedo_texture:
		s.set_shader_parameter("albedo_tex", b.albedo_texture)
	s.set_shader_parameter("roughness_v", b.roughness)
	s.set_shader_parameter("metallic_v", b.metallic)
	_cut_mats[b] = s
	return s

## v0.4: metal tint for crafted gear - a translucent metallic overlay on every mesh under n
## (bronze, iron, steel, silver), so one model reads as several material tiers.
static var _tints := {}
static func tint(n: Node, c: Color, meshes: Array = []) -> void:
	var key := c.to_html()
	if not _tints.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(c.r, c.g, c.b, 0.62)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.metallic = 0.85
		m.roughness = 0.32
		m.metallic_specular = 0.7
		_tints[key] = m
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if meshes.is_empty() or mi.name in meshes:
			(mi as MeshInstance3D).material_overlay = _tints[key]

static func untint(n: Node, meshes: Array = []) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if meshes.is_empty() or mi.name in meshes:
			(mi as MeshInstance3D).material_overlay = null
