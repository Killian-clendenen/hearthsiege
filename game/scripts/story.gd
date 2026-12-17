class_name Story
extends Node
## v0.13 "A Tale of Vael": the main questline (Act I: The Fraying Seals), the readable lore books
## and signposts, the Circle envoy, the cold voice in dreams, and catching up older saves.
##
## Act I steps run in order (Game "act1" objectives): the missing sheep -> the Seck-tainted beasts
## -> the Circle courier on the old eastern road -> the Seck-raised dead in Greyholm Catacombs ->
## the Shard of the Binding -> Malyth in the Underhalls -> back to Lady Ilse Vey.

const Q := "act1"
const STEPS := ["sheep", "tainted", "messenger", "thralls", "shard", "malyth", "report"]
const TAINT_PACK := ["tainted_wolf", "tainted_boar", "tainted_wolf", "tainted_boar"]

var world: World
var spots := {}            # "pasture", "messenger", "shard" -> Vector3
var books := {}            # id -> LoreBook
var remains: Node3D
var courier: Node3D
var beacon: Node3D
var tainted: Array = []
var shard_drop: LootDrop
var _t := 0.0
var _restored := false

# ================================================================== build
func build() -> void:
	spots["pasture"] = _land_spot(Layout.VILLAGE + Vector3(10, 0, 80), 30.0)
	var port: Dictionary = Layout.poi("port")
	var east: Vector3 = port["pos"] if not port.is_empty() else Layout.VILLAGE + Vector3(300, 0, 0)
	spots["messenger"] = _land_spot(_road_near(Layout.VILLAGE.lerp(east, 0.42)), 20.0)
	var cem: Dictionary = Layout.poi("lm_cemetery")
	spots["shard"] = _land_spot((cem["pos"] if not cem.is_empty() else Layout.VILLAGE + Vector3(0, 0, -120)) + Vector3(-4, 0, 7), 10.0)
	_build_remains()
	_build_courier()
	_build_books()
	_build_signs()
	_build_beacon()
	_spawn_envoy()

## A dry, open spot near `p` (spirals outwards).
func _land_spot(p: Vector3, max_r: float) -> Vector3:
	var r := 0.0
	while r <= max_r:
		for k in 12:
			var a := k * TAU / 12.0
			var q := p + Vector3(cos(a) * r, 0, sin(a) * r)
			if Layout.water_depth(q.x, q.z) < -0.4 and not Layout.in_dungeon(q.x, q.z, 1.0) and not Sea.in_island_area(q):
				return Vector3(q.x, world.terrain.height_at(q.x, q.z), q.z)
			if r == 0.0:
				break
		r += 3.0
	return Vector3(p.x, world.terrain.height_at(p.x, p.z), p.z)

## The point on the nearest road (within 40 m), so the courier lies by the old eastern road.
func _road_near(p: Vector3) -> Vector3:
	var best := p
	var bd := Layout.road_dist(p.x, p.z)
	for r in [6.0, 12.0, 20.0, 30.0, 40.0]:
		for k in 16:
			var a := k * TAU / 16.0
			var q := p + Vector3(cos(a) * r, 0, sin(a) * r)
			var d := Layout.road_dist(q.x, q.z)
			if d < bd:
				bd = d
				best = q
	# lie beside the road, not on it
	return best + Vector3(2.5, 0, 0)

func _clear_around(p: Vector3, r: float) -> void:
	world.clear_resources(Rect2(p.x - r, p.z - r, r * 2, r * 2))
	if world.veg:
		world.veg.bare_spots.append([Vector2(p.x, p.z), minf(r, 3.5)])

func _prop(dir: String, name_: String, p: Vector3, yaw := 0.0, sc := 1.0, parent: Node3D = null) -> Node3D:
	var m := Assets.model(dir, name_)
	(parent if parent else world).add_child(m)
	m.global_position = p
	m.rotation.y = yaw
	m.scale = Vector3.ONE * sc
	return m

func _build_remains() -> void:
	var p: Vector3 = spots["pasture"]
	_clear_around(p, 6.0)
	remains = Interact.new()
	remains.name = "SheepRemains"
	remains.label = "Torn fleece and tracks"
	remains.reach = 3.5
	remains.on_use = func(_by): on_remains()
	world.add_child(remains)
	remains.global_position = p
	_prop("dungeon", "rubble_half", p + Vector3(0.6, 0, 0.3), 0.4, 0.35)
	_prop("hex", "sack", p + Vector3(-0.7, 0, -0.2), 1.2, 2.2)
	_prop("nature", "fence", p + Vector3(0, 0, -3.0), 0.1, 1.0)
	var stain := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.4, 2.0)
	stain.mesh = pm
	stain.material_override = Assets.flat(Color(0.32, 0.18, 0.4), 0.9)
	remains.add_child(stain)
	stain.position.y = 0.04

func _build_courier() -> void:
	var p: Vector3 = spots["messenger"]
	_clear_around(p, 5.0)
	courier = Interact.new()
	courier.name = "CircleCourier"
	courier.label = "A courier in Circle grey"
	courier.reach = 3.5
	courier.on_use = func(_by): on_courier()
	world.add_child(courier)
	courier.global_position = p
	var body := Assets.inst("human:pilgrim")
	body.scale = Vector3.ONE * Humans.scale_of("pilgrim")
	courier.add_child(body)
	body.rotation = Vector3(0, 0.6, 0)
	# v0.13.1: lie him down with the last frame of a death clip (not a rigid, rotated T-pose)
	var posed := false
	var aps := body.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0:
		var ap := aps[0] as AnimationPlayer
		var pick := ""
		for want in ["Death01", "Death_A", "Death", "Lie_Pose", "Lie_Idle"]:
			for n in ap.get_animation_list():
				if String(n) == want or String(n).ends_with("|" + want):
					pick = n
					break
			if pick != "":
				break
		if pick != "":
			ap.get_animation(pick).loop_mode = Animation.LOOP_NONE
			ap.play(pick)
			ap.seek(ap.get_animation(pick).length, true)
			ap.pause()
			posed = true
			courier.set_meta("pose", pick)
	if not posed:
		body.rotation = Vector3(-PI * 0.5, 0.6, 0)
		body.position = Vector3(0, 0.22, 0)
	Assets.tint(body, Color(0.62, 0.62, 0.66))
	_prop("weapons", "staff", p + Vector3(1.1, 0.08, 0.6), 0.9, 0.9).rotation.z = PI * 0.5
	_prop("hex", "sack", p + Vector3(-0.9, 0, 0.8), 0.3, 1.8)

func _build_books() -> void:
	for id in Lore.BOOKS:
		var w: Array = Lore.BOOKS[id]["where"]
		var at := Vector3.INF
		match String(w[0]):
			"story":
				continue
			"village":
				at = Layout.VILLAGE + (w[1] as Vector3)
			"messenger":
				at = spots["messenger"] + (w[1] as Vector3)
			_:
				var q: Dictionary = Layout.poi(String(w[0]))
				if q.is_empty() and String(w[0]) == "crypt":
					q = {"pos": Layout.crypt_outside()}
				if q.is_empty():
					continue
				at = (q["pos"] as Vector3) + (w[1] as Vector3)
		if String(w[0]) != "village":
			at = _land_spot(at, 12.0)
			_clear_around(at, 2.5)
		else:
			at.y = world.terrain.height_at(at.x, at.z)
			if world.veg:
				world.veg.bare_spots.append([Vector2(at.x, at.z), 1.6])
		var b := LoreBook.new()
		b.name = "Lore_" + id
		b.book_id = id
		b.story = self
		world.add_child(b)
		b.global_position = at
		b.rotation.y = atan2(Layout.VILLAGE.x - at.x, Layout.VILLAGE.z - at.z) if String(w[0]) == "village" else 0.0
		b.dress()
		books[id] = b

func _build_signs() -> void:
	# signposts at the village gates naming the wider kingdom (all off the map)
	var texts := ["NORTH ROAD\nIronhold, the capital\n~ nine days west", "WEST ROAD\nIRONHOLD\nby the river valleys", "OLD EAST ROAD\nGreyhaven & the\nHollow Peaks"]
	for i in mini(Layout.GATES.size(), texts.size()):
		var g: Array = Layout.GATES[i]
		var o: Vector2 = g[1]
		var side := Vector2(-o.y, o.x).normalized() * 4.0
		var x := o.x + side.x
		var z := o.y + side.y
		var save_ox := world.ox
		var save_oz := world.oz
		world.ox = Layout.VILLAGE.x
		world.oz = Layout.VILLAGE.z
		world._sign(x, z, texts[i], atan2(o.x, o.y))
		world.ox = save_ox
		world.oz = save_oz

func _build_beacon() -> void:
	beacon = Node3D.new()
	beacon.name = "StoryBeacon"
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.2
	cm.bottom_radius = 0.4
	cm.height = 12.0
	beam.mesh = cm
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.7, 0.55, 1.0, 0.3)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = bm
	beam.position.y = 6.0
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beacon.add_child(beam)
	beacon.visible = false
	world.add_child(beacon)

func _spawn_envoy() -> void:
	var at := Vector3(-23.5, 0, 2.5)
	var e: Actor = world._npc("Envoy Sera Ashdown", "human:envoy", at, PI * 0.35, ["Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Knife", "Throwable"], 0.0)
	e.set_meta("talk", "envoy")
	world.npcs["envoy"] = e

# ================================================================== state
func step() -> int:
	if Game.quest_state(Q) != "active":
		return -1
	var defs: Array = Game.QUEST_DEFS[Q]["objectives"]
	for i in defs.size():
		if not Game.objective_done(Q, defs[i]):
			return i
	return defs.size()

func step_id() -> String:
	var s := step()
	return STEPS[s] if s >= 0 and s < STEPS.size() else ""

## Sets a step's progress, but only while it is the current step (steps run in order).
func advance(key: String, value: int) -> void:
	if step_id() != key:
		return
	Game.set_progress(Q, key, value)
	_on_step_changed()

func _need(key: String) -> int:
	for o in Game.QUEST_DEFS[Q]["objectives"]:
		if o[0] == key:
			return int(o[2])
	return 1

## Marks every step before `upto` as done (older saves that already did that part of the story).
func _catch_up(upto: int, why: String) -> void:
	var n := 0
	for i in mini(upto, STEPS.size() - 1):
		var k: String = STEPS[i]
		if Game.quest_progress(Q, k) < _need(k):
			Game.quests[Q]["progress"][k] = _need(k)
			n += 1
	if n > 0:
		Game.quest_changed.emit()
		Game.notify.emit("The Fraying Seals: %s (%d steps already behind you)." % [why, n], Color(0.8, 0.7, 1.0))

## Starts Act I once the hero has met Lady Vey, and catches older saves up.
func restore() -> void:
	if NetSession.is_client():
		return
	if Game.quest_state(Q) == "inactive" and _should_start():
		Game.start_quest(Q)
		Game.notify.emit("Lady Ilse Vey has one more worry: Farmer Oswin's sheep keep vanishing from the south pasture.", Color(0.85, 0.8, 1.0))
	if Game.quest_state(Q) != "active":
		_refresh_beacon()
		return
	if Game.flags.get("archmage_dead", false):
		_catch_up(6, "Malyth is already dead")
	elif Game.flags.get("unlock_deep_catacombs", false) or Game.flags.get("visited_underhalls", false) or Game.flags.get("cleared_int_catacombs", false):
		_catch_up(4, "you have already been through Greyholm")
	if step_id() == "shard" and Game.count_item("binding_shard") > 0:
		Game.set_progress(Q, "shard", 1)
	_on_step_changed()

func _should_start() -> bool:
	if Tutorial.active():
		return false
	return Game.quest_state("goblins") != "inactive" or Game.quest_state("hearth") != "inactive"

func _on_step_changed() -> void:
	match step_id():
		"tainted":
			_spawn_tainted()
		"shard":
			if Game.count_item("binding_shard") > 0:
				Game.set_progress(Q, "shard", 1)
				_on_step_changed()
				return
			if shard_drop == null or not is_instance_valid(shard_drop):
				if not (Layout.in_interior(world.player.global_position) and world.landmarks.inside == "catacombs"):
					_drop_shard(spots["shard"], false)
		"malyth":
			if Game.flags.get("archmage_dead", false):
				Game.set_progress(Q, "malyth", 1)
	_refresh_beacon()

func _process(delta: float) -> void:
	if world == null or world.player == null or NetSession.is_client():
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	if not _restored or (Game.quest_state(Q) == "inactive" and _should_start()):
		if not _restored:
			_unblock_books()
		_restored = true
		restore()
	if step_id() == "tainted":
		_prune_tainted()
		if tainted.size() < _need("tainted") - Game.quest_progress(Q, "tainted") and world.player.global_position.distance_to(spots["pasture"]) > 70.0:
			_spawn_tainted()   # beasts lost to streaming come back while you're away
	_refresh_beacon()
	_banter_tick()

## Moves any reading table that ended up inside a building, wall or rock to free ground nearby
## (run once the physics world exists, on the first tick).
func _blocked(at: Vector3, self_body: CollisionObject3D) -> bool:
	for lot in world.build.lots:
		if lot.contains_xz(at, 1.0):
			return true   # inside (or against) a house
	var space := world.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.8, 1.4, 1.8)
	q.shape = bs
	q.transform = Transform3D(Basis(), at + Vector3.UP * 0.95)
	q.collision_mask = 1
	if self_body:
		q.exclude = [self_body.get_rid()]
	for h in space.intersect_shape(q, 8):
		var c = h["collider"]
		if c is Actor or c == world.terrain or (c is Node and world.terrain and world.terrain.is_ancestor_of(c)):
			continue
		return true
	return false

func _unblock_books() -> void:
	for id in books:
		var b: LoreBook = books[id]
		if not is_instance_valid(b) or not _blocked(b.global_position, b):
			continue
		var done := false
		var r := 2.0
		while r <= 12.0 and not done:
			for k in 12:
				var a := k * TAU / 12.0
				var q := b.global_position + Vector3(cos(a) * r, 0, sin(a) * r)
				if Layout.water_depth(q.x, q.z) >= -0.4 or Layout.in_dungeon(q.x, q.z, 1.0):
					continue
				q.y = world.terrain.height_at(q.x, q.z)
				if not _blocked(q, b):
					b.global_position = q
					if world.veg:
						world.veg.bare_spots.append([Vector2(q.x, q.z), 2.0])
					done = true
					break
			r += 1.5

# ================================================================== companion banter
const BANTER := {
	"Bryn": ["Da says the flock went quiet a week before the first sheep vanished. Sheep are never quiet.",
		"If the Seck come back, I'm hitting them with the shield first. Seems polite.",
		"Lady Ilse paid Da's tithe out of her own purse last winter. Don't tell her I told you.",
		"Eira Vey had a pitchfork. I've got an axe. That's progress, isn't it?"],
	"Elara": ["The Circle taught us the seals were a formality. You don't mend a formality every year.",
		"Greyhaven's library has a whole floor no apprentice may enter. I used to wonder what was on it. I'm starting to guess.",
		"Fire works on Seck thralls. I checked. Academically.",
		"Magister Vale wanted to end the Seck, not mend the wards. They called him reckless. I called him right. That's why I'm out here."],
	"Garran": ["Fort Varn had eighty men when I joined. Twelve when Ironhold disbanded us. None now, unless you count the bones.",
		"The Hollow Peaks in winter... you don't cross them. You survive them, and then you're on the other side.",
		"Ironhold calls the Legion traitors for not taking the throne, and traitors for thinking about it. Can't win with kings.",
		"Smell that? Wet stone and cold iron. Same as Greyholm. Same as every place the Seck ever touched."],
	"Snikket": ["Meisters in Stoneford tax breathing. Snikket admires this. Snikket also hates this.",
		"Treaty says goblins and men are neighbours. Neighbours still lock their doors, yes?",
		"That purple glow? Bad. Very bad. Snikket does not buy purple things.",
		"Grub's clan never signed the Pact. Grub never signed anything. Grub cannot write."],
}
var _banter_t := 150.0

## A companion in the party says something now and then while nothing is trying to kill you.
func banter_line() -> Array:
	var who := []
	for c in world.companions:
		var a := c as Actor
		if is_instance_valid(a) and not a.dead and not a.waiting and BANTER.has(a.display_name):
			who.append(a.display_name)
	if who.is_empty():
		return []
	var n: String = who[randi() % who.size()]
	var lines: Array = BANTER[n]
	return [n, lines[randi() % lines.size()]]

func _banter_tick() -> void:
	_banter_t -= 0.5
	if _banter_t > 0.0 or world.time_frozen or Game.test_mode:
		return
	_banter_t = randf_range(110.0, 200.0)
	if world.ui == null or world.ui.is_blocking() or world.player.dead:
		return
	for c in world.companions:
		if is_instance_valid(c) and (c as Actor).target != null:
			return   # not mid-fight
	if world.player.target != null:
		return
	var b := banter_line()
	if b.is_empty():
		return
	world.ui.notify("%s: \"%s\"" % [b[0], b[1]], Color(0.85, 0.92, 1.0))

func _refresh_beacon() -> void:
	if beacon == null:
		return
	var at := Vector3.INF
	match step_id():
		"sheep":
			at = spots["pasture"]
		"tainted":
			for t in tainted:
				if is_instance_valid(t) and not (t as Actor).dead:
					at = (t as Actor).global_position
					break
		"messenger":
			at = spots["messenger"]
		"shard":
			if shard_drop and is_instance_valid(shard_drop):
				at = shard_drop.global_position
		"thralls":
			var c: Dictionary = Layout.poi("lm_cemetery")
			if not c.is_empty() and not Layout.in_interior(world.player.global_position):
				at = c["pos"]
		"report":
			if world.npcs.has("elder"):
				at = world.npcs["elder"].global_position
	beacon.visible = at != Vector3.INF and not Layout.in_interior(world.player.global_position)
	if beacon.visible:
		beacon.global_position = at

# ================================================================== steps
func on_remains() -> void:
	if step_id() == "sheep":
		advance("sheep", 1)
		world.ui.open_dialog("Torn fleece", "Tufts of fleece, and no blood at all. The grass where the sheep lay is withered grey in a ring, as if frost had touched it in summer. The tracks are wolf - but they press too deep, and they glow faintly violet where they cross the mud.\n\nSomething snarls in the trees. More than wolves.",
			[["Draw your weapon.", func(): world.ui.close_dialog()]])
	else:
		Game.notify.emit("Withered grass in a grey ring. Nothing more to learn here.", Color(0.8, 0.75, 0.9))

func _spawn_tainted() -> void:
	_prune_tainted()
	var left := _need("tainted") - Game.quest_progress(Q, "tainted")
	if left <= 0 or tainted.size() >= left:
		return
	var c: Vector3 = spots["pasture"]
	for i in left - tainted.size():
		var a := TAU * i / 4.0 + 0.7
		var p := c + Vector3(cos(a) * 12.0, 0, sin(a) * 12.0)
		var e := world.make_enemy(TAINT_PACK[i % TAINT_PACK.size()], p, "seck_taint")
		e.set_meta("story", true)
		e.territory = c
		e.territory_r = 40.0
		tainted.append(e)

func _prune_tainted() -> void:
	tainted = tainted.filter(func(t): return is_instance_valid(t) and not (t as Actor).dead)

func on_actor_died(a: Actor) -> void:
	if a.enemy_type.begins_with("tainted_") and step_id() == "tainted":
		advance("tainted", Game.quest_progress(Q, "tainted") + 1)
		if step_id() == "messenger":
			world.ui.notify("The last tainted beast falls. Its blood smokes violet. Lady Vey will want to hear of this - and the Circle courier she was expecting never arrived.", Color(0.85, 0.75, 1.0))
	elif step_id() == "thralls" and a.group_id.begins_with("int_catacombs"):
		advance("thralls", Game.quest_progress(Q, "thralls") + 1)
		if step_id() == "shard":
			_drop_shard(a.global_position, true)
	elif a.enemy_type == "dark_elf_archmage" and step_id() == "malyth":
		advance("malyth", 1)
		world.ui.notify("Malyth falls. The shard in your pack goes quiet - and somewhere far below, something notices.", Color(0.85, 0.7, 1.0))

func on_courier() -> void:
	if step_id() == "messenger":
		Game.add_item(Game.make_item("circle_letter", 0))
		Lore.mark_found("letter")
		Lore.mark_found("warden")
		advance("messenger", 1)
		world.ui.open_lore(Lore.BOOKS["letter"]["title"], "A courier in the grey of the Circle, a week dead by the road, untouched by crows. His satchel still holds a sealed letter.\n\n" + Lore.BOOKS["letter"]["text"] + "\n\n[color=#c8b8ff]Greyholm. Lady Vey said the old graves there have been restless.[/color]")
	else:
		Game.notify.emit("The courier lies where he fell. You leave him in peace.", Color(0.8, 0.8, 0.85))

func _drop_shard(at: Vector3, inside: bool) -> void:
	if shard_drop and is_instance_valid(shard_drop):
		return
	shard_drop = world.drop_item(at + Vector3(0.6, 0, 0.6), Game.make_item("binding_shard", 0))
	if inside:
		world.ui.notify("As the last of the dead falls, something rolls from its ribs: a shard of grey glass, humming.", Color(0.8, 0.85, 1.0))
	else:
		world.ui.notify("Something glints among the old graves of Greyholm Cemetery.", Color(0.8, 0.85, 1.0))
	_refresh_beacon()

func on_item(base: String) -> void:
	match base:
		"binding_shard":
			if step_id() == "shard":
				Game.set_progress(Q, "shard", 1)
				Game.flags["unlock_deep_catacombs"] = true
				world.ui.notify("The Shard of the Binding. Below Greyholm, the rusted gate to the Underhalls groans open in answer.", Color(0.8, 0.85, 1.0))
				_on_step_changed()
		"circle_letter":
			Lore.mark_found("letter")

## Dreams while the seals fray (sleeping through the night).
func dream() -> String:
	if Game.quest_state(Q) == "inactive":
		return ""
	var i := int(Game.flags.get("dream_i", 0))
	Game.flags["dream_i"] = i + 1
	var line: String = Lore.DREAMS[i % Lore.DREAMS.size()]
	Game.notify.emit(line, Color(0.72, 0.62, 1.0))
	return line

# ================================================================== people
## Lady Vey's part in the story. Returns true when she had something to say about it.
func talk_ilse(npc: Actor, other: Callable) -> bool:
	var ui = world.ui
	var s := step_id()
	if s == "":
		return (world.act2 != null and world.act2.talk_ilse(npc, other)) or (world.act2b != null and world.act2b.talk_ilse(npc, other))
	if s == "report":
		_ending(npc)
		return true
	var hint: String = {
		"sheep": "Oswin swears it isn't wolves - nothing wolf-shaped leaves no blood. Would you walk the south pasture for me? Past the south gate; you'll see where the grass has gone grey.",
		"tainted": "Tainted beasts, on Vey land. My grandmother's grandmother would have known what to do. I have a pitchfork and a tithe I can't pay. Kill them before they reach the flocks.",
		"messenger": "The Circle promised me a courier a week ago. He'd have come by the old eastern road. If he never arrived... find out why.",
		"thralls": "Greyholm. Of course it's Greyholm. Hessa's people have buried their dead there for generations and never once asked what the old vaults were for. Go carefully.",
		"shard": "A shard? Bring it here when you have it. No - keep it on you. I don't want it in the house.",
		"malyth": "The gate under Greyholm is open. Whatever is down there has a name, by the sound of it. End it, and come home.",
	}.get(s, "")
	ui.open_dialog(npc.display_name, hint, [["I'll see to it.", func(): ui.close_dialog()],
		["Tell me about the Vey.", func(): ui.open_dialog(npc.display_name, "Eira Vey was a farm girl with a pitchfork who walked out of the Chamber of Stars when better soldiers didn't. They made her a lady for it. Two hundred years later the title is mostly debts, a seal ring and a hall with a leaking roof - and everyone in the Reach still expects a Vey to know what to do. I'm a farmer, friend. I'd like to stay one.", [["Fair enough.", func(): ui.close_dialog()]])],
		["Other matters...", func(): other.call()]])
	return true

func _ending(npc: Actor) -> void:
	var ui = world.ui
	var pages := [
		"You found it. Show me. ...It's cold. Like holding a winter morning. And it's humming - can you hear that?\n\nSo the stories were true, all of them. Seck under Greyholm, the seals going soft, my family's old lock rusting through while we argued about tithes.",
		"Envoy Ashdown says the Circle is split down the middle. Half of them want to patch the wards and pray. The other half want to hunt down every binding artifact the Legion scattered after the war and end the Seck for good - whatever that costs.\n\nThis shard is one of those artifacts. Both halves will want it.",
		"It has to go to Greyhaven, to the Chamber of Stars - to wardens who can tell us which of them is right. Over the Hollow Peaks, on the old east road, in winter. Ironhold won't send a single soldier.\n\nI'm not a legend. I don't want to be one. But I'd rather it was us carrying this than anyone the Meisters would sell it to.",
	]
	_ending_page(npc, pages, 0)

func _ending_page(npc: Actor, pages: Array, i: int) -> void:
	var ui = world.ui
	if i < pages.size() - 1:
		ui.open_dialog(npc.display_name, pages[i], [["Go on.", func(): _ending_page(npc, pages, i + 1)]])
		return
	ui.open_dialog(npc.display_name, pages[i], [["Then we'll carry it together.", func():
		ui.close_dialog()
		Game.set_progress(Q, "report", 1)
		Game.flags["act1_done"] = true
		_refresh_beacon()
		ui.notify("ACT I COMPLETE - The Fraying Seals. Act II, the road to Greyhaven, begins.", Color(1.0, 0.85, 0.5))]])

func talk_envoy(npc: Actor) -> void:
	var ui = world.ui
	var s := step_id()
	var txt := "Sera Ashdown, envoy of the Circle of the Ashen Staff. I came west looking for one of our couriers. He was carrying a letter for Lady Vey and never reached her. The roads east of here have been... unkind, lately."
	if Game.flags.get("act1_done", false):
		txt = "The Circle will tear itself in half over that shard. The wardens at Greyhaven may be the only ones left who remember what the seals are for. Get it there, and keep it out of Stoneford - the Meisters would sell the Chamber of Stars itself if someone offered."
	elif s in ["thralls", "shard", "malyth", "report"]:
		txt = "You read Magister Vale's letter, then. He's one of the ones who wants to find the old binding artifacts and finish the Seck for good. The traditionalists call that heresy. If the dead of Greyholm are guarding something, I'd very much like to know what."
	ui.open_dialog(npc.display_name, txt, [["What is the Circle, exactly?", func(): ui.open_dialog(npc.display_name, "Keepers of the seals, licensers of mages, and lately a room full of old men shouting. After the Seck War we were formed to watch Greyhaven and make sure no one went digging where the Seck dug. Now the seals are leaking and we can't agree whether to mend them or end them. Elara Thorne asked that question out loud, once. We expelled her for it.", [["I see.", func(): ui.close_dialog()]])],
		["Farewell.", func(): ui.close_dialog()]])


# ================================================================== small node types
class Interact extends StaticBody3D:
	var label := ""
	var reach := 3.0
	var on_use: Callable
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
		return label
	func interact_reach() -> float:
		return reach
	func interact(by: Actor) -> void:
		if on_use.is_valid():
			on_use.call(by)

## A lore book on a small reading table, with a candle.
class LoreBook extends StaticBody3D:
	var book_id := ""
	var story: Story
	var glow: OmniLight3D
	func _ready() -> void:
		collision_layer = 8 | 1
		collision_mask = 0
		add_to_group("interactable")
		add_to_group("lore_books")
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.1, 1.0, 0.8)
		cs.shape = bs
		cs.position.y = 0.5
		add_child(cs)
	func dress() -> void:
		var t := Assets.model("furniture", "table_small")   # 1 m cube, top at y = 1
		add_child(t)
		t.scale = Vector3(0.95, 0.85, 0.75)
		var b := Assets.model("furniture", "book_set")      # 0.78 x 0.5 x 0.37, centred
		add_child(b)
		b.position = Vector3(-0.08, 0.85 + 0.25 * 0.6, 0)
		b.scale = Vector3.ONE * 0.6
		var c := Assets.model("dungeon", "candle_lit")      # ~1 m tall
		add_child(c)
		c.position = Vector3(0.34, 0.85, 0.16)
		c.scale = Vector3.ONE * 0.28
		glow = OmniLight3D.new()
		glow.light_color = Color(1.0, 0.75, 0.45)
		glow.light_energy = 0.9
		glow.omni_range = 3.0
		glow.position = Vector3(0.3, 1.2, 0.1)
		add_child(glow)
	func interact_name() -> String:
		return ("Read: " if not Lore.is_found(book_id) else "Read again: ") + String(Lore.BOOKS[book_id]["title"])
	func interact_reach() -> float:
		return 3.0
	func interact(_by: Actor) -> void:
		var first := Lore.mark_found(book_id)
		if Game.world and Game.world.ui:
			Game.world.ui.open_lore(String(Lore.BOOKS[book_id]["title"]), String(Lore.BOOKS[book_id]["text"]))
			if first:
				Game.world.ui.notify("Codex entry added: %s (%d of %d) - Journal (J) > Codex" % [Lore.BOOKS[book_id]["title"], Lore.found().size(), Lore.BOOKS.size()], Color(0.85, 0.8, 1.0))
		Audio.play("bookOpen", -4.0)
