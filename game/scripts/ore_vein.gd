class_name OreVein
extends ResourceNode
## v0.4: a mineable ore vein - a dark boulder studded with coloured ore. Copper, tin and coal can
## be dug with anything; iron needs a bronze pickaxe or better, silver and gem veins an iron one.
## A worked-out vein regrows after a while (play time), and its state is saved in Game.flags.

const ORES := {
	"copper_ore": {"tier": 0, "name": "copper", "col": Color(0.85, 0.45, 0.2)},
	"tin_ore": {"tier": 0, "name": "tin", "col": Color(0.78, 0.82, 0.86)},
	"coal": {"tier": 0, "name": "coal", "col": Color(0.06, 0.06, 0.07)},
	"iron_ore": {"tier": 2, "name": "iron", "col": Color(0.62, 0.3, 0.2)},
	"silver_ore": {"tier": 3, "name": "silver", "col": Color(0.92, 0.94, 1.0)},
	"gems": {"tier": 3, "name": "gem", "col": Color(0.85, 0.2, 0.55)},
}
const REGROW := 900.0          # seconds of play time
const TIER_TOOL := ["", "a bone pick", "a bronze pickaxe", "an iron pickaxe", "a steel pickaxe"]

var ore := "copper_ore"
var vein_id := 0
var crystals: Node3D

func _init() -> void:
	kind = "rock"
	species = "vein"

func setup(ore_: String, id: int, pos: Vector3, yaw: float) -> void:
	ore = ore_
	vein_id = id
	hp = 5
	collision_layer = 1 | 32
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.35
	cyl.height = 2.0
	cs.shape = cyl
	cs.position.y = 1.0
	add_child(cs)
	var rock := Assets.model("nature", "rocks_dark")
	rock.scale = Vector3.ONE * 0.62
	add_child(rock)
	crystals = Node3D.new()
	add_child(crystals)
	var col: Color = ORES[ore]["col"]
	var r := RandomNumberGenerator.new()
	r.seed = id * 7919 + 13
	for i in 7:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(r.randf_range(0.18, 0.32), r.randf_range(0.35, 0.7), r.randf_range(0.18, 0.32))
		m.mesh = b
		var c := col
		if ore == "gems":
			c = [Color(0.9, 0.1, 0.2), Color(0.15, 0.3, 0.95), Color(0.1, 0.8, 0.35)][i % 3]
		m.material_override = Assets.flat(c, 0.25 if ore != "coal" else 0.9, 0.0 if ore in ["coal", "iron_ore", "tin_ore"] else 0.6)
		var a := i * TAU / 7.0 + r.randf() * 0.5
		m.position = Vector3(cos(a) * r.randf_range(0.55, 1.0), r.randf_range(0.35, 1.0), sin(a) * r.randf_range(0.55, 1.0))
		m.rotation = Vector3(r.randf_range(-0.6, 0.6), r.randf() * TAU, r.randf_range(-0.6, 0.6))
		crystals.add_child(m)
	position = pos
	rotation.y = yaw
	add_to_group("ore_veins")
	set_meta("ore", ore)

func _ready() -> void:
	super._ready()
	_apply_depleted()

func depleted_at() -> float:
	var v: Dictionary = Game.flags.get("veins", {})
	return float(v.get(str(vein_id), -1.0))

func is_depleted() -> bool:
	var t := depleted_at()
	if t < 0.0:
		return false
	if Game.play_time - t >= REGROW:
		var v: Dictionary = Game.flags.get("veins", {})
		v.erase(str(vein_id))
		hp = 5
		_apply_depleted()
		return false
	return true

func _apply_depleted() -> void:
	var dep := depleted_at() >= 0.0 and Game.play_time - depleted_at() < REGROW
	if crystals:
		crystals.visible = not dep
	if dep:
		hp = 0

func ore_name() -> String:
	return str(ORES[ore]["name"])

func required_tier() -> int:
	return int(ORES[ore]["tier"])

func interact_name() -> String:
	if is_depleted():
		return "Worked-out %s vein (regrows)" % ore_name()
	var need := required_tier()
	if Game.tool_tier("mining") < need:
		return "%s vein - needs %s" % [ore_name().capitalize(), TIER_TOOL[need]]
	return "Mine %s vein (Mining %d)" % [ore_name(), Game.skill_level("mining")]

func interact(by: Actor) -> void:
	if not (by is Hero):
		return
	if is_depleted():
		Game.notify.emit("This vein is worked out. It will regrow in time.", Color(0.9, 0.8, 0.6))
		return
	var need := required_tier()
	if Game.tool_tier("mining") < need:
		Game.notify.emit("You need %s to mine %s." % [TIER_TOOL[need], ore_name()], Color(1, 0.55, 0.4))
		Audio.play("ui_error_004", -6.0, 0.0)
		return
	if hp <= 0:
		hp = 5
	(by as Hero).start_harvest(self)

func hit(by: Actor) -> void:
	var lvl := Game.skill_level("mining")
	hp -= 1
	if lvl >= 4 and randf() < 0.12 * (lvl - 3):
		hp -= 1
	var p := global_position + Vector3.UP * 1.0
	Audio.play_at("mine", p, -1.0)
	Fx.chips(p, false)
	Fx.burst(p, ORES[ore]["col"], 8, 4.0, 0.06, 0.2, -4.0)
	Game.add_skill_xp("mining", 5.0)
	if hp > 0:
		return
	var tier := Game.tool_tier("mining")
	var got := []
	if ore == "gems":
		var g: String = ["ruby", "sapphire", "emerald"][randi() % 3]
		got.append([g, 1 + (1 if randf() < 0.15 * tier else 0)])
		if randf() < 0.5:
			got.append(["gem", 1])
	else:
		got.append([ore, randi_range(2, 3) + tier / 2 + (lvl - 1) / 3])
		if ore != "coal" and randf() < 0.4:
			got.append(["coal", 1])
	Game.add_resources(0, 1)
	var y := 1.2
	for g2 in got:
		var base: String = g2[0]
		var n: int = g2[1]
		if not Game.add_item(Game.make_item(base, 0, n)) and Game.world:
			Game.world.drop_item(global_position + Vector3(1.5, 0, 0), Game.make_item(base, 0, n))
		Fx.number(p + Vector3.UP * y, "+%d %s" % [n, Game.BASES[base]["name"]], ORES[ore]["col"].lightened(0.3), base in ["ruby", "sapphire", "emerald", "silver_ore"])
		y += 0.6
	if ore == "gems" or ore == "silver_ore":
		Audio.play_at("item_gem_01", p, -2.0)
	Game.add_skill_xp("mining", 14.0)
	Game.flags["mined_" + ore] = int(Game.flags.get("mined_" + ore, 0)) + 1
	if not Game.flags.has("veins"):
		Game.flags["veins"] = {}
	Game.flags["veins"][str(vein_id)] = Game.play_time
	crystals.visible = false
	Fx.dust(global_position + Vector3.UP, 14, Color(0.5, 0.5, 0.5))
