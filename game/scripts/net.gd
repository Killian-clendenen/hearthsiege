class_name NetSession
extends Node
## v0.11 co-op over Godot's high-level multiplayer (ENet), host-authoritative.
##
## The host plays a normal game and also runs every creature, drop and quest. A client builds the
## same world from the host's seed, turns its own spawners and raids off and mirrors what the host
## sends: the other heroes (puppets), creatures and companions near it (mirrors) and loot. A
## client's blows on a mirrored creature go to the host, which applies them; creature blows on a
## client's stand-in go back to that client. Clients bring their own hero, kept in
## user://character.json between sessions; the world save stays on the host.

signal status(text: String)
signal chat_line(who: String, text: String)

const DEFAULT_PORT := 7777
const MAX_CLIENTS := 3
const SEND_DT := 1.0 / 15.0
const INTEREST_R := 170.0
const XP_SHARE_R := 40.0
static var char_path := "user://character.json"

static var inst: NetSession

var mode := ""            # "", "host" or "client"
var my_name := "Hero"
var main: Node
var peer: ENetMultiplayerPeer
var players := {}         # peer id -> {name, pos, yaw, anim, seq, hp, max_hp, dead, weapon, ready}
var puppets := {}         # peer id -> Actor standing in for that player's hero
# host side
var next_id := 1
var tracked := {}         # net id -> Actor
var loot_tracked := {}    # net id -> LootDrop
var known := {}           # peer id -> {net id: true}
var known_loot := {}      # peer id -> {net id: true}
var died_sent := {}       # net id -> true
# client side
var mirrors := {}         # net id -> Actor
var mirror_goal := {}     # net id -> [pos, yaw]
var loot_mirrors := {}    # net id -> LootDrop
var welcomed := false
var send_t := 0.0
var time_t := 0.0
var char_t := 60.0
var house_t := 2.0
var house_hash := 0
var stats := {"hits_sent": 0, "hits_applied": 0, "hurt_forwarded": 0, "pickups": 0, "xp_shared": 0}

static func is_host() -> bool:
	return inst != null and inst.mode == "host"

static func is_client() -> bool:
	return inst != null and inst.mode == "client"

static func active() -> bool:
	return inst != null and inst.mode != ""

## Where the other players' heroes are (host only), so spawners keep their creatures alive.
static func remote_positions() -> Array:
	if not is_host():
		return []
	var out := []
	for id in inst.players:
		if inst.players[id].get("ready", false):
			out.append(inst.players[id]["pos"])
	return out

func _enter_tree() -> void:
	inst = self

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(_on_server_gone)

# ================================================================== session
func host(port: int = DEFAULT_PORT) -> Error:
	leave()
	peer = ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_CLIENTS)
	if err != OK:
		peer = null
		return err
	multiplayer.multiplayer_peer = peer
	mode = "host"
	status.emit("Hosting on port %d" % port)
	return OK

func join(ip: String, port: int = DEFAULT_PORT) -> Error:
	leave()
	peer = ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, port)
	if err != OK:
		peer = null
		return err
	multiplayer.multiplayer_peer = peer
	mode = "client"
	welcomed = false
	status.emit("Connecting to %s:%d..." % [ip, port])
	return OK

func leave() -> void:
	if mode == "client" and welcomed:
		save_character()
	for p in puppets.values():
		if is_instance_valid(p):
			p.queue_free()
	for m in mirrors.values():
		if is_instance_valid(m):
			m.queue_free()
	for l in loot_mirrors.values():
		if is_instance_valid(l):
			l.queue_free()
	for a in tracked.values():
		if is_instance_valid(a):
			(a as Actor).net_id = -1
	puppets.clear()
	mirrors.clear()
	mirror_goal.clear()
	loot_mirrors.clear()
	players.clear()
	tracked.clear()
	loot_tracked.clear()
	known.clear()
	known_loot.clear()
	died_sent.clear()
	welcomed = false
	if peer != null:
		peer.close()
		peer = null
	multiplayer.multiplayer_peer = null
	mode = ""

func player_count() -> int:
	var n := 1
	for id in players:
		if players[id].get("ready", false):
			n += 1
	return n

func _world() -> World:
	return Game.world

func _ui():
	return Game.world.ui if Game.world else null

func _note(text: String, col := Color(0.75, 0.9, 1.0)) -> void:
	status.emit(text)
	Game.notify.emit(text, col)

# ================================================================== connection events
func _on_peer_connected(_id: int) -> void:
	pass   # the client introduces itself with c_hello

func _on_peer_disconnected(id: int) -> void:
	if mode != "host":
		return
	var nm: String = players.get(id, {}).get("name", "A player")
	players.erase(id)
	known.erase(id)
	known_loot.erase(id)
	if puppets.has(id):
		if is_instance_valid(puppets[id]):
			puppets[id].queue_free()
		puppets.erase(id)
	_note("%s left the game." % nm)

func _on_connected() -> void:
	if mode != "client":
		return
	rpc_id(1, "c_hello", my_name, Game.VERSION)

func _on_failed() -> void:
	if mode != "client":
		return
	leave()
	status.emit("Could not reach the host.")
	if main and main.has_method("on_net_dropped"):
		main.on_net_dropped("Could not reach the host. Check the address and port, and that the host is running.")

func _on_server_gone() -> void:
	if mode != "client":
		return
	leave()
	if main and main.has_method("on_net_dropped"):
		main.on_net_dropped("The host closed the game. Your hero has been saved.")

# ================================================================== handshake
@rpc("any_peer", "call_remote", "reliable")
func c_hello(pname: String, ver: String) -> void:
	if mode != "host":
		return
	var pid := multiplayer.get_remote_sender_id()
	if ver != Game.VERSION:
		rpc_id(pid, "h_reject", "The host runs Hearthsiege v%s; you have v%s." % [Game.VERSION, ver])
		return
	if Game.world == null or Game.world.player == null:
		rpc_id(pid, "h_reject", "The host is not in a game yet.")
		return
	pname = pname.strip_edges().substr(0, 20)
	if pname == "":
		pname = "Wanderer"
	players[pid] = {"name": pname, "pos": Game.world.player.global_position, "yaw": 0.0, "anim": "idle", "seq": 0,
		"hp": 100.0, "max_hp": 100.0, "dead": false, "weapon": "", "ready": false}
	var w: World = Game.world
	var ws: Dictionary = w.get_save_state()
	var house := {"house": ws["house"], "homesite_pieces": ws["homesite_pieces"], "lot_origin": ws["lot_origin"]}
	var at: Vector3 = w.player.global_position + Vector3(2.0, 0, 2.0)
	rpc_id(pid, "h_welcome", Game.world_seed, Game.time_of_day, Game.day, JSON.stringify(house), at, my_name)

@rpc("authority", "call_remote", "reliable")
func h_reject(why: String) -> void:
	leave()
	if main and main.has_method("on_net_dropped"):
		main.on_net_dropped(why)

@rpc("authority", "call_remote", "reliable")
func h_welcome(seed_: int, tod: float, day_: int, house_json: String, at: Vector3, host_name: String) -> void:
	if mode != "client":
		return
	players[1] = {"name": host_name, "pos": at, "yaw": 0.0, "anim": "idle", "seq": 0, "hp": 100.0, "max_hp": 100.0,
		"dead": false, "weapon": "", "ready": true}
	var house = JSON.parse_string(house_json)
	if main and main.has_method("client_enter"):
		await main.client_enter(seed_, tod, day_, house if typeof(house) == TYPE_DICTIONARY else {}, at)
	welcomed = true
	rpc_id(1, "c_ready")
	_note("Joined %s's world. Hold Enter to chat." % host_name)

@rpc("any_peer", "call_remote", "reliable")
func c_ready() -> void:
	if mode != "host":
		return
	var pid := multiplayer.get_remote_sender_id()
	if not players.has(pid):
		return
	players[pid]["ready"] = true
	known[pid] = {}
	known_loot[pid] = {}
	house_hash = house_json().hash()   # the newcomer got the home with the welcome
	_note("%s joined your world." % players[pid]["name"])

# ================================================================== the per-frame sync
func _process(delta: float) -> void:
	if mode == "" or Game.world == null or Game.world.player == null:
		return
	if mode == "client" and not welcomed:
		return
	_move_puppets(delta)
	if mode == "client":
		_move_mirrors(delta)
		char_t -= delta
		if char_t <= 0.0:
			char_t = 60.0
			save_character()
	send_t -= delta
	if send_t > 0.0:
		return
	send_t = SEND_DT
	if mode == "host":
		_host_tick()
	else:
		var p: Hero = Game.world.player
		rpc_id(1, "c_state", p.global_position, p.face_yaw, p.last_logical, p.anim_seq, p.hp, p.max_hp, p.dead, _weapon_path())

func _weapon_path() -> String:
	var w = Game.equipment["weapon"]
	return Assets.model_path("weapons", Game.base_of(w)["model"]) if w != null else ""

func _player_row(id: int, d: Dictionary) -> Array:
	return [id, d["name"], d["pos"], d["yaw"], d["anim"], d["seq"], d["hp"], d["max_hp"], d["dead"], d["weapon"]]

func _host_tick() -> void:
	var p: Hero = Game.world.player
	var rows := [[1, my_name, p.global_position, p.face_yaw, p.last_logical, p.anim_seq, p.hp, p.max_hp, p.dead, _weapon_path()]]
	for id in players:
		if players[id]["ready"]:
			rows.append(_player_row(id, players[id]))
	house_t -= SEND_DT
	if house_t <= 0.0:
		house_t = 2.0
		_sync_house()
	time_t -= SEND_DT
	var send_time := time_t <= 0.0
	if send_time:
		time_t = 2.0
	_scan_actors()
	_scan_loot()
	for id in players:
		if not players[id]["ready"]:
			continue
		rpc_id(id, "h_players", rows)
		if send_time:
			rpc_id(id, "h_time", Game.time_of_day, Game.day)
		_send_interest(id)

@rpc("any_peer", "call_remote", "unreliable_ordered")
func c_state(pos: Vector3, yaw: float, anim: String, seq: int, hp: float, max_hp: float, dead: bool, weapon: String) -> void:
	if mode != "host":
		return
	var pid := multiplayer.get_remote_sender_id()
	if not players.has(pid) or not players[pid]["ready"]:
		return
	var d: Dictionary = players[pid]
	d["pos"] = pos
	d["yaw"] = yaw
	d["anim"] = anim
	d["seq"] = seq
	d["hp"] = hp
	d["max_hp"] = max_hp
	d["dead"] = dead
	d["weapon"] = weapon

@rpc("authority", "call_remote", "unreliable_ordered")
func h_players(rows: Array) -> void:
	if mode != "client" or not welcomed:
		return
	var me := multiplayer.get_unique_id()
	var seen := {}
	for r in rows:
		var id := int(r[0])
		if id == me:
			continue
		seen[id] = true
		players[id] = {"name": r[1], "pos": r[2], "yaw": r[3], "anim": r[4], "seq": r[5], "hp": r[6], "max_hp": r[7],
			"dead": r[8], "weapon": r[9], "ready": true}
	for id in players.keys():
		if not seen.has(id):
			players.erase(id)
			if puppets.has(id):
				if is_instance_valid(puppets[id]):
					puppets[id].queue_free()
				puppets.erase(id)

@rpc("authority", "call_remote", "reliable")
func h_time(tod: float, day_: int) -> void:
	if mode != "client":
		return
	Game.time_of_day = tod
	Game.day = day_

# ================================================================== building (host -> clients)
func house_json() -> String:
	var b = Game.world.build
	return JSON.stringify({"house": b.serialize(), "homesite_pieces": b.homesite_lots.map(func(l): return b.serialize(l))})

## Host: re-sends the home and homesites whenever they change.
func _sync_house(force := false) -> void:
	var js := house_json()
	var h := js.hash()
	if h == house_hash and not force:
		return
	house_hash = h
	for id in players:
		if players[id]["ready"]:
			rpc_id(id, "h_house", js)

@rpc("authority", "call_remote", "reliable")
func h_house(js: String) -> void:
	if mode != "client" or Game.world == null:
		return
	var d = JSON.parse_string(js)
	if typeof(d) != TYPE_DICTIONARY:
		return
	var b = Game.world.build
	b.deserialize(d.get("house", []))
	var hp_arr: Array = d.get("homesite_pieces", [])
	for i in mini(hp_arr.size(), b.homesite_lots.size()):
		b.deserialize(hp_arr[i], Vector3.ZERO, b.homesite_lots[i])
	stats["house_syncs"] = int(stats.get("house_syncs", 0)) + 1

# ================================================================== other heroes (puppets)
func _make_puppet(id: int, pname: String) -> Actor:
	var a := Actor.new()
	a.kind = "remote"
	a.team = Actor.Team.PARTY
	a.display_name = pname
	a.net_peer = id
	a.ai_enabled = false
	a.height = 2.3
	a.radius = 0.5
	a.name = "Player_%d" % id
	a.position = players[id]["pos"]
	Game.world.add_child(a)
	a.setup_model("human:hero", 0.8)
	for m in [Hero.HOOD, Hero.PAULDRON, Hero.BRACER]:
		a.set_mesh_visible(m, false)
	a.max_hp = 100.0
	a.hp = 100.0
	var l := Label3D.new()
	l.name = "NameTag"
	l.text = pname
	l.modulate = Color(0.75, 0.95, 1.0)
	l.outline_modulate = Color(0, 0, 0, 0.9)
	l.outline_size = 10
	l.font = Game.font("bold")
	l.font_size = 44
	l.pixel_size = 0.0011
	l.fixed_size = true
	l.no_depth_test = true
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = 2.6
	a.add_child(l)
	a.set_meta("weapon", "")
	a.play("idle", 0.0)
	return a

func _move_puppets(delta: float) -> void:
	for id in players:
		var d: Dictionary = players[id]
		if not d.get("ready", false):
			continue
		var a: Actor = puppets.get(id)
		if a == null or not is_instance_valid(a):
			a = _make_puppet(id, d["name"])
			puppets[id] = a
		var goal: Vector3 = d["pos"]
		if a.global_position.distance_to(goal) > 12.0:
			a.global_position = goal
		else:
			a.global_position = a.global_position.lerp(goal, clampf(delta * 12.0, 0.0, 1.0))
		a.face_yaw = lerp_angle(a.face_yaw, float(d["yaw"]), clampf(delta * 12.0, 0.0, 1.0))
		if a.model:
			a.model.rotation.y = a.face_yaw + a.model_yaw_offset
		a.max_hp = float(d["max_hp"])
		a.hp = float(d["hp"])
		if bool(d["dead"]) != a.dead:
			a.dead = bool(d["dead"])
			if a.dead:
				a.collision_layer = 0
				a.remove_from_group("party")
				a.play("death", 0.1, 1.0, true)
				if a.anim and a.anim.has_animation(a.cur_anim):
					a.anim.get_animation(a.cur_anim).loop_mode = Animation.LOOP_NONE
			else:
				a.collision_layer = 2
				a.add_to_group("party")
				a.play("idle", 0.1, 1.0, true)
		elif not a.dead:
			var seq := int(d["seq"])
			if seq != int(a.get_meta("seq", -1)):
				var same: bool = String(d["anim"]) == a.last_logical
				a.set_meta("seq", seq)
				a.play(String(d["anim"]), 0.12, 1.0, same)
		if String(d["weapon"]) != String(a.get_meta("weapon")):
			a.set_meta("weapon", d["weapon"])
			a.set_weapon_model(String(d["weapon"]))

# ================================================================== creatures (host -> client mirrors)
func _scan_actors() -> void:
	for o in get_tree().get_nodes_in_group("actors"):
		var a := o as Actor
		if a == null or a.net_peer != 0 or a == Game.world.player:
			continue
		if not (a.kind in ["enemy", "animal", "companion"]):
			continue
		if a.net_id < 0:
			a.net_id = next_id
			next_id += 1
			tracked[a.net_id] = a
	for nid in tracked.keys():
		var a = tracked[nid]
		if not is_instance_valid(a):
			tracked.erase(nid)
			died_sent.erase(nid)
			for id in known:
				if known[id].has(nid):
					known[id].erase(nid)
					rpc_id(id, "h_despawn", nid)
			continue
		if (a as Actor).dead and not died_sent.has(nid):
			died_sent[nid] = true
			_on_tracked_died(a)

func _on_tracked_died(a: Actor) -> void:
	for id in known:
		if known[id].has(a.net_id):
			rpc_id(id, "h_died", a.net_id)
	# shared XP: every other hero close to the kill learns from it
	if a.kind == "enemy" or a.kind == "animal":
		for id in players:
			if not players[id]["ready"] or players[id]["dead"]:
				continue
			var pp: Vector3 = players[id]["pos"]
			if pp.distance_to(a.global_position) > XP_SHARE_R:
				continue
			var killer_is_them: bool = a.last_attacker != null and is_instance_valid(a.last_attacker) and a.last_attacker == puppets.get(id)
			rpc_id(id, "h_xp", a.xp_value * (0.5 if killer_is_them else 0.35))
			stats["xp_shared"] += 1

func _spawn_row(a: Actor) -> Array:
	return [a.net_id, a.kind, a.enemy_type, a.model_path, a.model_scale, a.display_name, a.global_position, a.face_yaw,
		a.hp, a.max_hp, a.is_boss, a.level, a.dead]

func _send_interest(id: int) -> void:
	var pp: Vector3 = players[id]["pos"]
	var mine: Dictionary = known[id]
	var states := []
	for nid in tracked:
		var a: Actor = tracked[nid]
		var near := a.global_position.distance_to(pp) < INTEREST_R
		if mine.has(nid):
			if not near and a.global_position.distance_to(pp) > INTEREST_R + 30.0:
				mine.erase(nid)
				rpc_id(id, "h_despawn", nid)
				continue
			if not a.dead:
				states.append([nid, a.global_position, a.face_yaw, a.last_logical, a.anim_seq, a.hp])
		elif near and not a.dead:
			mine[nid] = true
			rpc_id(id, "h_spawn", _spawn_row(a))
	if not states.is_empty():
		rpc_id(id, "h_actors", states)
	var ml: Dictionary = known_loot[id]
	for nid in loot_tracked:
		var l: LootDrop = loot_tracked[nid]
		var near := l.global_position.distance_to(pp) < INTEREST_R
		if ml.has(nid):
			if not near:
				ml.erase(nid)
				rpc_id(id, "h_loot_gone", nid)
		elif near:
			ml[nid] = true
			rpc_id(id, "h_loot", nid, l.item, l.gold, l.global_position)

@rpc("authority", "call_remote", "reliable")
func h_spawn(row: Array) -> void:
	if mode != "client" or Game.world == null:
		return
	var nid := int(row[0])
	if mirrors.has(nid) and is_instance_valid(mirrors[nid]):
		return
	var kind: String = row[1]
	var etype: String = row[2]
	var pos: Vector3 = row[6]
	var a: Actor
	if (kind == "enemy" or kind == "animal") and etype != "":
		a = Game.world.make_enemy(etype, pos, "net", false, float(row[7]))
	else:
		a = Actor.new()
		a.kind = "companion"
		a.team = Actor.Team.PARTY
		a.display_name = row[5]
		a.height = 2.3
		a.position = pos
		Game.world.add_child(a)
		a.setup_model(String(row[3]), 0.8)
		if a.model:
			a.model.scale = Vector3.ONE * float(row[4])
		a.remove_from_group("party")   # not a target for anything on this side
	a.ai_enabled = false
	a.net_mirror = true
	a.net_id = nid
	a.display_name = row[5]
	a.max_hp = float(row[9])
	a.hp = float(row[8])
	a.is_boss = bool(row[10])
	a.level = int(row[11])
	a.global_position = pos
	a.face_yaw = float(row[7])
	if a.model:
		a.model.rotation.y = a.face_yaw + a.model_yaw_offset
	a.play("idle", 0.0)
	mirrors[nid] = a
	mirror_goal[nid] = [pos, a.face_yaw]

@rpc("authority", "call_remote", "unreliable_ordered")
func h_actors(states: Array) -> void:
	if mode != "client":
		return
	for s in states:
		var nid := int(s[0])
		var a = mirrors.get(nid)
		if a == null or not is_instance_valid(a) or (a as Actor).dead:
			continue
		mirror_goal[nid] = [s[1], float(s[2])]
		a.hp = float(s[5])
		var seq := int(s[4])
		if seq != int(a.get_meta("seq", -1)):
			var same: bool = String(s[3]) == a.last_logical
			a.set_meta("seq", seq)
			a.play(String(s[3]), 0.12, 1.0, same)

func _move_mirrors(delta: float) -> void:
	var k := clampf(delta * 10.0, 0.0, 1.0)
	for nid in mirrors.keys():
		var a = mirrors[nid]
		if not is_instance_valid(a):
			mirrors.erase(nid)
			mirror_goal.erase(nid)
			continue
		if (a as Actor).dead:
			continue
		var g: Array = mirror_goal.get(nid, [])
		if g.is_empty():
			continue
		var goal: Vector3 = g[0]
		if a.global_position.distance_to(goal) > 10.0:
			a.global_position = goal
		else:
			a.global_position = a.global_position.lerp(goal, k)
		a.face_yaw = lerp_angle(a.face_yaw, float(g[1]), k)
		if a.model:
			a.model.rotation.y = a.face_yaw + a.model_yaw_offset

@rpc("authority", "call_remote", "reliable")
func h_died(nid: int) -> void:
	var a = mirrors.get(nid)
	mirrors.erase(nid)
	mirror_goal.erase(nid)
	if a != null and is_instance_valid(a) and not (a as Actor).dead:
		(a as Actor).die(null)
		if (a as Actor).kind == "companion":
			a.queue_free()

@rpc("authority", "call_remote", "reliable")
func h_despawn(nid: int) -> void:
	var a = mirrors.get(nid)
	mirrors.erase(nid)
	mirror_goal.erase(nid)
	if a != null and is_instance_valid(a) and not (a as Actor).dead:
		a.queue_free()

# ================================================================== combat
## Client: our hero struck a creature the host runs.
func send_hit(nid: int, amount: float, dkind: String) -> void:
	if mode != "client" or nid < 0:
		return
	stats["hits_sent"] += 1
	rpc_id(1, "c_hit", nid, amount, dkind)

@rpc("any_peer", "call_remote", "reliable")
func c_hit(nid: int, amount: float, dkind: String) -> void:
	if mode != "host":
		return
	var pid := multiplayer.get_remote_sender_id()
	var a = tracked.get(nid)
	var src = puppets.get(pid)
	if a == null or not is_instance_valid(a) or (a as Actor).dead or (a as Actor).team == Actor.Team.PARTY:
		return
	if src != null and not is_instance_valid(src):
		src = null
	stats["hits_applied"] += 1
	(a as Actor).take_damage(clampf(amount, 0.0, 5000.0), src, dkind)

## Host: a creature struck another player's stand-in; that player's game applies it.
func forward_damage(pid: int, amount: float, dkind: String) -> void:
	if mode != "host" or not players.has(pid):
		return
	stats["hurt_forwarded"] += 1
	rpc_id(pid, "h_hurt", amount, dkind)

@rpc("authority", "call_remote", "reliable")
func h_hurt(amount: float, dkind: String) -> void:
	if mode != "client" or Game.world == null or Game.world.player.dead:
		return
	stats["hurt_forwarded"] += 1
	Game.world.player.take_damage(amount, null, dkind)

@rpc("authority", "call_remote", "reliable")
func h_xp(xp: float) -> void:
	if mode != "client":
		return
	stats["xp_shared"] += 1
	Game.add_skill_xp(Game.weapon_skill(), xp)

# ================================================================== loot
func _scan_loot() -> void:
	for o in get_tree().get_nodes_in_group("loot"):
		var l := o as LootDrop
		if l == null or l.is_queued_for_deletion():
			continue
		if l.net_id < 0:
			l.net_id = next_id
			next_id += 1
			loot_tracked[l.net_id] = l
	for nid in loot_tracked.keys():
		var l = loot_tracked[nid]
		if not is_instance_valid(l) or (l as Node).is_queued_for_deletion():
			loot_tracked.erase(nid)
			_loot_gone_all(nid)

func _loot_gone_all(nid: int) -> void:
	for id in known_loot:
		if known_loot[id].has(nid):
			known_loot[id].erase(nid)
			rpc_id(id, "h_loot_gone", nid)

@rpc("authority", "call_remote", "reliable")
func h_loot(nid: int, item: Dictionary, gold: int, pos: Vector3) -> void:
	if mode != "client" or Game.world == null:
		return
	if loot_mirrors.has(nid) and is_instance_valid(loot_mirrors[nid]):
		return
	var l := LootDrop.new()
	l.setup(item, gold)
	l.net_id = nid
	l.age = 1.0 if gold > 0 else 0.0
	Game.world.add_child(l)
	l.global_position = pos
	loot_mirrors[nid] = l

@rpc("authority", "call_remote", "reliable")
func h_loot_gone(nid: int) -> void:
	var l = loot_mirrors.get(nid)
	loot_mirrors.erase(nid)
	if l != null and is_instance_valid(l):
		l.queue_free()

## Client: ask the host for a drop; whoever asks first gets it.
func request_pickup(nid: int) -> void:
	if mode == "client":
		rpc_id(1, "c_pickup", nid)

@rpc("any_peer", "call_remote", "reliable")
func c_pickup(nid: int) -> void:
	if mode != "host":
		return
	var pid := multiplayer.get_remote_sender_id()
	var l = loot_tracked.get(nid)
	if l == null or not is_instance_valid(l) or (l as Node).is_queued_for_deletion():
		rpc_id(pid, "h_loot_gone", nid)
		return
	stats["pickups"] += 1
	rpc_id(pid, "h_grant", (l as LootDrop).item, (l as LootDrop).gold)
	loot_tracked.erase(nid)
	(l as Node).queue_free()
	_loot_gone_all(nid)

@rpc("authority", "call_remote", "reliable")
func h_grant(item: Dictionary, gold: int) -> void:
	if mode != "client" or Game.world == null:
		return
	stats["pickups"] += 1
	var at: Vector3 = Game.world.player.global_position
	if gold > 0:
		Game.add_gold(gold)
		Audio.play_at("coins", at, -3.0)
		Fx.number(at + Vector3.UP * 2.0, "+%d gold" % gold, Color(1, 0.85, 0.3))
		return
	if Game.add_item(item):
		Audio.play_at("cloth1", at, -3.0)
		Game.notify.emit("Picked up " + str(item.get("name", "an item")), Game.item_color(item))
	else:
		Game.notify.emit("Your pack is full.", Color(1, 0.6, 0.5))
		Game.world.drop_item(at, item)   # a local drop only this player sees

# ================================================================== chat
func send_chat(text: String) -> void:
	text = text.strip_edges().substr(0, 200)
	if text == "" or mode == "":
		return
	if mode == "host":
		_show_chat(my_name, text)
		for id in players:
			if players[id]["ready"]:
				rpc_id(id, "h_chat", my_name, text)
	else:
		rpc_id(1, "c_chat", text)

@rpc("any_peer", "call_remote", "reliable")
func c_chat(text: String) -> void:
	if mode != "host":
		return
	var pid := multiplayer.get_remote_sender_id()
	if not players.has(pid):
		return
	var nm: String = players[pid]["name"]
	text = text.strip_edges().substr(0, 200)
	_show_chat(nm, text)
	for id in players:
		if players[id]["ready"]:
			rpc_id(id, "h_chat", nm, text)

@rpc("authority", "call_remote", "reliable")
func h_chat(who: String, text: String) -> void:
	_show_chat(who, text)

var chat_log: Array = []
func _show_chat(who: String, text: String) -> void:
	chat_log.append([who, text])
	chat_line.emit(who, text)
	Game.notify.emit("%s: %s" % [who, text], Color(0.8, 0.95, 1.0))

# ================================================================== the client's own hero
func character_data() -> Dictionary:
	return {"version": 1, "game_version": Game.VERSION, "name": my_name, "gold": Game.gold, "wood": Game.wood,
		"stone": Game.stone, "inventory": Game.inventory, "equipment": Game.equipment, "skills": Game.skills,
		"bag_tier": Game.bag_tier, "belt": Game.belt, "hotbar": Game.hotbar}

func save_character() -> bool:
	var f := FileAccess.open(char_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(character_data(), "", false))
	f.close()
	return true

static func has_character() -> bool:
	return FileAccess.file_exists(char_path)

## Loads user://character.json into Game (after Game.reset_run). Returns false if there is none.
func load_character() -> bool:
	if not has_character():
		return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(char_path))
	if typeof(d) != TYPE_DICTIONARY:
		return false
	Game.gold = int(d.get("gold", Game.gold))
	Game.wood = int(d.get("wood", Game.wood))
	Game.stone = int(d.get("stone", Game.stone))
	Game.set_bag_tier(int(d.get("bag_tier", 0)))
	if d.has("inventory"):
		Game.inventory = Game._fix_items(d["inventory"])
		Game.inventory.resize(Game.INV_SIZE)
	Game.load_belt_hotbar(d)
	if d.has("equipment"):
		for k in Game.equipment.keys():
			var e = d["equipment"].get(k)
			Game.equipment[k] = Game._fix_item(e) if e != null else null
	if d.has("skills"):
		for s in Game.skills.keys():
			var sd: Dictionary = d["skills"].get(s, {"lvl": 1, "xp": 0.0})
			Game.skills[s] = {"lvl": int(sd["lvl"]), "xp": float(sd["xp"])}
	return true
