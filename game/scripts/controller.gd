class_name PlayerController
extends Node
## Turns mouse and keyboard input into hero orders: click-to-move / attack / interact,
## WASD, hotbar abilities, party commands and build mode placement.

var world: World
var rig: CameraRig
var ui: Node
var hover: Node = null           # Actor / LootDrop / BuildPiece / ResourceNode / TreasureChest
var hover_point := Vector3.ZERO
var hover_normal := Vector3.UP
var hover_collider: Object = null
var hover_valid := false
var lmb_held := false
var lmb_t := 0.0
var spell_slot := "fireball"     # ability used by right-click
var enabled := true
var move_marker: MeshInstance3D
var marker_t := 0.0
var outline_mat: StandardMaterial3D
var outlined: Node = null

const HOTBAR := ["power_strike", "volley", "fireball", "heal", "potion_health", "potion_mana", "", ""]

func _ready() -> void:
	move_marker = Fx.ring_mesh(0.55, Color(1.0, 0.85, 0.4), 0.07)
	move_marker.visible = false
	world.add_child(move_marker)
	outline_mat = StandardMaterial3D.new()
	outline_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outline_mat.cull_mode = BaseMaterial3D.CULL_FRONT
	outline_mat.grow = true
	outline_mat.grow_amount = 0.025
	outline_mat.albedo_color = Color(1, 0.85, 0.4)

func player() -> Hero:
	return world.player

func ui_blocking() -> bool:
	return ui != null and ui.is_blocking()

func _mouse_ray(mask: int) -> Dictionary:
	var vp := get_viewport()
	var mp := vp.get_mouse_position()
	var cam := rig.cam
	var from := cam.project_ray_origin(mp)
	var to := from + cam.project_ray_normal(mp) * 400.0
	var q := PhysicsRayQueryParameters3D.create(from, to, mask)
	q.exclude = [player().get_rid()]
	return world.get_world_3d().direct_space_state.intersect_ray(q)

func _screen_pick_actor(radius_px: float) -> Actor:
	var mp := get_viewport().get_mouse_position()
	var best: Actor = null
	var bd := radius_px
	for n in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("npcs"):
		var a := n as Actor
		if a.dead or rig.cam.is_position_behind(a.center()):
			continue
		if a.global_position.distance_to(player().global_position) > 60.0:
			continue
		var sp := rig.cam.unproject_position(a.center())
		var d := sp.distance_to(mp)
		if d < bd:
			bd = d
			best = a
	return best

func _update_hover() -> void:
	hover = null
	hover_valid = false
	if ui_blocking() or ui.mouse_over_ui():
		return
	var mask := 1 | 2 | 4 | 8 | 16 | 32 | 128
	if world.zone != "dungeon":
		mask |= 64   # the crypt roof is ground when you are outside
	if world.build.active:
		mask = 1 | 16
	var hit := _mouse_ray(mask)
	if hit.is_empty():
		return
	hover_valid = true
	hover_point = hit.position
	hover_normal = hit.normal
	hover_collider = hit.collider
	if world.build.active:
		return
	var c: Object = hit.collider
	if c is Actor and not (c as Actor).dead and c != player():
		hover = c
	elif c is LootDrop or c is TreasureChest or c is ResourceNode or c is ForageNode or c is ExitPortal or c is QuestBoard:
		hover = c
	elif c is BuildPiece and (c as BuildPiece).is_interactive():
		hover = c
	if hover == null:
		var a := _screen_pick_actor(38.0)
		if a:
			hover = a
	if hover is ResourceNode and (hover as ResourceNode).hp <= 0:
		hover = null

func _set_outline(n: Node) -> void:
	if n == outlined:
		return
	if outlined and is_instance_valid(outlined):
		for mi in outlined.find_children("*", "MeshInstance3D", true, false):
			if (mi as MeshInstance3D).material_overlay == outline_mat:
				(mi as MeshInstance3D).material_overlay = null
		if outlined is LootDrop:
			(outlined as LootDrop).hovered = false
	outlined = n
	if n == null or not is_instance_valid(n):
		return
	var col := Color(1, 0.85, 0.4)
	if n is Actor:
		col = Color(1, 0.3, 0.25) if (n as Actor).team == Actor.Team.ENEMY else Color(0.5, 1, 0.55)
	outline_mat.albedo_color = col
	if n is LootDrop:
		(n as LootDrop).hovered = true
		return
	if n is ResourceNode:
		return
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.material_overlay == null and m.visible and not (m.mesh is QuadMesh):
			m.material_overlay = outline_mat

func _process(delta: float) -> void:
	if world == null or player() == null or not enabled:
		return
	_update_hover()
	_set_outline(hover if not world.build.active else null)
	var p := player()
	# WASD relative to the camera
	var dir := Vector3.ZERO
	if not ui_blocking() and not ui.text_focus():
		if Input.is_action_pressed("move_forward"):
			dir += rig.forward_flat()
		if Input.is_action_pressed("move_back"):
			dir -= rig.forward_flat()
		if Input.is_action_pressed("move_left"):
			dir -= rig.right_flat()
		if Input.is_action_pressed("move_right"):
			dir += rig.right_flat()
	if dir.length() > 0.1 and (p.target != null or p.interact_target != null or p.harvest != null):
		p.stop()
		p.harvest = null
	p.wasd_dir = dir
	# hold left mouse to keep walking toward the cursor
	if lmb_held and not world.build.active and hover_valid and hover == null:
		lmb_t -= delta
		if lmb_t <= 0.0:
			lmb_t = 0.12
			p.order_move(hover_point)
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		lmb_held = false
	# build ghost
	if world.build.active:
		world.build.update_ghost(hover_point, hover_normal, hover_collider, hover_valid)
		world.build.set_hover_from(hover_collider if hover_valid else null)
	# cursor + move marker
	var shape := Input.CURSOR_ARROW
	if hover is Actor and (hover as Actor).team == Actor.Team.ENEMY:
		shape = Input.CURSOR_CROSS
	elif hover != null:
		shape = Input.CURSOR_POINTING_HAND
	Input.set_default_cursor_shape(shape)
	if marker_t > 0.0:
		marker_t -= delta
		move_marker.visible = true
		var s := 0.6 + marker_t
		move_marker.scale = Vector3(s, 1, s)
		if marker_t <= 0.0:
			move_marker.visible = false

func _show_marker(at: Vector3) -> void:
	move_marker.global_position = at + Vector3.UP * 0.08
	marker_t = 0.5

func _unhandled_input(e: InputEvent) -> void:
	if world == null or player() == null or not enabled:
		return
	var p := player()
	var b := world.build
	if e is InputEventMouseButton and e.pressed:
		var mb := e as InputEventMouseButton
		_update_hover()
		if b.active:
			if mb.button_index == MOUSE_BUTTON_LEFT:
				b.try_place()
			elif mb.button_index == MOUSE_BUTTON_RIGHT:
				if b.hover_piece:
					var r: String = b.remove(b.hover_piece)
					if r != "":
						Game.notify.emit(r, Color(1, 0.5, 0.4))
				else:
					ui.toggle_build(false)
			return
		if p.dead:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if hover is Actor:
				var a := hover as Actor
				if p.hostile_to(a):
					p.order_attack(a)
				else:
					p.order_interact(a)
			elif hover != null:
				if hover is ResourceNode:
					p.start_harvest(hover)
				else:
					p.order_interact(hover)
			elif hover_valid:
				p.order_move(hover_point)
				_show_marker(hover_point)
				lmb_held = true
				lmb_t = 0.25
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			use_slot(spell_slot)
			get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and e.pressed and not e.echo:
		if b.active:
			if e.is_action("rotate"):
				b.rot = (b.rot + 1) % (8 if BuildSystem.kind_of(b.current) == "free" else 4)
				Audio.play("ui_switch_002", -10.0, 0.0)
			elif e.is_action("level_up"):
				b.build_level = min(b.build_level + 1, 1)
				Game.notify.emit("Building on floor %d" % (b.build_level + 1), Color(0.9, 0.85, 0.7))
			elif e.is_action("level_down"):
				b.build_level = max(b.build_level - 1, 0)
				Game.notify.emit("Building on floor %d" % (b.build_level + 1), Color(0.9, 0.85, 0.7))
			elif e.is_action("delete"):
				if b.hover_piece:
					var r2: String = b.remove(b.hover_piece)
					if r2 != "":
						Game.notify.emit(r2, Color(1, 0.5, 0.4))
		for i in 8:
			if e.is_action("hot_%d" % (i + 1)):
				if b.active:
					ui.build_hotkey(i)
				else:
					if not (ui.try_hotkey_assign(i) if ui else false):
						use_slot(Game.hotbar[i])
				get_viewport().set_input_as_handled()
				return
		if e.is_action("interact"):
			interact_nearest()
		elif e.is_action("jump"):
			if not p.dead:
				p.jump()
			get_viewport().set_input_as_handled()
		elif e.is_action("light"):
			(p as Hero).toggle_light()
		elif e.is_action("formation"):
			var fs := ["wedge", "line", "column"]
			world.set_formation(fs[(fs.find(world.formation) + 1) % fs.size()])
			Game.notify.emit("Formation: " + world.formation.capitalize(), Color(0.8, 0.9, 1.0))
			Audio.play("ui_switch_002", -6.0, 0.0)
		elif e.is_action("behavior"):
			var bs := ["aggressive", "defensive", "passive", "hold"]
			world.set_behavior(bs[(bs.find(world.party_behavior) + 1) % bs.size()])
			Game.notify.emit("Party stance: " + world.party_behavior.capitalize(), Color(0.8, 0.9, 1.0))
			Audio.play("ui_switch_002", -6.0, 0.0)

func use_slot(id: String) -> void:
	var p := player()
	if id == "" or p.dead:
		return
	if Game.BASES.has(id):
		if ui:
			ui.use_base(id)
		elif id.begins_with("potion"):
			p.drink(id)
		return
	if id in ["fireball", "heal", "power_strike", "volley"]:
		if id == "fireball" or id == "heal":
			spell_slot = id
		var t: Actor = hover as Actor if hover is Actor else null
		var ground := hover_point if hover_valid else p.global_position + Vector3(sin(p.face_yaw), 0, cos(p.face_yaw)) * 8.0
		if t and t.team == Actor.Team.NEUTRAL:
			t = null
		if id in ["fireball", "volley", "power_strike"] and t == null:
			# aim at the enemy closest to the cursor if there is one
			var near := _screen_pick_actor(90.0)
			if near and near.team == Actor.Team.ENEMY:
				t = near
		p.use_ability(id, t, ground)

## Things that F / the prompt can reach: loot, chests, NPCs, plus the spatial grid of trees,
## rocks and forage (those are too many for a group scan on the big map).
func _candidates(p: Actor) -> Array:
	var out: Array = get_tree().get_nodes_in_group("loot") + get_tree().get_nodes_in_group("interactable")
	out.append_array(world.grid_near(p.global_position, 5.0))
	for lot in world.build.lots:
		if lot.origin.distance_to(p.global_position) < 50.0:
			for bp in lot.pieces.values():
				if (bp as BuildPiece).is_interactive() and (bp as BuildPiece).def_id != "door":
					out.append(bp)
	return out

func interact_nearest() -> void:
	var p := player()
	var best: Node = null
	var bd := 4.0
	for n in _candidates(p):
		if n == p or not (n is Node3D):
			continue
		if n is Actor and (n as Actor).dead:
			continue
		if n is ForageNode and not (n as ForageNode).ready_to_pick():
			continue
		var d := p.flat_dist((n as Node3D).global_position)
		if d < bd:
			bd = d
			best = n
	if best:
		if best is ResourceNode:
			p.start_harvest(best)
		else:
			p.order_interact(best)

## The thing the hero would interact with if F were pressed (for the HUD prompt).
func prompt_target() -> Node:
	var p := player()
	var best: Node = null
	var bd := 3.2
	for n in _candidates(p):
		if n == p or not (n is Node3D):
			continue
		if n is Actor and (n as Actor).dead:
			continue
		if n is ForageNode and not (n as ForageNode).ready_to_pick():
			continue
		var d := p.flat_dist((n as Node3D).global_position)
		if d < bd:
			bd = d
			best = n
	return best
