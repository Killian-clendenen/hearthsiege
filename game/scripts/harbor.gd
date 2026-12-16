class_name Harbor
extends Node3D
## v0.10: the waterways. Stoneford (the port on the east coast) with its pier, the moored ship and
## the ferry rowboat; timber bridges where roads cross the Saltrun; jetties at Reedford Landing and
## Wreckers' Cove; rowboat rides between them; the townsfolk and their quests.

const DECK_Y := 0.6
const BOAT_SPEED := 11.0

var world: World
var pz := 0.0
var pier_x0 := 0.0
var docks := {}           # id -> {"name", "stand": Vector3, "boat": Vector3, "hub": Array[Vector3]}
var boats := {}           # id -> moored rowboat model
var gull: Node3D          # Captain Marrow's sloop at the pier head
var riding := false
var ride_boat: Node3D
var _bob: Array = []      # [node, base_y, phase, amp]
var bridges := 0
var skerrow: Skerrow
var marrow_pos := Vector3.ZERO

static var _planks_mat: StandardMaterial3D
static var _post_mat: StandardMaterial3D

func planks() -> StandardMaterial3D:
	if _planks_mat == null:
		_planks_mat = Assets.pbr("planks", 0.45, Color(0.7, 0.58, 0.46))
	return _planks_mat

func post_mat() -> StandardMaterial3D:
	if _post_mat == null:
		_post_mat = Assets.pbr("bark", 0.5, Color(0.5, 0.42, 0.34))
	return _post_mat

func build() -> void:
	_build_bridges()
	_build_port()
	_build_jetties()
	_build_cove_dressing()
	skerrow = Skerrow.new()
	skerrow.name = "Skerrow"
	skerrow.world = world
	skerrow.harbor = self
	add_child(skerrow)
	skerrow.build()

## Where the party steps off the Gull when it brings them home (the pier head).
func marrow_stand() -> Vector3:
	return marrow_pos + Vector3(-2.5, 0.1, 1.6)

# ================================================================== building blocks
## A plank deck from a to b (top surface on the a-b line), optionally with posts down to the
## ground and side rails. Returns the deck node.
func deck(a: Vector3, b: Vector3, width: float, posts := true, rails := false, thick := 0.3) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var len := a.distance_to(b)
	if len < 0.05:
		return n
	var mid := (a + b) * 0.5
	n.global_position = mid
	n.look_at(b, Vector3.UP if absf((b - a).normalized().y) < 0.95 else Vector3.RIGHT)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width, thick, len)
	mi.mesh = bm
	mi.material_override = planks()
	mi.position.y = -thick * 0.5
	n.add_child(mi)
	Assets.box_body(n, Vector3(width, thick, len), Vector3(0, -thick * 0.5, 0))
	var dir := (b - a) / len
	var side := dir.cross(Vector3.UP).normalized() * (width * 0.5 - 0.15)
	if posts:
		var k := int(len / 3.2) + 1
		for i in k + 1:
			var p := a.lerp(b, float(i) / k)
			for sgn in [-1.0, 1.0]:
				var q: Vector3 = p + side * sgn
				var gy := _ground_y(q.x, q.z)
				var hgt: float = q.y - gy + 0.6
				if hgt < 0.4:
					continue
				var pm := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.13
				cm.bottom_radius = 0.16
				cm.height = hgt
				cm.radial_segments = 8
				pm.mesh = cm
				pm.material_override = post_mat()
				add_child(pm)
				pm.global_position = Vector3(q.x, q.y - hgt * 0.5 + 0.1, q.z)
	if rails:
		for sgn in [-1.0, 1.0]:
			var r := MeshInstance3D.new()
			var rm := BoxMesh.new()
			rm.size = Vector3(0.12, 0.12, len)
			r.mesh = rm
			r.material_override = post_mat()
			r.position = Vector3(side.length() * sgn, 0.95, 0)
			n.add_child(r)
			var k2 := int(len / 2.0) + 1
			for i in k2 + 1:
				var bal := MeshInstance3D.new()
				var bb := BoxMesh.new()
				bb.size = Vector3(0.12, 0.95, 0.12)
				bal.mesh = bb
				bal.material_override = post_mat()
				bal.position = Vector3(side.length() * sgn, 0.47, -len * 0.5 + len * float(i) / k2)
				n.add_child(bal)
			Assets.box_body(n, Vector3(0.15, 1.1, len), Vector3(side.length() * sgn, 0.55, 0))
	return n

func _ground_y(x: float, z: float) -> float:
	if Sea.in_island_area(Vector3(x, 0, z)):
		return Sea.island_height(x, z)
	return world.terrain.height_at(x, z)

func _bobber(n: Node3D, amp := 0.06) -> void:
	_bob.append([n, n.position.y, randf() * TAU, amp])

func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for b in _bob:
		var n: Node3D = b[0]
		if is_instance_valid(n) and n.visible:
			n.position.y = float(b[1]) + sin(t * 1.3 + float(b[2])) * float(b[3])
			n.rotation.z = sin(t * 0.9 + float(b[2])) * float(b[3]) * 0.35

# ================================================================== bridges over the Saltrun
func _build_bridges() -> void:
	if Layout.RIVER_PTS.size() < 2:
		return
	for rd in Layout.roads:
		var pts: PackedVector2Array = rd["pts"]
		var i := 0
		while i < pts.size():
			if Layout.river_dist(pts[i].x, pts[i].y) >= 9.0:
				i += 1
				continue
			var ia := i
			while ia > 0 and Layout.river_dist(pts[ia].x, pts[ia].y) < 13.0:
				ia -= 1
			var ib := i
			while ib < pts.size() - 1 and Layout.river_dist(pts[ib].x, pts[ib].y) < 13.0:
				ib += 1
			if Layout.river_dist(pts[ia].x, pts[ia].y) >= 13.0 and Layout.river_dist(pts[ib].x, pts[ib].y) >= 13.0:
				_bridge(pts, ia, ib)
			i = ib + 1

func _bridge(pts: PackedVector2Array, ia: int, ib: int) -> void:
	var best := ia
	var bd := 1e9
	for k in range(ia, ib + 1):
		var d := Layout.river_dist(pts[k].x, pts[k].y)
		if d < bd:
			bd = d
			best = k
	var a := Vector3(pts[ia].x, world.terrain.height_at(pts[ia].x, pts[ia].y) + 0.04, pts[ia].y)
	var b := Vector3(pts[ib].x, world.terrain.height_at(pts[ib].x, pts[ib].y) + 0.04, pts[ib].y)
	var m := Vector3(pts[best].x, 0, pts[best].y)
	m.y = maxf((a.y + b.y) * 0.5, Layout.WATER_Y + 2.6) + 0.25
	deck(a, m, 3.6, true, true)
	deck(m, b, 3.6, true, true)
	bridges += 1

# ================================================================== Stoneford
func _build_port() -> void:
	var P := Layout.PORT
	pz = P.z
	var shore := Layout.coast_x(pz)
	pier_x0 = shore - 4.0
	var x := P.x + 10.0
	while x < shore + 12.0:
		if world.terrain.height_at(x, pz) < DECK_Y - 0.15:
			pier_x0 = x
			break
		x += 1.0
	var x0 := pier_x0
	# the pier, its T-shaped head and a landing stage for the rowboat
	deck(Vector3(x0 - 4.0, DECK_Y, pz), Vector3(x0 + 40.0, DECK_Y, pz), 4.2)
	deck(Vector3(x0 + 42.5, DECK_Y, pz - 9.0), Vector3(x0 + 42.5, DECK_Y, pz + 9.0), 6.0)
	deck(Vector3(x0 + 20.0, DECK_Y - 0.05, pz + 2.0), Vector3(x0 + 20.0, DECK_Y - 0.05, pz + 4.2), 6.0, true)
	# bollards and lanterns along the pier
	for i in 5:
		var bx := x0 + 4.0 + i * 8.5
		for sgn in [-1.0, 1.0]:
			var bol := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.18
			cm.bottom_radius = 0.2
			cm.height = 0.6
			bol.mesh = cm
			bol.material_override = post_mat()
			add_child(bol)
			bol.global_position = Vector3(bx, DECK_Y + 0.3, pz + sgn * 1.85)
	_pier_lamp(Vector3(x0 + 12.0, DECK_Y, pz - 1.9))
	_pier_lamp(Vector3(x0 + 30.0, DECK_Y, pz + 1.9))
	_pier_lamp(Vector3(x0 + 45.0, DECK_Y, pz - 8.0))
	# Captain Marrow's ship along the pier head, the ferry rowboat at the landing stage
	gull = Assets.inst("res://assets/sea/sloop.glb")
	add_child(gull)
	gull.global_position = Vector3(x0 + 48.2, Layout.WATER_Y - 1.05, pz + 1.0)
	gull.rotation.y = 0.0
	_bobber(gull, 0.07)
	_hull_body(gull, Vector3(3.6, 2.2, 15.0))
	var rb := Assets.inst("res://assets/sea/rowboat.glb")
	add_child(rb)
	rb.global_position = Vector3(x0 + 20.0, Layout.WATER_Y - 0.32, pz + 6.4)
	rb.rotation.y = PI * 0.5   # the hull runs along the model's z
	_bobber(rb, 0.05)
	boats["saltmere"] = rb
	docks["saltmere"] = {"name": "Stoneford", "stand": Vector3(x0 + 17.0, DECK_Y + 0.1, pz - 0.6), "boat": rb.global_position,
		"hub": [rb.global_position, Vector3(x0 + 30.0, 0, pz + 9.0), Vector3(shore + 22.0, 0, pz + 10.0)]}
	var board := _boat_board(Vector3(x0 + 20.0, DECK_Y, pz + 4.6), "saltmere")
	board.name = "StonefordFerry"
	# the town: houses from the building kit on the terrace, facing a little square
	world.ox = P.x
	world.oz = P.z
	var b := world.build
	b.build_house("saltmere_office", world._lot_corner(-2, -26, 2, 2), 2, 2, "roof", false,
		[["table", Vector3(4.0, 0, 3.6), 0.0], ["shelf", Vector3(6.9, 0, 1.4), -PI * 0.5], ["chest", Vector3(1.4, 0, 1.4), 0.0]])
	b.build_house("salted_eel", world._lot_corner(-30, -24, 3, 2), 3, 2, "thatch", false,
		[["table", Vector3(3.5, 0, 3.8), 0.0], ["chair", Vector3(3.5, 0, 2.6), 0.0], ["table", Vector3(8.4, 0, 3.8), 0.0], ["chair", Vector3(8.4, 0, 5.0), PI],
		["fireplace", Vector3(6.0, 0, 0.9), 0.0], ["barrel", Vector3(10.8, 0, 1.2), 0.0], ["barrel", Vector3(10.8, 0, 2.4), 0.0]])
	b.build_house("net_house", world._lot_corner(-26, 12, 2, 2), 2, 2, "thatch", false, [["bed", Vector3(2.2, 0, 2.2), PI * 0.5]])
	b.build_house("boat_shed", world._lot_corner(4, 14, 2, 1), 2, 1, "roof", true, [])
	world._sign(-16.0, -4.0, "Stoneford", PI * 0.5)
	world.prop("hex", "building_well_blue", -8, 0, 0.0, 3.2)
	# fish market
	world.prop("furniture", "table_medium_long", 8, 2, PI * 0.5, 0.85)
	world.prop("hex", "crate_A_big", 9.5, -1.6, 0.4, 5.0)
	world.prop("hex", "crate_B_small", 10.0, 5.0, 0.8, 5.0)
	world.prop("dungeon", "barrel_small_stack", 6.0, 5.8, 0.0, 0.8)
	world.prop("hex", "sack", 6.2, -1.4, 0.0, 6.0, false)
	# quay clutter by the pier
	var qx := x0 - P.x - 6.0
	world.prop("hex", "crate_long_A", qx, -4.5, 0.2, 5.0)
	world.prop("dungeon", "barrel_large", qx + 1.0, 4.2, 0.0, 0.8)
	world.prop("dungeon", "box_stacked", qx - 2.0, 5.5, 0.6, 0.7)
	world.prop("hex", "barrel", qx - 3.0, -6.0, 0.0, 5.0)
	_net_rack(Vector3(P.x - 10.0, 0, P.z + 10.0))
	_net_rack(Vector3(P.x + 2.0, 0, P.z - 10.0))
	var flag := world.prop("hex", "flag_red", qx + 2.5, -2.4, 0.0, 6.0, false)
	flag.position.y += 0.2
	for s in [Vector2(-12, -10), Vector2(4, -8), Vector2(-12, 9), Vector2(16, 6), Vector2(qx + 1.0, -2.6)]:
		world._lamp_post(s.x, s.y)
	# the townsfolk
	var npcs := world.npcs
	var hide_r := ["Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Knife", "Throwable"]
	npcs["ysolde"] = world._npc("Factor Ysolde", "human:harbormaster", Vector3(qx + 3.0, 0, 1.6), PI * 0.5, hide_r, 0.0)
	npcs["nella"] = world._npc("Nella the Fishwife", "human:fishwife", Vector3(9.6, 0, 2.0), -PI * 0.5, hide_r, 0.0)
	npcs["sailor"] = world._npc("Sailor Dace", "human:sailor", Vector3(-4, 0, 10), 0.6, hide_r, 6.0)
	world.ox = 0.0
	world.oz = 0.0
	npcs["corwin"] = world._npc("Corwin the Ferryman", "human:ferryman", Vector3(x0 + 18.4, 0, pz + 1.0), PI * 0.9, hide_r, 0.0)
	npcs["corwin"].global_position = Vector3(x0 + 18.4, DECK_Y + 0.05, pz + 1.0)
	npcs["marrow"] = world._npc("Captain Marrow", "human:sea_captain", Vector3(x0 + 44.0, 0, pz - 4.0), PI * 0.5, ["1H_Sword_Offhand", "Badge_Shield", "Round_Shield", "Spike_Shield", "2H_Sword"], 0.0)
	npcs["marrow"].global_position = Vector3(x0 + 44.0, DECK_Y + 0.05, pz - 4.0)
	marrow_pos = npcs["marrow"].global_position
	for k in ["ysolde", "nella", "sailor", "corwin", "marrow"]:
		npcs[k].set_meta("talk", k)
		npcs[k].home = npcs[k].global_position
	if Game.quest_state("cove") == "inactive":
		world._quest_marker(npcs["ysolde"])
	if Game.quest_state("drowned") == "inactive":
		world._quest_marker(npcs["nella"])

func _pier_lamp(p: Vector3) -> void:
	world.ox = 0.0
	world.oz = 0.0
	var before := world.get_child_count()
	world._lamp_post(p.x, p.z)
	var n := world.get_child(world.get_child_count() - 1) as Node3D
	if world.get_child_count() > before and n:
		n.global_position.y = p.y

func _net_rack(p: Vector3) -> void:
	var n := Node3D.new()
	add_child(n)
	n.global_position = Vector3(p.x, world.terrain.height_at(p.x, p.z), p.z)
	for sx in [-1.6, 1.6]:
		var pole := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.06
		cm.bottom_radius = 0.08
		cm.height = 2.0
		pole.mesh = cm
		pole.material_override = post_mat()
		pole.position = Vector3(sx, 1.0, 0)
		n.add_child(pole)
	var net := MeshInstance3D.new()
	var pm := QuadMesh.new()
	pm.size = Vector2(3.2, 1.5)
	net.mesh = pm
	var nm := StandardMaterial3D.new()
	nm.albedo_color = Color(0.35, 0.4, 0.36, 0.85)
	nm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	nm.cull_mode = BaseMaterial3D.CULL_DISABLED
	nm.roughness = 1.0
	net.material_override = nm
	net.position = Vector3(0, 1.15, 0)
	n.add_child(net)
	Assets.box_body(n, Vector3(3.4, 2.0, 0.3), Vector3(0, 1.0, 0))

func _hull_body(ship: Node3D, size: Vector3) -> void:
	var b := Assets.box_body(ship, size, Vector3(0, size.y * 0.5 + 0.4, 0))
	b.set_meta("hull", true)

# ================================================================== jetties: Reedford, the cove
func _build_jetties() -> void:
	var rp := Layout.RIVER_PTS
	if rp.size() > 4:
		var w := rp[1]
		var inland := (rp[0] - rp[3]).normalized()
		_jetty("reedford", "Reedford Landing", w, inland, rp.slice(1, rp.size()))
	var cz := Layout.COVE.z
	var cw := Vector2(Layout.coast_x(cz) + 7.0, cz)
	var hub := []
	var steps := 8
	var z0 := cz
	var z1 := pz + 10.0
	for k in steps + 1:
		var z := lerpf(z0, z1, float(k) / steps)
		hub.append(Vector2(Layout.coast_x(z) + 22.0, z))
	_jetty("cove", "Wreckers' Cove", cw, Vector2(-1, 0), PackedVector2Array([cw] + hub), true)

## A jetty running out from the bank to `water`; a rowboat moors at its end. `route` leads from
## the mooring to Stoneford's waters (along the river, or the coast).
func _jetty(id: String, nm: String, water: Vector2, inland: Vector2, route: PackedVector2Array, broken := false) -> void:
	var land := water
	for k in 60:
		land = water + inland * (2.0 + k * 1.0)
		if world.terrain.height_at(land.x, land.y) > Layout.WATER_Y + 1.0:
			break
	var gy := world.terrain.height_at(land.x, land.y)
	var a := Vector3(land.x, gy + 0.05, land.y) + Vector3(inland.x, 0, inland.y) * 1.5
	a.y = world.terrain.height_at(a.x, a.z) + 0.05
	var end_y := Layout.WATER_Y + 1.05
	var b := Vector3(water.x, end_y, water.y) + Vector3(inland.x, 0, inland.y) * 2.5
	deck(a, b, 2.6)
	var side := Vector2(-inland.y, inland.x)
	var moor := Vector3(water.x + side.x * 2.4, Layout.WATER_Y - 0.32, water.y + side.y * 2.4)
	var rb := Assets.inst("res://assets/sea/rowboat.glb")
	add_child(rb)
	rb.global_position = moor
	rb.rotation.y = atan2(inland.y, -inland.x) if absf(inland.x) > 0.0 else 0.0
	rb.look_at(rb.global_position + Vector3(inland.x, 0, inland.y), Vector3.UP)
	_bobber(rb, 0.05)
	boats[id] = rb
	var hub := []
	for q in route:
		hub.append(Vector3(q.x, 0, q.y))
	# both routes end in Stoneford's waters
	hub.append(docks["saltmere"]["hub"][2])
	hub[0] = moor
	docks[id] = {"name": nm, "stand": b + Vector3(inland.x, 0, inland.y) * 1.2 + Vector3.UP * 0.1, "boat": moor, "hub": hub}
	_boat_board(Vector3(b.x, end_y, b.z) + Vector3(side.x, 0, side.y) * 1.0, id)
	if broken:
		for i in 3:
			var plank := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.3, 0.08, 2.2)
			plank.mesh = bm
			plank.material_override = planks()
			add_child(plank)
			plank.global_position = b + Vector3(inland.x, 0, inland.y) * (-2.0 - i * 1.4) + Vector3(0, -0.9 - i * 0.1, 0)
			plank.rotation = Vector3(0.2 * i, randf() * TAU, 0.3)

func _build_cove_dressing() -> void:
	var c := Layout.COVE
	# the pirates' camp: tents, a fire, stolen crates and a ship standing off the shore
	world.ox = c.x
	world.oz = c.z
	world.prop("hex", "tent", -6, -5, 0.8, 7.0)
	world.prop("hex", "tent", -8, 6, 2.2, 7.0)
	world.prop("hex", "crate_A_big", 2, -7, 0.3, 5.0)
	world.prop("hex", "crate_B_small", 3.2, -6, 1.0, 5.0)
	world.prop("dungeon", "barrel_large", -2, 8, 0.0, 0.8)
	world.prop("dungeon", "chest_gold", -11, 0, PI * 0.5, 1.0)
	var fire := Fx.fire(1.1)
	world.put(fire, -2, 0)
	world.ox = 0.0
	world.oz = 0.0
	var ship := Assets.inst("res://assets/sea/pirate_ship.glb")
	add_child(ship)
	ship.global_position = Vector3(Layout.coast_x(c.z) + 46.0, Layout.WATER_Y - 2.0, c.z + 10.0)
	ship.rotation.y = 0.5
	_bobber(ship, 0.09)
	_hull_body(ship, Vector3(9.0, 3.0, 26.0))

# ================================================================== rowboat rides
func _boat_board(p: Vector3, id: String) -> Node3D:
	var b := BoatBoard.new()
	b.harbor = self
	b.dock = id
	add_child(b)
	b.global_position = p
	return b

func route(from_id: String, to_id: String) -> Array:
	var a: Array = docks[from_id]["hub"].duplicate()
	var b: Array = docks[to_id]["hub"].duplicate()
	b.reverse()
	if from_id == "saltmere":
		a = [docks["saltmere"]["boat"], docks["saltmere"]["hub"][1], docks["saltmere"]["hub"][2]]
	if to_id == "saltmere":
		b = [docks["saltmere"]["hub"][2], docks["saltmere"]["hub"][1], docks["saltmere"]["boat"]]
	var out := []
	for q in a + b:
		var v := Vector3(q.x, Layout.WATER_Y - 0.32, q.z)
		if out.is_empty() or (out[-1] as Vector3).distance_to(v) > 0.5:
			out.append(v)
	return out

func ride_cost(_from: String, _to: String) -> int:
	return 0 if Game.flags.get("ferry_free", false) else 10

func open_ferry(from_id: String) -> void:
	var ui = world.ui
	if ui == null:
		return
	var opts := []
	for id in docks:
		if id == from_id:
			continue
		var to: String = id
		var cost := ride_cost(from_id, to)
		opts.append(["Row to %s (%s)" % [docks[to]["name"], "%d gold" % cost if cost > 0 else "free"], func():
			ui.close_dialog()
			if Game.gold < cost:
				Game.notify.emit("Not enough gold for the ferry.", Color(1, 0.6, 0.5))
				return
			Game.gold -= cost
			ride(from_id, to)])
	opts.append(["Not now.", func(): ui.close_dialog()])
	ui.open_dialog("Ferry rowboat", "Corwin keeps a rowboat at every landing on the coast and the Saltrun. Where to?", opts)

## Rows the party from one landing to another (a short ride you can watch, Esc/click skips).
func ride(from_id: String, to_id: String, instant := false) -> void:
	if riding:
		return
	var pts := route(from_id, to_id)
	var dest: Vector3 = docks[to_id]["stand"]
	if instant or pts.size() < 2:
		world.teleport_party(dest)
		return
	riding = true
	var main = world.get_parent()
	var ctrl = main.get("ctrl") if main else null
	if ctrl:
		ctrl.enabled = false
	var party: Array = [world.player] + world.companions
	for a in party:
		(a as Actor).visible = false
		(a as Actor).on_boat = true
		(a as Actor).set_physics_process(false)
		(a as Actor).stop()
	if boats.has(from_id):
		(boats[from_id] as Node3D).visible = false
	ride_boat = Assets.inst("res://assets/sea/rowboat.glb")
	add_child(ride_boat)
	var hero := Humans.build("hero")
	ride_boat.add_child(hero)
	hero.position = Vector3(0, 0.25, -0.9)
	hero.rotation.y = 0.0
	hero.scale = Vector3.ONE * 0.8
	var rower := Humans.build("ferryman")
	ride_boat.add_child(rower)
	rower.position = Vector3(0, 0.25, 0.4)
	rower.rotation.y = PI
	rower.scale = Vector3.ONE * 0.8
	for h in [hero, rower]:
		var ap := AnimationPlayer.new()
		h.add_child(ap)
		ap.add_animation_library("", Humans.library())
		var sit := ""
		for nm in ["Sitting_Idle", "Sit_Floor_Idle", "Sit_Chair_Idle", "Idle"]:
			if ap.has_animation(nm):
				sit = nm
				break
		if sit != "":
			ap.play(sit)
	ride_boat.global_position = pts[0]
	world.cam.target = ride_boat
	Game.notify.emit("Corwin rows you to %s..." % docks[to_id]["name"], Color(0.75, 0.9, 1.0))
	var skip := [false]
	var t := 0.0
	var i := 0
	var pos: Vector3 = pts[0]
	while i < pts.size() - 1 and not skip[0]:
		var tgt: Vector3 = pts[i + 1]
		var dt := get_process_delta_time()
		var step := BOAT_SPEED * dt
		var d := pos.distance_to(tgt)
		if d <= step:
			pos = tgt
			i += 1
		else:
			pos += (tgt - pos) / d * step
		ride_boat.global_position = pos + Vector3.UP * sin(t * 2.0) * 0.04
		var look := tgt - pos
		if look.length() > 0.1:
			ride_boat.rotation.y = lerp_angle(ride_boat.rotation.y, atan2(look.x, look.z), clampf(dt * 3.0, 0, 1))
		for a in party:
			(a as Actor).global_position = pos + Vector3.UP * 0.4
		t += dt
		if Input.is_action_just_pressed("ui_cancel") or t > 60.0:
			skip[0] = true
		await get_tree().process_frame
	ride_boat.queue_free()
	ride_boat = null
	if boats.has(from_id):
		(boats[from_id] as Node3D).visible = true
	for a in party:
		(a as Actor).visible = true
		(a as Actor).on_boat = false
		(a as Actor).set_physics_process(true)
	world.cam.target = world.player
	world.teleport_party(dest)
	if ctrl:
		ctrl.enabled = true
	riding = false
	Game.flags["rowed_" + to_id] = true

# ================================================================== talk
func talks(who: String) -> bool:
	return who in ["ysolde", "nella", "sailor", "corwin", "marrow"]

func talk(npc: Actor, who: String) -> void:
	var ui = world.ui
	match who:
		"ysolde":
			if Game.can_turn_in("skerrow"):
				world._turn_in_dialog(npc, "skerrow", "Stoneford's treasury, home again. The Meisters remember their friends - and they remember a profit. You'll never buy your own drink in this town. Take your share - you've earned a captain's cut.")
				return
			if Game.quest_state("cove") != "done":
				world._quest_line(npc, "cove", "Factor Ysolde, for the Meisters of Stoneford. Crown law stops at our gate, the Circle's at our counting-house door, and we like it that way. You're new. Good - we need new. Pirates dug in at Wreckers' Cove, %s along the shore. They hang false lanterns on the rocks and loot what washes up. Clear them out. Corwin will row you there." % world.direction_to("cove"),
					"Wreckers' Cove is %s. Corwin's rowboat is at the landing stage on the pier." % world.direction_to("cove"),
					"The cove's quiet. But those were Blackwake's men...", "I'll clear the cove.")
				return
			world._quest_line(npc, "skerrow", "The cove crew answered to Captain Blackwake. He sits on Skerrow Isle out on the Grey Sea - with our strongbox, the town's whole treasury, taken off the tithe boat. Captain Marrow will sail you out on the Gull. Bring that box home.",
				"Skerrow Isle is a day's sail east. Marrow's ship is moored at the pier head.", "Stoneford is in your debt.", "I'll bring it back.")
		"nella":
			if Game.quest_state("drowned") == "active" or Game.quest_state("drowned") == "inactive":
				world._quest_line(npc, "drowned", "Fresh fish! ...or there would be, if the drowned didn't come up out of the surf at night. Pale things, weed in their hair. They drag nets under - and fishers. Lay six of them to rest and I'll pay in pearls.",
					"They walk the Saltshore after dark - up and down the beach south and north of town.", "The nights are quiet again. Bless you.", "I'll deal with them.")
				return
			ui.open_dialog(npc.display_name, "Herring, cod, eel - all fresh! And I'll take anything you've got to sell.", [["Show me your wares", func(): ui.open_shop()], ["Goodbye", func(): ui.close_dialog()]])
		"sailor":
			ui.open_dialog(npc.display_name, "See the Gull at the pier head? Fastest sloop on the coast. They say there's something under the Grey Sea big enough to hug her - I've seen the sucker marks on the hulls that came back.", [["...charming.", func(): ui.close_dialog()]])
		"corwin":
			open_ferry(_dock_near(npc.global_position))
		"marrow":
			_talk_marrow(npc)

func _dock_near(p: Vector3) -> String:
	var best := "saltmere"
	var bd := 1e9
	for id in docks:
		var d := (docks[id]["stand"] as Vector3).distance_to(p)
		if d < bd:
			bd = d
			best = id
	return best

const PASSAGE := 40

func _talk_marrow(npc: Actor) -> void:
	var ui = world.ui
	var msg := "The Gull sails when there's a fare to pay. Skerrow Isle, %d gold - and I'll bring you back when you're done." % PASSAGE
	if Game.quest_state("squid") == "done":
		msg = "Since you cut that thing off my keel, the Gull's yours whenever you like. Still %d gold - sailors eat." % PASSAGE
	elif Game.flags.get("marrow_warned", false) == false:
		msg += " Fair warning: ships go missing out there. Something big lives under the Grey Sea."
	ui.open_dialog(npc.display_name, msg, [["Sail to Skerrow Isle (%d gold)" % PASSAGE, func():
		ui.close_dialog()
		if NetSession.is_client():
			skerrow.start_voyage()   # explains that only the host can sail
			return
		if Game.gold < PASSAGE:
			Game.notify.emit("Not enough gold for the passage.", Color(1, 0.6, 0.5))
			return
		if not skerrow.can_sail():
			return
		Game.gold -= PASSAGE
		Game.resources_changed.emit()
		Game.flags["marrow_warned"] = true
		skerrow.start_voyage()], ["Not now.", func(): ui.close_dialog()]])

# ================================================================== quest hooks
func on_actor_died(a: Actor) -> void:
	if a.enemy_type.begins_with("drowned"):
		Game.add_progress("drowned", "drowned")
	if a.enemy_type.begins_with("pirate") and a.group_id == "cove":
		Game.add_progress("cove", "cove_pirates")
	if skerrow:
		skerrow.on_actor_died(a)

## Cove pirates, the Drowned Ones on the Saltshore at night, and the isle's crews.
func add_spawners(sp: Spawners) -> void:
	sp.add("cove", ["pirate", "pirate", "pirate_gunner"], Layout.COVE, 26.0, 5, 900.0, {"spread": 9.0, "group": "cove"})
	var k := 0
	for dz in [-210.0, -120.0, 95.0, 185.0]:
		var z: float = Layout.PORT.z + dz
		if absf(z - Layout.COVE.z) < 60.0 or z < Layout.Z_MIN + 30.0 or z > Layout.Z_MIN + (Layout.N - 1) * Layout.STEP - 30.0:
			continue
		var c := Vector3(Layout.coast_x(z) - 8.0, 0, z)
		sp.add("shore_drowned_%d" % k, ["drowned", "drowned", "drowned_brute"], c, 24.0, 3, 300.0, {"spread": 9.0, "group": "drowned", "night_only": true})
		k += 1
	if skerrow:
		skerrow.add_spawners(sp)

class BoatBoard extends StaticBody3D:
	var harbor: Harbor
	var dock := ""
	func _ready() -> void:
		collision_layer = 8
		collision_mask = 0
		add_to_group("interactable")
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(2.0, 1.4, 2.0)
		cs.shape = bs
		cs.position.y = 0.7
		add_child(cs)
	func interact_name() -> String:
		return "Take the rowboat"
	func interact_reach() -> float:
		return 3.0
	func interact(_by: Actor) -> void:
		harbor.open_ferry(dock)
