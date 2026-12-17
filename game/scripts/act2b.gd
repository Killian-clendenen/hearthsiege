class_name Act2b
extends Node
## v0.19.2 "Act II: Over the Hollow Peaks". Past Mirefen the old Legion road climbs into the hills
## toward Greyhaven. Legion milestones mark the way.
##   waystation -> a ruined Legion waystation at the foot of the peaks (Corwin left a note)
##   stonemaw   -> Stonemaw, a stone-hided troll, holds the Hollow Pass (with its bats)
##   sealstone  -> the Ninth sealed the road with a warden's stone; Corwin's seal wakes it
##   greyhaven  -> meet Corwin at the gates of Greyhaven

const Q := "act2b"

var world: World
var waystation := Vector3.INF
var hpass := Vector3.INF
var stone := Vector3.INF
var gate := Vector3.INF
var beacon: Node3D
var boss: Actor
var bats: Array = []
var corwin: Actor
var stone_glow: OmniLight3D
var gate_bars: Node3D
var _t := 0.0

func build() -> void:
	var start: Vector3 = Layout.VILLAGE
	if world.act2 and world.act2.coven != Vector3.INF:
		start = world.act2.coven
	hpass = _pick_pass(start)
	var dir := hpass - Layout.VILLAGE
	dir.y = 0
	dir = dir.normalized()
	gate = _ground(_clamp_in(hpass + dir * 46.0))
	stone = _ground(hpass.lerp(gate, 0.45) + dir.cross(Vector3.UP) * 4.0)
	waystation = _dry_along(start, hpass)
	_build_waystation()
	_build_stone()
	_build_gate()
	_build_milestones([start, waystation, hpass, gate])
	_build_beacon()

func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, world.terrain.height_at(p.x, p.z), p.z)

func _clamp_in(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x, Layout.X_MIN + 40.0, Layout.X_MAX - 40.0), 0, clampf(p.z, Layout.Z_MIN + 40.0, Layout.Z_MAX - 40.0))

## The highest dry hill ground at least 190 m from the village and 70 m from the coven.
func _pick_pass(start: Vector3) -> Vector3:
	var best := Vector3.INF
	var best_h := -1e9
	var x := Layout.X_MIN + 50.0
	while x < Layout.X_MAX - 50.0:
		var z := Layout.Z_MIN + 50.0
		while z < Layout.Z_MAX - 50.0:
			var p := Vector3(x, 0, z)
			if Layout.biome_at(x, z) == Layout.Biome.HILLS and p.distance_to(Vector3(Layout.VILLAGE.x, 0, Layout.VILLAGE.z)) > 190.0 \
					and Vector2(x - start.x, z - start.z).length() > 70.0 and not Layout.in_safe(p, 50.0) \
					and not Layout.in_dungeon(x, z, 15.0) and not Layout.in_interior(p) and Layout.water_depth(x, z) < -0.5 and x < Layout.COAST_X - 40.0:
				var h := Layout.height(x, z)
				if h > best_h:
					best_h = h
					best = p
			z += 16.0
		x += 16.0
	if best == Vector3.INF:
		best = _clamp_in(start + Vector3(90, 0, -90))
	return _ground(best)

## Half way along the road from the marsh to the pass, nudged onward until it's out of the water.
func _dry_along(a: Vector3, b: Vector3) -> Vector3:
	var t := 0.5
	while t < 0.9:
		var p := a.lerp(b, t)
		if Layout.water_depth(p.x, p.z) < -0.3:
			return _ground(p)
		t += 0.05
	return _ground(a.lerp(b, 0.85))

func _clear(p: Vector3, r: float) -> void:
	world.clear_resources(Rect2(p.x - r, p.z - r, r * 2, r * 2))

func _prop(dir: String, name_: String, p: Vector3, yaw := 0.0, sc := 1.0) -> Node3D:
	var m := Assets.model(dir, name_)
	world.add_child(m)
	m.global_position = _ground(p)
	m.rotation.y = yaw
	m.scale = Vector3.ONE * sc
	return m

func _solid(p: Vector3, size: Vector3) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	world.add_child(sb)
	sb.global_position = _ground(p) + Vector3(0, size.y * 0.5, 0)

func _interact(nm: String, label: String, p: Vector3, f: Callable) -> Story.Interact:
	var ci := Story.Interact.new()
	ci.name = nm
	ci.label = label
	ci.reach = 3.5
	ci.on_use = f
	world.add_child(ci)
	ci.global_position = _ground(p)
	return ci

func _build_waystation() -> void:
	_clear(waystation, 9.0)
	# the broken shell of a Legion post: two walls, a column, rubble and a cold hearth
	_prop("dungeon", "wall_broken", waystation + Vector3(-3.0, 0, -3.5), 0.0, 1.0)
	_prop("dungeon", "wall_cracked", waystation + Vector3(-5.0, 0, -1.5), PI * 0.5, 1.0)
	_prop("dungeon", "column", waystation + Vector3(3.5, 0, -3.0), 0.0, 1.0)
	_prop("dungeon", "rubble_large", waystation + Vector3(4.0, 0, 2.5), 0.7, 1.0)
	_prop("nature", "bonfire", waystation + Vector3(0.5, 0, 0.5), 0.0, 0.6)
	_prop("dungeon", "banner_thin_green", waystation + Vector3(-3.0, 0, -3.2), 0.0, 1.0)
	_prop("dungeon", "torch_lit", waystation + Vector3(2.0, 0, -2.0), 0.0, 1.0)
	_solid(waystation + Vector3(-3.0, 0, -3.5), Vector3(4.0, 3.0, 1.0))
	_interact("Waystation", "Legion waystation", waystation + Vector3(0.0, 0, -1.2), func(_by): on_waystation())

func _build_stone() -> void:
	_clear(stone, 5.0)
	var m := _prop("dungeon", "pillar_decorated", stone, 0.3, 1.4)
	stone_glow = OmniLight3D.new()
	stone_glow.light_color = Color(0.45, 0.7, 1.0)
	stone_glow.light_energy = 0.0
	stone_glow.omni_range = 9.0
	stone_glow.position = Vector3(0, 2.4, 0)
	m.add_child(stone_glow)
	_solid(stone, Vector3(1.4, 3.0, 1.4))
	_interact("SeckStone", "The Seck seal stone", stone + Vector3(0, 0, 1.6), func(_by): on_stone())

func _build_gate() -> void:
	_clear(gate, 14.0)
	var dir := gate - hpass
	dir.y = 0
	var yaw := atan2(dir.x, dir.z)
	var side := dir.normalized().cross(Vector3.UP)
	for s in [-1.0, 1.0]:
		var p: Vector3 = gate + side * (3.6 * s)
		_prop("dungeon", "pillar", p, yaw, 2.2)
		_solid(p, Vector3(1.6, 6.0, 1.6))
		for k in [1, 2]:
			var w: Vector3 = gate + side * s * (3.6 + 4.0 * k)
			_prop("dungeon", "wall", w, yaw, 2.0)
			var sb := Vector3(8.0, 6.0, 1.2)
			_solid(w, sb)
		_prop("dungeon", "banner_triple_blue", gate + side * (2.4 * s) + dir.normalized() * -0.8, yaw + PI, 1.6)
		_prop("dungeon", "torch_lit", gate + side * (2.6 * s) - dir.normalized() * 1.5, 0.0, 1.2)
	gate_bars = _prop("dungeon", "wall_gated", gate, yaw, 1.6)
	var sign_ := Label3D.new()
	sign_.text = "GREYHAVEN"
	sign_.font_size = 96
	sign_.outline_size = 18
	sign_.modulate = Color(0.85, 0.9, 1.0)
	sign_.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_.position = Vector3(0, 7.5, 0)
	gate_bars.add_child(sign_)

## Legion milestones every ~24 m along the road so you can follow it.
func _build_milestones(pts: Array) -> void:
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var n := int(a.distance_to(b) / 24.0)
		for k in range(1, n):
			var p := a.lerp(b, float(k) / n)
			if Layout.water_depth(p.x, p.z) > -0.2 or Layout.in_safe(p, 4.0):
				continue
			var m := _prop("dungeon", "column", p + (b - a).normalized().cross(Vector3.UP) * 3.0, 0.0, 0.45)
			m.name = "Milestone"

func _build_beacon() -> void:
	beacon = Node3D.new()
	beacon.name = "Act2bBeacon"
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.2
	cm.bottom_radius = 0.4
	cm.height = 14.0
	beam.mesh = cm
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.55, 0.75, 1.0, 0.3)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = bm
	beam.position.y = 7.0
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beacon.add_child(beam)
	beacon.visible = false
	world.add_child(beacon)

# ------------------------------------------------------------------ state
func step_id() -> String:
	if Game.quest_state(Q) != "active":
		return ""
	for o in Game.QUEST_DEFS[Q]["objectives"]:
		if not Game.objective_done(Q, o):
			return o[0]
	return ""

func advance(key: String) -> void:
	if step_id() != key:
		return
	Game.set_progress(Q, key, 1)
	_on_step()

func _on_step() -> void:
	match step_id():
		"stonemaw":
			_spawn_boss()
		"greyhaven":
			_open_gate()
			_spawn_corwin()
		"":
			_open_gate()
	_refresh_beacon()

func _process(delta: float) -> void:
	if world == null or world.player == null or NetSession.is_client():
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	if Game.quest_state(Q) == "inactive" and Game.flags.get("act2a_done", false):
		Game.start_quest(Q)
		world.ui.notify("Act II: Over the Hollow Peaks - follow the Legion milestones from the marsh to the waystation.", Color(0.6, 0.8, 1.0))
		_on_step()
	var s := step_id()
	var pp := world.player.global_position
	if s == "stonemaw" and pp.distance_to(hpass) < 140.0 and (boss == null or not is_instance_valid(boss) or boss.dead):
		_spawn_boss()
	elif (s == "greyhaven" or Game.quest_state(Q) == "done") and pp.distance_to(gate) < 140.0:
		_open_gate()
		_spawn_corwin()
	_refresh_beacon()

func _refresh_beacon() -> void:
	if beacon == null:
		return
	var at := Vector3.INF
	match step_id():
		"waystation":
			at = waystation
		"stonemaw":
			at = hpass
		"sealstone":
			at = stone
		"greyhaven":
			at = gate
	beacon.visible = at != Vector3.INF and not Layout.in_interior(world.player.global_position)
	if beacon.visible:
		beacon.global_position = at

# ------------------------------------------------------------------ steps
func on_waystation() -> void:
	if step_id() == "waystation":
		advance("waystation")
		world.ui.open_lore("A note pinned under a stone", "[i]Courier -\n\nThe road climbs from here. Two days to the Hollow Pass, if the weather holds. Something big has been living up there since the seals went soft - the shepherds call it Stonemaw, and they say arrows bounce off it. Fire does not. Keep to the milestones.\n\nPast the pass the Ninth left a seal stone across the road. My seal will wake it. Greyhaven is beyond. I'll be at the gate.\n\n- C.[/i]\n\n[color=#a8c8ff]Climb to the Hollow Pass and clear it.[/color]")
	else:
		Game.notify.emit("A cold Legion hearth. The road runs on into the peaks.", Color(0.8, 0.85, 0.95))

func _spawn_boss() -> void:
	if boss and is_instance_valid(boss) and not boss.dead:
		return
	boss = world.make_enemy("stonemaw", hpass, "act2b_stonemaw")
	boss.set_meta("act2b", true)
	boss.territory = hpass
	boss.territory_r = 40.0
	bats = bats.filter(func(b): return is_instance_valid(b) and not (b as Actor).dead)
	for i in maxi(3 - bats.size(), 0):
		var a := i * TAU / 3.0
		var e := world.make_enemy("giant_bat", hpass + Vector3(cos(a) * 8.0, 0, sin(a) * 8.0), "act2b_bats")
		e.territory = hpass
		e.territory_r = 40.0
		bats.append(e)

func on_actor_died(a: Actor) -> void:
	if a.enemy_type == "stonemaw" and step_id() == "stonemaw":
		advance("stonemaw")
		world.ui.notify("Stonemaw crumbles into the scree. The Hollow Pass is open; the road runs on to a stone across the way.", Color(0.65, 0.8, 1.0))

func on_stone() -> void:
	var s := step_id()
	if s == "sealstone":
		if Game.count_item("warden_seal") == 0:
			world.ui.open_lore("The Seck seal stone", "A pillar of grey stone carved with the Ninth's sigil, set square across the old road. There is a hollow in its face the size of a signet.\n\n[color=#ffb070]You need Warden Corwin's seal to wake it.[/color]")
			return
		advance("sealstone")
		world.ui.open_lore("The Seck seal stone", "You press Corwin's seal into the hollow. The sigil drinks the light around it, then gives it back blue. Somewhere ahead, iron groans as a gate is drawn up.\n\n[color=#a8c8ff]The way to Greyhaven is open.[/color]")
	elif s == "" or s == "greyhaven":
		Game.notify.emit("The seal stone hums, blue and steady.", Color(0.6, 0.8, 1.0))
	else:
		Game.notify.emit("A carved stone pillar, dark and cold. Clear the pass first.", Color(0.8, 0.85, 0.95))
	if stone_glow and Game.quest_progress(Q, "sealstone") > 0:
		stone_glow.light_energy = 2.2

func _open_gate() -> void:
	if stone_glow and Game.quest_progress(Q, "sealstone") > 0:
		stone_glow.light_energy = 2.2
	if gate_bars and is_instance_valid(gate_bars) and Game.quest_progress(Q, "sealstone") > 0 and gate_bars.has_meta("open") == false:
		gate_bars.set_meta("open", true)
		var tw := gate_bars.create_tween()
		tw.tween_property(gate_bars, "position:y", gate_bars.position.y + 4.5, 2.5)

func _spawn_corwin() -> void:
	if corwin and is_instance_valid(corwin):
		return
	var dir := gate - hpass
	dir.y = 0
	var at := gate - dir.normalized() * 3.0
	corwin = world._npc("Warden Corwin", "human:warden", at - Vector3(world.ox, 0, world.oz), atan2(-dir.x, -dir.z), ["Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Knife", "Throwable"], 0.0)
	corwin.set_meta("talk", "gate_corwin")

func talk_corwin(npc: Actor) -> void:
	var ui = world.ui
	if step_id() == "greyhaven":
		ui.open_dialog(npc.display_name, "You came over the peaks. And Stonemaw? ...Gone. The shepherds will sing about you, which is worse than it sounds.\n\nThis is Greyhaven's outer gate. The city's beyond - what's left of the Circle, the monastery, the Chamber of Stars underneath. They'll want to see the shard. I'd rather they saw you first.",
			[["Then take me in.", func():
				ui.close_dialog()
				Game.set_progress(Q, "greyhaven", 1)
				Game.flags["act2b_done"] = true
				_refresh_beacon()
				ui.notify("ACT II, PART TWO COMPLETE - You stand at the gates of Greyhaven. The city itself comes in a future update.", Color(1.0, 0.85, 0.5))]])
	else:
		ui.open_dialog(npc.display_name, "Greyhaven's gate-wardens are counting heads. Give them a day, and keep the shard close. Corwin's patrols are posted on the Hearthvale board if you want work while you wait.", [["I'll be back.", func(): ui.close_dialog()]])

func talk_ilse(npc: Actor, other: Callable) -> bool:
	var s := step_id()
	if s == "":
		return false
	var hint: String = {
		"waystation": "Corwin's gone ahead over the Hollow Peaks. Follow the Legion milestones out of the marsh - there's an old waystation at the foot of the climb.",
		"stonemaw": "The shepherds talk about something in the Hollow Pass. Stonemaw. Bring fire, and bring friends.",
		"sealstone": "A seal stone across the road? The Ninth built those to keep things in. Or out. Corwin's seal should wake it.",
		"greyhaven": "Greyhaven. I never thought I'd hear that the road was open again. Go - Corwin will be waiting at the gate.",
	}.get(s, "")
	world.ui.open_dialog(npc.display_name, hint, [["I'll see to it.", func(): world.ui.close_dialog()], ["Other matters...", func(): other.call()]])
	return true
