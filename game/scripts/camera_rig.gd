class_name CameraRig
extends Node3D
## Isometric-ish orbit camera: follows the hero, Q/E or middle-drag to orbit, wheel to zoom.

var cam: Camera3D
var target: Node3D
var yaw := deg_to_rad(20.0)
var pitch := deg_to_rad(-48.0)
var distance := 14.0
var want_distance := 14.0   # v0.7: a touch closer (people looked tiny at 17)
var want_yaw := yaw
var min_dist := 6.0
var max_dist := 34.0
var dragging := false
var focus := Vector3.ZERO
var cinematic := false
var cine_t := 0.0
var cine_center := Vector3.ZERO
var cine_radius := 40.0
var cine_height := 16.0
var shake_off := Vector3.ZERO
var manual := false   ## v0.7: the story intro drives the camera directly
## v0.17 (Dad: "when we enter them we could reduce the height and angle... an over the shoulder
## third-person view"): inside caves, crypts and buildings the camera eases down behind the hero's
## right shoulder, swings round behind them as they walk, and pulls in when rock is in the way.
var indoor_k := 0.0          # 0 = overhead, 1 = over the shoulder (eased)
var ots_distance := 5.2
var ots_pitch := deg_to_rad(-17.0)
var _manual_turn_t := 0.0
var ots_enabled := true
var last_cam_safe := false   # true when the camera was pulled in front of a wall last frame

func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = 50.0
	cam.near = 0.3
	cam.far = 900.0
	add_child(cam)
	cam.current = true

func snap() -> void:
	if target:
		focus = target.global_position
	distance = want_distance
	yaw = want_yaw
	_apply(0.0)

func _unhandled_input(e: InputEvent) -> void:
	if cinematic or manual:
		return
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			if indoor_k > 0.5:
				ots_distance = clampf(ots_distance * 0.9, 2.8, 10.0)
			else:
				want_distance = clampf(want_distance * 0.9, min_dist, max_dist)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			if indoor_k > 0.5:
				ots_distance = clampf(ots_distance * 1.1, 2.8, 10.0)
			else:
				want_distance = clampf(want_distance * 1.1, min_dist, max_dist)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			dragging = mb.pressed
	elif e is InputEventMouseMotion and dragging:
		var mm := e as InputEventMouseMotion
		want_yaw -= mm.relative.x * 0.008
		_manual_turn_t = 2.5
		if indoor_k > 0.5:
			ots_pitch = clampf(ots_pitch - mm.relative.y * 0.005, deg_to_rad(-45.0), deg_to_rad(-5.0))
		else:
			pitch = clampf(pitch - mm.relative.y * 0.005, deg_to_rad(-75.0), deg_to_rad(-22.0))

func _process(delta: float) -> void:
	if manual:
		return
	if cinematic:
		cine_t += delta * 0.035
		var p := cine_center + Vector3(cos(cine_t) * cine_radius, cine_height, sin(cine_t) * cine_radius)
		global_position = Vector3.ZERO
		cam.global_position = p
		cam.look_at(cine_center + Vector3.UP * 4.0)
		return
	if Input.is_action_pressed("cam_left"):
		want_yaw += delta * 1.8
		_manual_turn_t = 2.5
	if Input.is_action_pressed("cam_right"):
		want_yaw -= delta * 1.8
		_manual_turn_t = 2.5
	_manual_turn_t = maxf(_manual_turn_t - delta, 0.0)
	_apply(delta)

## Inside an instance (and the old crypt)?
func indoors() -> bool:
	var w = Game.world
	return ots_enabled and w != null and w.zone == "dungeon"

func _apply(delta: float) -> void:
	if target and is_instance_valid(target):
		var tp := target.global_position
		focus = tp if delta == 0.0 else focus.lerp(tp, clampf(delta * 8.0, 0.0, 1.0))
	if delta > 0.0:
		distance = lerp(distance, want_distance, clampf(delta * 8.0, 0.0, 1.0))
		yaw = lerp_angle(yaw, want_yaw, clampf(delta * 10.0, 0.0, 1.0))
	var w = Game.world
	var want_k := 1.0 if indoors() else 0.0
	indoor_k = want_k if delta == 0.0 else move_toward(indoor_k, want_k, delta * 1.6)
	var k := indoor_k * indoor_k * (3.0 - 2.0 * indoor_k)   # smoothstep
	# behind the hero while they walk (unless you've just turned the camera yourself)
	if k > 0.5 and delta > 0.0 and _manual_turn_t <= 0.0 and target is Actor:
		var hero := target as Actor
		var strafing := InputMap.has_action("move_left") and (Input.is_action_pressed("move_left") or Input.is_action_pressed("move_right") or Input.is_action_pressed("move_back"))
		if hero.velocity.length() > 1.5 and not strafing:
			var behind := hero.face_yaw + PI
			want_yaw = lerp_angle(want_yaw, behind, clampf(delta * 2.2, 0.0, 1.0))
	var p := lerpf(pitch, ots_pitch, k)
	var dist := lerpf(distance, ots_distance, k)
	var off := Vector3(sin(yaw) * cos(p), -sin(p), cos(yaw) * cos(p)) * dist
	var shoulder := Vector3(cos(yaw), 0, -sin(yaw)) * 0.75 * k
	var look := focus + Vector3.UP * lerpf(1.2, 1.65, k) + shoulder
	if w and w.shake_amt > 0.0:
		shake_off = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * w.shake_amt * 0.35
		w.shake_amt = max(w.shake_amt - delta * 1.6, 0.0)
	else:
		shake_off = Vector3.ZERO
	var cp := look + off
	# v0.17 camera collision: a small sphere swept from the hero's head to the camera; the camera
	# stops short of the first wall it would pass through
	if k > 0.01 and is_inside_tree():
		var space := get_world_3d().direct_space_state
		var head := focus + Vector3.UP * 1.65
		var sph := SphereShape3D.new()
		sph.radius = 0.3
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = sph
		q.collision_mask = 1
		q.transform = Transform3D(Basis(), head)
		q.motion = cp - head
		var res := space.cast_motion(q)
		if res.size() == 2 and res[0] < 1.0:
			cp = head + (cp - head) * maxf(res[0], 0.08)
		last_cam_safe = res.size() == 2 and res[0] < 1.0
	cam.global_position = cp + shake_off
	cam.look_at(look + shake_off * 0.5)
	# crypt cutaway: walls between the camera and the hero dither out
	var cut := 1.0 if (w and w.zone == "dungeon") else 0.0
	RenderingServer.global_shader_parameter_set("cut_on", cut)
	if w:
		w.cut_active = cut > 0.0
	if cut > 0.0:
		RenderingServer.global_shader_parameter_set("cut_cam", cam.global_position)
		RenderingServer.global_shader_parameter_set("cut_focus", focus)

func forward_flat() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))

func right_flat() -> Vector3:
	return Vector3(cos(yaw), 0, -sin(yaw))
