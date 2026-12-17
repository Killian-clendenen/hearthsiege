class_name GameUI
extends CanvasLayer
## HUD and every window: party frames, orbs, hotbar, minimap, quest tracker, boss bar,
## inventory, character, quests, chest, shop, crafting, dialogue, build palette,
## pause/settings, death and title screens.

signal title_action(what: String)

var world: World
var ctrl: PlayerController
var icons: Icons
var root: Control
var hud: Control
var tip_panel: PanelContainer
var tip_label: RichTextLabel
var windows := {}
var notif_box: VBoxContainer
var zone_label: Label
var zone_t := 0.0
var prompt_label: Label
var fade: ColorRect
var orb_hp: UIW.Orb
var orb_mp: UIW.Orb
var hot_slots: Array = []
var hotbar_panel: Control
var party_frames: Array = []
var stance_label: Label
var minimap: UIW.MapView
var compass: UIW.Compass
var bigmap: UIW.MapView
var clock_label: Label
var res_label: RichTextLabel
var quest_tracker: RichTextLabel
var target_frame: PanelContainer
var target_name: Label
var target_bar: ProgressBar
var boss_frame: Control
var boss_bar: ProgressBar
var boss_name: Label
var boss_ref: Actor
var boss_fading := false
var build_panel: PanelContainer
var build_info: RichTextLabel
var build_buttons := {}
var build_cat := "Structure"
var inv_slots: Array = []
var eq_slots := {}
var inv_gold: Label
var inv_stats: RichTextLabel
var belt_slots: Array = []
var ability_tiles: Array = []
var inv_bag_title: Label
var char_text: RichTextLabel
var skill_rows := {}
var quest_list: VBoxContainer
var quest_detail: RichTextLabel
var quest_sel := ""
var chest_piece: BuildPiece
var chest_slots: Array = []
var chest_inv_slots: Array = []
var shop_slots: Array = []
var shop_inv_slots: Array = []
var shop_stock: Array = []
var craft_list: VBoxContainer
var dialog_panel: PanelContainer
var dialog_name: Label
var dialog_text: RichTextLabel
var dialog_opts: HFlowContainer
var board_panel: PanelContainer
var board_list: VBoxContainer
var board_text := ""          # plain text of the last board shown (tests, logs)
var title_root: Control
var death_root: Control
var pause_root: Control
var settings_root: Control
var help_root: Control
var map_root: Control
var level_flash := 0.0
var map_tex: Texture2D

const EQ_SLOTS := ["helmet", "amulet", "weapon", "armor", "shield", "ring", "gloves", "boots"]
const EQ_LABELS := {"helmet": "Helm", "amulet": "Amulet", "weapon": "Weapon", "armor": "Armor", "shield": "Shield", "ring": "Ring", "gloves": "Gloves", "boots": "Boots"}

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Game.make_theme()
	add_child(root)
	icons = Icons.new()
	add_child(icons)
	icons.ready_all.connect(_refresh_all)
	_build_hud()
	_build_windows()
	_build_tooltip()
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)
	Game.notify.connect(notify)
	Game.inventory_changed.connect(_refresh_inventory)
	Game.equipment_changed.connect(_refresh_inventory)
	Game.stats_changed.connect(_refresh_character)
	Game.quest_changed.connect(_refresh_quests)
	Game.resources_changed.connect(_refresh_resources)
	Game.skill_level_up.connect(func(_s, _l): level_flash = 1.0)

func attach_world(w: World, c: PlayerController) -> void:
	world = w
	ctrl = c
	w.ui = self
	hud.visible = true
	minimap.world_ref = w
	compass.world_ref = w
	bigmap.world_ref = w
	map_tex = UIW.bake_map(w)
	minimap.map_tex = map_tex
	bigmap.map_tex = map_tex
	_refresh_party_frames()
	w.party_changed.connect(_refresh_party_frames)
	w.party_changed.connect(_refresh_stance)
	_refresh_stance()
	_refresh_all()
	if icons.tex.is_empty():
		icons.queue_all(w.build)

func detach_world() -> void:
	world = null
	ctrl = null
	hud.visible = false
	for k in windows:
		windows[k].visible = false
	dialog_panel.visible = false
	if board_panel:
		board_panel.visible = false
	build_panel.visible = false

func _refresh_all() -> void:
	_refresh_inventory()
	_refresh_character()
	_refresh_quests()
	_refresh_resources()
	_refresh_hotbar_icons()
	_refresh_build_palette()

# ================================================================== helpers
func _label(text: String, size: int = 19, font: String = "body", color: Color = Color(0.93, 0.88, 0.78)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Game.font(font))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _outlined(l: Label, w: int = 5) -> Label:
	l.add_theme_constant_override("outline_size", w)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	return l

func _rich(fit: bool = true) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = fit
	r.scroll_active = not fit
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

func _bar(col: Color, h: float = 12.0) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, h)
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	fill.set_corner_radius_all(3)
	fill.border_color = col.lightened(0.3)
	fill.border_width_top = 1
	b.add_theme_stylebox_override("fill", fill)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

func _button(text: String, cb: Callable, min_w: float = 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 0)
	b.pressed.connect(func():
		Audio.play("ui_click_002", -6.0, 0.0)
		cb.call())
	b.mouse_entered.connect(func(): Audio.play("ui_select_003", -16.0, 0.0))
	return b

func _title(text: String, size: int = 30) -> Label:
	var l := _label(text, size, "title", Color(0.95, 0.8, 0.5))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func _divider() -> Control:
	var c := ColorRect.new()
	c.color = Color(0.6, 0.45, 0.25, 0.6)
	c.custom_minimum_size = Vector2(0, 2)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

## A movable-looking framed window with a title and close button.
func _window(id: String, title: String, sz: Vector2, pos: Vector2 = Vector2(-1, -1)) -> VBoxContainer:
	var p := PanelContainer.new()
	var sb := Game.panel_style(0.95)
	sb.set_content_margin_all(16)
	sb.border_color = UIW.GOLD
	sb.set_border_width_all(3)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = sz
	p.size = sz
	p.position = pos if pos.x >= 0 else (Vector2(1600, 900) - sz) * 0.5
	p.visible = false
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var t := _title(title, 26)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var x := _button("X", func(): close_window(id))
	x.custom_minimum_size = Vector2(36, 36)
	head.add_child(x)
	v.add_child(_divider())
	windows[id] = p
	return v

func open_window(id: String) -> void:
	if not windows.has(id):
		return
	var w: Control = windows[id]
	if w.visible:
		return
	w.visible = true
	w.move_to_front()
	w.modulate.a = 0.0
	w.scale = Vector2(0.96, 0.96)
	w.pivot_offset = w.size * 0.5
	var tw := w.create_tween().set_parallel()
	tw.tween_property(w, "modulate:a", 1.0, 0.12)
	tw.tween_property(w, "scale", Vector2.ONE, 0.12)
	Audio.play("ui_open_002", -6.0, 0.0)
	match id:
		"inventory":
			_refresh_inventory()
		"character":
			_refresh_character()
		"quests":
			_refresh_quests()
		"party":
			_refresh_party()

func close_window(id: String) -> void:
	if windows.has(id) and windows[id].visible:
		windows[id].visible = false
		Audio.play("ui_close_002", -6.0, 0.0)
		hide_tip()
		if id == "crafting":
			Game.craft_storage = []
		if id == "chest":
			chest_piece = null
			if windows["inventory"].visible:
				pass

func toggle_window(id: String) -> void:
	if windows[id].visible:
		close_window(id)
	else:
		open_window(id)

func is_blocking() -> bool:
	return (title_root and title_root.visible) or (pause_root and pause_root.visible) or (death_root and death_root.visible) \
		or (settings_root and settings_root.visible) or (newgame_root and newgame_root.visible) or (coop_root and coop_root.visible) or (lore_root and lore_root.visible) or (update_root and update_root.visible) or (backups_root and backups_root.visible) or dialog_panel.visible or (board_panel and board_panel.visible) or (map_root and map_root.visible) or (help_root and help_root.visible)

func mouse_over_ui() -> bool:
	var c := root.get_viewport().gui_get_hovered_control()
	return c != null and c != root

func text_focus() -> bool:
	return chat_edit != null and chat_edit.visible and chat_edit.has_focus()

# ================================================================== tooltip
func _build_tooltip() -> void:
	tip_panel = PanelContainer.new()
	var sb := Game.panel_style(0.97)
	sb.set_content_margin_all(10)
	tip_panel.add_theme_stylebox_override("panel", sb)
	tip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip_panel.visible = false
	tip_label = _rich(true)
	tip_label.custom_minimum_size = Vector2(280, 0)
	tip_label.add_theme_font_size_override("normal_font_size", 17)
	tip_panel.add_child(tip_label)
	root.add_child(tip_panel)

## v0.13: up to four companions; frames follow whoever is in the party.
func _refresh_party_frames() -> void:
	var w = world
	if w == null or not is_instance_valid(w) or w.player == null:
		return
	for i in party_frames.size():
		var a = w.player if i == 0 else (w.companions[i - 1] if i - 1 < w.companions.size() else null)
		party_frames[i]["actor"] = a
		party_frames[i]["name"].text = "You" if i == 0 else ((a.display_name + ("  (home)" if (a as Actor).garrison else "")) if a else "")
		party_frames[i]["panel"].visible = a != null and is_instance_valid(a)
	for i in pw_tabs.size():
		var b: Button = pw_tabs[i]
		b.visible = i < w.companions.size()
		if b.visible:
			b.text = (w.companions[i] as Actor).display_name
	if party_sel >= w.companions.size():
		party_sel = 0

func show_tip(bb: String) -> void:
	tip_label.text = bb
	tip_panel.visible = true
	tip_panel.reset_size()
	tip_panel.move_to_front()

func hide_tip() -> void:
	tip_panel.visible = false

# ================================================================== HUD
func _build_hud() -> void:
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.visible = false
	root.add_child(hud)
	# --- party frames (top-left)
	var pv := VBoxContainer.new()
	pv.position = Vector2(16, 16)
	pv.add_theme_constant_override("separation", 4)
	hud.add_child(pv)
	for i in 7:   # v0.17: you + every follower (up to six)
		var p := PanelContainer.new()
		var sb := Game.panel_style(0.82)
		sb.set_content_margin_all(8)
		p.add_theme_stylebox_override("panel", sb)
		p.custom_minimum_size = Vector2(250 if i == 0 else 210, 0)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 3)
		p.add_child(v)
		var top := HBoxContainer.new()
		v.add_child(top)
		var nm := _label("", 20 if i == 0 else 16, "title", Color(0.98, 0.86, 0.6))
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(nm)
		var lv := _label("", 15, "bold", Color(0.8, 0.75, 0.65))
		top.add_child(lv)
		var hb := _bar(Color(0.72, 0.12, 0.1), 13 if i == 0 else 10)
		v.add_child(hb)
		var mb := _bar(Color(0.18, 0.38, 0.85), 8)
		v.add_child(mb)
		pv.add_child(p)
		party_frames.append({"panel": p, "name": nm, "lvl": lv, "hp": hb, "mp": mb, "actor": null})
	stance_label = _outlined(_label("", 16, "bold", Color(0.85, 0.9, 1.0)))
	pv.add_child(stance_label)
	# --- compass strip (top centre)
	compass = UIW.Compass.new()
	compass.position = Vector2(800 - 260, 8)
	compass.size = Vector2(520, 34)
	compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(compass)
	# --- minimap (top-right)
	minimap = UIW.MapView.new()
	minimap.position = Vector2(1600 - 246, 16)
	minimap.size = Vector2(230, 230)
	hud.add_child(minimap)
	clock_label = _outlined(_label("", 17, "bold", Color(1, 0.92, 0.75)))
	clock_label.position = Vector2(1600 - 246, 250)
	clock_label.size = Vector2(230, 24)
	clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(clock_label)
	res_label = _rich(true)
	res_label.position = Vector2(1600 - 262, 276)
	res_label.size = Vector2(246, 30)
	res_label.custom_minimum_size = Vector2(246, 0)
	res_label.add_theme_font_override("normal_font", Game.font("bold"))
	res_label.add_theme_font_size_override("normal_font_size", 18)
	res_label.add_theme_constant_override("outline_size", 5)
	res_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	hud.add_child(res_label)
	# --- quest tracker
	quest_tracker = _rich(true)
	quest_tracker.position = Vector2(1600 - 330, 316)
	quest_tracker.custom_minimum_size = Vector2(314, 0)
	quest_tracker.size = Vector2(314, 10)
	quest_tracker.add_theme_constant_override("outline_size", 5)
	quest_tracker.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	quest_tracker.add_theme_font_size_override("normal_font_size", 17)
	quest_tracker.add_theme_font_size_override("bold_font_size", 19)
	hud.add_child(quest_tracker)
	_build_guide()
	# --- orbs + hotbar (bottom)
	hotbar_panel = Control.new()
	hotbar_panel.position = Vector2(800 - 390, 900 - 130)
	hotbar_panel.size = Vector2(780, 124)
	hotbar_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(hotbar_panel)
	var plate := PanelContainer.new()
	var psb := Game.panel_style(0.88)
	psb.set_corner_radius_all(14)
	plate.add_theme_stylebox_override("panel", psb)
	plate.position = Vector2(96, 36)
	plate.size = Vector2(588, 84)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hotbar_panel.add_child(plate)
	var hb2 := HBoxContainer.new()
	hb2.add_theme_constant_override("separation", 6)
	hb2.alignment = BoxContainer.ALIGNMENT_CENTER
	plate.add_child(hb2)
	for i in 8:
		var s := UIW.HotSlot.new()
		s.key = str(i + 1)
		s.tip_owner = self
		s.clip_contents = true
		var idx := i
		s.index = i
		s.on_click = func():
			if ctrl:
				ctrl.use_slot(Game.hotbar[idx])
		s.on_right = func():
			Game.hotbar_set(idx, "")
			_refresh_hotbar_icons()
		hb2.add_child(s)
		hot_slots.append(s)
	orb_hp = UIW.Orb.new(Color(0.78, 0.1, 0.08))
	orb_hp.position = Vector2(0, 4)
	hotbar_panel.add_child(orb_hp)
	buff_box = HBoxContainer.new()
	buff_box.add_theme_constant_override("separation", 6)
	buff_box.position = Vector2(120, -46)
	hotbar_panel.add_child(buff_box)
	orb_mp = UIW.Orb.new(Color(0.15, 0.35, 0.95))
	orb_mp.position = Vector2(780 - 118, 4)
	hotbar_panel.add_child(orb_mp)
	prompt_label = _outlined(_label("", 20, "bold", Color(1, 0.93, 0.75)), 6)
	prompt_label.position = Vector2(400, 900 - 172)
	prompt_label.size = Vector2(800, 30)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(prompt_label)
	# --- target + boss frames (top-centre)
	target_frame = PanelContainer.new()
	var tsb := Game.panel_style(0.85)
	tsb.set_content_margin_all(6)
	target_frame.add_theme_stylebox_override("panel", tsb)
	target_frame.position = Vector2(800 - 150, 60)
	target_frame.custom_minimum_size = Vector2(340, 0)
	target_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tv := VBoxContainer.new()
	target_frame.add_child(tv)
	target_name = _label("", 18, "title", Color(1, 0.85, 0.75))
	target_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(target_name)
	target_bar = _bar(Color(0.75, 0.15, 0.1), 10)
	tv.add_child(target_bar)
	target_frame.visible = false
	hud.add_child(target_frame)
	boss_frame = VBoxContainer.new()
	boss_frame.position = Vector2(800 - 330, 62)
	boss_frame.size = Vector2(660, 60)
	boss_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_name = _outlined(_label("", 28, "title", Color(0.75, 1.0, 0.7)), 7)
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_frame.add_child(boss_name)
	boss_bar = _bar(Color(0.55, 0.05, 0.08), 20)
	var bbg := StyleBoxFlat.new()
	bbg.bg_color = Color(0.03, 0.02, 0.02, 0.92)
	bbg.border_color = UIW.GOLD
	bbg.set_border_width_all(2)
	bbg.set_corner_radius_all(4)
	boss_bar.add_theme_stylebox_override("background", bbg)
	boss_frame.add_child(boss_bar)
	boss_frame.visible = false
	hud.add_child(boss_frame)
	# --- notifications + zone title
	notif_box = VBoxContainer.new()
	notif_box.position = Vector2(20, 520)
	notif_box.size = Vector2(560, 200)
	notif_box.alignment = BoxContainer.ALIGNMENT_END
	notif_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(notif_box)
	zone_label = _outlined(_label("", 54, "title", Color(1, 0.9, 0.65)), 10)
	zone_label.position = Vector2(0, 180)
	zone_label.size = Vector2(1600, 80)
	zone_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	zone_label.modulate.a = 0.0
	hud.add_child(zone_label)
	# --- build palette
	_build_build_panel()

func _refresh_stance() -> void:
	if world:
		stance_label.text = "Formation: %s [G]   Stance: %s [T]" % [world.formation.capitalize(), world.party_behavior.capitalize()]

func _refresh_hotbar_icons() -> void:
	for t in ability_tiles:   # icons render after the window is built
		(t as UIW.HotSlot).icon = icons.get_icon("ab:" + (t as UIW.HotSlot).ability)
	for i in 8:
		var id: String = Game.hotbar[i]
		var s: UIW.HotSlot = hot_slots[i]
		s.ability = id
		s.count = -1
		if Game.BASES.has(id):
			s.icon = icons.get_icon(id)
			s.title = String(Game.BASES[id]["name"]).split(" ")[0]
			s.tip = Game.item_tooltip(Game.make_item(id)) + "\n[color=#a09080]Press %d or click to use · right-click to clear · drag to move[/color]" % (i + 1)
		elif id != "" and Hero.ABILITIES.has(id):
			s.icon = icons.get_icon("ab:" + id)
			var a: Dictionary = Hero.ABILITIES[id]
			s.title = a["name"]
			s.tip = "[b][color=#f0c870]%s[/color][/b]  [color=#8fb0ff](%d mana)[/color]\n%s\n[color=#a09080]Skill: %s · Cooldown %.1fs · Right-click casts the last spell used[/color]" % [a["name"], a["mana"], a["desc"], Game.SKILL_NAMES[a["skill"]], a["cd"]]
		else:
			s.icon = null
			s.title = ""
			s.tip = ""

func notify(text: String, color: Color = Color(0.95, 0.9, 0.8)) -> void:
	if notif_box == null:
		return
	var l := _outlined(_label(text, 20, "bold", color), 6)
	notif_box.add_child(l)
	while notif_box.get_child_count() > 6:
		notif_box.get_child(0).free()
	var tw := l.create_tween()
	tw.tween_interval(4.0)
	tw.tween_property(l, "modulate:a", 0.0, 1.0)
	tw.tween_callback(l.queue_free)

func show_zone(name_: String) -> void:
	zone_label.text = name_
	zone_t = 3.5
	Audio.play("ui_maximize_003", -12.0, 0.0)

func show_boss(b: Actor) -> void:
	boss_ref = b
	boss_fading = false
	boss_name.text = b.display_name
	boss_frame.visible = true
	boss_frame.modulate.a = 0.0
	boss_frame.create_tween().tween_property(boss_frame, "modulate:a", 1.0, 0.8)
	show_zone("The Bone Warden Awakens" if b.enemy_type == "boss" else "%s stands before you" % b.display_name)

func hide_boss() -> void:
	boss_frame.visible = false
	boss_ref = null

## v0.5: fade to black, run `mid` (e.g. move the party into an interior), fade back in.
func fade_through(mid: Callable) -> void:
	var tw := fade.create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.45)
	tw.tween_callback(mid)
	tw.tween_interval(0.35)
	tw.tween_property(fade, "color:a", 0.0, 0.7)

func fade_sleep(night: bool) -> void:
	var tw := fade.create_tween()
	tw.tween_property(fade, "color:a", 1.0, 1.0)
	tw.tween_interval(0.6)
	tw.tween_property(fade, "color:a", 0.0, 1.4)

func _process(delta: float) -> void:
	if tip_panel.visible:
		var mp := root.get_global_mouse_position()
		var p := mp + Vector2(18, 18)
		if p.x + tip_panel.size.x > 1590:
			p.x = mp.x - tip_panel.size.x - 12
		if p.y + tip_panel.size.y > 890:
			p.y = 890 - tip_panel.size.y
		tip_panel.position = p
	if world == null or world.player == null:
		return
	_guide_t -= delta
	if _guide_t <= 0.0:
		_guide_t = 0.2
		_refresh_guide()
	_update_edge_arrow()
	var pl := world.player
	orb_hp.frac = pl.hp / max(pl.max_hp, 1.0)
	orb_hp.label = "%d" % ceil(pl.hp)
	orb_hp.color = Color(0.25, 0.62, 0.12) if pl.poison_t > 0.0 else Color(0.78, 0.1, 0.08)   # v0.18: poisoned
	orb_mp.frac = pl.mana / max(pl.max_mana, 1.0)
	orb_mp.label = "%d" % floor(pl.mana)
	for f in party_frames:
		if f["actor"] == null or not is_instance_valid(f["actor"]):
			continue
		var a: Actor = f["actor"]
		f["hp"].max_value = a.max_hp
		f["hp"].value = a.hp
		var hfill := f["hp"].get_theme_stylebox("fill") as StyleBoxFlat
		if hfill:
			hfill.bg_color = Color(0.3, 0.7, 0.15) if a.poison_t > 0.0 else Color(0.72, 0.12, 0.1)
		f["mp"].max_value = max(a.max_mana, 1.0)
		f["mp"].value = a.mana
		f["mp"].visible = a.max_mana > 0
		f["lvl"].text = ("Lv %d" % Game.hero_level()) if a == pl else ("Lv %d" % a.level)
		f["panel"].modulate = Color(1, 1, 1, 0.5) if a.dead else Color(1, 1, 1, 1)
	# hotbar
	for i in 8:
		var s: UIW.HotSlot = hot_slots[i]
		var id := s.ability
		if id == "":
			continue
		if Game.BASES.has(id):
			s.count = Game.count_item(id)
			s.cd = float(pl.spell_cd.get("potion", 0.0)) if Game.BASES[id].get("consumable", false) else 0.0
			s.cd_max = 1.0
			s.usable = s.count > 0
			s.selected = Game.carried_light() == id
		elif Hero.ABILITIES.has(id):
			s.cd = float(pl.spell_cd.get(id, 0.0))
			s.cd_max = float(Hero.ABILITIES[id]["cd"])
			var why := pl.can_use(id)
			s.usable = why == "" or why == "Not ready yet"
			s.selected = ctrl != null and ctrl.spell_slot == id
	# clock
	var t := Game.time_of_day
	var hh := int(t)
	var mm := int((t - hh) * 60.0)
	var period := "Dawn" if t >= 5 and t < 8 else ("Day" if t >= 8 and t < 17.5 else ("Dusk" if t >= 17.5 and t < 20 else "Night"))
	clock_label.text = "Day %d  ·  %02d:%02d  ·  %s" % [Game.day, hh, mm, period]
	# target frame
	var tgt: Actor = null
	if ctrl and ctrl.hover is Actor and (ctrl.hover as Actor).team == Actor.Team.ENEMY:
		tgt = ctrl.hover
	elif pl.target and is_instance_valid(pl.target) and not pl.target.dead:
		tgt = pl.target
	if tgt and not tgt.is_boss:
		target_frame.visible = true
		# v0.7.1: level and health at a glance, coloured by how dangerous it is for you
		var diff := tgt.level - Game.hero_level()
		var tag := ""
		var col := Color(0.98, 0.9, 0.75)
		if diff >= 3:
			tag = "  ·  Deadly"
			col = Color(1.0, 0.35, 0.3)
		elif diff >= 1:
			tag = "  ·  Tough"
			col = Color(1.0, 0.65, 0.3)
		elif diff <= -3:
			tag = "  ·  Easy"
			col = Color(0.7, 0.75, 0.7)
		target_name.text = "%s  (Lv %d)  %d/%d%s" % [tgt.display_name, tgt.level, int(ceil(tgt.hp)), int(tgt.max_hp), tag]
		target_name.add_theme_color_override("font_color", col)
		target_frame.reset_size()
		target_frame.position.x = 800 - target_frame.size.x * 0.5
		target_bar.max_value = tgt.max_hp
		target_bar.value = tgt.hp
	elif ctrl and ctrl.hover and not (ctrl.hover is Actor) and ctrl.hover.has_method("interact_name"):
		target_frame.visible = false
	else:
		target_frame.visible = false
	if boss_ref and is_instance_valid(boss_ref):
		boss_bar.max_value = boss_ref.max_hp
		boss_bar.value = boss_ref.hp
		if boss_ref.dead:
			if boss_frame.visible:
				boss_frame.create_tween().tween_property(boss_frame, "modulate:a", 0.0, 2.0)
				boss_ref = null
				boss_fading = true
		elif world.player and (boss_ref.global_position.distance_to(world.player.global_position) > 80.0 \
				or (boss_ref.target == null and boss_ref.global_position.distance_to(world.player.global_position) > 30.0)):
			hide_boss()   # left it behind (walked out of an interior, or it gave up the chase)
	elif boss_frame.visible and (boss_frame.modulate.a <= 0.01 or not boss_fading):
		boss_frame.visible = false
	# zone title
	if zone_t > 0.0:
		zone_t -= delta
		zone_label.modulate.a = clampf(min(zone_t, 3.5 - zone_t) * 1.5, 0.0, 1.0)
	# interaction prompt
	var pt: Node = ctrl.prompt_target() if ctrl and not world.build.active else null
	if world.build.active:
		prompt_label.text = ""
	elif pt and pt.has_method("interact_name"):
		var verb := "Talk to " if pt is Actor else ""
		prompt_label.text = "[F]  %s%s" % [verb, pt.interact_name()]
	elif ctrl and ctrl.hover and ctrl.hover.has_method("interact_name") and not (ctrl.hover is Actor and (ctrl.hover as Actor).team == Actor.Team.ENEMY):
		prompt_label.text = ctrl.hover.interact_name()
	else:
		prompt_label.text = ""
	if build_panel.visible:
		_update_build_info()
	buff_t -= delta
	if buff_t <= 0.0:
		buff_t = 0.5
		_refresh_buffs()

# ================================================================== resources / quests on HUD
func _refresh_resources() -> void:
	if res_label == null:
		return
	res_label.text = "[right][color=#f2c84b]%d gold[/color]   [color=#d39a62]%d wood[/color]   [color=#b9c0c8]%d stone[/color][/right]" % [Game.gold, Game.wood, Game.stone]
	if inv_gold:
		inv_gold.text = "Gold: %d     Wood: %d     Stone: %d" % [Game.gold, Game.wood, Game.stone]
	if build_panel and build_panel.visible:
		_refresh_build_palette()

func _quest_bb(q: String, detail: bool) -> String:
	var d: Dictionary = Game.QUEST_DEFS[q]
	var s := ""
	var seq: bool = d.get("sequential", false)
	for o in Game.quest_objectives(q):
		var have := Game.quest_progress(q, o[0])
		var need := int(o[2])
		var done := have >= need
		if seq and done and not detail and Game.quest_state(q) == "active":
			continue   # v0.13: the tracker shows only the current step of the main quest
		var col := "#8fd18a" if done else "#e8dcc4"
		s += "\n[color=%s]%s %s%s[/color]" % [col, "✓" if done else "•", o[1], (" (%d/%d)" % [min(have, need), need]) if need > 1 else ""]
		if seq and not done:
			if detail:
				s += "\n[color=#8a8070][i]...[/i][/color]"
			break
	return s

func _refresh_quests() -> void:
	if quest_tracker == null:
		return
	var s := ""
	for q in Game.QUEST_DEFS:
		if Game.quest_state(q) == "active":
			s += "[right][b][color=#f0c870]%s[/color][/b]%s[/right]\n" % [Game.QUEST_DEFS[q]["title"], _quest_bb(q, false).replace("\n", "\n")]
	if s == "" and Game.quest_state("goblins") == "inactive" and not Tutorial.active():
		s = "[right][b][color=#f0c870]Hearthvale[/color][/b]\n• Speak with Lady Ilse Vey (!)[/right]"
	quest_tracker.text = s
	if quest_list:
		for c in quest_list.get_children():
			c.queue_free()
		var cb := _button("📜 Codex - %d of %d found" % [Lore.found().size(), Lore.BOOKS.size()], func():
			quest_sel = "__codex"
			_refresh_quest_detail())
		cb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		cb.modulate = Color(0.85, 0.8, 1.0)
		quest_list.add_child(cb)
		for q in Game.QUEST_DEFS:
			var st := Game.quest_state(q)
			if st == "inactive":
				continue
			var qq: String = q
			var b := _button(("✓ " if st == "done" else "") + Game.QUEST_DEFS[q]["title"], func():
				quest_sel = qq
				_refresh_quest_detail())
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			if st == "done":
				b.modulate = Color(0.7, 0.9, 0.7)
			quest_list.add_child(b)
			if quest_sel == "":
				quest_sel = q
		_refresh_quest_detail()

func _refresh_quest_detail() -> void:
	if quest_detail == null:
		return
	if quest_sel == "__codex":
		quest_detail.text = codex_text()
		return
	if quest_sel == "" or Game.quest_state(quest_sel) == "inactive":
		quest_detail.text = "[i]No quests yet. Speak with Lady Ilse Vey in Hearthvale.[/i]"
		return
	var d: Dictionary = Game.QUEST_DEFS[quest_sel]
	var rw: Dictionary = Game.quest_reward(quest_sel)
	var rws := "%d gold" % int(rw.get("gold", 0))
	if rw.has("wood"):
		rws += ", %d wood, %d stone" % [rw["wood"], rw["stone"]]
	if rw.has("item"):
		rws += ", a %s item" % rw["item"]
	quest_detail.text = "[font_size=26][color=#f0c870]%s[/color][/font_size]\n[color=#a89880]Given by %s — %s[/color]\n\n%s\n\n[b]Objectives[/b]%s\n\n[b]Reward:[/b] %s" % [
		d["title"], d["giver"], "[color=#8fd18a]Complete[/color]" if Game.quest_state(quest_sel) == "done" else "In progress", d["desc"], _quest_bb(quest_sel, true), rws]

# ================================================================== windows
func _build_windows() -> void:
	_build_inventory()
	_build_character()
	_build_quest_log()
	_build_party()
	_build_chest()
	_build_shop()
	_build_crafting()
	_build_cooking()
	_build_dialog()
	_build_map()
	_build_pause()
	_build_settings()
	_build_help()
	_build_death()
	_build_title()

# --------------------------------------------------------------- inventory
func _build_inventory() -> void:
	var v := _window("inventory", "Inventory", Vector2(960, 660), Vector2(1600 - 990, 80))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	v.add_child(h)
	# paper doll
	var doll := VBoxContainer.new()
	doll.custom_minimum_size = Vector2(250, 0)
	h.add_child(doll)
	doll.add_child(_label("Equipment", 20, "title", Color(0.9, 0.78, 0.55)))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 4)
	doll.add_child(g)
	for s in EQ_SLOTS:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 0)
		var sl := UIW.ItemSlot.new(76)
		sl.placeholder = EQ_LABELS[s]
		sl.tip_owner = self
		sl.drag_src = "eq"
		sl.eq_slot = s
		var slot_name: String = s
		sl.on_left = func(_i): Game.unequip(slot_name)
		sl.on_right = func(_i): Game.unequip(slot_name)
		sl.on_shift = func(_i): Game.unequip(slot_name)
		box.add_child(sl)
		var lab := _label(EQ_LABELS[s], 13, "body", Color(0.7, 0.62, 0.5))
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(lab)
		g.add_child(box)
		eq_slots[s] = sl
	# v0.14: tool belt
	doll.add_child(_label("Tool belt", 18, "title", Color(0.9, 0.78, 0.55)))
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 5)
	doll.add_child(bh)
	for i in Game.BELT_SIZE:
		var bs := UIW.ItemSlot.new(56)
		bs.index = i
		bs.placeholder = "tool"
		bs.tip_owner = self
		bs.drag_src = "belt"
		bs.on_left = func(ix): use_item(Game.belt, ix)
		bs.on_right = func(ix): use_item(Game.belt, ix)
		bs.on_shift = func(ix): quick_move("belt", ix)
		bh.add_child(bs)
		belt_slots.append(bs)
	inv_stats = _rich(true)
	inv_stats.add_theme_font_size_override("normal_font_size", 15)
	doll.add_child(inv_stats)
	# bag
	var bag := VBoxContainer.new()
	h.add_child(bag)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	bag.add_child(top)
	inv_bag_title = _label("Pack", 20, "title", Color(0.9, 0.78, 0.55))
	inv_bag_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(inv_bag_title)
	top.add_child(_button("Sort", func(): Game.sort_items(Game.inventory), 90))
	var grid := GridContainer.new()
	grid.columns = 10
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	bag.add_child(grid)
	for i in Game.MAX_INV:
		var sl2 := UIW.ItemSlot.new(56)
		sl2.index = i
		sl2.tip_owner = self
		sl2.drag_src = "inv"
		sl2.on_left = _inv_left
		sl2.on_right = _inv_right
		sl2.on_shift = func(ix): quick_move("inv", ix)
		grid.add_child(sl2)
		inv_slots.append(sl2)
	inv_gold = _label("", 18, "bold", Color(1, 0.85, 0.45))
	bag.add_child(inv_gold)
	var hint := _label("Drag items to move, stack or equip them; drag onto the hotbar to bind.  Right-click: use / equip / wear.\nShift-click: send to the open chest, shop or party member (or to the belt).  Hover + 1-8: bind to the hotbar.  Ctrl+right-click: drop.", 13, "body", Color(0.65, 0.58, 0.48))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(590, 0)
	bag.add_child(hint)
	# ability tiles to drag back onto the hotbar
	var ah := HBoxContainer.new()
	ah.add_theme_constant_override("separation", 6)
	bag.add_child(ah)
	ah.add_child(_label("Abilities:", 15, "bold", Color(0.85, 0.75, 0.55)))
	for id in ["power_strike", "volley", "fireball", "heal"]:
		var t := UIW.HotSlot.new()
		t.custom_minimum_size = Vector2(46, 46)
		t.ability = id
		t.icon = icons.get_icon("ab:" + id)
		t.title = Hero.ABILITIES[id]["name"]
		t.tip = "[b]%s[/b]\nDrag onto the hotbar." % Hero.ABILITIES[id]["name"]
		t.tip_owner = self
		ah.add_child(t)
		ability_tiles.append(t)
	ah.add_child(_button("Reset hotbar", func():
		Game.hotbar = Game.DEFAULT_HOTBAR.duplicate()
		_refresh_hotbar_icons(), 130))

## The array a drag source name refers to.
func _arr_of(src: String) -> Variant:
	match src:
		"inv":
			return Game.inventory
		"belt":
			return Game.belt
		"chest":
			return chest_piece.data["items"] if chest_piece and is_instance_valid(chest_piece) and windows["chest"].visible else null
	return null

var hovered_slot: UIW.ItemSlot = null
func slot_hover(sl: UIW.ItemSlot, on: bool) -> void:
	if on:
		hovered_slot = sl
	elif hovered_slot == sl:
		hovered_slot = null

## Number keys over a pack/belt item bind it to that hotbar slot. Returns true if it did.
func try_hotkey_assign(i: int) -> bool:
	if hovered_slot == null or not is_instance_valid(hovered_slot) or not hovered_slot.is_visible_in_tree():
		return false
	if not (hovered_slot.drag_src in ["inv", "belt", "chest"]) or hovered_slot.item == null:
		return false
	if not Game.hotbar_ok(hovered_slot.item):
		notify("Only potions, food, lights and backpacks go on the hotbar.", Color(1, 0.6, 0.4))
		return true
	Game.hotbar_set(i, hovered_slot.item["base"])
	_refresh_hotbar_icons()
	notify("%s bound to %d." % [hovered_slot.item["name"], i + 1], Color(0.85, 0.95, 0.7))
	return true

func can_drop_hot(_i: int, d: Dictionary) -> bool:
	if d.has("hs_hot"):
		return true
	var arr = _arr_of(d["src"])
	return arr != null and Game.hotbar_ok(arr[d["i"]])

func drop_hot(i: int, d: Dictionary) -> void:
	if d.has("hs_hot"):
		var from := int(d["from"])
		if from >= 0:
			var other: String = Game.hotbar[i]
			Game.hotbar[i] = d["id"]
			Game.hotbar[from] = other
		else:
			Game.hotbar_set(i, d["id"])
	else:
		Game.hotbar_set(i, _arr_of(d["src"])[d["i"]]["base"])
	_refresh_hotbar_icons()
	Audio.play("ui_click_002", -8.0, 0.0)

func can_drop_on(target: UIW.ItemSlot, d: Dictionary) -> bool:
	if target.drag_src == "eq":
		var it = Game.equipment[d["slot"]] if d["src"] == "eq" else (_arr_of(d["src"])[d["i"]] if _arr_of(d["src"]) != null else null)
		return it != null and Game.base_of(it)["slot"] == target.eq_slot
	if target.drag_src == "belt":
		var it2 = Game.equipment.get(d["slot"]) if d["src"] == "eq" else (_arr_of(d["src"])[d["i"]] if _arr_of(d["src"]) != null else null)
		return it2 != null and Game.belt_ok(it2)
	return _arr_of(target.drag_src) != null

## Drag and drop between pack, belt, chest and equipment.
func drop_on(target: UIW.ItemSlot, d: Dictionary) -> void:
	var src: String = d["src"]
	if target.drag_src == "eq":
		if src == "inv":
			Game.equip_from_inventory(int(d["i"]))
		elif src != "eq":
			_equip_from(_arr_of(src), int(d["i"]))
	elif src == "eq":
		var it = Game.equipment[d["slot"]]
		var dst = _arr_of(target.drag_src)
		if it == null or dst == null:
			return
		var there = dst[target.index]
		if there == null:
			dst[target.index] = it
			Game.equipment[d["slot"]] = null
		elif Game.base_of(there)["slot"] == d["slot"] and Game.can_equip(there):
			dst[target.index] = it
			Game.equipment[d["slot"]] = there
		else:
			Game.unequip(d["slot"])
			return
		Game.inventory_changed.emit()
		Game.equipment_changed.emit()
		Game.stats_changed.emit()
	else:
		Game.move_item(_arr_of(src), int(d["i"]), _arr_of(target.drag_src), target.index)
	Audio.play("cloth1", -8.0)
	if windows["chest"].visible:
		_refresh_chest()

## Equips something from the belt or a chest by passing it through the pack.
func _equip_from(arr: Array, i: int) -> bool:
	if arr == null or arr[i] == null:
		return false
	var f := Game.free_slot(Game.inventory)
	if f < 0:
		notify("Your pack is full!", Color(1, 0.4, 0.3))
		return false
	Game.inventory[f] = arr[i]
	arr[i] = null
	if not Game.equip_from_inventory(f):
		arr[i] = Game.inventory[f]
		Game.inventory[f] = null
		Game.inventory_changed.emit()
		return false
	return true

## Right-click "use": drink or eat, light or snuff a light, wear gear, open a backpack, hang a tool.
func use_item(arr: Array, i: int) -> bool:
	var it = arr[i]
	if it == null:
		return false
	var b := Game.base_of(it)
	if b.get("consumable", false):
		return world != null and world.player.drink(it["base"])
	if b.has("bag"):
		var why := Game.use_backpack(arr, i)
		if why != "":
			notify(why, Color(1, 0.6, 0.4))
			return false
		Audio.play("cloth1", -4.0)
		return true
	if b.has("light"):
		if world:
			world.player.toggle_light(it["base"])
		return true
	if b.has("tool"):
		if is_same(arr, Game.belt):
			return quick_move("belt", i)
		if is_same(arr, Game.inventory):
			return to_belt(i)
		return false
	if b["slot"] != "":
		if is_same(arr, Game.inventory):
			if Game.equip_from_inventory(i):
				Audio.play("drawKnife1" if b["slot"] == "weapon" else "cloth1", -4.0)
				return true
			return false
		return _equip_from(arr, i)
	notify("%s can't be used. Drag it, or Ctrl+right-click to drop it." % it["name"], Color(0.85, 0.8, 0.7))
	return false

## Use the first item of a kind from the pack or belt (hotbar keys).
func use_base(id: String) -> bool:
	for arr in [Game.belt, Game.inventory]:
		for i in arr.size():
			if arr[i] != null and arr[i]["base"] == id:
				return use_item(arr, i)
	if Game.BASES.has(id):
		notify("No %s left." % Game.BASES[id]["name"], Color(1, 0.5, 0.4))
	return false

## Shift-click: send an item to wherever makes sense right now.
func quick_move(src: String, i: int) -> bool:
	var arr = _arr_of(src)
	if arr == null or arr[i] == null:
		return false
	var it: Dictionary = arr[i]
	var ok := false
	if src == "chest":
		ok = Game.chest_take(arr, i)
	elif src == "belt":
		ok = Game.put_into(Game.inventory, it)
		if ok:
			arr[i] = null
		else:
			notify("Your pack is full!", Color(1, 0.4, 0.3))
	elif windows["chest"].visible and chest_piece:
		ok = Game.chest_store(chest_piece.data["items"], i)
	elif windows["shop"].visible:
		_sell(i)
		ok = true
	elif windows.has("party") and windows["party"].visible:
		_party_give(i)
		ok = true
	elif Game.belt_ok(it):
		ok = to_belt(i)
	elif Game.base_of(it)["slot"] != "":
		ok = Game.equip_from_inventory(i)
	Game.inventory_changed.emit()
	if windows["chest"].visible:
		_refresh_chest()
	return ok

## Hangs pack item i on the belt, swapping out a belt item of the same kind if there is one.
func to_belt(i: int) -> bool:
	var it = Game.inventory[i]
	if it == null or not Game.belt_ok(it):
		return false
	var hook := -1
	for k in Game.BELT_SIZE:   # same kind first (an upgrade swaps in)
		if Game.belt[k] != null and Game.belt_role(Game.belt[k]) == Game.belt_role(it):
			hook = k
			break
	if hook < 0:
		hook = Game.free_slot(Game.belt)
	if hook < 0:
		notify("Your tool belt is full.", Color(1, 0.6, 0.4))
		return false
	return Game.move_item(Game.inventory, i, Game.belt, hook)

func _inv_left(i: int) -> void:
	var it = Game.inventory[i]
	if it == null:
		return
	if windows["chest"].visible and chest_piece:
		Game.chest_store(chest_piece.data["items"], i)
		_refresh_chest()
		return
	if windows["shop"].visible:
		_sell(i)
		return
	use_item(Game.inventory, i)

## v0.14: right-click uses; Ctrl+right-click drops it on the ground.
func _inv_right(i: int) -> void:
	var it = Game.inventory[i]
	if it == null:
		return
	if Input.is_key_pressed(KEY_CTRL):
		drop_from_pack(i)
		return
	if windows["chest"].visible and chest_piece:
		Game.chest_store(chest_piece.data["items"], i)
		_refresh_chest()
		return
	if windows["shop"].visible:
		_sell(i)
		return
	use_item(Game.inventory, i)

func drop_from_pack(i: int) -> void:
	var it = Game.inventory[i]
	if it == null:
		return
	Game.inventory[i] = null
	Game.inventory_changed.emit()
	if world:
		var p := world.player
		world.drop_item(p.global_position + Vector3(sin(p.face_yaw), 0, cos(p.face_yaw)) * 1.5, it)

func _refresh_inventory() -> void:
	if inv_slots.is_empty():
		return
	for i in Game.MAX_INV:
		inv_slots[i].visible = i < Game.INV_SIZE
		if i >= Game.INV_SIZE:
			continue
		var it = Game.inventory[i]
		inv_slots[i].set_item(it, icons.item_icon(it) if it != null else null)
		inv_slots[i].price = Game.sell_value(it) if (it != null and windows.has("shop") and windows["shop"].visible) else -1
	for i in Game.BELT_SIZE:
		var bi = Game.belt[i]
		belt_slots[i].set_item(bi, icons.item_icon(bi) if bi != null else null)
	var used := 0
	for i in Game.INV_SIZE:
		if Game.inventory[i] != null:
			used += 1
	inv_bag_title.text = "%s  (%d / %d)" % [Game.BAG_NAMES[Game.bag_tier], used, Game.INV_SIZE]
	_refresh_hotbar_icons()
	for s in EQ_SLOTS:
		var it2 = Game.equipment[s]
		eq_slots[s].set_item(it2, icons.item_icon(it2) if it2 != null else null)
	inv_stats.text = "[color=#c8b898]Armor[/color] %d   [color=#c8b898]Health[/color] %d   [color=#c8b898]Mana[/color] %d\n[color=#c8b898]Weapon[/color] %s (%s)" % [Game.armor(), Game.max_hp(), Game.max_mana(), Game.weapon_kind().capitalize(), Game.SKILL_NAMES[Game.weapon_skill()]]
	_refresh_resources()
	if windows.has("chest") and windows["chest"].visible:
		_refresh_chest()
	if windows.has("shop") and windows["shop"].visible:
		_refresh_shop()
	if windows.has("crafting") and windows["crafting"].visible:
		_refresh_crafting()
	if windows.has("party") and windows["party"].visible:
		_refresh_party()

# --------------------------------------------------------------- v0.5: party (followers)
var party_sel := 0
var pw_gear := {}
var pw_pack: Array = []
var pw_inv: Array = []
var pw_stats: RichTextLabel
var pw_tabs: Array = []
var pw_stance := {}
var pw_style := {}

func _build_party() -> void:
	var v := _window("party", "Party  -  Followers", Vector2(1120, 650))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	v.add_child(tabs)
	for i in 6:
		var ii := i
		var b := _button(["Bryn", "Elara", "Garran", "Snikket", "Kestra", "Wynn"][i], func():
			party_sel = ii
			_refresh_party(), 150)
		tabs.add_child(b)
		pw_tabs.append(b)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	v.add_child(h)
	# gear + stats
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(330, 0)
	h.add_child(left)
	left.add_child(_label("Equipment", 20, "title", Color(0.9, 0.78, 0.55)))
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 4)
	left.add_child(g)
	for s in Party.SLOTS:
		var box := VBoxContainer.new()
		var sl := UIW.ItemSlot.new(78)
		sl.placeholder = Party.SLOT_NAMES[s].split(" ")[0]
		sl.tip_owner = self
		var sn: String = s
		sl.on_left = func(_i): _party_unequip(sn)
		sl.on_right = func(_i): _party_unequip(sn)
		box.add_child(sl)
		var lab := _label(Party.SLOT_NAMES[s], 13, "body", Color(0.7, 0.62, 0.5))
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(lab)
		g.add_child(box)
		pw_gear[s] = sl
	left.add_child(_label("Their pack (they drink healing potions when hurt)", 14, "body", Color(0.75, 0.68, 0.55)))
	var pk := HBoxContainer.new()
	pk.add_theme_constant_override("separation", 6)
	left.add_child(pk)
	for i in Party.PACK:
		var sl2 := UIW.ItemSlot.new(62)
		sl2.index = i
		sl2.tip_owner = self
		sl2.on_left = func(ix): _party_take(ix)
		sl2.on_right = func(ix): _party_take(ix)
		pk.add_child(sl2)
		pw_pack.append(sl2)
	pw_stats = _rich(true)
	pw_stats.add_theme_font_size_override("normal_font_size", 16)
	left.add_child(pw_stats)
	# tactics
	var mid := VBoxContainer.new()
	mid.custom_minimum_size = Vector2(250, 0)
	mid.add_theme_constant_override("separation", 6)
	h.add_child(mid)
	mid.add_child(_label("Stance", 20, "title", Color(0.9, 0.78, 0.55)))
	for st in Party.STANCES:
		var sst: String = st
		var b2 := _button(Party.STANCE_NAMES[st], func(): _party_stance(sst), 240)
		mid.add_child(b2)
		pw_stance[st] = b2
	mid.add_child(_label("Fighting style", 20, "title", Color(0.9, 0.78, 0.55)))
	for st in Party.STYLES:
		var sst2: String = st
		var b3 := _button(st.capitalize(), func(): _party_style(sst2), 240)
		mid.add_child(b3)
		pw_style[st] = b3
	var tip := _rich(true)
	tip.add_theme_font_size_override("normal_font_size", 14)
	tip.text = "[color=#a89880]Aggressive: attack anything near you.\nDefensive: only fight what attacks the party.\nFollow: never fight, just keep up.\nHold position: stay put and guard this spot (10 m).\nGuard home: go home and defend it (mans a ballista if one is free).\nRanged: use the ranged weapon and keep distance; Melee: close in.[/color]"
	mid.add_child(tip)
	# your pack
	var right := VBoxContainer.new()
	h.add_child(right)
	right.add_child(_label("Your pack  -  click to hand over", 20, "title", Color(0.9, 0.78, 0.55)))
	var grid := GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	right.add_child(grid)
	for i in Game.MAX_INV:
		var sl3 := UIW.ItemSlot.new(48)
		sl3.index = i
		sl3.tip_owner = self
		sl3.on_left = func(ix): _party_give(ix)
		sl3.on_right = func(ix): _party_give(ix)
		grid.add_child(sl3)
		pw_inv.append(sl3)
	right.add_child(_label("Weapons, shields, helmets and armour are equipped;\npotions and food go into their pack.", 14, "body", Color(0.65, 0.58, 0.48)))

func _party_actor() -> Actor:
	if world == null or world.companions.size() <= party_sel:
		return null
	return world.companions[party_sel]

func _party_unequip(s: String) -> void:
	var a := _party_actor()
	if a and Party.unequip(a, s):
		Audio.play("cloth1", -4.0)
	_refresh_party()

func _party_take(i: int) -> void:
	var a := _party_actor()
	if a:
		Party.take(a, i)
	_refresh_party()

func _party_give(i: int) -> void:
	var a := _party_actor()
	if a == null or Game.inventory[i] == null:
		return
	if Party.slot_for(Game.inventory[i]) != "":
		if Party.equip(a, i):
			Audio.play("drawKnife1", -4.0)
	elif not Party.give(a, i):
		notify("%s can't use that." % a.display_name, Color(1, 0.6, 0.4))
	_refresh_party()

func _party_stance(st: String) -> void:
	var a := _party_actor()
	if a and st == "home" and (world.siege == null or world.siege.home_center() == Vector3.INF):
		Game.notify.emit("You need a home to guard first: a workbench and some defences.", Color(1, 0.7, 0.5))
		return
	if a:
		var was_home := a.garrison
		Party.set_stance(a, st)
		if st == "home" and not was_home:
			Game.notify.emit("%s heads home to stand guard." % a.display_name, Color(0.7, 0.9, 1.0))
		elif was_home and st != "home":
			Game.notify.emit("%s leaves the garrison and rejoins you." % a.display_name, Color(0.7, 0.9, 1.0))
		if st == "hold":
			a.hold_pos = a.global_position
		Audio.play("ui_switch_002", -6.0, 0.0)
	_refresh_party()

func _party_style(st: String) -> void:
	var a := _party_actor()
	if a:
		Party.set_style(a, st)
		Audio.play("ui_switch_002", -6.0, 0.0)
	_refresh_party()

func _refresh_party() -> void:
	if pw_stats == null:
		return
	var a := _party_actor()
	if a == null:
		return
	for i in pw_tabs.size():
		pw_tabs[i].modulate = Color(1.0, 0.85, 0.45) if i == party_sel else Color(0.75, 0.72, 0.68)
	var d := Party.data(a.display_name)
	for s in Party.SLOTS:
		var it = d["gear"][s]
		pw_gear[s].set_item(it, icons.item_icon(it) if it != null else null)
	for i in Party.PACK:
		var it2 = d["pack"][i]
		pw_pack[i].set_item(it2, icons.item_icon(it2) if it2 != null else null)
	for i in Game.MAX_INV:
		pw_inv[i].visible = i < Game.INV_SIZE
		var it3 = Game.inventory[i] if i < Game.INV_SIZE else null
		pw_inv[i].set_item(it3, icons.item_icon(it3) if it3 != null else null)
	for st in pw_stance:
		pw_stance[st].modulate = Color(1.0, 0.85, 0.45) if d["stance"] == st else Color(0.75, 0.72, 0.68)
	for st in pw_style:
		pw_style[st].modulate = Color(1.0, 0.85, 0.45) if d["style"] == st else Color(0.75, 0.72, 0.68)
	var kind_txt: String = {"melee": "Melee", "ranged": "Crossbow", "magic": "Magic bolts"}.get(a.attack_kind, a.attack_kind)
	pw_stats.text = "[color=#f0c870]%s[/color]  level %d\n[color=#c8b898]Health[/color] %d / %d   [color=#c8b898]Armour[/color] %d\n[color=#c8b898]Damage[/color] %d-%d (%s, range %.0f m)" % [
		a.display_name, a.level, int(a.hp), int(a.max_hp), int(a.armor), int(a.dmg_min), int(a.dmg_max), kind_txt, a.attack_range]

# --------------------------------------------------------------- character
func _build_character() -> void:
	var v := _window("character", "Character & Skills", Vector2(560, 720), Vector2(40, 90))
	var intro := _rich(true)
	intro.text = "[color=#a89880]Hearthsiege has no classes: every skill grows by using it. Swing a blade to raise Melee, shoot to raise Ranged, burn foes for Combat Magic and heal (or forage) for Nature Magic. Chopping and mining raise Woodcutting and Mining: faster swings, bigger yields, hardwood and gems. Spotting and disarming traps and picking locks raise Perception & Thievery.[/color]"
	intro.add_theme_font_size_override("normal_font_size", 16)
	v.add_child(intro)
	for s in ["melee", "ranged", "combat_magic", "nature_magic", "woodcutting", "mining", "thievery"]:
		var row := VBoxContainer.new()
		var top := HBoxContainer.new()
		row.add_child(top)
		var nm := _label(Game.SKILL_NAMES[s], 21, "title", Color(0.95, 0.82, 0.55))
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(nm)
		var lv := _label("", 21, "bold", Color(1, 0.95, 0.85))
		top.add_child(lv)
		var cols := {"melee": Color(0.8, 0.3, 0.2), "ranged": Color(0.35, 0.7, 0.3), "combat_magic": Color(0.95, 0.5, 0.15), "nature_magic": Color(0.3, 0.75, 0.6), "woodcutting": Color(0.62, 0.45, 0.25), "mining": Color(0.55, 0.58, 0.65), "thievery": Color(0.6, 0.45, 0.8)}
		var bar := _bar(cols[s], 12)
		row.add_child(bar)
		var xp := _label("", 14, "body", Color(0.7, 0.62, 0.5))
		row.add_child(xp)
		v.add_child(row)
		skill_rows[s] = {"lv": lv, "bar": bar, "xp": xp}
	v.add_child(_divider())
	char_text = _rich(true)
	char_text.add_theme_font_size_override("normal_font_size", 17)
	v.add_child(char_text)

func _refresh_character() -> void:
	if char_text == null:
		return
	for s in skill_rows:
		var r: Dictionary = skill_rows[s]
		var base := Game.base_skill(s)
		var tot := Game.skill_level(s)
		r["lv"].text = ("%d" % tot) + ((" (+%d)" % (tot - base)) if tot != base else "")
		var need := Game.xp_to_next(base)
		r["bar"].max_value = need
		r["bar"].value = float(Game.skills[s]["xp"])
		r["xp"].text = "%d / %d xp to level %d" % [int(Game.skills[s]["xp"]), int(need), base + 1]
	var dmg := "%d-%d" % _dmg_range()
	char_text.text = "[table=4][cell][color=#c8b898]Strength[/color]  [/cell][cell]%d   [/cell][cell][color=#c8b898]Health[/color]  [/cell][cell]%d[/cell][cell][color=#c8b898]Dexterity[/color]  [/cell][cell]%d   [/cell][cell][color=#c8b898]Mana[/color]  [/cell][cell]%d[/cell][cell][color=#c8b898]Intelligence[/color]  [/cell][cell]%d   [/cell][cell][color=#c8b898]Armor[/color]  [/cell][cell]%d[/cell][cell][color=#c8b898]Damage[/color]  [/cell][cell]%s   [/cell][cell][color=#c8b898]Attack time[/color]  [/cell][cell]%.2fs[/cell][/table]\n[color=#a89880]Hero level %d   ·   Foes slain %d   ·   Day %d[/color]" % [
		Game.strength(), int(Game.max_hp()), Game.dexterity(), int(Game.max_mana()), Game.intelligence(), Game.armor(), dmg, Game.attack_interval(), Game.hero_level(), Game.kills, Game.day]

func _dmg_range() -> Array:
	var lo := 9999.0
	var hi := 0.0
	for i in 30:
		var d := Game.roll_weapon_damage()
		lo = min(lo, d)
		hi = max(hi, d)
	return [int(lo), int(hi)]

# --------------------------------------------------------------- quest log
func _build_quest_log() -> void:
	var v := _window("quests", "Journal", Vector2(860, 560))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	quest_list = VBoxContainer.new()
	quest_list.custom_minimum_size = Vector2(250, 0)
	h.add_child(quest_list)
	quest_detail = _rich(false)
	quest_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quest_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	quest_detail.mouse_filter = Control.MOUSE_FILTER_STOP
	h.add_child(quest_detail)

## v0.13: the codex - every lore book, letter and scroll you have read.
func codex_text() -> String:
	var s := "[font_size=26][color=#d8c8ff]Codex of the Western Reach[/color][/font_size]\n[color=#a89880]Vael, in the year 1328. Books, letters and scrolls you have read (%d of %d). Look for small reading tables with a candle.[/color]\n" % [Lore.found().size(), Lore.BOOKS.size()]
	for id in Lore.ORDER:
		if Lore.is_found(id):
			s += "\n[b][color=#f0c870]%s[/color][/b]\n%s\n" % [Lore.BOOKS[id]["title"], Lore.BOOKS[id]["text"]]
		else:
			s += "\n[color=#6a6258]- an entry you have not found yet -[/color]\n"
	return s

var lore_root: Control
var lore_title: Label
var lore_text: RichTextLabel
func open_lore(title: String, text: String) -> void:
	if lore_root == null:
		lore_root = _dim_root()
		var v := _center_box(lore_root, 760)
		lore_title = _title("", 30)
		v.add_child(lore_title)
		v.add_child(_divider())
		lore_text = _rich(false)
		lore_text.custom_minimum_size = Vector2(700, 400)
		lore_text.mouse_filter = Control.MOUSE_FILTER_STOP
		lore_text.add_theme_font_size_override("normal_font_size", 19)
		lore_text.add_theme_font_size_override("italics_font_size", 19)
		v.add_child(lore_text)
		var foot := HBoxContainer.new()
		foot.alignment = BoxContainer.ALIGNMENT_END
		v.add_child(foot)
		foot.add_child(_button("Close (Esc)", func(): close_lore(), 160))
	close_dialog()
	lore_title.text = title
	lore_text.text = text
	lore_text.scroll_to_line(0)
	lore_root.visible = true
	lore_root.move_to_front()
	if windows.has("quests") and windows["quests"].visible:
		_refresh_quests()

func close_lore() -> void:
	if lore_root:
		lore_root.visible = false
		Audio.play("bookClose", -6.0)

# --------------------------------------------------------------- chest
func _build_chest() -> void:
	var v := _window("chest", "Storage Chest", Vector2(560, 560), Vector2(60, 120))
	v.add_child(_label("Click or shift-click to take; shift-click pack items to store them. Drag to move or swap.", 15, "body", Color(0.7, 0.62, 0.5)))
	var grid := GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	v.add_child(grid)
	for i in Game.CHEST_SIZE:
		var sl := UIW.ItemSlot.new(60)
		sl.index = i
		sl.tip_owner = self
		sl.on_left = func(idx):
			if chest_piece:
				Game.chest_take(chest_piece.data["items"], idx)
				_refresh_chest()
		sl.on_right = sl.on_left
		sl.on_shift = sl.on_left
		sl.drag_src = "chest"
		grid.add_child(sl)
		chest_slots.append(sl)
	var h0 := HBoxContainer.new()
	h0.add_theme_constant_override("separation", 6)
	v.add_child(h0)
	h0.add_child(_button("Sort", func():
		if chest_piece:
			Game.sort_items(chest_piece.data["items"])
			_refresh_chest()))
	h0.add_child(_button("Take all", func():
		if chest_piece:
			var items: Array = chest_piece.data["items"]
			for i in items.size():
				if items[i] != null:
					Game.chest_take(items, i)
			_refresh_chest()))
	h0.add_child(_button("Stack matching", func():
		if chest_piece:
			chest_stack_matching()
			_refresh_chest()))
	var h := HBoxContainer.new()
	v.add_child(h)
	h.add_child(_button("Store all potions", func():
		if chest_piece == null:
			return
		for i in Game.INV_SIZE:
			var it = Game.inventory[i]
			if it != null and Game.base_of(it).get("consumable", false):
				Game.chest_store(chest_piece.data["items"], i)
		_refresh_chest()))
	h.add_child(_button("Store all unequipped gear", func():
		if chest_piece == null:
			return
		for i in Game.INV_SIZE:
			var it = Game.inventory[i]
			if it != null and not Game.base_of(it).get("consumable", false):
				Game.chest_store(chest_piece.data["items"], i)
		_refresh_chest()))

## Stores every pack stack that the chest already holds some of (Valheim's "place stacks").
func chest_stack_matching() -> int:
	if chest_piece == null:
		return 0
	var items: Array = chest_piece.data["items"]
	var have := {}
	for it in items:
		if it != null:
			have[it["base"]] = true
	var n := 0
	for i in Game.INV_SIZE:
		var it2 = Game.inventory[i]
		if it2 != null and have.has(it2["base"]) and Game.base_of(it2).get("stackable", false):
			if Game.chest_store(items, i):
				n += 1
	return n

func open_chest(c: BuildPiece) -> void:
	chest_piece = c
	open_window("chest")
	open_window("inventory")
	_refresh_chest()

func _refresh_chest() -> void:
	if chest_piece == null or not is_instance_valid(chest_piece):
		return
	var items: Array = chest_piece.data["items"]
	for i in chest_slots.size():
		var it = items[i] if i < items.size() else null
		chest_slots[i].set_item(it, icons.item_icon(it) if it != null else null)

# --------------------------------------------------------------- shop
func _build_shop() -> void:
	var v := _window("shop", "Tobin's Wares", Vector2(600, 760), Vector2(60, 60))
	v.add_child(_label("Click to buy. Click items in your pack to sell them.", 15, "body", Color(0.7, 0.62, 0.5)))
	var grid := GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	v.add_child(grid)
	for i in 32:   # v0.14: room for the backpack
		var sl := UIW.ItemSlot.new(62)
		sl.index = i
		sl.tip_owner = self
		sl.on_left = _buy
		sl.on_right = _buy
		grid.add_child(sl)
		shop_slots.append(sl)
	v.add_child(_divider())
	v.add_child(_label("Building materials", 20, "title", Color(0.9, 0.78, 0.55)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	h.add_child(_button("10 Wood — 25g", func(): _buy_res(10, 0, 25)))
	h.add_child(_button("10 Stone — 35g", func(): _buy_res(0, 10, 35)))
	h.add_child(_button("Sell 10 Wood — 10g", func(): _sell_res(10, 0, 10)))
	h.add_child(_button("Sell 10 Stone — 14g", func(): _sell_res(0, 10, 14)))

func open_shop() -> void:
	close_dialog()
	if shop_stock.is_empty() or int(Game.flags.get("shop_day", -1)) != Game.day:
		_restock()
	open_window("shop")
	open_window("inventory")
	_refresh_shop()
	_refresh_inventory()

func _restock() -> void:
	Game.flags["shop_day"] = Game.day
	shop_stock = [Game.make_item("potion_health", 0, 5), Game.make_item("potion_mana", 0, 5), Game.make_item("helm", 0), Game.make_item("leather", 0),
		Game.make_item("crossbow", 0), Game.make_item("staff", 0), Game.make_item("badge_shield", 0),
		Game.make_item("leather_gloves", 0), Game.make_item("leather_boots", 0), Game.make_item("antidote", 0, 3)]
	var lvl := 1 + Game.hero_level() / 3
	for i in 6:
		shop_stock.append(Game.roll_loot(lvl + 1, 0.35))
	# v0.8: crafting supplies worth spending gold on
	shop_stock.append(Game.make_item("iron_ingot", 0, 8))
	shop_stock.append(Game.make_item("hide", 0, 6))
	shop_stock.append(Game.make_item("coal", 0, 12))
	shop_stock.append(Game.make_item("bolts", 0, 40))
	if Game.bag_tier < 1:
		shop_stock.append(Game.make_item("pack_leather"))
	if Game.flags.get("unlock_tobin_backroom", false):
		# the back room, opened when you returned his ledger
		for b in ["steel_ingot", "silver_ingot"]:
			shop_stock.append(Game.make_item(b, 0, 5))
		for b in ["ruby", "sapphire", "emerald"]:
			shop_stock.append(Game.make_item(b, 0, 2))
		shop_stock.append(Game.make_item("potion_greater", 0, 3))
		shop_stock.append(Game.roll_loot(lvl + 2, 0.9))

func _refresh_shop() -> void:
	for i in shop_slots.size():
		var it = shop_stock[i] if i < shop_stock.size() else null
		shop_slots[i].set_item(it, icons.item_icon(it) if it != null else null)
		shop_slots[i].price = Game.buy_value(it) if it != null else -1

func _buy(i: int) -> void:
	if i >= shop_stock.size():
		return
	var it: Dictionary = shop_stock[i]
	var stack: bool = Game.base_of(it).get("stackable", false)
	var one := it.duplicate(true)
	if stack:
		one["count"] = 1
	var price := Game.buy_value(one)
	if Game.gold < price:
		notify("Not enough gold.", Color(1, 0.5, 0.4))
		Audio.play("ui_error_004", -6.0, 0.0)
		return
	if Game.add_item(one):
		Game.add_gold(-price)
		Audio.play("handleCoins", -4.0)
		if stack:
			it["count"] = int(it["count"]) - 1
			if int(it["count"]) <= 0:
				shop_stock.remove_at(i)
		else:
			shop_stock.remove_at(i)
	_refresh_shop()

func _sell(i: int) -> void:
	var it = Game.inventory[i]
	if it == null:
		return
	if Game.base_of(it).get("quest_item", false):
		notify("Someone is waiting for that - take it back to them.", Color(1, 0.7, 0.4))
		return
	var v := Game.sell_value(it)
	Game.inventory[i] = null
	Game.add_gold(v)
	Audio.play("handleCoins", -4.0)
	notify("Sold %s for %d gold" % [it["name"], v], Color(1, 0.85, 0.4))
	Game.inventory_changed.emit()

func _buy_res(w: int, s: int, g: int) -> void:
	if Game.gold < g:
		notify("Not enough gold.", Color(1, 0.5, 0.4))
		return
	Game.add_gold(-g)
	Game.add_resources(w, s)
	Audio.play("item_wood_01" if w > 0 else "item_stone_01", -4.0)

func _sell_res(w: int, s: int, g: int) -> void:
	if Game.wood < w or Game.stone < s:
		notify("You don't have that much.", Color(1, 0.5, 0.4))
		return
	Game.add_resources(-w, -s)
	Game.add_gold(g)
	Audio.play("handleCoins", -4.0)

# --------------------------------------------------------------- crafting
## [label, cost (wood/stone/gold and item bases), result base, tab, count, rarity]
const RECIPES := [
	["Health Potion ×2", {"wood": 1, "gold": 10}, "potion_health", "Alchemy", 2, 0],
	["Mana Potion ×2", {"wood": 1, "gold": 10}, "potion_mana", "Alchemy", 2, 0],
	["Herbal Health Potion ×2", {"herb": 2}, "potion_health", "Alchemy", 2, 0],
	["Mushroom Mana Potion ×2", {"mushroom": 2, "berries": 1}, "potion_mana", "Alchemy", 2, 0],
	["Greater Health Potion ×2", {"herb": 3, "mushroom": 1}, "potion_greater", "Alchemy", 2, 0],
	["Draught of Mending ×2", {"herb": 2, "berries": 2}, "potion_mending", "Alchemy", 2, 0],
	["Moonpetal Elixir ×2", {"moonpetal": 2, "mushroom": 1}, "potion_clarity", "Alchemy", 2, 0],
	["Hunter's Leathers", {"hide": 4, "gold": 10}, "hunter_leathers", "Crafting", 1, 1],
	["Bone Helm", {"bone": 4, "hide": 1}, "bone_helm", "Crafting", 1, 1],
	["Bone Hatchet (+wood when chopping)", {"bone": 2, "wood": 2}, "bone_hatchet", "Crafting", 1, 0],
	["Bone Pick (+stone when mining)", {"bone": 2, "stone": 2}, "bone_pick", "Crafting", 1, 0],
	["Fletched Bolts ×20 (+30% ranged)", {"feather": 2, "wood": 1}, "bolts", "Crafting", 20, 0],
	["Seed Pouch ×3", {"wheat": 1, "gold": 2}, "seeds", "Crafting", 3, 0],
	["Oaken Round Shield (Magic)", {"wood": 8, "stone": 2}, "round_shield", "Crafting", 1, 1],
	["Hunter's Crossbow (Magic)", {"wood": 10, "gold": 20}, "crossbow", "Crafting", 1, 1],
	["Hardwood Longbow (Rare)", {"hardwood": 3, "feather": 3, "hide": 1}, "bow", "Crafting", 1, 2],
	["Ashwood Staff (Magic)", {"wood": 10, "gold": 25}, "staff", "Crafting", 1, 1],
	["Stonebound Helm (Magic)", {"stone": 10, "gold": 30}, "helm", "Crafting", 1, 1],
	["Gem-set Ring (Rare)", {"gem": 2, "gold": 20}, "ring", "Crafting", 1, 2],
	["Spidersilk Mantle (Rare)", {"spider_silk": 5, "hide": 2}, "silk_mantle", "Crafting", 1, 2],
	# ---- v0.18: hands and feet
	["Leather Gloves (Magic)", {"hide": 2, "gold": 6}, "leather_gloves", "Crafting", 1, 1],
	["Leather Boots (Magic)", {"hide": 3, "gold": 6}, "leather_boots", "Crafting", 1, 1],
	["Thief's Gloves (Magic)", {"hide": 2, "spider_silk": 2, "gold": 15}, "thief_gloves", "Crafting", 1, 1],
	["Traveller's Boots (Magic)", {"hide": 3, "feather": 2, "gold": 15}, "travel_boots", "Crafting", 1, 1],
	["Iron Gauntlets (Magic)", {"iron_ingot": 3, "hide": 1}, "iron_gauntlets", "Crafting", 1, 1],
	["Iron-shod Boots (Magic)", {"iron_ingot": 3, "hide": 2}, "iron_boots", "Crafting", 1, 1],
	["Steel Gauntlets (Rare)", {"steel_ingot": 3, "hide": 1}, "steel_gauntlets", "Crafting", 1, 2],
	["Steel Greaves (Rare)", {"steel_ingot": 3, "hide": 2}, "steel_greaves", "Crafting", 1, 2],
	["Antidote ×2", {"herb": 1, "berries": 1, "mushroom": 1}, "antidote", "Alchemy", 2, 0],
	["Tower Shield (Rare)", {"wood": 10, "stone": 12, "gold": 60}, "tower_shield", "Crafting", 1, 2],
	# ---- v0.4: lights and more alchemy at the bench
	["Torch ×3 (carry for light: L)", {"wood": 1, "coal": 1}, "torch", "Crafting", 3, 0],
	["Torch ×2 (no coal)", {"wood": 2, "hide": 1}, "torch", "Crafting", 2, 0],
	["Stoneskin Draught ×2", {"herb": 2, "bone": 1, "stone": 2}, "potion_stoneskin", "Alchemy", 2, 0],
	# ---- v0.14: bigger packs (right-click the backpack to use it)
	["Leather Backpack (48 pack slots)", {"hide": 6, "gold": 20}, "pack_leather", "Crafting", 1, 0],
	["Reinforced Backpack (56 slots)", {"hide": 8, "iron_ingot": 4}, "pack_reinforced", "Crafting", 1, 0],
	["Silk-lined Rucksack (64 slots)", {"spider_silk": 6, "hide": 6, "iron_ingot": 4}, "pack_rucksack", "Crafting", 1, 0],
	["Elixir of Might", {"ruby": 1, "herb": 2, "moonpetal": 1}, "potion_might", "Alchemy", 1, 0],
	["Quicksilver Tonic", {"silver_ore": 1, "berries": 2, "mushroom": 1}, "potion_swift", "Alchemy", 1, 0],
	["Troll-blood Tonic ×2", {"raw_meat": 1, "moonpetal": 1, "herb": 1}, "potion_regen", "Alchemy", 2, 0],
	["Everglow Orb (magic light)", {"silver_ingot": 1, "sapphire": 1, "moonpetal": 2}, "everglow", "Alchemy", 1, 0],
	# ---- v0.4: the smelter
	["Copper Ingot", {"copper_ore": 2, "coal": 1}, "copper_ingot", "Smelting", 1, 0],
	["Bronze Ingot ×2 (copper + tin)", {"copper_ore": 2, "tin_ore": 1, "coal": 1}, "bronze_ingot", "Smelting", 2, 0],
	["Iron Ingot", {"iron_ore": 2, "coal": 1}, "iron_ingot", "Smelting", 1, 0],
	["Steel Ingot (iron + coal)", {"iron_ingot": 2, "coal": 2}, "steel_ingot", "Smelting", 1, 0],
	["Silver Ingot", {"silver_ore": 2, "coal": 1}, "silver_ingot", "Smelting", 1, 0],
	["Charcoal ×2 (burn wood)", {"wood": 4}, "coal", "Smelting", 2, 0],
	# ---- v0.4: the forge - weapons
	["Bronze Sword", {"bronze_ingot": 3, "wood": 1}, "bronze_sword", "Weapons", 1, 0],
	["Iron Sword", {"iron_ingot": 3, "wood": 1}, "iron_sword", "Weapons", 1, 0],
	["Iron War Axe", {"iron_ingot": 4, "wood": 2}, "iron_waraxe", "Weapons", 1, 0],
	["Steel Longsword", {"steel_ingot": 3, "hide": 1}, "steel_sword", "Weapons", 1, 0],
	["Steel Greatsword", {"steel_ingot": 5, "hide": 2}, "steel_greatsword", "Weapons", 1, 0],
	["Silver Dagger (bane of the dead)", {"silver_ingot": 2, "iron_ingot": 1}, "silver_dagger", "Weapons", 1, 1],
	["Iron-tipped Bolts ×30", {"iron_ingot": 1, "feather": 2, "wood": 1}, "bolts", "Weapons", 30, 0],
	# ---- armour
	["Bronze Helm", {"bronze_ingot": 3}, "bronze_helm", "Armour", 1, 0],
	["Bronze Cuirass", {"bronze_ingot": 5, "hide": 2}, "bronze_cuirass", "Armour", 1, 0],
	["Iron Greathelm", {"iron_ingot": 3, "hide": 1}, "iron_greathelm", "Armour", 1, 0],
	["Iron Chainmail", {"iron_ingot": 6, "hide": 2}, "iron_mail", "Armour", 1, 0],
	["Iron-bound Shield", {"iron_ingot": 4, "wood": 3}, "iron_shield", "Armour", 1, 0],
	["Steel Helm", {"steel_ingot": 3, "hide": 1}, "steel_helm", "Armour", 1, 0],
	["Steel Plate", {"steel_ingot": 7, "hide": 3}, "steel_plate", "Armour", 1, 0],
	["Silver Ruby Ring (Rare)", {"silver_ingot": 1, "ruby": 1}, "silver_ring", "Armour", 1, 2],
	["Silver Sapphire Amulet (Rare)", {"silver_ingot": 2, "sapphire": 1}, "silver_amulet", "Armour", 1, 2],
	["Emerald Amulet (Rare)", {"silver_ingot": 1, "emerald": 2}, "amulet", "Armour", 1, 2],
	# ---- tools and lights
	["Bronze Pickaxe (mines iron)", {"bronze_ingot": 2, "wood": 2}, "bronze_pick", "Tools", 1, 0],
	["Bronze Hatchet", {"bronze_ingot": 2, "wood": 2}, "bronze_hatchet", "Tools", 1, 0],
	["Iron Pickaxe (mines silver & gems)", {"iron_ingot": 3, "wood": 2}, "iron_pick", "Tools", 1, 0],
	["Iron Woodaxe", {"iron_ingot": 3, "wood": 2}, "iron_woodaxe", "Tools", 1, 0],
	["Iron Shovel (levels homesites)", {"iron_ingot": 2, "wood": 2}, "iron_shovel", "Tools", 1, 0],
	["Steel Pickaxe", {"steel_ingot": 3, "hardwood": 1}, "steel_pick", "Tools", 1, 0],
	["Lantern", {"iron_ingot": 1, "copper_ingot": 1, "coal": 1}, "lantern", "Tools", 1, 0],
]
## Which tabs each bench offers (v0.4).
const BENCH_TABS := {"bench": ["Crafting", "Alchemy"], "workbench": ["Crafting", "Alchemy"], "smelter": ["Smelting"], "forge": ["Weapons", "Armour", "Tools"], "salvage": ["Dismantle"]}
const BENCH_TITLES := {"bench": "Crafting Bench: gear, lights and potions", "workbench": "Field Workbench: gear, lights and potions", "smelter": "Smelter: ore and coal into ingots", "forge": "Forge & Anvil: metal weapons, armour and tools",
	"salvage": "Dismantling Bench: break crafted gear back into materials (about half of what it took)"}
var craft_bench := "bench"
var craft_piece: BuildPiece
var home_box: RichTextLabel
var home_up_btn: Button

func _refresh_home_box() -> void:
	if home_box == null or world == null or world.siege == null:
		return
	var t := Siege.home_tier()
	var txt := "[color=#f0c870]Home: %s[/color] (tier %d/4)" % [Siege.tier_name(), t]
	if not Game.craft_storage.is_empty():
		txt += "   [color=#9fd8a0]· crafting from %d nearby chest%s[/color]" % [Game.craft_storage.size(), "" if Game.craft_storage.size() == 1 else "s"]
	if t < 4:
		var nx: Dictionary = Siege.TIERS[t]
		txt += "\n[color=#c8b898]Next: %s - %s[/color]\n[color=#e8c060]Costs %s[/color]" % [nx["name"], nx["desc"], GameUI.cost_text(nx["cost"])]
		home_up_btn.disabled = not GameUI.cost_ok(nx["cost"])
		home_up_btn.text = "Upgrade to %s" % nx["name"]
	else:
		home_up_btn.disabled = true
		home_up_btn.text = "Fully upgraded"
	# v0.16: who's guarding it, and the last raid
	var sg: Siege = world.siege
	var names := []
	for c in sg.garrisoned():
		names.append((c as Actor).display_name)
	txt += "\n[color=#9fc8e8]Garrison: %d hired guard%s (%d gold/day)%s[/color]" % [Siege.hired_count(), "" if Siege.hired_count() == 1 else "s", Siege.hired_count() * Siege.GUARD_UPKEEP, (", " + ", ".join(names)) if not names.is_empty() else ""]
	var rlog: Array = Game.flags.get("raid_log", [])
	if not rlog.is_empty():
		txt += "\n[color=#a89880]%s[/color]" % String(rlog[0])
	home_box.text = txt
var craft_title: Label

## Hearth / campfire meals: [result, ingredients]
const COOKING := [
	["roast_meat", {"raw_meat": 1}],
	["herbal_tea", {"herb": 2}],
	["mushroom_soup", {"mushroom": 2, "carrot": 1}],
	["hearty_stew", {"raw_meat": 1, "carrot": 1, "turnip": 1}],
	["berry_tart", {"berries": 3, "wheat": 1, "apple": 1}],
	["hunters_feast", {"raw_meat": 2, "pumpkin": 1, "apple": 1, "herb": 1}],
	["meat_pie", {"raw_meat": 1, "wheat": 1, "carrot": 1}],
	["apple_pie", {"apple": 2, "wheat": 1, "berries": 1}],
	["roast_veg", {"carrot": 1, "turnip": 1, "pumpkin": 1}],
	["pumpkin_soup", {"pumpkin": 1, "herb": 1, "mushroom": 1}],
	["miners_breakfast", {"raw_meat": 1, "mushroom": 1, "apple": 1, "wheat": 1}],
]
var craft_tab := "Crafting"
var craft_tab_btns := {}
var cook_list: VBoxContainer
var buff_box: HBoxContainer
var buff_t := 0.0

static func cost_ok(cost: Dictionary) -> bool:
	for k in cost:
		if k in ["wood", "stone", "gold"]:
			continue
		if Game.avail(k) < int(cost[k]):
			return false
	return Game.can_afford(cost)

static func pay_cost(cost: Dictionary) -> void:
	for k in cost:
		if not (k in ["wood", "stone", "gold"]):
			Game.take(k, int(cost[k]))
	Game.pay(cost)

static func cost_text(cost: Dictionary) -> String:
	var cs := []
	for k in cost:
		var nm: String = k if k in ["wood", "stone", "gold"] else Game.BASES[k]["name"]
		var have := ""
		if not (k in ["wood", "stone", "gold"]):
			have = " (%d)" % Game.avail(k)
		cs.append("%d %s%s" % [cost[k], nm.to_lower(), have])
	return ", ".join(cs)

func _build_crafting() -> void:
	var v := _window("crafting", "Crafting", Vector2(600, 700), Vector2(70, 100))
	craft_title = _label("Timber, stone, hunting spoils and herbs become gear, tools and potions.", 16, "body", Color(0.85, 0.75, 0.55))
	v.add_child(craft_title)
	var tabs := HBoxContainer.new()
	for t in ["Crafting", "Alchemy", "Smelting", "Weapons", "Armour", "Tools", "Dismantle"]:
		var tt: String = t
		var b := _button(t, func():
			craft_tab = tt
			_refresh_crafting(), 140)
		b.toggle_mode = true
		tabs.add_child(b)
		craft_tab_btns[t] = b
	v.add_child(tabs)
	home_box = _rich(true)
	home_box.add_theme_font_size_override("normal_font_size", 15)
	v.add_child(home_box)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	v.add_child(hb)
	home_up_btn = _button("Upgrade home", func():
		var why: String = world.siege.upgrade_home()
		if why != "":
			notify(why, Color(1, 0.55, 0.4))
		_refresh_crafting(), 200)
	hb.add_child(home_up_btn)
	hb.add_child(_button("Repair defences", func():
		var n: int = world.siege.repair_all(craft_piece.global_position if craft_piece and is_instance_valid(craft_piece) else world.player.global_position)
		notify("Repaired %d defences." % n if n > 0 else "Nothing nearby needs repairs (or you lack wood/stone).", Color(0.8, 0.95, 0.7))
		_refresh_crafting(), 180))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(560, 470)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	craft_list = VBoxContainer.new()
	craft_list.add_theme_constant_override("separation", 6)
	craft_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(craft_list)

func open_crafting(b: BuildPiece) -> void:
	craft_piece = b
	# v0.15: at a Homestead or better, every bench crafts from the chests within 20 m
	Game.craft_storage = world.siege.storage_near(b.global_position) if (b != null and world and world.siege) else []
	craft_bench = b.def_id if b != null and BENCH_TABS.has(b.def_id) else "bench"
	var tabs: Array = BENCH_TABS[craft_bench]
	if not (craft_tab in tabs):
		craft_tab = tabs[0]
	for t in craft_tab_btns:
		craft_tab_btns[t].visible = t in tabs
	if craft_title:
		craft_title.text = BENCH_TITLES[craft_bench]
	open_window("crafting")
	_refresh_crafting()

func _refresh_crafting() -> void:
	for c in craft_list.get_children():
		c.queue_free()
	_refresh_home_box()
	for t in craft_tab_btns:
		craft_tab_btns[t].button_pressed = t == craft_tab
	if craft_tab == "Dismantle":
		_refresh_dismantle()
		return
	for r in RECIPES:
		if r[3] != craft_tab:
			continue
		var h := HBoxContainer.new()
		var ic := TextureRect.new()
		ic.texture = icons.get_icon(r[2])
		ic.custom_minimum_size = Vector2(44, 44)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		h.add_child(ic)
		var cost: Dictionary = Siege.tier_cost(r[1])
		var ok := cost_ok(cost)
		var l := _label("%s\n%s" % [r[0], cost_text(cost)], 15, "body", Color(0.93, 0.88, 0.78) if ok else Color(0.6, 0.5, 0.45))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		var rr: Array = r
		var b := _button("Craft", func(): craft(rr))
		b.disabled = not ok
		h.add_child(b)
		craft_list.add_child(h)

func craft(r: Array) -> bool:
	var cost: Dictionary = Siege.tier_cost(r[1])
	if not cost_ok(cost):
		return false
	var base: String = r[2]
	var it: Dictionary
	var n: int = r[4] if r.size() > 4 else 1
	if Game.BASES[base].get("stackable", false) or Game.BASES[base].get("tool", "") != "" or Game.BASES[base].has("bag"):
		it = Game.make_item(base, 0, n)
	else:
		# v0.15: better workshops make better gear (+item level per tier, +1 rarity from a Holdfast)
		var t := Siege.home_tier()
		var rar: int = (r[5] if r.size() > 5 else 1) + (1 if t >= 3 else 0)
		it = Game.make_item(base, mini(rar, 3), 1, 2 + Game.hero_level() / 3 + (t - 1) * 2)
	if Game.add_item(it):
		pay_cost(cost)
		Game.flags["crafted"] = int(Game.flags.get("crafted", 0)) + 1
		Audio.play("build_wood", -2.0)
		notify("Crafted " + it["name"], Game.item_color(it))
		_refresh_crafting()
		return true
	return false

# --------------------------------------------------------------- dismantling (v0.8)
## The recipe that made this kind of gear, or [] if it can't be broken down.
static func salvage_recipe(it) -> Array:
	if it == null:
		return []
	var b: Dictionary = Game.base_of(it)
	if b.get("stackable", false) or b.get("quest_item", false):
		return []
	for r in RECIPES:
		if r[2] == it["base"] and int(r[4] if r.size() > 4 else 1) == 1:
			return r
	return []

## About half of each ingredient, rounded down; the main material (the biggest) always gives at least 1.
## Gold spent on a recipe never comes back.
static func salvage_yield(it) -> Dictionary:
	var r := salvage_recipe(it)
	if r.is_empty():
		return {}
	var cost: Dictionary = r[1]
	var main := ""
	for k in cost:
		if k != "gold" and (main == "" or int(cost[k]) > int(cost[main])):
			main = k
	var out := {}
	for k in cost:
		if k == "gold":
			continue
		var n := int(cost[k]) / 2
		if k == main:
			n = maxi(n, 1)
		if n > 0:
			out[k] = n
	return out

static func salvage_text(y: Dictionary) -> String:
	var bits := []
	for k in y:
		bits.append("%d %s" % [y[k], (k if k in ["wood", "stone"] else Game.BASES[k]["name"]).to_lower()])
	return ", ".join(bits)

## Breaks down the item in pack slot `i`. Returns what it gave (empty if nothing happened).
static func dismantle(i: int) -> Dictionary:
	var it = Game.inventory[i]
	var y := salvage_yield(it)
	if y.is_empty():
		return {}
	Game.inventory[i] = null
	for k in y:
		if k == "wood" or k == "stone":
			Game.add_resources(int(y[k]) if k == "wood" else 0, int(y[k]) if k == "stone" else 0)
		else:
			var m := Game.make_item(k, 0, int(y[k]))
			if not Game.add_item(m) and Game.world:
				Game.world.drop_item(Game.world.player.global_position, m)
	Game.flags["dismantled"] = int(Game.flags.get("dismantled", 0)) + 1
	Game.inventory_changed.emit()
	return y

func _refresh_dismantle() -> void:
	var any := false
	for i in Game.inventory.size():
		var it = Game.inventory[i]
		var y := salvage_yield(it)
		if y.is_empty():
			continue
		any = true
		var h := HBoxContainer.new()
		var ic := TextureRect.new()
		ic.texture = icons.item_icon(it)
		ic.custom_minimum_size = Vector2(44, 44)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		h.add_child(ic)
		var warn := "  (Legendary!)" if int(it.get("rarity", 0)) >= 3 else ""
		var l := _label("%s%s\nGives back: %s" % [it["name"], warn, salvage_text(y)], 15, "body", Game.item_color(it))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		var idx := i
		h.add_child(_button("Dismantle", func():
			var got := dismantle(idx)
			if not got.is_empty():
				Audio.play("mine", -4.0, 0.2)
				notify("Dismantled: got " + salvage_text(got), Color(0.8, 0.9, 1.0))
			_refresh_crafting()))
		craft_list.add_child(h)
	if not any:
		craft_list.add_child(_label("Nothing in your pack can be broken down. Crafted weapons, armour, tools and trinkets can.", 15, "body", Color(0.7, 0.62, 0.5)))

# --------------------------------------------------------------- cooking
func _build_cooking() -> void:
	var v := _window("cooking", "Cooking at the Fire", Vector2(600, 640), Vector2(70, 110))
	v.add_child(_label("Meals heal and give a timed buff (shown under your health orb). Eat from the pack: right-click.", 15, "body", Color(0.7, 0.62, 0.5)))
	cook_list = VBoxContainer.new()
	cook_list.add_theme_constant_override("separation", 8)
	v.add_child(cook_list)

func open_cooking(_f: BuildPiece) -> void:
	open_window("cooking")
	_refresh_cooking()

static func buff_text(b: Dictionary) -> String:
	var bits := []
	if b.has("heal"):
		bits.append("+%d HP" % int(b["heal"]))
	if b.has("mana"):
		bits.append("+%d mana" % int(b["mana"]))
	if b.has("buff"):
		var bf: Array = b["buff"]
		var mods: Dictionary = bf[3]
		var ms := []
		for m in mods:
			ms.append(Game.BUFF_LABELS[m] % mods[m] if Game.BUFF_LABELS.has(m) else "%s %s" % [m, mods[m]])
		bits.append("%s for %d:%02d: %s" % [bf[1], int(bf[2]) / 60, int(bf[2]) % 60, ", ".join(ms)])
	return "  ·  ".join(bits)

func _refresh_cooking() -> void:
	if cook_list == null:
		return
	for c in cook_list.get_children():
		c.queue_free()
	for r in COOKING:
		var base: String = r[0]
		var b: Dictionary = Game.BASES[base]
		var h := HBoxContainer.new()
		var ic := TextureRect.new()
		ic.texture = icons.get_icon(base)
		ic.custom_minimum_size = Vector2(48, 48)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		h.add_child(ic)
		var ok := cost_ok(r[1])
		var l := _rich(true)
		l.custom_minimum_size = Vector2(380, 0)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.add_theme_font_size_override("normal_font_size", 15)
		l.text = "[b][color=%s]%s[/color][/b]  (have %d)\n%s\n[color=#9fd08a]%s[/color]" % ["#f0d8a8" if ok else "#8a7a6a", b["name"], Game.count_item(base), cost_text(r[1]), buff_text(b)]
		h.add_child(l)
		var rr: Array = r
		var btn := _button("Cook", func(): cook(rr))
		btn.disabled = not ok
		h.add_child(btn)
		cook_list.add_child(h)

func cook(r: Array) -> bool:
	if not cost_ok(r[1]):
		return false
	var it := Game.make_item(r[0], 0, 1)
	if not Game.add_item(it):
		return false
	pay_cost(r[1])
	Audio.play("fire", -6.0, 0.0)
	Game.flags["cooked"] = int(Game.flags.get("cooked", 0)) + 1
	notify("Cooked " + it["name"], Color(1.0, 0.85, 0.55))
	_refresh_cooking()
	return true

# --------------------------------------------------------------- buffs on the HUD
func _refresh_buffs() -> void:
	if buff_box == null:
		return
	var ids := []
	for id in Game.buffs:
		if Game.buff_left(id) > 0.0:
			ids.append(id)
	while buff_box.get_child_count() > ids.size():
		var c := buff_box.get_child(buff_box.get_child_count() - 1)
		buff_box.remove_child(c)
		c.queue_free()
	while buff_box.get_child_count() < ids.size():
		var pc := PanelContainer.new()
		var sb := Game.panel_style(0.85)
		sb.set_content_margin_all(4)
		pc.add_theme_stylebox_override("panel", sb)
		var hb := HBoxContainer.new()
		var ic := TextureRect.new()
		ic.custom_minimum_size = Vector2(30, 30)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hb.add_child(ic)
		hb.add_child(_label("", 14, "bold", Color(0.85, 1.0, 0.75)))
		pc.add_child(hb)
		pc.mouse_filter = Control.MOUSE_FILTER_PASS
		buff_box.add_child(pc)
	for i in ids.size():
		var id: String = ids[i]
		var b: Dictionary = Game.buffs[id]
		var pc := buff_box.get_child(i) as PanelContainer
		var hb := pc.get_child(0)
		var src := ""
		for k in Game.BASES:
			var bf = Game.BASES[k].get("buff")
			if bf != null and bf[0] == id:
				src = k
				break
		(hb.get_child(0) as TextureRect).texture = icons.get_icon(src) if src != "" else null
		var left := Game.buff_left(id)
		(hb.get_child(1) as Label).text = "%s %d:%02d" % [b["name"], int(left) / 60, int(left) % 60]
		var ms := []
		for m in b["mods"]:
			ms.append(Game.BUFF_LABELS[m] % b["mods"][m] if Game.BUFF_LABELS.has(m) else "%s %s" % [m, b["mods"][m]])
		pc.tooltip_text = "%s\n%s" % [b["name"], ", ".join(ms)]

# --------------------------------------------------------------- dialogue
func _build_dialog() -> void:
	dialog_panel = PanelContainer.new()
	var sb := Game.panel_style(0.95)
	sb.set_content_margin_all(18)
	sb.set_border_width_all(3)
	dialog_panel.add_theme_stylebox_override("panel", sb)
	dialog_panel.position = Vector2(800 - 420, 900 - 330)
	dialog_panel.custom_minimum_size = Vector2(840, 0)
	dialog_panel.visible = false
	root.add_child(dialog_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	dialog_panel.add_child(v)
	dialog_name = _label("", 26, "title", Color(0.98, 0.82, 0.5))
	v.add_child(dialog_name)
	dialog_text = _rich(true)
	dialog_text.add_theme_font_size_override("normal_font_size", 20)
	v.add_child(dialog_text)
	dialog_text.custom_minimum_size = Vector2(800, 0)
	dialog_opts = HFlowContainer.new()
	dialog_opts.add_theme_constant_override("h_separation", 10)
	dialog_opts.add_theme_constant_override("v_separation", 8)
	v.add_child(dialog_opts)
	_build_board()

## v0.3.1: the quest board gets its own fixed-size, readable window instead of the dialogue bar.
func _build_board() -> void:
	board_panel = PanelContainer.new()
	var sb := Game.panel_style(0.96)
	sb.set_content_margin_all(20)
	sb.set_border_width_all(3)
	board_panel.add_theme_stylebox_override("panel", sb)
	board_panel.position = Vector2(390, 80)
	board_panel.custom_minimum_size = Vector2(820, 680)
	board_panel.size = Vector2(820, 680)
	board_panel.visible = false
	root.add_child(board_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	board_panel.add_child(v)
	v.add_child(_title("Hearthvale Quest Board", 30))
	v.add_child(_label("Bounties posted by the villagers. Rewards are paid the moment the job is done.", 18, "body", Color(0.85, 0.8, 0.7)))
	v.add_child(_divider())
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	board_list = VBoxContainer.new()
	board_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_list.add_theme_constant_override("separation", 8)
	sc.add_child(board_list)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(foot)
	foot.add_child(_button("Close (Esc)", close_board, 160))

## rows: [{title, reward, status, take: Callable or null}]
func open_board(rows: Array) -> void:
	close_dialog()
	for c in board_list.get_children():
		c.queue_free()
	board_text = ""
	for r in rows:
		var card := PanelContainer.new()
		var cs := StyleBoxFlat.new()
		cs.bg_color = Color(0.2, 0.15, 0.1, 0.9)
		cs.set_border_width_all(1)
		cs.border_color = Color(0.55, 0.42, 0.25)
		cs.set_corner_radius_all(4)
		cs.set_content_margin_all(10)
		card.add_theme_stylebox_override("panel", cs)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		card.add_child(h)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(col)
		col.add_child(_label(str(r["title"]), 22, "title", Color(0.98, 0.82, 0.5)))
		var obj := _label(str(r["objective"]), 18)
		obj.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(obj)
		col.add_child(_label(str(r["reward"]), 17, "body", Color(0.92, 0.76, 0.38)))
		if str(r["status"]) != "":
			col.add_child(_label(str(r["status"]), 17, "body", Color(0.56, 0.82, 0.54)))
		if r.get("take") is Callable:
			var b := _button("Take bounty", r["take"], 150)
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(b)
		board_list.add_child(card)
		board_text += "%s | %s | %s | %s\n" % [r["title"], r["objective"], r["reward"], r["status"]]
	board_panel.visible = true
	Audio.play("bookOpen", -6.0)

func close_board() -> void:
	if board_panel and board_panel.visible:
		board_panel.visible = false

func open_dialog(who: String, text: String, opts: Array) -> void:
	dialog_name.text = who
	dialog_text.text = text
	for c in dialog_opts.get_children():
		c.queue_free()
	for o in opts:
		dialog_opts.add_child(_button(o[0], o[1]))
	dialog_panel.visible = true
	_fit_dialog()
	Audio.play("bookOpen", -6.0)
	# v0.7: the rich text lays out a frame later; refit so the first dialog of a session
	# doesn't measure the text one word per line and balloon off the top of the screen
	_fit_dialog_later()

func _fit_dialog() -> void:
	dialog_panel.size = Vector2(840, 0)
	dialog_panel.reset_size()
	dialog_panel.position.y = maxf(900 - 40 - dialog_panel.size.y, 20.0)

func _fit_dialog_later() -> void:
	for i in 3:
		await get_tree().process_frame
		if not dialog_panel.visible:
			return
		_fit_dialog()

func close_dialog() -> void:
	if dialog_panel.visible:
		dialog_panel.visible = false

# --------------------------------------------------------------- map
func _build_map() -> void:
	map_root = PanelContainer.new()
	var sb := Game.panel_style(0.97)
	sb.set_border_width_all(3)
	map_root.add_theme_stylebox_override("panel", sb)
	map_root.position = Vector2(300, 40)
	map_root.size = Vector2(1000, 820)
	map_root.visible = false
	root.add_child(map_root)
	var v := VBoxContainer.new()
	map_root.add_child(v)
	var t := _title("Map of the Vale  (M to close)", 24)
	v.add_child(t)
	bigmap = UIW.MapView.new()
	bigmap.follow = false
	bigmap.custom_minimum_size = Vector2(960, 750)
	bigmap.scale_px = 0.92
	bigmap.center = Vector2.ZERO
	v.add_child(bigmap)

# --------------------------------------------------------------- pause / settings / help
func _center_box(parent: Control, w: float) -> VBoxContainer:
	var p := PanelContainer.new()
	var sb := Game.panel_style(0.96)
	sb.set_content_margin_all(26)
	sb.set_border_width_all(3)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(w, 0)
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	p.resized.connect(func(): p.position = (Vector2(1600, 900) - p.size) * 0.5)
	return v

func _dim_root() -> Control:
	var c := ColorRect.new()
	c.color = Color(0, 0, 0, 0.55)
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.visible = false
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(c)
	return c

func _build_pause() -> void:
	pause_root = _dim_root()
	var v := _center_box(pause_root, 380)
	v.add_child(_title("Paused", 36))
	v.add_child(_divider())
	v.add_child(_button("Resume", func(): toggle_pause(false)))
	v.add_child(_button("Save Game", func():
		if NetSession.is_client():
			if NetSession.inst.save_character():
				notify("Your hero is saved (the world is saved by the host).", Color(0.7, 1, 0.7))
		elif Game.save_game():
			notify("Game saved.", Color(0.7, 1, 0.7))
		toggle_pause(false)))
	v.add_child(_button("Load Game", func():
		toggle_pause(false)
		title_action.emit("load")))
	v.add_child(_button("Unstuck (move to a safe spot)", func():
		toggle_pause(false)
		if world:
			world.unstuck()))
	skip_tut_btn = _button("Skip Tutorial", func():
		toggle_pause(false)
		if world and world.tutorial:
			world.tutorial.skip())
	v.add_child(skip_tut_btn)
	v.add_child(_button("Settings", func(): open_settings()))
	v.add_child(_button("Controls", func(): help_root.visible = true))
	v.add_child(_button("Quit to Title", func():
		toggle_pause(false)
		title_action.emit("title")))
	v.add_child(_button("Quit Game", func(): title_action.emit("quit")))

var skip_tut_btn: Button
func toggle_pause(on: bool) -> void:
	pause_root.visible = on
	if skip_tut_btn:
		skip_tut_btn.visible = Tutorial.active()
	get_tree().paused = on
	Audio.play("ui_open_002" if on else "ui_close_002", -6.0, 0.0)

var gfx_buttons: Array = []
func _build_settings() -> void:
	settings_root = _dim_root()
	var v := _center_box(settings_root, 560)
	v.add_child(_title("Settings", 34))
	v.add_child(_divider())
	v.add_child(_label("Graphics quality", 20, "title", Color(0.9, 0.78, 0.55)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	for i in 3:
		var lvl := i
		var b := _button(["Low", "Medium", "High"][i], func():
			Game.set_graphics(lvl)
			_refresh_gfx_buttons(), 150)
		b.toggle_mode = true
		h.add_child(b)
		gfx_buttons.append(b)
	var desc := _label("Low: no SSAO/glow, 2K shadows, sparse grass, 85% FSR scaling.\nMedium: SSAO, glow, 4K shadows, 2× MSAA.  High: + SSIL, volumetric fog, soft shadows, 4× MSAA, lush grass.", 14, "body", Color(0.65, 0.58, 0.48))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(desc)
	for row in [["Master volume", "master_volume"], ["Music volume", "music_volume"], ["Effects volume", "sfx_volume"]]:
		var hh := HBoxContainer.new()
		var l := _label(row[0], 18)
		l.custom_minimum_size = Vector2(180, 0)
		hh.add_child(l)
		var s := HSlider.new()
		s.min_value = 0.0
		s.max_value = 1.0
		s.step = 0.05
		s.value = Game.get(row[1])
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.custom_minimum_size = Vector2(0, 26)
		var prop: String = row[1]
		s.value_changed.connect(func(val):
			Game.set(prop, val)
			Audio.apply_volumes()
			Game.save_settings())
		hh.add_child(s)
		v.add_child(hh)
	var fs := CheckBox.new()
	fs.text = "Fullscreen"
	fs.button_pressed = Game.fullscreen
	fs.toggled.connect(func(on):
		Game.fullscreen = on
		Game.apply_window_mode()
		Game.save_settings())
	v.add_child(fs)
	var dn := CheckBox.new()
	dn.text = "Floating damage numbers"
	dn.button_pressed = Game.damage_numbers
	dn.toggled.connect(func(on):
		Game.damage_numbers = on
		Game.save_settings())
	v.add_child(dn)
	var ht := CheckBox.new()
	ht.text = "Show tips (contextual hint pop-ups)"
	ht.button_pressed = Game.hints_enabled
	ht.name = "TipsToggle"
	ht.toggled.connect(func(on):
		Game.hints_enabled = on
		if on:
			Game.flags.erase("hints_seen")
		Game.save_settings())
	v.add_child(ht)
	settings_tips = ht
	v.add_child(_button("Done", func(): settings_root.visible = false))
	_refresh_gfx_buttons()

func _refresh_gfx_buttons() -> void:
	for i in gfx_buttons.size():
		gfx_buttons[i].button_pressed = Game.graphics == i

var settings_tips: CheckBox
func open_settings() -> void:
	_refresh_gfx_buttons()
	if settings_tips:
		settings_tips.set_pressed_no_signal(Game.hints_enabled)
	settings_root.visible = true
	settings_root.move_to_front()

const CONTROLS_TEXT := """[b][color=#f0c870]Movement & combat[/color][/b]
Left-click ground: move (hold to keep walking)   ·   W A S D: move
Left-click enemy: attack   ·   Left-click NPC / loot / chest / door: interact
Right-click: cast the selected spell (Fireball or Heal) at the cursor
1-4: Power Strike, Volley, Fireball, Healing Light   ·   5-6: health / mana potion
Space: jump   ·   F: interact with the nearest thing   ·   Alt: show all loot names   ·   L: light / put away a torch, lantern or Everglow Orb
[b][color=#f0c870]Camera[/color][/b]
Q / E or middle-mouse drag: orbit   ·   Mouse wheel: zoom
[b][color=#f0c870]Party[/color][/b]
G: cycle formation (Wedge / Line / Column)   ·   T: cycle stance (Aggressive / Defensive / Passive / Hold)
P: party window - give Bryn and Elara weapons, armour and potions; set each one's stance and melee / ranged style
[b][color=#f0c870]Windows[/color][/b]
I or Tab: inventory   ·   K: character & skills   ·   J: quest log   ·   M: map   ·   Esc: pause
F5: quick save   ·   F9: quick load
[b][color=#f0c870]Building (your plot, its yard, and homesites)[/color][/b]
B: build mode   ·   Left-click: place   ·   Right-click / X: remove (full refund)
R: rotate   ·   PgUp / PgDn: build on upper / ground floor   ·   1-8: pick from the current tab
Outdoor pieces (smelter, forge, campfire, torch post...) go anywhere within 24 m of a home. With an Iron Shovel, stake a Homesite
(Outdoors tab) out in the wilds: it clears trees and rocks and levels a 20 x 20 m plot for a new home.
Click a tree to chop wood and a big rock to mine stone. Ore veins hold copper, tin, coal, iron, silver and gems -
iron needs a bronze pickaxe, silver and gems an iron one. Smelt ore at a Smelter, then forge gear and tools at the Forge.
[b][color=#f0c870]Living off the land[/color][/b]
Hunt deer, stags and birds for meat, leather, bone and feathers. Pick herbs, berries, mushrooms, vegetables and apples.
Click your hearth or a campfire to cook meals with timed buffs. Brew potions on the bench's Alchemy tab. Plant a Garden Bed (Outdoors tab).
[b][color=#f0c870]Exploring[/color][/b]
Castles, cemeteries, caves and abandoned houses have interiors: click their door to go in (and the EXIT door to leave).
Search cracked walls for secret rooms. Some places are on no map until you find them. Wanderers, good and bad, roam the roads,
and every few days a war band raids Hearthvale - or ask Captain Hale to sound the horn.
Stuck? Esc → Unstuck. The crypt has stairs back up, and a portal opens when the Warden falls."""

func _build_help() -> void:
	help_root = _dim_root()
	var v := _center_box(help_root, 900)
	v.add_child(_title("Controls", 34))
	var r := _rich(true)
	r.text = CONTROLS_TEXT
	r.add_theme_font_size_override("normal_font_size", 18)
	v.add_child(r)
	v.add_child(_button("Close", func(): help_root.visible = false))

# --------------------------------------------------------------- death
func _build_death() -> void:
	death_root = _dim_root()
	death_root.color = Color(0.15, 0, 0, 0.55)
	var v := _center_box(death_root, 460)
	v.add_child(_title("You Have Fallen", 40))
	var l := _label("Your companions drag you back to safety.\nYou will lose 10% of your gold.", 18)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	v.add_child(_button("Rise Again", func():
		death_root.visible = false
		if world:
			world.respawn()))
	v.add_child(_button("Load Last Save", func():
		death_root.visible = false
		title_action.emit("load")))

func show_death() -> void:
	death_root.visible = true
	death_root.move_to_front()

# --------------------------------------------------------------- title
var title_buttons: VBoxContainer
var continue_btn: Button
func _build_title() -> void:
	title_root = Control.new()
	title_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_root.visible = false
	root.add_child(title_root)
	var grad := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, 0.75), Color(0, 0, 0, 0.15), Color(0, 0, 0, 0.0)])
	gt.gradient = g
	gt.fill_from = Vector2(0, 0.5)
	gt.fill_to = Vector2(1, 0.5)
	grad.texture = gt
	grad.set_anchors_preset(Control.PRESET_FULL_RECT)
	grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_root.add_child(grad)
	var logo := _outlined(_label("HEARTHSIEGE", 96, "title", Color(1.0, 0.84, 0.52)), 14)
	logo.position = Vector2(110, 170)
	logo.add_theme_constant_override("shadow_offset_y", 6)
	logo.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	title_root.add_child(logo)
	var sub := _outlined(_label("A Tale of Vael", 34, "title", Color(0.95, 0.9, 0.8)), 8)
	sub.position = Vector2(118, 290)
	title_root.add_child(sub)
	title_buttons = VBoxContainer.new()
	title_buttons.position = Vector2(118, 360)
	title_buttons.custom_minimum_size = Vector2(320, 0)
	title_buttons.add_theme_constant_override("separation", 8)
	title_root.add_child(title_buttons)
	update_btn = _button("Update available", func(): _open_update(), 320)
	update_btn.visible = false
	update_btn.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
	title_buttons.add_child(update_btn)
	continue_btn = _button("Continue", func(): title_action.emit("continue"), 320)
	title_buttons.add_child(continue_btn)
	title_buttons.add_child(_button("New Game", func(): _open_new_game(), 320))
	title_buttons.add_child(_button("Co-op (Host / Join)", func(): _open_coop(), 320))
	title_buttons.add_child(_button("Settings", func(): open_settings(), 320))
	title_buttons.add_child(_button("Backups", func(): open_backups(), 320))
	title_buttons.add_child(_button("Controls", func(): help_root.visible = true, 320))
	title_buttons.add_child(_button("Quit", func(): title_action.emit("quit"), 320))
	for b in title_buttons.get_children():
		(b as Button).add_theme_font_override("font", Game.font("title"))
		(b as Button).add_theme_font_size_override("font_size", 24)
		(b as Button).custom_minimum_size = Vector2(320, 46)
	var ver := _outlined(_label("v%s · Godot 4 · art by Kay Lousberg, Quaternius, ambientCG, Kenney & Google (see CREDITS)" % Game.VERSION, 15, "body", Color(0.85, 0.8, 0.7)), 4)
	ver.position = Vector2(118, 860)
	ver.name = "Version"
	title_root.add_child(ver)
	var vl := _outlined(_label("v" + Game.VERSION, 26, "title", Color(1.0, 0.84, 0.52)), 6)
	vl.position = Vector2(790, 222)
	title_root.add_child(vl)
	_build_new_game()
	_build_coop()
	_build_chat()
	_build_update()
	_build_backups()

# ================================================================== v0.12 updates + backups
var update_btn: Button
var update_root: Control
var update_title: Label
var update_notes: RichTextLabel
var update_status: Label
var update_bar: ProgressBar
var update_go: Button
var update_info := {}
var updater: Updater
var backups_root: Control
var backups_list: VBoxContainer
var backups_status: Label

func _build_update() -> void:
	update_root = _dim_root()
	var v := _center_box(update_root, 760)
	update_title = _title("Update", 32)
	v.add_child(update_title)
	update_notes = RichTextLabel.new()
	update_notes.custom_minimum_size = Vector2(700, 380)
	update_notes.scroll_active = true
	update_notes.add_theme_font_size_override("normal_font_size", 16)
	v.add_child(update_notes)
	var l := _label("Your saves are backed up first and the current version is kept in the game folder's old_versions. The game closes, updates itself and starts again.", 15)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(700, 0)
	v.add_child(l)
	update_bar = ProgressBar.new()
	update_bar.custom_minimum_size = Vector2(700, 22)
	update_bar.max_value = 1.0
	update_bar.visible = false
	v.add_child(update_bar)
	update_status = _label("", 16, "body", Color(1, 0.8, 0.6))
	update_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	update_status.custom_minimum_size = Vector2(700, 0)
	v.add_child(update_status)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	update_go = _button("Update now", func(): _do_update(), 200)
	h.add_child(update_go)
	h.add_child(_button("Open the download page", func(): OS.shell_open(str(update_info.get("page", Updater.RELEASES_PAGE))), 260))
	h.add_child(_button("Later", func(): update_root.visible = false, 140))
	v.add_child(h)

## Called with the latest release when it is newer than this game ({} hides the button).
func show_update(info: Dictionary) -> void:
	update_info = info
	if update_btn == null:
		return
	update_btn.visible = not info.is_empty()
	if not info.is_empty():
		update_btn.text = "Update to v%s" % info["version"]

func _open_update() -> void:
	if update_info.is_empty():
		return
	update_title.text = "Update to v%s  (you have v%s)" % [update_info["version"], Game.VERSION]
	update_notes.text = str(update_info.get("notes", ""))
	update_status.text = "" if Updater.can_self_update() else "Self-update works in the Windows game; here, use the download page."
	update_go.disabled = not Updater.can_self_update()
	update_bar.visible = false
	update_root.visible = true
	update_root.move_to_front()

func _do_update() -> void:
	if updater == null:
		return
	update_go.disabled = true
	update_bar.visible = true
	if not updater.progress.is_connected(_on_update_progress):
		updater.progress.connect(_on_update_progress)
		updater.failed.connect(func(why: String):
			update_status.text = why
			update_go.disabled = false
			update_bar.visible = false)
	updater.start_update(update_info)

func _on_update_progress(text: String, frac: float) -> void:
	update_status.text = text
	update_bar.value = frac

func _build_backups() -> void:
	backups_root = _dim_root()
	var v := _center_box(backups_root, 760)
	v.add_child(_title("Save Backups", 32))
	var l := _label("A backup is made before every update, on the first start of a new version and before a restore (the newest 10 are kept). Restoring puts that backup's saves back; your current saves are backed up first.", 15)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(700, 0)
	v.add_child(l)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(700, 360)
	v.add_child(sc)
	backups_list = VBoxContainer.new()
	backups_list.add_theme_constant_override("separation", 6)
	backups_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(backups_list)
	backups_status = _label("", 16, "body", Color(0.8, 1, 0.8))
	v.add_child(backups_status)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.add_child(_button("Back up now", func():
		var nm := Updater.make_backup("user://", Game.VERSION, "manual")
		backups_status.text = ("Backed up: " + nm) if nm != "" else "There are no saves to back up yet."
		_fill_backups(), 180))
	h.add_child(_button("Open saves folder", func(): OS.shell_open(ProjectSettings.globalize_path("user://")), 220))
	h.add_child(_button("Back", func(): backups_root.visible = false, 140))
	v.add_child(h)

func open_backups() -> void:
	backups_status.text = ""
	_fill_backups()
	backups_root.visible = true
	backups_root.move_to_front()

static func backup_label(b: Dictionary) -> String:
	var w: String = b["when"]
	var when := w
	if w.length() == 15:
		when = "%s-%s-%s %s:%s" % [w.substr(0, 4), w.substr(4, 2), w.substr(6, 2), w.substr(9, 2), w.substr(11, 2)]
	var why: String = b["reason"]
	why = {"before-update": "before an update", "manual": "made by hand", "before-restore": "before a restore"}.get(why,
		why.replace("first-launch-v", "first start of v") if why.begins_with("first-launch") else why)
	return "%s  ·  v%s  ·  %s  ·  %d files" % [when, b["version"], why, (b["files"] as Array).size()]

func _fill_backups() -> void:
	for c in backups_list.get_children():
		c.queue_free()
	var all := Updater.list_backups()
	if all.is_empty():
		backups_list.add_child(_label("No backups yet.", 17))
		return
	for b in all:
		var row := HBoxContainer.new()
		var lb := _label(backup_label(b), 16)
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lb)
		var nm: String = b["name"]
		row.add_child(_button("Restore", func():
			var err := Updater.restore_backup(nm)
			backups_status.text = err if err != "" else "Restored %s. Choose Continue to play it." % nm
			continue_btn.visible = Game.has_save()
			_fill_backups(), 120))
		backups_list.add_child(row)

# ================================================================== v0.11 co-op menu + chat
var coop_root: Control
var coop_name: LineEdit
var coop_ip: LineEdit
var coop_port: LineEdit
var coop_status: Label
const COOP_CFG := "user://coop.cfg"

func _coop_edit(v: VBoxContainer, caption: String, w: float) -> LineEdit:
	var h := HBoxContainer.new()
	var c := _label(caption, 20, "title", Color(0.95, 0.82, 0.55))
	c.custom_minimum_size = Vector2(150, 0)
	h.add_child(c)
	var e := LineEdit.new()
	e.custom_minimum_size = Vector2(w, 40)
	e.add_theme_font_size_override("font_size", 20)
	h.add_child(e)
	v.add_child(h)
	return e

func _build_coop() -> void:
	coop_root = _dim_root()
	var v := _center_box(coop_root, 600)
	v.add_child(_title("Co-op", 34))
	var l := _label("Play with 1-3 friends. The host's world, creatures, loot and quests are shared; everyone brings their own hero, saved on their own computer. Friends join with the host's IP address - over the internet the easy way is Tailscale (see README).", 16)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(560, 0)
	v.add_child(l)
	coop_name = _coop_edit(v, "Your name", 300)
	coop_ip = _coop_edit(v, "Host IP", 300)
	coop_port = _coop_edit(v, "Port", 120)
	var cfg := ConfigFile.new()
	cfg.load(COOP_CFG)
	coop_name.text = str(cfg.get_value("coop", "name", "Wanderer"))
	coop_ip.text = str(cfg.get_value("coop", "ip", "127.0.0.1"))
	coop_port.text = str(cfg.get_value("coop", "port", NetSession.DEFAULT_PORT))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.add_child(_button("Join", func(): _coop_go("join"), 160))
	h.add_child(_button("Host my saved game", func(): _coop_go("host_load"), 200))
	h.add_child(_button("Host a new world", func(): _coop_go("host_new"), 180))
	v.add_child(h)
	coop_status = _label("", 16, "body", Color(1, 0.75, 0.6))
	coop_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	coop_status.custom_minimum_size = Vector2(560, 0)
	v.add_child(coop_status)
	v.add_child(_button("Back", func(): coop_root.visible = false))

func _open_coop(msg := "") -> void:
	coop_status.text = msg
	coop_root.visible = true
	coop_root.move_to_front()

func _coop_go(what: String) -> void:
	var nm := coop_name.text.strip_edges()
	if nm == "":
		nm = "Wanderer"
	var port := int(coop_port.text) if coop_port.text.strip_edges().is_valid_int() else NetSession.DEFAULT_PORT
	var ip := coop_ip.text.strip_edges()
	if ip == "":
		ip = "127.0.0.1"
	var cfg := ConfigFile.new()
	cfg.set_value("coop", "name", nm)
	cfg.set_value("coop", "ip", ip)
	cfg.set_value("coop", "port", port)
	cfg.save(COOP_CFG)
	NetSession.inst.my_name = nm
	coop_root.visible = false
	match what:
		"join":
			title_action.emit("join:%s:%d" % [ip, port])
		"host_load":
			title_action.emit("host:%d:load" % port)
		_:
			title_action.emit("host:%d:new" % port)

var chat_edit: LineEdit
func _build_chat() -> void:
	chat_edit = LineEdit.new()
	chat_edit.placeholder_text = "Say something to your party (Enter to send, Esc to cancel)"
	chat_edit.custom_minimum_size = Vector2(560, 38)
	chat_edit.position = Vector2(20, 690)
	chat_edit.size = Vector2(560, 38)
	chat_edit.add_theme_font_size_override("font_size", 18)
	chat_edit.visible = false
	root.add_child(chat_edit)
	chat_edit.text_submitted.connect(func(t: String):
		NetSession.inst.send_chat(t)
		chat_edit.text = ""
		chat_edit.release_focus()
		chat_edit.visible = false)
	chat_edit.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventKey and ev.pressed and (ev as InputEventKey).keycode == KEY_ESCAPE:
			chat_edit.text = ""
			chat_edit.release_focus()
			chat_edit.visible = false
			chat_edit.accept_event())

func open_chat() -> void:
	if not NetSession.active():
		return
	chat_edit.visible = true
	chat_edit.move_to_front()
	chat_edit.grab_focus()

var newgame_root: Control
var seed_edit: LineEdit
var story_check: CheckBox
func _build_new_game() -> void:
	newgame_root = _dim_root()
	var v := _center_box(newgame_root, 520)
	v.add_child(_title("New Game", 34))
	var l := _label("Every world is generated from a seed: villages, roads, woods, dens and the crypt move around. Keep the seed to replay the world shown behind this menu, or type/roll a new one.", 16)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(480, 0)
	v.add_child(l)
	var h := HBoxContainer.new()
	h.add_child(_label("World seed ", 20, "title", Color(0.95, 0.82, 0.55)))
	seed_edit = LineEdit.new()
	seed_edit.custom_minimum_size = Vector2(220, 40)
	seed_edit.add_theme_font_size_override("font_size", 20)
	h.add_child(seed_edit)
	h.add_child(_button("Random", func(): seed_edit.text = str(randi_range(1000, 999999))))
	v.add_child(h)
	story_check = CheckBox.new()
	story_check.text = "Play the story intro and tutorial (recommended for a first game)"
	story_check.button_pressed = true
	story_check.add_theme_font_size_override("font_size", 17)
	v.add_child(story_check)
	v.add_child(_button("Start", func():
		newgame_root.visible = false
		var t := seed_edit.text.strip_edges()
		var sd: int = int(t) if t.is_valid_int() else abs(hash(t)) % 1000000
		title_action.emit("new:%d%s" % [sd, ":story" if story_check.button_pressed else ""])))
	v.add_child(_button("Back", func(): newgame_root.visible = false))

func _open_new_game() -> void:
	seed_edit.text = str(Game.world_seed)
	newgame_root.visible = true
	newgame_root.move_to_front()

func show_title(has_save: bool) -> void:
	title_root.visible = true
	continue_btn.visible = has_save
	hud.visible = false

func hide_title() -> void:
	title_root.visible = false

# ================================================================== build palette
func _build_build_panel() -> void:
	build_panel = PanelContainer.new()
	var sb := Game.panel_style(0.93)
	sb.set_content_margin_all(12)
	build_panel.add_theme_stylebox_override("panel", sb)
	build_panel.position = Vector2(170, 900 - 246)
	build_panel.custom_minimum_size = Vector2(1260, 0)
	build_panel.visible = false
	root.add_child(build_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	build_panel.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	var t := _label("BUILD MODE", 24, "title", Color(1, 0.82, 0.45))
	top.add_child(t)
	top.add_child(VSeparator.new())
	for cat in BuildSystem.CATS:
		var c: String = cat
		var b := _button(cat, func():
			build_cat = c
			_refresh_build_palette())
		b.toggle_mode = true
		b.name = "Cat_" + cat
		top.add_child(b)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	top.add_child(_button("Exit build mode (B)", func(): toggle_build(false)))
	var row := HBoxContainer.new()
	row.name = "Row"
	row.add_theme_constant_override("separation", 5)
	v.add_child(row)
	build_info = _rich(true)
	build_info.add_theme_font_size_override("normal_font_size", 17)
	v.add_child(build_info)

func _refresh_build_palette() -> void:
	if build_panel == null or world == null:
		return
	var row: HBoxContainer = build_panel.get_child(0).get_node("Row")
	for c in row.get_children():
		c.queue_free()
	build_buttons.clear()
	var top: HBoxContainer = build_panel.get_child(0).get_child(0)
	for cat in BuildSystem.CATS:
		(top.get_node("Cat_" + cat) as Button).button_pressed = build_cat == cat
	var n := 0
	for id in BuildSystem.ORDER:
		var d: Dictionary = BuildSystem.PIECES[id]
		if d["cat"] != build_cat:
			continue
		n += 1
		var b := Button.new()
		b.custom_minimum_size = Vector2(76, 88)
		b.icon = icons.get_icon("piece:" + id)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.text = ("%d " % n if n <= 8 else "") + d["name"].split(" ")[0] if b.icon == null else ("%d" % n if n <= 8 else "")
		b.add_theme_font_size_override("font_size", 14)
		b.toggle_mode = true
		b.button_pressed = world.build.current == id
		b.clip_text = true
		var afford := GameUI.cost_ok(d["cost"])
		var locked := Siege.piece_tier(id) > Siege.home_tier()
		b.modulate = Color(0.45, 0.45, 0.5) if locked else (Color(1, 1, 1) if afford else Color(1, 0.6, 0.55))
		var pid: String = id
		b.pressed.connect(func():
			select_piece(pid))
		var cost_s := _cost_str(d["cost"])
		var lock_s := ("\n[color=#ff9070]Needs a %s (home tier %d): upgrade at a workbench[/color]" % [Siege.tier_name(Siege.piece_tier(id)), Siege.piece_tier(id)]) if locked else ""
		b.mouse_entered.connect(func(): show_tip("[b][color=#f0c870]%s[/color][/b]\n%s\n[color=#e8c060]Cost: %s[/color]%s" % [d["name"], d["desc"], cost_s, lock_s]))
		b.mouse_exited.connect(hide_tip)
		row.add_child(b)
		build_buttons[id] = b

func _cost_str(cost: Dictionary) -> String:
	var parts := []
	for k in ["wood", "stone", "gold"]:
		if cost.has(k):
			parts.append("%d %s" % [cost[k], k])
	for k in cost:
		if not (k in ["wood", "stone", "gold"]):
			parts.append("%d %s" % [cost[k], String(Game.BASES[k]["name"]).to_lower()])
	return ", ".join(parts)

func select_piece(id: String) -> void:
	world.build.select(id)
	Audio.play("ui_click_002", -8.0, 0.0)
	for k in build_buttons:
		build_buttons[k].button_pressed = k == id

func build_hotkey(i: int) -> void:
	var n := 0
	for id in BuildSystem.ORDER:
		if BuildSystem.PIECES[id]["cat"] != build_cat:
			continue
		if n == i:
			select_piece(id)
			return
		n += 1

func _update_build_info() -> void:
	var b := world.build
	var d: Dictionary = BuildSystem.PIECES[b.current]
	var status := ""
	if b.ghost_slot.is_empty():
		status = "[color=#d0a070]Point at your plot (the gold outline east of the village).[/color]"
	elif b.ghost_ok:
		status = "[color=#7fe08a]✔ Valid placement — left-click to build[/color]"
	else:
		status = "[color=#ff7a6a]✘ %s[/color]" % b.ghost_reason
	var hov := ""
	if b.hover_piece:
		hov = "   ·   [color=#ffb070]Right-click / X removes %s (refund %s)[/color]" % [BuildSystem.PIECES[b.hover_piece.def_id]["name"], _cost_str(BuildSystem.PIECES[b.hover_piece.def_id]["cost"])]
	build_info.text = "[b][color=#f0c870]%s[/color][/b] — %s   [color=#e8c060]Cost: %s[/color]   [color=#a89880](you have %d wood, %d stone, %d gold)[/color]\n%s%s\n[color=#a89880]R rotate · PgUp/PgDn floor %d · 1-8 pick · Q/E orbit camera · B / Esc exit[/color]" % [
		d["name"], d["desc"], _cost_str(d["cost"]), Game.wood, Game.stone, Game.gold, status, hov, b.build_level + 1]

func toggle_build(on: bool) -> void:
	if world == null:
		return
	var b := world.build
	if on == b.active:
		return
	if on:
		if NetSession.is_client():
			notify("In co-op the host builds; you'll see their home change as they do.", Color(1, 0.6, 0.45))
			return
		if world.player.global_position.distance_to(Layout.PLOT_CENTER) > 60.0:
			notify("You can only build on your plot east of the village.", Color(1, 0.6, 0.45))
			Audio.play("ui_error_004", -6.0, 0.0)
			return
		b.enter()
		build_panel.visible = true
		hotbar_panel.visible = false
		_refresh_build_palette()
		Audio.play("ui_open_002", -4.0, 0.0)
		if Game.quest_state("hearth") == "inactive":
			notify("Tip: Lady Ilse Vey has a quest about this plot.", Color(0.9, 0.85, 0.6))
	else:
		b.exit()
		build_panel.visible = false
		hotbar_panel.visible = true
		hide_tip()
		Audio.play("ui_close_002", -4.0, 0.0)

# ================================================================== global keys
func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.pressed or e.echo:
		return
	if title_root.visible:
		return
	if e.is_action("pause"):
		if lore_root and lore_root.visible:
			close_lore()
		elif help_root.visible:
			help_root.visible = false
		elif settings_root.visible:
			settings_root.visible = false
		elif board_panel and board_panel.visible:
			close_board()
		elif dialog_panel.visible:
			close_dialog()
		elif map_root.visible:
			map_root.visible = false
		elif world and world.build.active:
			toggle_build(false)
		else:
			var any := false
			for k in windows:
				if windows[k].visible:
					close_window(k)
					any = true
			if not any and not death_root.visible:
				toggle_pause(not pause_root.visible)
		get_viewport().set_input_as_handled()
		return
	if pause_root.visible or death_root.visible or world == null:
		return
	if (e as InputEventKey).keycode in [KEY_ENTER, KEY_KP_ENTER] and NetSession.active() and not dialog_panel.visible:
		open_chat()
		get_viewport().set_input_as_handled()
		return
	if e.is_action("inventory"):
		toggle_window("inventory")
	elif e.is_action("character"):
		toggle_window("character")
	elif e.is_action("quests"):
		toggle_window("quests")
	elif e.is_action("party"):
		toggle_window("party")
	elif e.is_action("map"):
		map_root.visible = not map_root.visible
		Audio.play("bookOpen" if map_root.visible else "bookClose", -6.0)
	elif e.is_action("build"):
		toggle_build(not world.build.active)
	elif e.is_action("quicksave"):
		if Game.save_game():
			notify("Quick saved.", Color(0.7, 1, 0.7))
	elif e.is_action("quickload"):
		title_action.emit("load")
	else:
		return
	get_viewport().set_input_as_handled()


# ================================================================== v0.7 guide: objective, tips, arrow
var obj_panel: PanelContainer
var obj_title: Label
var obj_step: Label
var obj_text: Label
var obj_dist: Label
var hint_panel: PanelContainer
var hint_title: Label
var hint_text: Label
var hint_id := ""
var edge_arrow: Label
var hurt_rect: ColorRect
var _hurt_tw: Tween
var _guide_t := 0.0
var _hint_queue: Array = []

func _build_guide() -> void:
	obj_panel = PanelContainer.new()
	var sb := Game.panel_style(0.82)
	sb.set_content_margin_all(12)
	sb.border_color = Color(0.95, 0.75, 0.35)
	sb.set_border_width_all(2)
	obj_panel.add_theme_stylebox_override("panel", sb)
	obj_panel.position = Vector2(1600 - 330, 316)
	obj_panel.custom_minimum_size = Vector2(314, 0)
	obj_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	obj_panel.visible = false
	obj_panel.name = "ObjectivePanel"
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	obj_panel.add_child(v)
	var top := HBoxContainer.new()
	obj_title = _label("", 19, "title", Color(1.0, 0.84, 0.45))
	obj_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(obj_title)
	obj_step = _label("", 14, "body", Color(0.8, 0.75, 0.65))
	top.add_child(obj_step)
	v.add_child(top)
	obj_text = _label("", 17, "body", Color(0.97, 0.94, 0.86))
	obj_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	obj_text.custom_minimum_size = Vector2(290, 0)
	v.add_child(obj_text)
	obj_dist = _label("", 15, "body", Color(1.0, 0.85, 0.45))
	v.add_child(obj_dist)
	hud.add_child(obj_panel)

	hint_panel = PanelContainer.new()
	var hs := Game.panel_style(0.94)
	hs.set_content_margin_all(16)
	hs.border_color = Color(0.95, 0.75, 0.35)
	hs.set_border_width_all(2)
	hint_panel.add_theme_stylebox_override("panel", hs)
	hint_panel.custom_minimum_size = Vector2(600, 0)
	hint_panel.position = Vector2(500, 560)
	hint_panel.visible = false
	hint_panel.name = "HintPanel"
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 6)
	hint_panel.add_child(hv)
	hint_title = _label("", 21, "title", Color(1.0, 0.84, 0.45))
	hv.add_child(hint_title)
	hint_text = _label("", 18)
	hint_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_text.custom_minimum_size = Vector2(568, 0)
	hv.add_child(hint_text)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_END
	hb.add_theme_constant_override("separation", 10)
	hb.add_child(_button("Turn off tips", func():
		Game.hints_enabled = false
		Game.save_settings()
		_hint_queue.clear()
		hint_panel.visible = false
		notify("Tips are off. Turn them back on in Settings.", Color(0.85, 0.85, 0.8))))
	hb.add_child(_button("Got it", func(): _next_hint(), 110))
	hv.add_child(hb)
	hud.add_child(hint_panel)

	hurt_rect = ColorRect.new()
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nvoid fragment() {\n\tvec2 d = (UV - vec2(0.5)) * vec2(2.0, 2.0);\n\tfloat r = length(d * vec2(0.85, 1.0));\n\tCOLOR = vec4(0.78, 0.03, 0.0, smoothstep(0.5, 1.2, r) * 0.95 * COLOR.a);\n}\n"
	var smat := ShaderMaterial.new()
	smat.shader = sh
	hurt_rect.material = smat
	hurt_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	hurt_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hurt_rect.modulate.a = 0.0
	hurt_rect.name = "HurtFlash"
	hud.add_child(hurt_rect)
	hud.move_child(hurt_rect, 0)
	edge_arrow = _outlined(_label("▲", 46, "bold", Color(1.0, 0.82, 0.3)), 8)
	edge_arrow.pivot_offset = Vector2(16, 28)
	edge_arrow.visible = false
	edge_arrow.name = "EdgeArrow"
	hud.add_child(edge_arrow)

## Shows a one-time tip (by id). Tips queue up and respect the Settings toggle.
func show_hint(id: String, title: String, text: String, _tutorial := false) -> void:
	if not Game.hints_enabled or hint_panel == null:
		return
	var seen: Dictionary = Game.flags.get("hints_seen", {})
	if seen.has(id) or id == hint_id:
		return
	for q in _hint_queue:
		if q[0] == id:
			return
	_hint_queue.append([id, title, text])
	if not hint_panel.visible:
		_next_hint()

func _next_hint() -> void:
	if hint_id != "":
		var seen: Dictionary = Game.flags.get("hints_seen", {})
		seen[hint_id] = true
		Game.flags["hints_seen"] = seen
		hint_id = ""
	if _hint_queue.is_empty():
		hint_panel.visible = false
		return
	var h: Array = _hint_queue.pop_front()
	hint_id = h[0]
	hint_title.text = h[1]
	hint_text.text = h[2]
	hint_panel.visible = true
	hint_panel.reset_size()
	hint_panel.position = Vector2((1600 - hint_panel.size.x) * 0.5, 900 - 150 - hint_panel.size.y)
	Audio.play("bookOpen", -10.0)

func _refresh_guide() -> void:
	if obj_panel == null:
		return
	var o: Array = world.tutorial.objective() if world.tutorial else []
	obj_panel.visible = not o.is_empty() and hud.visible
	if obj_panel.visible:
		obj_title.text = o[0]
		obj_step.text = o[1]
		obj_text.text = o[2]
		obj_dist.text = o[3]
		obj_dist.visible = o[3] != ""
		obj_panel.reset_size()
		quest_tracker.position.y = 316 + obj_panel.size.y + 10
	else:
		quest_tracker.position.y = 316

## Points at the tutorial beacon from the screen edge when it is off screen.
func _update_edge_arrow() -> void:
	if edge_arrow == null:
		return
	var b: Node3D = world.tutorial.beacon if world.tutorial else null
	if b == null or not b.visible or not hud.visible:
		edge_arrow.visible = false
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		edge_arrow.visible = false
		return
	var wp := b.global_position + Vector3.UP * 2.0
	var vs := get_viewport().get_visible_rect().size
	var sp := cam.unproject_position(wp)
	var behind := cam.is_position_behind(wp)
	var inside := not behind and sp.x > 40 and sp.x < vs.x - 40 and sp.y > 40 and sp.y < vs.y - 40
	if inside:
		edge_arrow.visible = false
		return
	var c := vs * 0.5
	var d := sp - c
	if behind:
		d = -d
	if d.length() < 1.0:
		d = Vector2(0, 1)
	d = d.normalized()
	var hx := c.x - 80.0
	var hy := c.y - 70.0
	var t := minf(absf(hy / d.y) if absf(d.y) > 0.001 else 1e9, absf(hx / d.x) if absf(d.x) > 0.001 else 1e9)
	edge_arrow.position = c + d * t - edge_arrow.pivot_offset
	edge_arrow.rotation = d.angle() + PI * 0.5
	edge_arrow.visible = true


## v0.7.1: red screen edges when the hero is hurt (stronger for bigger hits).
func hurt_flash(strength: float) -> void:
	if hurt_rect == null:
		return
	if _hurt_tw and _hurt_tw.is_valid():
		_hurt_tw.kill()
	hurt_rect.position = Vector2.ZERO
	hurt_rect.size = get_viewport().get_visible_rect().size
	hurt_rect.modulate.a = maxf(hurt_rect.modulate.a, strength * 0.9)
	_hurt_tw = create_tween()
	_hurt_tw.tween_property(hurt_rect, "modulate:a", 0.0, 0.6)
