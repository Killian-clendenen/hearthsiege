class_name Icons
extends Node
## Renders item, build-piece and ability icons from the real 3D models into textures
## (one small off-screen SubViewport per icon, all rendered once at startup).

var tex := {}
var pending := []
var busy := false
signal ready_all

func get_icon(key: String) -> Texture2D:
	return tex.get(key, null)

func item_icon(it) -> Texture2D:
	if it == null:
		return null
	return tex.get(String(it.get("base", "")), null)

func queue_all(build: BuildSystem) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for id in Game.BASES:
		pending.append(["item", id])
	for id in BuildSystem.ORDER:
		pending.append(["piece", id, build])
	for id in ["power_strike", "volley", "fireball", "heal", "gold", "wood", "stone"]:
		pending.append(["ability", id])
	_run()

func _mat(c: Color, emission: float = 0.0, metal: float = 0.0, rough: float = 0.4) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emission
	return m

func _only_meshes(n: Node, keep: Array) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		mi.visible = mi.name in keep

func _make(entry: Array) -> Node3D:
	var root := Node3D.new()
	var kind: String = entry[0]
	var id: String = entry[1]
	if kind == "item":
		var b: Dictionary = Game.BASES[id]
		if b.has("model"):
			var m := Assets.model("weapons", b["model"])
			root.add_child(m)
			if b.has("tint"):
				Assets.tint(m, b["tint"])
			m.rotation = Vector3(0, 0, deg_to_rad(-40.0)) if b["slot"] == "weapon" else Vector3(0, deg_to_rad(25.0), 0)
			if b["slot"] == "weapon" and b["kind"] == "ranged":
				m.rotation = Vector3(deg_to_rad(60), deg_to_rad(90), 0)
		elif id == "helm":
			var k := Assets.inst("res://assets/chars/Knight.glb")
			_only_meshes(k, ["Knight_Helmet"])
			k.rotation.y = 0.5
			root.add_child(k)
		elif id == "mail":
			var k2 := Assets.inst("res://assets/chars/Knight.glb")
			_only_meshes(k2, ["Knight_Body", "Knight_Cape"])
			k2.rotation.y = 2.6
			root.add_child(k2)
		elif id == "leather":
			var r := Assets.inst("res://assets/chars/Rogue_Hooded.glb")
			_only_meshes(r, ["Rogue_Body"])
			r.rotation.y = 0.4
			root.add_child(r)
		elif id == "ring" or id == "amulet":
			var t := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.32 if id == "ring" else 0.55
			tm.outer_radius = 0.42 if id == "ring" else 0.62
			t.mesh = tm
			t.material_override = _mat(Color(1.0, 0.78, 0.35), 0.0, 1.0, 0.25)
			t.rotation = Vector3(deg_to_rad(70), 0, deg_to_rad(20))
			root.add_child(t)
			var g := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.13 if id == "ring" else 0.2
			sm.height = sm.radius * 2
			g.mesh = sm
			g.material_override = _mat(Color(0.3, 0.6, 1.0) if id == "ring" else Color(0.9, 0.15, 0.25), 1.2, 0.2, 0.1)
			g.position = Vector3(0, 0.42, 0.1) if id == "ring" else Vector3(0, -0.62, 0.1)
			root.add_child(g)
		elif _extra_item(id, root):
			pass
		elif id.begins_with("potion") or id == "antidote":
			var col: Color = {"antidote": Color(0.55, 1.0, 0.3), "potion_health": Color(0.95, 0.15, 0.15), "potion_mana": Color(0.2, 0.45, 1.0), "potion_greater": Color(0.6, 0.02, 0.1),
				"potion_mending": Color(0.25, 0.9, 0.35), "potion_clarity": Color(0.7, 0.85, 1.0), "potion_stoneskin": Color(0.6, 0.58, 0.5),
				"potion_might": Color(1.0, 0.3, 0.05), "potion_swift": Color(0.85, 0.9, 0.95), "potion_regen": Color(0.4, 0.6, 0.15)}.get(id, Color(0.9, 0.5, 0.2))
			var body := MeshInstance3D.new()
			var bs := SphereMesh.new()
			bs.radius = 0.5
			bs.height = 1.0
			body.mesh = bs
			body.material_override = _mat(col, 1.4, 0.0, 0.1)
			root.add_child(body)
			var neck := MeshInstance3D.new()
			var nc := CylinderMesh.new()
			nc.top_radius = 0.14
			nc.bottom_radius = 0.18
			nc.height = 0.5
			neck.mesh = nc
			neck.material_override = _mat(Color(0.8, 0.9, 0.95), 0.0, 0.0, 0.1)
			neck.position.y = 0.6
			root.add_child(neck)
			var cork := MeshInstance3D.new()
			var cc := CylinderMesh.new()
			cc.top_radius = 0.15
			cc.bottom_radius = 0.13
			cc.height = 0.18
			cork.mesh = cc
			cork.material_override = _mat(Color(0.55, 0.38, 0.22))
			cork.position.y = 0.92
			root.add_child(cork)
	elif kind == "piece":
		var b2: BuildSystem = entry[2]
		var vis := Node3D.new()
		b2.build_visual(id, vis, null, null)
		root.add_child(vis)
		root.rotation.y = 0.6
		for l in vis.find_children("*", "Light3D", true, false):
			l.queue_free()
		for p in vis.find_children("*", "GPUParticles3D", true, false):
			p.queue_free()
	else:
		match id:
			"power_strike":
				var m2 := Assets.model("weapons", "sword_2handed")
				m2.rotation = Vector3(0, 0, deg_to_rad(-45))
				root.add_child(m2)
				var glow := OmniLight3D.new()
				glow.light_color = Color(1, 0.3, 0.1)
				glow.light_energy = 6.0
				glow.position = Vector3(0.3, 0.5, 0.8)
				root.add_child(glow)
			"volley":
				for i in 3:
					var a := Assets.model("weapons", "arrow")
					a.rotation = Vector3(0, 0, deg_to_rad(-30 - i * 15))
					a.position = Vector3(i * 0.15, i * 0.1, 0)
					root.add_child(a)
			"fireball":
				var s := MeshInstance3D.new()
				var sm2 := SphereMesh.new()
				sm2.radius = 0.5
				sm2.height = 1.0
				s.mesh = sm2
				s.material_override = _mat(Color(1.0, 0.45, 0.1), 3.0)
				root.add_child(s)
				var core := MeshInstance3D.new()
				var cm := SphereMesh.new()
				cm.radius = 0.3
				cm.height = 0.6
				core.mesh = cm
				core.material_override = _mat(Color(1.0, 0.9, 0.5), 6.0)
				core.position = Vector3(0.12, 0.12, 0.35)
				root.add_child(core)
			"heal":
				for r2 in [Vector3(0.3, 1.0, 0.3), Vector3(1.0, 0.3, 0.3)]:
					var bx := MeshInstance3D.new()
					var bm := BoxMesh.new()
					bm.size = r2
					bx.mesh = bm
					bx.material_override = _mat(Color(0.35, 1.0, 0.45), 2.0)
					root.add_child(bx)
				root.rotation.y = 0.4
			"gold":
				root.add_child(Assets.model("dungeon", "coin_stack_small"))
			"wood":
				root.add_child(Assets.model("hex", "resource_lumber"))
			"stone":
				root.add_child(Assets.model("hex", "resource_stone"))
	return root

func _prim(root: Node3D, mesh: Mesh, col: Color, pos := Vector3.ZERO, rot := Vector3.ZERO, sc := Vector3.ONE, em := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = _mat(col, em, 0.0, 0.6)
	m.position = pos
	m.rotation = rot
	m.scale = sc
	root.add_child(m)
	return m

func _sph(r: float, segs := 16) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segs
	s.rings = max(segs / 2, 3)
	return s

func _cyl(r_top: float, r_bot: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	return c

func _bowl(root: Node3D, soup: Color) -> void:
	_prim(root, _cyl(0.6, 0.38, 0.45), Color(0.55, 0.36, 0.2))
	_prim(root, _cyl(0.55, 0.55, 0.04), soup, Vector3(0, 0.22, 0))
	root.rotation.x = 0.5

## Icons for the v0.2 hunting, foraging, cooking and tool items. Returns true if handled.
func _extra_item(id: String, root: Node3D) -> bool:
	var models := {"herb": ["nature", "plant_curl", 0.4], "mushroom": ["nature", "mushrooms", 1.6], "apple": ["crops", "apple", 1.0],
		"carrot": ["crops", "carrot", 0.5], "turnip": ["crops", "turnip", 0.5], "pumpkin": ["crops", "pumpkin", 0.7], "wheat": ["crops", "wheat", 1.6],
		"hardwood": ["nature", "wood_log", 0.5], "seeds": ["hex", "sack", 2.0], "hunters_feast": ["dungeon", "plate_food_A", 2.0],
		"moonpetal": ["nature", "flowers", 0.5], "berries": ["nature", "bush_berries", 0.9]}
	if models.has(id):
		var m := Assets.model(models[id][0], models[id][1])
		m.scale = Vector3.ONE * float(models[id][2])
		m.rotation.y = 0.6
		root.add_child(m)
		if id == "moonpetal":
			for mi in m.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).material_override = _mat(Color(0.6, 0.75, 1.0), 1.5)
		if id == "herb":
			for mi in m.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).material_override = _mat(Color(0.35, 0.75, 0.38))
		return true
	var bb: Dictionary = Game.BASES.get(id, {})
	if bb.has("bag"):
		var sk := Assets.model("hex", "sack")
		sk.scale = Vector3.ONE * (1.7 + 0.15 * int(bb["bag"]))
		sk.rotation.y = 0.5
		root.add_child(sk)
		for mi in sk.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = _mat(bb["tint"], 0.0, 0.0, 0.8)
		var strap := BoxMesh.new()
		strap.size = Vector3(0.12, 0.9, 0.06)
		_prim(root, strap, Color(0.25, 0.16, 0.1), Vector3(0.2, 0.45, 0.45), Vector3(0, 0, 0.15))
		return true
	if bb.has("ore"):
		_prim(root, _sph(0.55, 6), Color(0.42, 0.4, 0.38), Vector3.ZERO, Vector3(0.3, 0.5, 0), Vector3(1.2, 0.8, 1.0))
		for k in 5:
			var a := k * TAU / 5.0
			var bx := BoxMesh.new()
			bx.size = Vector3(0.22, 0.3, 0.22)
			_prim(root, bx, bb["ore"], Vector3(cos(a) * 0.4, 0.25 + 0.1 * (k % 2), sin(a) * 0.35), Vector3(0.4, a, 0.3), Vector3.ONE, 0.0 if id == "coal" else 0.4)
		return true
	if bb.has("ingot"):
		for k in 2:
			var bx2 := BoxMesh.new()
			bx2.size = Vector3(1.2, 0.32, 0.5)
			var mi := _prim(root, bx2, bb["ingot"], Vector3(0, k * 0.34, (k - 0.5) * 0.2), Vector3(0, 0.3 * k, 0))
			(mi.material_override as StandardMaterial3D).metallic = 0.9
			(mi.material_override as StandardMaterial3D).roughness = 0.3
		return true
	if bb.has("gem"):
		_prim(root, _sph(0.5, 5), bb["gem"], Vector3.ZERO, Vector3(0.3, 0.4, 0), Vector3(0.9, 1.3, 0.9), 1.2)
		return true
	if bb.has("tool") and bb.has("tint"):
		var tc: Color = bb["tint"]
		_prim(root, _cyl(0.06, 0.06, 1.6), Color(0.55, 0.38, 0.22), Vector3.ZERO, Vector3(0, 0, -0.6))
		var hd := BoxMesh.new()
		match String(bb["tool"]):
			"mining":
				hd.size = Vector3(1.2, 0.14, 0.14)
			"woodcutting":
				hd.size = Vector3(0.75, 0.4, 0.1)
			_:
				hd.size = Vector3(0.5, 0.6, 0.06)
		var hm := _prim(root, hd, tc, Vector3(0.42, 0.62, 0) if bb["tool"] != "digging" else Vector3(-0.42, -0.62, 0), Vector3(0, 0, -0.6))
		(hm.material_override as StandardMaterial3D).metallic = 0.85
		(hm.material_override as StandardMaterial3D).roughness = 0.3
		return true
	if bb.get("slot", "") == "gloves" or bb.get("slot", "") == "boots":
		_hand_foot(id, bb["slot"], root)
		return true
	if bb.has("tint") and bb.get("slot", "") == "helmet":
		var kh := Assets.inst("res://assets/chars/Knight.glb")
		_only_meshes(kh, ["Knight_Helmet"])
		kh.rotation.y = 0.5
		root.add_child(kh)
		Assets.tint(kh, bb["tint"])
		return true
	if bb.has("tint") and bb.get("slot", "") == "armor":
		var kb := Assets.inst("res://assets/chars/Knight.glb")
		_only_meshes(kb, ["Knight_Body"] + (["Knight_Cape"] if bb.get("visual", "") == "cape" else []))
		kb.rotation.y = 2.6
		root.add_child(kb)
		Assets.tint(kb, bb["tint"], ["Knight_Body"])
		return true
	if id in ["silver_ring", "silver_amulet"]:
		var t := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.32 if id == "silver_ring" else 0.55
		tm.outer_radius = 0.42 if id == "silver_ring" else 0.62
		t.mesh = tm
		t.material_override = _mat(Color(0.9, 0.92, 0.98), 0.0, 1.0, 0.2)
		t.rotation = Vector3(deg_to_rad(70), 0, deg_to_rad(20))
		root.add_child(t)
		_prim(root, _sph(0.15 if id == "silver_ring" else 0.2), Color(0.9, 0.1, 0.2) if id == "silver_ring" else Color(0.15, 0.3, 0.95), Vector3(0, 0.42, 0.1) if id == "silver_ring" else Vector3(0, -0.62, 0.1), Vector3.ZERO, Vector3.ONE, 1.2)
		return true
	match id:
		"torch":
			var tor := Assets.model("dungeon", "torch_lit")
			tor.rotation = Vector3(0, 0, deg_to_rad(-30))
			root.add_child(tor)
		"lantern":
			_prim(root, _cyl(0.3, 0.38, 0.7), Color(1.0, 0.8, 0.45), Vector3(0, 0.35, 0), Vector3.ZERO, Vector3.ONE, 2.0)
			var lb := BoxMesh.new()
			lb.size = Vector3(0.9, 0.1, 0.9)
			_prim(root, lb, Color(0.2, 0.2, 0.22), Vector3(0, 0.0, 0))
			_prim(root, lb, Color(0.2, 0.2, 0.22), Vector3(0, 0.75, 0), Vector3.ZERO, Vector3(0.7, 1, 0.7))
			var tor2 := TorusMesh.new()
			tor2.inner_radius = 0.16
			tor2.outer_radius = 0.22
			_prim(root, tor2, Color(0.2, 0.2, 0.22), Vector3(0, 0.98, 0), Vector3(PI * 0.5, 0, 0))
		"everglow":
			_prim(root, _sph(0.5), Color(0.62, 0.78, 1.0), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, 3.0)
			_prim(root, _sph(0.7), Color(0.62, 0.78, 1.0, 0.3), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, 0.5)
		"meat_pie", "apple_pie":
			_prim(root, _cyl(0.7, 0.6, 0.3), Color(0.82, 0.58, 0.3))
			_prim(root, _cyl(0.62, 0.62, 0.06), Color(0.7, 0.45, 0.2) if id == "meat_pie" else Color(0.85, 0.7, 0.35), Vector3(0, 0.17, 0))
			root.rotation.x = 0.6
		"roast_veg":
			_bowl(root, Color(0.85, 0.5, 0.15))
		"pumpkin_soup":
			_bowl(root, Color(0.95, 0.55, 0.1))
		"miners_breakfast":
			_bowl(root, Color(0.6, 0.4, 0.25))
		"raw_meat", "roast_meat":
			var col := Color(0.75, 0.2, 0.2) if id == "raw_meat" else Color(0.5, 0.28, 0.12)
			_prim(root, _sph(0.5), col, Vector3.ZERO, Vector3.ZERO, Vector3(1.2, 0.8, 0.9))
			_prim(root, _cyl(0.08, 0.08, 0.8), Color(0.95, 0.92, 0.85), Vector3(0.6, 0.2, 0), Vector3(0, 0, -1.2))
			_prim(root, _sph(0.13), Color(0.95, 0.92, 0.85), Vector3(0.95, 0.38, 0))
		"hide":
			var b := BoxMesh.new()
			b.size = Vector3(1.4, 0.06, 1.0)
			_prim(root, b, Color(0.55, 0.36, 0.2), Vector3.ZERO, Vector3(0.9, 0.3, 0.1))
			var b2 := BoxMesh.new()
			b2.size = Vector3(1.0, 0.07, 0.6)
			_prim(root, b2, Color(0.45, 0.28, 0.15), Vector3(0, 0.1, 0.05), Vector3(0.9, 0.3, 0.1))
		"bone":
			_prim(root, _cyl(0.1, 0.1, 1.3), Color(0.93, 0.9, 0.82), Vector3.ZERO, Vector3(0, 0, 0.8))
			for e in [-1.0, 1.0]:
				for o in [-0.1, 0.1]:
					_prim(root, _sph(0.16), Color(0.93, 0.9, 0.82), Vector3(sin(0.8) * -0.65 * e + o, cos(0.8) * 0.65 * e, 0))
		"feather":
			_prim(root, _sph(0.5), Color(0.92, 0.9, 0.86), Vector3.ZERO, Vector3(0, 0, 0.7), Vector3(0.35, 1.4, 0.06))
			_prim(root, _cyl(0.03, 0.03, 1.6), Color(0.7, 0.65, 0.55), Vector3.ZERO, Vector3(0, 0, 0.7))
		"gem":
			_prim(root, _sph(0.5, 6), Color(0.3, 0.9, 0.6), Vector3.ZERO, Vector3(0.3, 0.4, 0), Vector3(1, 1.3, 1), 1.0)
		"bolts":
			for i in 3:
				var a := Assets.model("weapons", "arrow")
				a.rotation = Vector3(0, 0, deg_to_rad(-30 - i * 15))
				a.position = Vector3(i * 0.15, i * 0.1, 0)
				root.add_child(a)
		"bone_hatchet", "bone_pick":
			_prim(root, _cyl(0.06, 0.06, 1.6), Color(0.55, 0.38, 0.22), Vector3.ZERO, Vector3(0, 0, -0.6))
			var hd := BoxMesh.new()
			hd.size = Vector3(0.7, 0.35, 0.12) if id == "bone_hatchet" else Vector3(1.1, 0.16, 0.14)
			_prim(root, hd, Color(0.93, 0.9, 0.82), Vector3(0.42, 0.62, 0), Vector3(0, 0, -0.6))
		"hunter_leathers":
			var r := Assets.inst("res://assets/chars/Rogue_Hooded.glb")
			_only_meshes(r, ["Rogue_Body"])
			r.rotation.y = 0.4
			root.add_child(r)
			for mi in r.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).material_overlay = _mat(Color(0.5, 0.32, 0.15, 0.35))
		"bone_helm":
			var k := Assets.inst("res://assets/chars/Knight.glb")
			_only_meshes(k, ["Knight_Helmet"])
			k.rotation.y = 0.5
			root.add_child(k)
			for mi in k.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).material_override = _mat(Color(0.9, 0.86, 0.76))
		"hearty_stew":
			_bowl(root, Color(0.55, 0.3, 0.12))
		"mushroom_soup":
			_bowl(root, Color(0.8, 0.7, 0.5))
		"herbal_tea":
			_prim(root, _cyl(0.4, 0.33, 0.7), Color(0.85, 0.85, 0.8))
			_prim(root, _cyl(0.36, 0.36, 0.04), Color(0.45, 0.65, 0.25), Vector3(0, 0.34, 0))
			root.rotation.x = 0.35
		"berry_tart":
			_prim(root, _cyl(0.7, 0.6, 0.25), Color(0.85, 0.62, 0.32))
			for i in 7:
				var a := i * TAU / 7.0
				_prim(root, _sph(0.14), Color(0.45, 0.1, 0.4), Vector3(cos(a) * 0.38, 0.17, sin(a) * 0.38))
			root.rotation.x = 0.6
		_:
			return false
	return true

func _aabb(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if not m.visible or m.mesh == null:
			continue
		var bb: AABB = m.global_transform * m.get_aabb()
		if first:
			out = bb
			first = false
		else:
			out = out.merge(bb)
	return out

func _run() -> void:
	if busy:
		return
	busy = true
	while not pending.is_empty():
		var batch := []
		for i in min(12, pending.size()):
			batch.append(pending.pop_front())
		var vps := []
		for e in batch:
			var vp := SubViewport.new()
			vp.size = Vector2i(112, 112)
			vp.transparent_bg = true
			vp.own_world_3d = true
			vp.msaa_3d = Viewport.MSAA_4X
			vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			add_child(vp)
			var env := Environment.new()
			env.background_mode = Environment.BG_CLEAR_COLOR
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.75, 0.72, 0.7)
			env.ambient_light_energy = 0.7
			env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
			env.glow_enabled = true
			var we := WorldEnvironment.new()
			we.environment = env
			vp.add_child(we)
			var root := _make(e)
			vp.add_child(root)
			var l := DirectionalLight3D.new()
			l.rotation = Vector3(deg_to_rad(-40), deg_to_rad(30), 0)
			l.light_energy = 1.6
			vp.add_child(l)
			var l2 := DirectionalLight3D.new()
			l2.rotation = Vector3(deg_to_rad(-10), deg_to_rad(200), 0)
			l2.light_energy = 0.6
			l2.light_color = Color(0.7, 0.8, 1.0)
			vp.add_child(l2)
			var cam := Camera3D.new()
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			vp.add_child(cam)
			var bb := _aabb(root)
			var c := bb.get_center()
			var sz: float = max(bb.size.x, max(bb.size.y, bb.size.z))
			if sz <= 0.001:
				sz = 1.0
			cam.size = sz * 1.15
			cam.position = c + Vector3(0.5, 0.45, 1.0).normalized() * sz * 3.0
			cam.look_at(c)
			cam.near = 0.01
			cam.far = sz * 10.0
			cam.current = true
			vps.append([vp, e])
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		for pair in vps:
			var vp: SubViewport = pair[0]
			var e: Array = pair[1]
			var img := vp.get_texture().get_image()
			if img:
				var key: String = e[1] if e[0] != "piece" else "piece:" + e[1]
				if e[0] == "ability":
					key = "ab:" + e[1]
				tex[key] = ImageTexture.create_from_image(img)
			vp.queue_free()
	busy = false
	ready_all.emit()


## v0.18: gloves and boots drawn from primitives (no CC0 model fits well at icon size)
func _hand_foot(id: String, slot: String, root: Node3D) -> void:
	var col := Color(0.5, 0.33, 0.2)
	if id.begins_with("iron"):
		col = Color(0.55, 0.56, 0.6)
	elif id.begins_with("steel"):
		col = Color(0.78, 0.8, 0.86)
	elif id.begins_with("thief"):
		col = Color(0.22, 0.2, 0.26)
	elif id.begins_with("travel"):
		col = Color(0.45, 0.4, 0.3)
	var metal := id.begins_with("iron") or id.begins_with("steel")
	var parts: Array[MeshInstance3D] = []
	if slot == "gloves":
		var palm := BoxMesh.new(); palm.size = Vector3(0.62, 0.62, 0.26)
		parts.append(_prim(root, palm, col, Vector3(0, -0.05, 0), Vector3(0, 0.4, 0.12)))
		for f in 4:
			var fm := CapsuleMesh.new(); fm.radius = 0.07; fm.height = 0.42
			parts.append(_prim(root, fm, col, Vector3(-0.22 + f * 0.145, 0.44, 0), Vector3(0, 0.4, 0.12 - f * 0.06)))
		var th := CapsuleMesh.new(); th.radius = 0.08; th.height = 0.36
		parts.append(_prim(root, th, col, Vector3(-0.42, 0.05, 0.05), Vector3(0, 0.4, 0.9)))
		var cuff := CylinderMesh.new(); cuff.top_radius = 0.36; cuff.bottom_radius = 0.42; cuff.height = 0.3
		parts.append(_prim(root, cuff, col.darkened(0.25), Vector3(0, -0.5, 0), Vector3(0, 0, 0.12)))
	else:
		var shaft := CylinderMesh.new(); shaft.top_radius = 0.24; shaft.bottom_radius = 0.26; shaft.height = 0.8
		parts.append(_prim(root, shaft, col, Vector3(-0.12, 0.2, 0), Vector3(0, 0.5, 0)))
		var foot := BoxMesh.new(); foot.size = Vector3(0.75, 0.3, 0.46)
		parts.append(_prim(root, foot, col, Vector3(0.1, -0.3, 0.05), Vector3(0, 0.5, 0)))
		var sole := BoxMesh.new(); sole.size = Vector3(0.8, 0.08, 0.5)
		parts.append(_prim(root, sole, Color(0.15, 0.1, 0.07), Vector3(0.1, -0.48, 0.05), Vector3(0, 0.5, 0)))
		var top := CylinderMesh.new(); top.top_radius = 0.3; top.bottom_radius = 0.27; top.height = 0.16
		parts.append(_prim(root, top, col.darkened(0.3), Vector3(-0.12, 0.62, 0), Vector3(0, 0.5, 0)))
	if metal:
		for pm in parts:
			var sm := pm.material_override as StandardMaterial3D
			if sm:
				sm.metallic = 0.85
				sm.roughness = 0.3
