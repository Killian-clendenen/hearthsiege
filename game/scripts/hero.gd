class_name Hero
extends Actor
## The player character: stats and gear come from Game, skills grow by use, and the hotbar
## abilities (Power Strike, Volley, Fireball, Heal, potions) live here.

const ABILITIES := {
	"power_strike": {"name": "Power Strike", "mana": 12, "cd": 6.0, "skill": "melee", "key": 1,
		"desc": "Your next melee blow hits for 250% damage and cleaves nearby foes."},
	"volley": {"name": "Volley", "mana": 14, "cd": 7.0, "skill": "ranged", "key": 2,
		"desc": "Loose five bolts in a fan. Needs a crossbow."},
	"fireball": {"name": "Fireball", "mana": 15, "cd": 1.4, "skill": "combat_magic", "key": 3,
		"desc": "Hurl a ball of fire that bursts on impact, burning everything nearby."},
	"heal": {"name": "Healing Light", "mana": 18, "cd": 3.0, "skill": "nature_magic", "key": 4,
		"desc": "Mend the most wounded member of your party (or yourself)."},
}

var power_ready := false
var regen_acc := 0.0

const HOOD := "Male_Ranger_Head_Hood"
const PAULDRON := "Male_Ranger_Acc_Pauldron"
const BRACER := "Male_Ranger_Arms_Bracer"

func _init() -> void:
	kind = "player"
	team = Team.PARTY
	display_name = "You"
	height = 2.3
	radius = 0.5
	walk_speed = 3.2
	run_speed = 6.4

func setup() -> void:
	setup_model("human:hero", 0.8)
	refresh_stats(true)
	refresh_gear()
	Game.equipment_changed.connect(refresh_gear)
	Game.stats_changed.connect(func(): refresh_stats(false))
	Game.skill_level_up.connect(_on_level_up)

func refresh_stats(fill: bool) -> void:
	var hp_frac := 1.0 if fill or max_hp <= 0 else hp / max_hp
	var mp_frac := 1.0 if fill or max_mana <= 0 else mana / max_mana
	max_hp = Game.max_hp()
	max_mana = Game.max_mana()
	hp = max_hp * hp_frac
	mana = max_mana * mp_frac
	mana_regen = 1.2 + Game.intelligence() * 0.06 + Game.buff_mod("mana_regen")
	hp_regen = Game.hp_regen()
	attack_kind = Game.weapon_kind()
	attack_range = {"melee": 2.0, "ranged": 18.0, "magic": 15.0}[attack_kind]
	projectile = "bolt" if attack_kind == "ranged" else "spark"

func refresh_gear() -> void:
	var w = Game.equipment["weapon"]
	set_weapon_model(Assets.model_path("weapons", Game.base_of(w)["model"]) if w != null else "")
	var s = Game.equipment["shield"]
	if s != null:
		set_offhand_model(Assets.model_path("weapons", Game.base_of(s)["model"]))
	elif w != null and Game.base_of(w)["kind"] == "ranged" and not Game.base_of(w).get("two_handed", false):
		set_offhand_model("")
	else:
		set_offhand_model("")
	var h = Game.equipment["helmet"]
	# v0.6 human hero: a helmet shows as the hood, body armour as the pauldron and bracers
	set_mesh_visible(HOOD, h != null)
	var a = Game.equipment["armor"]
	set_mesh_visible(PAULDRON, a != null)
	set_mesh_visible(BRACER, a != null)
	# v0.4: bronze / iron / steel gear shows its metal
	if model:
		Assets.untint(model, [HOOD, PAULDRON, BRACER])
		if h != null and Game.base_of(h).has("tint"):
			Assets.tint(model, Game.base_of(h)["tint"], [HOOD])
		if a != null and Game.base_of(a).has("tint"):
			Assets.tint(model, Game.base_of(a)["tint"], [PAULDRON, BRACER])
	if w != null and attach_r and Game.base_of(w).has("tint"):
		Assets.tint(attach_r, Game.base_of(w)["tint"])
	if s != null and attach_l and Game.base_of(s).has("tint"):
		Assets.tint(attach_l, Game.base_of(s)["tint"])
	_refresh_light_prop()
	refresh_stats(false)

# ------------------------------------------------------------------ v0.4: carried lights
var carry_light: OmniLight3D
var carry_prop: Node3D
var _flick_t := 0.0

## Lights (or puts away) a carried light item. Returns true if a light is now lit.
func toggle_light(base_id: String = "") -> bool:
	if base_id == "":
		base_id = "" if Game.carried_light() != "" else Game.best_light()
		if base_id == "" and Game.carried_light() == "":
			Game.notify.emit("You have no torch, lantern or light to carry. Craft one at a bench.", Color(1, 0.6, 0.4))
			return false
	elif Game.carried_light() == base_id:
		base_id = ""
	Game.flags["light"] = base_id
	refresh_gear()
	Audio.play("fire" if base_id == "torch" else "metalClick", -6.0)
	if base_id != "":
		Game.notify.emit("%s lit." % Game.BASES[base_id]["name"], Color(1, 0.85, 0.5))
	return base_id != ""

func _refresh_light_prop() -> void:
	var lid := Game.carried_light()
	if lid == "":
		if carry_light:
			carry_light.queue_free()
			carry_light = null
		if carry_prop:
			carry_prop.queue_free()
			carry_prop = null
		return
	var L: Dictionary = Game.BASES[lid]["light"]
	if carry_light == null:
		carry_light = OmniLight3D.new()
		carry_light.shadow_enabled = false
		carry_light.omni_attenuation = 1.1
		carry_light.light_specular = 0.15
		carry_light.position = Vector3(0.4, 2.1, 0.3)
		add_child(carry_light)
	carry_light.light_color = L["color"]
	carry_light.light_energy = L["energy"]
	carry_light.omni_range = L["range"]
	carry_light.set_meta("light_id", lid)
	if carry_prop:
		carry_prop.queue_free()
		carry_prop = null
	if lid == "torch" and Game.equipment["shield"] == null and not (Game.equipment["weapon"] != null and Game.base_of(Game.equipment["weapon"]).get("two_handed", false)):
		set_offhand_model(Assets.model_path("dungeon", "torch_lit"))
		if attach_l:
			for c in attach_l.get_children():
				(c as Node3D).scale = Vector3.ONE * 0.55
	else:
		carry_prop = Node3D.new()
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.11 if lid == "everglow" else 0.09
		sm.height = sm.radius * 2.0
		mi.mesh = sm
		mi.material_override = Assets.flat(L["color"], 0.3, 4.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		carry_prop.add_child(mi)
		carry_prop.position = Vector3(0.55, 2.35, 0.2) if lid == "everglow" else Vector3(0.38, 1.0, 0.18)
		add_child(carry_prop)

## Light flicker and the orb's bob; called from the hero's physics tick.
func _light_tick(delta: float) -> void:
	if carry_light == null:
		return
	if Game.carried_light() == "":
		_refresh_light_prop()
		return
	var lid: String = carry_light.get_meta("light_id", "")
	var L: Dictionary = Game.BASES[lid]["light"]
	_flick_t += delta
	if L.get("flicker", false):
		carry_light.light_energy = float(L["energy"]) * (0.85 + 0.15 * sin(_flick_t * 13.0) * sin(_flick_t * 7.3))
	if carry_prop and lid == "everglow":
		carry_prop.position.y = 2.35 + sin(_flick_t * 2.0) * 0.12

func attack_anim() -> String:
	var w = Game.equipment["weapon"]
	if w == null:
		return "attack1"
	var b := Game.base_of(w)
	match b["kind"]:
		"ranged":
			return "shoot2h" if b.get("two_handed", false) else "shoot"
		"magic":
			return "cast"
	if b.get("two_handed", false):
		return ["attack2h", "attack2h_b"][randi() % 2]
	if w["base"] == "dagger":
		return "stab"
	return ["attack1", "attack2", "attack3"][randi() % 3]

func start_attack(t: Actor) -> void:
	if power_ready and attack_kind == "melee":
		power_ready = false
		hit_mult = 2.5
		hit_cleave = true
		Fx.burst(center(), Color(1.0, 0.8, 0.3), 20, 3.0, 0.2, 0.4, 0.0, true)
	if attack_kind == "ranged" and Game.count_item("bolts") > 0:
		Game.remove_one("bolts")
		hit_mult *= 1.3
	super.start_attack(t)

func on_dealt_damage(amount: float, dkind: String, victim: Actor) -> void:
	var skill := "melee"
	if dkind == "ranged":
		skill = "ranged"
	elif dkind == "magic" or dkind == "fire":
		skill = "combat_magic"
	var xp := amount * 0.55
	if victim and victim.level > 1:
		xp *= 1.0 + 0.15 * (victim.level - 1)
	Game.add_skill_xp(skill, xp)

func _on_level_up(skill: String, lvl: int) -> void:
	Fx.level_up(self)
	Audio.play("levelup_spell", -2.0, 0.0)
	Audio.play("ui_confirmation_002", -4.0, 0.0)
	Game.notify.emit("%s skill increased to %d!" % [Game.SKILL_NAMES[skill], lvl], Color(1.0, 0.85, 0.35))

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_light_tick(delta)

# ------------------------------------------------------------------ abilities
func can_use(id: String) -> String:
	var a: Dictionary = ABILITIES[id]
	if dead:
		return "dead"
	if float(spell_cd.get(id, 0.0)) > 0.0:
		return "Not ready yet"
	if mana < float(a["mana"]):
		return "Not enough mana"
	if id == "volley" and Game.weapon_kind() != "ranged":
		return "Volley needs a crossbow equipped"
	if id == "power_strike" and Game.weapon_kind() != "melee":
		return "Power Strike needs a melee weapon"
	return ""

## target_actor may be null; ground is the point under the mouse.
func use_ability(id: String, target_actor: Actor, ground: Vector3) -> bool:
	var why := can_use(id)
	if why != "":
		Game.notify.emit(why, Color(1, 0.5, 0.4))
		Audio.play("ui_error_004", -8.0, 0.0)
		return false
	var a: Dictionary = ABILITIES[id]
	mana -= float(a["mana"])
	spell_cd[id] = float(a["cd"])
	match id:
		"power_strike":
			power_ready = true
			Audio.play_at("drawKnife1", global_position, -4.0)
			Fx.burst(center(), Color(1, 0.85, 0.4), 16, 2.0, 0.18, 0.5, 1.0, true)
			if target_actor and hostile_to(target_actor):
				order_attack(target_actor)
				attack_cd = 0.0
		"volley":
			var aim := ground if target_actor == null else target_actor.global_position
			face_towards(aim, true)
			var l := play("shoot2h", 0.05, 1.4, true)
			anim_lock = l * 0.6
			var base_dir := (aim - global_position)
			base_dir.y = 0
			base_dir = base_dir.normalized()
			var dmg := Game.roll_weapon_damage() * 0.9
			get_tree().create_timer(l * 0.3).timeout.connect(func():
				for i in 5:
					var dir := base_dir.rotated(Vector3.UP, deg_to_rad(-20 + i * 10))
					world().spawn_projectile_dir(self, dir, "bolt", dmg, "ranged")
				Audio.play_at("metalLatch", global_position, -2.0))
		"fireball":
			var aim := ground if target_actor == null else target_actor.global_position
			face_towards(aim, true)
			var l := play("cast", 0.05, 1.5, true)
			anim_lock = l * 0.5
			var dmg := randf_range(18, 26) * Game.spell_power("combat_magic")
			get_tree().create_timer(l * 0.3).timeout.connect(func():
				if not dead:
					world().spawn_fireball(self, aim, dmg))
		"heal":
			var worst: Actor = self
			var wf := hp / max_hp
			for o in get_tree().get_nodes_in_group("party"):
				var p := o as Actor
				if p.dead or dist_to(p) > 16:
					continue
				var f := p.hp / p.max_hp
				if f < wf:
					wf = f
					worst = p
			var l := play("cast_raise", 0.05, 1.4, true)
			anim_lock = l * 0.5
			var amount := 40.0 * Game.spell_power("nature_magic")
			var t := worst
			get_tree().create_timer(l * 0.35).timeout.connect(func():
				if is_instance_valid(t) and not t.dead:
					var before := t.hp
					t.heal_amount(amount)
					Fx.heal(t)
					Audio.play_at("heal", t.global_position, -2.0)
					Game.add_skill_xp("nature_magic", max(t.hp - before, 6.0) * 0.6 + 4.0))
	return true

func drink(base_id: String) -> bool:
	if dead:
		return false
	if Game.count_item(base_id) <= 0:
		Game.notify.emit("No %ss left" % Game.BASES[base_id]["name"].to_lower(), Color(1, 0.5, 0.4))
		return false
	if float(spell_cd.get("potion", 0.0)) > 0.0:
		return false
	var b: Dictionary = Game.BASES[base_id]
	if not b.get("consumable", false):
		return false
	Game.remove_one(base_id)
	spell_cd["potion"] = 1.0
	if b.has("buff"):
		var bf: Array = b["buff"]
		Game.add_buff(bf[0], bf[1], float(bf[2]), bf[3])
	if b.get("cure_poison", false):
		cure_poison()
		Fx.burst(center(), Color(0.5, 1.0, 0.5), 14, 1.5, 0.15, 0.6, 1.0, true)
	if b.has("heal"):
		heal_amount(float(b["heal"]))
		Fx.heal(self)
	if b.has("mana"):
		mana = min(max_mana, mana + float(b["mana"]))
		Fx.burst(center(), Color(0.4, 0.6, 1.0), 20, 1.5, 0.2, 0.8, 2.0, true)
	Audio.play_at("metalPot1" if b.get("food", false) else "item_misc_03", global_position, -4.0)
	Game.flags["ate_" + base_id] = true
	return true

func die(killer: Actor) -> void:
	super.die(killer)
	if world():
		world().on_player_died()

# ------------------------------------------------------------------ harvesting
var harvest: ResourceNode = null

func start_harvest(r: ResourceNode) -> void:
	harvest = r
	target = null
	has_move = false

func order_move(p: Vector3, keep_target: bool = false) -> void:
	harvest = null
	super.order_move(p, keep_target)

func order_attack(a: Actor) -> void:
	harvest = null
	super.order_attack(a)

func order_interact(n: Node) -> void:
	if not (n is ResourceNode):
		harvest = null
	super.order_interact(n)

func _combat_tick() -> void:
	if harvest != null:
		if not is_instance_valid(harvest) or harvest.hp <= 0:
			harvest = null
			return
		var p := harvest.global_position
		if flat_dist(p) <= harvest.interact_reach():
			has_move = false
			face_towards(p, true)
			if attack_cd <= 0.0 and anim_lock <= 0.0:
				attack_cd = ResourceNode.swing_time(harvest.skill())
				var l := play("attack1" if harvest.kind == "tree" else "attack2h", 0.1, 1.2 * 1.05 / attack_cd, true)
				anim_lock = l * 0.7
				var h := harvest
				get_tree().create_timer(l * 0.42).timeout.connect(func():
					if is_instance_valid(h) and h.hp > 0 and not dead:
						h.hit(self))
		else:
			move_target = p
			has_move = true
			if nav and world() and world().nav_ready and nav.target_position.distance_to(p) > 0.5:
				nav.target_position = p
		return
	super._combat_tick()
