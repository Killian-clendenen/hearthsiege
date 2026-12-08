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
			want_distance = clampf(want_distance * 0.9, min_dist, max_dist)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			want_distance = clampf(want_distance * 1.1, min_dist, max_dist)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			dragging = mb.pressed
	elif e is InputEventMouseMotion and dragging:
		var mm := e as InputEventMouseMotion
		want_yaw -= mm.relative.x * 0.008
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
	if Input.is_action_pressed("cam_right"):
		want_yaw -= delta * 1.8
	_apply(delta)

func _apply(delta: float) -> void:
	if target and is_instance_valid(target):
		var tp := target.global_position
		focus = tp if delta == 0.0 else focus.lerp(tp, clampf(delta * 8.0, 0.0, 1.0))
	if delta > 0.0:
		distance = lerp(distance, want_distance, clampf(delta * 8.0, 0.0, 1.0))
		yaw = lerp_angle(yaw, want_yaw, clampf(delta * 10.0, 0.0, 1.0))
	var p := pitch
	var w = Game.world
	if w and w.zone == "dungeon":
		p = min(p, deg_to_rad(-58.0))
	var off := Vector3(sin(yaw) * cos(p), -sin(p), cos(yaw) * cos(p)) * distance
	var look := focus + Vector3.UP * 1.2
	if w and w.shake_amt > 0.0:
		shake_off = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * w.shake_amt * 0.35
		w.shake_amt = max(w.shake_amt - delta * 1.6, 0.0)
	else:
		shake_off = Vector3.ZERO
	var cp := look + off
	# keep the camera above the terrain
	if w and w.terrain and w.zone != "dungeon":
		var gh: float = w.terrain.height_at(cp.x, cp.z) + 1.5
		if cp.y < gh:
			cp.y = gh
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
