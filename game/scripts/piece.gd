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
var crop_root: Node3D

## Garden crops: base item -> [model dir, model, scale, grow seconds, harvest min, max]
const CROPS := {
	"carrot": ["crops", "carrot", 0.32, 240.0, 3, 5],
	"turnip": ["crops", "turnip", 0.32, 240.0, 3, 5],
	"pumpkin": ["crops", "pumpkin", 0.55, 360.0, 1, 3],
	"wheat": ["crops", "wheat", 0.9, 200.0, 3, 6],
	"herb": ["nature", "plant_curl", 0.4, 300.0, 2, 4],
}

func is_kind(k: String) -> bool:
	return BuildSystem.PIECES[def_id]["kind"] == k

func interact_name() -> String:
	match def_id:
		"door":
			return "Close door" if door_open else "Open door"
		"bed", "bed_single":
			return "Sleep (set respawn)"
		"chest":
			return "Open storage chest"
		"bench":
			return "Use crafting bench"
		"salvage":
			return "Use the dismantling bench"
		"workbench":
			return "Use the field workbench (%s)" % Siege.tier_name()
		"fireplace", "campfire":
			return "Cook at the fire (hold Shift: douse/light)" if data.get("lit", true) else "Light the fire"
		"garden":
			var c: String = data.get("crop", "")
			if c == "":
				return "Plant the garden bed"
			if garden_ready():
				return "Harvest %s" % Game.BASES[c]["name"].to_lower()
			return "%s growing (%d%%)" % [Game.BASES[c]["name"], int(garden_progress() * 100)]
		"smelter":
			return "Use the smelter"
		"forge":
			return "Use the forge"
		"lamp", "wall_torch", "candles", "torch_post":
			return ("Snuff the " if lamp_light and lamp_light.visible else "Light the ") + BuildSystem.PIECES[def_id]["name"].to_lower()
	if Siege.DEF.has(def_id):
		var rc := Siege.repair_cost(self)
		if not rc.is_empty():
			return "Repair the %s (%s)" % [BuildSystem.PIECES[def_id]["name"].to_lower(), GameUI.cost_text(rc)]
		if Siege.DEF[def_id]["kind"] == "gate":
			return "Close the gate" if data.get("open", false) else "Open the gate"
	return BuildSystem.PIECES[def_id]["name"]

func is_interactive() -> bool:
	if Siege.DEF.has(def_id) or def_id == "workbench":
		return true
	return def_id in ["door", "bed", "bed_single", "chest", "bench", "salvage", "fireplace", "lamp", "wall_torch", "candles", "garden", "campfire", "smelter", "forge", "torch_post"]

func interact_reach() -> float:
	if Siege.DEF.has(def_id):
		return 3.6 if Siege.DEF[def_id]["kind"] in ["wall", "gate", "tower"] else 2.4
	return 3.0 if def_id in ["bed", "bed_single"] else 2.6

func interact(by: Actor) -> void:
	match def_id:
		"door":
			toggle_door()
		"bed", "bed_single":
			if Game.world:
				Game.world.sleep_in_bed(self)
		"chest":
			if Game.world:
				Game.world.open_chest(self)
		"bench", "smelter", "forge", "salvage", "workbench":
			if Game.world:
				Game.world.open_crafting(self)
		"fireplace", "campfire":
			if Input.is_key_pressed(KEY_SHIFT) or not data.get("lit", true):
				set_lit(not data.get("lit", true))
			elif Game.world:
				Game.world.open_cooking(self)
		"garden":
			garden_use()
		"lamp", "wall_torch", "candles", "torch_post":
			toggle_light()
		_:
			if Siege.DEF.has(def_id) and Game.world and Game.world.siege:
				if not Siege.repair_cost(self).is_empty():
					var why: String = Game.world.siege.repair(self)
					if why != "":
						Game.notify.emit(why, Color(1, 0.55, 0.4))
				elif Siege.DEF[def_id]["kind"] == "gate":
					Game.world.siege.toggle_gate(self)

func toggle_light() -> void:
	if lamp_light == null:
		return
	lamp_light.visible = not lamp_light.visible
	if fire_node:
		fire_node.visible = lamp_light.visible
	data["off"] = not lamp_light.visible
	Audio.play_at("metalClick" if def_id == "lamp" else ("fire" if lamp_light.visible else "cloth3"), global_position, -6.0)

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

# ------------------------------------------------------------------ garden bed
func garden_progress() -> float:
	var c: String = data.get("crop", "")
	if c == "":
		return 0.0
	var t := float(CROPS[c][3])
	return clampf((Game.play_time - float(data.get("planted", 0.0))) / t, 0.0, 1.0)

func garden_ready() -> bool:
	return data.get("crop", "") != "" and garden_progress() >= 1.0

## Plants the first crop the player can (seed pouch or one of the crop itself), or harvests.
func garden_use() -> String:
	var c: String = data.get("crop", "")
	if c != "":
		if not garden_ready():
			Game.notify.emit("The %s still needs time to grow." % Game.BASES[c]["name"].to_lower(), Color(0.9, 0.85, 0.6))
			return ""
		var n := randi_range(int(CROPS[c][4]), int(CROPS[c][5]))
		Game.add_item(Game.make_item(c, 0, n))
		Fx.number(global_position + Vector3.UP * 1.2, "+%d %s" % [n, Game.BASES[c]["name"]], Color(0.7, 1.0, 0.5))
		Audio.play_at("cloth1", global_position, -4.0)
		Game.add_skill_xp("nature_magic", 6.0)
		Game.flags["harvested_crops"] = int(Game.flags.get("harvested_crops", 0)) + n
		data["crop"] = ""
		refresh_garden()
		return c
	for crop in CROPS:
		var has_crop := Game.count_item(crop) > 0
		if has_crop or Game.count_item("seeds") > 0:
			if Game.count_item("seeds") > 0:
				Game.remove_one("seeds")
			else:
				Game.remove_one(crop)
			data["crop"] = crop
			data["planted"] = Game.play_time
			refresh_garden()
			Audio.play_at("dropLeather", global_position, -4.0)
			Game.notify.emit("Planted %s. Come back in a few minutes." % Game.BASES[crop]["name"].to_lower(), Color(0.7, 1.0, 0.6))
			return crop
	Game.notify.emit("You need a seed pouch, or a carrot, turnip, pumpkin, wheat or healing herb to plant.", Color(1, 0.6, 0.4))
	return ""

func refresh_garden() -> void:
	if crop_root == null:
		return
	for ch in crop_root.get_children():
		ch.queue_free()
	var c: String = data.get("crop", "")
	if c == "":
		return
	var def: Array = CROPS[c]
	var g := 0.25 + 0.75 * garden_progress()
	for k in 6:
		var m := Assets.model(def[0], def[1])
		m.scale = Vector3.ONE * float(def[2]) * g
		m.position = Vector3(-0.8 + (k % 3) * 0.8, 0.24, -0.32 + (k / 3) * 0.64)
		m.rotation.y = k * 1.3
		crop_root.add_child(m)
	data["_g"] = snappedf(g, 0.1)
