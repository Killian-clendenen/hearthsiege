class_name ExitPortal
extends StaticBody3D
## Appears in the throne room once the Bone Warden falls. Walking into it (or clicking it)
## takes the whole party back up to the crypt entrance.

var cool := 1.5
var ring: MeshInstance3D

func _ready() -> void:
	collision_layer = 8
	collision_mask = 0
	add_to_group("interactable")
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 1.4
	sh.height = 3.0
	cs.shape = sh
	cs.position.y = 1.5
	add_child(cs)
	var t := TorusMesh.new()
	t.inner_radius = 1.25
	t.outer_radius = 1.5
	ring = MeshInstance3D.new()
	ring.mesh = t
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.5, 0.8, 1.0)
	m.emission_enabled = true
	m.emission = Color(0.4, 0.75, 1.0)
	m.emission_energy_multiplier = 3.0
	ring.material_override = m
	ring.rotation.x = PI * 0.5
	ring.position.y = 1.7
	add_child(ring)
	var disc := MeshInstance3D.new()
	var q := CylinderMesh.new()
	q.top_radius = 1.25
	q.bottom_radius = 1.25
	q.height = 0.02
	disc.mesh = q
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.4, 0.7, 1.0, 0.45)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.emission_enabled = true
	dm.emission = Color(0.3, 0.6, 1.0)
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.material_override = dm
	disc.rotation.x = PI * 0.5
	disc.position.y = 1.7
	add_child(disc)
	var l := OmniLight3D.new()
	l.light_color = Color(0.5, 0.8, 1.0)
	l.light_energy = 3.0
	l.omni_range = 10.0
	l.position.y = 1.7
	add_child(l)
	var label := Label3D.new()
	label.text = "To the surface"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 48
	label.pixel_size = 0.006
	label.position.y = 3.6
	label.modulate = Color(0.75, 0.9, 1.0)
	add_child(label)

func _process(delta: float) -> void:
	ring.rotation.y += delta * 0.8
	cool -= delta
	var w = Game.world
	if cool <= 0.0 and w and w.player and not w.player.dead:
		var p: Vector3 = w.player.global_position
		if Vector2(p.x - global_position.x, p.z - global_position.z).length() < 1.1:
			interact(w.player)

func interact_name() -> String:
	return "Return to the surface"

func interact_reach() -> float:
	return 2.5

func interact(_by: Actor) -> void:
	if cool > 0.0:
		return
	cool = 3.0
	if Game.world:
		Audio.play("ui_maximize_003", -4.0, 0.0)
		Game.world.teleport_party(Layout.crypt_outside() + Vector3(0, 0.3, 0))
		Game.flags["used_exit_portal"] = true
