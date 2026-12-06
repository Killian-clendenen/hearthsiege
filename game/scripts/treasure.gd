class_name TreasureChest
extends StaticBody3D
## A crypt treasure chest: opens once and spills loot.

var chest_id := ""
var opened := false
var level := 3
var model: Node3D

func setup(id_: String, lvl: int, already_open: bool) -> void:
	chest_id = id_
	level = lvl
	opened = already_open
	collision_layer = 1 | 8
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.6, 1.2, 1.2)
	cs.shape = bs
	cs.position.y = 0.6
	add_child(cs)
	model = Assets.model("dungeon", "chest_gold" if not opened else "chest")
	add_child(model)
	if not opened:
		add_to_group("interactable")
		var l := OmniLight3D.new()
		l.light_color = Color(1, 0.8, 0.4)
		l.light_energy = 0.8
		l.omni_range = 3.0
		l.position.y = 1.0
		l.name = "Glow"
		add_child(l)

func interact_name() -> String:
	return "Open chest"

func interact_reach() -> float:
	return 2.2

func interact(_by: Actor) -> void:
	if opened:
		return
	opened = true
	remove_from_group("interactable")
	Game.flags["chest_" + chest_id] = true
	Audio.play_at("creak1", global_position, 0.0)
	Audio.play_at("coins", global_position, -2.0)
	if has_node("Glow"):
		get_node("Glow").queue_free()
	model.queue_free()
	model = Assets.model("dungeon", "chest")
	add_child(model)
	Fx.burst(global_position + Vector3.UP, Color(1, 0.85, 0.4), 30, 3.0, 0.15, 0.8, -3.0)
	if Game.world:
		var fwd := global_transform.basis.z
		Game.world.drop_gold(global_position + fwd * 1.5, randi_range(40, 90) * level / 3)
		for i in 3:
			var it := Game.roll_loot(level, 0.35)
			Game.world.drop_item(global_position + fwd * 1.6 + Vector3(randf_range(-1.4, 1.4), 0, randf_range(-0.4, 0.8)), it)
		Game.world.drop_item(global_position + fwd * 1.2 + Vector3(0.8, 0, 0), Game.make_item("potion_health", 0, 2))
