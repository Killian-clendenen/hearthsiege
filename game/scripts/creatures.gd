class_name Creatures
## Stat blocks, models and material drops for every enemy and wild animal (v0.2 adds bears,
## trolls, werewolves and their human "hermit" form, goblin guards/scouts, deer, stags and birds).

const WILD_TYPES := ["deer", "stag", "bird"]
const DRAGON_SCALE := 1.55  # Grab3D "Dragon" (CC0): 3.6 m tall, 5 m nose to tail at scale 1
const SQUID_SCALE := 3.6    # Grab3D "Kraken" (CC0): 2.7 m tall, 3 m across the arms at scale 1

## Crafting materials dropped on death: [base, min, max, chance]
const DROPS := {
	"wolf": [["raw_meat", 1, 1, 0.85], ["hide", 1, 1, 0.7], ["bone", 1, 1, 0.45]],
	"boar": [["raw_meat", 1, 2, 1.0], ["hide", 1, 1, 0.8], ["bone", 1, 1, 0.4]],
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
	# v0.5
	"orc_raider": [["hide", 1, 1, 0.5], ["iron_ore", 1, 2, 0.3]],
	"lizardman": [["hide", 1, 2, 0.6], ["raw_meat", 1, 1, 0.3]],
	"lizard_shaman": [["moonpetal", 1, 1, 0.5], ["emerald", 1, 1, 0.12]],
	"bandit": [["leather", 1, 1, 0.3]],
	"bandit_archer": [["feather", 1, 2, 0.5]],
	"cultist": [["bone", 1, 1, 0.3], ["sapphire", 1, 1, 0.08]],
	"ogre": [["bone", 2, 4, 1.0], ["hide", 2, 3, 1.0], ["raw_meat", 2, 3, 0.8]],
	"giant": [["bone", 3, 5, 1.0], ["iron_ore", 2, 4, 1.0], ["ruby", 1, 1, 0.5]],
	# v0.8.1
	"dark_elf": [["silver_ore", 1, 1, 0.3], ["sapphire", 1, 1, 0.06]],
	"dark_elf_mage": [["moonpetal", 1, 2, 0.5], ["sapphire", 1, 1, 0.12]],
	"dark_elf_archmage": [["sapphire", 2, 3, 1.0], ["moonpetal", 3, 4, 1.0], ["silver_ingot", 2, 3, 1.0]],
	"giant_spider": [["spider_silk", 1, 2, 0.8], ["raw_meat", 1, 1, 0.3]],
	"broodmother": [["spider_silk", 5, 8, 1.0], ["emerald", 1, 2, 1.0], ["bone", 2, 4, 1.0]],
	# v0.10
	"pirate": [["leather", 1, 1, 0.3], ["pearl", 1, 1, 0.08]],
	"pirate_gunner": [["feather", 1, 2, 0.4], ["pearl", 1, 1, 0.08]],
	"pirate_captain": [["pearl", 2, 3, 1.0], ["silver_ingot", 1, 2, 1.0], ["sapphire", 1, 1, 0.5]],
	"drowned": [["bone", 1, 1, 0.4], ["pearl", 1, 1, 0.18]],
	"drowned_brute": [["bone", 1, 2, 0.8], ["pearl", 1, 2, 0.5]],
	"giant_squid": [["pearl", 4, 6, 1.0], ["raw_meat", 3, 5, 1.0], ["sapphire", 1, 2, 1.0]],
	# v0.19
	"giant_bat": [["hide", 1, 1, 0.5], ["raw_meat", 1, 1, 0.3]],
	"bog_wasp": [["feather", 1, 1, 0.2]],
	"giant_snake": [["hide", 1, 2, 0.8], ["raw_meat", 1, 2, 0.6], ["emerald", 1, 1, 0.05]],
	"green_slime": [["mushroom", 1, 1, 0.3], ["moonpetal", 1, 1, 0.12]],
	"hag_mother": [["emerald", 2, 3, 1.0], ["moonpetal", 3, 4, 1.0], ["antidote", 2, 3, 1.0]],
	"green_hag": [["herb", 2, 3, 1.0], ["moonpetal", 1, 2, 0.6], ["emerald", 1, 1, 0.25], ["antidote", 1, 1, 0.4]],
	"dragon": [["ruby", 1, 2, 1.0], ["emerald", 1, 2, 1.0], ["sapphire", 1, 2, 1.0], ["bone", 4, 6, 1.0], ["silver_ingot", 2, 3, 1.0]],
}

static func is_wild(type: String) -> bool:
	return type in WILD_TYPES

static func configure(a: Actor, type: String) -> void:
	if type.begins_with("tainted_"):
		_configure_tainted(a, type)
		return
	a.enemy_type = type
	a.kind = "enemy"
	a.team = Actor.Team.ENEMY
	match type:
		"wolf":
			a.display_name = "Grey Wolf"
			# v0.9: Grab3D "Wolf" (CC0, high detail) skinned onto the Quaternius wolf's rig and clips
			a.setup_model("res://assets/monsters/wolf.glb", 0.42)
			a.height = 1.2
			a.radius = 0.6
			a.max_hp = 40; a.dmg_min = 4; a.dmg_max = 7; a.walk_speed = 2.6; a.run_speed = 7.2
			a.attack_range = 1.5; a.attack_interval = 1.2; a.level = 1; a.xp_value = 14; a.aggro_range = 15.0
			a.gold_drop = Vector2i(0, 3); a.loot_level = 1
		"goblin", "goblin_scout", "goblin_guard":
			a.display_name = {"goblin": "Goblin Raider", "goblin_scout": "Goblin Scout", "goblin_guard": "Goblin Guard"}[type]
			# v0.9: Grab3D "Goblin Tinkerer" (CC0) on the UAL rig
			a.setup_model("ual:goblin", 0.66 if type != "goblin_guard" else 0.74)
			if type != "goblin_guard":
				a.set_weapon_model(Assets.model_path("weapons", "dagger"))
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
			a.setup_model("human:orc_chief", 0.8)
			a.heavy_weapon = true
			a.set_weapon_model(Assets.model_path("weapons", "axe_2handed"))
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
		"boar":
			# v0.13.1: Quaternius "Pig" (CC0, via poly.pizza) reshaped into a wild boar: bristly
			# dark coat, a ridge of mane and tusks; its hop clip doubles as the trot and the gore
			a.display_name = "Wild Boar"
			a.setup_model("res://assets/creatures/boar.glb", 0.165)
			_boar_dress(a)
			a.height = 1.0
			a.radius = 0.7
			a.max_hp = 95; a.armor = 3; a.dmg_min = 8; a.dmg_max = 13; a.walk_speed = 2.2; a.run_speed = 7.0
			a.attack_range = 1.6; a.attack_interval = 1.5; a.level = 2; a.xp_value = 32; a.aggro_range = 11.0
			a.gold_drop = Vector2i(0, 0); a.loot_level = 1; a.stagger_resist = 0.3
		"troll":
			a.display_name = "Hill Troll"
			# v0.9: Grab3D "Bridge Troll" (CC0) on the UAL rig, about 3.5 m tall
			a.setup_model("ual:troll", 1.55)
			a.height = 3.6
			a.radius = 1.0
			a.max_hp = 420; a.armor = 6; a.dmg_min = 16; a.dmg_max = 26; a.walk_speed = 1.6; a.run_speed = 3.6
			a.attack_range = 2.6; a.attack_interval = 2.2; a.level = 4; a.xp_value = 140; a.aggro_range = 13.0
			a.gold_drop = Vector2i(20, 45); a.loot_level = 3; a.loot_boost = 0.3; a.stagger_resist = 0.5
			a.regen_unless_fire = 9.0
			_tint(a, Color(0.82, 0.9, 0.8))
		"stonemaw":
			# v0.19.2: the Hollow Pass boss - a stone-hided troll, grey as scree
			a.display_name = "Stonemaw"
			a.setup_model("ual:troll", 2.0)
			a.height = 4.6
			a.radius = 1.3
			a.max_hp = 1600; a.armor = 14; a.dmg_min = 24; a.dmg_max = 36; a.walk_speed = 1.8; a.run_speed = 4.2
			a.attack_range = 3.2; a.attack_interval = 2.0; a.level = 8; a.xp_value = 800; a.aggro_range = 16.0; a.leash = 50.0
			a.gold_drop = Vector2i(240, 380); a.loot_level = 7; a.loot_boost = 0.9; a.is_boss = true; a.stagger_resist = 1.0
			a.regen_unless_fire = 14.0
			_tint(a, Color(0.62, 0.64, 0.68))
		"werewolf":
			a.display_name = "Werewolf"
			# v0.9: Grab3D "Werewolf" (CC0) on the UAL rig
			a.setup_model("ual:werewolf", 1.15)
			a.height = 2.8
			a.radius = 0.8
			a.max_hp = 230; a.armor = 5; a.dmg_min = 14; a.dmg_max = 22; a.walk_speed = 2.6; a.run_speed = 7.4
			a.attack_range = 2.0; a.attack_interval = 1.1; a.level = 4; a.xp_value = 110; a.aggro_range = 17.0
			a.gold_drop = Vector2i(5, 20); a.loot_level = 3; a.loot_boost = 0.2; a.stagger_resist = 0.35
			_tint(a, Color(0.72, 0.66, 0.62))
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
			a.setup_model("human:hermit", 0.78, ["Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Knife", "Throwable"])
			a.height = 2.0
			a.max_hp = 230
			a.leash = 8.0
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
			a.setup_model("ual:skeleton", 0.9)
			_tint(a, Color(0.96, 0.94, 0.9))
			a.max_hp = 62; a.dmg_min = 7; a.dmg_max = 11; a.walk_speed = 2.2; a.run_speed = 5.0
			a.attack_range = 1.8; a.attack_interval = 1.4; a.level = 3; a.xp_value = 28; a.aggro_range = 12.0
			a.gold_drop = Vector2i(4, 14); a.loot_level = 3
			a.set_weapon_model(Assets.model_path("weapons", "Skeleton_Blade"))
		"skeleton_warrior":
			a.display_name = "Skeleton Warrior"
			a.setup_model("ual:skeleton", 0.94)
			_tint(a, Color(0.86, 0.83, 0.8))
			a.max_hp = 100; a.armor = 8; a.dmg_min = 9; a.dmg_max = 14; a.walk_speed = 2.0; a.run_speed = 4.6
			a.attack_range = 1.9; a.attack_interval = 1.6; a.level = 4; a.xp_value = 40; a.aggro_range = 12.0
			a.gold_drop = Vector2i(6, 18); a.loot_level = 3; a.loot_boost = 0.1
			a.set_weapon_model(Assets.model_path("weapons", "Skeleton_Axe"))
			a.set_offhand_model(Assets.model_path("weapons", "Skeleton_Shield_Small_A"))
		"skeleton_archer":
			a.display_name = "Skeleton Archer"
			a.setup_model("ual:skeleton", 0.88)
			_tint(a, Color(0.84, 0.92, 0.82))
			a.max_hp = 50; a.dmg_min = 7; a.dmg_max = 10; a.walk_speed = 2.2; a.run_speed = 4.6
			a.attack_kind = "ranged"; a.projectile = "skel_bolt"; a.attack_range = 14.0; a.attack_interval = 2.0
			a.level = 3; a.xp_value = 30; a.aggro_range = 16.0; a.gold_drop = Vector2i(4, 12); a.loot_level = 3
			a.set_weapon_model(Assets.model_path("weapons", "Skeleton_Crossbow"))
		"skeleton_mage":
			a.display_name = "Skeleton Mage"
			a.setup_model("ual:skeleton", 0.9)
			_tint(a, Color(0.9, 0.82, 0.98))
			a.max_hp = 55; a.dmg_min = 9; a.dmg_max = 13; a.walk_speed = 2.0; a.run_speed = 4.4
			a.attack_kind = "magic"; a.projectile = "dark_spark"; a.attack_range = 13.0; a.attack_interval = 2.2
			a.level = 4; a.xp_value = 36; a.aggro_range = 15.0; a.gold_drop = Vector2i(6, 16); a.loot_level = 3; a.loot_boost = 0.1
			a.set_weapon_model(Assets.model_path("weapons", "Skeleton_Staff"))
		"boss":
			a.display_name = "The Bone Warden"
			a.setup_model("ual:skeleton", 2.05)
			_tint(a, Color(0.72, 0.72, 0.78))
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
		# ---- v0.5: raiders, bandits, cultists and the big wandering threats
		"orc_raider":
			a.display_name = "Orc Raider"
			a.setup_model("human:orc", 0.8)
			a.set_weapon_model(Assets.model_path("weapons", "axe_1handed"))
			a.height = 2.2
			a.radius = 0.6
			a.max_hp = 115; a.armor = 5; a.dmg_min = 10; a.dmg_max = 15; a.walk_speed = 2.3; a.run_speed = 5.4
			a.attack_range = 1.9; a.attack_interval = 1.5; a.level = 4; a.xp_value = 48; a.aggro_range = 14.0
			a.gold_drop = Vector2i(6, 18); a.loot_level = 3; a.stagger_resist = 0.2
		"lizardman", "lizard_shaman":
			a.display_name = "Lizardman" if type == "lizardman" else "Lizardman Shaman"
			a.setup_model("human:" + type, 0.8)
			a.set_weapon_model(Assets.model_path("weapons", "Skeleton_Blade" if type == "lizardman" else "staff"))
			a.height = 1.9
			a.radius = 0.5
			a.max_hp = 82; a.armor = 3; a.dmg_min = 8; a.dmg_max = 12; a.walk_speed = 2.4; a.run_speed = 5.8
			a.attack_range = 1.7; a.attack_interval = 1.3; a.level = 3; a.xp_value = 34; a.aggro_range = 13.0
			a.gold_drop = Vector2i(3, 10); a.loot_level = 3
			if type == "lizard_shaman":
				a.max_hp = 64; a.attack_kind = "magic"; a.projectile = "dark_spark"; a.attack_range = 12.0; a.attack_interval = 2.1
				a.xp_value = 40
		"bandit", "bandit_archer":
			a.display_name = "Bandit" if type == "bandit" else "Bandit Archer"
			if type == "bandit":
				a.setup_model("human:bandit", 0.8)
				a.set_weapon_model(Assets.model_path("weapons", "dagger"))
				a.max_hp = 80; a.dmg_min = 8; a.dmg_max = 13; a.attack_range = 1.7; a.attack_interval = 1.1
			else:
				a.setup_model("human:bandit_archer", 0.8)
				a.set_weapon_model(Assets.model_path("weapons", "crossbow_1handed"))
				a.max_hp = 60; a.dmg_min = 7; a.dmg_max = 11
				a.attack_kind = "ranged"; a.projectile = "bolt"; a.attack_range = 14.0; a.attack_interval = 2.0
			a.armor = 3; a.walk_speed = 2.4; a.run_speed = 5.8; a.level = 3; a.xp_value = 36; a.aggro_range = 15.0
			a.gold_drop = Vector2i(8, 24); a.loot_level = 3
		"bandit_lord":
			a.display_name = "Varn the Bandit Lord"
			a.setup_model("human:bandit_lord", 0.8)
			a.heavy_weapon = true
			a.set_weapon_model(Assets.model_path("weapons", "sword_2handed"))
			a.height = 2.5
			a.max_hp = 700; a.armor = 10; a.dmg_min = 16; a.dmg_max = 25; a.walk_speed = 2.4; a.run_speed = 5.2
			a.attack_range = 2.3; a.attack_interval = 1.6; a.level = 6; a.xp_value = 420; a.aggro_range = 14.0; a.leash = 40.0
			a.gold_drop = Vector2i(150, 250); a.loot_level = 5; a.loot_boost = 0.8; a.is_boss = true; a.stagger_resist = 0.8
		"cultist", "cult_leader":
			a.display_name = "Ashen Cultist" if type == "cultist" else "Morvane the Ashen"
			a.setup_model("human:" + type, 0.8 if type == "cultist" else 0.88)
			a.set_weapon_model(Assets.model_path("weapons", "staff"))
			a.max_hp = 66; a.armor = 2; a.dmg_min = 9; a.dmg_max = 14; a.walk_speed = 2.0; a.run_speed = 4.6
			a.attack_kind = "magic"; a.projectile = "dark_spark"; a.attack_range = 13.0; a.attack_interval = 2.2
			a.level = 4; a.xp_value = 40; a.aggro_range = 15.0; a.gold_drop = Vector2i(6, 20); a.loot_level = 3
			if type == "cult_leader":
				a.max_hp = 360; a.armor = 5; a.dmg_min = 16; a.dmg_max = 24; a.projectile = "fireball"; a.xp_value = 200
				a.gold_drop = Vector2i(60, 120); a.loot_level = 4; a.loot_boost = 0.6
		"ogre":
			a.display_name = "Ogre"
			a.setup_model("human:ogre", 1.45)
			a.heavy_weapon = true
			a.set_weapon_model(Assets.model_path("weapons", "Skeleton_Axe"))
			a.height = 4.0
			a.radius = 1.1
			a.max_hp = 520; a.armor = 6; a.dmg_min = 20; a.dmg_max = 30; a.walk_speed = 1.8; a.run_speed = 4.2
			a.attack_range = 2.8; a.attack_interval = 2.2; a.level = 5; a.xp_value = 180; a.aggro_range = 14.0
			a.gold_drop = Vector2i(20, 50); a.loot_level = 4; a.loot_boost = 0.3; a.stagger_resist = 0.6
		"giant":
			a.display_name = "Hill Giant"
			a.setup_model("human:giant", 2.1)
			a.heavy_weapon = true
			a.set_weapon_model(Assets.model_path("weapons", "axe_2handed"))
			a.height = 5.2
			a.radius = 1.4
			a.max_hp = 1200; a.armor = 9; a.dmg_min = 26; a.dmg_max = 40; a.walk_speed = 2.0; a.run_speed = 4.4
			a.attack_range = 3.6; a.attack_interval = 2.4; a.level = 7; a.xp_value = 450; a.aggro_range = 16.0; a.leash = 50.0
			a.gold_drop = Vector2i(80, 160); a.loot_level = 5; a.loot_boost = 0.7; a.is_boss = true; a.stagger_resist = 1.0
		"dark_elf":
			a.display_name = "Seck Thrall"
			a.setup_model("human:dark_elf", 0.8)
			a.set_weapon_model(Assets.model_path("weapons", "sword_1handed"))
			a.max_hp = 130; a.armor = 6; a.dmg_min = 12; a.dmg_max = 18; a.walk_speed = 2.4; a.run_speed = 6.0
			a.attack_range = 1.8; a.attack_interval = 1.2; a.level = 5; a.xp_value = 64; a.aggro_range = 15.0
			a.gold_drop = Vector2i(12, 30); a.loot_level = 4; a.loot_boost = 0.15
		"dark_elf_mage", "dark_elf_archmage":
			var boss_ := type == "dark_elf_archmage"
			a.display_name = "Malyth the Seck-Touched" if boss_ else "Seck Spell-Weaver"
			a.setup_model("human:" + type, 0.8)
			a.set_weapon_model(Assets.model_path("weapons", "staff"))
			a.max_hp = 90; a.armor = 3; a.dmg_min = 16; a.dmg_max = 24; a.walk_speed = 2.2; a.run_speed = 5.0
			a.attack_kind = "magic"; a.projectile = "shadow_bolt"; a.attack_range = 14.0; a.attack_interval = 1.9
			a.level = 5; a.xp_value = 72; a.aggro_range = 16.0; a.gold_drop = Vector2i(14, 34); a.loot_level = 4; a.loot_boost = 0.2
			if boss_:
				a.height = 2.3
				a.max_hp = 1150; a.armor = 7; a.dmg_min = 24; a.dmg_max = 36; a.projectile = "void_orb"; a.attack_interval = 2.0
				a.level = 7; a.xp_value = 720; a.aggro_range = 18.0; a.leash = 45.0
				a.gold_drop = Vector2i(250, 400); a.loot_level = 6; a.loot_boost = 0.9; a.is_boss = true; a.stagger_resist = 0.9
			var aura := OmniLight3D.new()
			aura.light_color = Color(0.65, 0.3, 1.0)
			aura.light_energy = 1.4 if boss_ else 0.7
			aura.omni_range = 5.0 if boss_ else 3.0
			aura.position = Vector3(0, 1.6, 0.3)
			a.add_child(aura)
		"giant_spider", "broodmother":
			var bm_ := type == "broodmother"
			a.display_name = "The Broodmother" if bm_ else "Giant Spider"
			# Quaternius "Spider" (CC0, animated); about 5 m long at scale 1
			a.setup_model("res://assets/creatures/spider.glb", 0.9 if bm_ else 0.34)
			a.height = 2.0 if bm_ else 0.9
			a.radius = 1.8 if bm_ else 0.8
			a.max_hp = 140; a.armor = 4; a.dmg_min = 11; a.dmg_max = 17; a.walk_speed = 2.6; a.run_speed = 7.0
			a.attack_range = 1.8; a.attack_interval = 1.1; a.level = 5; a.xp_value = 58; a.aggro_range = 15.0
			a.gold_drop = Vector2i(0, 0); a.loot_level = 4
			a.set_meta("venom", [8.0 if bm_ else 4.0, 6.0])   # v0.18
			if bm_:
				a.max_hp = 1400; a.armor = 9; a.dmg_min = 26; a.dmg_max = 38; a.walk_speed = 2.2; a.run_speed = 5.4
				a.attack_range = 3.4; a.attack_interval = 1.8; a.level = 7; a.xp_value = 800; a.aggro_range = 16.0; a.leash = 45.0
				a.gold_drop = Vector2i(120, 220); a.loot_level = 6; a.loot_boost = 0.9; a.is_boss = true; a.stagger_resist = 1.0
			_spider_skin(a, bm_)
		# ---- v0.19: things of the dark and the swamp (Quaternius CC0 models)
		"giant_bat":
			a.display_name = "Giant Bat"
			a.setup_model("res://assets/creatures/bat.glb", 0.22)
			a.hover_h = 1.5
			a.height = 2.2
			a.radius = 0.6
			a.max_hp = 34; a.armor = 0; a.dmg_min = 4; a.dmg_max = 7; a.walk_speed = 3.6; a.run_speed = 7.8
			a.attack_range = 1.6; a.attack_interval = 0.9; a.level = 2; a.xp_value = 16; a.aggro_range = 14.0
			a.gold_drop = Vector2i(0, 0); a.loot_level = 1
		"bog_wasp":
			a.display_name = "Bog Wasp"
			a.setup_model("res://assets/creatures/wasp.glb", 0.3)
			a.hover_h = 1.2
			a.height = 1.9
			a.radius = 0.55
			a.max_hp = 26; a.armor = 0; a.dmg_min = 3; a.dmg_max = 6; a.walk_speed = 3.4; a.run_speed = 7.4
			a.attack_range = 1.5; a.attack_interval = 1.0; a.level = 2; a.xp_value = 14; a.aggro_range = 13.0
			a.gold_drop = Vector2i(0, 0); a.loot_level = 1
			a.set_meta("venom", [3.0, 5.0])
			a.set_meta("venom_chance", 0.6)
		"giant_snake":
			a.display_name = "Giant Marsh Viper"
			# v0.19.2 size pass: the Quaternius snake rears its head, so at 0.62 it read as a
			# 1.5 m green column. Smaller, it reads as a coiled viper.
			a.setup_model("res://assets/creatures/snake.glb", 0.44)
			a.height = 0.9
			a.radius = 0.7
			a.max_hp = 95; a.armor = 3; a.dmg_min = 9; a.dmg_max = 14; a.walk_speed = 2.2; a.run_speed = 5.6
			a.attack_range = 2.0; a.attack_interval = 1.4; a.level = 4; a.xp_value = 42; a.aggro_range = 11.0
			a.gold_drop = Vector2i(0, 0); a.loot_level = 3
			a.set_meta("venom", [6.0, 8.0])
			a.set_meta("venom_chance", 0.5)
		"green_slime":
			a.display_name = "Green Slime"
			a.setup_model("res://assets/creatures/slime.glb", 0.75)
			a.height = 1.1
			a.radius = 0.65
			a.max_hp = 70; a.armor = 1; a.dmg_min = 6; a.dmg_max = 10; a.walk_speed = 1.4; a.run_speed = 3.2
			a.attack_range = 1.5; a.attack_interval = 1.5; a.level = 3; a.xp_value = 30; a.aggro_range = 10.0
			a.gold_drop = Vector2i(0, 4); a.loot_level = 2
			# Dad's notes: "green slimes that regenerate unless burned"
			a.regen_unless_fire = 7.0
			a.set_meta("venom", [3.0, 4.0])
			a.set_meta("venom_chance", 0.3)
		"green_hag", "hag_mother":
			var hm_ := type == "hag_mother"
			a.display_name = "Mother Grisel" if hm_ else "Green Hag"
			a.setup_model("human:" + type, 0.8)
			a.set_weapon_model(Assets.model_path("weapons", "staff"))
			a.max_hp = 150; a.armor = 3; a.dmg_min = 13; a.dmg_max = 19; a.walk_speed = 1.9; a.run_speed = 4.4
			a.attack_kind = "magic"; a.projectile = "hex_bolt"; a.attack_range = 13.0; a.attack_interval = 2.0
			a.level = 5; a.xp_value = 90; a.aggro_range = 16.0; a.gold_drop = Vector2i(20, 50); a.loot_level = 4; a.loot_boost = 0.35
			if hm_:
				a.height = 2.4
				a.max_hp = 900; a.armor = 6; a.dmg_min = 20; a.dmg_max = 30; a.attack_interval = 1.7
				a.level = 6; a.xp_value = 520; a.aggro_range = 18.0; a.leash = 45.0
				a.gold_drop = Vector2i(150, 260); a.loot_level = 5; a.loot_boost = 0.8; a.is_boss = true; a.stagger_resist = 0.8
				a.regen_unless_fire = 4.0   # she heals from the bog unless you burn her
			var hglow := OmniLight3D.new()
			hglow.light_color = Color(0.4, 1.0, 0.35)
			hglow.light_energy = 0.6
			hglow.omni_range = 3.5
			hglow.position = Vector3(0, 1.5, 0.3)
			a.add_child(hglow)
		# ---- v0.19.1: the bosses of the deep levels
		"ossuary_king":
			a.display_name = "The Ossuary King"
			a.setup_model("ual:skeleton", 1.7)
			_tint(a, Color(0.9, 0.8, 0.55))
			a.height = 3.8
			a.radius = 1.1
			a.max_hp = 1900; a.armor = 12; a.dmg_min = 22; a.dmg_max = 34; a.walk_speed = 2.2; a.run_speed = 5.0
			a.attack_range = 2.8; a.attack_interval = 1.9; a.level = 8; a.xp_value = 900; a.aggro_range = 15.0; a.leash = 60.0
			a.gold_drop = Vector2i(300, 450); a.loot_level = 7; a.loot_boost = 1.0; a.is_boss = true; a.stagger_resist = 1.0
			a.set_weapon_model(Assets.model_path("weapons", "Skeleton_Blade"))
			a.set_offhand_model(Assets.model_path("weapons", "Skeleton_Shield_Large_A"))
			var crown := OmniLight3D.new()
			crown.light_color = Color(1.0, 0.8, 0.4)
			crown.light_energy = 1.0
			crown.omni_range = 5.0
			crown.position = Vector3(0, 3.4, 0.3)
			a.add_child(crown)
		"gaoler":
			a.display_name = "Brisk the Gaoler"
			a.setup_model("human:gaoler", 0.8)
			a.heavy_weapon = true
			a.set_weapon_model(Assets.model_path("weapons", "axe_2handed"))
			a.height = 2.5
			a.max_hp = 1100; a.armor = 11; a.dmg_min = 20; a.dmg_max = 30; a.walk_speed = 2.3; a.run_speed = 5.0
			a.attack_range = 2.3; a.attack_interval = 1.7; a.level = 7; a.xp_value = 650; a.aggro_range = 14.0; a.leash = 40.0
			a.gold_drop = Vector2i(200, 320); a.loot_level = 6; a.loot_boost = 0.9; a.is_boss = true; a.stagger_resist = 0.8
		"viper_queen":
			a.display_name = "Old Coil, the Viper Queen"
			a.setup_model("res://assets/creatures/snake.glb", 0.95)
			a.height = 2.2
			a.radius = 1.4
			a.max_hp = 1400; a.armor = 8; a.dmg_min = 20; a.dmg_max = 30; a.walk_speed = 2.0; a.run_speed = 5.4
			a.attack_range = 3.2; a.attack_interval = 1.6; a.level = 7; a.xp_value = 700; a.aggro_range = 15.0; a.leash = 45.0
			a.gold_drop = Vector2i(220, 340); a.loot_level = 6; a.loot_boost = 0.9; a.is_boss = true; a.stagger_resist = 1.0
			a.set_meta("venom", [10.0, 8.0])
			a.set_meta("venom_chance", 0.7)
		"dragon":
			a.display_name = "Emberwing the Drake"
			# v0.9: Grab3D "Dragon" (CC0, 24k triangles), animated by the creature_flex shader: it
			# beats its wings, rears and strikes, and takes to the air when it moves
			a.setup_model("res://assets/monsters/dragon.glb", DRAGON_SCALE)
			_flex_setup(a, {"wing_l_root": Vector3(-0.45, 2.05, 0.2), "wing_r_root": Vector3(0.35, 2.05, 0.0), "neck_root": Vector3(0.0, 2.0, 0.55),
				"tail_root": Vector3(0.3, 1.2, -0.8), "roughness": 0.62, "specular": 0.45})
			a.flex_hover = 1.6
			a.height = 5.0
			a.radius = 2.2
			a.max_hp = 2400; a.armor = 12; a.dmg_min = 30; a.dmg_max = 46; a.walk_speed = 2.4; a.run_speed = 6.0
			a.attack_kind = "magic"; a.projectile = "fireball"; a.attack_range = 14.0; a.attack_interval = 2.6
			a.level = 9; a.xp_value = 1200; a.aggro_range = 22.0; a.leash = 70.0
			a.gold_drop = Vector2i(400, 700); a.loot_level = 6; a.loot_boost = 1.0; a.is_boss = true; a.stagger_resist = 1.0
			var glow := OmniLight3D.new()
			glow.light_color = Color(1.0, 0.45, 0.2)
			glow.light_energy = 2.0
			glow.omni_range = 9.0
			glow.position = Vector3(0, 3.0, 1.0)
			a.add_child(glow)
		# ---- v0.10: the coast and the Grey Sea
		"pirate", "pirate_gunner":
			a.display_name = "Cove Pirate" if type == "pirate" else "Pirate Gunner"
			# Grab3D "Pirate" (CC0) on the UAL rig
			a.setup_model("ual:pirate", 0.8)
			a.max_hp = 96; a.armor = 3; a.dmg_min = 9; a.dmg_max = 14; a.walk_speed = 2.4; a.run_speed = 5.8
			a.attack_range = 1.7; a.attack_interval = 1.15; a.level = 4; a.xp_value = 44; a.aggro_range = 15.0
			a.gold_drop = Vector2i(8, 22); a.loot_level = 3; a.loot_boost = 0.05
			if type == "pirate":
				a.set_weapon_model(Assets.model_path("weapons", "sword_1handed"))
			else:
				a.set_weapon_model(Assets.model_path("weapons", "crossbow_1handed"))
				a.max_hp = 70; a.attack_kind = "ranged"; a.projectile = "bolt"; a.attack_range = 15.0; a.attack_interval = 2.2
		"pirate_captain":
			a.display_name = "Captain Blackwake"
			a.setup_model("ual:pirate", 0.92)
			a.heavy_weapon = true
			a.set_weapon_model(Assets.model_path("weapons", "sword_2handed"))
			a.height = 2.3
			a.max_hp = 950; a.armor = 9; a.dmg_min = 18; a.dmg_max = 28; a.walk_speed = 2.4; a.run_speed = 5.6
			a.attack_range = 2.3; a.attack_interval = 1.5; a.level = 7; a.xp_value = 560; a.aggro_range = 15.0; a.leash = 40.0
			a.gold_drop = Vector2i(180, 300); a.loot_level = 5; a.loot_boost = 0.8; a.is_boss = true; a.stagger_resist = 0.8
		"drowned", "drowned_brute":
			var br_ := type == "drowned_brute"
			a.display_name = "Drowned Brute" if br_ else "Drowned One"
			# Grab3D "Stylized Zombie" (CC0) on the UAL rig, sea-bleached and weed-green
			a.setup_model("ual:drowned", 1.02 if br_ else 0.8)
			a.height = 2.4 if br_ else 1.9
			a.radius = 0.7 if br_ else 0.5
			a.max_hp = 88; a.armor = 2; a.dmg_min = 8; a.dmg_max = 13; a.walk_speed = 1.7; a.run_speed = 4.6
			a.attack_range = 1.6; a.attack_interval = 1.4; a.level = 4; a.xp_value = 40; a.aggro_range = 14.0
			a.gold_drop = Vector2i(0, 6); a.loot_level = 3; a.stagger_resist = 0.2
			if br_:
				a.heavy_weapon = true
				a.max_hp = 260; a.armor = 5; a.dmg_min = 15; a.dmg_max = 23; a.attack_range = 2.1; a.attack_interval = 1.9
				a.xp_value = 120; a.gold_drop = Vector2i(4, 16); a.loot_level = 4; a.loot_boost = 0.2; a.stagger_resist = 0.6
		"giant_squid":
			a.display_name = "The Thing Below"
			# Grab3D "Kraken" (CC0), animated by the creature_flex shader: the arms writhe and the
			# body rears and slams down on the deck. It is rooted in the sea beside the ship.
			a.setup_model("res://assets/monsters/squid.glb", SQUID_SCALE)
			_flex_setup(a, {"wing_y": Vector2(100.0, 101.0), "tail_amp": 0.0, "neck_root": Vector3(0.0, 1.2, -1.6), "neck_len": 3.0,
				"tent_y": 1.35, "tent_amp": 0.22, "breath": 0.02, "head_sway": 0.06, "roughness": 0.45, "specular": 0.55})
			a.anchored = true
			a.on_boat = true
			a.height = 7.0
			a.radius = 4.0
			a.max_hp = 2600; a.armor = 10; a.dmg_min = 24; a.dmg_max = 36; a.walk_speed = 0.0; a.run_speed = 0.0
			a.attack_range = 6.5; a.attack_interval = 2.4; a.level = 8; a.xp_value = 1100; a.aggro_range = 30.0; a.leash = 999.0
			a.gold_drop = Vector2i(250, 400); a.loot_level = 6; a.loot_boost = 0.9; a.is_boss = true; a.stagger_resist = 1.0
	a.hp = a.max_hp
	# v0.6: the low-poly creature models lose their plastic sheen (matte, slightly muted colours)
	if a.model and not a.model_path.begins_with("human:") and type != "bear" and a.flex == null and not type in ["giant_spider", "broodmother"]:
		var mul := Color(0.9, 0.88, 0.85)
		if type.begins_with("skeleton") or type == "boss":
			mul = Color(0.88, 0.84, 0.74)
		elif type.begins_with("drowned"):
			mul = Color(0.62, 0.8, 0.72)   # sea-bleached, weed-green
		elif type == "pirate_captain":
			mul = Color(0.75, 0.6, 0.6)
		_naturalize(a, mul)
	if type == "skeleton" or type == "skeleton_warrior" or type == "boss":
		a.stagger_resist = max(a.stagger_resist, 0.15)

static var _nat_cache := {}

## Matte, slightly muted versions of a model's materials (shared per source material and colour).
static func _naturalize(a: Actor, mul: Color) -> void:
	if _nat_cache.size() > 400:
		_nat_cache.clear()   # tinted (per-actor) materials would otherwise pile up
	for mi in a.model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var src = m.get_active_material(i)
			if not (src is StandardMaterial3D):
				continue
			var key := "%d_%s" % [(src as Material).get_instance_id(), mul.to_html()]
			if not _nat_cache.has(key):
				var d := (src as StandardMaterial3D).duplicate() as StandardMaterial3D
				d.albedo_color = d.albedo_color * mul
				d.roughness = maxf(d.roughness, 0.88)
				d.metallic = minf(d.metallic, 0.1)
				d.metallic_specular = 0.28
				_nat_cache[key] = d
			m.set_surface_override_material(i, _nat_cache[key])

static var _spider_mats := {}

## v0.9: no detailed spider model fit, so the Quaternius spider gets real materials instead of
## flat grey plastic: mottled, bristly chitin (procedural noise albedo + bump, triplanar, a
## soft rim) and glowing markings and eyes.
static func _spider_skin(a: Actor, bm: bool) -> void:
	var key := "bm" if bm else "sp"
	if not _spider_mats.has(key):
		var nz := FastNoiseLite.new()
		nz.noise_type = FastNoiseLite.TYPE_CELLULAR
		nz.frequency = 0.035
		nz.fractal_type = FastNoiseLite.FRACTAL_FBM
		nz.fractal_octaves = 3
		var grad := Gradient.new()
		if bm:
			grad.set_color(0, Color(0.05, 0.03, 0.06))
			grad.set_color(1, Color(0.3, 0.2, 0.34))
		else:
			grad.set_color(0, Color(0.06, 0.045, 0.035))
			grad.set_color(1, Color(0.36, 0.27, 0.19))
		var alb := NoiseTexture2D.new()
		alb.width = 512; alb.height = 512; alb.seamless = true
		alb.noise = nz; alb.color_ramp = grad
		var hair := FastNoiseLite.new()
		hair.noise_type = FastNoiseLite.TYPE_SIMPLEX
		hair.frequency = 0.25
		var nrm := NoiseTexture2D.new()
		nrm.width = 512; nrm.height = 512; nrm.seamless = true
		nrm.as_normal_map = true; nrm.bump_strength = 6.0; nrm.noise = hair
		var body := StandardMaterial3D.new()
		body.albedo_texture = alb
		body.normal_enabled = true
		body.normal_texture = nrm
		body.normal_scale = 0.8
		body.uv1_triplanar = true
		body.uv1_scale = Vector3(0.6, 0.6, 0.6)
		body.roughness = 0.58
		body.metallic_specular = 0.55
		body.rim_enabled = true
		body.rim = 0.55
		body.rim_tint = 0.4
		var mark := StandardMaterial3D.new()
		mark.albedo_color = Color(0.75, 0.12, 0.08) if not bm else Color(0.85, 0.1, 0.35)
		mark.emission_enabled = true
		mark.emission = mark.albedo_color
		mark.emission_energy_multiplier = 0.9 if not bm else 1.6
		mark.roughness = 0.3
		_spider_mats[key] = [body, mark]
	var mats: Array = _spider_mats[key]
	for mi in a.model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var src = m.mesh.surface_get_material(i)
			var red: bool = src is StandardMaterial3D and (src as StandardMaterial3D).albedo_color.r > (src as StandardMaterial3D).albedo_color.g * 2.0
			m.set_surface_override_material(i, mats[1] if red else mats[0])

static var _flex_shader: Shader

## v0.9: swaps a single-mesh creature's materials for the creature_flex vertex-animation shader
## (keeping its textures) and hands the material to the Actor, which drives it.
static func _flex_setup(a: Actor, params: Dictionary) -> void:
	if _flex_shader == null:
		_flex_shader = load("res://shaders/creature_flex.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _flex_shader
	for mi in a.model.find_children("*", "MeshInstance3D", true, false):
		var src = (mi as MeshInstance3D).mesh.surface_get_material(0)
		if src is StandardMaterial3D:
			m.set_shader_parameter("albedo_tex", (src as StandardMaterial3D).albedo_texture)
			if (src as StandardMaterial3D).normal_texture:
				m.set_shader_parameter("normal_tex", (src as StandardMaterial3D).normal_texture)
				m.set_shader_parameter("has_normal", true)
		(mi as MeshInstance3D).material_override = m
	for k in params:
		m.set_shader_parameter(k, params[k])
	m.set_shader_parameter("t_offset", randf() * 10.0)
	a.flex = m
	a._resolve_anims()

## v0.13.1: turns the farm pig into a wild boar (colour, mane, tusks, clip mapping).
static func _boar_dress(a: Actor) -> void:
	_tint(a, Color(0.42, 0.3, 0.24))
	var head: Node3D = a.model.find_child("Head", true, false)
	var torso: Node3D = a.model.find_child("Torso", true, false)
	var tusk_m := StandardMaterial3D.new()
	tusk_m.albedo_color = Color(0.93, 0.9, 0.8)
	tusk_m.roughness = 0.5
	var mane_m := StandardMaterial3D.new()
	mane_m.albedo_color = Color(0.13, 0.1, 0.08)
	mane_m.roughness = 1.0
	if head:
		for sx in [-1.0, 1.0]:
			var t := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.0
			cm.bottom_radius = 0.0022
			cm.height = 0.013
			t.mesh = cm
			t.material_override = tusk_m
			head.add_child(t)
			# bone space: +y runs along the snout
			t.position = Vector3(sx * 0.0045, 0.013, -0.004)
			t.rotation = Vector3(-0.9, 0.0, sx * 0.5)
	if torso:
		# a low bristle ridge along the spine
		var mane := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.006, 0.004, 0.028)
		mane.mesh = pm
		mane.material_override = mane_m
		torso.add_child(mane)
		mane.position = Vector3(0, 0.004, 0.012)
		mane.rotation.x = PI * 0.5
	if a.anim:
		var hop := a._find_anim(["Jump"])
		if hop != "":
			a.anim.get_animation(hop).loop_mode = Animation.LOOP_LINEAR
			for k in ["walk", "run", "attack1", "attack2", "attack3", "hit", "hit2"]:
				a.anims[k] = hop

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
	if type.begins_with("tainted_"):
		type = type.substr(8)
		if randf() < 0.7:
			out.append(["seck_ichor", 1])
	for d in DROPS.get(type, []):
		if randf() < float(d[3]):
			out.append([d[0], randi_range(int(d[1]), int(d[2]))])
	return out


# ================================================================== v0.13 Seck-tainted animals
const TAINT := Color(0.62, 0.25, 1.0)
## A wolf or bear the Seck have got into: tougher, angrier, with a violet rim-glow, a purple aura
## and a faint light. Type "tainted_wolf" / "tainted_bear".
static func _configure_tainted(a: Actor, type: String) -> void:
	var base := type.substr(8)
	configure(a, base)
	a.enemy_type = type
	a.kind = "enemy"
	a.team = Actor.Team.ENEMY
	a.display_name = "Seck-tainted " + a.display_name.replace("Grey ", "").replace("Brown ", "")
	a.max_hp = round(a.max_hp * 1.6)
	a.hp = a.max_hp
	a.dmg_min *= 1.3
	a.dmg_max *= 1.3
	a.level += 1
	a.xp_value *= 1.8
	a.aggro_range = maxf(a.aggro_range, 18.0)
	a.ignore_safe = false
	a.set_meta("tainted", true)
	if a.model:
		Assets.tint(a.model, Color(0.62, 0.5, 0.72))
	var rim := ShaderMaterial.new()
	rim.shader = load("res://shaders/seck_rim.gdshader")
	if a.flash_mat:
		a.flash_mat.next_pass = rim
	elif a.model:
		for mi in a.model.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_overlay = rim
	var aura := MeshInstance3D.new()
	aura.name = "SeckAura"
	var tm := TorusMesh.new()
	tm.inner_radius = a.radius * 1.3
	tm.outer_radius = a.radius * 1.3 + 0.22
	tm.rings = 32
	tm.ring_segments = 8
	aura.mesh = tm
	var am := StandardMaterial3D.new()
	am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	am.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	am.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	am.albedo_color = Color(TAINT.r, TAINT.g, TAINT.b, 0.55)
	am.cull_mode = BaseMaterial3D.CULL_DISABLED
	aura.material_override = am
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aura.position.y = 0.08
	a.add_child(aura)
	var l := OmniLight3D.new()
	l.name = "SeckLight"
	l.light_color = TAINT
	l.light_energy = 1.4
	l.omni_range = 4.5
	l.position.y = a.height * 0.6
	a.add_child(l)
	var tw := aura.create_tween().set_loops()
	tw.tween_property(aura, "scale", Vector3.ONE * 1.25, 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_property(aura, "scale", Vector3.ONE, 0.9).set_trans(Tween.TRANS_SINE)
