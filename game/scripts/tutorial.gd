class_name Tutorial
extends Node
## v0.7 onboarding: a guided first-day quest chain that opens one system at a time (talk, move,
## gear, a safe first fight, loot, gathering, building, cooking, a follower, the quest board),
## a world waypoint beacon for the current objective, and one-time contextual tips.
## State lives in Game.flags["tut"] = {"step", "w", "s", "c"} so it saves with the game.

const STEPS := [
	{"id": "talk", "title": "A Warm Welcome", "obj": "Speak with Lady Ilse Vey in the square",
		"hint": ["Talking to people", "Walk up to Lady Ilse Vey and press F (or click her) to talk. People with a gold ! above their head have something for you."]},
	{"id": "move", "title": "Find Your Feet", "obj": "Walk to the village well",
		"hint": ["Moving and the camera", "Move with WASD or click the ground. Q / E (or hold the middle mouse button) turn the camera, the mouse wheel zooms. Space jumps."]},
	{"id": "equip", "title": "Arm Yourself", "obj": "Equip your sword and shield (press I)",
		"hint": ["Your pack", "Press I to open your pack and click the sword and the shield to equip them. Potions go on the hotbar: 1 drinks a health potion."]},
	{"id": "fight", "title": "Trouble at the Gate", "obj": "Drive off the goblin whelp by the south gate",
		"hint": ["Fighting", "Click an enemy to attack it - your hero keeps swinging. Watch your red health globe; press 1 to drink a health potion if it runs low. This one is small: no need to fear it."]},
	{"id": "loot", "title": "Spoils", "obj": "Pick up what the whelp dropped",
		"hint": ["Loot", "Click items on the ground to pick them up (hold Alt to show their names). Gold is collected automatically."]},
	{"id": "gather", "title": "Timber and Stone", "obj": "Gather wood and stone",
		"hint": ["Gathering", "Click a tree to chop wood and a boulder to mine stone. Woodcutting and Mining level up as you work."]},
	{"id": "build", "title": "A Place of Your Own", "obj": "On your plot: a floor, a wall and a door",
		"hint": ["Building", "Stand on your plot and press B. Pick a Stone Foundation and click to place it, then a Doorway on its edge and a Door in the doorway. R rotates, X removes, right-click or B to leave build mode."]},
	{"id": "cook", "title": "Something Warm", "obj": "Cook a meal at the campfire in the square",
		"hint": ["Cooking", "Click a campfire or a fireplace to cook. Meals heal you and give a buff for a few minutes - eat them from your pack before a fight."]},
	{"id": "recruit", "title": "A Shield-Brother", "obj": "Ask Bryn the smith to join you",
		"hint": ["Companions", "Companions follow and fight beside you. Press P to see their gear, G to change formation and T to change how boldly they fight."]},
	{"id": "board", "title": "Work for Hire", "obj": "Take a bounty from the quest board by the well",
		"hint": ["Bounties", "The quest board pays gold and experience for hunting, gathering and clearing dens. J opens your quest log at any time."]},
	{"id": "report", "title": "Ready", "obj": "Report back to Lady Ilse Vey",
		"hint": []},
]

const WHELP_OFF := Vector3(9.0, 0, 50.0)      # just outside the south gate (still inside the safe zone)
const FIRE_OFF := Vector3(-5.5, 0, -3.5)      # the square's campfire
const BRYN_OFF := Vector3(-19.0, 0, 13.5)
const ELARA_OFF := Vector3(11.5, 0, 12.0)

var world: World
var beacon: Node3D
var beacon_label: Label3D
var whelp: Actor = null
var loot_drop: Node3D = null
var fire_lot = null
var _t := 0.0
var _hint_t := 0.0

static func active() -> bool:
	return Game.flags.has("tut") and not bool(Game.flags.get("tut_done", false))

static func step() -> int:
	return int((Game.flags.get("tut", {}) as Dictionary).get("step", -1)) if Game.flags.has("tut") else -1

static func step_id() -> String:
	var s := step()
	return STEPS[s]["id"] if s >= 0 and s < STEPS.size() else ""

func _ready() -> void:
	beacon = Node3D.new()
	beacon.name = "TutorialBeacon"
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.18
	cm.bottom_radius = 0.35
	cm.height = 9.0
	beam.mesh = cm
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(1.0, 0.82, 0.35, 0.28)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.emission_enabled = true
	bm.emission = Color(1.0, 0.75, 0.3)
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = bm
	beam.position.y = 4.5
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beacon.add_child(beam)
	beacon_label = Label3D.new()
	beacon_label.text = "▼"
	beacon_label.font = Game.font("bold")
	beacon_label.font_size = 110
	beacon_label.pixel_size = 0.01
	beacon_label.modulate = Color(1.0, 0.85, 0.35)
	beacon_label.outline_size = 18
	beacon_label.outline_modulate = Color(0.25, 0.12, 0.0)
	beacon_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	beacon_label.no_depth_test = true
	beacon_label.position.y = 3.2
	beacon.add_child(beacon_label)
	beacon.visible = false
	world.add_child(beacon)

# ------------------------------------------------------------------ lifecycle
## Starts the chain from the beginning (called after the arrival greeting).
func begin() -> void:
	Game.flags["tut"] = {"step": 0, "w": Game.wood, "s": Game.stone, "c": int(Game.flags.get("cooked", 0))}
	Game.flags.erase("tut_done")
	_place_waiting_companions()
	_enter_step(0)

## Restores the props a saved, unfinished tutorial needs (after loading a game).
func restore() -> void:
	if not active():
		return
	_place_waiting_companions()
	_enter_step(step(), true)

func skip() -> void:
	if not active():
		return
	Game.flags["tut_done"] = true
	for c in world.companions:
		if (c as Actor).waiting:
			world.recruit(c, true)
	if Game.quest_state("goblins") == "inactive":
		Game.start_quest("goblins")
		Game.start_quest("hearth")
		world.build.update_quest()
	if world.npcs.has("elder"):
		world._clear_marker(world.npcs["elder"])
	if whelp and is_instance_valid(whelp) and not whelp.dead:
		whelp.queue_free()
	beacon.visible = false
	Game.notify.emit("Tutorial skipped. Lady Ilse Vey's quests are in your log (J).", Color(0.9, 0.85, 0.7))
	Game.quest_changed.emit()

func advance(from_id: String) -> void:
	if not active() or step_id() != from_id:
		return
	var s := step() + 1
	Audio.play("ui_select_003", -2.0, 0.0)
	if s >= STEPS.size():
		_finish()
		return
	(Game.flags["tut"] as Dictionary)["step"] = s
	Game.notify.emit("Objective complete!", Color(0.6, 1.0, 0.6))
	_enter_step(s)

func _finish() -> void:
	Game.flags["tut_done"] = true
	beacon.visible = false
	Game.add_gold(25)
	Game.notify.emit("Tutorial complete! The vale is yours to explore. (+25 gold)", Color(1.0, 0.85, 0.4))
	Game.quest_changed.emit()

func _enter_step(s: int, restoring := false) -> void:
	var id: String = STEPS[s]["id"]
	match id:
		"talk":
			if world.npcs.has("elder"):
				world._quest_marker(world.npcs["elder"])
		"fight":
			_spawn_whelp()
		"gather":
			var d: Dictionary = Game.flags["tut"]
			if not restoring:
				d["w"] = Game.wood
				d["s"] = Game.stone
		"build":
			if Game.quest_state("hearth") == "inactive":
				Game.start_quest("hearth")
				world.build.update_quest()
			if not restoring:
				Game.notify.emit("Lady Ilse Vey: \"The empty plot east of the square is yours. Make it a home.\"", Color(0.95, 0.85, 0.65))
		"cook":
			_ensure_fire()
			if not restoring:
				(Game.flags["tut"] as Dictionary)["c"] = int(Game.flags.get("cooked", 0))
				if Game.count_item("raw_meat") < 1:
					Game.add_item(Game.make_item("raw_meat", 0, 2))
					Game.notify.emit("Hunter Wren gives you 2 Raw Meat: \"Cook it at the fire in the square.\"", Color(0.95, 0.85, 0.65))
		"report":
			if world.npcs.has("elder"):
				world._quest_marker(world.npcs["elder"])
	if s >= 7:
		_ensure_fire()
	Game.quest_changed.emit()
	var h: Array = STEPS[s]["hint"]
	if not h.is_empty() and world.ui:
		world.ui.show_hint("tut_" + id, h[0], h[1], true)

# ------------------------------------------------------------------ props
func _spawn_whelp() -> void:
	if whelp and is_instance_valid(whelp) and not whelp.dead:
		return
	var at := _dry(Layout.VILLAGE + WHELP_OFF)
	whelp = world.make_enemy("goblin", at, "tut_whelp", false, PI)
	whelp.display_name = "Goblin Whelp"
	whelp.max_hp = 26.0
	whelp.hp = 26.0
	whelp.dmg_min = 2.0
	whelp.dmg_max = 4.0
	whelp.armor = 0
	whelp.aggro_range = 7.0
	whelp.leash = 30.0
	whelp.ignore_safe = true
	whelp.set_meta("tut_whelp", true)
	if whelp.model:
		whelp.model.scale *= 0.72

func _dry(p: Vector3) -> Vector3:
	for i in 24:
		var a := i * 0.9
		var q := p + Vector3(cos(a), 0, sin(a)) * (i * 0.8)
		if Layout.height(q.x, q.z) > Layout.WATER_Y + 0.4 and Layout.road_dist(q.x, q.z) < 14.0:
			return world.ground_point(q)
	return world.ground_point(p)

func _ensure_fire() -> void:
	if fire_lot != null:
		return
	var corner := world.ground_point(Layout.VILLAGE + FIRE_OFF - Vector3(2, 0, 2))
	fire_lot = world.build.add_lot("tut_fire", corner, 1, 1, false)
	var fp := world.ground_point(Layout.VILLAGE + FIRE_OFF)
	world.build.spawn(fire_lot, "campfire", {"pos": fp - corner, "yaw": 0.0})

func fire_pos() -> Vector3:
	return world.ground_point(Layout.VILLAGE + FIRE_OFF)

func _place_waiting_companions() -> void:
	for c in world.companions:
		var a := c as Actor
		var key := "wait_" + a.display_name
		if Game.flags.has("tut") and not Game.flags.has(key):
			Game.flags[key] = true
		if bool(Game.flags.get(key, false)):
			var off := BRYN_OFF if a.display_name == "Bryn" else ELARA_OFF
			world.set_waiting(a, world.ground_point(Layout.VILLAGE + off), PI * 0.5 if a.display_name == "Bryn" else -PI * 0.6)

## Called by World when a whelp-tagged actor dies: guarantees a piece of starter gear.
func on_whelp_died(a: Actor) -> void:
	var it := Game.make_item("leather", 0)
	loot_drop = world.drop_item(a.global_position + Vector3(0.6, 0, 0.4), it)
	loot_drop.set_meta("tut_loot", true)
	advance("fight")

# ------------------------------------------------------------------ per-frame
func _process(delta: float) -> void:
	_t += delta
	if world == null or world.player == null:
		return
	_tick_hints(delta)
	if not active():
		if beacon.visible:
			beacon.visible = false
		return
	var tgt = target_pos()
	# the beacon guides from afar; up close (or once the fight is on) it would only be in the way
	beacon.visible = tgt != null and (Layout.v2(world.player.global_position).distance_to(Layout.v2(tgt)) > 7.0 or step_id() in ["talk", "report", "recruit"]) \
		and not (step_id() == "fight" and whelp and is_instance_valid(whelp) and whelp.target != null)
	if tgt != null:
		beacon.global_position = tgt
		beacon_label.position.y = 3.2 + sin(_t * 3.0) * 0.25
	check()

## The current objective's world position (null when there is no single spot).
func target_pos():
	match step_id():
		"talk", "report":
			return world.npcs["elder"].global_position if world.npcs.has("elder") else null
		"move":
			return world.ground_point(Layout.VILLAGE)
		"fight":
			return whelp.global_position if whelp and is_instance_valid(whelp) and not whelp.dead else null
		"loot":
			return loot_drop.global_position if loot_drop and is_instance_valid(loot_drop) else null
		"gather":
			var best = null
			var bd := 1e9
			var pp: Vector3 = world.player.global_position
			for n in world.grid_near(pp, 40.0):
				if n is ResourceNode and is_instance_valid(n):
					var need_wood: bool = Game.wood < int(Game.flags["tut"]["w"]) + 4
					if (n.kind == "tree") != need_wood:
						continue
					var d := pp.distance_to(n.global_position)
					if d < bd:
						bd = d
						best = n.global_position
			return best
		"build":
			return world.ground_point(Layout.PLOT_CENTER)
		"cook":
			return fire_pos()
		"recruit":
			for c in world.companions:
				if (c as Actor).display_name == "Bryn":
					return (c as Actor).global_position
		"board":
			return world.quest_board.global_position if world.quest_board else null
	return null

## Checks the current step's completion condition.
func check() -> void:
	var d: Dictionary = Game.flags["tut"]
	match step_id():
		"move":
			if Layout.v2(world.player.global_position).distance_to(Layout.v2(Layout.VILLAGE)) < 5.0:
				advance("move")
		"equip":
			if Game.equipment["weapon"] != null and Game.equipment["shield"] != null:
				advance("equip")
		"fight":
			if whelp == null or not is_instance_valid(whelp):
				_spawn_whelp()
			elif whelp.dead and loot_drop == null:
				on_whelp_died(whelp)
		"loot":
			if loot_drop == null or not is_instance_valid(loot_drop) or loot_drop.is_queued_for_deletion():
				advance("loot")
		"gather":
			if Game.wood >= int(d["w"]) + 4 and Game.stone >= int(d["s"]) + 3:
				advance("gather")
		"build":
			var lot = world.build.player_lot
			if lot != null and world.build.count(lot, ["foundation", "timber_floor"]) >= 1 \
					and world.build.count(lot, ["wall", "stone_wall", "window_wall", "door_wall"]) >= 1 \
					and world.build.count(lot, ["door"]) >= 1:
				advance("build")
		"cook":
			if int(Game.flags.get("cooked", 0)) > int(d.get("c", 0)):
				advance("cook")
		"recruit":
			for c in world.companions:
				if (c as Actor).display_name == "Bryn" and not (c as Actor).waiting:
					advance("recruit")
		"board":
			for q in Game.BOUNTIES:
				if Game.quest_state(q) == "active":
					advance("board")
					break

## Text for the HUD objective panel: [title, "Step x / N", objective, distance text].
func objective() -> Array:
	if not active() or step() < 0:
		return []
	var s := step()
	var st: Dictionary = STEPS[s]
	var obj: String = st["obj"]
	var d: Dictionary = Game.flags["tut"]
	match st["id"]:
		"gather":
			obj += "  (wood %d/4, stone %d/3)" % [clampi(Game.wood - int(d["w"]), 0, 4), clampi(Game.stone - int(d["s"]), 0, 3)]
		"build":
			var lot = world.build.player_lot
			if lot != null:
				obj += "\n  %s floor  %s wall  %s door" % [
					"[done]" if world.build.count(lot, ["foundation", "timber_floor"]) >= 1 else "[  ]",
					"[done]" if world.build.count(lot, ["wall", "stone_wall", "window_wall", "door_wall"]) >= 1 else "[  ]",
					"[done]" if world.build.count(lot, ["door"]) >= 1 else "[  ]"]
	var dist := ""
	var tp = target_pos()
	if tp != null:
		var dd: float = Layout.v2(world.player.global_position).distance_to(Layout.v2(tp))
		if dd > 4.0:
			dist = "%d m %s" % [int(dd), _dir_word(tp - world.player.global_position)]
	return [st["title"], "Step %d / %d" % [s + 1, STEPS.size()], obj, dist]

func _dir_word(d: Vector3) -> String:
	var names := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
	var ang := fposmod(atan2(d.x, -d.z), TAU)
	return names[int(round(ang / (TAU / 8.0))) % 8]

# ------------------------------------------------------------------ contextual tips (any game)
func _tick_hints(delta: float) -> void:
	_hint_t -= delta
	if _hint_t > 0.0 or world.ui == null or Game.test_mode or Game.shot_mode:
		return
	_hint_t = 1.0
	var p: Actor = world.player
	if p.dead:
		return
	if p.hp < p.max_hp * 0.35 and Game.count_item("potion_health") > 0:
		world.ui.show_hint("low_hp", "Low health", "Your health is low! Press 1 to drink a health potion, or step back and let your companions take the hits.")
	elif world.is_night():
		world.ui.show_hint("night", "Night falls", "Nights are dangerous: wolves and werewolves roam and the dead walk. Press L for a light, stay near the village or sleep in your bed (it also sets where you wake).")
	elif Game.hero_level() >= 2:
		world.ui.show_hint("levelup", "Getting stronger", "Your skills level up as you use them: swing a sword for Melee, shoot for Ranged, cast for Magic. K shows your character sheet.")
	elif Game.count_item("raw_meat") > 0 and not active():
		world.ui.show_hint("meat", "Raw meat", "Raw meat can be cooked at any campfire or fireplace into meals that heal and give buffs.")
