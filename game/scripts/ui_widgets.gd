class_name UIW
extends RefCounted
## Small custom-drawn widgets used by the HUD and windows.

const GOLD := Color(0.86, 0.68, 0.36)
const GOLD_DIM := Color(0.5, 0.38, 0.2)
const INK := Color(0.07, 0.055, 0.04, 0.92)

## A glass orb that fills from the bottom (health / mana).
class Orb extends Control:
	var frac := 1.0
	var shown := 1.0
	var color := Color(0.75, 0.1, 0.08)
	var label := ""
	func _init(c: Color) -> void:
		color = c
		custom_minimum_size = Vector2(118, 118)
		mouse_filter = Control.MOUSE_FILTER_PASS
	func _process(delta: float) -> void:
		shown = lerp(shown, frac, clampf(delta * 8.0, 0, 1))
		queue_redraw()
	func _draw() -> void:
		var c := size * 0.5
		var r: float = min(size.x, size.y) * 0.5 - 6
		draw_circle(c, r + 6, Color(0.05, 0.04, 0.03))
		draw_arc(c, r + 4, 0, TAU, 64, UIW.GOLD, 3.0, true)
		draw_circle(c, r, Color(0.08, 0.05, 0.05))
		# liquid: horizontal slices of the circle below the fill line
		var top := c.y + r - 2 * r * clampf(shown, 0, 1)
		var pts := PackedVector2Array()
		var steps := 48
		for i in steps + 1:
			var a := PI * 0.5 + TAU * float(i) / steps
			var p := c + Vector2(cos(a), sin(a)) * r
			pts.append(Vector2(p.x, max(p.y, top)))
		var t := Time.get_ticks_msec() * 0.001
		if shown > 0.01:
			var cols := PackedColorArray()
			for p in pts:
				var k := (p.y - (c.y - r)) / (2 * r)
				cols.append(color.lightened(0.25 * (1.0 - k)).darkened(0.35 * k))
			draw_polygon(pts, cols)
			# a little wave on the surface
			if shown < 0.98:
				var hw := sqrt(max(r * r - (top - c.y) * (top - c.y), 0.0))
				var wp := PackedVector2Array()
				for i in 17:
					var x := c.x - hw + 2 * hw * i / 16.0
					wp.append(Vector2(x, top + sin(t * 3.0 + i * 0.8) * 1.5))
				draw_polyline(wp, color.lightened(0.5), 2.0, true)
		# glass highlight
		draw_circle(c + Vector2(-r * 0.32, -r * 0.4), r * 0.28, Color(1, 1, 1, 0.12))
		draw_circle(c + Vector2(-r * 0.38, -r * 0.48), r * 0.12, Color(1, 1, 1, 0.18))
		draw_arc(c, r, 0, TAU, 64, Color(0, 0, 0, 0.6), 2.0, true)
		if label != "":
			var f := Game.font("bold")
			var sz := f.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, 18)
			draw_string_outline(f, c + Vector2(-sz.x * 0.5, 6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 4, Color(0, 0, 0, 0.9))
			draw_string(f, c + Vector2(-sz.x * 0.5, 6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.95, 0.88))

## A slot showing an item (inventory, equipment, chest, shop).
class ItemSlot extends Control:
	var item = null
	var icon: Texture2D
	var placeholder := ""
	var hot := false
	var price := -1
	var on_left: Callable
	var on_right: Callable
	var tip_owner = null
	var index := 0
	## v0.14 drag and drop: where this slot lives ("inv", "belt", "chest", "eq"; "" = no dragging)
	var drag_src := ""
	var eq_slot := ""
	var on_shift: Callable
	var _press_l := false
	func _init(sz: float = 58.0) -> void:
		custom_minimum_size = Vector2(sz, sz)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_entered.connect(func():
			hot = true
			queue_redraw()
			if tip_owner and tip_owner.has_method("slot_hover"):
				tip_owner.slot_hover(self, true)
			if tip_owner and item != null:
				tip_owner.show_tip(Game.item_tooltip(item) + (("\n[color=#e8c060]Price: %d gold[/color]" % price) if price >= 0 else "")))
		mouse_exited.connect(func():
			hot = false
			queue_redraw()
			if tip_owner and tip_owner.has_method("slot_hover"):
				tip_owner.slot_hover(self, false)
			if tip_owner:
				tip_owner.hide_tip())
	func set_item(it, tex: Texture2D) -> void:
		item = it
		icon = tex
		queue_redraw()
		if hot and tip_owner:
			if item != null:
				tip_owner.show_tip(Game.item_tooltip(item))
			else:
				tip_owner.hide_tip()
	func _notification(what: int) -> void:
		if what == NOTIFICATION_DRAG_BEGIN:
			_press_l = false
	## Left click acts on release so a press-and-drag can pick the item up instead.
	func _gui_input(e: InputEvent) -> void:
		if not (e is InputEventMouseButton):
			return
		if e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_press_l = true
				if e.shift_pressed and on_shift.is_valid():
					_press_l = false
					on_shift.call(index)
					Audio.play("ui_click_002", -10.0, 0.0)
					accept_event()
			elif _press_l:
				_press_l = false
				if on_left.is_valid():
					on_left.call(index)
					Audio.play("ui_click_002", -10.0, 0.0)
					accept_event()
		elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
			if e.shift_pressed and on_shift.is_valid():
				on_shift.call(index)
				Audio.play("ui_click_002", -10.0, 0.0)
				accept_event()
			elif on_right.is_valid():
				on_right.call(index)
				Audio.play("ui_drop_002", -10.0, 0.0)
				accept_event()
	func _get_drag_data(_at: Vector2) -> Variant:
		if item == null or drag_src == "" or tip_owner == null:
			return null
		_press_l = false
		var pv := TextureRect.new()
		pv.texture = icon
		pv.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pv.size = size * 0.9
		pv.position = -size * 0.45
		pv.modulate = Color(1, 1, 1, 0.85)
		var holder := Control.new()
		holder.add_child(pv)
		if icon == null:
			var l := Label.new()
			l.text = String(item["name"])
			holder.add_child(l)
		set_drag_preview(holder)
		if tip_owner.has_method("hide_tip"):
			tip_owner.hide_tip()
		return {"hs_item": true, "src": drag_src, "i": index, "slot": eq_slot}
	func _can_drop_data(_at: Vector2, d: Variant) -> bool:
		return drag_src != "" and d is Dictionary and d.has("hs_item") and tip_owner != null and tip_owner.can_drop_on(self, d)
	func _drop_data(_at: Vector2, d: Variant) -> void:
		tip_owner.drop_on(self, d)
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.11, 0.085, 0.06, 0.95) if not hot else Color(0.2, 0.15, 0.09, 0.98)
		var bc := Color(0.38, 0.29, 0.17)
		if item != null:
			bc = Game.item_color(item).darkened(0.15)
			var rar := int(item.get("rarity", 0))
			if rar > 0:
				bg.bg_color = bg.bg_color.lerp(Game.item_color(item), 0.14)
		bg.border_color = bc if not hot else bc.lightened(0.3)
		bg.set_border_width_all(2)
		bg.set_corner_radius_all(5)
		draw_style_box(bg, r)
		if item != null:
			if icon:
				draw_texture_rect(icon, r.grow(-4), false)
			else:
				var f := Game.font("bold")
				var nm: String = String(item["name"])
				var words := nm.split(" ")
				var y := 18.0
				for w in words.slice(0, 3):
					draw_string(f, Vector2(4, y), w, HORIZONTAL_ALIGNMENT_LEFT, size.x - 6, 13, Game.item_color(item))
					y += 13
			var cnt := int(item.get("count", 1))
			if cnt > 1:
				var f2 := Game.font("bold")
				draw_string_outline(f2, Vector2(size.x - 22, size.y - 5), str(cnt), HORIZONTAL_ALIGNMENT_RIGHT, 18, 16, 3, Color.BLACK)
				draw_string(f2, Vector2(size.x - 22, size.y - 5), str(cnt), HORIZONTAL_ALIGNMENT_RIGHT, 18, 16, Color(1, 0.95, 0.85))
		elif placeholder != "":
			var f3 := Game.font("body")
			var sz := f3.get_string_size(placeholder, HORIZONTAL_ALIGNMENT_CENTER, -1, 13)
			draw_string(f3, Vector2((size.x - sz.x) * 0.5, size.y * 0.5 + 5), placeholder, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.55, 0.47, 0.36))

## Hotbar button with cooldown sweep.
class HotSlot extends Control:
	var key := ""
	var icon: Texture2D
	var ability := ""
	var cd := 0.0
	var cd_max := 1.0
	var count := -1
	var usable := true
	var selected := false
	var title := ""
	var on_click: Callable
	var hot := false
	var tip_owner = null
	var tip := ""
	var index := -1          ## hotbar position, or -1 for an ability tile you drag from
	var on_right: Callable
	func _init() -> void:
		custom_minimum_size = Vector2(62, 62)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_entered.connect(func():
			hot = true
			if tip_owner and tip != "":
				tip_owner.show_tip(tip))
		mouse_exited.connect(func():
			hot = false
			if tip_owner:
				tip_owner.hide_tip())
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and on_click.is_valid():
			on_click.call()
			accept_event()
		elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT and on_right.is_valid():
			on_right.call()
			accept_event()
	## v0.14: drag hotbar entries around, or drag abilities and usable items onto the bar.
	func _get_drag_data(_at: Vector2) -> Variant:
		if ability == "":
			return null
		var pv := TextureRect.new()
		pv.texture = icon
		pv.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pv.size = Vector2(50, 50)
		pv.position = Vector2(-25, -25)
		var holder := Control.new()
		holder.add_child(pv)
		set_drag_preview(holder)
		return {"hs_hot": true, "id": ability, "from": index}
	func _can_drop_data(_at: Vector2, d: Variant) -> bool:
		return index >= 0 and d is Dictionary and (d.has("hs_hot") or d.has("hs_item")) and tip_owner != null and tip_owner.can_drop_hot(index, d)
	func _drop_data(_at: Vector2, d: Variant) -> void:
		tip_owner.drop_hot(index, d)
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.1, 0.075, 0.05, 0.96)
		bg.border_color = Color(1.0, 0.82, 0.45) if selected else (UIW.GOLD if hot else Color(0.45, 0.34, 0.2))
		bg.set_border_width_all(2 if not selected else 3)
		bg.set_corner_radius_all(6)
		draw_style_box(bg, r)
		if icon:
			draw_texture_rect(icon, r.grow(-5), false, Color(1, 1, 1) if usable else Color(0.45, 0.45, 0.5))
		elif title != "":
			var f := Game.font("bold")
			draw_string(f, Vector2(5, 36), title, HORIZONTAL_ALIGNMENT_CENTER, size.x - 10, 13, Color(0.85, 0.78, 0.65))
		if cd > 0.0 and cd_max > 0.0:
			var fr := clampf(cd / cd_max, 0.0, 1.0)
			var c := size * 0.5
			var pts := PackedVector2Array([c])
			for i in 33:
				var a := -PI * 0.5 + TAU * fr * float(i) / 32.0
				pts.append(c + Vector2(cos(a), sin(a)) * size.x)
			# clip to rect by drawing a translucent polygon; slot is small so overshoot is hidden by clip_contents
			draw_colored_polygon(pts, Color(0, 0, 0, 0.62))
		var f2 := Game.font("bold")
		draw_string_outline(f2, Vector2(5, 17), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 3, Color.BLACK)
		draw_string(f2, Vector2(5, 17), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 0.9, 0.6))
		if count >= 0:
			draw_string_outline(f2, Vector2(size.x - 26, size.y - 6), str(count), HORIZONTAL_ALIGNMENT_RIGHT, 20, 16, 3, Color.BLACK)
			draw_string(f2, Vector2(size.x - 26, size.y - 6), str(count), HORIZONTAL_ALIGNMENT_RIGHT, 20, 16, Color(1, 1, 1) if count > 0 else Color(1, 0.4, 0.4))

## North-up minimap / world map drawn from a pre-baked image of the terrain.
## Greedy label placement: ents = [text, anchor, size, font_size]. Bigger fonts claim space first;
## each label tries a few slots around its anchor and is dropped (null) if every slot overlaps.
static func place_labels(ents: Array, bounds: Rect2) -> Array:
	var order := range(ents.size())
	order.sort_custom(func(i, j): return int(ents[i][3]) > int(ents[j][3]))
	var out := []
	out.resize(ents.size())
	var taken: Array[Rect2] = []
	for i in order:
		var anchor: Vector2 = ents[i][1]
		var sz: Vector2 = ents[i][2]
		sz.y = float(ents[i][3]) * 1.1
		var slots := []
		for dy in [2.0, -sz.y - 16.0, sz.y + 6.0, -2.0 * sz.y - 20.0, 2.0 * sz.y + 10.0, -3.0 * sz.y - 24.0]:
			for dx in [0.0, sz.x * 0.6, -sz.x * 0.6]:
				slots.append(Vector2(-sz.x * 0.5 + dx, dy))
		for o in slots:
			var r := Rect2(anchor + o, sz)
			if not bounds.encloses(r):
				continue
			var hit := false
			for t in taken:
				if t.grow(2.0).intersects(r):
					hit = true
					break
			if not hit:
				taken.append(r)
				out[i] = r
				break
	return out

## Map/compass markers for the key places (v0.3): [label, glyph, colour, world pos, kind].
const MARK_STYLE := {
	"village": ["H", Color(1.0, 0.86, 0.35)], "plot": ["P", Color(1.0, 0.75, 0.3)],
	"goblins": ["G", Color(0.95, 0.45, 0.25)], "wolfden": ["W", Color(0.8, 0.8, 0.85)],
	"bearcave": ["B", Color(0.75, 0.5, 0.3)], "crypt": ["C", Color(0.7, 0.85, 1.0)],
	"werewolves": ["M", Color(0.75, 0.7, 1.0)], "trolls": ["T", Color(0.55, 0.85, 0.5)],
	# v0.5 landmarks
	"castle": ["K", Color(0.95, 0.7, 0.45)], "cemetery": ["+", Color(0.8, 0.85, 0.95)], "cave": ["V", Color(0.6, 0.9, 0.6)],
	"farmstead": ["F", Color(0.85, 0.75, 0.6)], "cottage": ["F", Color(0.75, 0.6, 0.85)], "grove": ["*", Color(0.5, 1.0, 0.85)],
}
static func markers() -> Array:
	var out := []
	for q in Layout.pois:
		if q.get("hidden", false) and q["name"] == "":
			continue   # not discovered yet
		if MARK_STYLE.has(q["kind"]):
			var st: Array = MARK_STYLE[q["kind"]]
			out.append([q["name"] if q["name"] != "" else q["kind"], st[0], st[1], q["pos"], q["kind"]])
	# v0.4: your homesites
	for hs in Game.flags.get("homesites", []):
		var hc := Vector3(float(hs["x"]) + float(hs["size"]) * 0.5, float(hs["h"]), float(hs["z"]) + float(hs["size"]) * 0.5)
		out.append(["Homesite", "H", Color(0.7, 1.0, 0.5), hc, "homesite"])
	return out

static func draw_marker(c: CanvasItem, at: Vector2, glyph: String, col: Color, r: float) -> void:
	c.draw_circle(at, r + 2.0, Color(0, 0, 0, 0.75))
	c.draw_circle(at, r, col.darkened(0.55))
	c.draw_arc(at, r, 0, TAU, 20, col, 1.6, true)
	var f := Game.font("bold")
	var fs := int(r * 1.5)
	var sz := f.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	c.draw_string(f, at + Vector2(-sz.x * 0.5, fs * 0.36), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col.lightened(0.3))

## Compass strip (top centre): cardinal points and key places, relative to the camera heading.
class Compass extends Control:
	var world_ref = null
	var cam_ref = null
	const SPAN := PI * 1.1     # visible arc
	func _process(_d: float) -> void:
		if is_visible_in_tree():
			queue_redraw()
	func heading() -> float:
		var cam := get_viewport().get_camera_3d()
		if cam == null:
			return 0.0
		var f: Vector3 = -cam.global_transform.basis.z
		return atan2(f.x, -f.z)   # 0 = north (-Z), clockwise
	## x position for a bearing, or -1 when outside the strip
	func bx(b: float) -> float:
		var d := wrapf(b - heading(), -PI, PI)
		if absf(d) > SPAN * 0.5:
			return -1.0
		return size.x * 0.5 + d / (SPAN * 0.5) * size.x * 0.5
	func _draw() -> void:
		var w = world_ref
		if w == null or w.player == null:
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.05, 0.04, 0.72))
		draw_rect(Rect2(Vector2.ZERO, size), UIW.GOLD.darkened(0.2), false, 1.5)
		var f := Game.font("title")
		for k in 16:
			var b := k * TAU / 16.0
			var x := bx(b)
			if x < 0:
				continue
			if k % 4 == 0:
				var lt: String = ["N", "E", "S", "W"][k / 4]
				var sz := f.get_string_size(lt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
				draw_string_outline(f, Vector2(x - sz.x * 0.5, 22), lt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 4, Color.BLACK)
				draw_string(f, Vector2(x - sz.x * 0.5, 22), lt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.9, 0.6) if k == 0 else Color(0.9, 0.85, 0.75))
			else:
				draw_line(Vector2(x, 4), Vector2(x, 10 if k % 2 == 0 else 7), Color(0.8, 0.72, 0.55, 0.8), 1.5)
		var pp: Vector3 = w.player.global_position
		var fb := Game.font("body")
		for m in UIW.markers():
			var pos: Vector3 = m[3]
			var dist := Vector2(pos.x - pp.x, pos.z - pp.z).length()
			if dist < 8.0 or (m[4] == "wolfden" and dist > 160.0):
				continue
			var b := atan2(pos.x - pp.x, -(pos.z - pp.z))
			var x := bx(b)
			if x < 0:
				continue
			UIW.draw_marker(self, Vector2(x, size.y - 13), m[1], m[2], 8.0)
			if absf(x - size.x * 0.5) < 60.0:
				var t := "%s %dm" % [m[0], int(dist)]
				var sz := fb.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
				draw_string_outline(fb, Vector2(x - sz.x * 0.5, size.y + 14), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color.BLACK)
				draw_string(fb, Vector2(x - sz.x * 0.5, size.y + 14), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.93, 0.8))
		draw_line(Vector2(size.x * 0.5, 0), Vector2(size.x * 0.5, 6), Color(1, 0.85, 0.4), 2.0)

class MapView extends Control:
	var world_ref = null
	var map_tex: Texture2D
	var scale_px := 1.7          # pixels per metre
	var follow := true
	var center := Vector2.ZERO
	var round_mask := true
	var last_label_rects := []   # where the big map drew its place names (tests)
	func _init() -> void:
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_PASS
	func _process(_d: float) -> void:
		if is_visible_in_tree():
			queue_redraw()
	var _drag := false
	func _gui_input(e: InputEvent) -> void:
		if follow:
			return
		if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			scale_px = clampf(scale_px * (1.15 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15), 0.8, 4.0)
			accept_event()
		elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			_drag = e.pressed
		elif e is InputEventMouseMotion and _drag:
			center -= (e as InputEventMouseMotion).relative / scale_px
	func w2m(p: Vector3) -> Vector2:
		return size * 0.5 + (Vector2(p.x, p.z) - center) * scale_px
	func _draw() -> void:
		var w = world_ref
		if w == null or w.player == null or map_tex == null:
			return
		if follow:
			center = Vector2(w.player.global_position.x, w.player.global_position.z)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.07, 0.05))
		var origin := Vector2(Layout.X_MIN, Layout.Z_MIN)
		var tl := size * 0.5 + (origin - center) * scale_px
		draw_texture_rect(map_tex, Rect2(tl, Vector2(map_tex.get_width(), map_tex.get_height()) * Layout.STEP * scale_px), false)
		# v0.10.1: Skerrow Isle and the Grey Sea around it (far west of the vale)
		if Sea.in_island_area(Vector3(center.x, 0, center.y)):
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.12, 0.22, 0.35))
			var it := UIW.island_map()
			var itl := size * 0.5 + (Vector2(Sea.ISLAND.x - Sea.SEA_HALF, Sea.ISLAND.z - Sea.SEA_HALF) - center) * scale_px
			draw_texture_rect(it, Rect2(itl, Vector2(Sea.SEA_HALF, Sea.SEA_HALF) * 2.0 * scale_px), false)
		# lots (houses)
		for lot in w.build.lots:
			var r := Rect2(w2m(lot.origin), Vector2(lot.w, lot.d) * 4.0 * scale_px)
			if lot.editable:
				draw_rect(r, Color(1.0, 0.85, 0.3, 0.7), false, 2.0)
				var fill: int = lot.pieces.size()
				if fill > 0:
					draw_rect(r.grow(-2), Color(0.55, 0.4, 0.25, 0.35))
			else:
				draw_rect(r, Color(0.45, 0.3, 0.2))
				draw_rect(r, Color(0.2, 0.12, 0.08), false, 1.0)
		var dot = max(2.5, scale_px * 1.4)
		for n in w.get_tree().get_nodes_in_group("npcs"):
			draw_circle(w2m(n.global_position), dot, Color(1.0, 0.85, 0.3))
		for n in w.get_tree().get_nodes_in_group("enemies"):
			var a = n
			if a.dead:
				continue
			if not follow or a.global_position.distance_to(w.player.global_position) < 70.0:
				draw_circle(w2m(a.global_position), dot * (1.8 if a.is_boss else 1.0), Color(0.95, 0.2, 0.15))
		for c in w.companions:
			if not c.dead:
				draw_circle(w2m(c.global_position), dot, Color(0.4, 1.0, 0.5))
		# key places: icons, pinned to the rim of the minimap when off-screen
		var mid := size * 0.5
		for m in UIW.markers():
			var mp := w2m(m[3])
			var inside := Rect2(Vector2(10, 10), size - Vector2(20, 20)).has_point(mp)
			if follow and not inside:
				if m[4] == "wolfden":
					continue
				var dv := mp - mid
				var k := minf((mid.x - 11.0) / maxf(absf(dv.x), 0.001), (mid.y - 11.0) / maxf(absf(dv.y), 0.001))
				mp = mid + dv * k
				UIW.draw_marker(self, mp, m[1], m[2], 7.0)
			elif inside:
				UIW.draw_marker(self, mp, m[1], m[2], 7.0 if follow else 10.0)
		# player arrow
		var pp := w2m(w.player.global_position)
		var yaw: float = w.player.face_yaw
		var fwd := Vector2(sin(yaw), cos(yaw))
		var rt := Vector2(fwd.y, -fwd.x)
		var sz: float = 8.0 if follow else 11.0
		draw_colored_polygon(PackedVector2Array([pp + fwd * sz, pp - fwd * sz * 0.6 + rt * sz * 0.7, pp - fwd * sz * 0.3, pp - fwd * sz * 0.6 - rt * sz * 0.7]), Color(1, 1, 1))
		# labels on the big map
		if not follow:
			var f := Game.font("title")
			var lbls := [["Your Plot", Layout.PLOT_CENTER + Vector3(14, 0, -16), 15]]
			for q in Layout.pois:
				if q["name"] != "" and q["kind"] != "plot":
					var big: bool = q["kind"] in ["port", "village", "goblins", "crypt", "lake", "bearcave", "trolls", "werewolves"]
					lbls.append([q["name"], q["pos"] + Vector3(0, 0, maxf(float(q["r"]) * 0.6, 14.0 / scale_px + 4.0)), 20 if big else 15])
					if not UIW.MARK_STYLE.has(q["kind"]):
						draw_circle(w2m(q["pos"]), 4.0, Color(1, 0.85, 0.4) if big else Color(0.95, 0.45, 0.3))
			# v0.3.1: place labels without overlaps (big names first, then try nearby slots)
			var ents := []
			for lbl in lbls:
				var fs: int = lbl[2]
				ents.append([lbl[0], w2m(lbl[1]), f.get_string_size(lbl[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs), fs])
			var placed := UIW.place_labels(ents, Rect2(Vector2.ZERO, size))
			last_label_rects = []
			for i in ents.size():
				if placed[i] == null:
					continue
				var r: Rect2 = placed[i]
				last_label_rects.append(r)
				var fs2: int = ents[i][3]
				var base := Vector2(r.position.x, r.position.y + fs2 * 0.85)
				draw_string_outline(f, base, ents[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, 5, Color(0, 0, 0, 0.8))
				draw_string(f, base, ents[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(1, 0.92, 0.75))
			draw_string(f, Vector2(12, size.y - 12), "Seed %d   ·   wheel: zoom   ·   drag: pan" % Game.world_seed, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.85, 0.8, 0.7))
		# frame
		draw_rect(Rect2(Vector2.ZERO, size), UIW.GOLD, false, 3.0)
		if follow:
			var f2 := Game.font("title")
			draw_string_outline(f2, Vector2(size.x * 0.5 - 5, 18), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color.BLACK)
			draw_string(f2, Vector2(size.x * 0.5 - 5, 18), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.9, 0.6))

static var _island_tex: ImageTexture

## v0.10.1: the minimap's picture of Skerrow Isle (4 m per pixel over the isle's sea area).
static func island_map() -> ImageTexture:
	if _island_tex != null:
		return _island_tex
	var n := int(Sea.SEA_HALF * 2.0 / 4.0)
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for zi in n:
		for xi in n:
			var x := Sea.ISLAND.x - Sea.SEA_HALF + xi * 4.0
			var z := Sea.ISLAND.z - Sea.SEA_HALF + zi * 4.0
			var c := Color(0.12, 0.22, 0.35)
			if absf(x - Sea.ISLAND.x) < Sea.ISLAND_R + 60.0 and absf(z - Sea.ISLAND.z) < Sea.ISLAND_R + 60.0:
				var h := Sea.island_height(x, z)
				if h < Layout.WATER_Y:
					c = Color(0.2, 0.36, 0.5).lerp(Color(0.12, 0.22, 0.35), clampf((Layout.WATER_Y - h) / 3.0, 0, 1))
				elif h < 1.4:
					c = Color(0.78, 0.72, 0.52)
				else:
					c = Color(0.36, 0.5, 0.24).lerp(Color(0.55, 0.53, 0.48), clampf((h - 9.0) / 6.0, 0, 1))
			img.set_pixel(xi, zi, c)
	_island_tex = ImageTexture.create_from_image(img)
	return _island_tex

static func bake_map(w) -> ImageTexture:
	## One pixel per 2 m heightmap vertex, coloured by biome, roads, rock, water and trees.
	var n := Layout.N
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var bcol := [Color(0.42, 0.55, 0.25), Color(0.3, 0.45, 0.2), Color(0.2, 0.32, 0.16), Color(0.5, 0.5, 0.36), Color(0.33, 0.42, 0.3)]
	var H := Layout.heights
	var vx := Layout.VILLAGE.x
	var vz := Layout.VILLAGE.z
	for zi in n:
		for xi in n:
			var i := zi * n + xi
			var h := H[i]
			var c: Color = bcol[Layout.biome[i]]
			var wx := Layout.X_MIN + xi * Layout.STEP
			var wz := Layout.Z_MIN + zi * Layout.STEP
			var hl := H[i - 1] if xi > 0 else h
			var hu := H[i - n] if zi > 0 else h
			var slope := Vector2(h - hl, h - hu)
			var rk := Layout._rock[i]
			if slope.length() > 1.4 or rk > 0.5:
				c = c.lerp(Color(0.52, 0.5, 0.47), 0.6)
			if h > 16.0:
				c = c.lerp(Color(0.8, 0.8, 0.78), clampf((h - 16.0) / 10.0, 0, 1))
			if Layout.road_d[i] < 2.6:
				c = Color(0.64, 0.54, 0.38)
			if (wx - vx) * (wx - vx) + (wz - vz) * (wz - vz) < 140.0:
				c = Color(0.62, 0.6, 0.56)
			c = c.darkened(clampf((slope.x + slope.y) * 0.12, -0.25, 0.4))
			if h < Layout.WATER_Y:
				c = Color(0.2, 0.36, 0.5).lerp(Color(0.12, 0.22, 0.35), clampf((Layout.WATER_Y - h) / 3.0, 0, 1))
			if Layout.in_dungeon(wx, wz, 0.5):
				c = Color(0.3, 0.27, 0.24)
			img.set_pixel(xi, zi, c)
	if w.veg:
		for tr in w.veg.trees:
			var px := int((tr["pos"].x - Layout.X_MIN) / Layout.STEP)
			var pz := int((tr["pos"].z - Layout.Z_MIN) / Layout.STEP)
			if px >= 0 and px < n and pz >= 0 and pz < n:
				img.set_pixel(px, pz, img.get_pixel(px, pz).darkened(0.3).lerp(Color(0.13, 0.25, 0.1), 0.45))
	return ImageTexture.create_from_image(img)
