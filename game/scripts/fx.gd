class_name Fx
## Small visual effects built from GPUParticles3D / meshes: hits, fire, heal, level-up, dust,
## wood chips, floating damage numbers and quick lights.

static func _root() -> Node:
	return Engine.get_main_loop().root.get_node("Main") if Engine.get_main_loop().root.has_node("Main") else Engine.get_main_loop().root

static var _quad: QuadMesh
static var _spark_mat: StandardMaterial3D

static func _particle_mat(color: Color, additive: bool = true, size: float = 0.15) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_color = color
	m.albedo_texture = _soft_tex()
	return m

static var _soft: GradientTexture2D
static func _soft_tex() -> Texture2D:
	if _soft == null:
		_soft = GradientTexture2D.new()
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5)
		_soft.fill_to = Vector2(1.0, 0.5)
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		_soft.gradient = g
		_soft.width = 64
		_soft.height = 64
	return _soft

## Generic one-shot burst.
static func burst(pos: Vector3, color: Color, amount: int = 16, speed: float = 4.0, size: float = 0.18, life: float = 0.6, gravity: float = -6.0, additive: bool = true, spread: float = 180.0, up: Vector3 = Vector3.UP) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.95
	var pm := ParticleProcessMaterial.new()
	pm.direction = up
	pm.spread = spread
	pm.initial_velocity_min = speed * 0.4
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0, gravity, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	var g := Gradient.new()
	g.set_color(0, Color(color, 1.0))
	g.set_color(1, Color(color.r, color.g, color.b, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = _particle_mat(Color.WHITE, additive)
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root().add_child(p)
	p.global_position = pos
	p.emitting = true
	p.get_tree().create_timer(life + 0.5).timeout.connect(p.queue_free)
	return p

static func hit(pos: Vector3, blood: bool = true) -> void:
	if blood:
		burst(pos, Color(0.55, 0.05, 0.03), 14, 3.5, 0.16, 0.5, -9.0, false)
	burst(pos, Color(1.0, 0.8, 0.5), 8, 5.0, 0.08, 0.25, -2.0, true)

static func bone_hit(pos: Vector3) -> void:
	burst(pos, Color(0.9, 0.88, 0.8), 12, 4.0, 0.12, 0.5, -10.0, false)

static func chips(pos: Vector3, wood: bool = true) -> void:
	var c := Color(0.55, 0.38, 0.2) if wood else Color(0.55, 0.55, 0.55)
	burst(pos, c, 14, 4.5, 0.14, 0.7, -12.0, false)

static func dust(pos: Vector3, amount: int = 12, color: Color = Color(0.6, 0.55, 0.45)) -> void:
	burst(pos, Color(color, 0.6), amount, 1.6, 0.9, 1.1, 0.2, false, 80.0)

static func fire_explosion(pos: Vector3, radius: float = 3.0) -> void:
	burst(pos, Color(1.0, 0.55, 0.15), 40, radius * 2.2, 0.7, 0.55, 1.5, true)
	burst(pos, Color(1.0, 0.85, 0.4), 20, radius * 1.4, 0.35, 0.35, 0.0, true)
	burst(pos, Color(0.15, 0.12, 0.1, 0.7), 14, 2.0, 1.4, 1.4, 1.2, false, 60.0)
	flash(pos, Color(1.0, 0.55, 0.2), 9.0, 10.0, 0.45)

static func heal(target: Node3D) -> void:
	var p := burst(target.global_position + Vector3.UP * 0.3, Color(0.4, 1.0, 0.5), 30, 1.2, 0.22, 1.2, 2.5, true, 30.0)
	(p.process_material as ParticleProcessMaterial).emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	(p.process_material as ParticleProcessMaterial).emission_ring_radius = 0.8
	(p.process_material as ParticleProcessMaterial).emission_ring_inner_radius = 0.6
	(p.process_material as ParticleProcessMaterial).emission_ring_height = 0.1
	(p.process_material as ParticleProcessMaterial).emission_ring_axis = Vector3.UP
	flash(target.global_position + Vector3.UP, Color(0.4, 1.0, 0.5), 3.0, 6.0, 0.6)

static func level_up(target: Node3D) -> void:
	var p := burst(target.global_position, Color(1.0, 0.85, 0.35), 60, 2.0, 0.2, 1.6, 4.0, true, 15.0)
	var pm := p.process_material as ParticleProcessMaterial
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_radius = 1.0
	pm.emission_ring_inner_radius = 0.9
	pm.emission_ring_height = 0.1
	pm.emission_ring_axis = Vector3.UP
	flash(target.global_position + Vector3.UP * 1.5, Color(1, 0.85, 0.4), 4.0, 8.0, 1.0)

static func flash(pos: Vector3, color: Color, energy: float, rng: float, time: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = false
	_root().add_child(l)
	l.global_position = pos
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, time)
	tw.tween_callback(l.queue_free)

## Floating combat text.
static func number(pos: Vector3, text: String, color: Color, big: bool = false) -> void:
	if not Game.damage_numbers:
		return
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0011 if big else 0.0008
	l.font = Game.font("bold")
	l.font_size = 48
	l.outline_size = 12
	l.modulate = color
	l.outline_modulate = Color(0, 0, 0, 0.85)
	_root().add_child(l)
	l.global_position = pos + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3))
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "global_position", l.global_position + Vector3.UP * 1.4, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.35)
	tw.chain().tween_callback(l.queue_free)

## Looping fire (torches, fireplace, bonfire). Returns the node; caller parents it.
static func fire(scale_: float = 1.0, light: bool = true, light_energy: float = 2.2) -> Node3D:
	var n := Node3D.new()
	var p := GPUParticles3D.new()
	p.amount = int(24 * scale_ + 8)
	p.lifetime = 0.8
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 12.0
	pm.initial_velocity_min = 0.6 * scale_
	pm.initial_velocity_max = 1.4 * scale_
	pm.gravity = Vector3(0, 1.5 * scale_, 0)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.12 * scale_
	pm.scale_min = 0.6
	pm.scale_max = 1.0
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.6))
	sc.add_point(Vector2(0.3, 1.0))
	sc.add_point(Vector2(1, 0.1))
	var sct := CurveTexture.new()
	sct.curve = sc
	pm.scale_curve = sct
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.7, 1.0])
	g.colors = PackedColorArray([Color(1, 0.9, 0.5, 1), Color(1, 0.55, 0.12, 1), Color(0.8, 0.2, 0.05, 0.6), Color(0.2, 0.05, 0.02, 0)])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.45, 0.45) * scale_
	q.material = _particle_mat(Color.WHITE, true)
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(p)
	if light:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.62, 0.3)
		l.light_energy = light_energy
		l.omni_range = 7.0 * scale_ + 3.0
		l.omni_attenuation = 1.4
		l.shadow_enabled = false
		l.position.y = 0.4 * scale_
		l.set_script(load("res://scripts/flicker.gd"))
		n.add_child(l)
	return n

## A thin glowing ring decal-ish mesh placed on the ground (selection / AoE marker).
static func ring_mesh(radius: float, color: Color, width: float = 0.08) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius - width
	tm.outer_radius = radius
	tm.rings = 48
	tm.ring_segments = 6
	mi.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 2.0
	mi.material_override = m
	mi.scale = Vector3(1, 0.15, 1)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
