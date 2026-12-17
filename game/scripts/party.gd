class_name Party
## v0.5 follower control (Dad: "edit follower inventory and equipment; set tactics"). Each
## companion has their own gear (melee weapon, ranged weapon, shield, helmet, armour), a small
## pack for potions they drink when hurt, a stance and a preferred fighting style.
## Everything lives in Game.flags["party"] so it saves with the game.

const SLOTS := ["weapon", "ranged", "shield", "helmet", "armor"]
const SLOT_NAMES := {"weapon": "Melee weapon", "ranged": "Ranged weapon", "shield": "Shield", "helmet": "Helmet", "armor": "Armour"}
const PACK := 4
const STANCES := ["aggressive", "defensive", "passive", "hold", "home"]
const STANCE_NAMES := {"aggressive": "Aggressive", "defensive": "Defensive", "passive": "Follow (no fighting)", "hold": "Hold position", "home": "Guard home"}
const STYLES := ["melee", "ranged"]

static func data(name: String) -> Dictionary:
	if not Game.flags.has("party"):
		Game.flags["party"] = {}
	var p: Dictionary = Game.flags["party"]
	if not p.has(name):
		var gear := {}
		for s in SLOTS:
			gear[s] = null
		var pack := []
		pack.resize(PACK)
		p[name] = {"gear": gear, "pack": pack, "stance": "aggressive", "style": "ranged" if name in ["Elara", "Garran", "Wynn"] else "melee"}
	return p[name]

## Which companion slot an item goes in ("" if companions can't use it).
static func slot_for(it) -> String:
	if it == null:
		return ""
	var b := Game.base_of(it)
	match String(b.get("slot", "")):
		"weapon":
			return "weapon" if b.get("kind", "melee") == "melee" else "ranged"
		"shield", "helmet", "armor":
			return b["slot"]
	return ""

static func equip(a: Actor, inv_i: int) -> bool:
	var it = Game.inventory[inv_i]
	var s := slot_for(it)
	if s == "":
		return false
	var d := data(a.display_name)
	var old = d["gear"][s]
	d["gear"][s] = it
	Game.inventory[inv_i] = old
	if s == "weapon" and Game.base_of(it).get("two_handed", false) and d["gear"]["shield"] != null:
		if Game.add_item(d["gear"]["shield"]):
			d["gear"]["shield"] = null
	Game.inventory_changed.emit()
	apply(a)
	return true

static func unequip(a: Actor, s: String) -> bool:
	var d := data(a.display_name)
	var it = d["gear"].get(s)
	if it == null:
		return false
	if not Game.add_item(it):
		return false
	d["gear"][s] = null
	apply(a)
	return true

## Hand a consumable stack (potions, food) from your pack to the companion's.
static func give(a: Actor, inv_i: int) -> bool:
	var it = Game.inventory[inv_i]
	if it == null or not Game.base_of(it).get("consumable", false):
		return false
	var d := data(a.display_name)
	var pack: Array = d["pack"]
	for i in PACK:
		if pack[i] != null and pack[i]["base"] == it["base"]:
			pack[i]["count"] = int(pack[i]["count"]) + int(it.get("count", 1))
			Game.inventory[inv_i] = null
			Game.inventory_changed.emit()
			return true
	for i in PACK:
		if pack[i] == null:
			pack[i] = it
			Game.inventory[inv_i] = null
			Game.inventory_changed.emit()
			return true
	return false

static func take(a: Actor, pack_i: int) -> bool:
	var d := data(a.display_name)
	var it = d["pack"][pack_i]
	if it == null or not Game.add_item(it):
		return false
	d["pack"][pack_i] = null
	return true

static func set_stance(a: Actor, st: String) -> void:
	data(a.display_name)["stance"] = st
	apply(a)

static func set_style(a: Actor, st: String) -> void:
	data(a.display_name)["style"] = st
	apply(a)

static func armor_of(d: Dictionary) -> int:
	var n := 0
	for s in ["shield", "helmet", "armor"]:
		var it = d["gear"][s]
		if it != null:
			n += int(it.get("armor", 0))
	return n

## Re-applies gear, stance and style to a companion (after their base stats were set by level).
static func apply(a: Actor) -> void:
	var d := data(a.display_name)
	var base_armor := float(a.get_meta("base_armor", a.armor))
	a.armor = base_armor + armor_of(d)
	a.behavior = d["stance"] if d["stance"] != "home" else "aggressive"
	if Game.world and Game.world.has_method("station_home"):
		Game.world.station_home(a, d["stance"] == "home")
	if d["stance"] == "hold":
		if a.hold_pos == Vector3.INF:
			a.hold_pos = a.global_position
	else:
		a.hold_pos = Vector3.INF
	var bmin := float(a.get_meta("base_dmg_min", a.dmg_min))
	var bmax := float(a.get_meta("base_dmg_max", a.dmg_max))
	var use: Variant = null
	var ranged := false
	if d["style"] == "ranged" and d["gear"]["ranged"] != null:
		use = d["gear"]["ranged"]
		ranged = true
	elif d["gear"]["weapon"] != null and not (d["style"] == "ranged" and a.get_meta("def_kind", "melee") != "melee"):
		use = d["gear"]["weapon"]
	if use == null and d["style"] == "melee" and d["gear"]["weapon"] != null:
		use = d["gear"]["weapon"]
	if use != null:
		var b := Game.base_of(use)
		var wd: Array = use.get("dmg", b.get("dmg", [5, 8]))
		a.dmg_min = bmin * 0.5 + float(wd[0])
		a.dmg_max = bmax * 0.5 + float(wd[1])
		a.set_weapon_model(Assets.model_path("weapons", b["model"]))
		if ranged:
			a.attack_kind = "ranged" if b.get("kind", "") == "ranged" else "magic"
			a.projectile = "bolt" if a.attack_kind == "ranged" else "spark"
			a.attack_range = 14.0 if a.attack_kind == "ranged" else 13.0
		else:
			a.attack_kind = "melee"
			a.attack_range = 1.9
	else:
		a.dmg_min = bmin
		a.dmg_max = bmax
		a.attack_kind = a.get_meta("def_kind", "melee")
		a.projectile = a.get_meta("def_proj", "")
		a.attack_range = float(a.get_meta("def_range", 1.9))
		a.set_weapon_model(a.get_meta("def_weapon", ""))
	var sh = d["gear"]["shield"]
	var two: bool = use != null and Game.base_of(use).get("two_handed", false)
	if sh != null and not two:
		a.set_offhand_model(Assets.model_path("weapons", Game.base_of(sh)["model"]))
	elif ranged or two:
		a.set_offhand_model("")
	else:
		a.set_offhand_model(a.get_meta("def_offhand", ""))
	a.style = d["style"]

## Called by companions now and then: drink a healing potion from their pack when badly hurt.
static func maybe_drink(a: Actor) -> bool:
	if a.dead or a.hp > a.max_hp * 0.35:
		return false
	var d := data(a.display_name)
	var pack: Array = d["pack"]
	for i in PACK:
		var it = pack[i]
		if it == null:
			continue
		var b := Game.base_of(it)
		if int(b.get("heal", 0)) <= 0:
			continue
		a.hp = minf(a.max_hp, a.hp + float(b["heal"]) * 1.2)
		it["count"] = int(it.get("count", 1)) - 1
		if int(it["count"]) <= 0:
			pack[i] = null
		Fx.burst(a.global_position + Vector3.UP * 1.2, Color(1.0, 0.35, 0.35), 14, 2.0, 0.18, 0.6, -1.0)
		Game.notify.emit("%s drinks a %s" % [a.display_name, b["name"]], Color(0.9, 0.7, 0.7))
		return true
	return false
