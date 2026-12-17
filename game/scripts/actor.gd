class_name Actor
extends CharacterBody3D
## Every character in the game: the hero, companions, enemies and villagers. Handles the model,
## animation, movement (navmesh or direct steering), combat, damage, death and loot, plus the
## companion and enemy AI.

signal died(actor: Actor)
signal hurt(amount: float, src: Actor)   # v0.7: after armour; used by the hit feedback and tests

enum Team { PARTY, ENEMY, NEUTRAL, WILD }

const GRAVITY := 22.0
const JUMP_V := 7.4            # ~1.25 m hop
const STEP_H := 0.55           # automatic step-up height

var kind := "enemy"            # player / companion / enemy / npc / animal
var display_name := ""
var team := Team.ENEMY
var model: Node3D
var anim: AnimationPlayer
var skel: Skeleton3D
var anims := {}                # logical -> real animation name
var model_path := ""
var model_scale := 1.0
var model_yaw_offset := 0.0
var height := 2.2
var radius := 0.55

var hp := 50.0
var max_hp := 50.0
var mana := 0.0
var max_mana := 0.0
var mana_regen := 1.5
var hp_regen := 0.0
var armor := 0
var level := 1
var walk_speed := 3.2
var run_speed := 6.0
var dead := false

# combat
var target: Actor = null
var attack_kind := "melee"     # melee / ranged / magic
var attack_range := 2.0
var attack_interval := 1.4
var attack_cd := 0.0
var dmg_min := 4.0
var dmg_max := 7.0
var anim_lock := 0.0
var hit_timer := -1.0
var hit_target: Actor = null
var hit_mult := 1.0
var hit_cleave := false
var projectile := "bolt"       # for ranged / magic attackers
var threat := {}
var last_attacker: Actor = null
var stagger_resist := 0.1

# movement orders
var move_target := Vector3.ZERO
var has_move := false
var follow_dist := 0.4
var interact_target: Node = null
var wasd_dir := Vector3.ZERO
var face_yaw := 0.0
var stuck_t := 0.0
var sidestep := 0.0
var interact_stuck := 0.0     # seconds spent failing to close in on an interact target
var sidestep_dir := 1.0
var nav: NavigationAgent3D

# AI
var ai_enabled := true
var ai_state := "idle"
var home := Vector3.ZERO
var aggro_range := 13.0
var leash := 42.0
var wander_t := 0.0
var think_t := 0.0
var return_t := 0.0  ## v0.7: seconds spent walking home; a creature that can't get back settles where it is
var group_id := ""
var enemy_type := ""
var ignore_safe := false   ## v0.7: the tutorial whelp may stay inside the village safe zone
var waiting := false       ## v0.7: a companion not yet recruited, standing at its spot in the village
var xp_value := 12.0
var loot_level := 1
var loot_boost := 0.0
var gold_drop := Vector2i(2, 8)
var is_boss := false
var dormant := false
var dormant_wake := 9.0
var behavior := "aggressive"   # companions: aggressive / defensive / passive / hold (v0.5)
var garrison := false          # v0.16: a follower stationed at home (Party window -> Guard home)
var hold_pos := Vector3.INF    # v0.5: where a companion on "hold" stands
var style := "melee"           # v0.5: companion fighting style (melee / ranged)
var raider := false            # v0.5: village raiders may enter the safe zone
var follow_target: Actor = null   # v0.5: NPCs that tag along (the lost child)
var _drink_t := 0.0
var slot_index := 0
var spell_cd := {}
var boss_phase := 0
var leader: Actor = null
# territory (enemies and animals stay near their spawner)
var territory := Vector3.INF
var territory_r := 30.0
var spawner_id := ""
# wildlife
var flee_range := 12.0
var flee_t := 0.0
var flee_from := Vector3.ZERO
var flying := false
var fly_t := 0.0
# special traits
var regen_unless_fire := 0.0   # trolls: hp/s regenerated unless burned recently
var burn_t := 0.0
var single_anim := false       # morph-animated models with only a run cycle
# v0.9: bone-less creatures (the dragon, the giant squid) animate through a vertex shader
var anchored := false       # v0.10: rooted in place (the giant squid): turns and strikes, never walks
var on_boat := false        # v0.10: riding a boat or ship (no deep-water check)
var flex: ShaderMaterial = null
var flex_cur_amp := 0.0
var flex_amp := 0.08
var flex_speed := 1.4
var flex_phase := 0.0
var flex_moving := false
var flex_move_t := 0.0
var hover_h := 0.0   # v0.19: winged things (bats, wasps) fly at this height, bobbing
var _hover_ph := 0.0
var flex_hover := 0.0          # how high the model lifts off while moving (the dragon flies)
var flex_lunge_tw: Tween
var flex_lunge_v := Vector3.ZERO
# jumping / stepping
var jump_req := 0.0
var air_t := 0.0
var auto_jump_cd := 0.0
var last_floor_t := 0.0

# visuals
var attach_r: BoneAttachment3D
var attach_l: BoneAttachment3D
var flash_mat: StandardMaterial3D
var footstep_t := 0.0
var surface := "grass"
var shadow_blob: MeshInstance3D
var cur_anim := ""
## v0.11 co-op: net_id is the host's id for this actor; a net_mirror is a client-side copy driven
## by the host; net_peer != 0 marks the stand-in for another player's hero.
var net_id := -1
var net_mirror := false
var net_peer := 0
var last_logical := "idle"
var anim_seq := 0

# ------------------------------------------------------------------ setup
func setup_model(path: String, scale_: float, hide_meshes: Array = []) -> void:
	model_path = path
	if path.begins_with("human:"):
		# KayKit chibis were placed at 0.8; the v0.6 humans are real-size at 1.0
		scale_ = scale_ / 0.8 * Humans.scale_of(path.substr(6))
	model_scale = scale_
	model = Assets.inst(path)
	model.scale = Vector3.ONE * scale_
	add_child(model)
	var aps := model.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0:
		anim = aps[0]
		anim.animation_finished.connect(_on_anim_finished)
	var sks := model.find_children("*", "Skeleton3D", true, false)
	if sks.size() > 0:
		skel = sks[0]
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name) in hide_meshes:
			mi.visible = false
	flash_mat = StandardMaterial3D.new()
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.albedo_color = Color(1, 1, 1, 0)
	flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = flash_mat
	_resolve_anims()

func _find_anim(cands: Array) -> String:
	if anim == null:
		return ""
	var list := anim.get_animation_list()
	for c in cands:
		if anim.has_animation(c):
			return c
	for c in cands:
		for a in list:
			if String(a).ends_with("|" + c):
				return a
	return ""

func _resolve_anims() -> void:
	if flex != null:
		# shader-animated creatures (the dragon): every logical clip is "present"
		for k in ["idle", "combat_idle", "walk", "run", "fly", "attack1", "attack2", "attack3", "hit", "death", "dormant"]:
			anims[k] = "flex_" + k
		return
	var table := {
		# (v0.6: the trailing names are the Universal Animation Library's, used by the human models)
		"idle": ["Idle", "Unarmed_Idle", "Idle_Loop", "Flying_Idle", "Spider_Idle", "Bat_Flying", "Wasp_Flying", "Snake_Idle"],
		"combat_idle": ["2H_Melee_Idle", "Idle_Combat", "Sword_Idle", "Idle", "Idle_Loop", "Spider_Idle", "Bat_Flying", "Wasp_Flying", "Snake_Idle"],
		"walk": ["Walking_A", "Walk", "Walking_D_Skeletons", "Walk_Loop", "Flying_Idle", "Spider_Walk", "Bat_Flying", "Wasp_Flying", "Snake_Walk"],
		"run": ["Running_A", "Gallop", "Run", "Running_B", "Jog_Fwd", "Walk", "Fast_Flying", "Spider_Walk", "Bat_Flying", "Wasp_Flying", "Snake_Walk"],
		"attack1": ["1H_Melee_Attack_Chop", "Attack", "Weapon", "Punch", "Bite_Front", "Headbutt", "Sword_Attack", "Spider_Attack", "Bat_Attack", "Wasp_Attack", "Snake_Attack"],
		"attack2": ["1H_Melee_Attack_Slice_Diagonal", "Attack", "Weapon", "Punch", "Sword_Attack", "Spider_Attack", "Bat_Attack2", "Wasp_Attack", "Snake_Attack", "Bite_Front"],
		"attack3": ["1H_Melee_Attack_Slice_Horizontal", "Attack", "Weapon", "Punch_Cross", "Sword_Attack", "Spider_Attack", "Bat_Attack", "Wasp_Attack", "Snake_Attack", "Bite_Front"],
		"attack2h": ["2H_Melee_Attack_Chop", "Attack", "Weapon", "Sword_Attack"],
		"attack2h_b": ["2H_Melee_Attack_Slice", "Attack", "Weapon", "Sword_Attack"],
		"spin": ["2H_Melee_Attack_Spin", "Attack", "Weapon", "Sword_Attack"],
		"stab": ["1H_Melee_Attack_Stab", "Attack", "Punch_Jab", "Sword_Attack"],
		"shoot": ["1H_Ranged_Shoot", "Attack", "Pistol_Shoot"],
		"shoot2h": ["2H_Ranged_Shoot", "1H_Ranged_Shoot", "Attack", "Pistol_Shoot"],
		"cast": ["Spellcast_Shoot", "Attack", "Headbutt", "Spell_Simple_Shoot"],
		"cast_raise": ["Spellcast_Raise", "Spellcast_Shoot", "Attack", "Spell_Simple_Shoot"],
		"summon": ["Spellcast_Summon", "Spellcast_Long", "Spellcast_Raise", "Spell_Simple_Shoot"],
		"hit": ["Hit_A", "HitRecieve", "HitReact", "Idle_HitReact_Left", "Hit_Chest", "Bat_Hit"],
		"hit2": ["Hit_B", "HitRecieve", "HitReact", "Idle_HitReact_Right", "Hit_Head"],
		"death": ["Death_A", "Death", "Death01", "Spider_Death", "Bat_Death", "Wasp_Death"],
		"death2": ["Death_B", "Death_C_Skeletons", "Death", "Death01", "Spider_Death", "Bat_Death", "Wasp_Death"],
		"interact": ["Interact", "PickUp"],
		"pickup": ["PickUp", "Interact", "PickUp_Table"],
		"use": ["Use_Item", "Interact"],
		"cheer": ["Cheer", "Dance"],
		"taunt": ["Taunt_Longer", "Taunt", "Cheer"],
		"awaken": ["Skeletons_Awaken_Floor", "Spawn_Ground_Skeletons", "Spawn_Ground"],
		"dormant": ["Skeletons_Inactive_Floor_Pose", "Lie_Pose", "Death01"],
		"spawn": ["Spawn_Ground_Skeletons", "Spawn_Ground"],
		"sit": ["Sit_Chair_Idle", "Sit_Floor_Idle", "Sitting_Idle"],
		"talk": ["Idle_B", "Cheer", "Idle_Talking", "Idle"],
		"lie": ["Lie_Idle", "Lie_Pose"],
		"block": ["Blocking", "Block", "Sword_Idle"],
		"eat": ["Eating"],
		"jump": ["Jump_Full_Short", "Jump_Start", "Jump", "Gallop_Jump", "Jump_Idle", "Spider_Jump"],
		"fly": ["Jump", "Walk"],
	}
	for k in table:
		anims[k] = _find_anim(table[k])
	for k in ["idle", "combat_idle", "walk", "run", "sit", "lie", "block", "eat"]:
		var n: String = anims[k]
		if n != "":
			anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	for k in ["dormant"]:
		var n: String = anims[k]
		if n != "":
			anim.get_animation(n).loop_mode = Animation.LOOP_NONE

func play(logical: String, blend: float = 0.15, speed: float = 1.0, restart: bool = false) -> float:
	if logical != last_logical or restart:
		anim_seq += 1
	last_logical = logical
	if flex != null:
		return _flex_play(logical, speed)
	if anim == null:
		return 0.0
	var n: String = anims.get(logical, "")
	# v0.7.1: a human with a one-handed melee weapon idles in the sword stance (the relaxed idle
	# held the blade out sideways at the hip)
	if logical == "idle" and attach_r != null and attack_kind == "melee" and String(anims.get("combat_idle", "")).ends_with("Sword_Idle"):
		n = anims["combat_idle"]
	if single_anim:
		var only: String = anim.get_animation_list()[0]
		if logical in ["idle", "combat_idle", "dormant", "talk", "eat"]:
			anim.play(only, blend)
			anim.speed_scale = 0.0
			cur_anim = only
			return 0.0
		if logical == "death" or logical == "death2":
			anim.speed_scale = 0.0
			if model:
				var tw := create_tween()
				tw.tween_property(model, "rotation:z", PI * 0.5, 0.6)
			return 0.8
		if logical.begins_with("attack") or logical == "hit" or logical == "hit2":
			if model:
				var tw := create_tween()
				if logical.begins_with("attack"):
					# v0.7: rear up, then lunge forward and swipe (the bear has no attack clip)
					var fwd := Vector3(sin(face_yaw), 0, cos(face_yaw))
					tw.tween_property(model, "rotation:x", -0.5, 0.22).set_trans(Tween.TRANS_SINE)
					tw.parallel().tween_property(model, "position", Vector3.UP * 0.35, 0.22)
					tw.tween_property(model, "rotation:x", 0.25, 0.12)
					tw.parallel().tween_property(model, "position", fwd * 0.7, 0.12)
					tw.tween_property(model, "rotation:x", 0.0, 0.3)
					tw.parallel().tween_property(model, "position", Vector3.ZERO, 0.3)
					Audio.play_at("creature_roar_01" if randf() < 0.3 else "creature_hurt_01", global_position, -8.0, 0.25)
				else:
					tw.tween_property(model, "rotation:x", 0.3, 0.1)
					tw.tween_property(model, "rotation:x", 0.0, 0.25)
			anim.play(only, blend)
			anim.speed_scale = 1.6
			cur_anim = only
			return 0.9
		anim.play(only, blend)
		anim.speed_scale = speed
		cur_anim = only
		return anim.get_animation(only).length / max(speed, 0.01)
	if n == "" and (logical == "awaken" or logical == "spawn") and String(anims.get("death", "")) != "":
		# v0.9: rigs without a rise-from-the-floor clip (the re-rigged skeletons) play their
		# fall backwards, from lying on the floor to standing
		var dn: String = anims["death"]
		cur_anim = dn
		anim.play_backwards(dn, blend)
		anim.speed_scale = speed
		return anim.get_animation(dn).length / max(speed, 0.01)
	if n == "":
		return 0.0
	if n == cur_anim and not restart and anim.is_playing():
		anim.speed_scale = speed
		return anim.get_animation(n).length / max(speed, 0.01)
	cur_anim = n
	anim.play(n, blend)
	anim.speed_scale = speed
	if restart:
		anim.seek(0.0, true)
	return anim.get_animation(n).length / max(speed, 0.01)

## v0.9: shader-driven "animation" for flex creatures. Returns the clip length like play().
func _flex_play(logical: String, speed: float) -> float:
	match logical:
		"idle", "combat_idle", "talk", "dormant":
			# idle is asked for every frame the creature stands still, so a brief stop mid-flight
			# keeps it airborne; it settles once it has been still for a moment
			if flex_move_t <= 0.0:
				flex_moving = false
				flex_amp = 0.07; flex_speed = 1.3
			return 0.0
		"walk", "run", "fly", "jump":
			flex_moving = true
			flex_move_t = 0.6
			flex_amp = 0.42 if logical != "walk" else 0.34
			flex_speed = 6.0 if logical != "walk" else 4.4
			return 0.8 / max(speed, 0.01)
		"hit", "hit2":
			_flex_lunge([[Vector3(0, 0.12, -0.3), 0.08], [Vector3.ZERO, 0.25]])
			return 0.35
		"death", "death2":
			flex_moving = false
			flex_move_t = 0.0
			flex_amp = 0.0
			var tw := create_tween()
			tw.tween_method(func(v: float): flex.set_shader_parameter("fold", v), 0.0, 0.85, 1.0)
			if model:
				var tw2 := create_tween()
				tw2.tween_property(model, "position:y", 0.0, 0.5)
				tw2.tween_property(model, "rotation:z", PI * 0.42, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			_flex_lunge([[Vector3(0, -0.6, 0.3), 1.0]])
			return 1.4
		"interact", "pickup", "use", "cheer", "taunt", "awaken", "spawn", "sit", "lie", "block", "eat":
			return 0.0
	# every attack: rear the head back, then strike forward (fire comes out at the strike)
	flex_amp = 0.22; flex_speed = 2.4
	_flex_lunge([[Vector3(0, 0.35, -0.45), 0.4 / speed], [Vector3(0, -0.25, 0.75), 0.16 / speed], [Vector3.ZERO, 0.45 / speed]])
	return 1.0 / max(speed, 0.01)

func _flex_lunge(steps: Array) -> void:
	if flex_lunge_tw and flex_lunge_tw.is_valid():
		flex_lunge_tw.kill()
	flex_lunge_tw = create_tween()
	var from := flex_lunge_v
	for st in steps:
		flex_lunge_tw.tween_method(_set_flex_lunge, from, st[0], st[1]).set_trans(Tween.TRANS_SINE)
		from = st[0]

func _set_flex_lunge(v: Vector3) -> void:
	flex_lunge_v = v
	if flex:
		flex.set_shader_parameter("lunge", v)

func _flex_tick(delta: float) -> void:
	flex_move_t -= delta
	flex_cur_amp = move_toward(flex_cur_amp, flex_amp, delta * 0.6)
	flex.set_shader_parameter("flap_amp", flex_cur_amp)
	flex_phase = fmod(flex_phase + delta * flex_speed, TAU * 100.0)
	flex.set_shader_parameter("phase", flex_phase)
	if model and not dead and flex_hover > 0.0:
		var want := flex_hover if flex_moving else 0.0
		model.position.y = move_toward(model.position.y, want + (sin(flex_phase) * 0.12 if want > 0.0 else 0.0), delta * 2.2)

func _on_anim_finished(_n: StringName) -> void:
	if dead:
		return
	cur_anim = ""

func _ready() -> void:
	add_to_group("actors")
	if team == Team.ENEMY:
		add_to_group("enemies")
	elif team == Team.PARTY:
		add_to_group("party")
	elif team == Team.WILD:
		add_to_group("wild")
	_set_collision()
	floor_snap_length = 0.6
	floor_max_angle = deg_to_rad(52)

## v0.16: layers 2 = the party, 4 = enemies and wildlife, 128 = villagers and other neutrals.
## The hero and followers never push each other (no getting pinned in a corner), but they still
## bump into the world, enemies and villagers.
func _set_collision() -> void:
	collision_layer = 2 if team == Team.PARTY else (4 if team == Team.ENEMY or team == Team.WILD else 128)
	collision_mask = 1 | 4 | 16 | 64 | 128
	if team != Team.PARTY:
		collision_mask |= 2
	if kind == "npc":
		collision_mask = 1 | 16 | 64
	if team == Team.WILD:
		collision_mask = 1 | 16 | 64
	safe_margin = 0.02
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = radius
	cap.height = max(height * 0.85, radius * 2.0 + 0.1)
	cs.shape = cap
	cs.position.y = cap.height * 0.5
	add_child(cs)
	nav = NavigationAgent3D.new()
	nav.path_desired_distance = 0.8
	nav.target_desired_distance = 0.6
	nav.radius = radius
	nav.height = height
	nav.avoidance_enabled = false
	add_child(nav)
	home = global_position
	if territory == Vector3.INF:
		territory = home
	face_yaw = rotation.y
	rotation.y = 0.0
	if model:
		model.rotation.y = face_yaw + model_yaw_offset
	if dormant:
		play("dormant", 0.0)
		if anim and anims["dormant"] != "":
			anim.seek(anim.get_animation(anims["dormant"]).length - 0.01, true)
		ai_state = "dormant"
	else:
		play("idle", 0.0)
		if anim:
			anim.seek(randf() * 1.5, true)

# ------------------------------------------------------------------ equipment visuals
const HAND_ALIAS := {"handslot.r": "hand_r", "handslot.l": "hand_l"}

func attach(bone: String, path: String, prev: BoneAttachment3D) -> BoneAttachment3D:
	if prev != null:
		prev.queue_free()
	if path == "" or skel == null:
		return null
	var grip := Transform3D.IDENTITY
	if skel.find_bone(bone) == -1:
		# v0.6 humans (UE-style rig) have no KayKit hand slots: hold props in the hands instead
		var alt: String = HAND_ALIAS.get(bone, "")
		if alt == "" or skel.find_bone(alt) == -1:
			return null
		bone = alt
		grip = Humans.grip(alt == "hand_r")
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone
	skel.add_child(ba)
	var m := Assets.inst(path)
	if grip != Transform3D.IDENTITY:
		var g := Node3D.new()
		g.name = "Grip"
		g.transform = grip
		ba.add_child(g)
		g.add_child(m)
	else:
		ba.add_child(m)
	return ba

func set_weapon_model(path: String) -> void:
	attach_r = attach("handslot.r", path, attach_r)

func set_offhand_model(path: String) -> void:
	attach_l = attach("handslot.l", path, attach_l)

func set_mesh_visible(mesh_name: String, on: bool) -> void:
	if model == null:
		return
	for mi in model.find_children(mesh_name, "MeshInstance3D", true, false):
		mi.visible = on

# ------------------------------------------------------------------ helpers
func world() -> Node:
	return Game.world

func is_alive() -> bool:
	return not dead and is_inside_tree()

func center() -> Vector3:
	return global_position + Vector3.UP * height * 0.55

func flat_dist(p: Vector3) -> float:
	return Vector2(global_position.x - p.x, global_position.z - p.z).length()

func dist_to(a: Actor) -> float:
	return flat_dist(a.global_position)

func face_towards(p: Vector3, instant: bool = false) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() < 0.01:
		return
	var y := atan2(d.x, d.z)
	if instant:
		face_yaw = y
	else:
		face_yaw = lerp_angle(face_yaw, y, 0.5)
	if model:
		model.rotation.y = face_yaw + model_yaw_offset

func hostile_to(a: Actor) -> bool:
	if a == null or a.dead or a == self:
		return false
	if team == Team.NEUTRAL or a.team == Team.NEUTRAL:
		return false
	# wildlife can be hunted by the party but never picks fights
	if team == Team.WILD or a.team == Team.WILD:
		return team == Team.PARTY or a.team == Team.PARTY
	return team != a.team

# ------------------------------------------------------------------ orders (used by player + AI)
func order_move(p: Vector3, keep_target: bool = false) -> void:
	move_target = p
	has_move = true
	if not keep_target:
		target = null
		interact_target = null
	if nav and world() and world().nav_ready:
		nav.target_position = p

func order_attack(a: Actor) -> void:
	target = a
	interact_target = null
	has_move = false

func order_interact(n: Node) -> void:
	interact_target = n
	target = null
	has_move = false

func stop() -> void:
	has_move = false
	target = null
	interact_target = null

# ------------------------------------------------------------------ main loop
func _physics_process(delta: float) -> void:
	if flex != null:
		_flex_tick(delta)
	if hover_h > 0.0 and model:
		_hover_ph += delta * (7.0 if target != null else 4.0)
		var hw := 0.25 if dead else hover_h + sin(_hover_ph) * 0.18 - (0.5 if anim_lock > 0.0 else 0.0)
		model.position.y = move_toward(model.position.y, hw, delta * (6.0 if dead else 3.0))
	if net_mirror or net_peer != 0:
		return   # moved and animated by NetSession
	if dead:
		return
	attack_cd = max(attack_cd - delta, 0.0)
	anim_lock = max(anim_lock - delta, 0.0)
	for k in spell_cd.keys():
		spell_cd[k] = max(float(spell_cd[k]) - delta, 0.0)
	if max_mana > 0:
		mana = min(max_mana, mana + mana_regen * delta)
	if hp_regen > 0 and hp < max_hp:
		hp = min(max_hp, hp + hp_regen * delta)
	burn_t = max(burn_t - delta, 0.0)
	tactic_t = maxf(tactic_t - delta, 0.0)
	charge_t = maxf(charge_t - delta, 0.0)
	auto_jump_cd = max(auto_jump_cd - delta, 0.0)
	_poison_step(delta)
	if regen_unless_fire > 0.0 and hp < max_hp and burn_t <= 0.0:
		hp = min(max_hp, hp + regen_unless_fire * delta)
	if hit_timer >= 0.0:
		hit_timer -= delta
		if hit_timer < 0.0:
			_deliver_hit()
	if ai_enabled:
		think_t -= delta
		match kind:
			"companion":
				_ai_companion(delta)
			"enemy":
				_ai_enemy(delta)
			"npc":
				_ai_npc(delta)
			"animal":
				_ai_animal(delta)
	if flying:
		_fly_tick(delta)
		return
	if anchored:
		_anchored_tick()
		return
	_combat_tick()
	_move_tick(delta)

## v0.10: a rooted creature faces its target and strikes whatever comes within reach.
func _anchored_tick() -> void:
	has_move = false
	velocity = Vector3.ZERO
	if target == null:
		return
	if not is_instance_valid(target) or target.dead:
		target = null
		return
	face_towards(target.global_position)
	if dist_to(target) <= attack_range + target.radius and attack_cd <= 0.0 and anim_lock <= 0.0:
		start_attack(target)

func _combat_tick() -> void:
	if target != null:
		if not is_instance_valid(target) or target.dead:
			target = null
			tactic_t = 0.0
			return
		if tactic_t > 0.0 and anim_lock <= 0.0:
			move_target = tactic_pos
			has_move = true
			follow_dist = 0.6
			if nav and world() and world().nav_ready and nav.target_position.distance_to(move_target) > 1.0:
				nav.target_position = move_target
			return
		var rng := attack_range + target.radius
		var d := dist_to(target)
		if d <= rng:
			has_move = false
			face_towards(target.global_position)
			if attack_cd <= 0.0 and anim_lock <= 0.0:
				start_attack(target)
		elif anim_lock <= 0.0:
			move_target = target.global_position
			has_move = true
			if nav and world() and world().nav_ready:
				if nav.target_position.distance_to(move_target) > 1.0:
					nav.target_position = move_target
	elif interact_target != null:
		if not is_instance_valid(interact_target):
			interact_target = null
			return
		var p: Vector3 = interact_target.global_position
		var reach := 2.4
		if interact_target.has_method("interact_reach"):
			reach = interact_target.interact_reach()
		# can't get any closer (ledge, rock, den)? reach a little further rather than get stuck
		if interact_stuck > 0.8:
			reach += 3.0
		if flat_dist(p) <= reach:
			interact_stuck = 0.0
			has_move = false
			face_towards(p, true)
			var it := interact_target
			interact_target = null
			if it.has_method("interact"):
				it.interact(self)
		else:
			move_target = p
			has_move = true
			if nav and world() and world().nav_ready and nav.target_position.distance_to(p) > 0.5:
				nav.target_position = p

var slow_t := 0.0   # v0.8.1: stuck in spider webs
# v0.18 poison: damage over time (green numbers, a green tinge); antidotes cure it, poison
# resistance (gear) shortens and weakens it for the hero
var poison_t := 0.0
var poison_dps := 0.0
var _poison_tick := 0.0

func apply_poison(dps: float, dur: float, src: Actor = null) -> void:
	if dead or net_peer != 0 or net_mirror:
		return
	if team == Team.PARTY and Game.world and Game.world.god_mode:
		return
	if kind == "player":
		var res := clampf(Game.gear_mod("poison_res") / 100.0, 0.0, 0.85)
		dps *= 1.0 - res
		dur *= 1.0 - res * 0.6
	if dps <= 0.05:
		return
	var was := poison_t > 0.0
	poison_dps = maxf(poison_dps if was else 0.0, dps)
	poison_t = maxf(poison_t, dur)
	set_meta("poison_src", src)
	if not was:
		Fx.number(center() + Vector3.UP * 0.6, "Poisoned!", Color(0.45, 1.0, 0.35))
		if kind == "player":
			Game.notify.emit("You are poisoned! An antidote cures it.", Color(0.5, 1.0, 0.4))

func cure_poison() -> void:
	poison_t = 0.0
	poison_dps = 0.0

func _poison_step(delta: float) -> void:
	if poison_t <= 0.0:
		return
	poison_t -= delta
	_poison_tick -= delta
	if _poison_tick <= 0.0:
		_poison_tick = 1.0
		var dmg := poison_dps
		hp -= dmg
		Fx.number(center() + Vector3.UP * 0.3, "%d" % ceili(dmg), Color(0.45, 1.0, 0.35))
		Fx.burst(center(), Color(0.4, 0.9, 0.3), 5, 1.0, 0.08, 0.4, 1.0, true)
		if hp <= 0.0:
			if (kind == "npc" and not has_meta("hired")) or (kind == "companion" and waiting):
				hp = 1.0
			else:
				var src = get_meta("poison_src", null) if has_meta("poison_src") else null
				die(src if src != null and is_instance_valid(src) else null)
	if poison_t <= 0.0:
		poison_dps = 0.0

# v0.13.1: per-family tactics (see Families): a short move that overrides the chase
# (circling, flanking, hopping back, fleeing) and a straight-line charge.
var tactic_t := 0.0
var tactic_pos := Vector3.ZERO
var charge_t := 0.0
var charge_mul := 1.0

func tactic(pos: Vector3, dur: float) -> void:
	if Layout.generated and not raider and not ignore_safe and Layout.in_safe(pos, 6.0):
		return
	tactic_pos = pos
	tactic_t = dur

func charge(dur: float, mul: float) -> void:
	charge_t = dur
	charge_mul = mul
	tactic_t = 0.0

func _move_tick(delta: float) -> void:
	var want := Vector3.ZERO
	var speed := run_speed
	if kind == "animal" and flee_t <= 0.0:
		speed = walk_speed
	if slow_t > 0.0:
		slow_t -= delta
		speed *= 0.45
	if kind == "player":
		# v0.18 boots: speed, and wading through shallow water slows you unless they're heron boots
		speed *= 1.0 + Game.gear_mod("move_pct") / 100.0
		if global_position.y < Layout.WATER_Y + 0.6 and Layout.water_depth(global_position.x, global_position.z) > 0.3 and Game.gear_mod("water_walk") <= 0.0:
			speed *= 0.7
		floor_max_angle = deg_to_rad(52.0 + Game.gear_mod("climb"))
	if charge_t > 0.0:
		speed *= charge_mul
	if anim_lock > 0.0:
		want = Vector3.ZERO
	elif wasd_dir.length() > 0.1:
		want = wasd_dir.normalized()
		has_move = false
	elif has_move:
		var to := move_target
		# if the navmesh can only get us to a different level than the target (e.g. the crypt
		# floor from the mound above it), ignore it and walk straight (stairs, ramps)
		var nav_ok: bool = nav != null and world() != null and world().nav_ready and absf(nav.get_final_position().y - move_target.y) < 2.5
		# v0.7: a bolting animal runs straight away (re-pathing every think made deer dither on the spot)
		if kind == "animal" and flee_t > 0.0:
			nav_ok = false
		if nav_ok and not nav.is_navigation_finished():
			var nxt := nav.get_next_path_position()
			if nxt.distance_to(global_position) > 0.05:
				to = nxt
		var d := Vector3(to.x - global_position.x, 0, to.z - global_position.z)
		var remain := flat_dist(move_target)
		if remain <= follow_dist:
			has_move = false
		else:
			want = d.normalized()
			if kind != "player" and remain < 3.0 and target == null:
				speed = lerp(walk_speed, run_speed, clampf(remain / 3.0, 0.0, 1.0))
	# simple unsticking: if we push but don't move, sidestep for a moment
	if sidestep > 0.0:
		sidestep -= delta
		if want.length() > 0.1:
			want = (want + want.cross(Vector3.UP) * sidestep_dir * 1.4).normalized()
	var hv := want * speed
	var grounded := is_on_floor()
	var accel := 12.0 if grounded else 4.0
	velocity.x = lerp(velocity.x, hv.x, clampf(delta * accel, 0, 1))
	velocity.z = lerp(velocity.z, hv.z, clampf(delta * accel, 0, 1))
	if grounded:
		last_floor_t = 0.0
		air_t = 0.0
	else:
		last_floor_t += delta
		air_t += delta
	jump_req = max(jump_req - delta, 0.0)
	if jump_req > 0.0 and (grounded or last_floor_t < 0.12) and anim_lock <= 0.0:
		jump_req = 0.0
		velocity.y = JUMP_V * (1.0 + (Game.gear_mod("jump") / 100.0 if kind == "player" else 0.0))
		last_floor_t = 1.0
		air_t = 0.01
		if want.length() > 0.1:
			velocity.x = want.x * max(speed, 4.0)
			velocity.z = want.z * max(speed, 4.0)
		play("jump", 0.08, 1.2, true)
		if kind == "player":
			Audio.play_at("cloth1", global_position, -10.0, 0.2)
	elif grounded and velocity.y <= 0.0:
		velocity.y = -1.0
	else:
		velocity.y -= GRAVITY * delta
	# v0.10: nobody swims - walking (or being pushed) into water deeper than the waist stops at
	# the edge, unless the step leads back towards shallower water. Decks and quays stand well above
	# the water line, so they never trip this.
	if not on_boat and global_position.y < Layout.WATER_Y + 0.7 and (absf(velocity.x) > 0.01 or absf(velocity.z) > 0.01):
		var hvn := Vector2(velocity.x, velocity.z).normalized() * 0.7
		var dn := Layout.water_depth(global_position.x + hvn.x, global_position.z + hvn.y)
		if dn > 1.05 and dn > Layout.water_depth(global_position.x, global_position.z) - 0.02:
			velocity.x = 0.0
			velocity.z = 0.0
	var before := global_position
	move_and_slide()
	var moved := Vector2(global_position.x - before.x, global_position.z - before.z).length()
	# automatic step-up onto low ledges (foundations, stairs, curbs)
	if want.length() > 0.1 and moved < speed * delta * 0.5 and last_floor_t < 0.2 and velocity.y <= 0.5:
		if _try_step(want):
			moved = speed * delta
	if interact_target != null and want.length() > 0.1 and moved < speed * delta * 0.35:
		interact_stuck += delta
	elif interact_target == null:
		interact_stuck = 0.0
	if want.length() > 0.1 and moved < speed * delta * 0.25:
		stuck_t += delta
		if stuck_t > 0.35:
			stuck_t = 0.0
			sidestep = 0.6
			sidestep_dir = -sidestep_dir if randf() < 0.3 else sidestep_dir
			# companions and creatures hop over small obstacles they keep bumping into
			if kind != "player" and team == Team.PARTY and auto_jump_cd <= 0.0 and is_on_wall():
				auto_jump_cd = 1.4
				jump()
	else:
		stuck_t = 0.0
	# safety: never fall through the world
	if global_position.y < -30.0 and world():
		global_position = world().ground_point(global_position) + Vector3.UP
	var hs := Vector2(velocity.x, velocity.z).length()
	if want.length() > 0.1 and hs > 0.3:
		var y := atan2(velocity.x, velocity.z)
		face_yaw = lerp_angle(face_yaw, y, clampf(delta * 12.0, 0, 1))
		if model:
			model.rotation.y = face_yaw + model_yaw_offset
	if air_t > 0.12 and velocity.y > -12.0 and anims.get("jump", "") != "":
		pass
	elif anim_lock <= 0.0 and not dormant_busy():
		if hs > walk_speed + 0.6:
			play("run", 0.18, clampf(hs / run_speed, 0.7, 1.4) * run_anim_speed())
		elif hs > 0.4:
			play("walk", 0.18, clampf(hs / walk_speed, 0.6, 1.6))
		else:
			play(idle_anim(), 0.25)
	if hs > 0.8 and is_on_floor():
		footstep_t -= delta * hs
		if footstep_t <= 0.0:
			footstep_t = 2.2
			if kind == "player" or (kind == "companion" and randf() < 0.5):
				var surf: String = world().surface_at(global_position) if world() else "grass"
				Audio.play_at("step_" + surf, global_position, -14.0 if kind == "player" else -19.0, 0.12)

func run_anim_speed() -> float:
	return 1.0

## Ask for a jump; it happens on the next physics tick if we are on (or just left) the ground.
func jump() -> void:
	jump_req = 0.2

## Tries to climb a ledge up to STEP_H tall in direction `dir`. Returns true when it stepped.
func _try_step(dir: Vector3) -> bool:
	var xf := global_transform
	var up := Vector3.UP * STEP_H
	if test_move(xf, up):
		return false
	var raised := xf.translated(up)
	var fwd: Vector3 = Vector3(dir.x, 0, dir.z).normalized() * max(radius * 0.7, 0.32)
	if test_move(raised, fwd):
		return false
	var moved := raised.translated(fwd)
	var col := KinematicCollision3D.new()
	if test_move(moved, Vector3.DOWN * (STEP_H + 0.1), col):
		if col.get_normal().y > 0.7:
			var dest := moved.origin + col.get_travel()
			var under := col.get_collider()
			if under is Node and (under as Node).has_meta("no_climb"):
				return false
			# creatures never climb onto props/rocks well above the ground (dens, caves, walls)
			if kind != "player" and team != Team.PARTY and world() and world().terrain and not Layout.in_dungeon(dest.x, dest.z, 0.5):
				if dest.y > world().terrain.height_at(dest.x, dest.z) + 1.0:
					return false
			if dest.y - xf.origin.y > 0.05:
				global_position = dest + Vector3.UP * 0.02
				velocity.y = 0.0
				return true
	return false

## Moves the actor (and its home) to a new spot, e.g. when spawned or unstuck.
func place_at(p: Vector3) -> void:
	global_position = p
	home = p

func idle_anim() -> String:
	if grazing and anims.get("eat", "") != "":
		return "eat"
	if target != null and anims.get("combat_idle", "") != "":
		return "combat_idle"
	return "idle"

func dormant_busy() -> bool:
	return ai_state == "dormant" or ai_state == "waking"

# ------------------------------------------------------------------ attacking
var heavy_weapon := false      # v0.7: two-handed brutes (giant, ogre, bandit lord) swing, never punch

## v0.7: archers shoot, casters cast, brutes swing; any clip the model lacks falls back to one it has
## (v0.6 casters punched at range and the dragon froze on a missing third attack).
func attack_anim() -> String:
	var opts: Array = ["attack1", "attack2", "attack3"]
	if attack_kind == "ranged":
		opts = ["shoot", "shoot2h"]
	elif attack_kind == "magic":
		opts = ["cast", "cast_raise"]
	elif heavy_weapon:
		opts = ["attack2h", "attack2h_b", "attack1"]
	var have: Array = opts.filter(func(k): return String(anims.get(k, "")) != "")
	if have.is_empty():
		have = ["attack1", "attack2", "attack3"].filter(func(k): return String(anims.get(k, "")) != "")
	if have.is_empty():
		return "attack1"
	return have[randi() % have.size()]

func start_attack(t: Actor) -> void:
	if t == null:
		return
	face_towards(t.global_position, true)
	var interval := attack_interval
	if kind == "player":
		interval = Game.attack_interval()
	attack_cd = interval
	if kind == "enemy":
		Families.on_attack(self)
	var a := attack_anim()
	var length := play(a, 0.1, 1.0, true)
	var spd := 1.0
	if length > interval * 0.95 and length > 0.0:
		spd = length / (interval * 0.95)
		play(a, 0.1, spd, true)
		length = length / spd
	anim_lock = min(length * 0.75, interval * 0.9) if length > 0 else 0.4
	hit_timer = (length * 0.42) if length > 0 else 0.25
	hit_target = t
	if attack_kind == "melee":
		Audio.play_at("swing", global_position, -8.0)

func _deliver_hit() -> void:
	var t := hit_target
	hit_target = null
	if dead or t == null or not is_instance_valid(t) or t.dead:
		hit_mult = 1.0
		hit_cleave = false
		return
	var dmg := roll_damage() * hit_mult
	match attack_kind:
		"melee":
			if dist_to(t) <= attack_range + t.radius + 1.2:
				t.take_damage(dmg, self, "melee")
				# v0.18: venomous bites (spiders, snakes...)
				if has_meta("venom") and not t.dead and randf() < float(get_meta("venom_chance", 0.45)):
					var vn: Array = get_meta("venom")
					t.apply_poison(float(vn[0]), float(vn[1]), self)
				if hit_cleave:
					for o in get_tree().get_nodes_in_group("actors"):
						var oa := o as Actor
						if oa != t and hostile_to(oa) and dist_to(oa) < 3.4:
							oa.take_damage(dmg * 0.6, self, "melee")
		"ranged":
			world().spawn_projectile(self, t, "bolt" if projectile == "bolt" else projectile, dmg, "ranged")
			Audio.play_at("metalLatch", global_position, -6.0)
			Audio.play_at("swing", global_position, -14.0, 0.3)
		"magic":
			world().spawn_projectile(self, t, projectile, dmg, "magic")
			Audio.play_at("fire", global_position, -10.0, 0.25)
	hit_mult = 1.0
	hit_cleave = false

func roll_damage() -> float:
	if kind == "player":
		return Game.roll_weapon_damage()
	return randf_range(dmg_min, dmg_max)

## Called when this actor deals damage (for skill XP and threat).
func on_dealt_damage(_amount: float, _kind: String, _victim: Actor) -> void:
	pass

func take_damage(amount: float, src: Actor, dkind: String = "melee") -> void:
	if dead:
		return
	if net_peer != 0:
		# another player's hero: their own game applies the damage
		if NetSession.is_host() and not (src != null and is_instance_valid(src) and src.team == Team.PARTY):
			NetSession.inst.forward_damage(net_peer, amount, dkind)
		return
	if net_mirror:
		# a creature the host runs: show the blow here, let the host apply it
		if src != null and is_instance_valid(src) and src.team == team:
			return
		var red := maxf(1.0, round(amount * (1.0 - float(armor) / (float(armor) + 45.0))))
		if src != null and is_instance_valid(src):
			src.on_dealt_damage(minf(red, maxf(hp, 0.0)), dkind, self)
		Fx.number(center() + Vector3.UP * 0.6, str(int(red)), Color(1, 0.95, 0.8), red > max_hp * 0.25)
		if flash_mat:
			flash_mat.albedo_color = Color(1, 1, 1, 0.55)
			var twm := create_tween()
			twm.tween_property(flash_mat, "albedo_color:a", 0.0, 0.18)
		_hit_feel(red, src, dkind)
		Fx.hit(center(), true)
		Audio.play_at("hit_flesh", global_position, -6.0)
		hp = maxf(hp - red, 1.0)
		NetSession.inst.send_hit(net_id, amount, dkind)
		return
	if team == Team.PARTY and Game.world and Game.world.god_mode:
		amount = 0.0
	if dkind == "fire":
		if regen_unless_fire > 0.0 and burn_t <= 0.0:
			Fx.number(center() + Vector3.UP * 1.0, "Burned! Regeneration stopped", Color(1.0, 0.6, 0.2))
		burn_t = 6.0
	if kind == "player" and Game.world:
		amount *= Game.buff_mod("dmg_taken", 1.0)
	var ar := armor
	if kind == "player":
		ar = Game.armor()
	var reduced := amount * (1.0 - float(ar) / (float(ar) + 45.0))
	reduced = max(1.0, round(reduced)) if amount > 0 else 0.0
	if (kind == "npc" and not has_meta("hired")) or (kind == "companion" and waiting):
		reduced = minf(reduced, maxf(hp - 1.0, 0.0))   # villagers (guards in a raid) are never killed
	var credited: float = min(reduced, max(hp, 0.0))
	hp -= reduced
	hurt.emit(reduced, src if src != null and is_instance_valid(src) else null)
	if src != null and is_instance_valid(src):
		last_attacker = src
		threat[src] = float(threat.get(src, 0.0)) + reduced
		src.on_dealt_damage(credited, dkind, self)
	var col := Color(1, 0.95, 0.8) if team == Team.ENEMY else Color(1, 0.35, 0.3)
	Fx.number(center() + Vector3.UP * 0.6, str(int(reduced)), col, reduced > max_hp * 0.25)
	if flash_mat:
		flash_mat.albedo_color = Color(1, 0.3, 0.2, 0.55) if team == Team.PARTY else Color(1, 1, 1, 0.55)
		var tw := create_tween()
		tw.tween_property(flash_mat, "albedo_color:a", 0.0, 0.18)
	_hit_feel(reduced, src, dkind)
	if enemy_type.begins_with("skeleton") or enemy_type == "boss":
		Fx.bone_hit(center())
		Audio.play_at("bones", global_position, -6.0)
	else:
		Fx.hit(center(), kind != "player" or randf() < 0.5)
		Audio.play_at("hit_flesh", global_position, -6.0)
	if hp <= 0:
		die(src)
		return
	if kind == "enemy":
		Families.on_hurt(self)
	_on_hurt(src, reduced)
	if reduced > max_hp * stagger_resist and anim_lock <= 0.05 and hit_timer < 0.0 and not is_boss:
		play("hit" if randf() < 0.5 else "hit2", 0.08, 1.3, true)
		anim_lock = 0.3

## v0.7.1 combat feel: the hero's blows jolt the camera and knock the model back a touch;
## the hero getting hurt flashes the screen edges red.
func _hit_feel(reduced: float, src: Actor, dkind: String) -> void:
	var w = world()
	if w == null or reduced <= 0.0:
		return
	if kind == "player":
		if w.ui and w.ui.has_method("hurt_flash"):
			w.ui.hurt_flash(clampf(reduced / maxf(max_hp, 1.0) * 4.0, 0.25, 1.0))
		return
	if src == null or not is_instance_valid(src) or src.kind != "player" or dkind != "melee":
		return
	var big := reduced > max_hp * 0.2
	w.shake(0.16 if big else 0.07)
	if model and not is_boss and not single_anim and stagger_resist < 0.8:
		var away := (global_position - src.global_position)
		away.y = 0.0
		if away.length() > 0.01:
			var kb := away.normalized() * (0.32 if big else 0.18)
			if not model.has_meta("rest_pos"):
				model.set_meta("rest_pos", model.position)
			var base: Vector3 = model.get_meta("rest_pos")
			var tw := create_tween()
			tw.tween_property(model, "position", base + kb, 0.06)
			tw.tween_property(model, "position", base, 0.16)

func _on_hurt(src: Actor, _amount: float) -> void:
	if kind == "animal":
		_start_flee(src.global_position if src != null else global_position + Vector3(1, 0, 0))
		return
	if kind == "enemy":
		if ai_state == "dormant":
			wake()
		if target == null and src != null:
			target = src
			ai_state = "chase"
			alert_pack(src)
	elif kind == "companion" and target == null and behavior != "passive" and src != null:
		target = src

func heal_amount(n: float) -> void:
	if dead:
		return
	var before := hp
	hp = min(max_hp, hp + n)
	if hp - before >= 1.0:
		Fx.number(center() + Vector3.UP * 0.7, "+%d" % int(hp - before), Color(0.45, 1.0, 0.5))

func die(killer: Actor) -> void:
	if dead:
		return
	dead = true
	hp = 0
	velocity = Vector3.ZERO
	has_move = false
	target = null
	collision_layer = 0
	collision_mask = 1
	remove_from_group("enemies")
	remove_from_group("wild")
	flying = false
	var length := play("death" if randf() < 0.6 else "death2", 0.1, 1.0, true)
	if anim and length > 0.0 and anim.has_animation(cur_anim):
		anim.get_animation(cur_anim).loop_mode = Animation.LOOP_NONE
	elif length <= 0.0 and model and flex == null:
		# v0.19: no death clip (the marsh viper): stop and roll over onto its side
		if anim:
			anim.pause()
		var tr := create_tween()
		tr.tween_property(model, "rotation:z", 1.45, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	died.emit(self)
	if world() and not net_mirror:
		world().on_actor_died(self, killer)
	if kind == "enemy" or kind == "animal":
		var tw := create_tween()
		tw.tween_interval(7.0)
		tw.tween_property(self, "position:y", position.y - 2.0, 2.5)
		tw.tween_callback(queue_free)

func revive(at: Vector3) -> void:
	dead = false
	hp = max_hp
	mana = max_mana
	global_position = at
	_set_collision()
	if not is_in_group("party") and team == Team.PARTY:
		add_to_group("party")
	cur_anim = ""
	play("idle", 0.0)
	target = null
	has_move = false

# ------------------------------------------------------------------ enemy AI
func alert_pack(src: Actor) -> void:
	if group_id == "" or src == null:
		return
	for o in get_tree().get_nodes_in_group("enemies"):
		var e := o as Actor
		if e != self and e.group_id == group_id and e.target == null and not e.dead:
			# v0.8.1: in a dungeon only the nearby rooms answer the call (the boss at the far end
			# used to run across the whole level at the first fight by the door)
			if group_id.begins_with("int_") and e.global_position.distance_to(global_position) > (18.0 if e.is_boss else 26.0):
				continue
			if e.ai_state == "dormant":
				e.wake()
			e.target = src
			e.ai_state = "chase"

func wake() -> void:
	if ai_state != "dormant":
		return
	ai_state = "waking"
	var l := play("awaken", 0.05, 1.3, true)
	anim_lock = max(l, 0.6)
	Audio.play_at("bones", global_position, -2.0)
	get_tree().create_timer(max(l, 0.6)).timeout.connect(func():
		if not dead:
			ai_state = "chase")

func nearest_hostile(max_d: float) -> Actor:
	var best: Actor = null
	var bd := max_d
	for o in get_tree().get_nodes_in_group("actors"):
		var a := o as Actor
		if not hostile_to(a):
			continue
		var d := dist_to(a)
		if d < bd:
			bd = d
			best = a
	return best

## v0.7 early-game ramp: near the village on the first day (or during the tutorial) the big
## creatures leave a passing hero alone and the small ones notice them late. Anything that is
## struck still fights back.
const GENTLE_TYPES := ["wolf", "goblin", "goblin_scout", "deer", "stag", "bird"]
func _aggro_now() -> float:
	if raider or is_boss or ignore_safe or not Game.early_ramp():
		return aggro_range
	if Layout.v2(global_position).distance_to(Layout.v2(Layout.VILLAGE)) > 260.0:
		return aggro_range
	return aggro_range * 0.5 if enemy_type in GENTLE_TYPES else 0.0

func _ai_enemy(delta: float) -> void:
	if ai_state == "waking":
		return
	if ai_state == "dormant":
		if think_t <= 0.0:
			think_t = 0.3
			var h := nearest_hostile(dormant_wake)
			if h:
				wake()
				target = h
				alert_pack(h)
		return
	if think_t > 0.0:
		return
	think_t = 0.25 + randf() * 0.1
	if is_boss:
		_boss_think()
	# the village is a safe zone: hostiles never hunt inside it and turn back at its edge
	if Layout.generated and not is_boss and not raider and not ignore_safe and (Layout.in_safe(global_position, 4.0) or (target != null and is_instance_valid(target) and Layout.in_safe(target.global_position, -6.0))):
		tactic_t = 0.0   # v0.14: a circling/charging beast must not finish its move into the village
		charge_t = 0.0
		if ai_state != "return":
			ai_state = "return"
			threat.clear()
			target = null
			order_move(home)
	if ai_state == "return":
		target = null
		return_t += 0.3
		if flat_dist(home) < 2.0 or (return_t > 14.0 and not Layout.in_safe(global_position, 4.0)):
			# home reached, or unreachable (fell off a ledge, blocked): settle here and stay alert
			if flat_dist(home) >= 2.0 and spawner_id == "":
				home = global_position
			ai_state = "idle"
			return_t = 0.0
			hp = max_hp
		else:
			order_move(home)
		return
	return_t = 0.0
	if target == null:
		var h := nearest_hostile(_aggro_now())
		if h and Layout.generated and not raider and not ignore_safe and Layout.in_safe(h.global_position, -6.0):
			h = null
		if h:
			target = h
			ai_state = "chase"
			alert_pack(h)
			_on_aggro()
		else:
			ai_state = "idle"
			wander_t -= 0.3
			if wander_t <= 0.0 and not is_boss:
				wander_t = randf_range(4.0, 9.0)
				var wr := clampf(territory_r * 0.45, 4.0, 14.0) if spawner_id != "" else 4.0
				var dest := home + Vector3(randf_range(-wr, wr), 0, randf_range(-wr, wr))
				if spawner_id != "" and Vector2(dest.x - territory.x, dest.z - territory.z).length() > territory_r:
					dest = territory + (dest - territory).normalized() * territory_r * 0.6
				if raider:
					# v0.7: once through the gate, raiders march on the square instead of loitering
					var goal := home if flat_dist(home) > 6.0 and not Layout.in_safe(global_position, -30.0) else Layout.VILLAGE
					dest = goal + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
					wander_t = 2.0
				if raider or not Layout.generated or not Layout.in_safe(dest, 8.0):
					order_move(dest, raider)
				follow_dist = 0.4
		return
	# switch to the biggest threat now and then
	if randf() < 0.15 and threat.size() > 0:
		var best: Actor = target
		var bt := 0.0
		for k in threat.keys():
			if is_instance_valid(k) and not (k as Actor).dead and float(threat[k]) > bt and dist_to(k) < aggro_range * 1.8:
				bt = float(threat[k])
				best = k
		target = best
	# leash: give up only when the prey itself has left the territory (a detour around a cliff
	# or a river used to make a creature drop a target standing right next to its home)
	var prey_far: bool = target == null or not is_instance_valid(target) or Vector2(target.global_position.x - home.x, target.global_position.z - home.z).length() > leash * 0.75
	if flat_dist(home) > leash and (prey_far or flat_dist(home) > leash * 1.8):
		ai_state = "return"
		threat.clear()
		target = null
		order_move(home)
		return
	# v0.13.1: family tactics (circle, flank, skirmish, charge, lunge, taunt)
	if target != null and not is_boss:
		Families.think(self)
	# ranged enemies keep their distance
	if attack_kind != "melee" and target and dist_to(target) < 5.0 and attack_cd > 0.4 and anim_lock <= 0.0:
		var away := (global_position - target.global_position)
		away.y = 0
		order_move(global_position + away.normalized() * 4.0, true)

func _on_aggro() -> void:
	Families.on_aggro(self)   # v0.13.1: each family reacts in its own way

func _boss_think() -> void:
	if target == null:
		return
	if boss_phase == 0:
		boss_phase = 1
		var l := play("taunt", 0.1, 1.0, true)
		anim_lock = l
		Audio.play_at("creature_roar_01", global_position, 4.0)
		if world():
			world().on_boss_engaged(self)
		return
	# v0.10.1: back in the fight after the bar was hidden (it gave up the chase earlier)
	if world() and world().ui and world().ui.boss_ref == null and not world().ui.boss_frame.visible:
		world().on_boss_engaged(self)
	var frac := hp / max_hp
	if (boss_phase == 1 and frac < 0.66) or (boss_phase == 2 and frac < 0.33):
		boss_phase += 1
		var l := play("summon", 0.1, 1.0, true)
		anim_lock = l
		attack_cd = l
		Audio.play_at("creature_roar_02", global_position, 3.0)
		if world():
			world().boss_summon(self, 3 if boss_phase == 2 else 4)
		return
	if float(spell_cd.get("slam", 0.0)) <= 0.0 and dist_to(target) < 5.5 and anim_lock <= 0.0:
		spell_cd["slam"] = 7.0
		var l := play("spin", 0.1, 0.9, true)
		anim_lock = l * 0.9
		attack_cd = l
		get_tree().create_timer(l * 0.45).timeout.connect(_boss_slam)
	if frac < 0.25:
		run_speed = 6.5

func _boss_slam() -> void:
	if dead:
		return
	Fx.dust(global_position, 24, Color(0.5, 0.45, 0.4))
	Fx.burst(global_position + Vector3.UP * 0.3, Color(0.7, 0.9, 1.0), 30, 9.0, 0.3, 0.4, -4.0, true, 90.0)
	Audio.play_at("mine", global_position, 2.0)
	if world():
		world().shake(0.5)
	for o in get_tree().get_nodes_in_group("party"):
		var a := o as Actor
		if not a.dead and dist_to(a) < 5.5:
			a.take_damage(randf_range(dmg_min, dmg_max) * 1.4, self, "melee")
			var push := (a.global_position - global_position)
			push.y = 0
			a.velocity += push.normalized() * 9.0

# ------------------------------------------------------------------ wildlife AI
var grazing := false

func _ai_animal(_delta: float) -> void:
	if think_t > 0.0:
		return
	think_t = 0.25 + randf() * 0.1
	if flee_t > 0.0:
		flee_t -= 0.3
		var away := global_position - flee_from
		away.y = 0
		if away.length() < 0.1:
			away = Vector3(1, 0, 0)
		var dest := global_position + away.normalized() * 9.0
		if Layout.generated and Layout.in_safe(dest, 10.0):
			dest = global_position + (global_position - Layout.VILLAGE).normalized() * 9.0
		# v0.7: veer around lakes and the village rather than running into them
		if Layout.generated:
			var base := away.normalized()
			for k in 7:
				var cand := global_position + base.rotated(Vector3.UP, [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8][k]) * 9.0
				if Layout.height(cand.x, cand.z) > Layout.WATER_Y + 0.3 and not Layout.in_safe(cand, 10.0):
					dest = cand
					break
		order_move(dest, true)
		follow_dist = 0.5
		if flee_t <= 0.0:
			has_move = false
		return
	for o in get_tree().get_nodes_in_group("party"):
		var a := o as Actor
		if not a.dead and dist_to(a) < flee_range:
			_start_flee(a.global_position)
			return
	if flat_dist(home) > territory_r + 30.0:
		grazing = false
		order_move(home)
		return
	wander_t -= 0.3
	if wander_t <= 0.0:
		wander_t = randf_range(3.0, 8.0)
		if randf() < 0.45:
			grazing = true
			has_move = false
		else:
			grazing = false
			var wr := clampf(territory_r * 0.6, 3.0, 16.0)
			order_move(home + Vector3(randf_range(-wr, wr), 0, randf_range(-wr, wr)))
			follow_dist = 0.4

func _start_flee(from: Vector3) -> void:
	grazing = false
	if enemy_type == "bird":
		if flying or dead:
			return
		flying = true
		fly_t = 0.0
		var away := global_position - from
		away.y = 0
		away = away.normalized() if away.length() > 0.1 else Vector3(randf_range(-1, 1), 0, 1).normalized()
		away = away.rotated(Vector3.UP, randf_range(-0.6, 0.6))
		velocity = away * randf_range(5.0, 7.0) + Vector3.UP * randf_range(3.0, 4.5)
		face_yaw = atan2(away.x, away.z)
		if model:
			model.rotation.y = face_yaw + model_yaw_offset
		var n := anims.get("fly", "") as String
		if n != "" and anim:
			anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		play("fly", 0.05, 2.2, true)
		Audio.play_at("cloth3", global_position, -6.0, 0.35)
		return
	if flee_t <= 0.0:
		Audio.play_at("item_wood_01", global_position, -14.0, 0.3)
	flee_t = 4.5
	flee_from = from

func _fly_tick(delta: float) -> void:
	fly_t += delta
	velocity.y = min(velocity.y + 1.5 * delta, 5.0)
	global_position += velocity * delta
	if fly_t > 7.0:
		queue_free()

# ------------------------------------------------------------------ companion AI
func _ai_companion(_delta: float) -> void:
	if garrison:
		if think_t > 0.0:
			return
		think_t = 0.4
		_drink_t -= 0.4
		if _drink_t <= 0.0:
			_drink_t = 1.0
			if Party.maybe_drink(self):
				_drink_t = 8.0
		_ai_warden()
		return
	if waiting:
		# not recruited yet: stand at the spot in the village, face passers-by
		if think_t <= 0.0:
			think_t = 0.5
			if flat_dist(home) > 1.5:
				order_move(home)
			elif leader and is_instance_valid(leader) and dist_to(leader) < 6.0:
				face_yaw = atan2(leader.global_position.x - global_position.x, leader.global_position.z - global_position.z)
		return
	if leader == null or not is_instance_valid(leader):
		return
	var ld := dist_to(leader)
	_drink_t -= get_physics_process_delta_time()
	if _drink_t <= 0.0:
		_drink_t = 1.0
		if Party.maybe_drink(self):
			_drink_t = 8.0
	var holding := behavior == "hold" and hold_pos != Vector3.INF and ld < 150.0
	if ld > 55.0 and not holding:
		global_position = world().ground_point(leader.global_position - leader_forward() * 3.0 + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)))
		target = null
		return
	if think_t > 0.0:
		return
	think_t = 0.2
	# support magic
	if _companion_spells():
		return
	if target != null and (not is_instance_valid(target) or target.dead):
		target = null
	if target != null and ((ld > 26.0 and not holding) or behavior == "passive"):
		target = null
	if target != null and holding and Vector2(target.global_position.x - hold_pos.x, target.global_position.z - hold_pos.z).length() > 16.0:
		target = null
	if target == null and behavior != "passive":
		var pick: Actor = null
		var range_ := 15.0 if behavior == "aggressive" else (10.0 if behavior == "hold" else 8.0)
		var bd := 1e9
		for o in get_tree().get_nodes_in_group("enemies"):
			var e := o as Actor
			if e.dead or e.ai_state == "dormant":
				continue
			var dl := e.dist_to(leader) if not holding else e.flat_dist(hold_pos)
			var engaged := e.target != null and is_instance_valid(e.target) and e.target.team == Team.PARTY
			if behavior == "defensive" and not engaged:
				continue
			if dl < range_ or (engaged and dl < range_ * 1.5):
				var dd := dist_to(e)
				if leader.target == e:
					dd -= 6.0
				if dd < bd:
					bd = dd
					pick = e
		if pick:
			target = pick
	# ranged style: keep some distance from whatever is attacking
	if target != null and style == "ranged" and attack_kind != "melee" and dist_to(target) < 4.5 and attack_cd > 0.3 and anim_lock <= 0.0:
		var away := global_position - target.global_position
		away.y = 0
		order_move(global_position + away.normalized() * 4.0, true)
		return
	if target == null:
		var slot = world().formation_slot(slot_index) if not holding else hold_pos
		if flat_dist(slot) > 1.6:
			order_move(slot, true)
			follow_dist = 0.8
		elif not has_move:
			face_yaw = lerp_angle(face_yaw, leader.face_yaw, 0.2)
			if model:
				model.rotation.y = face_yaw + model_yaw_offset

func leader_forward() -> Vector3:
	return Vector3(sin(leader.face_yaw), 0, cos(leader.face_yaw))

func _companion_spells() -> bool:
	if not spell_cd.has("heal"):
		return false
	if anim_lock > 0.0:
		return false
	# heal the most hurt party member
	if float(spell_cd["heal"]) <= 0.0 and mana >= 16:
		var worst: Actor = null
		var wf := 0.55
		for o in get_tree().get_nodes_in_group("party"):
			var a := o as Actor
			if a.dead or dist_to(a) > 16:
				continue
			var f := a.hp / a.max_hp
			if f < wf:
				wf = f
				worst = a
		if worst:
			spell_cd["heal"] = 5.0
			mana -= 16
			face_towards(worst.global_position, true)
			var l := play("cast_raise", 0.1, 1.2, true)
			anim_lock = l * 0.6
			var amount := 34.0 + level * 6.0
			get_tree().create_timer(l * 0.4).timeout.connect(func():
				if is_instance_valid(worst) and not worst.dead:
					worst.heal_amount(amount)
					Fx.heal(worst)
					Audio.play_at("heal", worst.global_position, -4.0))
			return true
	if behavior != "passive" and float(spell_cd.get("fireball", 1.0)) <= 0.0 and mana >= 18 and target != null and is_instance_valid(target) and not target.dead and dist_to(target) < 16:
		var near := 0
		for o in get_tree().get_nodes_in_group("enemies"):
			if (o as Actor).global_position.distance_to(target.global_position) < 4.0:
				near += 1
		if near >= 2 or target.max_hp > 150:
			spell_cd["fireball"] = 7.0
			mana -= 18
			face_towards(target.global_position, true)
			var l := play("cast", 0.1, 1.2, true)
			anim_lock = l * 0.6
			attack_cd = l * 0.8
			var t := target
			var dmg := 20.0 + level * 4.0
			get_tree().create_timer(l * 0.35).timeout.connect(func():
				if not dead and is_instance_valid(t):
					world().spawn_fireball(self, t.global_position, dmg))
			return true
	return false

# ------------------------------------------------------------------ villagers
func _ai_npc(_delta: float) -> void:
	if think_t > 0.0:
		return
	think_t = 1.0
	if has_meta("warden") and _ai_warden():
		return
	if follow_target != null and is_instance_valid(follow_target):
		think_t = 0.3
		if flat_dist(follow_target.global_position) > 3.5:
			walk_speed = 3.0
			run_speed = 6.4
			order_move(follow_target.global_position, true)
			follow_dist = 2.5
		return
	if wander_t > 0.0:
		wander_t -= 1.0
		return
	if leash > 0.0 and randf() < 0.25:
		wander_t = randf_range(4.0, 10.0)
		var off := Vector3(randf_range(-leash, leash), 0, randf_range(-leash, leash))
		order_move(home + off)
		follow_dist = 0.4
		walk_speed = 1.6
		run_speed = 1.8

## v0.7.1: village guards charge raiders that come near their post, then walk back.
func _ai_warden() -> bool:
	var best: Actor = null
	var bd := 30.0
	for o in get_tree().get_nodes_in_group("raiders"):
		var r := o as Actor
		if r == null or r.dead or not is_instance_valid(r):
			continue
		var d := dist_to(r)
		if d < bd and Vector2(r.global_position.x - home.x, r.global_position.z - home.z).length() < 70.0:
			bd = d
			best = r
	if best:
		if target != best:
			target = best
			interact_target = null
		run_speed = 0.0 if has_meta("tower") else 6.0   # v0.15: tower guards hold their platform
		think_t = 0.4
		return true
	if target != null:
		target = null
	if has_meta("tower") and flat_dist(home) < 2.0:
		return true
	if flat_dist(home) > (0.8 if has_meta("tower") else 2.0):
		walk_speed = 3.0
		run_speed = 4.5
		order_move(home)
		follow_dist = 0.4
		think_t = 0.6
		return true
	if hp < max_hp:
		hp = minf(max_hp, hp + 30.0)
	return follow_target == null

func interact_name() -> String:
	return display_name

func interact(_by: Actor) -> void:
	if kind == "npc" and world():
		world().talk(self)
	elif kind == "companion" and waiting and world():
		world().talk_recruit(self)
