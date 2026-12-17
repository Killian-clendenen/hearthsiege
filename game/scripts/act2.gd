class_name Act2
extends Node
## v0.19 "Act II: The Road to Greyhaven", part one. With the shard in hand, Lady Vey sends you east
## to the wardens of Greyhaven. The old Legion causeway runs through Mirefen Marsh, where the Circle
## warden sent to meet you has gone missing - and the Green Hags have been busy.
##   causeway -> warden Corwin's abandoned camp on the marsh road
##   hags     -> break the coven (three Green Hags)
##   mother   -> Mother Grisel, the Hag Mother
##   corwin   -> free Warden Corwin from the hags' cage
##   report   -> tell Lady Vey the causeway is open (the road over the Hollow Peaks comes next)

const Q := "act2"
const STEPS := ["causeway", "hags", "mother", "corwin", "report"]

var world: World
var coven := Vector3.INF
var camp := Vector3.INF
var camp_node: Node3D
var corwin: Actor
var beacon: Node3D
var hags: Array = []
var mother: Actor
var _t := 0.0

func build() -> void:
	var spots: Array = Layout.marsh_spots(10, 55.0)
	if spots.is_empty():
		# no marsh at this seed (shouldn't happen): use the far east road
		coven = world.ground_point(Layout.VILLAGE + Vector3(160, 0, 120))
	else:
		# the coven sits beside the first marsh spot (the hag spawner keeps its own sisters there)
		coven = spots[0] + Vector3(-14, 0, 10)
		coven.y = world.terrain.height_at(coven.x, coven.z)
	var to_v := (Layout.VILLAGE - coven)
	to_v.y = 0
	camp = coven + to_v.normalized() * 34.0
	camp.y = world.terrain.height_at(camp.x, camp.z)
	_build_camp()
	_build_coven()
	_build_beacon()

func _clear(p: Vector3, r: float) -> void:
	world.clear_resources(Rect2(p.x - r, p.z - r, r * 2, r * 2))

func _prop(dir: String, name_: String, p: Vector3, yaw := 0.0, sc := 1.0) -> Node3D:
	var m := Assets.model(dir, name_)
	world.add_child(m)
	m.global_position = Vector3(p.x, world.terrain.height_at(p.x, p.z), p.z)
	m.rotation.y = yaw
	m.scale = Vector3.ONE * sc
	return m

func _build_camp() -> void:
	_clear(camp, 6.0)
	var ci := Story.Interact.new()
	ci.name = "CorwinCamp"
	ci.label = "An abandoned warden's camp"
	ci.reach = 3.5
	ci.on_use = func(_by): on_camp()
	world.add_child(ci)
	ci.global_position = camp
	camp_node = ci
	_prop("nature", "tent", camp + Vector3(-2.5, 0, -1.5), 0.8, 1.0)
	_prop("nature", "bonfire", camp + Vector3(1.2, 0, 0.4), 0.0, 0.6)
	_prop("hex", "sack", camp + Vector3(-0.6, 0, 1.2), 1.0, 2.0)
	_prop("furniture", "book_set", camp + Vector3(0.0, 0.0, -0.3), 0.4, 0.5)

func _build_coven() -> void:
	_clear(coven, 9.0)
	# a crooked hut of driftwood and reeds, a bubbling cauldron, and a cage
	_prop("hex", "sack", coven + Vector3(2.0, 0, -2.5), 0.3, 2.4)
	var pot := _prop("dungeon", "barrel_small", coven + Vector3(0, 0, 0), 0.0, 1.3)
	var brew := Fx.fire(0.35, true, 2.5)
	brew.position = Vector3(0, 0.02, 0)
	pot.add_child(brew)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.4, 1.0, 0.35)
	glow.light_energy = 1.4
	glow.omni_range = 7.0
	glow.position = Vector3(0, 1.6, 0)
	pot.add_child(glow)
	for i in 6:
		var a := i * TAU / 6.0
		_prop("nature", "rocks_dark" if i % 2 == 0 else "mushrooms", coven + Vector3(cos(a) * 5.5, 0, sin(a) * 5.5), a, 1.0)

func _build_beacon() -> void:
	beacon = Node3D.new()
	beacon.name = "Act2Beacon"
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.2
	cm.bottom_radius = 0.4
	cm.height = 12.0
	beam.mesh = cm
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.5, 1.0, 0.55, 0.3)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = bm
	beam.position.y = 6.0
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

func _need(key: String) -> int:
	for o in Game.QUEST_DEFS[Q]["objectives"]:
		if o[0] == key:
			return int(o[2])
	return 1

func advance(key: String, value: int) -> void:
	if step_id() != key:
		return
	Game.set_progress(Q, key, value)
	_on_step()

func _on_step() -> void:
	match step_id():
		"hags":
			_spawn_hags()
		"mother":
			_spawn_mother()
		"corwin":
			_spawn_corwin()
	_refresh_beacon()

func _process(delta: float) -> void:
	if world == null or world.player == null or NetSession.is_client():
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	if Game.quest_state(Q) == "inactive" and Game.flags.get("act1_done", false):
		Game.start_quest(Q)
		world.ui.notify("Act II: The Road to Greyhaven - Lady Vey would like a word about the journey east.", Color(0.6, 1.0, 0.65))
		_on_step()
	var s := step_id()
	var near := world.player.global_position.distance_to(coven) < 120.0
	if s == "hags" and near:
		hags = hags.filter(func(h): return is_instance_valid(h) and not (h as Actor).dead)
		if hags.size() < _need("hags") - Game.quest_progress(Q, "hags"):
			_spawn_hags()
	elif s == "mother" and near and (mother == null or not is_instance_valid(mother) or mother.dead):
		_spawn_mother()
	elif s in ["corwin", "report"] and (corwin == null or not is_instance_valid(corwin)) and near:
		_spawn_corwin()
	_refresh_beacon()

func _refresh_beacon() -> void:
	if beacon == null:
		return
	var at := Vector3.INF
	match step_id():
		"causeway":
			at = camp
		"hags", "mother":
			at = coven
		"corwin":
			at = corwin.global_position if corwin and is_instance_valid(corwin) else coven
		"report":
			if world.npcs.has("elder"):
				at = world.npcs["elder"].global_position
	beacon.visible = at != Vector3.INF and not Layout.in_interior(world.player.global_position)
	if beacon.visible:
		beacon.global_position = at

# ------------------------------------------------------------------ steps
func on_camp() -> void:
	if step_id() == "causeway":
		advance("causeway", 1)
		world.ui.open_lore("Warden Corwin's daybook", "[i]...third day waiting at the causeway. No sign of the Vey courier. The marsh lights came closer again last night - three of them, and singing. Old Legion orders say: do not answer anything that sings in Mirefen.[/i]\n\n[i]...a woman at the edge of the firelight asked for salt. I gave her some. She smiled with too many teeth. I'm moving the camp at first light.[/i]\n\nThe last page is torn out. Reed-prints lead off into the marsh, and you hear singing, faint and green.\n\n[color=#a8ffb0]The Green Hags have the warden. Break their coven.[/color]")
	else:
		Game.notify.emit("Corwin's cold camp. Nothing more to find.", Color(0.8, 0.9, 0.8))

func _spawn_hags() -> void:
	hags = hags.filter(func(h): return is_instance_valid(h) and not (h as Actor).dead)
	var left := _need("hags") - Game.quest_progress(Q, "hags")
	for i in maxi(left - hags.size(), 0):
		var a := i * TAU / 3.0 + 0.4
		var p := coven + Vector3(cos(a) * 9.0, 0, sin(a) * 9.0)
		var e := world.make_enemy("green_hag", p, "act2_coven")
		e.set_meta("act2", true)
		e.territory = coven
		e.territory_r = 30.0
		hags.append(e)

func _spawn_mother() -> void:
	if mother and is_instance_valid(mother) and not mother.dead:
		return
	mother = world.make_enemy("hag_mother", coven + Vector3(0, 0, -4.0), "act2_mother")
	mother.set_meta("act2", true)
	mother.territory = coven
	mother.territory_r = 35.0
	world.ui.notify("The cauldron boils over. Mother Grisel rises from the reeds.", Color(0.5, 1.0, 0.5))

func _spawn_corwin() -> void:
	if corwin and is_instance_valid(corwin):
		return
	var at := coven + Vector3(5.0, 0, 3.0)
	corwin = world._npc("Warden Corwin", "human:warden", at - Vector3(world.ox, 0, world.oz), PI, ["Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Knife", "Throwable"], 0.0)
	corwin.set_meta("talk", "warden_corwin")
	if step_id() == "corwin":
		corwin.play("sit", 0.0, 1.0, true)

func on_actor_died(a: Actor) -> void:
	if not a.has_meta("act2"):
		if a.enemy_type == "green_hag" and step_id() == "hags" and a.global_position.distance_to(coven) < 60.0:
			advance("hags", Game.quest_progress(Q, "hags") + 1)
		return
	if a.enemy_type == "green_hag" and step_id() == "hags":
		advance("hags", Game.quest_progress(Q, "hags") + 1)
		if step_id() == "mother":
			world.ui.notify("The last of the coven shrieks and sinks into the bog.", Color(0.6, 1.0, 0.6))
	elif a.enemy_type == "hag_mother" and step_id() == "mother":
		advance("mother", 1)
		Game.flags["hag_mother_dead"] = true
		world.ui.notify("Mother Grisel dissolves into green smoke. Somewhere nearby, someone is shouting for help.", Color(0.6, 1.0, 0.6))

func talk_corwin(npc: Actor) -> void:
	var ui = world.ui
	if step_id() == "corwin":
		ui.open_dialog(npc.display_name, "Saints and seals - you're real. They kept me in that cage for a week and fed me reed soup and riddles. Corwin, warden of Greyhaven. I was sent to meet Lady Vey's courier on the causeway... and you're the courier, aren't you? You've got it. I can feel it from here, like cold off a well.",
			[["Lady Vey sent me east with the shard.", func():
				ui.open_dialog(npc.display_name, "Then listen. The causeway is only the first mile. Past the marsh the old road climbs into the Hollow Peaks, and the passes are full of things that came up out of the dark when the seals went soft. The Chamber of Stars is under the monastery. The wardens there will know what that shard is - if there are any wardens left.\n\nTake this. It's my seal; the gate-wardens will let you through on it. I'll go ahead and tell them you're coming.",
					[["We'll meet you at Greyhaven.", func():
						ui.close_dialog()
						if Game.count_item("warden_seal") == 0 and not Game.add_item(Game.make_item("warden_seal", 0)):
							world.drop_item(world.player.global_position + Vector3(0.6, 0, 0.6), Game.make_item("warden_seal", 0))
						advance("corwin", 1)
						npc.play("idle", 0.2)
						ui.notify("Received Warden Corwin's seal. Tell Lady Vey the causeway is open.", Color(0.6, 1.0, 0.65))]])]])
	else:
		ui.open_dialog(npc.display_name, "Rest a moment, then go. Tell Lady Vey the causeway's clear. I'll be on the road to Greyhaven before you are.", [["Safe travels.", func(): ui.close_dialog()]])

func talk_ilse(npc: Actor, other: Callable) -> bool:
	var ui = world.ui
	var s := step_id()
	if s == "":
		return false
	if s == "report":
		ui.open_dialog(npc.display_name, "Grisel? My grandmother used to threaten us with Mother Grisel when we wouldn't eat our greens. And you've drowned her in her own pot. Corwin's alive, the causeway's open... you've made the Reach a little smaller tonight.\n\nRest. Sharpen what needs sharpening. When you go on, you go over the Hollow Peaks - and they're worse than any marsh.",
			[["When the road is ready, so am I.", func():
				ui.close_dialog()
				Game.set_progress(Q, "report", 1)
				Game.flags["act2a_done"] = true
				_refresh_beacon()
				ui.notify("ACT II, PART ONE COMPLETE - The causeway is open. The road over the Hollow Peaks comes in a future update.", Color(1.0, 0.85, 0.5))]])
		return true
	var hint: String = {
		"causeway": "Greyhaven is east, past Mirefen Marsh on the old Legion causeway. The Circle sent a warden, Corwin, to meet the shard there - and nobody's heard from him in a week. Find his camp. And if you hear singing in the marsh, don't sing back.",
		"hags": "Hags. Green Hags, in Mirefen. I thought those were stories to keep children out of the bog. Break the coven before they come looking for the shard.",
		"mother": "If there are hags there's a Hag Mother - every story says so. Finish her and the rest of the marsh will breathe easier.",
		"corwin": "If Corwin's alive, he'll be somewhere near that coven. Bring him out.",
	}.get(s, "")
	ui.open_dialog(npc.display_name, hint, [["I'll see to it.", func(): ui.close_dialog()], ["Other matters...", func(): other.call()]])
	return true
