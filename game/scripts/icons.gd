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
		elif id.begins_with("potion"):
			var col := Color(0.95, 0.15, 0.15) if id == "potion_health" else Color(0.2, 0.45, 1.0)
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
