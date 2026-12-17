class_name Encounters
extends Node
## v0.5 wandering encounters and village raids.
## Out in the wilds, now and then something comes down the road towards you: good (a pedlar, a
## travelling healer, a lost child to walk home) or bad (bandits, an ash-cult band, an ogre war
## band, a hill giant - and, rarely, a dragon). Every few days a war band of goblins, skeletons,
## orcs or lizardmen marches on Hearthvale; Captain Hale can also send you to meet one.

const GOOD := ["merchant", "healer", "lost_child", "pilgrim"]
const BAD := {"bandits": 30, "cultists": 18, "ogres": 16, "giant": 9, "dragon": 3}
const RAID_KINDS := ["goblins", "skeletons", "orcs", "lizardmen"]
const RAID_BANDS := {
	"goblins": [["goblin", 4], ["goblin_guard", 2]],
	"skeletons": [["skeleton", 4], ["skeleton_archer", 2]],
	"orcs": [["orc_raider", 3], ["goblin", 2]],
	"lizardmen": [["lizardman", 4], ["lizard_shaman", 1]],
}
const RAID_EVERY := 3        # days between timed raids

var world: World
var active: Array = []       # [{kind, actors: [], npcs: [], center, t}]
var raid := {}               # {kind, actors, from, t}
var _t := 40.0
var _rt := 5.0
var _raid_delay := -1.0

func _process(delta: float) -> void:
	if NetSession.is_client():
		return   # v0.11: raids and ambushes happen on the host
	if world == null or world.player == null or world.player.dead:
		return
	_tick_encounters(delta)
	_tick_raid(delta)

# ================================================================== wandering encounters
func _can_encounter() -> bool:
	var pp := world.player.global_position
	if Layout.in_interior(pp) or Sea.in_island_area(pp) or world.zone == "dungeon" or Layout.in_safe(pp, 40.0):
		return false
	if world.boss_active or Game.shot_mode or Game.early_ramp():
		return false
	return true

func _tick_encounters(delta: float) -> void:
	_t -= delta
	# clean up finished or far-away encounters
	for e in active.duplicate():
		var alive := 0
		for a in e["actors"] + e["npcs"]:
			if is_instance_valid(a) and not (a as Actor).dead:
				alive += 1
		var far := Vector2(world.player.global_position.x - e["center"].x, world.player.global_position.z - e["center"].z).length() > 170.0
		if alive == 0 or far:
			if far:
				for a in e["actors"] + e["npcs"]:
					if is_instance_valid(a) and a != e.get("keep"):
						(a as Node).queue_free()
			active.erase(e)
	if _t > 0.0:
		return
	_t = randf_range(110.0, 190.0)
	if active.size() >= 2 or not _can_encounter():
		return
	if randf() < 0.65:
		spawn_random()

func spawn_random() -> Dictionary:
	if randf() < 0.42:
		return spawn(GOOD[randi() % GOOD.size()])
	var tot := 0
	for k in BAD:
		tot += int(BAD[k])
	var r := randi() % tot
	for k in BAD:
		r -= int(BAD[k])
		if r < 0:
			if k == "dragon" and (Game.day < 3 or Game.hero_level() < 5):
				return spawn("bandits")
			return spawn(k)
	return {}

## Somewhere ahead of the hero, 34-48 m off, on dry walkable ground outside the village.
func _spot(dist := 40.0) -> Vector3:
	var p := world.player
	for i in 24:
		var a := p.face_yaw + randf_range(-1.2, 1.2)
		var c := p.global_position + Vector3(sin(a), 0, cos(a)) * (dist + randf_range(-6, 8))
		if c.x < Layout.X_MIN + 40 or c.x > Layout.X_MAX - 40 or c.z < Layout.Z_MIN + 40 or c.z > Layout.Z_MAX - 40:
			continue
		if Layout.height(c.x, c.z) < Layout.WATER_Y + 0.5 or Layout.in_safe(c, 20.0) or Layout.in_dungeon(c.x, c.z, 6.0):
			continue
		if world.terrain.normal_at(c.x, c.z).y < 0.8:
			continue
		return world.ground_point(Vector3(c.x, world.terrain.height_at(c.x, c.z) + 1.0, c.z))
	return Vector3.INF

func spawn(kind: String, at := Vector3.INF) -> Dictionary:
	var c := at if at != Vector3.INF else _spot(46.0 if kind in ["giant", "dragon"] else 38.0)
	if c == Vector3.INF:
		return {}
	var e := {"kind": kind, "actors": [], "npcs": [], "center": c, "t": Game.play_time}
	var grp := "enc_%d" % Engine.get_process_frames()
	match kind:
		"merchant":
			var n := _npc("Wandering Pedlar", "human:peddler", c, "peddler")
			e["npcs"].append(n)
			var mule := Assets.model("hex", "sack")
			mule.position = Vector3(0.9, 0.0, -0.4)
			n.add_child(mule)
		"healer":
			e["npcs"].append(_npc("Sister Iona", "human:healer", c, "healer"))
		"lost_child":
			var ch := _npc("Lost Child", "human:child", c, "lost_child")
			ch.scale = Vector3.ONE * 0.85
			ch.height = 1.3
			e["npcs"].append(ch)
		"pilgrim":
			for i in 2:
				var pn := _npc(["Pilgrim Ansel", "Pilgrim Brida"][i], "human:pilgrim", c + Vector3(i * 1.6, 0, 0), "pilgrim")
				pn.leash = 6.0
				pn.ai_enabled = true
				e["npcs"].append(pn)
		"bandits":
			e["actors"] = _band(c, grp, [["bandit", 3], ["bandit_archer", 1]])
		"cultists":
			e["actors"] = _band(c, grp, [["cultist", 2], ["cult_leader", 1]])
		"ogres":
			e["actors"] = _band(c, grp, [["ogre", 1], ["orc_raider", 2]])
		"giant":
			e["actors"] = _band(c, grp, [["giant", 1]])
		"dragon":
			e["actors"] = _band(c, grp, [["dragon", 1]])
			Game.notify.emit("A great shadow passes overhead... a DRAGON!", Color(1.0, 0.45, 0.25))
			Audio.play_at("creature_roar_01", c, 8.0)
	if kind in BAD:
		Game.flags["enc_bad"] = int(Game.flags.get("enc_bad", 0)) + 1
		if kind != "dragon":
			Game.notify.emit({"bandits": "Bandits on the road ahead!", "cultists": "Robed figures - the Ashen cult - block the way!", "ogres": "An ogre war band is coming!", "giant": "The ground shakes: a hill giant!"}[kind], Color(1.0, 0.6, 0.4))
	else:
		Game.flags["enc_good"] = int(Game.flags.get("enc_good", 0)) + 1
	active.append(e)
	return e

func _band(c: Vector3, grp: String, comp: Array) -> Array:
	var out := []
	var i := 0
	for pair in comp:
		for k in int(pair[1]):
			var a := i * TAU / 5.0
			var p := c + Vector3(cos(a), 0, sin(a)) * (2.5 if i > 0 else 0.0)
			var en := world.make_enemy(pair[0], p, grp, false, randf() * TAU, c, 40.0)
			out.append(en)
			i += 1
	return out

func _npc(name_: String, path: String, pos: Vector3, talk: String) -> Actor:
	var hide := ["Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Knife", "Throwable", "Spellbook", "Spellbook_open"]
	var a := world._npc(name_, path, pos - Vector3(world.ox, 0, world.oz), randf() * TAU, hide, 0.0)
	a.set_meta("talk", talk)
	a.add_to_group("encounter_npcs")
	return a

## Dialogue for encounter NPCs (called from World.talk).
func talk(npc: Actor, who: String) -> void:
	var ui := world.ui
	match who:
		"peddler":
			ui.open_dialog(npc.display_name, "Ho there! Roads are dangerous, prices are not. Have a look - same stock as Tobin, and I buy loot too.", [["Show me your wares", func(): ui.open_shop()], ["Safe travels", func(): ui.close_dialog()]])
		"healer":
			ui.open_dialog(npc.display_name, "You look like you've been through the brambles. Let me tend to you and your friends - no charge for those who keep the roads safe.", [["Thank you, Sister", func():
				for a in [world.player] + world.companions:
					var ac := a as Actor
					if ac.dead:
						ac.revive(ac.global_position)
					ac.hp = ac.max_hp
					ac.mana = ac.max_mana
				Fx.burst(world.player.global_position + Vector3.UP, Color(0.6, 1.0, 0.7), 30, 3.0, 0.2, 0.8, -1.0)
				Game.notify.emit("Sister Iona heals your party", Color(0.6, 1.0, 0.7))
				ui.close_dialog()], ["Not now", func(): ui.close_dialog()]])
		"lost_child":
			if npc.follow_target != null:
				ui.open_dialog(npc.display_name, "Is it much further to Hearthvale?", [["Stay close", func(): ui.close_dialog()]])
			else:
				ui.open_dialog(npc.display_name, "I-I followed a rabbit and now I don't know where the village is... Can you take me home to Hearthvale?", [["Come with me, I'll get you home", func():
					npc.follow_target = world.player
					npc.ai_enabled = true
					Game.flags["child_following"] = true
					ui.close_dialog()], ["Wait here", func(): ui.close_dialog()]])
		"pilgrim":
			ui.open_dialog(npc.display_name, "We walk to the old shrine. They say there's a grove nobody can find on any map, where the mushrooms glow and the sick are healed. %s" % ("You've been there? Bless you." if Game.flags.get("found_grove", false) else "Somewhere %s, if the stories are true." % world.direction_to("lm_grove")), [["Good luck", func(): ui.close_dialog()]])

## The lost child reaching the village pays out.
func _check_child() -> void:
	for e in active:
		if e["kind"] != "lost_child":
			continue
		for n in e["npcs"]:
			if not is_instance_valid(n):
				continue
			var a := n as Actor
			if a.follow_target != null:
				_escort_tick(e, a)
			if a.follow_target != null and Layout.in_safe(a.global_position, -20.0):
				a.follow_target = null
				Game.flags["child_following"] = false
				Game.flags["children_saved"] = int(Game.flags.get("children_saved", 0)) + 1
				Game.add_gold(80)
				for s in ["melee", "ranged", "combat_magic", "nature_magic"]:
					Game.add_skill_xp(s, 20.0)
				Game.notify.emit("The child runs to their mother. She presses 80 gold into your hand.", Color(1.0, 0.85, 0.4))
				a.leash = 6.0
				a.home = a.global_position
				e["keep"] = a

## v0.16 fix: the escorted child vanished because the encounter was tidied away once the hero was
## 170 m from where the child had been found (with the child walking right behind). Now the
## encounter moves with the escort, and a child that falls far behind or gets stuck catches up.
func _escort_tick(e: Dictionary, a: Actor) -> void:
	var pl := world.player
	e["center"] = pl.global_position
	var d := a.flat_dist(pl.global_position)
	var last: Vector3 = a.get_meta("esc_last", a.global_position)
	var still := float(a.get_meta("esc_still", 0.0))
	still = still + 1.0 if a.global_position.distance_to(last) < 0.6 and d > 5.0 else 0.0
	a.set_meta("esc_last", a.global_position)
	a.set_meta("esc_still", still)
	if d > 24.0 or still >= 3.0 or absf(a.global_position.y - pl.global_position.y) > 6.0:
		var back := pl.global_position - Vector3(sin(pl.face_yaw), 0, cos(pl.face_yaw)) * 2.5
		a.global_position = world.ground_point(back) + Vector3.UP * 0.1
		a.velocity = Vector3.ZERO
		a.has_move = false
		a.set_meta("esc_still", 0.0)
		a.set_meta("esc_last", a.global_position)
		a.set_meta("esc_warps", int(a.get_meta("esc_warps", 0)) + 1)
		Fx.dust(a.global_position + Vector3.UP * 0.2, 6)

# ================================================================== raids
func _tick_raid(delta: float) -> void:
	_rt -= delta
	if _raid_delay > 0.0:
		_raid_delay -= delta
		if _raid_delay <= 0.0:
			start_raid()
	if _rt > 0.0:
		return
	_rt = 1.0
	_check_child()
	if raid.is_empty():
		if not Game.flags.has("next_raid_day"):
			Game.flags["next_raid_day"] = RAID_EVERY
		var pp := world.player.global_position
		if Game.day >= int(Game.flags["next_raid_day"]) and Game.quest_state("goblins") != "inactive" and not Game.early_ramp() and not Layout.in_interior(pp) \
				and world.zone != "dungeon" and Layout.v2(pp).distance_to(Layout.v2(Layout.VILLAGE)) < 230.0 and not Game.shot_mode:
			start_raid()
		return
	# raid in progress
	var alive := 0
	for a in raid["actors"]:
		if is_instance_valid(a) and not (a as Actor).dead:
			alive += 1
	if alive == 0:
		_end_raid(true)
		return
	var far := Layout.v2(world.player.global_position).distance_to(Layout.v2(Layout.VILLAGE)) > 300.0 or Layout.in_interior(world.player.global_position)
	if far and Game.play_time - float(raid["t"]) > 60.0:
		_end_raid(false)

## Called by Captain Hale's quest: a band arrives a little later.
func raid_soon(secs := 12.0) -> void:
	_raid_delay = secs

func start_raid(kind := "") -> Dictionary:
	if not raid.is_empty():
		return raid
	if kind == "":
		kind = RAID_KINDS[int(Game.flags.get("raids", 0)) % RAID_KINDS.size()]
	var gates := Layout.GATES
	var g: Array = gates[randi() % gates.size()]
	var dir := (g[1] as Vector2).normalized()
	var from := Layout.VILLAGE + Vector3(dir.x, 0, dir.y) * (Layout.SAFE_R + 30.0)
	var extra := mini(int(Game.day / 6), 3)
	var acts := []
	var i := 0
	var goal := Layout.VILLAGE + Vector3(g[0].x, 0, g[0].y)
	for pair in RAID_BANDS[kind]:
		for k in int(pair[1]) + (1 if i == 0 else 0) * extra:
			var off := Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
			var en := world.make_enemy(pair[0], from + off, "raid", false, atan2(-dir.x, -dir.y), Layout.VILLAGE, 220.0)
			en.raider = true
			en.home = goal
			en.leash = 400.0
			en.aggro_range = maxf(en.aggro_range, 24.0)
			en.add_to_group("raiders")
			acts.append(en)
		i += 1
	raid = {"kind": kind, "actors": acts, "from": from, "t": Game.play_time}
	Game.flags["raid_active"] = true
	var dname: String = ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"][int(round(fposmod(atan2(dir.x, -dir.y), TAU) / (TAU / 8.0))) % 8]
	Game.notify.emit("RAID! A war band of %s is marching on Hearthvale from the %s!" % [kind, dname], Color(1.0, 0.4, 0.3))
	Audio.play("creature_roar_02", 2.0)
	return raid

func _end_raid(won: bool) -> void:
	raid = {}
	Game.flags["raid_active"] = false
	Game.flags["raids"] = int(Game.flags.get("raids", 0)) + 1
	Game.flags["next_raid_day"] = Game.day + RAID_EVERY
	if won:
		Game.flags["raids_won"] = int(Game.flags.get("raids_won", 0)) + 1
		Game.add_gold(60)
		Game.notify.emit("The raid is broken! The village pays you 60 gold.", Color(1.0, 0.85, 0.4))
		Game.set_progress("raid", "raid", 1)
	else:
		for a in get_tree().get_nodes_in_group("raiders"):
			(a as Node).queue_free()
		Game.notify.emit("The village guard drove the raiders off without you.", Color(0.8, 0.8, 0.8))

func raid_alive() -> int:
	var n := 0
	if raid.is_empty():
		return 0
	for a in raid["actors"]:
		if is_instance_valid(a) and not (a as Actor).dead:
			n += 1
	return n
