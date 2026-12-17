class_name QuestBoard
extends StaticBody3D
## Notice board in Hearthvale's square. Click it to take bounties (repeatable quests that pay
## gold and skill XP when the objective is met).

var mark: Label3D

func _ready() -> void:
	collision_layer = 8 | 1
	collision_mask = 0
	add_to_group("interactable")
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(2.6, 2.8, 0.5)
	cs.shape = sh
	cs.position.y = 1.4
	add_child(cs)
	var wood := Assets.pbr("wood", 0.6, Color(0.75, 0.6, 0.45))
	var plank := Assets.pbr("planks", 0.5, Color(0.9, 0.8, 0.65))
	for sx in [-1.15, 1.15]:
		_box(Vector3(0.18, 2.9, 0.18), Vector3(sx, 1.45, 0), wood)
	_box(Vector3(2.4, 1.45, 0.08), Vector3(0, 1.75, 0), plank)
	_box(Vector3(2.8, 0.1, 0.6), Vector3(0, 2.95, 0.05), wood)
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.93, 0.88, 0.74)
	paper.roughness = 0.95
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.7, 0.15, 0.12)
	var spots := [Vector2(-0.72, 2.05), Vector2(-0.05, 1.95), Vector2(0.65, 2.08), Vector2(-0.5, 1.42), Vector2(0.3, 1.38), Vector2(0.82, 1.5)]
	for k in spots.size():
		var v: Vector2 = spots[k]
		var mi := _box(Vector3(0.5, 0.6, 0.01), Vector3(v.x, v.y, 0.05), paper)
		mi.rotation.z = (k % 3 - 1) * 0.06
		_box(Vector3(0.06, 0.06, 0.02), Vector3(v.x, v.y + 0.25, 0.06), red)
	var label := Label3D.new()
	label.text = "QUEST BOARD"
	label.font_size = 64
	label.pixel_size = 0.005
	label.position = Vector3(0, 3.35, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	label.modulate = Color(1.0, 0.86, 0.5)
	label.outline_size = 12
	add_child(label)
	mark = Label3D.new()
	mark.text = "!"
	mark.font_size = 120
	mark.pixel_size = 0.006
	mark.position = Vector3(0, 3.95, 0)
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.modulate = Color(1.0, 0.85, 0.2)
	mark.outline_size = 16
	add_child(mark)

func _box(size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	add_child(mi)
	return mi

func _process(_d: float) -> void:
	if Engine.get_process_frames() % 30 == 0:
		mark.visible = available() > 0

## Number of bounties that can be taken right now.
static func available() -> int:
	var n := 0
	for q in Game.BOUNTIES:
		var st := Game.quest_state(q)
		if not Game.radiant_open(q):
			continue
		if st == "inactive" or (st == "done" and Game.QUEST_DEFS[q].get("repeat", false)):
			n += 1
	return n

func interact_name() -> String:
	return "Read the quest board"

func interact_reach() -> float:
	return 3.0

func interact(_by: Actor) -> void:
	if Game.world:
		Game.world.open_quest_board()
