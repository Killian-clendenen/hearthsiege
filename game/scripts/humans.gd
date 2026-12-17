class_name Humans
extends RefCounted
## v0.6 (Dad: "more realistic models"): people are assembled from Quaternius's CC0 Universal Base
## Characters (heads, hair) and Modular Character Outfits - Fantasy (peasant and ranger clothes),
## all on one humanoid rig, animated with the CC0 Universal Animation Library. Real-world
## proportions (about 1.8 m) instead of the chibi KayKit adventurers.
##
## Use "human:<preset>" anywhere a model path is expected (Assets.inst understands it).

const DIR := "res://assets/humans/"
## body: outfit; head: Male/Female; hair, brows, beard: hair pieces; tex: alternate outfit texture;
## tint: outfit colour multiplier; skin: skin multiplier; hood: show the hood; scale: extra size.
const PRESETS := {
	"hero": {"body": "Male_Ranger", "head": "Male", "hair": "Hair_SimpleParted", "brows": "Eyebrows_Regular", "hair_tint": Color(0.3, 0.2, 0.12)},
	"bryn": {"body": "Male_Ranger", "head": "Male", "hair": "Hair_Long", "beard": "Hair_Beard", "brows": "Eyebrows_Regular", "tex": "T_Ranger_3_BaseColor", "tint": Color(0.95, 0.82, 0.7), "hair_tint": Color(0.5, 0.28, 0.14)},
	"elara": {"body": "Female_Ranger", "head": "Female", "hair": "Hair_Long", "brows": "Eyebrows_Female", "tint": Color(0.62, 0.66, 0.95), "hair_tint": Color(0.42, 0.16, 0.09)},
	"kestra": {"body": "Female_Ranger", "head": "Female", "hair": "Hair_Buns", "brows": "Eyebrows_Female", "tint": Color(0.72, 0.42, 0.36), "hair_tint": Color(0.12, 0.09, 0.08)},
	"wynn": {"body": "Male_Peasant", "head": "Male", "hair": "Hair_Long", "brows": "Eyebrows_Regular", "hood": true, "tint": Color(0.5, 0.7, 0.45), "hair_tint": Color(0.6, 0.4, 0.2)},
	"guard": {"body": "Male_Ranger", "head": "Male", "hair": "Hair_Buzzed", "brows": "Eyebrows_Regular", "tint": Color(0.75, 0.78, 0.85), "hair_tint": Color(0.2, 0.16, 0.12)},
	"captain": {"body": "Male_Ranger", "head": "Male", "hair": "Hair_Buzzed", "beard": "Hair_Beard", "brows": "Eyebrows_Regular", "tint": Color(0.7, 0.55, 0.5), "hair_tint": Color(0.55, 0.52, 0.5)},
	"elder": {"body": "Female_Ranger", "head": "Female", "hair": "Hair_Long", "brows": "Eyebrows_Female", "tex": "T_Ranger_3_BaseColor", "tint": Color(0.55, 0.62, 0.5), "hair_tint": Color(0.36, 0.2, 0.1)},
	"hessa": {"body": "Female_Peasant", "head": "Female", "hair": "Hair_Buns", "brows": "Eyebrows_Female", "tint": Color(0.7, 0.68, 0.72), "hair_tint": Color(0.9, 0.9, 0.92)},
	"marta": {"body": "Female_Peasant", "head": "Female", "hair": "Hair_Buns", "brows": "Eyebrows_Female", "hair_tint": Color(0.45, 0.2, 0.1)},
	"tamsin": {"body": "Female_Peasant", "head": "Female", "hair": "Hair_Long", "brows": "Eyebrows_Female", "tex": "T_Peasant_2_BaseColor", "hair_tint": Color(0.7, 0.55, 0.32)},
	"healer": {"body": "Female_Peasant", "head": "Female", "hair": "Hair_Long", "brows": "Eyebrows_Female", "tint": Color(1.1, 1.1, 1.15), "hair_tint": Color(0.75, 0.62, 0.4)},
	"scout": {"body": "Male_Ranger", "head": "Male", "hair": "Hair_Buzzed", "beard": "Hair_Beard", "brows": "Eyebrows_Regular", "tex": "T_Ranger_3_BaseColor", "tint": Color(0.55, 0.6, 0.45), "hair_tint": Color(0.62, 0.6, 0.56)},
	"envoy": {"body": "Female_Ranger", "head": "Female", "hair": "Hair_Buns", "brows": "Eyebrows_Female", "hood": true, "tint": Color(0.58, 0.58, 0.62), "hair_tint": Color(0.12, 0.1, 0.1)},
	"hunter": {"body": "Female_Ranger", "head": "Female", "hair": "Hair_Buns", "brows": "Eyebrows_Female", "tex": "T_Ranger_3_BaseColor", "hair_tint": Color(0.72, 0.58, 0.36)},
	"trader": {"body": "Male_Peasant", "head": "Male", "hair": "Hair_SimpleParted", "beard": "Hair_Beard", "brows": "Eyebrows_Regular", "tex": "T_Peasant_2_BaseColor", "hair_tint": Color(0.25, 0.18, 0.12)},
	"farmer": {"body": "Male_Peasant", "head": "Male", "hair": "Hair_Buzzed", "beard": "Hair_Beard", "brows": "Eyebrows_Regular", "hair_tint": Color(0.48, 0.3, 0.16)},
	"villager": {"body": "Male_Peasant", "head": "Male", "hair": "Hair_SimpleParted", "brows": "Eyebrows_Regular"},
	"monk": {"body": "Male_Peasant", "head": "Male", "hair": "Hair_Buzzed", "brows": "Eyebrows_Regular", "tint": Color(0.7, 0.55, 0.42)},
	"child": {"body": "Male_Peasant", "head": "Male", "hair": "Hair_SimpleParted", "brows": "Eyebrows_Regular", "tex": "T_Peasant_2_BaseColor", "scale": 0.72, "hair_tint": Color(0.78, 0.62, 0.36)},
	"peddler": {"body": "Male_Peasant", "head": "Male", "hair": "Hair_Long", "beard": "Hair_Beard", "brows": "Eyebrows_Regular", "tint": Color(0.85, 0.75, 0.6), "hair_tint": Color(0.5, 0.48, 0.45)},
	"pilgrim": {"body": "Male_Ranger", "head": "Male", "hair": "Hair_Buzzed", "brows": "Eyebrows_Regular", "hood": true, "tint": Color(0.8, 0.78, 0.72)},
	"hermit": {"body": "Male_Ranger", "head": "Male", "hair": "Hair_Long", "beard": "Hair_Beard", "brows": "Eyebrows_Regular", "hood": true, "tint": Color(0.75, 0.75, 0.8), "skin": Color(1.15, 1.12, 1.12), "hair_tint": Color(0.85, 0.85, 0.85)},
	"bandit": {"body": "Male_Ranger", "head": "Male", "hair": "Hair_Buzzed", "beard": "Hair_Beard", "brows": "Eyebrows_Regular", "hood": true, "tint": Color(0.5, 0.42, 0.38), "hair_tint": Color(0.14, 0.11, 0.09)},
	"bandit_archer": {"body": "Female_Ranger", "head": "Female", "hair": "Hair_Buns", "brows": "Eyebrows_Female", "hood": true, "tex": "T_Ranger_3_BaseColor", "tint": Color(0.55, 0.48, 0.42)},
	"bandit_lord": {"body": "Male_Ranger", "head": "Male", "hair": "Hair_Long", "beard": "Hair_Beard", "brows": "Eyebrows_Regular", "tint": Color(0.45, 0.3, 0.3), "scale": 1.12, "hair_tint": Color(0.1, 0.08, 0.07)},
	"cultist": {"body": "Male_Ranger", "head": "Male", "hair": "Hair_Buzzed", "brows": "Eyebrows_Regular", "hood": true, "tint": Color(0.36, 0.26, 0.34), "skin": Color(0.85, 0.82, 0.85)},
	"cult_leader": {"body": "Female_Ranger", "head": "Female", "hair": "Hair_Long", "brows": "Eyebrows_Female", "hood": true, "tint": Color(0.3, 0.16, 0.2), "skin": Color(0.9, 0.85, 0.88), "hair_tint": Color(0.08, 0.06, 0.06)},
	# ---- v0.10: Stoneford folk
	"harbormaster": {"body": "Female_Ranger", "head": "Female", "hair": "Hair_Buns", "brows": "Eyebrows_Female", "tint": Color(0.45, 0.55, 0.72), "hair_tint": Color(0.2, 0.14, 0.1)},
	"ferryman": {"body": "Male_Peasant", "head": "Male", "hair": "Hair_Long", "beard": "Hair_Beard", "brows": "Eyebrows_Regular", "tint": Color(0.6, 0.66, 0.74), "hair_tint": Color(0.82, 0.82, 0.8)},
	"fishwife": {"body": "Female_Peasant", "head": "Female", "hair": "Hair_Long", "brows": "Eyebrows_Female", "tex": "T_Peasant_2_BaseColor", "tint": Color(0.75, 0.82, 0.86), "hair_tint": Color(0.55, 0.3, 0.15)},
	"sea_captain": {"body": "Male_Ranger", "head": "Male", "hair": "Hair_SimpleParted", "beard": "Hair_Beard", "brows": "Eyebrows_Regular", "tint": Color(0.32, 0.36, 0.5), "hair_tint": Color(0.3, 0.3, 0.32), "scale": 1.05},
	"sailor": {"body": "Male_Peasant", "head": "Male", "hair": "Hair_Buzzed", "brows": "Eyebrows_Regular", "tint": Color(0.7, 0.75, 0.85), "hair_tint": Color(0.35, 0.22, 0.12)},
	# ---- v0.8.1: dark elves (ash-violet skin, white hair, near-black clothes)
	"dark_elf": {"body": "Male_Ranger", "head": "Male", "hair": "Hair_Long", "brows": "Eyebrows_Regular", "tint": Color(0.26, 0.22, 0.34), "skin": Color(0.46, 0.42, 0.62), "hair_tint": Color(0.95, 0.95, 1.0), "scale": 1.04},
	"dark_elf_mage": {"body": "Female_Ranger", "head": "Female", "hair": "Hair_Long", "brows": "Eyebrows_Female", "hood": true, "tex": "T_Ranger_3_BaseColor", "tint": Color(0.32, 0.16, 0.42), "skin": Color(0.48, 0.42, 0.66), "hair_tint": Color(0.95, 0.95, 1.0)},
	"dark_elf_archmage": {"body": "Female_Ranger", "head": "Female", "hair": "Hair_Long", "brows": "Eyebrows_Female", "tint": Color(0.24, 0.08, 0.32), "skin": Color(0.44, 0.38, 0.62), "hair_tint": Color(1.0, 1.0, 1.0), "scale": 1.18},
	# ---- not quite human: bodies, skins and clothes picked to read as ogres, orcs and lizardfolk
	"ogre": {"body": "Superhero_Male_FullBody", "head": "", "extra": ["Male_Peasant_Legs"], "grow": 0.03, "beard": "Hair_Beard", "skin": Color(0.5, 0.6, 0.42), "tint": Color(0.55, 0.45, 0.35), "hair_tint": Color(0.18, 0.15, 0.1)},
	"orc": {"body": "Male_Ranger", "head": "Male", "hair": "Hair_Buzzed", "brows": "Eyebrows_Regular", "tex": "T_Ranger_3_BaseColor", "tint": Color(0.5, 0.42, 0.36), "skin": Color(0.5, 0.72, 0.4), "hair_tint": Color(0.06, 0.06, 0.05), "scale": 1.08},
	"orc_chief": {"body": "Male_Ranger", "head": "Male", "hair": "Hair_Long", "beard": "Hair_Beard", "brows": "Eyebrows_Regular", "tint": Color(0.42, 0.3, 0.26), "skin": Color(0.48, 0.68, 0.38), "hair_tint": Color(0.06, 0.06, 0.05), "scale": 1.2},
	"lizardman": {"body": "Male_Ranger", "head": "Male", "hood": true, "tint": Color(0.42, 0.5, 0.36), "skin": Color(0.3, 0.62, 0.42)},
	"lizard_shaman": {"body": "Female_Ranger", "head": "Female", "hood": true, "tex": "T_Ranger_3_BaseColor", "tint": Color(0.45, 0.38, 0.55), "skin": Color(0.3, 0.55, 0.68)},
	# ---- v0.19: the Green Hags of Mirefen (moss-green skin, ragged hood, swamp-dyed rags)
	"gaoler": {"body": "Male_Ranger", "head": "Male", "hair": "Hair_Buzzed", "beard": "Hair_Beard", "brows": "Eyebrows_Regular", "tex": "T_Ranger_3_BaseColor", "tint": Color(0.32, 0.26, 0.22), "hair_tint": Color(0.1, 0.08, 0.07), "scale": 1.2},
	"warden": {"body": "Male_Ranger", "head": "Male", "hair": "Hair_SimpleParted", "beard": "Hair_Beard", "brows": "Eyebrows_Regular", "tint": Color(0.62, 0.62, 0.66), "hair_tint": Color(0.4, 0.3, 0.22)},
	"hag_mother": {"body": "Female_Peasant", "head": "Female", "hair": "Hair_Long", "brows": "Eyebrows_Female", "hood": true, "tint": Color(0.22, 0.3, 0.16), "skin": Color(0.4, 0.62, 0.3), "hair_tint": Color(0.5, 0.55, 0.45), "scale": 1.25},
	"green_hag": {"body": "Female_Peasant", "head": "Female", "hair": "Hair_Long", "brows": "Eyebrows_Female", "hood": true, "tint": Color(0.36, 0.42, 0.26), "skin": Color(0.48, 0.7, 0.36), "hair_tint": Color(0.3, 0.34, 0.24), "scale": 0.96},
	"giant": {"body": "Male_Peasant", "head": "Male", "hair": "Hair_Long", "beard": "Hair_Beard", "brows": "Eyebrows_Regular", "tint": Color(0.72, 0.62, 0.5), "skin": Color(1.05, 0.88, 0.78), "hair_tint": Color(0.55, 0.26, 0.12)},
}

const HAIR_BROWN := Color(0.34, 0.22, 0.13)   # hair textures are grey, meant to be tinted

static var _lib: AnimationLibrary
## Where a KayKit prop (grip at the origin, blade along +Y) sits in a UAL hand bone.
static var GRIP_EULER_R := Vector3(0.0, 0.0, -PI * 0.5)
static var GRIP_POS := Vector3(0.0, 0.09, 0.03)

static func grip(right: bool) -> Transform3D:
	var e := GRIP_EULER_R if right else Vector3(GRIP_EULER_R.x, -GRIP_EULER_R.y, -GRIP_EULER_R.z)
	var p := GRIP_POS if right else Vector3(-GRIP_POS.x, GRIP_POS.y, GRIP_POS.z)
	return Transform3D(Basis.from_euler(e).scaled(Vector3.ONE * 0.5), p)

## The shared UAL animation library, trimmed to bone rotations (plus pelvis/root motion) so every
## outfit keeps its own proportions.
static func library() -> AnimationLibrary:
	if _lib:
		return _lib
	var s: Node = Assets.inst(DIR + "UAL1_Standard.glb")
	var ap: AnimationPlayer = s.find_children("*", "AnimationPlayer", true, false)[0]
	_lib = AnimationLibrary.new()
	var src := ap.get_animation_library("")
	for n in src.get_animation_list():
		var a: Animation = src.get_animation(n).duplicate(true)
		for t in range(a.get_track_count() - 1, -1, -1):
			if a.track_get_type(t) == Animation.TYPE_POSITION_3D:
				var bone := String(a.track_get_path(t).get_concatenated_subnames())
				if bone != "pelvis" and bone != "root":
					a.remove_track(t)
			elif a.track_get_type(t) == Animation.TYPE_SCALE_3D:
				a.remove_track(t)
		if String(n).ends_with("_Loop") or n in ["Sword_Idle"]:
			a.loop_mode = Animation.LOOP_LINEAR
		_lib.add_animation(n, a)
	s.free()
	return _lib

static func scale_of(preset: String) -> float:
	return float(PRESETS.get(preset, {}).get("scale", 1.0))

static func build(preset: String) -> Node3D:
	var p: Dictionary = PRESETS.get(preset, PRESETS["villager"])
	var root: Node3D = Assets.inst(DIR + String(p["body"]) + ".gltf")
	root.name = "Human_" + preset
	var sk: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
	var tint: Color = p.get("tint", Color.WHITE)
	var skin: Color = p.get("skin", Color.WHITE)
	var alt := String(p.get("tex", ""))
	for mi in sk.get_children():
		if not (mi is MeshInstance3D):
			continue
		var m := mi as MeshInstance3D
		if String(m.name).ends_with("_Head_Hood"):
			m.visible = bool(p.get("hood", false))
		if String(m.name) == "Eyebrows":
			var bt: Color = p.get("hair_tint", HAIR_BROWN)
			_dress(m, bt, Color.WHITE, "")
			continue
		_dress(m, tint, skin, alt)
	var parts: Array = []
	if String(p["head"]) != "":
		parts.append("Head_" + String(p["head"]))
	for x in p.get("extra", []):
		parts.append(String(x))
	for k in ["hair", "beard", "brows"]:
		if p.has(k) and not (k == "hair" and p.get("hood", false) and String(p[k]) == "Hair_Long"):
			parts.append(String(p[k]))
	for part in parts:
		var s: Node3D = Assets.inst(DIR + part + ".gltf")
		for src in s.find_children("*", "MeshInstance3D", true, false):
			var m2 := src as MeshInstance3D
			m2.owner = null
			m2.get_parent().remove_child(m2)
			sk.add_child(m2)
			m2.skeleton = NodePath("..")
			var is_hair: bool = part.begins_with("Hair") or part.begins_with("Eyebrows") or String(m2.name) == "Eyebrows"
			if is_hair:
				var ht: Color = p.get("hair_tint", HAIR_BROWN)
				_dress(m2, ht, Color.WHITE, "")
			elif String(m2.name) == "HeadMesh":
				_dress(m2, Color.WHITE, skin, "")
			else:
				_dress(m2, tint, skin, alt)
			# v0.7.1: an outfit piece worn over a bulky body (the ogre's trousers) is pushed out a
			# little so the body's knees and thighs don't poke through when it walks or swings
			if p.has("grow") and part in p.get("extra", []):
				_grow(m2, float(p["grow"]))
		s.free()
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	ap.add_animation_library("", library())
	return root

static func _grow(m: MeshInstance3D, amount: float) -> void:
	if m.mesh == null:
		return
	for i in m.mesh.get_surface_count():
		var src := m.get_active_material(i)
		if not (src is StandardMaterial3D):
			continue
		var d := (src as StandardMaterial3D).duplicate() as StandardMaterial3D
		d.grow = true
		d.grow_amount = amount
		m.set_surface_override_material(i, d)

## Per-instance material tweaks: alternate outfit texture, outfit tint, skin tone. Materials whose
## name mentions Regular/Superhero are skin.
static func _dress(m: MeshInstance3D, tint: Color, skin: Color, alt: String) -> void:
	if m.mesh == null:
		return
	for i in m.mesh.get_surface_count():
		var src := m.get_active_material(i)
		if not (src is StandardMaterial3D):
			continue
		var rn := String(src.resource_name)
		var is_skin := rn.contains("Regular") or rn.contains("Superhero") or rn.contains("Eyes")
		var mul := skin if is_skin else tint
		var change := mul != Color.WHITE or (alt != "" and not is_skin)
		if not change:
			continue
		var d := (src as StandardMaterial3D).duplicate() as StandardMaterial3D
		d.albedo_color = d.albedo_color * mul
		if alt != "" and not is_skin:
			d.albedo_texture = load(DIR + alt + ".png")
		m.set_surface_override_material(i, d)
