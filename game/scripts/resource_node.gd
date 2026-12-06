class_name ResourceNode
extends StaticBody3D
## A choppable tree or mineable rock. The visual lives in a shared MultiMesh; this body is the
## clickable/blocking collider and keeps the hit points.

var kind := "tree"
var index := 0
var hp := 3
var yield_min := 3
var yield_max := 5

func _ready() -> void:
	add_to_group("interactable")

func interact_name() -> String:
	return "Chop tree (wood)" if kind == "tree" else "Mine rock (stone)"

func interact_reach() -> float:
	return 2.4 if kind == "tree" else 2.9

func interact(by: Actor) -> void:
	if by is Hero:
		(by as Hero).start_harvest(self)

func hit(by: Actor) -> void:
	hp -= 1
	var p := global_position + Vector3.UP * 1.0
	if kind == "tree":
		Audio.play_at("chop", p, -1.0)
		Fx.chips(p, true)
	else:
		Audio.play_at("mine", p, -1.0)
		Fx.chips(p, false)
		Fx.burst(p, Color(1.0, 0.85, 0.5), 6, 4.0, 0.06, 0.2, -4.0)
	if Game.world:
		Game.world.wiggle_resource(self)
	if hp <= 0:
		var n := randi_range(yield_min, yield_max)
		if kind == "tree":
			Game.add_resources(n, 0)
			Fx.number(p + Vector3.UP, "+%d wood" % n, Color(0.85, 0.65, 0.4))
		else:
			Game.add_resources(0, n)
			Fx.number(p + Vector3.UP, "+%d stone" % n, Color(0.75, 0.78, 0.82))
		Game.add_skill_xp("melee", 2.0)
		if Game.world:
			Game.world.harvest(self)
