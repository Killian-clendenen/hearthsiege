class_name Spawners
extends Node
## Every creature group in the world belongs to a spawner with a home territory. Spawners
## populate when the player comes near, unload when far away, and refill dead slots on a
## timer while the player is not looking (Dad: "It would be better if they respawn after a while").

const SPAWN_R := 150.0
const DESPAWN_R := 200.0
const RESPAWN_AWAY := 60.0

var world: World
var list: Array = []          # spawner dictionaries
var by_id := {}
var _t := 0.0
var _night := false

func add(id: String, types: Array, center: Vector3, r: float, count: int, respawn: float, opts: Dictionary = {}) -> Dictionary:
	var s := {"id": id, "types": types, "center": center, "r": r, "count": count, "respawn": respawn,
		"dormant": opts.get("dormant", false), "night": opts.get("night", ""), "group": opts.get("group", id),
		"ring": opts.get("ring", 0.0), "spread": opts.get("spread", r * 0.45), "actors": [], "spawned": false,
		"night_only": opts.get("night_only", false)}
	list.append(s)
	by_id[id] = s
	return s

var marsh_count := 0

func setup() -> void:
	_night = world.is_night()
	var P := Layout
	# --- the goblin village: raiders around the fire, guards at the gate, Grub in his hut
	var gv := P.CAMP
	add("camp", ["goblin"], gv, 30.0, 6, -1.0, {"ring": 5.0})
	add("chief", ["chieftain"], gv + _rot(Vector3(0, 0, -11)), 16.0, 1, 0.0)
	add("gob_guards", ["goblin_guard"], gv + _rot(Vector3(0, 0, 19)), 26.0, 3, 300.0, {"spread": 3.0})
	# --- wilds
	for p in P.pois_of("wolfden"):
		add(p["id"], ["wolf"], p["pos"], 34.0, 3 + (hash(p["id"]) % 2), 300.0, {"spread": 4.0})
	var bc: Dictionary = P.poi("bearcave")
	if not bc.is_empty():
		add("bearcave", ["bear"], bc["pos"], 32.0, 2, 420.0, {"spread": 5.0})
	var tc: Dictionary = P.poi("trolls")
	if not tc.is_empty():
		add("trolls", ["troll"], tc["pos"], 30.0, 2, 600.0, {"spread": 5.0})
	var ww: Dictionary = P.poi("werewolves")
	if not ww.is_empty():
		add("werewolves", ["werewolf"], ww["pos"], 40.0, 3, 480.0, {"night": "hermit", "spread": 7.0})
	var dmap := {"d_wolves": [["wolf"], 3, 300.0], "d_goblins": [["goblin_scout"], 3, 360.0], "d_bear": [["bear"], 1, 420.0], "d_troll": [["troll"], 1, 600.0]}
	for k in dmap:
		for p in P.pois_of(k):
			add(p["id"], dmap[k][0], p["pos"], 28.0, dmap[k][1], dmap[k][2], {"spread": 4.0})
	# v0.13.1: wild boars root in the woods near every other deer meadow
	var bi := 0
	for p in P.pois_of("deer"):
		bi += 1
		if bi % 2 == 0:
			var bpos: Vector3 = p["pos"] + Vector3(22, 0, -14)
			if not Layout.in_safe(bpos, 30.0) and Layout.water_depth(bpos.x, bpos.z) < -0.4:
				add(p["id"] + "_boar", ["boar"], bpos, 26.0, 2, 300.0, {"spread": 4.0})
	for p in P.pois_of("deer"):
		add(p["id"], ["deer", "deer", "stag"], p["pos"], 40.0, 3 + (hash(p["id"]) % 3), 180.0, {"spread": 8.0})
	for p in P.pois_of("birds"):
		add(p["id"], ["bird"], p["pos"], 18.0, 4 + (hash(p["id"]) % 3), 120.0, {"spread": 5.0})
	# v0.19: Mirefen Marsh - Green Hags with their slimes, vipers in the reeds, wasp swarms
	var mi := 0
	for sp in Layout.marsh_spots(10, 55.0):
		var mid := "marsh_%d" % mi
		match mi % 5:
			0:
				add(mid + "_hag", ["green_hag"], sp, 30.0, 1, 900.0, {"spread": 2.0})
				add(mid + "_slimes", ["green_slime"], sp + Vector3(6, 0, 4), 26.0, 2, 420.0, {"spread": 4.0, "group": mid + "_hag"})
			1:
				add(mid, ["giant_snake"], sp, 26.0, 2, 420.0, {"spread": 5.0})
			2:
				add(mid, ["bog_wasp"], sp, 26.0, 3, 300.0, {"spread": 3.0})
			3:
				add(mid, ["green_slime"], sp, 24.0, 3, 360.0, {"spread": 5.0})
			4:
				add(mid, ["giant_snake", "bog_wasp", "bog_wasp"], sp, 26.0, 3, 360.0, {"spread": 4.0})
		mi += 1
	marsh_count = mi
	# --- the crypt (crypt-local coordinates, see Layout.CRYPT_TEMPLATE)
	var cr := [
		["crypt_mouth", ["skeleton"], Vector2(0, -18), 2, true], ["crypt_hall", ["skeleton"], Vector2(0, -44), 5, true],
		["crypt_hall_w", ["skeleton_warrior"], Vector2(8, -50), 1, false], ["ossuary", ["skeleton_archer"], Vector2(-50, -36), 2, false],
		["ossuary_m", ["skeleton"], Vector2(-46, -50), 2, true], ["ossuary_mage", ["skeleton_mage"], Vector2(-54, -54), 1, false],
		["chapel", ["skeleton_mage"], Vector2(44, -38), 2, false], ["chapel_w", ["skeleton_warrior"], Vector2(40, -48), 2, false],
		["north_pass", ["skeleton_archer"], Vector2(0, -66), 2, false], ["throne_guard", ["skeleton_warrior"], Vector2(0, -84), 2, true],
	]
	for c in cr:
		var s := add(c[0], c[1], P.cw(c[2].x, c[2].y, P.crypt_floor), 14.0, c[3], 900.0, {"dormant": c[4], "spread": 2.5 if c[3] < 3 else 7.0})
		s["crypt"] = true
	var b := add("boss", ["boss"], P.cw(0, -93, P.crypt_floor), 30.0, 1, 0.0)
	b["crypt"] = true
	# v0.10: the coast, the cove and Skerrow Isle
	if world.harbor:
		world.harbor.add_spawners(self)

func _rot(v: Vector3) -> Vector3:
	## Goblin village features are laid out facing its gate (towards the road).
	var yaw: float = world.camp_gate_yaw if world else 0.0
	return Basis(Vector3.UP, yaw) * v

func _state(s: Dictionary) -> Dictionary:
	var key: String = "sp_" + s["id"]
	if not Game.flags.has(key):
		Game.flags[key] = {"perm": 0, "times": []}
	return Game.flags[key]

## How many slots are filled right now (alive or ready to respawn).
func live_count(s: Dictionary) -> int:
	var st := _state(s)
	var pending := 0
	for t in st["times"]:
		if float(t) > Game.play_time:
			pending += 1
	return max(int(s["count"]) - int(st["perm"]) - pending, 0)

func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or world == null or world.player == null:
		return
	_t = 0.5
	tick()

func tick() -> void:
	if NetSession.is_client():
		return   # v0.11: in co-op the host runs every creature
	var pp := world.player.global_position
	var night := world.is_night()
	var flip := night != _night
	_night = night
	# v0.11 co-op: the host keeps creatures alive around every player
	var others: Array = NetSession.remote_positions()
	for s in list:
		var d := Vector2(pp.x - s["center"].x, pp.z - s["center"].z).length()
		for op in others:
			d = minf(d, Vector2((op as Vector3).x - s["center"].x, (op as Vector3).z - s["center"].z).length())
		_prune(s)
		# v0.10: the Drowned Ones only walk the shore at night and slip back into the surf at dawn
		if s["night_only"] and not night:
			if s["spawned"]:
				for a in s["actors"]:
					if is_instance_valid(a) and not (a as Actor).dead:
						Fx.burst((a as Actor).global_position + Vector3.UP, Color(0.6, 0.85, 0.8), 16, 2.0, 0.2, 0.8, -4.0)
				_unload(s)
			continue
		if not s["spawned"]:
			if d < SPAWN_R:
				_populate(s)
			continue
		if d > DESPAWN_R:
			_unload(s)
			continue
		if flip and s["night"] != "":
			_transform(s, night)
		# respawn finished timers while the player is not right there
		var st := _state(s)
		var keep := []
		for t in st["times"]:
			if float(t) <= Game.play_time and d > RESPAWN_AWAY and (s["actors"] as Array).size() < int(s["count"]):
				_spawn_one(s, s["actors"].size(), true)
			else:
				keep.append(t)
		st["times"] = keep

func _prune(s: Dictionary) -> void:
	var a: Array = s["actors"]
	for i in range(a.size() - 1, -1, -1):
		if not is_instance_valid(a[i]) or (a[i] as Actor).dead:
			a.remove_at(i)

func _populate(s: Dictionary) -> void:
	s["spawned"] = true
	var st := _state(s)
	var keep := []
	for t in st["times"]:
		if float(t) > Game.play_time:
			keep.append(t)
	st["times"] = keep
	var n := live_count(s)
	for i in n:
		_spawn_one(s, i, false)

func _unload(s: Dictionary) -> void:
	s["spawned"] = false
	for a in s["actors"]:
		if is_instance_valid(a):
			if a == world.boss:
				world.boss = null
			(a as Node).queue_free()
	s["actors"] = []

func _type_for(s: Dictionary, i: int) -> String:
	var types: Array = s["types"]
	if s["night"] != "" and not world.is_night():
		return s["night"]
	return types[i % types.size()]

func _spot(s: Dictionary, i: int) -> Vector3:
	var c: Vector3 = s["center"]
	if float(s["ring"]) > 0.0:
		var a := i * TAU / float(s["count"])
		return c + Vector3(cos(a), 0, sin(a)) * float(s["ring"])
	var sp: float = s["spread"]
	if s.get("interior", false):
		return c + Vector3(randf_range(-sp, sp), 0.3, randf_range(-sp, sp))
	for k in 12:
		var p := c + Vector3(randf_range(-sp, sp), 0, randf_range(-sp, sp))
		if s.get("crypt", false):
			if Layout.in_dungeon(p.x, p.z, -1.2):
				return p
			continue
		if Layout.water_depth(p.x, p.z) < -0.25 and not Layout.in_safe(p, 10.0):
			return p
	return c

func _spawn_one(s: Dictionary, i: int, respawned: bool) -> Actor:
	var type := _type_for(s, i)
	var p := _spot(s, i)
	var a := world.make_enemy(type, p, s["group"], s["dormant"] and not respawned, randf() * TAU, s["center"], s["r"])
	a.spawner_id = s["id"]
	if s["ring"] > 0.0:
		a.face_yaw = -i * TAU / float(s["count"]) - PI * 0.5
		a.rotation.y = a.face_yaw
	s["actors"].append(a)
	if type == "boss":
		world.boss = a
		a.aggro_range = 13.0
	if respawned and not s.get("crypt", false):
		Fx.dust(a.global_position, 8)
	return a

## A creature belonging to a spawner died: book its respawn (or keep it dead for quest groups).
func on_death(a: Actor) -> void:
	if not by_id.has(a.spawner_id):
		return
	var s: Dictionary = by_id[a.spawner_id]
	var st := _state(s)
	var resp := float(s["respawn"])
	if s["id"] == "camp" and Game.flags.get("chief_dead", false):
		resp = 600.0   # once Grub is gone the village slowly fills with new raiders
	if resp > 0.0:
		st["times"].append(Game.play_time + resp)
	else:
		st["perm"] = int(st["perm"]) + 1
	(s["actors"] as Array).erase(a)

## Dusk / dawn: hermits of Moonfell Hollow change shape.
func _transform(s: Dictionary, night: bool) -> void:
	var old: Array = (s["actors"] as Array).duplicate()
	s["actors"] = []
	var i := 0
	for a in old:
		if not is_instance_valid(a) or (a as Actor).dead:
			continue
		var pos: Vector3 = (a as Actor).global_position
		var hp_frac: float = (a as Actor).hp / max((a as Actor).max_hp, 1.0)
		(a as Node).queue_free()
		var type: String = s["types"][i % s["types"].size()] if night else s["night"]
		var n := world.make_enemy(type, pos, s["group"], false, randf() * TAU, s["center"], s["r"])
		n.spawner_id = s["id"]
		n.hp = n.max_hp * hp_frac
		s["actors"].append(n)
		Fx.burst(pos + Vector3.UP * 1.2, Color(0.5, 0.55, 0.9), 30, 3.0, 0.25, 0.9, -1.0)
		if night:
			Audio.play_at("wolf_howl", pos, 2.0)
		i += 1

func alive_actors() -> Array:
	var out := []
	for s in list:
		_prune(s)
		out.append_array(s["actors"])
	return out
