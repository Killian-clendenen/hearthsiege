class_name IntroSequence
extends CanvasLayer
## v0.7 story intro for a new game: slow camera flights over the vale with narration cards,
## letterboxed. Space / Esc skips the whole thing, a click or Enter moves to the next card.
## Enemy AI is off and the hero is untouchable while it plays.

signal finished

var world: World
var rig: CameraRig
var shots: Array = []
var idx := -1
var t := 0.0
var done := false
var root: Control
var bar_top: ColorRect
var bar_bot: ColorRect
var card: Label
var title: Label
var skip_lbl: Label
var black: ColorRect
var _saved_time := 8.5

const CARD_TIME := 8.0

func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	bar_top = ColorRect.new()
	bar_top.color = Color.BLACK
	bar_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar_top.custom_minimum_size = Vector2(0, 96)
	bar_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bar_top)
	bar_bot = ColorRect.new()
	bar_bot.color = Color.BLACK
	bar_bot.anchor_top = 1.0
	bar_bot.anchor_bottom = 1.0
	bar_bot.anchor_right = 1.0
	bar_bot.offset_top = -170
	bar_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bar_bot)
	title = Label.new()
	title.add_theme_font_override("font", Game.font("title"))
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.52))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.anchor_top = 1.0
	title.anchor_bottom = 1.0
	title.anchor_right = 1.0
	title.offset_top = -162
	title.offset_bottom = -122
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(title)
	card = Label.new()
	card.add_theme_font_override("font", Game.font("body"))
	card.add_theme_font_size_override("font_size", 25)
	card.add_theme_color_override("font_color", Color(0.96, 0.92, 0.84))
	card.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.anchor_top = 1.0
	card.anchor_bottom = 1.0
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.offset_left = -560
	card.offset_right = 560
	card.offset_top = -120
	card.offset_bottom = -20
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(card)
	skip_lbl = Label.new()
	skip_lbl.text = "Space / Esc: skip intro      Click / Enter: next"
	skip_lbl.add_theme_font_override("font", Game.font("body"))
	skip_lbl.add_theme_font_size_override("font_size", 16)
	skip_lbl.add_theme_color_override("font_color", Color(0.75, 0.72, 0.66))
	skip_lbl.anchor_left = 1.0
	skip_lbl.anchor_right = 1.0
	skip_lbl.offset_left = -420
	skip_lbl.offset_right = -24
	skip_lbl.offset_top = 36
	skip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	skip_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(skip_lbl)
	black = ColorRect.new()
	black.color = Color(0, 0, 0, 1)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(black)

## Builds the shot list for the current world and starts.
func start() -> void:
	_saved_time = Game.time_of_day
	var v := Layout.VILLAGE
	var gob: Dictionary = Layout.poi("goblins")
	var gp: Vector3 = gob["pos"] if not gob.is_empty() else v + Vector3(120, 0, 0)
	var cp := Layout.crypt_outside()
	var road := arrival_start()
	var a_v := atan2(road.z - v.z, road.x - v.x)
	shots = [
		{"c": v, "r": 78.0, "h": 46.0, "a0": a_v + 0.9, "a1": a_v + 0.45, "lh": 0.0, "time": 7.5,
			"title": "The Kingdom of Vael",
			"text": "In the year 948 the Ninth Legion walked west out of a dying empire and made a kingdom of empty river valleys. They built Ironhold and Greyhaven, and swore never to claim a throne for themselves."},
		{"c": gp, "r": 34.0, "h": 15.0, "a0": 0.4, "a1": 1.0, "lh": 1.5, "time": 9.0,
			"title": "The Seck War, 1112",
			"text": "The Seck - spell-weavers gone rotten - broke out from under the Hollow Peaks. Legionnaires, farmers and Circle mages sealed them back beneath Greyhaven. A farm girl, Eira Vey, was made Lady of the Western Reach."},
		{"c": cp, "r": 22.0, "h": 8.0, "a0": 2.2, "a1": 2.8, "lh": 1.0, "time": 19.6,
			"title": "The Fracture",
			"text": "Generations later King Aldric died without an heir. The Legion broke trying to stay out of the war, the Meisters took Stoneford, and Vael never quite healed. Now, in 1328, the Circle whispers that the seals are fraying."},
		{"c": road, "r": 9.0, "h": 3.2, "a0": a_v + 1.4, "a1": a_v + 0.9, "lh": 1.4, "time": 7.0, "hero": true,
			"title": "The Western Reach",
			"text": "Out on the border, sheep go missing. Travellers vanish on the old eastern road. Some folk dream of a cold voice under the mountain. The lords call it superstition."},
		{"c": road, "r": 13.0, "h": 5.5, "a0": a_v + 0.5, "a1": a_v + 0.05, "lh": 1.6, "time": 7.2, "hero": true,
			"title": "",
			"text": "Ilse Vey, who holds Hearthvale for the crown, wrote south for a blade. You are a sellsword, tired of other people's wars. Only you answered."},
	]
	rig.manual = true
	world.god_mode = true
	world.player.visible = false
	world.ui.hud.visible = false
	_next()

## A point on the north road, a little outside the gate: where the hero arrives.
static func arrival_start() -> Vector3:
	var g: Array = Layout.GATES[0]
	var outer: Vector3 = Layout.VILLAGE + Vector3(g[1].x, 0, g[1].y)
	var best := outer + (outer - Layout.VILLAGE).normalized() * 16.0
	var bd := 1e9
	for rd in Layout.roads:
		for pt in (rd["pts"] as PackedVector2Array):
			var p := Vector3(pt.x, 0, pt.y)
			var d_out := Layout.v2(p).distance_to(Layout.v2(outer))
			var d_v := Layout.v2(p).distance_to(Layout.v2(Layout.VILLAGE))
			if d_out > 10.0 and d_out < 26.0 and d_v > Layout.v2(outer).distance_to(Layout.v2(Layout.VILLAGE)) + 6.0:
				var score := absf(d_out - 17.0)
				if score < bd:
					bd = score
					best = p
	return best

func _next() -> void:
	idx += 1
	if idx >= shots.size():
		finish()
		return
	t = 0.0
	var s: Dictionary = shots[idx]
	Game.time_of_day = float(s["time"])
	if world.has_method("_update_daylight"):
		world._update_daylight(0.0, true)
	# stream the ground cover and creatures around the shot (the hero stands in, invisibly)
	var c: Vector3 = world.ground_point(s["c"])
	world.player.place_at(c + Vector3.UP * 0.1)
	world.player.visible = bool(s.get("hero", false))
	if s.get("hero", false):
		var toward: Vector3 = Layout.VILLAGE
		world.player.face_yaw = atan2(toward.x - c.x, toward.z - c.z)
		world.player.order_move(c + (toward - c).normalized() * 30.0)
	world.veg.stream(c, 999, true)
	world.navs.update(c)
	world.spawners.tick()
	title.text = s["title"]
	card.text = s["text"]
	card.modulate.a = 0.0
	title.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(black, "color:a", 0.0, 0.8)
	tw.parallel().tween_property(title, "modulate:a", 1.0, 1.2)
	tw.parallel().tween_property(card, "modulate:a", 1.0, 1.6)

func _process(delta: float) -> void:
	if done or idx < 0 or idx >= shots.size():
		return
	t += delta
	var s: Dictionary = shots[idx]
	var k := clampf(t / CARD_TIME, 0.0, 1.0)
	var e := k * k * (3.0 - 2.0 * k)
	var a: float = lerpf(float(s["a0"]), float(s["a1"]), e)
	var c: Vector3 = world.ground_point(s["c"]) if not s.get("hero", false) else world.player.global_position
	var cam_p := c + Vector3(cos(a) * float(s["r"]), float(s["h"]), sin(a) * float(s["r"]))
	if world.terrain:
		cam_p.y = maxf(cam_p.y, world.terrain.height_at(cam_p.x, cam_p.z) + 2.0)
	rig.cam.global_position = cam_p
	rig.cam.look_at(c + Vector3.UP * float(s["lh"]))
	# nothing hunts during the intro
	for en in get_tree().get_nodes_in_group("enemies"):
		(en as Actor).ai_enabled = false
	if t > CARD_TIME - 0.7 and black.color.a < 0.01 and idx < shots.size() - 1:
		create_tween().tween_property(black, "color:a", 1.0, 0.6)
	if t > CARD_TIME:
		_next()

func _input(e: InputEvent) -> void:
	if done:
		return
	if e is InputEventKey and e.pressed and not e.echo:
		var k := (e as InputEventKey).keycode
		if k == KEY_ESCAPE or k == KEY_SPACE:
			get_viewport().set_input_as_handled()
			finish()
		elif k == KEY_ENTER or k == KEY_KP_ENTER:
			get_viewport().set_input_as_handled()
			_next()
	elif e is InputEventMouseButton and e.pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		_next()

func skip() -> void:
	finish()

func finish() -> void:
	if done:
		return
	done = true
	Game.time_of_day = _saved_time
	if world.has_method("_update_daylight"):
		world._update_daylight(0.0, true)
	world.player.visible = true
	world.player.stop()
	rig.manual = false
	finished.emit()
	queue_free()
