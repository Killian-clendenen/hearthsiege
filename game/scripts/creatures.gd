class_name Creatures
## Stat blocks, models and material drops for every enemy and wild animal (v0.2 adds bears,
## trolls, werewolves and their human "hermit" form, goblin guards/scouts, deer, stags and birds).

const WILD_TYPES := ["deer", "stag", "bird"]

## Crafting materials dropped on death: [base, min, max, chance]
const DROPS := {
	"wolf": [["raw_meat", 1, 1, 0.85], ["hide", 1, 1, 0.7], ["bone", 1, 1, 0.45]],
	"bear": [["raw_meat", 2, 3, 1.0], ["hide", 2, 3, 1.0], ["bone", 1, 2, 0.9]],
	"troll": [["bone", 2, 3, 1.0], ["hide", 1, 2, 0.7], ["gem", 1, 1, 0.25]],
	"werewolf": [["hide", 1, 2, 1.0], ["bone", 1, 2, 0.8], ["moonpetal", 1, 2, 0.6]],
	"deer": [["raw_meat", 1, 2, 1.0], ["hide", 1, 1, 1.0], ["bone", 1, 1, 0.6]],
	"stag": [["raw_meat", 2, 3, 1.0], ["hide", 2, 2, 1.0], ["bone", 1, 2, 1.0]],
	"bird": [["feather", 2, 4, 1.0], ["raw_meat", 1, 1, 0.5]],
	"goblin": [["bone", 1, 1, 0.15]],
	"goblin_guard": [["hide", 1, 1, 0.3]],
	"skeleton": [["bone", 1, 2, 0.5]],
	"skeleton_warrior": [["bone", 1, 2, 0.6]],
	"skeleton_archer": [["bone", 1, 1, 0.5], ["feather", 1, 2, 0.4]],
	"skeleton_mage": [["bone", 1, 1, 0.5]],
}

static func is_wild(type: String) -> bool:
	return type in WILD_TYPES

static func configure(a: Actor, type: String) -> void:
	a.enemy_type = type
	a.kind = "enemy"
	a.team = Actor.Team.ENEMY
	match type:
		"wolf":
			a.display_name = "Grey Wolf"
			a.setup_model("res://assets/chars/wolf.glb", 0.42)
			a.height = 1.2
			a.radius = 0.6
			a.max_hp = 40; a.dmg_min = 4; a.dmg_max = 7; a.walk_speed = 2.6; a.run_speed = 7.2
			a.attack_range = 1.5; a.attack_interval = 1.2; a.level = 1; a.xp_value = 14; a.aggro_range = 15.0
			a.gold_drop = Vector2i(0, 3); a.loot_level = 1
		"goblin", "goblin_scout", "goblin_guard":
			a.display_name = {"goblin": "Goblin Raider", "goblin_scout": "Goblin Scout", "goblin_guard": "Goblin Guard"}[type]
			a.setup_model("res://assets/chars/goblin.glb", 0.8 if type != "goblin_guard" else 0.9)
			a.height = 1.6
			a.radius = 0.45
			a.max_hp = 48; a.dmg_min = 5; a.dmg_max = 8; a.walk_speed = 2.4; a.run_speed = 5.6
			a.attack_range = 1.6; a.attack_interval = 1.3; a.level = 2; a.xp_value = 20; a.aggro_range = 13.0
			a.gold_drop = Vector2i(3, 12); a.loot_level = 2
			if type == "goblin_guard":
				a.max_hp = 72; a.armor = 4; a.dmg_min = 6; a.dmg_max = 10; a.xp_value = 28
				a.set_weapon_model(Assets.model_path("weapons", "axe_1handed"))
			elif type == "goblin_scout":
				a.max_hp = 38; a.run_speed = 6.2; a.xp_value = 16
		"chieftain":
			a.display_name = "Chieftain Grub"
			a.setup_model("res://assets/chars/orc.glb", 0.72)
			a.height = 2.6
			a.radius = 0.8
			a.max_hp = 300; a.armor = 6; a.dmg_min = 11; a.dmg_max = 17; a.walk_speed = 2.2; a.run_speed = 4.8
			a.attack_range = 2.2; a.attack_interval = 1.8; a.level = 3; a.xp_value = 120; a.aggro_range = 12.0
			a.gold_drop = Vector2i(50, 80); a.loot_level = 3; a.loot_boost = 0.7; a.stagger_resist = 0.3
		"bear":
			a.display_name = "Brown Bear"
			a.setup_model("res://assets/creatures/bear.glb", 0.0088)
			a.single_anim = true
			# the model is vertex-coloured; Godot's imported material ignores that by default
			var bm := StandardMaterial3D.new()
			bm.vertex_color_use_as_albedo = true
			bm.albedo_color = Color(1.9, 1.75, 1.6)
			bm.roughness = 0.95
			for mi in a.model.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).material_override = bm
			a.height = 1.7
			a.radius = 0.85
			a.max_hp = 210; a.armor = 4; a.dmg_min = 12; a.dmg_max = 19; a.walk_speed = 2.0; a.run_speed = 6.4
			a.attack_range = 2.0; a.attack_interval = 1.7; a.level = 3; a.xp_value = 70; a.aggro_range = 12.0
			a.gold_drop = Vector2i(0, 0); a.loot_level = 2; a.stagger_resist = 0.25
		"troll":
			a.display_name = "Hill Troll"
			a.setup_model("res://assets/creatures/troll.glb", 0.85)
			a.height = 3.6
			a.radius = 1.0
			a.max_hp = 420; a.armor = 6; a.dmg_min = 16; a.dmg_max = 26; a.walk_speed = 1.6; a.run_speed = 3.6
			a.attack_range = 2.6; a.attack_interval = 2.2; a.level = 4; a.xp_value = 140; a.aggro_range = 13.0
			a.gold_drop = Vector2i(20, 45); a.loot_level = 3; a.loot_boost = 0.3; a.stagger_resist = 0.5
			a.regen_unless_fire = 9.0
			_tint(a, Color(0.78, 0.92, 0.72))
		"werewolf":
			a.display_name = "Werewolf"
			a.setup_model("res://assets/creatures/werewolf.glb", 0.9)
			a.height = 2.8
			a.radius = 0.8
			a.max_hp = 230; a.armor = 5; a.dmg_min = 14; a.dmg_max = 22; a.walk_speed = 2.6; a.run_speed = 7.4
			a.attack_range = 2.0; a.attack_interval = 1.1; a.level = 4; a.xp_value = 110; a.aggro_range = 17.0
			a.gold_drop = Vector2i(5, 20); a.loot_level = 3; a.loot_boost = 0.2; a.stagger_resist = 0.35
			_tint(a, Color(0.5, 0.44, 0.42))
			var eye := OmniLight3D.new()
			eye.light_color = Color(1.0, 0.3, 0.15)
			eye.light_energy = 1.6
			eye.omni_range = 3.0
			eye.position = Vector3(0, 2.5, 0.4)
			a.add_child(eye)
		"hermit":
			a.display_name = "Pale Hermit"
			a.kind = "npc"
			a.team = Actor.Team.NEUTRAL
			a.setup_model("res://assets/chars/Rogue_Hooded.glb", 0.78, ["Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Knife", "Throwable"])
			a.height = 2.0
			a.max_hp = 230
			a.leash = 8.0
			_tint(a, Color(0.75, 0.72, 0.8))
		"deer", "stag":
			a.display_name = "Deer" if type == "deer" else "Red Stag"
			a.kind = "animal"
			a.team = Actor.Team.WILD
			a.setup_model("res://assets/creatures/%s.glb" % type, 0.42 if type == "deer" else 0.4)
			a.height = 1.7
			a.radius = 0.5
			a.max_hp = 45 if type == "deer" else 70
			a.walk_speed = 1.5; a.run_speed = 8.6
			a.level = 1; a.xp_value = 10 if type == "deer" else 16
			a.gold_drop = Vector2i(0, 0); a.flee_range = 15.0
		"bird":
			a.display_name = "Wood Pigeon"
			a.kind = "animal"
			a.team = Actor.Team.WILD
			a.setup_model("res://assets/creatures/bird.glb", 0.2)
			a.height = 0.45
			a.radius = 0.25
			a.max_hp = 8
			a.walk_speed = 0.8; a.run_speed = 2.0
			a.level = 1; a.xp_value = 4
			a.gold_drop = Vector2i(0, 0); a.flee_range = 8.0
		"skeleton":
			a.display_name = "Risen Skeleton"
			a.setup_model("res://assets/chars/Skeleton_Minion.glb", 0.8)
			a.max_hp = 62; a.dmg_min = 7; a.dmg_max = 11; a.walk_speed = 2.2; a.run_speed = 5.0
			a.attack_range = 1.8; a.attack_interval = 1.4; a.level = 3; a.xp_value = 28; a.aggro_range = 12.0
			a.gold_drop = Vector2i(4, 14); a.loot_level = 3
			a.set_weapon_model(Assets.model_path("weapons", "Skeleton_Blade"))
		"skeleton_warrior":
			a.display_name = "Skeleton Warrior"
			a.setup_model("res://assets/chars/Skeleton_Warrior.glb", 0.82)
			a.max_hp = 100; a.armor = 8; a.dmg_min = 9; a.dmg_max = 14; a.walk_speed = 2.0; a.run_speed = 4.6
			a.attack_range = 1.9; a.attack_interval = 1.6; a.level = 4; a.xp_value = 40; a.aggro_range = 12.0
			a.gold_drop = Vector2i(6, 18); a.loot_level = 3; a.loot_boost = 0.1
			a.set_weapon_model(Assets.model_path("weapons", "Skeleton_Axe"))
			a.set_offhand_model(Assets.model_path("weapons", "Skeleton_Shield_Small_A"))
		"skeleton_archer":
			a.display_name = "Skeleton Archer"
			a.setup_model("res://assets/chars/Skeleton_Rogue.glb", 0.8)
			a.max_hp = 50; a.dmg_min = 7; a.dmg_max = 10; a.walk_speed = 2.2; a.run_speed = 4.6
			a.attack_kind = "ranged"; a.projectile = "skel_bolt"; a.attack_range = 14.0; a.attack_interval = 2.0
			a.level = 3; a.xp_value = 30; a.aggro_range = 16.0; a.gold_drop = Vector2i(4, 12); a.loot_level = 3
			a.set_weapon_model(Assets.model_path("weapons", "Skeleton_Crossbow"))
		"skeleton_mage":
			a.display_name = "Skeleton Mage"
			a.setup_model("res://assets/chars/Skeleton_Mage.glb", 0.8)
			a.max_hp = 55; a.dmg_min = 9; a.dmg_max = 13; a.walk_speed = 2.0; a.run_speed = 4.4
			a.attack_kind = "magic"; a.projectile = "dark_spark"; a.attack_range = 13.0; a.attack_interval = 2.2
			a.level = 4; a.xp_value = 36; a.aggro_range = 15.0; a.gold_drop = Vector2i(6, 16); a.loot_level = 3; a.loot_boost = 0.1
			a.set_weapon_model(Assets.model_path("weapons", "Skeleton_Staff"))
		"boss":
			a.display_name = "The Bone Warden"
			a.setup_model("res://assets/chars/Skeleton_Warrior.glb", 1.9)
			a.height = 4.6
			a.radius = 1.3
			a.max_hp = 1500; a.armor = 10; a.dmg_min = 18; a.dmg_max = 28; a.walk_speed = 2.2; a.run_speed = 4.8
			a.attack_range = 3.0; a.attack_interval = 2.2; a.level = 6; a.xp_value = 600; a.aggro_range = 15.0; a.leash = 60.0
			a.gold_drop = Vector2i(200, 300); a.loot_level = 5; a.loot_boost = 0.9; a.is_boss = true; a.stagger_resist = 1.0
			a.set_weapon_model(Assets.model_path("weapons", "Skeleton_Axe"))
			a.set_offhand_model(Assets.model_path("weapons", "Skeleton_Shield_Large_A"))
			var eye := OmniLight3D.new()
			eye.light_color = Color(0.4, 1.0, 0.45)
			eye.light_energy = 2.5
			eye.omni_range = 6.0
			eye.position = Vector3(0, 4.2, 0.4)
			a.add_child(eye)
	a.hp = a.max_hp
	if type == "skeleton" or type == "skeleton_warrior" or type == "boss":
		a.stagger_resist = max(a.stagger_resist, 0.15)

## Multiplies every surface colour of the actor's model (used for trolls and werewolves).
static func _tint(a: Actor, mul: Color) -> void:
	if a.model == null:
		return
	for mi in a.model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var src = m.get_active_material(i)
			if src is StandardMaterial3D:
				var d := (src as StandardMaterial3D).duplicate() as StandardMaterial3D
				d.albedo_color = d.albedo_color * mul
				m.set_surface_override_material(i, d)

## Rolls this creature's material drops. Returns [[base, count], ...]
static func roll_drops(type: String) -> Array:
	var out := []
	for d in DROPS.get(type, []):
		if randf() < float(d[3]):
			out.append([d[0], randi_range(int(d[1]), int(d[2]))])
	return out
