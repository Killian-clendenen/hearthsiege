class_name TreasureChest
extends StaticBody3D
## Lootable containers: treasure chests, small chests, urns, sarcophagi, bone piles, crates and
## barrels. Each opens once (remembered in the save via its id) and spills loot from its table.

var chest_id := ""
var opened := false
var level := 3
var kind := "treasure"
var model: Node3D
var lid: Node3D

const NAMES := {"treasure": "Open chest", "chest": "Open chest", "urn": "Smash urn", "sarcophagus": "Open sarcophagus",
	"bone_pile": "Search bone pile", "crate": "Break open crate", "barrel": "Search barrel"}

func setup(id_: String, lvl: int, already_open: bool, kind_: String = "treasure") -> void:
	chest_id = id_
	level = lvl
	opened = already_open
	kind = kind_
	collision_layer = 1 | 8
	collision_mask = 0
	add_to_group("containers")
	if opened and not Game.flags.has("chest_t_" + chest_id):
		Game.flags["chest_t_" + chest_id] = Game.now_days()   # looted before v0.8: start its restock clock now
	var size: Vector3 = {"treasure": Vector3(1.6, 1.2, 1.2), "chest": Vector3(1.4, 1.0, 1.0), "urn": Vector3(0.7, 1.0, 0.7),
		"sarcophagus": Vector3(2.3, 1.1, 1.1), "bone_pile": Vector3(1.4, 0.5, 1.4), "crate": Vector3(1.3, 1.3, 1.3), "barrel": Vector3(1.0, 1.3, 1.0)}[kind]
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position.y = size.y * 0.5
	add_child(cs)
	_build_model()
	if not opened:
		add_to_group("interactable")
		if kind == "treasure":
			var l := OmniLight3D.new()
			l.light_color = Color(1, 0.8, 0.4)
			l.light_energy = 0.8
			l.omni_range = 3.0
			l.position.y = 1.0
			l.name = "Glow"
			add_child(l)
	elif kind in ["urn", "bone_pile", "crate"]:
		# already looted: leave only debris
		if model:
			model.visible = false
		cs.disabled = true

func _mat(c: Color, rough := 0.85) -> StandardMaterial3D:
	return Assets.flat(c, rough)

func _mesh(parent: Node3D, m: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _build_model() -> void:
	match kind:
		"treasure":
			model = Assets.model("dungeon", "chest_gold" if not opened else "chest")
			add_child(model)
		"chest":
			model = Assets.model("dungeon", "chest")
			add_child(model)
			model.scale = Vector3.ONE * 0.85
		"crate":
			model = Assets.model("hex", "crate_A_big")
			model.scale = Vector3.ONE * 4.5
			add_child(model)
		"barrel":
			model = Assets.model("dungeon", "barrel_small")
			model.scale = Vector3.ONE * 1.1
			add_child(model)
		"urn":
			model = Node3D.new()
			add_child(model)
			var clay := Assets.pbr("plaster", 0.9, Color(0.82, 0.5, 0.32))
			var body := CylinderMesh.new()
			body.top_radius = 0.22
			body.bottom_radius = 0.2
			body.height = 0.5
			_mesh(model, body, clay, Vector3(0, 0.3, 0))
			var belly := SphereMesh.new()
			belly.radius = 0.32
			belly.height = 0.56
			_mesh(model, belly, clay, Vector3(0, 0.42, 0))
			var neck := CylinderMesh.new()
			neck.top_radius = 0.16
			neck.bottom_radius = 0.12
			neck.height = 0.24
			_mesh(model, neck, clay, Vector3(0, 0.78, 0))
			var band := TorusMesh.new()
			band.inner_radius = 0.26
			band.outer_radius = 0.33
			_mesh(model, band, _mat(Color(0.3, 0.22, 0.15)), Vector3(0, 0.5, 0))
		"sarcophagus":
			model = Node3D.new()
			add_child(model)
			var stone := Assets.pbr("stone", 0.5, Color(0.78, 0.76, 0.72))
			var base := BoxMesh.new()
			base.size = Vector3(2.2, 0.85, 1.0)
			_mesh(model, base, stone, Vector3(0, 0.425, 0))
			lid = Node3D.new()
			lid.position = Vector3(0, 0.85, 0)
			model.add_child(lid)
			var lm := BoxMesh.new()
			lm.size = Vector3(2.35, 0.2, 1.12)
			_mesh(lid, lm, stone, Vector3(0, 0.1, 0))
			var cross := BoxMesh.new()
			cross.size = Vector3(1.2, 0.06, 0.16)
			_mesh(lid, cross, _mat(Color(0.7, 0.62, 0.4), 0.5), Vector3(0, 0.23, 0))
			var cross2 := BoxMesh.new()
			cross2.size = Vector3(0.16, 0.06, 0.6)
			_mesh(lid, cross2, _mat(Color(0.7, 0.62, 0.4), 0.5), Vector3(-0.25, 0.23, 0))
			if opened:
				lid.position = Vector3(0.2, 0.5, 0.9)
				lid.rotation = Vector3(0.6, 0.2, 0)
		"bone_pile":
			model = Node3D.new()
			add_child(model)
			var bone := _mat(Color(0.86, 0.82, 0.72), 0.7)
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(chest_id)
			for i in 9:
				var c := CapsuleMesh.new()
				c.radius = 0.05
				c.height = rng.randf_range(0.4, 0.7)
				_mesh(model, c, bone, Vector3(rng.randf_range(-0.45, 0.45), 0.08 + i * 0.015, rng.randf_range(-0.45, 0.45)),
					Vector3(PI * 0.5, rng.randf() * TAU, 0))
			var skull := SphereMesh.new()
			skull.radius = 0.16
			skull.height = 0.3
			_mesh(model, skull, bone, Vector3(0.1, 0.2, 0.05))
			var dirt := CylinderMesh.new()
			dirt.top_radius = 0.6
			dirt.bottom_radius = 0.75
			dirt.height = 0.08
			_mesh(model, dirt, _mat(Color(0.3, 0.25, 0.2)), Vector3(0, 0.03, 0))

## v0.18: some chests are locked (Thievery + lockpicking gloves) or hide a poison needle.
var lock := 0              # 0 none, 1 simple, 2 sturdy, 3 masterwork
var needle: Trap = null
var _pick_cd := 0.0
const LOCK_NAMES := ["", "simple", "sturdy", "masterwork"]

func add_lock(tier: int) -> void:
	if not Game.flags.get("lock_" + chest_id, false) and not opened:
		lock = tier

func add_needle(lvl: int) -> void:
	if opened:
		return
	needle = Trap.new()
	needle.setup("needle_" + chest_id, "needle", lvl)
	add_child(needle)
	needle.position = Vector3(0.0, 0.62 if kind == "treasure" else 0.55, 0.42)

func lock_chance() -> float:
	return clampf(0.4 + 0.06 * Trap.thievery() + Game.gear_mod("lockpick") / 100.0 - 0.12 * lock, 0.08, 0.95)

func interact_name() -> String:
	if needle and needle.armed and needle.detected:
		return "Disarm poison needle (%d%%)" % int(round(needle.disarm_chance() * 100.0))
	if lock > 0:
		return "Pick %s lock (%d%%)" % [LOCK_NAMES[lock], int(round(lock_chance() * 100.0))]
	return NAMES.get(kind, "Open")

func _process(delta: float) -> void:
	if _pick_cd > 0.0:
		_pick_cd -= delta

func try_pick(_by: Actor) -> bool:
	if lock <= 0:
		return true
	if _pick_cd > 0.0:
		return false
	_pick_cd = 1.2
	if randf() < lock_chance():
		Game.flags["lock_" + chest_id] = true
		Game.add_skill_xp("thievery", 10.0 + 6.0 * lock)
		Game.flags["locks_picked"] = int(Game.flags.get("locks_picked", 0)) + 1
		Audio.play_at("chain_01", global_position, -4.0, 0.3, 1.4)
		Fx.number(global_position + Vector3.UP * 1.4, "Unlocked", Color(0.7, 1.0, 0.6))
		lock = 0
		return true
	Game.add_skill_xp("thievery", 2.0)
	Audio.play_at("ui_click_002", global_position, -2.0, 0.2, 0.7)
	Fx.number(global_position + Vector3.UP * 1.4, "The pick slips", Color(1, 0.8, 0.5))
	return false

func interact_reach() -> float:
	return 2.4 if kind in ["treasure", "sarcophagus"] else 2.0

func interact(_by: Actor) -> void:
	if opened:
		return
	if needle and needle.armed and needle.detected:
		needle.try_disarm(_by)
		return
	if lock > 0 and not try_pick(_by):
		return
	if needle and needle.armed:
		needle.trigger(_by)
	opened = true
	remove_from_group("interactable")
	Game.flags["chest_" + chest_id] = true
	Game.flags["chest_t_" + chest_id] = Game.now_days()
	Game.flags["containers_opened"] = int(Game.flags.get("containers_opened", 0)) + 1
	var pos := global_position
	match kind:
		"treasure":
			Audio.play_at("creak1", pos, 0.0)
			Audio.play_at("coins", pos, -2.0)
			if has_node("Glow"):
				get_node("Glow").queue_free()
			model.queue_free()
			model = Assets.model("dungeon", "chest")
			add_child(model)
			Fx.burst(pos + Vector3.UP, Color(1, 0.85, 0.4), 30, 3.0, 0.15, 0.8, -3.0)
		"chest":
			Audio.play_at("creak1", pos, -2.0)
			Audio.play_at("coins", pos, -4.0)
			Fx.burst(pos + Vector3.UP, Color(1, 0.85, 0.4), 16, 2.0, 0.12, 0.6, -3.0)
		"urn":
			Audio.play_at("mine", pos, -2.0, 0.3)
			Audio.play_at("item_misc_01", pos, -4.0)
			Fx.dust(pos + Vector3.UP * 0.4, 12, Color(0.6, 0.42, 0.3))
			Fx.chips(pos + Vector3.UP * 0.5, false)
			_hide_body()
		"sarcophagus":
			Audio.play_at("chain_01", pos, -2.0)
			Audio.play_at("creak1", pos, -4.0, 0.3)
			if lid:
				var tw := create_tween()
				tw.tween_property(lid, "position", Vector3(0.2, 0.5, 0.9), 0.7).set_trans(Tween.TRANS_QUAD)
				tw.parallel().tween_property(lid, "rotation", Vector3(0.6, 0.2, 0), 0.7)
			Fx.dust(pos + Vector3.UP, 16, Color(0.6, 0.58, 0.5))
		"bone_pile":
			Audio.play_at("bones", pos, -2.0)
			Fx.dust(pos + Vector3.UP * 0.2, 10, Color(0.8, 0.78, 0.7))
			_hide_body()
		"crate":
			Audio.play_at("wood_03", pos, -2.0)
			Audio.play_at("chop", pos, -6.0)
			Fx.chips(pos + Vector3.UP * 0.6, true)
			_hide_body()
		"barrel":
			Audio.play_at("item_wood_01", pos, -3.0)
	if Game.world:
		_spill()

func _hide_body() -> void:
	var tw := create_tween()
	tw.tween_property(model, "scale", Vector3(model.scale.x, 0.05, model.scale.z), 0.25)
	tw.tween_callback(func():
		model.visible = false
		for c in get_children():
			if c is CollisionShape3D:
				c.disabled = true)

func _spill() -> void:
	var w = Game.world
	var fwd := global_transform.basis.z
	var at := global_position + fwd * 1.3
	var rnd := func(): return at + Vector3(randf_range(-1.0, 1.0), 0, randf_range(-0.4, 0.8))
	match kind:
		"treasure":
			w.drop_gold(global_position + fwd * 1.5, randi_range(40, 90) * level / 3)
			for i in 3:
				w.drop_item(rnd.call(), Game.roll_loot(level, 0.35))
			w.drop_item(global_position + fwd * 1.2 + Vector3(0.8, 0, 0), Game.make_item("potion_health", 0, 2))
		"chest":
			w.drop_gold(rnd.call(), randi_range(15, 40) * max(level, 1) / 2)
			for i in randi_range(1, 2):
				w.drop_item(rnd.call(), Game.roll_loot(level, 0.2))
			if randf() < 0.5:
				w.drop_item(rnd.call(), Game.make_item("potion_health", 0, 1))
			_mat_drop(w, rnd, [["hide", 1, 2, 0.4], ["gem", 1, 1, 0.12], ["bolts", 6, 12, 0.35]])
		"urn":
			w.drop_gold(rnd.call(), randi_range(3, 15) * max(level, 1) / 2)
			if randf() < 0.4:
				w.drop_item(rnd.call(), Game.make_item("potion_health" if randf() < 0.6 else "potion_mana", 0, 1))
			if randf() < 0.22:
				w.drop_item(rnd.call(), Game.roll_loot(level, 0.1))
			_mat_drop(w, rnd, [["herb", 1, 2, 0.25], ["moonpetal", 1, 1, 0.15], ["gem", 1, 1, 0.06]])
		"sarcophagus":
			w.drop_gold(rnd.call(), randi_range(20, 50) * max(level, 1) / 2)
			for i in randi_range(1, 2):
				w.drop_item(rnd.call(), Game.roll_loot(level, 0.3))
			_mat_drop(w, rnd, [["bone", 2, 3, 0.8], ["gem", 1, 1, 0.3]])
		"bone_pile":
			w.drop_gold(rnd.call(), randi_range(0, 10))
			if randf() < 0.25:
				w.drop_item(rnd.call(), Game.roll_loot(level, 0.05))
			_mat_drop(w, rnd, [["bone", 2, 4, 1.0], ["feather", 1, 2, 0.25], ["hide", 1, 1, 0.2]])
		"crate", "barrel":
			w.drop_gold(rnd.call(), randi_range(2, 12))
			if randf() < 0.2:
				w.drop_item(rnd.call(), Game.make_item("potion_health", 0, 1))
			_mat_drop(w, rnd, [["apple", 1, 3, 0.5], ["carrot", 1, 2, 0.35], ["wheat", 1, 3, 0.35], ["raw_meat", 1, 2, 0.25], ["seeds", 1, 2, 0.3]])

func _mat_drop(w, rnd: Callable, table: Array) -> void:
	for row in table:
		if randf() < float(row[3]):
			w.drop_item(rnd.call(), Game.make_item(row[0], 0, randi_range(int(row[1]), int(row[2]))))

## v0.8: a looted container refills after a few in-game days. Each one runs on its own staggered clock
## (2.5 - 6 days, from its id), so a dungeon never refills all at once.
static func restock_days(id_: String) -> float:
	return 2.5 + float(absi(hash(id_ + "restock")) % 36) / 10.0

func restock_due() -> bool:
	if not opened:
		return false
	return Game.now_days() - float(Game.flags.get("chest_t_" + chest_id, Game.now_days())) >= restock_days(chest_id)

## Replace this looted container with a fresh, full one in the same spot.
func restock() -> TreasureChest:
	Game.flags.erase("chest_" + chest_id)
	Game.flags.erase("chest_t_" + chest_id)
	var tc := TreasureChest.new()
	tc.setup(chest_id, level, false, kind)
	get_parent().add_child(tc)
	tc.global_transform = global_transform
	queue_free()
	return tc
