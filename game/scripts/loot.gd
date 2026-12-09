class_name LootDrop
extends StaticBody3D
## An item or gold pile lying on the ground. Click to pick it up (gold is collected on contact).

var item: Dictionary = {}
var gold := 0
var label: Label3D
var beam: MeshInstance3D
var bob := 0.0
var visual: Node3D
var age := 0.0
## v0.11 co-op: the host's id for this drop (a client's copy asks the host before taking it)
var net_id := -1
var net_pending := false

func setup(it: Dictionary, g: int) -> void:
	item = it
	gold = g
	collision_layer = 8
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.0, 0.8, 1.0)
	cs.shape = bs
	cs.position.y = 0.4
	add_child(cs)
	add_to_group("loot")
	add_to_group("interactable")
	visual = Node3D.new()
	add_child(visual)
	var col := Color(1.0, 0.85, 0.3)
	if gold > 0:
		var m := Assets.model("dungeon", "coin_stack_small" if gold < 40 else "coin_stack_large")
		m.scale = Vector3.ONE * 0.55
		visual.add_child(m)
	else:
		col = Game.item_color(item)
		var b := Game.base_of(item)
		var m: Node3D
		if b.has("model"):
			m = Assets.model("weapons", b["model"])
			m.rotation = Vector3(PI / 2, randf() * TAU, 0)
			m.position.y = 0.12
			m.scale = Vector3.ONE * 0.9
		elif item["base"].begins_with("potion"):
			m = Assets.model("dungeon", "bottle_A_brown" if item["base"] == "potion_health" else "bottle_A_green")
			m.scale = Vector3.ONE * 0.9
		elif item["base"] in ["apple", "carrot", "turnip", "pumpkin", "wheat"]:
			m = Assets.model("crops", item["base"])
			m.scale = Vector3.ONE * (0.35 if item["base"] != "apple" else 0.4)
		elif item["base"] == "bone":
			m = Assets.model("dungeon", "rubble_half")
			m.scale = Vector3.ONE * 0.25
		elif item["base"] == "helm":
			m = Assets.model("hex", "crate_B_small")
			m.scale = Vector3.ONE * 2.6
		else:
			m = Assets.model("hex", "sack")
			m.scale = Vector3.ONE * 4.0
		visual.add_child(m)
		if int(item["rarity"]) >= 1:
			beam = MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.05
			cm.bottom_radius = 0.22
			cm.height = 5.0
			cm.radial_segments = 12
			cm.cap_top = false
			cm.cap_bottom = false
			beam.mesh = cm
			beam.position.y = 2.5
			var sm := ShaderMaterial.new()
			sm.shader = load("res://shaders/beam.gdshader")
			sm.set_shader_parameter("color", col)
			beam.material_override = sm
			beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(beam)
		var l := OmniLight3D.new()
		l.light_color = col
		l.light_energy = 0.6 + 0.5 * int(item["rarity"])
		l.omni_range = 2.5
		l.position.y = 0.6
		add_child(l)
	label = Label3D.new()
	label.text = ("%d gold" % gold) if gold > 0 else (item["name"] if int(item.get("count", 1)) <= 1 else "%d %s" % [int(item["count"]), item["name"]])
	label.modulate = col
	label.outline_modulate = Color(0, 0, 0, 0.9)
	label.outline_size = 10
	label.font = Game.font("bold")
	label.font_size = 40
	label.pixel_size = 0.0009
	label.fixed_size = true
	label.no_depth_test = true
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 1.0
	label.visible = gold == 0 and (int(item.get("rarity", 0)) >= 1 or Game.base_of(item).get("material", false) or Game.base_of(item).get("food", false))
	add_child(label)

func _process(delta: float) -> void:
	age += delta
	bob += delta
	if visual:
		visual.position.y = 0.05 + sin(bob * 2.0) * 0.04
	if label and gold == 0:
		label.visible = Input.is_action_pressed("show_loot") or int(item.get("rarity", 0)) >= 1 or hovered
	# gold is picked up automatically when the hero walks over it
	if gold > 0 and Game.world and Game.world.player and age > 0.6:
		var p: Actor = Game.world.player
		if not p.dead and not net_pending and p.flat_dist(global_position) < 1.4:
			interact(p)

var hovered := false

func interact(_by: Actor) -> void:
	if net_id >= 0 and NetSession.is_client():
		if not net_pending:
			net_pending = true
			visible = false
			collision_layer = 0
			NetSession.inst.request_pickup(net_id)
		return
	if gold > 0:
		Game.add_gold(gold)
		Audio.play_at("coins", global_position, -3.0)
		Fx.number(global_position + Vector3.UP, "+%d gold" % gold, Color(1, 0.85, 0.3))
		queue_free()
		return
	if Game.add_item(item):
		Audio.play_at("item_gem_01" if int(item["rarity"]) >= 2 else "cloth1", global_position, -3.0)
		Game.notify.emit("Picked up " + item["name"], Game.item_color(item))
		queue_free()

func interact_name() -> String:
	return ("%d gold" % gold) if gold > 0 else item["name"]

func interact_reach() -> float:
	return 3.0
