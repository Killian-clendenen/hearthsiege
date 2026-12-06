class_name BuildPiece
extends StaticBody3D
## One placed building piece (wall, roof, bed, chest...). Interactive pieces (doors, beds, chests,
## fireplaces, benches, lamps) respond to `interact`.

var def_id := ""
var lot = null                 # BuildLot
var key := ""                  # slot key inside the lot
var i := 0
var j := 0
var side := 0
var level := 0
var rot := 0
var free_pos := Vector3.ZERO
var free_yaw := 0.0
var data := {}
var door_hinge: Node3D
var door_open := false
var fire_node: Node3D
var lamp_light: OmniLight3D
var sound: AudioStreamPlayer3D

func is_kind(k: String) -> bool:
	return BuildSystem.PIECES[def_id]["kind"] == k

func interact_name() -> String:
	match def_id:
		"door":
			return "Close door" if door_open else "Open door"
		"bed":
			return "Sleep (set respawn)"
		"chest":
			return "Open storage chest"
		"bench":
			return "Use crafting bench"
		"fireplace":
			return "Douse fire" if data.get("lit", true) else "Light fire"
		"lamp":
			return "Toggle lamp"
	return BuildSystem.PIECES[def_id]["name"]

func is_interactive() -> bool:
	return def_id in ["door", "bed", "chest", "bench", "fireplace", "lamp"]

func interact_reach() -> float:
	return 2.6 if def_id != "bed" else 3.0

func interact(by: Actor) -> void:
	match def_id:
		"door":
			toggle_door()
		"bed":
			if Game.world:
				Game.world.sleep_in_bed(self)
		"chest":
			if Game.world:
				Game.world.open_chest(self)
		"bench":
			if Game.world:
				Game.world.open_crafting(self)
		"fireplace":
			set_lit(not data.get("lit", true))
		"lamp":
			if lamp_light:
				lamp_light.visible = not lamp_light.visible
				Audio.play_at("metalClick", global_position, -6.0)

func toggle_door() -> void:
	if door_hinge == null:
		return
	door_open = not door_open
	var tw := create_tween()
	tw.tween_property(door_hinge, "rotation:y", deg_to_rad(-100.0) if door_open else 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	Audio.play_at("doorOpen_1" if door_open else "doorClose_1", global_position, -2.0)

func set_lit(on: bool) -> void:
	data["lit"] = on
	if fire_node:
		fire_node.visible = on
	if sound:
		if on:
			sound.play()
		else:
			sound.stop()
	Audio.play_at("fire" if on else "cloth3", global_position, -6.0)
