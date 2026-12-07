class_name ResourceNode
extends StaticBody3D
## A choppable tree or mineable rock. The visual lives in a shared MultiMesh; this body is the
## clickable/blocking collider and keeps the hit points. Woodcutting and Mining level up by use:
## higher levels mean bigger yields, faster swings and rare drops (hardwood, gems).

var kind := "tree"
var species := ""
var index := 0
var hp := 3
var yield_min := 3
var yield_max := 5

func _ready() -> void:
	if Game.world:
		Game.world.grid_add(self)

func _exit_tree() -> void:
	if Game.world:
		Game.world.grid_remove(self)

func skill() -> String:
	return "woodcutting" if kind == "tree" else "mining"

func interact_name() -> String:
	var lvl := Game.skill_level(skill())
	if kind == "tree":
		var nm := "ancient oak" if species == "twisted_tree" else ("dead tree" if species.begins_with("dead") else "tree")
		return "Chop %s (Woodcutting %d)" % [nm, lvl]
	return "Mine %s (Mining %d)" % ["dark stone" if species == "rocks_dark" else "rock", lvl]

func interact_reach() -> float:
	return 2.4 if kind == "tree" else 2.9

func interact(by: Actor) -> void:
	if by is Hero:
		(by as Hero).start_harvest(self)

## Seconds between swings for the current skill level (and tool).
static func swing_time(sk: String) -> float:
	var lvl := Game.skill_level(sk)
	var t: float = 1.05 * max(0.55, 1.0 - 0.045 * (lvl - 1))
	t *= 1.0 - 0.07 * Game.tool_tier(sk)   # bone 0.93, bronze 0.86, iron 0.79, steel 0.72
	return t

func hit(by: Actor) -> void:
	var sk := skill()
	var lvl := Game.skill_level(sk)
	hp -= 1
	if lvl >= 4 and randf() < 0.12 * (lvl - 3):
		hp -= 1   # a strong, skilled swing
	var p := global_position + Vector3.UP * 1.0
	if kind == "tree":
		Audio.play_at("chop", p, -1.0)
		Fx.chips(p, true)
	else:
		Audio.play_at("mine", p, -1.0)
		Fx.chips(p, false)
		Fx.burst(p, Color(1.0, 0.85, 0.5), 6, 4.0, 0.06, 0.2, -4.0)
	Game.add_skill_xp(sk, 4.0)
	if Game.world:
		Game.world.wiggle_resource(self)
	if hp <= 0:
		var bonus := (lvl - 1) / 2 + Game.tool_tier(sk)
		var n := randi_range(yield_min, yield_max) + bonus
		var rare := ""
		var rare_n := 0
		if kind == "tree":
			if species.begins_with("dead"):
				n = max(1, n - 2)
			if species == "twisted_tree":
				rare = "hardwood"
				rare_n = randi_range(1, 2)
			elif lvl >= 2 and randf() < 0.05 * lvl:
				rare = "hardwood"
				rare_n = 1
			Game.add_resources(n, 0)
			Fx.number(p + Vector3.UP, "+%d wood" % n, Color(0.85, 0.65, 0.4))
		else:
			if species == "rocks_dark":
				n += 1
			if lvl >= 2 and randf() < 0.035 * lvl + (0.1 if species == "rocks_dark" else 0.0):
				rare = "gem"
				rare_n = 1
			Game.add_resources(0, n)
			Fx.number(p + Vector3.UP, "+%d stone" % n, Color(0.75, 0.78, 0.82))
			# v0.4: ordinary rocks sometimes hold a little coal or ore
			if rare == "" and randf() < 0.3:
				var tier := Game.tool_tier("mining")
				var pool := ["coal", "coal", "copper_ore", "tin_ore"]
				if tier >= 2:
					pool.append("iron_ore")
				rare = pool[randi() % pool.size()]
				rare_n = 1
		if rare != "":
			Game.add_item(Game.make_item(rare, 0, rare_n))
			Fx.number(p + Vector3.UP * 1.8, "+%d %s!" % [rare_n, Game.BASES[rare]["name"]], Color(0.6, 0.9, 1.0), true)
			Audio.play_at("item_gem_01", p, -2.0)
		Game.add_skill_xp(sk, 10.0)
		Game.flags["gathered_" + kind] = int(Game.flags.get("gathered_" + kind, 0)) + 1
		if Game.world:
			Game.world.harvest(self)
