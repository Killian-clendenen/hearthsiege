class_name Families
## v0.13.1: enemies feel distinct. Each creature family has its own voice (sounds and pitch),
## its own way of reacting when it spots you, and its own fighting habit:
##   beasts circle and dart in, goblins skirmish and bolt when hurt, brutes charge,
##   humans shout tactics and taunt, the undead never break, the Seck whisper, spiders lunge.
## Every individual also gets a little size and colour variation, and a few are named elites.

const FAMILY := {
	"wolf": "beast", "bear": "beast", "werewolf": "beast", "boar": "beast",
	"goblin": "goblin", "goblin_scout": "goblin", "goblin_guard": "goblin", "chieftain": "goblin",
	"skeleton": "undead", "skeleton_warrior": "undead", "skeleton_archer": "undead", "skeleton_mage": "undead",
	"boss": "undead", "drowned": "undead", "drowned_brute": "undead",
	"troll": "brute", "ogre": "brute", "giant": "brute",
	"bandit": "human", "bandit_archer": "human", "bandit_lord": "human", "cultist": "human", "cult_leader": "human",
	"pirate": "human", "pirate_gunner": "human", "pirate_captain": "human", "orc_raider": "human", "hermit": "human",
	"dark_elf": "seck", "dark_elf_mage": "seck", "dark_elf_archmage": "seck",
	"lizardman": "lizard", "lizard_shaman": "lizard",
	"giant_spider": "spider", "broodmother": "spider",
	"dragon": "dragon", "giant_squid": "dragon",
}

## [sound, volume dB, pitch] for aggro / hurt / attack / death.
const VOICE := {
	"beast": {"aggro": ["wolf_snarl", -2.0, 1.0], "hurt": ["creature_hurt_01", -8.0, 1.15], "attack": ["bite", -6.0, 1.0], "death": ["creature_die_01", -4.0, 1.1]},
	"goblin": {"aggro": ["goblin", -3.0, 1.1], "hurt": ["goblin", -6.0, 1.3], "attack": ["goblin", -8.0, 1.2], "death": ["goblin", -4.0, 0.85]},
	"undead": {"aggro": ["skeleton", -5.0, 0.9], "hurt": ["bones", -6.0, 1.1], "attack": ["chain_01", -12.0, 0.8], "death": ["bones", 0.0, 1.0]},
	"brute": {"aggro": ["creature_roar_02", 2.0, 0.7], "hurt": ["creature_hurt_01", -4.0, 0.65], "attack": ["creature_roar_01", -6.0, 0.6], "death": ["creature_die_01", 0.0, 0.6]},
	"human": {"aggro": ["drawKnife1", -4.0, 1.0], "hurt": ["cloth3", -8.0, 1.0], "attack": ["swing", -10.0, 0.95], "death": ["creature_die_01", -6.0, 1.35]},
	"seck": {"aggro": ["chain_01", -4.0, 0.7], "hurt": ["creature_hurt_01", -8.0, 1.5], "attack": ["metal_01", -10.0, 1.4], "death": ["creature_die_01", -4.0, 1.6]},
	"lizard": {"aggro": ["creature_hurt_01", -4.0, 1.4], "hurt": ["creature_hurt_01", -8.0, 1.6], "attack": ["bite", -6.0, 1.2], "death": ["creature_die_01", -4.0, 1.3]},
	"spider": {"aggro": ["bite", -4.0, 0.7], "hurt": ["creature_hurt_01", -8.0, 1.8], "attack": ["bite", -6.0, 0.8], "death": ["creature_die_01", -4.0, 1.9]},
	"dragon": {"aggro": ["creature_roar_01", 4.0, 0.55], "hurt": ["creature_hurt_01", -2.0, 0.5], "attack": ["fire", -4.0, 0.8], "death": ["creature_roar_02", 4.0, 0.45]},
}

## Shouted lines (only humans and goblins talk; the Seck whisper).
const BARKS := {
	"human_aggro": ["There! Get them!", "Fresh meat!", "Look what wandered in!", "Weapons out, lads!", "You picked the wrong road."],
	"human_ranged": ["Keep shooting!", "Loose! Loose!", "Pin them down!", "Stay back and shoot!"],
	"human_melee": ["Flank them!", "Surround them!", "Cut them off!", "Push in, together!", "Go round the side!"],
	"human_taunt": ["You're finished!", "Is that all you've got?", "Bleeding already?", "Lie down and it stops hurting."],
	"human_hurt": ["Fall back!", "I'm hit - cover me!", "Pull back, pull back!"],
	"cultist_aggro": ["The Master sees you!", "Blood for the dark!", "Kneel!"],
	"pirate_aggro": ["Boarders!", "Gut 'em, boys!", "Dead men tell no tales!"],
	"goblin_aggro": ["Shiny! Get it!", "Stab stab stab!", "Ours! OURS!", "Big-folk! Get 'im!"],
	"goblin_flee": ["Run away!", "Not fair! Not fair!", "Too stabby!"],
	"seck_aggro": ["...the seals break...", "...warm blood...", "...we remember...", "...kneel to the deep..."],
}

const ELITE_NAMES := {
	"beast": ["Old Scar", "Greymaw", "Ashpelt", "the Widowmaker", "Rimefang"],
	"goblin": ["Snag the Quick", "Grizzlegut", "Nub Two-Knives", "Skab Firestarter"],
	"undead": ["the Hollow Knight", "Sir Rattlebones", "the Gravewarden", "Marrowmourn"],
	"brute": ["Stonegut", "Old Mossback", "Brakka the Wall", "Gutcrusher"],
	"human": ["Black Harrow", "Red Jenna", "Mad Tobias", "One-Eyed Ruck", "Silas the Knife"],
	"seck": ["the Whisperer", "Vael's Shadow", "the Hollowed One"],
	"lizard": ["Sskarr Old-Scale", "the Fen Tyrant"],
	"spider": ["the Weaver Queen", "Silkmother"],
}

static var _last_bark_ms := -100000

static func family(type: String) -> String:
	return FAMILY.get(type.trim_prefix("tainted_"), "beast")

## Per-individual variety, called once a creature is configured.
static func vary(a: Actor) -> void:
	if a.model == null or a.is_boss or a.kind != "enemy":
		return
	var s := randf_range(0.92, 1.09)
	a.model.scale *= s
	a.set_meta("size_var", s)
	if a.enemy_type.begins_with("tainted_") or a.enemy_type in ["dragon", "giant_squid", "giant_spider", "broodmother"]:
		return   # these have custom shaders/skins
	var v := randf_range(0.88, 1.1)
	var tint := Color(v * randf_range(0.95, 1.05), v * randf_range(0.95, 1.05), v * randf_range(0.95, 1.05))
	a.set_meta("tint_var", tint)
	Creatures._tint(a, tint)
	var fam := family(a.enemy_type)
	if fam == "undead":
		a.leash *= 1.5   # the dead don't give up the chase
	elif fam == "brute":
		a.stagger_resist = maxf(a.stagger_resist, 0.5)

## Turns a creature into a named elite: a title, more health and damage, bigger, a golden halo,
## a better drop. Returns false if it can't be one.
static func make_elite(a: Actor) -> bool:
	if a.is_boss or a.kind != "enemy" or a.has_meta("elite"):
		return false
	var fam := family(a.enemy_type)
	if not ELITE_NAMES.has(fam):
		return false
	var names: Array = ELITE_NAMES[fam]
	a.set_meta("elite", true)
	a.display_name = "%s, %s" % [names[randi() % names.size()], a.display_name]
	a.max_hp *= 2.2
	a.hp = a.max_hp
	a.dmg_min *= 1.35
	a.dmg_max *= 1.35
	a.level += 2
	a.xp_value = int(a.xp_value * 3)
	a.loot_level += 1
	a.loot_boost += 0.6
	a.gold_drop = Vector2i(a.gold_drop.x * 2 + 10, a.gold_drop.y * 3 + 20)
	a.stagger_resist = minf(a.stagger_resist + 0.25, 0.9)
	if a.model:
		a.model.scale *= 1.15
	var halo := OmniLight3D.new()
	halo.name = "EliteHalo"
	halo.light_color = Color(1.0, 0.78, 0.3)
	halo.light_energy = 1.4
	halo.omni_range = 3.5
	halo.position = Vector3(0, a.height * 0.7, 0)
	a.add_child(halo)
	var ring := MeshInstance3D.new()
	ring.name = "EliteRing"
	var tm := TorusMesh.new()
	tm.inner_radius = a.radius * 1.15
	tm.outer_radius = a.radius * 1.15 + 0.07
	ring.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.8, 0.3, 0.75)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = m
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position.y = 0.06
	a.add_child(ring)
	return true

## Most wild and dungeon creatures have a small chance to spawn as named elites.
static func maybe_elite(a: Actor, group: String) -> void:
	if Game.test_mode or Game.shot_mode:
		return
	if group.begins_with("raid") or group in ["net", "seck_taint", "ramp", "ramp2"] or group.begins_with("shot_"):
		return
	if a.enemy_type in ["chieftain", "bandit_lord", "cult_leader", "pirate_captain", "broodmother", "dark_elf_archmage", "dragon", "giant_squid"]:
		return
	if randf() < 0.05:
		make_elite(a)

static func voice(a: Actor, what: String) -> void:
	var v: Dictionary = VOICE.get(family(a.enemy_type), {})
	if not v.has(what):
		return
	var s: Array = v[what]
	var pitch: float = s[2] / clampf(float(a.get_meta("size_var", 1.0)), 0.8, 1.2)
	if a.has_meta("elite"):
		pitch *= 0.88
	Audio.play_at(String(s[0]), a.global_position, float(s[1]), 0.1, pitch)

## A short line shouted over the creature's head (rate-limited so fights don't turn into a chat).
static func bark(a: Actor, key: String, force := false) -> String:
	if not BARKS.has(key) or a.dead or not a.is_inside_tree():
		return ""
	var now := Time.get_ticks_msec()
	if not force and (now - _last_bark_ms < 1800 or now - int(a.get_meta("bark_ms", -100000)) < 7000):
		return ""
	_last_bark_ms = now
	a.set_meta("bark_ms", now)
	var lines: Array = BARKS[key]
	var line: String = lines[randi() % lines.size()]
	var l := Label3D.new()
	l.text = line
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true          # same on-screen size near or far
	l.pixel_size = 0.0011
	l.font_size = 36
	l.outline_size = 12
	l.modulate = Color(1.0, 0.92, 0.75) if not key.begins_with("seck") else Color(0.8, 0.65, 1.0)
	l.outline_modulate = Color(0, 0, 0, 0.85)
	l.position = Vector3(0, a.height + 0.55, 0)
	l.name = "Bark"
	a.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", a.height + 1.05, 2.4)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.8).set_delay(1.6)
	tw.tween_callback(l.queue_free)
	a.set_meta("last_bark", line)
	return line

static func _bark_aggro_key(a: Actor) -> String:
	var t := a.enemy_type
	match family(t):
		"goblin":
			return "goblin_aggro"
		"seck":
			return "seck_aggro"
		"human":
			if t.begins_with("cult"):
				return "cultist_aggro"
			if t.begins_with("pirate"):
				return "pirate_aggro"
			return "human_aggro"
	return ""

## The moment a creature spots you.
static func on_aggro(a: Actor) -> void:
	voice(a, "aggro")
	var fam := family(a.enemy_type)
	var key := _bark_aggro_key(a)
	if key != "":
		bark(a, key)
	match fam:
		"brute":
			if a.anim_lock <= 0.0:
				a.anim_lock = a.play("taunt", 0.1, 1.0, true) * 0.8   # chest-beating roar
		"beast":
			if a.enemy_type == "wolf" and randf() < 0.5:
				Audio.play_at("wolf_howl", a.global_position, -6.0, 0.1)
		"human":
			if a.target:
				a.alert_pack(a.target)   # calls the others in
		"seck":
			Fx.burst(a.global_position + Vector3.UP * 1.2, Color(0.7, 0.4, 1.0), 14, 3.0, 0.3, 0.5, 0.0, true, 40.0)

static func on_hurt(a: Actor) -> void:
	if randf() < 0.35:
		voice(a, "hurt")

static func on_attack(a: Actor) -> void:
	if randf() < 0.5:
		voice(a, "attack")

static func on_death(a: Actor) -> void:
	voice(a, "death")

## Per-family tactics, run every AI think while the creature has a target.
static func think(a: Actor) -> void:
	var t := a.target
	if t == null or not is_instance_valid(t) or t.dead or a.anim_lock > 0.0:
		return
	var d := a.dist_to(t)
	var fam := family(a.enemy_type)
	var cd := float(a.spell_cd.get("tactic", 0.0))
	match fam:
		"beast":
			# circle at the edge of reach while the bite recharges, then dart in
			if a.enemy_type in ["wolf", "tainted_wolf"] and d > a.attack_range + 0.3 and d < 6.0 and a.attack_cd > 0.35 and cd <= 0.0:
				var side := 1.0 if (a.get_instance_id() % 2) == 0 else -1.0
				var to := a.global_position - t.global_position
				to.y = 0
				var ang := atan2(to.x, to.z) + side * 0.9
				a.tactic(t.global_position + Vector3(sin(ang), 0, cos(ang)) * 3.6, 0.9)
				a.spell_cd["tactic"] = 1.6
			elif a.enemy_type in ["boar", "tainted_boar"] and d > 4.0 and d < 13.0 and cd <= 0.0:
				a.charge(1.2, 2.0)   # boars gore in a straight line
				a.spell_cd["tactic"] = 6.0
		"goblin":
			if a.hp < a.max_hp * 0.3 and not a.has_meta("fled") and a.enemy_type != "chieftain":
				a.set_meta("fled", true)
				var away := a.global_position - t.global_position
				away.y = 0
				a.tactic(a.global_position + away.normalized() * 9.0, 3.0)
				bark(a, "goblin_flee", true)
			elif a.attack_cd > 0.5 and d < a.attack_range + 1.2 and cd <= 0.0 and randf() < 0.4:
				# stab and hop back
				var back := a.global_position - t.global_position
				back.y = 0
				a.tactic(a.global_position + back.normalized() * 2.5, 0.5)
				a.spell_cd["tactic"] = 2.5
		"brute":
			if d > 6.0 and d < 15.0 and cd <= 0.0:
				a.charge(1.5, 1.9)
				a.spell_cd["tactic"] = 8.0
				voice(a, "aggro")
				if a.world():
					Fx.dust(a.global_position, 10, Color(0.5, 0.45, 0.4))
		"spider":
			if d > 4.0 and d < 9.0 and cd <= 0.0:
				var dir := t.global_position - a.global_position
				dir.y = 0
				a.velocity += dir.normalized() * 11.0 + Vector3.UP * 3.0
				a.spell_cd["tactic"] = 5.0
		"human":
			if cd <= 0.0:
				a.spell_cd["tactic"] = randf_range(7.0, 12.0)
				if a.hp < a.max_hp * 0.3 and a.enemy_type in ["bandit", "bandit_archer", "pirate", "pirate_gunner"] and not a.has_meta("fled"):
					a.set_meta("fled", true)
					var away := a.global_position - t.global_position
					away.y = 0
					a.tactic(a.global_position + away.normalized() * 7.0, 2.2)
					bark(a, "human_hurt", true)
				elif t.hp < t.max_hp * 0.4:
					bark(a, "human_taunt")
					if a.anim_lock <= 0.0 and d > 3.0:
						a.anim_lock = a.play("taunt", 0.1, 1.2, true) * 0.6
				elif a.attack_kind != "melee":
					bark(a, "human_ranged")
				else:
					bark(a, "human_melee")
					# actually flank: step round to the target's side before closing in
					if d > 3.0 and d < 10.0:
						var to2 := a.global_position - t.global_position
						to2.y = 0
						var side2 := 1.0 if (a.get_instance_id() % 2) == 0 else -1.0
						var ang2 := atan2(to2.x, to2.z) + side2 * 1.2
						a.tactic(t.global_position + Vector3(sin(ang2), 0, cos(ang2)) * 3.0, 1.0)
		"seck":
			if cd <= 0.0:
				a.spell_cd["tactic"] = randf_range(9.0, 15.0)
				bark(a, "seck_aggro")
