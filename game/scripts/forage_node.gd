class_name ForageNode
extends StaticBody3D
## A gatherable plant: berry bush, healing herb, moonpetal, mushrooms, wild vegetables, wheat
## or an apple tree. Picking it gives food/alchemy ingredients and a little Nature Magic XP;
## it regrows after a few minutes of play time.

const KINDS := {
	# kind: [item, min, max, regrow seconds, label, model dir, model, scale]
	"berries": ["berries", 2, 4, 300.0, "Pick berries", "nature", "bush_berries", 1.0],
	"herb": ["herb", 1, 3, 260.0, "Gather healing herbs", "nature", "plant_curl", 0.32],
	"moonpetal": ["moonpetal", 1, 2, 420.0, "Pick moonpetal", "nature", "flowers", 0.5],
	"mushroom": ["mushroom", 1, 3, 280.0, "Gather mushrooms", "nature", "mushrooms", 1.4],
	"carrot": ["carrot", 1, 3, 320.0, "Pull wild carrots", "crops", "carrot", 0.3],
	"turnip": ["turnip", 1, 2, 320.0, "Pull turnips", "crops", "turnip", 0.32],
	"pumpkin": ["pumpkin", 1, 1, 420.0, "Pick a pumpkin", "crops", "pumpkin", 0.55],
	"wheat": ["wheat", 2, 4, 300.0, "Cut wheat", "crops", "wheat", 1.0],
	"apple": ["apple", 2, 4, 360.0, "Pick apples", "nature", "tree_2", 0.75],
}

var kind := "berries"
var index := 0
var model: Node3D
var fruit: Node3D

func setup(kind_: String, idx: int) -> void:
	kind = kind_
	index = idx
	collision_layer = 32
	collision_mask = 0
	var def: Array = KINDS[kind]
	model = Assets.model(def[5], def[6])
	model.scale = Vector3.ONE * float(def[7])
	model.rotation.y = randf() * TAU
	add_child(model)
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.7 if kind != "apple" else 1.2
	cs.shape = sh
	cs.position.y = 0.5 if kind != "apple" else 1.0
	add_child(cs)
	fruit = Node3D.new()
	add_child(fruit)
	match kind:
		"apple":
			for k in 9:
				var a := Assets.model("crops", "apple")
				a.scale = Vector3.ONE * 0.16
				var ang := k * 2.4
				a.position = Vector3(cos(ang) * randf_range(1.0, 1.8), randf_range(2.6, 3.8), sin(ang) * randf_range(1.0, 1.8))
				fruit.add_child(a)
			var body := StaticBody3D.new()
			body.collision_layer = 1
			var tcs := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = 0.35
			cyl.height = 3.0
			tcs.shape = cyl
			tcs.position.y = 1.5
			body.add_child(tcs)
			add_child(body)
		"moonpetal":
			var l := OmniLight3D.new()
			l.light_color = Color(0.55, 0.7, 1.0)
			l.light_energy = 0.7
			l.omni_range = 3.5
			l.position.y = 0.6
			fruit.add_child(l)
			for mi in model.find_children("*", "MeshInstance3D", true, false):
				var m := StandardMaterial3D.new()
				m.albedo_color = Color(0.75, 0.85, 1.0)
				m.emission_enabled = true
				m.emission = Color(0.45, 0.6, 1.0)
				m.emission_energy_multiplier = 1.4
				(mi as MeshInstance3D).material_override = m
		"herb":
			for mi in model.find_children("*", "MeshInstance3D", true, false):
				var m := StandardMaterial3D.new()
				m.albedo_color = Color(0.35, 0.75, 0.38)
				(mi as MeshInstance3D).material_override = m

func _ready() -> void:
	if Game.world:
		Game.world.grid_add(self)
	refresh()

func _exit_tree() -> void:
	if Game.world:
		Game.world.grid_remove(self)

func regrow_at() -> float:
	return float(Game.flags.get("forage", {}).get(str(index), -1.0))

func ready_to_pick() -> bool:
	return Game.play_time >= regrow_at()

func refresh() -> void:
	var ok := ready_to_pick()
	if kind == "apple" or kind == "berries":
		fruit.visible = ok
		if kind == "berries":
			model.scale = Vector3.ONE * (1.0 if ok else 0.75)
	else:
		model.visible = ok
		fruit.visible = ok
	collision_layer = 32 if ok else 0

func interact_name() -> String:
	return KINDS[kind][4]

func interact_reach() -> float:
	return 2.4 if kind != "apple" else 3.2

func interact(by: Actor) -> void:
	pick(by)

## Gives the produce. Returns the item base picked, or "" when not ready.
func pick(_by: Actor = null) -> String:
	if not ready_to_pick():
		return ""
	var def: Array = KINDS[kind]
	var lvl := Game.skill_level("nature_magic")
	var n := randi_range(int(def[1]), int(def[2])) + (1 if randf() < lvl * 0.03 else 0)
	Game.add_item(Game.make_item(def[0], 0, n))
	Fx.number(global_position + Vector3.UP * 1.2, "+%d %s" % [n, Game.BASES[def[0]]["name"]], Color(0.7, 1.0, 0.5))
	Audio.play_at("cloth1" if kind != "pumpkin" else "dropLeather", global_position, -4.0)
	Game.add_skill_xp("nature_magic", 3.0)
	if not Game.flags.has("forage"):
		Game.flags["forage"] = {}
	Game.flags["forage"][str(index)] = Game.play_time + float(def[3])
	Game.flags["foraged"] = int(Game.flags.get("foraged", 0)) + 1
	if def[0] in ["herb", "moonpetal"]:
		Game.bounty_event("herb", n)
	refresh()
	return def[0]
