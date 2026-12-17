class_name Projectile
extends Node3D
## Crossbow bolts, magic sparks and fireballs. Homes on a target actor if given, otherwise flies
## straight; hits the first hostile actor it touches. Fireballs burst for area damage.

var source: Actor
var target: Actor
var dir := Vector3.FORWARD
var speed := 26.0
var damage := 5.0
var dkind := "ranged"
var ptype := "bolt"
var life := 2.0
var team := 0
var aoe := 0.0
var goal := Vector3.ZERO
var has_goal := false
var trail: GPUParticles3D

func setup(src: Actor, t: Actor, type_: String, dmg: float, kind_: String) -> void:
	source = src
	target = t
	ptype = type_
	damage = dmg
	dkind = kind_
	team = src.team
	match ptype:
		"bolt":
			speed = 34.0
			var m := Assets.model("weapons", "arrow")
			m.rotation.x = -PI / 2
			m.scale = Vector3.ONE * 0.9
			add_child(m)
		"skel_bolt":
			speed = 26.0
			var m := Assets.model("weapons", "Skeleton_Arrow")
			m.rotation.x = -PI / 2
			add_child(m)
		"spark", "dark_spark":
			speed = 22.0
			var c := Color(0.55, 0.75, 1.0) if ptype == "spark" else Color(0.6, 1.0, 0.4)
			_orb(c, 0.18)
		"hex_bolt":   # v0.19: the Green Hag's curse - poisons what it hits
			speed = 18.0
			dkind = "magic"
			_orb(Color(0.35, 1.0, 0.25), 0.24)
		"shadow_bolt":
			speed = 24.0
			dkind = "magic"
			_orb(Color(0.72, 0.3, 1.0), 0.22)
		"void_orb":
			speed = 16.0
			aoe = 3.0
			dkind = "magic"
			_orb(Color(0.55, 0.15, 0.95), 0.36)
		"fireball":
			speed = 20.0
			aoe = 3.2
			dkind = "fire"
			_orb(Color(1.0, 0.5, 0.15), 0.32)
		"boss_fire":
			speed = 15.0
			aoe = 2.6
			dkind = "fire"
			_orb(Color(0.5, 1.0, 0.4), 0.3)

func _orb(c: Color, r: float) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2
	mi.mesh = sm
	mi.material_override = Assets.flat(c, 0.2, 6.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = 2.5
	l.omni_range = 5.0
	add_child(l)
	trail = GPUParticles3D.new()
	trail.amount = 40
	trail.lifetime = 0.4
	trail.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.spread = 180
	pm.initial_velocity_min = 0.2
	pm.initial_velocity_max = 0.8
	pm.gravity = Vector3(0, 1.0, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.1
	var g := Gradient.new()
	g.set_color(0, Color(c, 1))
	g.set_color(1, Color(c.r, c.g * 0.5, c.b * 0.3, 0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	trail.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(r * 2.2, r * 2.2)
	q.material = Fx._particle_mat(Color.WHITE, true)
	trail.draw_pass_1 = q
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trail)

func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		_end(global_position, null)
		return
	if target != null and is_instance_valid(target) and not target.dead:
		var to := target.center() - global_position
		dir = dir.lerp(to.normalized(), clampf(delta * 10.0, 0, 1)).normalized()
	elif has_goal:
		var to := goal - global_position
		if to.length() < speed * delta * 1.2:
			global_position = goal
			_end(goal, null)
			return
		dir = to.normalized()
	var step := dir * speed * delta
	global_position += step
	if dir.length() > 0.01:
		look_at(global_position + dir, Vector3.UP if abs(dir.y) < 0.98 else Vector3.RIGHT)
	# hit actors
	for o in get_tree().get_nodes_in_group("actors"):
		var a := o as Actor
		if a.dead or a.team == team or a.team == Actor.Team.NEUTRAL:
			continue
		var d := Vector2(a.global_position.x - global_position.x, a.global_position.z - global_position.z).length()
		if d < a.radius + 0.35 and global_position.y > a.global_position.y - 0.2 and global_position.y < a.global_position.y + a.height + 0.3:
			_end(global_position, a)
			return
	# hit terrain / walls
	if Game.world:
		var gh: float = Game.world.ground_height(global_position)
		if global_position.y < gh + 0.05:
			_end(global_position, null)
			return

func _end(at: Vector3, hit: Actor) -> void:
	set_physics_process(false)
	if aoe > 0.0:
		Fx.fire_explosion(at, aoe)
		Audio.play_at("fire", at, 0.0)
		if Game.world:
			Game.world.shake(0.15)
		for o in get_tree().get_nodes_in_group("actors"):
			var a := o as Actor
			if a.dead or a.team == team or a.team == Actor.Team.NEUTRAL:
				continue
			var d := a.global_position.distance_to(at)
			if d < aoe + a.radius:
				var f := 1.0 - clampf(d / (aoe + a.radius), 0.0, 0.6)
				a.take_damage(damage * f, source if is_instance_valid(source) else null, dkind)
	elif hit != null:
		hit.take_damage(damage, source if is_instance_valid(source) else null, dkind)
		if ptype == "hex_bolt" and not hit.dead:
			hit.apply_poison(4.0, 6.0, source if is_instance_valid(source) else null)
			Fx.burst(at, Color(0.35, 1.0, 0.25), 14, 3.0, 0.2, 0.35, 0.0, true)
		if ptype == "spark" or ptype == "dark_spark" or ptype == "shadow_bolt":
			Fx.burst(at, {"spark": Color(0.6, 0.8, 1.0), "dark_spark": Color(0.6, 1.0, 0.4)}.get(ptype, Color(0.75, 0.4, 1.0)), 14, 3.0, 0.2, 0.35, 0.0, true)
	else:
		if ptype == "bolt" or ptype == "skel_bolt":
			Audio.play_at("chop", at, -14.0)
	queue_free()
