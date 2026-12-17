class_name Trap
extends Node3D
## v0.18: dungeon traps (Dad's notes: "tripwire rockfalls, poison-needle chests, pressure plates").
## A trap is hidden until the hero's Perception & Thievery spots it (a roll every half second while
## close). Spotted traps glow red with a label and can be disarmed with F (a chance, with XP);
## anyone in the party who blunders onto a hidden one sets it off.
##   "tripwire": a cord across a passage; crossing it brings the ceiling down (rockfall)
##   "plate":    a pressure plate; poisoned darts hiss out of the walls
##   "needle":   a poison needle in a chest lock (owned by the TreasureChest, fires when it opens)

var trap_id := ""
var kind := "plate"
var level := 3
var span := 3.0          # tripwire length
var detected := false
var armed := true
var _scan_t := 0.0
var _rearm_t := 0.0
var _meshes: Array[MeshInstance3D] = []
var _label: Label3D
var _settled := false
var _settle_frames := 0

const NAMES := {"tripwire": "Tripwire", "plate": "Pressure plate", "needle": "Poison needle"}

func setup(id_: String, kind_: String, lvl: int) -> void:
	trap_id = id_
	kind = kind_
	level = lvl
	var st: int = int(Game.flags.get("trap_" + trap_id, 0))
	armed = st == 0
	detected = st != 0
	name = "Trap_" + kind

func _ready() -> void:
	add_to_group("traps")
	_build()
	if detected:
		_mark()

func title() -> String:
	return NAMES.get(kind, "Trap")

## ---------------------------------------------------------------- visuals
func _mat(c: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

func _add(mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	add_child(mi)
	_meshes.append(mi)
	return mi

func _build() -> void:
	if kind == "tripwire":
		# a thin dark cord between two iron pegs, shin height: easy to miss in torchlight
		var cord := CylinderMesh.new()
		cord.top_radius = 0.012
		cord.bottom_radius = 0.012
		cord.height = span
		_add(cord, _mat(Color(0.2, 0.17, 0.13)), Vector3(0, 0.22, 0), Vector3(0, 0, PI * 0.5))
		for sx in [-1.0, 1.0]:
			var peg := CylinderMesh.new()
			peg.top_radius = 0.03
			peg.bottom_radius = 0.02
			peg.height = 0.32
			_add(peg, _mat(Color(0.3, 0.28, 0.27), 0.5), Vector3(sx * span * 0.5, 0.15, 0))
	elif kind == "needle":
		# a hair-thin needle poking out beside the lock
		var nd := CylinderMesh.new()
		nd.top_radius = 0.004
		nd.bottom_radius = 0.01
		nd.height = 0.12
		_add(nd, _mat(Color(0.5, 0.6, 0.4), 0.3), Vector3(0.12, 0.0, 0.0), Vector3(PI * 0.5, 0, 0))
	else:
		# a flagstone that sits a finger's width proud of the floor
		var slab := BoxMesh.new()
		slab.size = Vector3(1.1, 0.05, 1.1)
		_add(slab, _mat(Color(0.36, 0.34, 0.31)), Vector3(0, 0.025, 0))
		for i in 4:
			var hole := CylinderMesh.new()
			hole.top_radius = 0.025
			hole.bottom_radius = 0.025
			hole.height = 0.01
			_add(hole, _mat(Color(0.08, 0.07, 0.06)), Vector3(-0.3 + i * 0.2, 0.052, 0.38))

## Settle onto the (possibly lumpy) floor once physics has the interior.
func _settle() -> void:
	_settled = true
	var sp := get_world_3d().direct_space_state if is_inside_tree() else null
	if sp == null:
		return
	var from := global_position + Vector3.UP * 1.5
	var q := PhysicsRayQueryParameters3D.create(from, global_position + Vector3.DOWN * 1.5, 1)
	var base_y := global_position.y
	var hit := sp.intersect_ray(q)
	# a table or crate on top of it? slide to the nearest clear bit of floor
	if not hit.is_empty() and (hit["position"] as Vector3).y > base_y + 0.3 and kind == "plate":
		for off in [Vector3(1.2, 0, 0), Vector3(-1.2, 0, 0), Vector3(0, 0, 1.2), Vector3(0, 0, -1.2), Vector3(1.4, 0, 1.4), Vector3(-1.4, 0, -1.4), Vector3(1.4, 0, -1.4), Vector3(-1.4, 0, 1.4)]:
			var h2 := sp.intersect_ray(PhysicsRayQueryParameters3D.create(from + off, global_position + off + Vector3.DOWN * 1.5, 1))
			if not h2.is_empty() and (h2["position"] as Vector3).y < base_y + 0.3:
				global_position += off
				hit = h2
				break
	if not hit.is_empty() and (hit["position"] as Vector3).y < base_y + 0.4:
		global_position.y = (hit["position"] as Vector3).y

## Spotted: glow red and show a label (Dad: "highlighted when spotted").
func _mark() -> void:
	var hl := StandardMaterial3D.new()
	hl.albedo_color = Color(1.0, 0.25, 0.15) if armed else Color(0.5, 0.5, 0.5)
	hl.emission_enabled = true
	hl.emission = Color(1.0, 0.2, 0.1) if armed else Color(0.3, 0.3, 0.3)
	hl.emission_energy_multiplier = 1.6 if armed else 0.3
	for mi in _meshes:
		mi.material_overlay = hl
	if _label == null:
		_label = Label3D.new()
		_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_label.no_depth_test = true
		_label.font_size = 40
		_label.pixel_size = 0.006
		_label.outline_size = 10
		_label.position = Vector3(0, 0.9 if kind != "needle" else 0.8, 0)
		add_child(_label)
	_label.text = ("⚠ %s" % title()) if armed else ("%s (disarmed)" % title())
	_label.modulate = Color(1.0, 0.55, 0.4) if armed else Color(0.7, 0.7, 0.7)
	_label.visible = armed
	if kind == "needle":
		return   # the chest carries the prompt
	if armed and not is_in_group("interactable"):
		add_to_group("interactable")
	elif not armed and is_in_group("interactable"):
		remove_from_group("interactable")

func interact_name() -> String:
	return "Disarm %s (%d%%)" % [title().to_lower(), int(round(disarm_chance() * 100.0))]

func interact_reach() -> float:
	return 1.8

## ---------------------------------------------------------------- odds
static func thievery() -> float:
	return float(Game.skill_level("thievery"))

func spot_chance() -> float:
	return clampf(0.06 + 0.035 * thievery() - 0.012 * level, 0.015, 0.6)

func disarm_chance() -> float:
	return clampf(0.5 + 0.07 * thievery() - 0.05 * level, 0.12, 0.95)

func spot() -> void:
	if detected or not armed:
		return
	detected = true
	_mark()
	Game.add_skill_xp("thievery", 6.0 + 2.0 * level)
	Audio.play_at("item_misc_01", global_position, -6.0, 0.4)
	Fx.number(global_position + Vector3.UP * 1.2, "Trap spotted!", Color(1.0, 0.6, 0.35))
	Game.notify.emit("You spot a %s." % title().to_lower(), Color(1.0, 0.7, 0.4))

func interact(by: Actor) -> void:
	try_disarm(by)

## Returns true when the trap is now safe.
func try_disarm(by: Actor) -> bool:
	if not armed:
		return true
	if randf() < disarm_chance():
		armed = false
		detected = true
		Game.flags["trap_" + trap_id] = 1
		Game.add_skill_xp("thievery", 15.0 + 5.0 * level)
		Audio.play_at("chain_01", global_position, -6.0, 0.5)
		Fx.number(global_position + Vector3.UP * 1.0, "Disarmed", Color(0.7, 1.0, 0.6))
		_mark()
		Game.flags["traps_disarmed"] = int(Game.flags.get("traps_disarmed", 0)) + 1
		return true
	Game.add_skill_xp("thievery", 3.0)
	if randf() < 0.4:
		Game.notify.emit("Your hand slips - you set it off!", Color(1, 0.5, 0.4))
		trigger(by)
	else:
		Fx.number(global_position + Vector3.UP * 1.0, "Fumbled", Color(1, 0.8, 0.5))
	return false

## ---------------------------------------------------------------- springing
func _process(delta: float) -> void:
	if not _settled and kind != "needle":
		_settle_frames += 1
		if _settle_frames >= 3:
			_settle()
	if not armed or Game.world == null:
		return
	if _rearm_t > 0.0:
		_rearm_t -= delta
		return
	var w = Game.world
	var hero: Actor = w.player
	if hero == null or hero.dead:
		return
	var hd := hero.global_position.distance_to(global_position)
	if hd > 12.0:
		return
	# perception: a roll every half second within 6 m (better up close)
	if not detected and hd < (6.0 if kind != "needle" else 3.5):
		_scan_t -= delta
		if _scan_t <= 0.0:
			_scan_t = 0.5
			if randf() < spot_chance() * (1.4 if hd < 3.0 else 1.0):
				spot()
	if kind == "needle":
		return
	# who steps on it: the hero always; companions only while it's hidden (they step around a marked trap)
	var walkers: Array = [hero]
	if not detected:
		for c in w.companions:
			if c != null and is_instance_valid(c) and not c.dead and not c.waiting and not c.garrison:
				walkers.append(c)
	for a in walkers:
		if _touches(a):
			trigger(a)
			return

func _touches(a: Actor) -> bool:
	var lp := to_local(a.global_position)
	if absf(lp.y) > 1.0:
		return false
	if kind == "tripwire":
		return absf(lp.z) < 0.35 and absf(lp.x) < span * 0.5 and a.is_on_floor()
	return absf(lp.x) < 0.6 and absf(lp.z) < 0.6 and a.is_on_floor()

func trigger(by: Actor) -> void:
	if not armed:
		return
	Game.flags["traps_sprung"] = int(Game.flags.get("traps_sprung", 0)) + 1
	match kind:
		"tripwire":
			armed = false
			Game.flags["trap_" + trap_id] = 2
			_rockfall()
			for mi in _meshes:
				mi.visible = false
			if _label:
				_label.visible = false
			remove_from_group("interactable")
		"plate":
			_rearm_t = 3.0
			_darts(by)
		"needle":
			armed = false
			Game.flags["trap_" + trap_id] = 2
			_needle(by)

func _victims(c: Vector3, r: float) -> Array:
	var out: Array = []
	for o in get_tree().get_nodes_in_group("actors"):
		var a := o as Actor
		if a and not a.dead and a.global_position.distance_to(c) < r:
			out.append(a)
	return out

func _rockfall() -> void:
	var c := global_position
	Audio.play_at("mine", c, 2.0, 0.6)
	Audio.play_at("chain_01", c, -4.0, 0.4)
	Game.notify.emit("Click... the ceiling gives way!", Color(1, 0.55, 0.35))
	var rock := _mat(Color(0.45, 0.42, 0.38))
	for i in 7:
		var r := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = randf_range(0.25, 0.5)
		sm.height = sm.radius * 1.6
		sm.radial_segments = 7
		sm.rings = 4
		r.mesh = sm
		r.material_override = rock
		get_parent().add_child(r)
		var lx := randf_range(-1.2, 1.2)
		var land := to_global(Vector3(lx, sm.radius * 0.5, randf_range(-1.0, 1.0)))
		r.global_position = land + Vector3.UP * 4.5
		r.rotation = Vector3(randf(), randf(), randf()) * 3.0
		var tw := r.create_tween()
		tw.tween_interval(i * 0.05)
		tw.tween_property(r, "global_position", land, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		# v0.19: fallen rocks are solid, but only the ones off to the sides, so the passage stays open
		if absf(lx) > 0.75:
			var rad := sm.radius
			tw.tween_callback(func():
				var body := StaticBody3D.new()
				body.collision_layer = 1
				body.collision_mask = 0
				var cs := CollisionShape3D.new()
				var sh := SphereShape3D.new()
				sh.radius = rad * 0.9
				cs.shape = sh
				body.add_child(cs)
				r.add_child(body))
	get_tree().create_timer(0.5).timeout.connect(func():
		if not is_inside_tree():
			return
		Fx.dust(c + Vector3.UP * 0.3, 26, Color(0.55, 0.5, 0.45))
		if Game.world and Game.world.has_method("shake"):
			Game.world.shake(0.5)
		for a in _victims(c, 2.3):
			(a as Actor).take_damage(14.0 + 5.0 * level, null, "trap"))

func _darts(by: Actor) -> void:
	var c := global_position
	Audio.play_at("ui_click_002", c, 0.0, 0.1, 0.6)
	Audio.play_at("item_misc_03", c, -2.0, 0.3)
	Fx.number(c + Vector3.UP * 1.5, "Click!", Color(1, 0.8, 0.4))
	var mat := _mat(Color(0.3, 0.25, 0.2))
	for i in 3:
		var d := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.015
		cm.bottom_radius = 0.015
		cm.height = 0.35
		d.mesh = cm
		d.material_override = mat
		get_parent().add_child(d)
		var side := -1.0 if i % 2 == 0 else 1.0
		var from := c + global_transform.basis.x * side * 2.0 + Vector3(0, 1.0 + i * 0.15, randf_range(-0.3, 0.3))
		var to := c + Vector3(0, 1.0, 0)
		d.global_position = from
		d.look_at_from_position(from, to, Vector3.UP)
		d.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		var tw := d.create_tween()
		tw.tween_property(d, "global_position", to, 0.15)
		tw.tween_callback(d.queue_free)
	if by and is_instance_valid(by) and not by.dead:
		by.take_damage(8.0 + 3.0 * level, null, "trap")
		by.apply_poison(3.0 + level, 8.0)

func _needle(by: Actor) -> void:
	Audio.play_at("item_misc_01", global_position, -2.0, 0.6)
	Fx.number(global_position + Vector3.UP * 1.2, "A needle!", Color(0.5, 1.0, 0.4))
	if by and is_instance_valid(by) and not by.dead:
		by.take_damage(4.0 + 2.0 * level, null, "trap")
		by.apply_poison(4.0 + 1.5 * level, 10.0)
