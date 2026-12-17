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
	"ballista": {"hp": 600.0, "tier": 2, "repair": "wood", "kind": "engine", "range": 40.0, "dmg": 60.0, "every": 3.2},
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
var _garrison_t := 0.0
var hired: Array = []           # v0.16: the Hearthvale guards you pay (Actors)
var _ballista_cd := {}          # ballista piece -> seconds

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
	_tick_ballistas()
	_tick_attackers()
	_tick_home_raid()

## v0.16: towers and ballistas are manned by the guards you hire from Captain Hale and by
## followers you station at home (Party window -> Guard home). See the garrison section below.
func _tick_towers() -> void:
	_garrison_t -= 0.2
	if _garrison_t > 0.0:
		return
	_garrison_t = 1.0
	_tick_garrison()

func _spawn_guard(spot: Vector3, yaw: float) -> Actor:
	var a := Actor.new()
	a.kind = "npc"
	a.team = Actor.Team.NEUTRAL
	a.display_name = "Hearthvale Guard"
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
	a.set_meta("hired", true)
	a.rotation.y = yaw
	a.face_yaw = yaw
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
		elif Game.play_time - float(home_raid["t"]) > 600.0 or flat_d(world.player.global_position, home_raid["center"]) > 320.0 or Layout.in_interior(world.player.global_position):
			if garrison_power() > 0.0:
				# you left: the garrison fights the rest of it out
				var left := []
				for a in home_raid["actors"]:
					if is_instance_valid(a) and not (a as Actor).dead:
						left.append(String((a as Actor).get_meta("plan_type", (a as Actor).enemy_type)))
						(a as Node).queue_free()
				var tier := int(home_raid.get("tier", 1))
				home_raid = {}
				Game.flags["home_raid_active"] = false
				resolve_offline_raid(left, tier)
			else:
				_end_home_raid(false)
		return
	if Game.test_mode or Game.shot_mode or Game.early_ramp():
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
	if c == Vector3.INF:
		return
	var away := flat_d(world.player.global_position, c) > 150.0 or Layout.in_interior(world.player.global_position)
	if away:
		# v0.16: with a garrison at home the raid comes anyway and is fought without you
		if garrison_power() > 0.0:
			resolve_offline_raid()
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
		en.set_meta("plan_type", typ)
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
		var lost := int(home_raid.get("lost", 0))
		var msg := "Your home held! Salvage from the raiders: %d gold." % g
		if lost > 0:
			msg += "  Losses: %d guard%s fell." % [lost, "" if lost == 1 else "s"]
		_report(msg, Color(1.0, 0.85, 0.4))
	home_raid = {}
	Game.flags["home_raid_active"] = false
	Game.flags["home_raids"] = int(Game.flags.get("home_raids", 0)) + 1
	Game.flags["next_home_raid_day"] = Game.day + HOME_RAID_EVERY
	_revive_garrison()

func home_raid_alive() -> int:
	var n := 0
	for a in home_raid.get("actors", []):
		if is_instance_valid(a) and not (a as Actor).dead:
			n += 1
	return n

# ------------------------------------------------------------------ v0.16 garrison
## Dad: "station followers at home, hire Hearthvale guards to man the towers, a ballista, and a
## raid on a garrisoned home should be winnable without me there."
const GUARD_HIRE := 80          # gold to hire one guard
const GUARD_UPKEEP := 8         # gold per guard per day

static func max_guards() -> int:
	return 2 + home_tier() * 2

static func hired_count() -> int:
	return int(Game.flags.get("hired_guards", 0))

func hire_guard() -> String:
	if home_center() == Vector3.INF:
		return "You need a home first - put down a workbench and some defences."
	if hired_count() >= max_guards():
		return "Your %s can only quarter %d guards. Upgrade it for more." % [tier_name().to_lower(), max_guards()]
	if Game.gold < GUARD_HIRE:
		return "Hiring a guard costs %d gold." % GUARD_HIRE
	Game.add_gold(-GUARD_HIRE)
	Game.flags["hired_guards"] = hired_count() + 1
	if not Game.flags.has("upkeep_day"):
		Game.flags["upkeep_day"] = Game.day
	_tick_garrison()
	return ""

func dismiss_guard() -> String:
	if hired_count() <= 0:
		return "You have no guards to dismiss."
	Game.flags["hired_guards"] = hired_count() - 1
	_tick_garrison()
	return ""

## Hired guards are paid each morning; if you can't pay, some of them go home.
func _tick_upkeep() -> void:
	var last := int(Game.flags.get("upkeep_day", Game.day))
	if Game.day <= last:
		return
	var days := Game.day - last
	Game.flags["upkeep_day"] = Game.day
	var n := hired_count()
	if n <= 0:
		return
	var owed := days * n * GUARD_UPKEEP
	if Game.gold >= owed:
		Game.add_gold(-owed)
		Game.notify.emit("Paid %d gold upkeep to your %d home guard%s." % [owed, n, "" if n == 1 else "s"], Color(0.9, 0.85, 0.6))
		return
	var can_keep := Game.gold / maxi(days * GUARD_UPKEEP, 1)
	Game.add_gold(-can_keep * days * GUARD_UPKEEP)
	Game.flags["hired_guards"] = can_keep
	Game.notify.emit("%d home guard%s left - unpaid wages." % [n - can_keep, "" if n - can_keep == 1 else "s"], Color(1.0, 0.6, 0.4))

## Followers stationed at home (Party window -> Guard home).
func garrisoned() -> Array:
	if world == null:
		return []
	return world.companions.filter(func(c): return is_instance_valid(c) and (c as Actor).garrison)

## Every spot someone can hold: tower platforms first, then ballistas, then a ring at home.
func posts() -> Array:
	var out := []
	var engines := []
	for p in defences():
		var bp := p as BuildPiece
		var k: String = DEF[bp.def_id]["kind"]
		if k == "tower":
			var n := int(DEF[bp.def_id]["guards"]) + (1 if bp.def_id == "watchtower" and home_tier() >= 3 else 0)
			var top := float(DEF[bp.def_id]["top"])
			for i in n:
				out.append({"pos": bp.global_transform * (Vector3(-0.6 + i * 1.2, 0, 0) + Vector3.UP * (top + 0.1)), "piece": bp, "kind": "tower", "yaw": bp.global_rotation.y + PI})
		elif k == "engine":
			engines.append({"pos": world.ground_point(bp.global_transform * Vector3(0, 0, -1.4)), "piece": bp, "kind": "ballista", "yaw": bp.global_rotation.y})
	var c := home_center()
	var ring := []
	if c != Vector3.INF:
		for i in 8:
			var a := i * TAU / 8.0 + 0.3
			ring.append({"pos": world.ground_point(c + Vector3(cos(a), 0, sin(a)) * 4.5), "piece": null, "kind": "ground", "yaw": a + PI * 0.5})
	return [out, engines, ring]

func _tick_garrison() -> void:
	if world == null or NetSession.is_client():
		return
	_tick_upkeep()
	# fallen guards are gone for good (that's a loss)
	var alive := []
	for g in hired:
		if not is_instance_valid(g):
			continue
		if (g as Actor).dead:
			Game.flags["hired_guards"] = maxi(hired_count() - 1, 0)
			if not home_raid.is_empty():
				home_raid["lost"] = int(home_raid.get("lost", 0)) + 1
			var gg: Actor = g
			get_tree().create_timer(6.0).timeout.connect(func():
				if is_instance_valid(gg):
					gg.queue_free())
			continue
		alive.append(g)
	hired = alive
	var want := hired_count()
	var c := home_center()
	if c == Vector3.INF:
		want = 0
	while hired.size() > want:
		var g: Actor = hired.pop_back()
		g.queue_free()
	var pl := posts()
	var towers: Array = pl[0]
	var engines: Array = pl[1]
	var ring: Array = pl[2]
	# guards: towers, then ballistas, then the ring
	var guard_posts: Array = towers + engines + ring
	while hired.size() < want and hired.size() < guard_posts.size():
		var post: Dictionary = guard_posts[hired.size()]
		hired.append(_spawn_guard(post["pos"], post["yaw"]))
	for i in hired.size():
		if i >= guard_posts.size():
			break
		_take_post(hired[i], guard_posts[i])
	# stationed followers: free ballistas first, then the ring
	var free_posts := []
	for i in range(hired.size(), guard_posts.size()):
		if (guard_posts[i] as Dictionary)["kind"] != "tower":
			free_posts.append(guard_posts[i])
	var gi := 0
	for a in garrisoned():
		var ac := a as Actor
		if ac.dead:
			continue
		if gi < free_posts.size():
			_take_post(ac, free_posts[gi])
		elif c != Vector3.INF:
			_take_post(ac, {"pos": world.ground_point(c + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))), "piece": null, "kind": "ground", "yaw": 0.0})
		gi += 1
	# who works each ballista
	for e in engines:
		var bp: BuildPiece = e["piece"]
		var op: Actor = null
		for a in hired + garrisoned():
			var ac := a as Actor
			if is_instance_valid(ac) and not ac.dead and ac.has_meta("post_piece") and ac.get_meta("post_piece") == bp and ac.flat_dist(e["pos"]) < 2.5:
				op = ac
		bp.set_meta("operator", op)
	# keep the old "guards" meta on towers (UI and tests read it)
	for t in towers:
		(t["piece"] as BuildPiece).set_meta("guards", [])
	for a in hired:
		var bp2 = (a as Actor).get_meta("post_piece") if (a as Actor).has_meta("post_piece") else null
		if bp2 != null and is_instance_valid(bp2) and DEF[(bp2 as BuildPiece).def_id]["kind"] == "tower":
			var arr: Array = (bp2 as BuildPiece).get_meta("guards", [])
			arr.append(a)
			(bp2 as BuildPiece).set_meta("guards", arr)
	# a downed follower at home gets back up once no raid is on
	if home_raid.is_empty():
		_revive_garrison()

func _take_post(a: Actor, post: Dictionary) -> void:
	var pos: Vector3 = post["pos"]
	var kind: String = post["kind"]
	a.set_meta("post_piece", post["piece"])
	if kind == "tower" or kind == "ballista":
		a.set_meta("tower", true)
	elif a.has_meta("tower"):
		a.remove_meta("tower")
	if a.home.distance_to(pos) > 0.8:
		a.home = pos
		if kind == "tower" or a.flat_dist(pos) > 40.0:
			a.place_at(pos + Vector3.UP * 0.1)
			a.face_yaw = float(post["yaw"])
			a.rotation.y = a.face_yaw
			a.stop()

func _revive_garrison() -> void:
	for a in garrisoned():
		var ac := a as Actor
		if ac.dead:
			ac.revive(ac.home if ac.home != Vector3.ZERO else world.ground_point(home_center()))
			ac.hp = ac.max_hp * 0.5

## Ballistas fire heavy bolts at raiders while someone works them.
func _tick_ballistas() -> void:
	for p in defences():
		var bp := p as BuildPiece
		if DEF[bp.def_id]["kind"] != "engine":
			continue
		var cd := float(_ballista_cd.get(bp, 0.0)) - 0.2
		_ballista_cd[bp] = cd
		var op = (bp.get_meta("operator") if bp.has_meta("operator") else null)
		if op == null or not is_instance_valid(op) or (op as Actor).dead:
			continue
		var rng := float(DEF["ballista"]["range"])
		var best: Actor = null
		var bd := rng
		for o in get_tree().get_nodes_in_group("enemies"):
			var e := o as Actor
			if e == null or e.dead or e.team != Actor.Team.ENEMY:
				continue
			var d := bp.global_position.distance_to(e.global_position)
			if d < bd:
				bd = d
				best = e
		var turret: Node3D = bp.find_child("Turret", true, false)
		if best == null:
			continue
		if turret:
			var to := best.global_position - bp.global_position
			turret.global_rotation.y = atan2(to.x, to.z)
		if cd > 0.0:
			continue
		_ballista_cd[bp] = float(DEF["ballista"]["every"])
		var tip := bp.global_position + Vector3.UP * 1.3
		if turret:
			tip = turret.global_transform * Vector3(0, 0.25, 1.4)
		var pr := Projectile.new()
		world.add_child(pr)
		pr.global_position = tip
		var dmg := float(DEF["ballista"]["dmg"]) * randf_range(0.9, 1.25)
		pr.setup(op, best, "bolt", dmg, "ranged")
		pr.scale = Vector3.ONE * 2.2
		# the big bolt is just the visual; the hit lands when it would arrive (the projectile's
		# ground check could clip it on the mount, and a ballista bolt shouldn't miss a slow brute)
		pr.team = best.team
		pr.life = bd / pr.speed + 0.15
		var tgt := best
		var src: Actor = op
		get_tree().create_timer(bd / pr.speed).timeout.connect(func():
			if is_instance_valid(tgt) and not tgt.dead:
				tgt.take_damage(dmg, src if is_instance_valid(src) else null, "ranged")
				Fx.burst(tgt.center(), Color(0.7, 0.1, 0.08), 10, 3.0, 0.12, 0.4, -9.0, false))
		Audio.play_at("wood_03", tip, 2.0)
		bp.set_meta("shots", int(bp.get_meta("shots", 0)) + 1)

# ------------------------------------------------------------------ raids fought without you
static func _raider_power(t: String) -> float:
	match t:
		"breaker_ogre":
			return 70.0
		"breaker_troll":
			return 110.0
		"sapper":
			return 22.0
	return 18.0 if t.ends_with("archer") or t == "goblin_guard" else 14.0

func raid_power(types: Array) -> float:
	var n := 0.0
	for t in types:
		n += _raider_power(String(t))
	return n

## How strong your home is when you're not there: guards, stationed followers, manned
## ballistas, towers and walls.
func garrison_power() -> float:
	var p := 0.0
	var people := 0
	for g in hired:
		if is_instance_valid(g) and not (g as Actor).dead:
			p += 45.0 if (g as Actor).has_meta("tower") else 30.0
			people += 1
	if hired.is_empty():
		p += 30.0 * hired_count()   # not spawned yet (just loaded)
		people += hired_count()
	for a in garrisoned():
		var ac := a as Actor
		if not ac.dead:
			p += 35.0 + ac.level * 4.0
			people += 1
	if people == 0:
		return 0.0
	for d in defences():
		var bp := d as BuildPiece
		match DEF[bp.def_id]["kind"]:
			"wall", "gate":
				p += hp(bp) / 160.0
			"trap":
				p += 5.0
			"engine":
				p += 40.0 if (bp.get_meta("operator") if bp.has_meta("operator") else null) != null else 0.0
	return p

## Resolves a raid on your home while you're away (or after you left mid-fight). Returns
## {won, lost_guards, destroyed, gold, msg}.
func resolve_offline_raid(types: Array = [], tier: int = -1) -> Dictionary:
	if tier < 0:
		tier = home_tier()
	var kind := ""
	if types.is_empty():
		var plan := band_plan(tier, int(Game.flags.get("home_raids", 0)))
		kind = plan[0]
		types = plan[1]
	var atk := raid_power(types)
	var dfn := garrison_power()
	var ratio := dfn / maxf(atk, 1.0)
	var won := ratio >= 1.15 or (ratio > 0.6 and randf() < (ratio - 0.6) / 0.55)
	var lost := 0
	var destroyed := []
	var damaged := 0
	var hurt := clampf(atk / maxf(dfn + atk, 1.0), 0.1, 0.9)
	# walls take a beating either way
	for d in defences():
		var bp := d as BuildPiece
		if DEF[bp.def_id]["kind"] in ["wall", "gate", "engine", "tower"]:
			var frac := randf_range(0.05, 0.3) * hurt * 2.0 if won else randf_range(0.35, 0.8)
			if not won and destroyed.size() < 2 and DEF[bp.def_id]["kind"] in ["wall", "gate"] and randf() < 0.5:
				frac = 2.0
			var before := is_instance_valid(bp)
			damage_piece(bp, max_hp(bp) * frac)
			if before and (not is_instance_valid(bp) or bp.is_queued_for_deletion()):
				destroyed.append(BuildSystem.PIECES[bp.def_id]["name"])
			else:
				damaged += 1
	# guards
	var n := hired_count()
	for i in n:
		if randf() < (hurt * 0.35 if won else 0.5):
			lost += 1
	if lost > 0:
		Game.flags["hired_guards"] = maxi(n - lost, 0)
		for i in lost:
			if not hired.is_empty():
				(hired.pop_back() as Actor).queue_free()
	# stationed followers come out bruised (never killed)
	for a in garrisoned():
		var ac := a as Actor
		if not ac.dead:
			ac.hp = maxf(ac.max_hp * (0.6 if won else 0.25), 1.0)
	var gold := 0
	var msg := ""
	var where := tier_name(tier).to_lower()
	if won:
		gold = 40 * tier + 20
		Game.add_gold(gold)
		Game.flags["home_raids_won"] = int(Game.flags.get("home_raids_won", 0)) + 1
		msg = "Your garrison repelled the raid on your %s! (%d raiders)  Salvage: %d gold." % [where, types.size(), gold]
	else:
		gold = -mini(Game.gold / 10, 50 * tier)
		Game.add_gold(gold)
		msg = "Raiders broke into your %s while you were away." % where
	var losses := []
	if lost > 0:
		losses.append("%d guard%s fell" % [lost, "" if lost == 1 else "s"])
	for dn in destroyed:
		losses.append("%s destroyed" % dn)
	if damaged > 0:
		losses.append("%d defence%s damaged" % [damaged, "" if damaged == 1 else "s"])
	if gold < 0:
		losses.append("%d gold stolen" % -gold)
	if not losses.is_empty():
		msg += "  Losses: " + ", ".join(losses) + "."
	Game.flags["home_raids"] = int(Game.flags.get("home_raids", 0)) + 1
	Game.flags["next_home_raid_day"] = Game.day + HOME_RAID_EVERY
	_report(msg, Color(1.0, 0.85, 0.4) if won else Color(1.0, 0.5, 0.4))
	return {"won": won, "lost_guards": lost, "destroyed": destroyed, "gold": gold, "msg": msg, "kind": kind, "atk": atk, "def": dfn}

## Raid results go to the screen and to a short log (the workbench's home panel shows it).
func _report(msg: String, col: Color) -> void:
	Game.notify.emit(msg, col)
	var rlog: Array = Game.flags.get("raid_log", [])
	rlog.push_front("Day %d: %s" % [Game.day, msg])
	if rlog.size() > 6:
		rlog.resize(6)
	Game.flags["raid_log"] = rlog
	Audio.play("ui_select_003" if col.g > 0.7 else "creature_roar_02", -2.0)
