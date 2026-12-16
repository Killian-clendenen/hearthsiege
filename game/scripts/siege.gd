class_name Siege
extends Node
## v0.15 Valheim-style building and base defence.
## - Home tiers (Camp -> Homestead -> Holdfast -> Keep), upgraded at any workbench. Higher tiers
##   unlock stronger defences and let benches craft from chests within 20 m.
## - Outdoor pieces can be built anywhere within ~20 m of a workbench; a Field Workbench can be
##   put down anywhere in the wilds.
## - Defences have health: palisades, ramparts, gates, watchtowers (manned by guards), traps.
##   Raiders and siege brutes hack at them; F (or Repair all at a bench) mends them.
## - Home raids come every couple of days once you've fortified, bigger at higher home tiers.

const BENCH_R := 20.0
const BENCHES := ["bench", "workbench"]
const TIERS := [
	{"name": "Camp", "cost": {}, "desc": "A workbench and a few logs."},
	{"name": "Homestead", "cost": {"wood": 20, "stone": 10, "hide": 4},
		"desc": "A tool rack and a grindstone. Recipes cost 10% less and crafted gear is better; benches craft from chests within 20 m. Unlocks palisade gates and watchtowers."},
	{"name": "Holdfast", "cost": {"wood": 30, "stone": 30, "iron_ingot": 6},
		"desc": "An anvil and vice. Recipes cost 20% less and crafted gear is a grade better. Unlocks stone ramparts and bear traps; watchtowers get a second guard."},
	{"name": "Keep", "cost": {"stone": 40, "iron_ingot": 10, "steel_ingot": 3, "gold": 150},
		"desc": "A master's workshop. Recipes cost 30% less. Unlocks iron-bound gates and stone towers."},
]
## hp, home tier needed, what repairs cost per full repair, kind
const DEF := {
	"palisade": {"hp": 400.0, "tier": 1, "repair": "wood", "kind": "wall"},
	"spikes": {"hp": 120.0, "tier": 1, "repair": "wood", "kind": "trap", "dmg": 22.0},
	"wood_gate": {"hp": 500.0, "tier": 2, "repair": "wood", "kind": "gate"},
	"watchtower": {"hp": 700.0, "tier": 2, "repair": "wood", "kind": "tower", "guards": 1, "top": 4.2},
	"rampart": {"hp": 1200.0, "tier": 3, "repair": "stone", "kind": "wall"},
	"bear_trap": {"hp": 200.0, "tier": 3, "repair": "stone", "kind": "trap", "dmg": 45.0, "slow": true},
	"iron_gate": {"hp": 1600.0, "tier": 4, "repair": "stone", "kind": "gate"},
	"stone_tower": {"hp": 1800.0, "tier": 4, "repair": "stone", "kind": "tower", "guards": 2, "top": 5.6},
}
const HOME_RAID_EVERY := 2      # days between home raids once you have defences
const HOME_BANDS := {
	"bandits": ["bandit", "bandit_archer"],
	"goblins": ["goblin", "goblin_guard"],
	"orcs": ["orc_raider", "goblin"],
	"skeletons": ["skeleton", "skeleton_archer"],
}

var world: World
var home_raid := {}             # {actors, center, t, tier}
var _t := 0.0
var _trap_cd := {}              # trap piece -> seconds

# ------------------------------------------------------------------ tiers
static func home_tier() -> int:
	return clampi(int(Game.flags.get("home_tier", 1)), 1, 4)

static func tier_name(t: int = -1) -> String:
	return TIERS[(home_tier() if t < 0 else t) - 1]["name"]

## Recipes get cheaper at better workshops: 100% / 90% / 80% / 70% of the materials (gold unchanged).
const DISCOUNT := [1.0, 0.9, 0.8, 0.7]
static func tier_cost(cost: Dictionary) -> Dictionary:
	var f: float = DISCOUNT[home_tier() - 1]
	if f >= 1.0:
		return cost
	var out := {}
	for k in cost:
		out[k] = int(cost[k]) if k == "gold" else maxi(1, int(ceil(int(cost[k]) * f)))
	return out

static func piece_tier(id: String) -> int:
	return int(DEF[id]["tier"]) if DEF.has(id) else 1

## Upgrades the home one tier, paying from the pack (and nearby chests at Homestead+).
func upgrade_home() -> String:
	var t := home_tier()
	if t >= 4:
		return "Your home is already a Keep."
	var cost: Dictionary = TIERS[t]["cost"]
	if not GameUI.cost_ok(cost):
		return "Not enough materials: " + GameUI.cost_text(cost)
	GameUI.pay_cost(cost)
	Game.flags["home_tier"] = t + 1
	Game.notify.emit("Your home is now a %s! %s" % [TIERS[t]["name"], TIERS[t]["desc"]], Color(0.7, 1.0, 0.6))
	Audio.play("build_wood", 0.0)
	_dress_benches()
	return ""

# ------------------------------------------------------------------ benches & build zone
func benches() -> Array:
	var out := []
	if world == null or world.build == null:
		return out
	for lot in world.build.lots:
		if not lot.editable:
			continue
		for p in lot.pieces.values():
			if (p as BuildPiece).def_id in BENCHES and is_instance_valid(p):
				out.append(p)
	return out

static func flat_d(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func near_bench(pos: Vector3, r: float = BENCH_R) -> BuildPiece:
	for b in benches():
		if flat_d((b as BuildPiece).global_position, pos) <= r:
			return b
	return null

## Chests a bench can craft from (Homestead or better): every chest within 20 m of the bench.
func storage_near(pos: Vector3) -> Array:
	var out := []
	if home_tier() < 2:
		return out
	for lot in world.build.lots:
		if not lot.editable:
			continue
		for p in lot.pieces.values():
			var bp := p as BuildPiece
			if bp.def_id == "chest" and flat_d(bp.global_position, pos) <= BENCH_R and bp.data.has("items"):
				out.append(bp.data["items"])
	return out

## Visible upgrades on every bench: grindstone (2), anvil (3), banner (4).
func _dress_benches() -> void:
	for b in benches():
		var bp := b as BuildPiece
		var want := home_tier()
		if int(bp.get_meta("tier_vis", 1)) == want:
			continue
		var old := bp.get_node_or_null("TierProps")
		if old:
			old.free()
		var root := Node3D.new()
		root.name = "TierProps"
		bp.add_child(root)
		bp.set_meta("tier_vis", want)
		if want >= 2:
			var gs := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.32
			cm.bottom_radius = 0.32
			cm.height = 0.14
			gs.mesh = cm
			gs.material_override = world.build.mats["stone"]
			gs.rotation.z = PI * 0.5
			gs.position = Vector3(1.25, 0.55, 0.2)
			root.add_child(gs)
			world.build._box(root, Vector3(0.1, 0.5, 0.5), Vector3(1.25, 0.25, 0.2), world.build.mats["timber"])
		if want >= 3:
			var anv := Assets.flat(Color(0.16, 0.16, 0.18), 0.35)
			anv.metallic = 0.8
			world.build._box(root, Vector3(0.55, 0.22, 0.28), Vector3(-1.3, 0.62, 0.0), anv)
			world.build._box(root, Vector3(0.3, 0.5, 0.3), Vector3(-1.3, 0.25, 0.0), world.build.mats["timber"])
		if want >= 4:
			var ban := Assets.model("dungeon", "banner_patternA_red")
			ban.position = Vector3(0, 0, -0.9)
			root.add_child(ban)

# ------------------------------------------------------------------ structure health
static func is_def(p) -> bool:
	return p is BuildPiece and is_instance_valid(p) and DEF.has((p as BuildPiece).def_id)

static func max_hp(p: BuildPiece) -> float:
	return float(DEF[p.def_id]["hp"])

static func hp(p: BuildPiece) -> float:
	return float(p.data.get("hp", max_hp(p)))

func damage_piece(p: BuildPiece, amount: float, src: Actor = null) -> void:
	if not is_def(p) or amount <= 0.0:
		return
	var h := hp(p) - amount
	p.data["hp"] = h
	_hp_label(p)
	Fx.chips(p.global_position + Vector3.UP * 1.2, DEF[p.def_id]["repair"] == "wood")
	Audio.play_at("wood_03" if DEF[p.def_id]["repair"] == "wood" else "mine", p.global_position, -4.0, 0.15)
	if h <= 0.0:
		destroy_piece(p)
	elif not p.has_meta("warned") and h < max_hp(p) * 0.5:
		p.set_meta("warned", true)
		Game.notify.emit("Your %s is breaking!" % BuildSystem.PIECES[p.def_id]["name"].to_lower(), Color(1.0, 0.55, 0.35))

func destroy_piece(p: BuildPiece) -> void:
	if not is_instance_valid(p):
		return
	Game.notify.emit("Your %s was destroyed!" % BuildSystem.PIECES[p.def_id]["name"].to_lower(), Color(1.0, 0.35, 0.3))
	Fx.dust(p.global_position + Vector3.UP * 0.6, 24)
	Fx.chips(p.global_position + Vector3.UP, DEF[p.def_id]["repair"] == "wood")
	Audio.play_at("wood_03", p.global_position, 2.0, 0.1, 0.6)
	for g in p.get_meta("guards", []):
		if is_instance_valid(g):
			(g as Node).queue_free()
	p.lot.pieces.erase(p.key)
	p.queue_free()
	Game.flags["structures_lost"] = int(Game.flags.get("structures_lost", 0)) + 1

func _hp_label(p: BuildPiece) -> void:
	var l: Label3D = p.get_node_or_null("HpLabel")
	var h := hp(p)
	if h >= max_hp(p) - 0.5:
		if l:
			l.queue_free()
		return
	if l == null:
		l = Label3D.new()
		l.name = "HpLabel"
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.fixed_size = true
		l.pixel_size = 0.0011
		l.font = Game.font("bold")
		l.font_size = 30
		l.outline_size = 8
		l.no_depth_test = true
		l.position.y = BuildSystem.PIECES[p.def_id].get("size", Vector3(1, 2, 1)).y + 0.5
		p.add_child(l)
	var fr := clampf(h / max_hp(p), 0.0, 1.0)
	var bars := int(round(fr * 10.0))
	l.text = "%s\n%s %d/%d" % ["|".repeat(bars) + ".".repeat(10 - bars), BuildSystem.PIECES[p.def_id]["name"], int(h), int(max_hp(p))]
	l.modulate = Color(0.5, 1.0, 0.45).lerp(Color(1.0, 0.3, 0.2), 1.0 - fr)

## What a repair costs: the piece's material, in proportion to the damage (at least 1).
static func repair_cost(p: BuildPiece) -> Dictionary:
	if not is_def(p):
		return {}
	var miss := 1.0 - hp(p) / max_hp(p)
	if miss <= 0.001:
		return {}
	var mat: String = DEF[p.def_id]["repair"]
	var base := int(BuildSystem.PIECES[p.def_id]["cost"].get(mat, 4))
	return {mat: maxi(1, int(ceil(base * miss)))}

func repair(p: BuildPiece) -> String:
	var c := repair_cost(p)
	if c.is_empty():
		return "It doesn't need repairs."
	if not Game.can_afford(c):
		return "Repairs need %s." % GameUI.cost_text(c)
	Game.pay(c)
	p.data["hp"] = max_hp(p)
	if p.has_meta("warned"):
		p.remove_meta("warned")
	_hp_label(p)
	Audio.play_at("build_wood", p.global_position, -2.0)
	Fx.dust(p.global_position + Vector3.UP * 0.4, 8)
	return ""

## Repairs every damaged defence within 20 m of `pos`. Returns how many were mended.
func repair_all(pos: Vector3) -> int:
	var n := 0
	for p in defences():
		if flat_d((p as BuildPiece).global_position, pos) <= BENCH_R + 10.0 and not repair_cost(p).is_empty():
			if repair(p) == "":
				n += 1
	return n

func defences() -> Array:
	var out := []
	if world == null or world.build == null:
		return out
	for lot in world.build.lots:
		if not lot.editable:
			continue
		for p in lot.pieces.values():
			if is_def(p):
				out.append(p)
	return out

# ------------------------------------------------------------------ gates
func toggle_gate(p: BuildPiece) -> void:
	var open := not bool(p.data.get("open", false))
	set_gate(p, open)
	Audio.play_at("doorOpen_1" if open else "doorClose_1", p.global_position, 0.0, 0.05, 0.7)

func set_gate(p: BuildPiece, open: bool) -> void:
	p.data["open"] = open
	for c in p.get_children():
		if c is CollisionShape3D and String(c.name).begins_with("GateLeaf"):
			(c as CollisionShape3D).disabled = open
	for side in ["LeafL", "LeafR"]:
		var h: Node3D = p.find_child(side, true, false)
		if h:
			var tw := h.create_tween()
			tw.tween_property(h, "rotation:y", (deg_to_rad(-95.0) if side == "LeafL" else deg_to_rad(95.0)) if open else 0.0, 0.6).set_trans(Tween.TRANS_QUAD)

# ------------------------------------------------------------------ tick
func _process(delta: float) -> void:
	if world == null or world.player == null:
		return
	_t -= delta
	for k in _trap_cd.keys():
		_trap_cd[k] = float(_trap_cd[k]) - delta
	if _t > 0.0:
		return
	_t = 0.2
	_dress_benches()
	_tick_towers()
	if NetSession.is_client():
		return
	_tick_traps()
	_tick_attackers()
	_tick_home_raid()

## Every tower keeps its guards (spawned on load, replaced a day after they fall).
func _tick_towers() -> void:
	for p in defences():
		var bp := p as BuildPiece
		if DEF[bp.def_id]["kind"] != "tower":
			continue
		var want := int(DEF[bp.def_id]["guards"]) + (1 if bp.def_id == "watchtower" and home_tier() >= 3 else 0)
		var gs: Array = bp.get_meta("guards", []).filter(func(g): return is_instance_valid(g) and not (g as Actor).dead)
		while gs.size() < want:
			gs.append(_spawn_guard(bp, gs.size()))
		bp.set_meta("guards", gs)

func _spawn_guard(p: BuildPiece, idx: int) -> Actor:
	var top := float(DEF[p.def_id]["top"])
	var off := Vector3(-0.6 + idx * 1.2, 0, 0)
	var spot := p.global_transform * (off + Vector3.UP * (top + 0.1))
	var a := Actor.new()
	a.kind = "npc"
	a.team = Actor.Team.NEUTRAL
	a.display_name = "Tower Guard"
	a.height = 2.0
	a.setup_model("human:guard", 0.8, ["1H_Sword_Offhand", "Badge_Shield", "Round_Shield", "Spike_Shield", "2H_Sword", "Knife_Offhand", "Knife"])
	a.set_weapon_model(Assets.model_path("weapons", "crossbow_1handed"))
	a.attack_kind = "ranged"
	a.projectile = "bolt"
	a.attack_range = 26.0
	a.attack_interval = 1.6
	a.dmg_min = 8.0
	a.dmg_max = 13.0
	a.max_hp = 160.0
	a.hp = 160.0
	a.armor = 8
	a.leash = 0.0
	a.ai_enabled = true
	a.walk_speed = 0.0
	a.run_speed = 0.0
	a.set_meta("warden", true)
	a.set_meta("tower", true)
	a.rotation.y = p.global_rotation.y + PI
	world.add_child(a)
	a.global_position = spot
	a.home = spot
	a.add_to_group("tower_guards")
	return a

## Traps bite any enemy that steps on them, and wear out as they do.
func _tick_traps() -> void:
	var traps := defences().filter(func(p): return DEF[(p as BuildPiece).def_id]["kind"] == "trap")
	if traps.is_empty():
		return
	for o in get_tree().get_nodes_in_group("enemies"):
		var e := o as Actor
		if e == null or e.dead or e.team != Actor.Team.ENEMY:
			continue
		for t in traps:
			var bp := t as BuildPiece
			if not is_instance_valid(bp) or float(_trap_cd.get(bp, 0.0)) > 0.0:
				continue
			if flat_d(bp.global_position, e.global_position) < 1.2 + e.radius and absf(bp.global_position.y - e.global_position.y) < 1.5:
				_trap_cd[bp] = 1.2
				e.take_damage(float(DEF[bp.def_id]["dmg"]), world.player, "melee")
				if DEF[bp.def_id].get("slow", false):
					e.slow_t = maxf(e.slow_t, 3.0)
				Audio.play_at("metal_01" if bp.def_id == "bear_trap" else "wood_03", bp.global_position, -2.0)
				Fx.burst(bp.global_position + Vector3.UP * 0.3, Color(0.7, 0.1, 0.08), 12, 3.0, 0.12, 0.5, -9.0, false)
				damage_piece(bp, 12.0)
				var anim: Node3D = bp.find_child("Jaws", true, false)
				if anim:
					var tw := anim.create_tween()
					tw.tween_property(anim, "scale:y", 1.6, 0.08)
					tw.tween_property(anim, "scale:y", 1.0, 0.4)

## Raiders hack at walls in their way; siege brutes go looking for them.
func _tick_attackers() -> void:
	var defs := defences().filter(func(p): return DEF[(p as BuildPiece).def_id]["kind"] != "trap")
	if defs.is_empty():
		return
	for o in get_tree().get_nodes_in_group("raiders"):
		var r := o as Actor
		if r == null or r.dead or not is_instance_valid(r):
			continue
		# busy with a fight close by: let the normal AI handle it
		if r.target != null and is_instance_valid(r.target) and not r.target.dead and r.dist_to(r.target) < 7.0 and not r.has_meta("breaker"):
			continue
		var best: BuildPiece = null
		var bd := 1e9
		var reach := 30.0 if r.has_meta("breaker") or r.has_meta("home_raid") else 4.5
		for p in defs:
			var bp := p as BuildPiece
			if not is_instance_valid(bp):
				continue
			var d := flat_d(bp.global_position, r.global_position) - _half(bp)
			if d < bd and d < reach:
				bd = d
				best = bp
		if best == null:
			continue
		if bd > 1.4 + r.radius:
			r.tactic(best.global_position, 0.6)
			continue
		# in reach: swing at it
		r.tactic_t = 0.0
		r.has_move = false
		var t := float(r.get_meta("siege_cd", 0.0)) - 0.2
		if t > 0.0:
			r.set_meta("siege_cd", t)
			continue
		r.set_meta("siege_cd", r.attack_interval)
		var to := best.global_position - r.global_position
		r.face_yaw = atan2(to.x, to.z)
		r.rotation.y = r.face_yaw
		r.play("attack1", 0.1, 1.0, true)
		r.anim_lock = 0.5
		var dmg := randf_range(r.dmg_min, r.dmg_max) * (4.0 if r.has_meta("breaker") else 1.0) * (2.5 if r.has_meta("sapper") else 1.0)
		damage_piece(best, dmg, r)
		if randf() < 0.2:
			Families.bark(r, "human_melee" if Families.family(r.enemy_type) == "human" else "goblin_aggro")

static func _half(p: BuildPiece) -> float:
	var sz: Vector3 = BuildSystem.PIECES[p.def_id].get("size", Vector3(2, 2, 2))
	return minf(sz.x, sz.z) * 0.5 if DEF[p.def_id]["kind"] in ["wall", "gate"] else maxf(sz.x, sz.z) * 0.5

# ------------------------------------------------------------------ home raids
## Where raiders go: the middle of your defences.
func home_center() -> Vector3:
	var defs := defences()
	if defs.is_empty():
		var b := benches()
		if b.is_empty():
			return Vector3.INF
		return (b[0] as BuildPiece).global_position
	var c := Vector3.ZERO
	for p in defs:
		c += (p as BuildPiece).global_position
	return c / float(defs.size())

## How big a home raid is at a home tier (tests read this too).
static func band_plan(tier: int, n_raids: int) -> Array:
	var kinds := HOME_BANDS.keys()
	var kind: String = kinds[n_raids % kinds.size()]
	var types: Array = HOME_BANDS[kind]
	var out := []
	var n := 2 + tier * 2
	for i in n:
		out.append(types[0] if i % 3 != 2 else types[1])
	if tier >= 2:
		out.append("breaker_ogre")
	if tier >= 3:
		out.append("sapper")
		out.append("sapper")
	if tier >= 4:
		out.append("breaker_troll")
	return [kind, out]

func _tick_home_raid() -> void:
	if not home_raid.is_empty():
		var alive := 0
		for a in home_raid["actors"]:
			if is_instance_valid(a) and not (a as Actor).dead:
				alive += 1
		if alive == 0:
			_end_home_raid(true)
		elif Game.play_time - float(home_raid["t"]) > 600.0 or flat_d(world.player.global_position, home_raid["center"]) > 320.0:
			_end_home_raid(false)
		return
	if Game.test_mode or Game.shot_mode or world.zone == "dungeon" or Game.early_ramp():
		return
	var defs := defences()
	if defs.size() < 3:
		return
	if not Game.flags.has("next_home_raid_day"):
		Game.flags["next_home_raid_day"] = Game.day + HOME_RAID_EVERY
		return
	if Game.day < int(Game.flags["next_home_raid_day"]):
		return
	if world.encounters and not world.encounters.raid.is_empty():
		return
	var c := home_center()
	if c == Vector3.INF or flat_d(world.player.global_position, c) > 150.0 or Layout.in_interior(world.player.global_position):
		return
	start_home_raid()

func start_home_raid() -> Dictionary:
	if not home_raid.is_empty():
		return home_raid
	var c := home_center()
	if c == Vector3.INF:
		return {}
	var tier := home_tier()
	var plan := band_plan(tier, int(Game.flags.get("home_raids", 0)))
	var ang := randf() * TAU
	var from := Vector3.ZERO
	for k in 12:   # a dry, open spot ~55 m out
		from = world.ground_point(c + Vector3(cos(ang), 0, sin(ang)) * 55.0)
		if from.y > Layout.WATER_Y + 0.5 and not Layout.in_safe(from, 4.0):
			break
		ang += TAU / 12.0
	var acts := []
	for t in plan[1]:
		var typ: String = t
		var real: String = {"breaker_ogre": "ogre", "breaker_troll": "troll", "sapper": "goblin"}.get(typ, typ)
		var off := Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
		var en: Actor = world.make_enemy(real, from + off, "raid_home", false, atan2(c.x - from.x, c.z - from.z), c, 200.0)
		en.raider = true
		en.home = c
		en.leash = 400.0
		en.aggro_range = maxf(en.aggro_range, 20.0)
		en.set_meta("home_raid", true)
		en.add_to_group("raiders")
		if typ.begins_with("breaker"):
			en.set_meta("breaker", true)
			en.display_name = "Gate-breaker " + en.display_name
			en.max_hp *= 1.3
			en.hp = en.max_hp
		elif typ == "sapper":
			en.set_meta("sapper", true)
			en.display_name = "Goblin Sapper"
			var f := Fx.fire(0.25, true, 1.2)
			f.position = Vector3(0.3, 1.2, 0.2)
			en.add_child(f)
		acts.append(en)
	home_raid = {"actors": acts, "center": c, "t": Game.play_time, "tier": tier, "kind": plan[0]}
	Game.flags["home_raid_active"] = true
	Game.notify.emit("RAID ON YOUR HOME! %d %s are coming for your %s!" % [acts.size(), plan[0], tier_name().to_lower()], Color(1.0, 0.35, 0.3))
	Audio.play("creature_roar_02", 2.0)
	return home_raid

func _end_home_raid(won: bool) -> void:
	var tier := int(home_raid.get("tier", 1))
	if not won:
		for a in home_raid.get("actors", []):
			if is_instance_valid(a):
				(a as Node).queue_free()
		Game.notify.emit("The raiders slipped away into the wilds.", Color(0.8, 0.8, 0.75))
	else:
		var g := 40 * tier + 20
		Game.add_gold(g)
		Game.flags["home_raids_won"] = int(Game.flags.get("home_raids_won", 0)) + 1
		Game.notify.emit("Your home held! Salvage from the raiders: %d gold." % g, Color(1.0, 0.85, 0.4))
	home_raid = {}
	Game.flags["home_raid_active"] = false
	Game.flags["home_raids"] = int(Game.flags.get("home_raids", 0)) + 1
	Game.flags["next_home_raid_day"] = Game.day + HOME_RAID_EVERY

func home_raid_alive() -> int:
	var n := 0
	for a in home_raid.get("actors", []):
		if is_instance_valid(a) and not (a as Actor).dead:
			n += 1
	return n
