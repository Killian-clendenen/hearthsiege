class_name World
extends Node3D
## The whole playable region: environment and day/night, terrain, water, vegetation, the village,
## the player's plot, the goblin camp, the forest road and the crypt. Also runs the party, loot,
## zones/music, sleeping, death/respawn, navigation baking and save/load of world state.

signal party_changed

var terrain: Terrain
var build: BuildSystem
var player: Hero
var companions: Array = []
var ui: Node = null
var cam: Node = null
var env: Environment
var world_env: WorldEnvironment
var sun: DirectionalLight3D
var sky_mat: ShaderMaterial
var nav_ready := false
var god_mode := false
var formation := "wedge"
var party_behavior := "aggressive"
var day_length := 960.0
var time_frozen := false
var zone := ""
var in_combat := false
var boss: Actor = null
var boss_active := false
var night_lights: Array = []
var window_mats: Array = []
var trees: Array = []            # [{pos, type, scale, yaw, alive, body, mm}]
var tree_mm := {}                # type -> Array of [MultiMeshInstance3D, local xform]
var rocks: Array = []
var rock_mm := {}
var nav_regions: Array = []
var nav_pending := 0
var nav_dirty := false
var nav_dirty_t := 0.0
var shake_amt := 0.0
var ceiling: MeshInstance3D
var lantern_t := 0.0
var combat_t := 0.0
var npcs := {}
var respawn_village := Vector3(4, 0, 10)
var fireflies: GPUParticles3D
var dust_motes: GPUParticles3D
var death_t := -1.0
var build_quick := false         # tests: skip heavy decoration

const TREE_TYPES := ["tree_1", "tree_2", "tree_3", "tree_4", "tree_5", "pine_1", "pine_2", "pine_3", "pine_4", "pine_5"]

# ================================================================== construction
func build_world(quick: bool = false) -> void:
	build_quick = quick
	Game.world = self
	_build_environment()
	terrain = Terrain.new()
	terrain.name = "Terrain"
	add_child(terrain)
	terrain.build()
	build = BuildSystem.new()
	build.name = "Build"
	add_child(build)
	_build_water()
	_build_plot()
	_build_village()
	_build_camp()
	_build_dungeon()
	_build_vegetation()
	_build_ambient_particles()
	_spawn_enemies()
	_spawn_party()
	apply_graphics()
	Game.graphics_changed.connect(apply_graphics)
	Game.quest_changed.connect(_on_quest_changed)
	_update_daylight(0.0, true)

func ground_height(p: Vector3) -> float:
	return terrain.height_at(p.x, p.z)

func ground_point(p: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var th := terrain.height_at(p.x, p.z)
	var top: float = max(p.y + 1.6, th + 1.2)
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, top, p.z), Vector3(p.x, min(p.y, th) - 30.0, p.z), 1 | 16)
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		return hit.position
	return Vector3(p.x, terrain.height_at(p.x, p.z), p.z)

func put(n: Node3D, x: float, z: float, yaw: float = 0.0, scale_: float = 1.0, y_off: float = 0.0) -> Node3D:
	add_child(n)
	n.position = Vector3(x, terrain.height_at(x, z) + y_off, z)
	n.rotation.y = yaw
	n.scale = Vector3.ONE * scale_
	return n

func prop(dir: String, name_: String, x: float, z: float, yaw: float = 0.0, scale_: float = 1.0, collide: bool = true, y_off: float = 0.0) -> Node3D:
	var m := Assets.model(dir, name_)
	put(m, x, z, yaw, scale_, y_off)
	if collide:
		var ab := Assets.aabb_of(Assets.model_path(dir, name_))
		var b := StaticBody3D.new()
		b.collision_layer = 1
		b.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(max(ab.size.x, 0.2), max(ab.size.y, 0.2), max(ab.size.z, 0.2))
		cs.shape = bs
		cs.position = ab.position + ab.size * 0.5
		b.add_child(cs)
		m.add_child(b)
	return m

# ------------------------------------------------------------------ environment
func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.75
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.0035
	env.fog_sky_affect = 0.35
	env.fog_aerial_perspective = 0.25
	env.fog_sun_scatter = 0.12
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.ssao_radius = 1.4
	env.ssao_intensity = 1.6
	env.ssao_power = 1.4
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.8
	env.volumetric_fog_density = 0.008
	env.volumetric_fog_albedo = Color(0.9, 0.9, 0.95)
	env.volumetric_fog_length = 80.0
	env.volumetric_fog_anisotropy = 0.5
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.05
	world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 90.0
	sun.shadow_blur = 1.2
	sun.light_angular_distance = 0.5
	add_child(sun)
	var nm1 := NoiseTexture2D.new()
	nm1.seamless = true
	nm1.as_normal_map = true
	nm1.bump_strength = 4.0
	nm1.noise = FastNoiseLite.new()
	nm1.noise.frequency = 0.05
	water_normals = [nm1]

var water_normals := []

func apply_graphics() -> void:
	var g := Game.graphics
	env.ssao_enabled = g >= 1
	env.ssil_enabled = g >= 2
	env.glow_enabled = g >= 1
	env.volumetric_fog_enabled = g >= 2
	env.sdfgi_enabled = false
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if g == 0 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = [60.0, 90.0, 130.0][g]
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096][g], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][g])
	RenderingServer.environment_set_ssao_quality([RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, RenderingServer.ENV_SSAO_QUALITY_MEDIUM, RenderingServer.ENV_SSAO_QUALITY_HIGH][g], true, 0.5, 2, 50, 300)
	var vp := get_viewport()
	if vp:
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][g]
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if g == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
		vp.scaling_3d_scale = 0.85 if g == 0 else 1.0
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if g == 0 else Viewport.SCALING_3D_MODE_BILINEAR
	var gd := Game.grass_density()
	for mmi in get_tree().get_nodes_in_group("grass"):
		var m := (mmi as MultiMeshInstance3D).multimesh
		m.visible_instance_count = int(m.instance_count * gd)
		(mmi as MultiMeshInstance3D).visibility_range_end = [45.0, 70.0, 100.0][g]
	for mmi in get_tree().get_nodes_in_group("detail"):
		(mmi as GeometryInstance3D).visibility_range_end = [50.0, 80.0, 120.0][g]
	for l in night_lights:
		if is_instance_valid(l) and l is Light3D:
			(l as Light3D).shadow_enabled = g >= 2 and l.has_meta("shadow")

# ------------------------------------------------------------------ day / night
const SKY_KEYS := [
	# hour, sun energy, sun color, ambient energy, top, horizon, fog
	[0.0, 0.0, Color(0.5, 0.6, 1.0), 0.25, Color(0.02, 0.03, 0.08), Color(0.06, 0.08, 0.16), Color(0.04, 0.05, 0.1)],
	[4.8, 0.0, Color(0.5, 0.6, 1.0), 0.25, Color(0.03, 0.04, 0.1), Color(0.08, 0.1, 0.18), Color(0.05, 0.06, 0.12)],
	[6.0, 0.6, Color(1.0, 0.55, 0.3), 0.45, Color(0.2, 0.28, 0.5), Color(0.95, 0.6, 0.4), Color(0.6, 0.5, 0.45)],
	[7.5, 1.6, Color(1.0, 0.82, 0.62), 0.8, Color(0.28, 0.48, 0.82), Color(0.8, 0.82, 0.85), Color(0.7, 0.76, 0.82)],
	[12.0, 2.2, Color(1.0, 0.96, 0.9), 1.0, Color(0.22, 0.45, 0.85), Color(0.72, 0.82, 0.92), Color(0.7, 0.8, 0.9)],
	[16.5, 1.9, Color(1.0, 0.88, 0.7), 0.9, Color(0.25, 0.45, 0.8), Color(0.8, 0.8, 0.82), Color(0.72, 0.76, 0.82)],
	[18.2, 0.9, Color(1.0, 0.5, 0.25), 0.55, Color(0.22, 0.25, 0.48), Color(1.0, 0.55, 0.35), Color(0.65, 0.45, 0.4)],
	[19.4, 0.0, Color(0.5, 0.6, 1.0), 0.3, Color(0.05, 0.06, 0.16), Color(0.2, 0.15, 0.25), Color(0.1, 0.09, 0.15)],
	[24.0, 0.0, Color(0.5, 0.6, 1.0), 0.25, Color(0.02, 0.03, 0.08), Color(0.06, 0.08, 0.16), Color(0.04, 0.05, 0.1)],
]

func is_night() -> bool:
	return Game.time_of_day >= 19.2 or Game.time_of_day < 5.6

func _sky_at(t: float) -> Array:
	for k in SKY_KEYS.size() - 1:
		var a: Array = SKY_KEYS[k]
		var b: Array = SKY_KEYS[k + 1]
		if t >= a[0] and t <= b[0]:
			var f: float = (t - a[0]) / (b[0] - a[0])
			var out := [t]
			for i in range(1, a.size()):
				out.append(lerp(a[i], b[i], f))
			return out
	return SKY_KEYS[0]

var dungeon_blend := 0.0

func _update_daylight(delta: float, force: bool = false) -> void:
	if not time_frozen and delta > 0.0:
		Game.time_of_day += delta * 24.0 / day_length
		if Game.time_of_day >= 24.0:
			Game.time_of_day -= 24.0
			Game.day += 1
	var t := Game.time_of_day
	var k := _sky_at(t)
	var night := float(k[1]) <= 0.01
	# sun path: rises in the east (+X), sets in the west
	var frac := (t - 6.0) / 12.0
	var elev := sin(clampf(frac, 0.0, 1.0) * PI) * deg_to_rad(58.0) + deg_to_rad(4.0)
	var azim = lerp(deg_to_rad(-100.0), deg_to_rad(100.0), clampf(frac, 0.0, 1.0))
	var moon := float(k[1]) <= 0.01 or t < 6.0 or t > 18.5
	var target_in := 1.0 if zone == "dungeon" else 0.0
	dungeon_blend = move_toward(dungeon_blend, target_in, delta * 0.8) if not force else target_in
	if moon:
		sun.rotation = Vector3(-deg_to_rad(52.0), deg_to_rad(35.0), 0)
		var mf := 1.0 - clampf(float(k[1]) / 0.6, 0.0, 1.0)
		sun.light_energy = 0.45 * mf + float(k[1])
		sun.light_color = Color(0.55, 0.65, 1.0).lerp(k[2], 1.0 - mf)
		sky_mat.set_shader_parameter("sun_color", Color(0.5, 0.55, 0.7))
	else:
		sun.rotation = Vector3(-elev, azim + PI * 0.5, 0)
		sun.light_energy = float(k[1])
		sun.light_color = k[2]
		sky_mat.set_shader_parameter("sun_color", Color(1.0, 0.85, 0.6))
	sun.light_energy *= 1.0 - dungeon_blend * 0.85
	env.ambient_light_energy = max(float(k[3]), 0.34) * lerp(1.0, 0.8, dungeon_blend)
	sky_mat.set_shader_parameter("top_color", k[4])
	sky_mat.set_shader_parameter("horizon_color", k[5])
	sky_mat.set_shader_parameter("ground_color", (k[6] as Color) * 0.5)
	var night_f := clampf(1.0 - float(k[3]) / 0.5, 0.0, 1.0)
	sky_mat.set_shader_parameter("star_amount", night_f)
	sky_mat.set_shader_parameter("cloud_color", (k[5] as Color).lerp(Color(1, 1, 1), 0.4) * (0.35 + 0.65 * float(k[3])))
	var fogc: Color = k[6]
	env.fog_light_color = fogc.lerp(Color(0.05, 0.05, 0.07), dungeon_blend)
	env.fog_density = lerp(0.0022, 0.006, dungeon_blend) + night_f * 0.0015
	env.volumetric_fog_albedo = fogc.lerp(Color(0.5, 0.45, 0.4), dungeon_blend)
	env.volumetric_fog_density = lerp(0.0025, 0.02, dungeon_blend)
	env.background_energy_multiplier = lerp(1.0, 0.2, dungeon_blend)
	# village lamps and glowing windows at night
	var lamps_on := t >= 18.6 or t < 6.4
	for l in night_lights:
		if is_instance_valid(l):
			l.visible = lamps_on or (l as Node).has_meta("always")
	for m in window_mats:
		(m as StandardMaterial3D).emission_energy_multiplier = 1.4 if lamps_on else 0.0
	if fireflies:
		fireflies.emitting = lamps_on and zone != "dungeon"

# ------------------------------------------------------------------ water
func _build_water() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(Layout.LAKE_R * 2.8, Layout.LAKE_R * 2.8)
	pm.subdivide_width = 40
	pm.subdivide_depth = 40
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/water.gdshader")
	var n1 := NoiseTexture2D.new()
	n1.seamless = true
	n1.as_normal_map = true
	n1.bump_strength = 6.0
	n1.width = 512
	n1.height = 512
	var fn := FastNoiseLite.new()
	fn.frequency = 0.02
	fn.fractal_octaves = 4
	n1.noise = fn
	var n2 := n1.duplicate() as NoiseTexture2D
	var fn2 := FastNoiseLite.new()
	fn2.frequency = 0.035
	fn2.seed = 9
	n2.noise = fn2
	m.set_shader_parameter("normal1", n1)
	m.set_shader_parameter("normal2", n2)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(Layout.LAKE.x, Layout.WATER_Y, Layout.LAKE.z)
	add_child(mi)
	# reeds and lilies around the shore
	if build_quick:
		return
	var xf := []
	for i in 90:
		var a := randf() * TAU
		var r := Layout.LAKE_R + randf_range(-4.0, 1.0)
		var x := Layout.LAKE.x + cos(a) * r
		var z := Layout.LAKE.z + sin(a) * r
		var y := terrain.height_at(x, z)
		if y > Layout.WATER_Y - 0.4 and y < Layout.WATER_Y + 0.8:
			xf.append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * randf_range(0.8, 1.4)), Vector3(x, y - 0.1, z)))
	Assets.scatter(self, "res://assets/nature/grass_tall.glb", xf, false, 80.0)

# ------------------------------------------------------------------ plot
func _build_plot() -> void:
	var r := Layout.plot_rect()
	var corner := Vector3(r.position.x, terrain.height_at(Layout.PLOT_CENTER.x, Layout.PLOT_CENTER.z) + BuildSystem.FOUND_H, r.position.y)
	build.player_lot = build.add_lot("plot", corner, Layout.PLOT_CELLS, Layout.PLOT_CELLS, true)
	# boundary posts and rope-less markers
	var ex := r.end.x
	var ez := r.end.y
	for p in [Vector2(r.position.x, r.position.y), Vector2(ex, r.position.y), Vector2(r.position.x, ez), Vector2(ex, ez)]:
		var post := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.12
		cm.bottom_radius = 0.15
		cm.height = 1.6
		post.mesh = cm
		post.material_override = build.mats["timber"]
		put(post, p.x, p.y, 0, 1.0, 0.8)
		var flag := Assets.model("hex", "flag_red")
		put(flag, p.x, p.y, 0, 4.0, 1.5)
	# a subtle outline of the plot on the ground
	var outline := MeshInstance3D.new()
	var im := ImmediateMesh.new()
	outline.mesh = im
	var om := StandardMaterial3D.new()
	om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	om.albedo_color = Color(1.0, 0.85, 0.4, 0.55)
	om.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	im.surface_begin(Mesh.PRIMITIVE_LINES, om)
	var pts := [Vector2(r.position.x, r.position.y), Vector2(ex, r.position.y), Vector2(ex, ez), Vector2(r.position.x, ez)]
	for i in 4:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % 4]
		for s in 28:
			var p0 := a.lerp(b, s / 28.0)
			var p1 := a.lerp(b, (s + 0.6) / 28.0)
			im.surface_add_vertex(Vector3(p0.x, terrain.height_at(p0.x, p0.y) + 0.06, p0.y))
			im.surface_add_vertex(Vector3(p1.x, terrain.height_at(p1.x, p1.y) + 0.06, p1.y))
	im.surface_end()
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outline.name = "PlotOutline"
	add_child(outline)
	plot_outline = outline
	# sign and a builder's pile
	_sign(r.position.x - 1.5, Layout.PLOT_CENTER.z - 3.0, "YOUR PLOT\n[B] to build", -PI * 0.5)
	prop("hex", "resource_lumber", r.position.x - 3.0, Layout.PLOT_CENTER.z + 2.0, 0.3, 4.0)
	prop("hex", "resource_stone", r.position.x - 3.2, Layout.PLOT_CENTER.z + 5.0, 1.2, 4.0)

var plot_outline: MeshInstance3D

func _sign(x: float, z: float, text: String, yaw: float) -> void:
	var n := Node3D.new()
	put(n, x, z, yaw)
	var post := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.18, 1.8, 0.18)
	post.mesh = bm
	post.material_override = build.mats["timber"]
	post.position.y = 0.9
	n.add_child(post)
	var board := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(1.9, 0.9, 0.1)
	board.mesh = bb
	board.material_override = build.mats["planks"]
	board.position = Vector3(0, 1.7, 0.1)
	n.add_child(board)
	var l := Label3D.new()
	l.text = text
	l.font = Game.font("title")
	l.font_size = 64
	l.pixel_size = 0.004
	l.modulate = Color(0.2, 0.12, 0.05)
	l.outline_size = 0
	l.position = Vector3(0, 1.7, 0.17)
	l.double_sided = false
	n.add_child(l)

# ------------------------------------------------------------------ village
func _lot_corner(x: float, z: float, w: int, d: int) -> Vector3:
	var hmax := -100.0
	for ix in range(0, w * 4 + 1, 2):
		for iz in range(0, d * 4 + 1, 2):
			hmax = max(hmax, terrain.height_at(x + ix, z + iz))
	return Vector3(x, hmax + 0.35, z)

func _build_village() -> void:
	# houses (made from the same pieces the player builds with)
	var elder := build.build_house("elder", _lot_corner(-26, -18, 3, 2), 3, 2, "thatch", false, [
		["bed", Vector3(2.2, 0, 2.2), PI * 0.5], ["fireplace", Vector3(6.0, 0, 0.9), 0.0], ["table", Vector3(8.5, 0, 4.4), 0.0],
		["chair", Vector3(8.5, 0, 3.0), 0.0], ["shelf", Vector3(10.9, 0, 1.4), -PI * 0.5], ["rug", Vector3(6.0, 0, 4.2), 0.0], ["chest", Vector3(1.4, 0, 6.6), PI * 0.5]])
	build.build_house("tobin", _lot_corner(8, -22, 2, 2), 2, 2, "roof", false, [["barrel", Vector3(1.2, 0, 1.2), 0.0], ["table", Vector3(4.0, 0, 3.6), 0.0], ["cabinet", Vector3(6.8, 0, 1.0), 0.0]])
	build.build_house("smith", _lot_corner(-30, 4, 2, 2), 2, 2, "roof", true, [["barrel", Vector3(1.4, 0, 1.4), 0.0]])
	build.build_house("cottage", _lot_corner(-12, 18, 3, 1), 3, 1, "thatch", false, [["bed", Vector3(2.2, 0, 2.0), PI * 0.5], ["lamp", Vector3(10.6, 0, 1.0), 0.0]])
	build.build_house("farm", _lot_corner(14, 20, 2, 2), 2, 2, "thatch", false, [])
	for lot in build.lots:
		for p in lot.pieces.values():
			if p.def_id == "window_wall":
				for mi in (p as Node).find_children("*", "MeshInstance3D", true, false):
					var mm = (mi as MeshInstance3D).material_override
					if mm == build.mats["glass"] and not (mm in window_mats):
						window_mats.append(mm)
	# landmarks
	var wm := prop("hex", "building_windmill_blue", Layout.WINDMILL.x, Layout.WINDMILL.z, 0.6, 9.0)
	wm.position.y -= 0.3
	prop("hex", "building_well_blue", 0, 0, 0.0, 3.6)
	# market stall in front of Tobin's
	var mx := 12.0
	var mz := -8.0
	prop("furniture", "table_medium_long", mx, mz, 0.0, 0.85)
	prop("hex", "crate_A_big", mx - 2.4, mz + 0.4, 0.3, 5.0)
	prop("hex", "crate_B_small", mx - 2.6, mz - 0.9, 0.9, 5.0)
	prop("dungeon", "barrel_small_stack", mx + 2.6, mz, 0.0, 0.8)
	prop("hex", "sack", mx + 0.3, mz + 1.4, 0.0, 6.0, false)
	var awn := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(4.6, 0.08, 2.6)
	awn.mesh = am
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.62, 0.16, 0.12)
	red.roughness = 0.9
	awn.material_override = red
	put(awn, mx, mz - 0.3, 0.0, 1.0, 2.75)
	awn.rotation.x = -0.18
	for sx in [-2.1, 2.1]:
		var pole := MeshInstance3D.new()
		var pc := CylinderMesh.new()
		pc.top_radius = 0.07
		pc.bottom_radius = 0.07
		pc.height = 2.8
		pole.mesh = pc
		pole.material_override = build.mats["timber"]
		put(pole, mx + sx, mz + 0.9, 0, 1.0, 1.4)
	# smithy yard
	prop("hex", "weaponrack", -21, 15.5, 0.0, 6.0)
	prop("dungeon", "sword_shield", -24, 15.8, 0.0, 0.8, false)
	prop("hex", "wheelbarrow", 6, 9, 1.0, 6.0)
	prop("hex", "target", 22, -4, -0.5, 6.0)
	prop("dungeon", "barrel_large", -14.5, -8.6, 0.0, 0.8)
	prop("dungeon", "box_stacked", -9, -9.5, 0.4, 0.7)
	prop("hex", "bucket_water", 1.6, 1.4, 0.0, 6.0, false)
	# fences around the farm and along the lake path
	for i in 5:
		prop("nature", "fence", 14 + i * 3.2, 30.6, 0.0, 1.0)
	for i in 4:
		prop("nature", "fence", 24.2 + 0.0, 19.6 + i * 3.2 - 0.0, PI * 0.5, 1.0)
	# lamp posts around the square and down the lanes
	var lamp_spots := [Vector2(7, 7), Vector2(-7, 7), Vector2(7, -7), Vector2(-7, -7), Vector2(3, -24), Vector2(-3, -36),
		Vector2(18, 3), Vector2(28, 8.5), Vector2(-16, 12), Vector2(-26, 22)]
	for s in lamp_spots:
		_lamp_post(s.x, s.y)
	# NPCs
	npcs["elder"] = _npc("Elder Maren", "res://assets/chars/Rogue_Hooded.glb", Vector3(-20, 0, -7.2), PI, ["Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Knife", "Throwable"], 0.0)
	npcs["tobin"] = _npc("Tobin the Trader", "res://assets/chars/Rogue.glb", Vector3(12, 0, -6.2), PI, ["Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Knife", "Throwable"], 0.0)
	npcs["guard"] = _npc("Guard Aldric", "res://assets/chars/Knight.glb", Vector3(4.5, 0, -30), PI * 0.9, ["1H_Sword_Offhand", "Badge_Shield", "Round_Shield", "Spike_Shield", "2H_Sword"], 0.0)
	npcs["villager"] = _npc("Villager Pell", "res://assets/chars/Barbarian.glb", Vector3(-4, 0, 6), 0.4, ["1H_Axe_Offhand", "Barbarian_Round_Shield", "1H_Axe", "2H_Axe", "Barbarian_Hat"], 5.0)
	npcs["elder"].set_meta("talk", "elder")
	npcs["tobin"].set_meta("talk", "tobin")
	npcs["guard"].set_meta("talk", "guard")
	npcs["villager"].set_meta("talk", "villager")
	if Game.quest_state("goblins") == "inactive":
		_quest_marker(npcs["elder"])

func _lamp_post(x: float, z: float) -> void:
	var n := Node3D.new()
	put(n, x, z)
	var pole := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.16, 3.0, 0.16)
	pole.mesh = bm
	pole.material_override = build.mats["timber"]
	pole.position.y = 1.5
	n.add_child(pole)
	var arm := MeshInstance3D.new()
	var ab := BoxMesh.new()
	ab.size = Vector3(0.9, 0.12, 0.12)
	arm.mesh = ab
	arm.material_override = build.mats["timber"]
	arm.position = Vector3(0.38, 2.9, 0)
	n.add_child(arm)
	var lan := Assets.model("dungeon", "candle_lit")
	lan.position = Vector3(0.72, 2.25, 0)
	lan.scale = Vector3.ONE * 1.4
	n.add_child(lan)
	var glow := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	glow.mesh = sm
	glow.material_override = Assets.flat(Color(1.0, 0.7, 0.35), 0.5, 4.0)
	glow.position = Vector3(0.72, 2.62, 0)
	n.add_child(glow)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.68, 0.38)
	l.light_energy = 2.0
	l.omni_range = 11.0
	l.position = Vector3(0.72, 2.5, 0)
	l.set_meta("shadow", true)
	n.add_child(l)
	night_lights.append(l)
	night_lights.append(glow)
	Assets.box_body(n, Vector3(0.3, 3, 0.3), Vector3(0, 1.5, 0))

func _npc(name_: String, path: String, pos: Vector3, yaw: float, hide: Array, wander: float) -> Actor:
	var a := Actor.new()
	a.kind = "npc"
	a.team = Actor.Team.NEUTRAL
	a.display_name = name_
	a.leash = wander
	a.ai_enabled = wander > 0.0
	a.height = 2.0
	a.rotation.y = yaw
	a.setup_model(path, 0.8, hide)
	add_child(a)
	a.global_position = ground_point(pos)
	a.add_to_group("interactable")
	a.add_to_group("npcs")
	return a

var markers := {}
func _quest_marker(a: Actor) -> void:
	var l := Label3D.new()
	l.text = "!"
	l.font = Game.font("title")
	l.font_size = 96
	l.pixel_size = 0.01
	l.modulate = Color(1.0, 0.82, 0.25)
	l.outline_size = 16
	l.outline_modulate = Color(0.2, 0.1, 0.0)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = 2.6
	l.name = "QuestMarker"
	a.add_child(l)
	var tw := l.create_tween().set_loops()
	tw.tween_property(l, "position:y", 2.85, 0.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(l, "position:y", 2.6, 0.6).set_trans(Tween.TRANS_SINE)
	markers[a] = l

func _clear_marker(a: Actor) -> void:
	if markers.has(a):
		if is_instance_valid(markers[a]):
			markers[a].queue_free()
		markers.erase(a)

# ------------------------------------------------------------------ goblin camp
func _build_camp() -> void:
	var c := Layout.CAMP
	var bon := prop("nature", "bonfire", c.x, c.z, 0.0, 6.0, false)
	var fire := Fx.fire(1.6, true, 3.5)
	fire.position = Vector3(0, 0.5, 0) / 6.0
	fire.scale = Vector3.ONE / 6.0
	bon.add_child(fire)
	var snd := AudioStreamPlayer3D.new()
	snd.stream = Audio.streams.get("amb_fire")
	if snd.stream is AudioStreamOggVorbis:
		(snd.stream as AudioStreamOggVorbis).loop = true
	snd.unit_size = 6.0
	snd.max_distance = 35.0
	snd.autoplay = true
	snd.bus = "SFX"
	snd.position = Vector3(c.x, terrain.height_at(c.x, c.z) + 0.5, c.z)
	add_child(snd)
	for i in 4:
		var a := i * TAU / 4.0 + 0.4
		prop("nature", "tent", c.x + cos(a) * 9.5, c.z + sin(a) * 9.5, -a + PI * 0.5, 0.26)
	for i in 14:
		var a := i * TAU / 14.0
		if abs(wrapf(a - 0.15, -PI, PI)) < 0.35:
			continue  # gap facing the side path (east)
		prop("nature", "wood_log", c.x + cos(a) * 16.5, c.z + sin(a) * 16.5, -a, 0.55)
	prop("hex", "weaponrack", c.x - 3, c.z + 5, 0.4, 6.0)
	prop("dungeon", "barrel_small", c.x + 4, c.z - 4, 0.0, 0.8)
	prop("dungeon", "box_large", c.x + 5.4, c.z - 3.0, 0.5, 0.8)
	prop("dungeon", "crates_stacked", c.x - 6, c.z - 5, 0.2, 0.8)
	prop("hex", "flag_red", c.x - 1.5, c.z - 7.5, 0.0, 9.0, false)
	prop("dungeon", "sword_shield_broken", c.x + 2.5, c.z + 3.5, 0.6, 0.8, false)

# ------------------------------------------------------------------ dungeon
var dungeon_cells := {}

func _build_dungeon() -> void:
	for r in Layout.DUNGEON_RECTS:
		var x: float = r[0]
		while x < r[2]:
			var z: float = r[1]
			while z < r[3]:
				dungeon_cells[Vector2i(int(x) / 4 if x >= 0 else int(floor(x / 4.0)), int(floor(z / 4.0)))] = true
				z += 4.0
			x += 4.0
	var root := Node3D.new()
	root.name = "Crypt"
	add_child(root)
	var floors := ["floor_tile_large", "floor_tile_large", "floor_tile_large", "floor_tile_large_rocks", "floor_dirt_large"]
	var xf := {}
	for c in dungeon_cells.keys():
		var f: String = floors[abs(hash(c)) % floors.size()]
		if c.y * 4 > -200:
			f = "floor_dirt_large"
		if not xf.has(f):
			xf[f] = []
		xf[f].append(Transform3D(Basis(Vector3.UP, (abs(hash(c * 3)) % 4) * PI * 0.5), Vector3(c.x * 4 + 2, 0.02, c.y * 4 + 2)))
	for f in xf:
		Assets.scatter(root, Assets.model_path("dungeon", f), xf[f], false)
	# walls on every boundary edge
	var walls := ["wall", "wall", "wall", "wall_cracked", "wall", "wall_pillar"]
	var wall_xf := {}
	var torch_count := 0
	var dirs := [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]
	for c in dungeon_cells.keys():
		for dv in dirs:
			var nb: Vector2i = c + dv
			if dungeon_cells.has(nb):
				continue
			var center := Vector3(c.x * 4 + 2, 0, c.y * 4 + 2)
			var epos := center + Vector3(dv.x, 0, dv.y) * 2.0
			# the crypt mouth is left open
			if epos.z > -197.0:
				continue
			var yaw := 0.0 if dv.y != 0 else PI * 0.5
			var inward := -Vector3(dv.x, 0, dv.y)
			var wname: String = walls[abs(hash(c + dv * 7)) % walls.size()]
			if not wall_xf.has(wname):
				wall_xf[wname] = []
			wall_xf[wname].append(Transform3D(Basis(Vector3.UP, yaw), epos))
			var b := StaticBody3D.new()
			b.collision_layer = 1
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(4.2, 4.0, 1.0)
			cs.shape = bs
			cs.position.y = 2.0
			b.add_child(cs)
			b.position = epos
			b.rotation.y = yaw
			root.add_child(b)
			torch_count += 1
			if torch_count % 2 == 0:
				var t := Assets.model("dungeon", "torch_mounted")
				t.position = epos + inward * 0.5 + Vector3.UP * 2.3
				t.rotation.y = atan2(inward.x, inward.z)
				root.add_child(t)
				var f := Fx.fire(0.45, true, 3.2)
				f.position = t.position + Vector3.UP * 0.55 + inward * 0.12
				root.add_child(f)
				var lt: OmniLight3D = f.get_child(1)
				lt.omni_range = 12.0
				lt.light_color = Color(1.0, 0.62, 0.32)
				if torch_count % 9 == 0:
					lt.set_meta("shadow", true)
					lt.set_meta("always", true)
					night_lights.append(lt)
	for w in wall_xf:
		Assets.scatter(root, Assets.model_path("dungeon", w), wall_xf[w], true)
	# pillars on outer corners to hide seams
	var corners := {}
	for c in dungeon_cells.keys():
		for cx in [0, 1]:
			for cz in [0, 1]:
				var v := Vector2i(c.x + cx, c.y + cz)
				var n := 0
				for ox in [-1, 0]:
					for oz in [-1, 0]:
						if dungeon_cells.has(Vector2i(v.x + ox, v.y + oz)):
							n += 1
				if n == 1 or n == 3:
					corners[v] = true
	var pxf := []
	for v in corners.keys():
		if v.y * 4 > -197:
			continue
		pxf.append(Transform3D(Basis(), Vector3(v.x * 4, 0, v.y * 4)))
	Assets.scatter(root, Assets.model_path("dungeon", "pillar"), pxf, true)
	# shadow-only ceiling so the crypt is dark inside
	ceiling = MeshInstance3D.new()
	var cb := BoxMesh.new()
	cb.size = Vector3(124, 0.3, 112)
	ceiling.mesh = cb
	ceiling.position = Vector3(-4, 4.5, -251)
	ceiling.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	root.add_child(ceiling)
	# entrance dressing
	prop("dungeon", "pillar_decorated", -5.2, -197.5, 0.0, 1.0)
	prop("dungeon", "pillar_decorated", 5.2, -197.5, 0.0, 1.0)
	var ef := Fx.fire(0.6, true, 3.0)
	put(ef, -5.2, -195.6, 0, 1.0, 2.6)
	var ef2 := Fx.fire(0.6, true, 3.0)
	put(ef2, 5.2, -195.6, 0, 1.0, 2.6)
	_sign(-7.5, -192.0, "HOLLOWMERE\nCRYPT", 0.3)
	# room dressing
	var deco := [
		["barrel_large", -14, -230, 0.0], ["barrel_small_stack", -13.5, -233, 0.4], ["box_stacked", 14, -250, 0.2],
		["rubble_half", 12, -231, 1.0], ["sword_shield_broken", -6, -244, 0.3], ["pillar_decorated", -8, -240, 0.0], ["pillar_decorated", 8, -240, 0.0],
		["trunk_large_A", -57, -228, 1.57], ["trunk_medium_A", -40, -252, 0.0], ["shelves", -58, -246, 1.57], ["candle_triple", -50, -226.5, 0.0],
		["rubble_large", -44, -254, 0.4], ["table_long_decorated_A", 42, -230, 0.0], ["stool", 40.5, -232, 0.0], ["shelf_small_candles", 50.5, -226, -1.57],
		["banner_triple_blue", 42, -224.6, 0.0], ["coin_stack_large", 46, -250, 0.0], ["pillar", 36, -238, 0.0], ["pillar", 48, -238, 0.0],
		["pillar_decorated", -12, -276, 0.0], ["pillar_decorated", 12, -276, 0.0], ["pillar_decorated", -12, -290, 0.0], ["pillar_decorated", 12, -290, 0.0],
		["banner_red", -6, -299.4, 0.0], ["banner_red", 6, -299.4, 0.0], ["banner_shield_red", 0, -299.4, 0.0], ["rubble_half", -16, -296, 0.7],
		["candle_triple", -2.5, -297, 0.0], ["candle_triple", 2.5, -297, 0.0], ["barrel_small", -17, -270, 0.0],
	]
	for d in deco:
		var nm: String = d[0]
		prop("dungeon", nm, d[1], d[2], d[3], 1.0, not (nm.begins_with("candle") or nm.begins_with("banner") or nm.begins_with("coin") or nm.begins_with("sword")))
	# braziers in the throne room
	for bp in [Vector2(-9, -283), Vector2(9, -283), Vector2(0, -272)]:
		var br := prop("dungeon", "column", bp.x, bp.y, 0.0, 1.0)
		var bf := Fx.fire(1.0, true, 4.0)
		bf.position = Vector3(0, 1.6, 0)
		br.add_child(bf)
		var lt: OmniLight3D = bf.get_child(1)
		lt.omni_range = 16.0
		lt.light_color = Color(1.0, 0.68, 0.38)
	# treasure
	for t in [["ossuary", Vector3(-56, 0, -240), PI * 0.5, 3], ["chapel", Vector3(48, 0, -246), -PI * 0.5, 4], ["throne", Vector3(0, 0, -296.5), 0.0, 5]]:
		var tc := TreasureChest.new()
		tc.setup(t[0], t[3], Game.flags.get("chest_" + t[0], false))
		add_child(tc)
		tc.position = t[1]
		tc.rotation.y = t[2]

# ------------------------------------------------------------------ vegetation
func _ok_for_tree(x: float, z: float) -> bool:
	if Layout.road_dist(x, z) < 6.5 or Layout.path_dist(x, z) < 4.5:
		return false
	if Vector2(x, z).length() < 40.0:
		return false
	if Layout.plot_rect().grow(8.0).has_point(Vector2(x, z)):
		return false
	if Vector2(x - Layout.CAMP.x, z - Layout.CAMP.z).length() < 19.0:
		return false
	if Vector2(x - Layout.LAKE.x, z - Layout.LAKE.z).length() < Layout.LAKE_R + 3.0:
		return false
	if Vector2(x - Layout.WINDMILL.x, z - Layout.WINDMILL.z).length() < 9.0:
		return false
	if z < -168.0 and Layout.dungeon_dist(x, z) < 6.0:
		return false
	if z < -192 and abs(x) < 12:
		return false
	return true

func _build_vegetation() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var tree_xf := {}
	for t in TREE_TYPES:
		tree_xf[t] = []
	var step := 6.0 if not build_quick else 14.0
	var x := Layout.X_MIN + 4.0
	while x < Layout.X_MAX - 4.0:
		var z := Layout.Z_MIN + 4.0
		while z < Layout.Z_MAX - 4.0:
			var px := x + rng.randf_range(-2.6, 2.6)
			var pz := z + rng.randf_range(-2.6, 2.6)
			z += step
			if not _ok_for_tree(px, pz):
				continue
			var h := terrain.height_at(px, pz)
			var n := terrain.normal_at(px, pz)
			if n.y < 0.72:
				continue
			var dens := 0.35 + Layout.noise(px * 0.6, pz * 0.6) * 0.9
			if pz < -30:
				dens += 0.45
			if h > 9.0:
				dens -= 0.15
			if rng.randf() > dens:
				continue
			var pine := pz < -60 or h > 7.0 or rng.randf() < 0.25
			var t: String = ("pine_%d" % rng.randi_range(1, 5)) if pine else ("tree_%d" % rng.randi_range(1, 5))
			var s := rng.randf_range(1.0, 1.5)
			var yaw := rng.randf() * TAU
			var reachable := h < 8.5 and Layout.dungeon_dist(px, pz) > 10.0
			var idx := trees.size()
			trees.append({"pos": Vector3(px, h - 0.15, pz), "type": t, "scale": s, "yaw": yaw, "alive": true, "mm_i": tree_xf[t].size(), "fall": 0.0})
			tree_xf[t].append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Vector3(px, h - 0.15, pz)))
			if reachable:
				var b := ResourceNode.new()
				b.kind = "tree"
				b.index = idx
				b.collision_layer = 1 | 32
				b.collision_mask = 0
				var cs := CollisionShape3D.new()
				var cyl := CylinderShape3D.new()
				cyl.radius = 0.45 * s
				cyl.height = 5.0
				cs.shape = cyl
				cs.position.y = 2.5
				b.add_child(cs)
				add_child(b)
				b.position = Vector3(px, h, pz)
				trees[idx]["body"] = b
		x += step
	var harvested: Array = Game.flags.get("harvested_trees", [])
	for i in harvested:
		var ti := int(i)
		if ti < trees.size():
			trees[ti]["alive"] = false
			var tt: String = trees[ti]["type"]
			tree_xf[tt][trees[ti]["mm_i"]] = Transform3D(Basis().scaled(Vector3.ZERO), trees[ti]["pos"])
			if trees[ti].has("body"):
				trees[ti]["body"].queue_free()
				trees[ti].erase("body")
	for t in TREE_TYPES:
		tree_mm[t] = Assets.scatter(self, "res://assets/nature/%s.glb" % t, tree_xf[t], true, 260.0)
		_camera_fade(tree_mm[t], 6.0, 13.0)
	# mineable rocks
	var rock_types := ["rock_1", "rock_2", "rocks_dark"]
	var rock_xf := {}
	for r in rock_types:
		rock_xf[r] = []
	var rock_spots := []
	for i in 140:
		var px := rng.randf_range(Layout.X_MIN + 30, Layout.X_MAX - 30)
		var pz := rng.randf_range(-190, 110)
		if not _ok_for_tree(px, pz) and Vector2(px, pz).length() > 40.0:
			continue
		if Vector2(px, pz).length() < 30.0 or Layout.road_dist(px, pz) < 5.0 or Layout.plot_rect().grow(6).has_point(Vector2(px, pz)):
			continue
		if terrain.height_at(px, pz) > 8.0:
			continue
		rock_spots.append(Vector2(px, pz))
	# a few guaranteed rocks near the plot for early stone
	for s in [Vector2(70, -8), Vector2(72, 20), Vector2(64, 30), Vector2(30, 34), Vector2(-40, -30)]:
		rock_spots.push_front(s)
	var hr: Array = Game.flags.get("harvested_rocks", [])
	for s in rock_spots:
		var t: String = rock_types[rng.randi() % rock_types.size()]
		var sc := rng.randf_range(0.6, 0.95) if t != "rocks_dark" else rng.randf_range(0.45, 0.6)
		var yaw := rng.randf() * TAU
		var h := terrain.height_at(s.x, s.y)
		var idx := rocks.size()
		var alive := not (idx in hr or float(idx) in hr)
		rocks.append({"pos": Vector3(s.x, h - 0.2, s.y), "type": t, "scale": sc, "yaw": yaw, "alive": alive, "mm_i": rock_xf[t].size()})
		rock_xf[t].append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * (sc if alive else 0.0)), Vector3(s.x, h - 0.2, s.y)))
		if alive:
			var b := ResourceNode.new()
			b.kind = "rock"
			b.index = idx
			b.hp = 4
			b.yield_min = 2
			b.yield_max = 4
			b.collision_layer = 1 | 32
			var cs := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = 1.3 * sc * (1.6 if t == "rocks_dark" else 1.0)
			cyl.height = 2.0
			cs.shape = cyl
			cs.position.y = 1.0
			b.add_child(cs)
			add_child(b)
			b.position = Vector3(s.x, h, s.y)
			rocks[idx]["body"] = b
	for r in rock_types:
		rock_mm[r] = Assets.scatter(self, "res://assets/nature/%s.glb" % r, rock_xf[r], true, 200.0)
	_build_grass(rng)
	if build_quick:
		return
	_build_details(rng)

## Dither-fade instances that come close to the camera so trees never hide the party.
func _camera_fade(pairs: Array, near: float, far: float) -> void:
	for pair in pairs:
		var mmi := pair[0] as MultiMeshInstance3D
		var mesh := mmi.multimesh.mesh.duplicate() as Mesh
		for i in mesh.get_surface_count():
			var m = mesh.surface_get_material(i)
			if m is BaseMaterial3D:
				var m2 := (m as BaseMaterial3D).duplicate() as BaseMaterial3D
				m2.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
				m2.distance_fade_min_distance = near
				m2.distance_fade_max_distance = far
				mesh.surface_set_material(i, m2)
		mmi.multimesh.mesh = mesh

func _grass_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for b in 9:
		var a := rng.randf() * TAU
		var off := Vector3(rng.randf_range(-0.22, 0.22), 0, rng.randf_range(-0.22, 0.22))
		var hgt := rng.randf_range(0.35, 0.75)
		var wid := rng.randf_range(0.05, 0.08)
		var bend := Vector3(cos(a + 1.3), 0, sin(a + 1.3)) * rng.randf_range(0.05, 0.22)
		var side := Vector3(cos(a), 0, sin(a)) * wid
		var segs := 3
		for s in segs:
			var t0 := float(s) / segs
			var t1 := float(s + 1) / segs
			var c0 := off + Vector3.UP * hgt * t0 + bend * t0 * t0
			var c1 := off + Vector3.UP * hgt * t1 + bend * t1 * t1
			var w0 := 1.0 - t0 * 0.85
			var w1 := 1.0 - t1 * 0.85
			var p := [c0 - side * w0, c0 + side * w0, c1 - side * w1, c1 + side * w1]
			var nrm := side.cross(Vector3.UP).normalized()
			for v in [[0, t0], [1, t0], [2, t1], [1, t0], [3, t1], [2, t1]]:
				st.set_normal(nrm)
				st.set_uv(Vector2(0, v[1]))
				st.add_vertex(p[v[0]])
	return st.commit()

func _build_grass(rng: RandomNumberGenerator) -> void:
	var mesh := _grass_mesh()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/grass.gdshader")
	mesh.surface_set_material(0, mat)
	var chunk := 24.0
	var per := 2.2 if not build_quick else 0.3
	var cx := -110.0
	while cx < 110.0:
		var cz := -190.0
		while cz < 112.0:
			var xf := []
			var n := int(chunk * chunk * per)
			for i in n:
				var x := cx + rng.randf() * chunk
				var z := cz + rng.randf() * chunk
				var w := terrain.weights_at(x, z)
				var grassw = 1.0 - max(w.r * 1.3, max(w.g * 2.0, w.b * 2.0))
				if grassw < 0.35 or rng.randf() > grassw:
					continue
				var h := terrain.height_at(x, z)
				if h < Layout.WATER_Y + 0.2 or h > 9.0:
					continue
				if Layout.plot_rect().grow(0.5).has_point(Vector2(x, z)):
					continue
				if z < -192 and Layout.dungeon_dist(x, z) < 3.0:
					continue
				var inlot := false
				for lot in build.lots:
					if lot.contains_xz(Vector3(x, 0, z), 0.3):
						inlot = true
						break
				if inlot:
					continue
				var nrm := terrain.normal_at(x, z)
				if nrm.y < 0.8:
					continue
				var s := rng.randf_range(0.7, 1.35) * (1.0 + Layout.noise(x * 3.0, z * 3.0) * 0.4)
				var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.3), s))
				xf.append(Transform3D(basis, Vector3(x, h - 0.02, z)))
			if xf.size() > 0:
				xf.shuffle()
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = mesh
				mm.instance_count = xf.size()
				for i in xf.size():
					mm.set_instance_transform(i, xf[i])
				var mmi := MultiMeshInstance3D.new()
				mmi.multimesh = mm
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mmi.visibility_range_end = 70.0
				mmi.visibility_range_end_margin = 12.0
				mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
				mmi.add_to_group("grass")
				add_child(mmi)
			cz += chunk
		cx += chunk

func _build_details(rng: RandomNumberGenerator) -> void:
	var kinds := {"flowers": [], "flower_group": [], "clover": [], "fern": [], "bush_1": [], "bush_2": [], "bush_3": [], "bush_flowers": [], "grass_wispy": [], "mushrooms": [], "pebble": [], "plant_curl": []}
	for i in 5200:
		var x := rng.randf_range(-120, 120)
		var z := rng.randf_range(-195, 115)
		var h := terrain.height_at(x, z)
		if h < Layout.WATER_Y + 0.3 or h > 9.0:
			continue
		var w := terrain.weights_at(x, z)
		if w.g > 0.3 or w.b > 0.3:
			continue
		if Layout.plot_rect().grow(1.0).has_point(Vector2(x, z)):
			continue
		if z < -194 and Layout.dungeon_dist(x, z) < 4.0:
			continue
		var inlot := false
		for lot in build.lots:
			if lot.contains_xz(Vector3(x, 0, z), 1.0):
				inlot = true
		if inlot:
			continue
		var forest := z < -30
		var k := ""
		var r := rng.randf()
		var s := 1.0
		if forest:
			if r < 0.22:
				k = "fern"; s = rng.randf_range(0.18, 0.3)
			elif r < 0.36:
				k = "bush_%d" % rng.randi_range(1, 3); s = rng.randf_range(0.6, 1.0)
			elif r < 0.5:
				k = "mushrooms"; s = rng.randf_range(0.8, 1.4)
			elif r < 0.68:
				k = "grass_wispy"; s = rng.randf_range(0.6, 1.0)
			elif r < 0.78:
				k = "plant_curl"; s = rng.randf_range(0.25, 0.4)
			elif r < 0.9:
				k = "pebble"; s = rng.randf_range(1.0, 2.0)
			else:
				k = "clover"; s = rng.randf_range(0.6, 1.0)
		else:
			if r < 0.3:
				k = "flowers"; s = rng.randf_range(0.5, 0.8)
			elif r < 0.45:
				k = "flower_group"; s = rng.randf_range(0.5, 0.8)
			elif r < 0.6:
				k = "bush_flowers"; s = rng.randf_range(0.5, 0.9)
			elif r < 0.72:
				k = "bush_%d" % rng.randi_range(1, 3); s = rng.randf_range(0.5, 0.9)
			elif r < 0.88:
				k = "grass_wispy"; s = rng.randf_range(0.6, 1.0)
			else:
				k = "clover"; s = rng.randf_range(0.6, 1.0)
		if Vector2(x, z).length() < 14.0 and k.begins_with("bush"):
			continue
		kinds[k].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(x, h - 0.05, z)))
	for k in kinds:
		var big: bool = k.begins_with("bush") or k == "fern"
		for pair in Assets.scatter(self, "res://assets/nature/%s.glb" % k, kinds[k], big, 80.0 if not big else 140.0):
			(pair[0] as Node).add_to_group("detail")
	# the old twisted tree by the lake and some dead trees near the crags
	prop("nature", "twisted_tree", -82, 14, 0.6, 1.1)
	for p in [Vector2(-22, -182), Vector2(24, -186), Vector2(-30, -170), Vector2(16, -175)]:
		prop("nature", "dead_tree_%d" % (1 + (int(p.x) & 1)), p.x, p.y, rng.randf() * TAU, 0.8)

func _build_ambient_particles() -> void:
	fireflies = GPUParticles3D.new()
	fireflies.amount = 160
	fireflies.lifetime = 6.0
	fireflies.visibility_aabb = AABB(Vector3(-40, -5, -40), Vector3(80, 15, 80))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(35, 1.5, 35)
	pm.gravity = Vector3.ZERO
	pm.initial_velocity_min = 0.1
	pm.initial_velocity_max = 0.4
	pm.spread = 180
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0, 0.2, 0.8, 1])
	g.colors = PackedColorArray([Color(0.8, 1, 0.4, 0), Color(0.8, 1, 0.4, 1), Color(0.8, 1, 0.4, 1), Color(0.8, 1, 0.4, 0)])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	fireflies.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.12, 0.12)
	var fm := Fx._particle_mat(Color(1, 1, 1), true)
	q.material = fm
	fireflies.draw_pass_1 = q
	fireflies.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fireflies.emitting = false
	add_child(fireflies)
	dust_motes = GPUParticles3D.new()
	dust_motes.amount = 120
	dust_motes.lifetime = 8.0
	var dm := pm.duplicate() as ParticleProcessMaterial
	dm.emission_box_extents = Vector3(18, 2, 18)
	var g2 := Gradient.new()
	g2.offsets = PackedFloat32Array([0, 0.3, 0.7, 1])
	g2.colors = PackedColorArray([Color(1, 0.9, 0.7, 0), Color(1, 0.9, 0.7, 0.35), Color(1, 0.9, 0.7, 0.35), Color(1, 0.9, 0.7, 0)])
	var gt2 := GradientTexture1D.new()
	gt2.gradient = g2
	dm.color_ramp = gt2
	dust_motes.process_material = dm
	var q2 := QuadMesh.new()
	q2.size = Vector2(0.05, 0.05)
	q2.material = fm
	dust_motes.draw_pass_1 = q2
	dust_motes.emitting = false
	add_child(dust_motes)

# ================================================================== actors
func make_enemy(type: String, pos: Vector3, group: String, dormant: bool = false, yaw: float = 0.0) -> Actor:
	var a := Actor.new()
	a.kind = "enemy"
	a.team = Actor.Team.ENEMY
	a.enemy_type = type
	a.group_id = group
	a.dormant = dormant
	a.rotation.y = yaw
	match type:
		"wolf":
			a.display_name = "Grey Wolf"
			a.setup_model("res://assets/chars/wolf.glb", 0.42)
			a.height = 1.2
			a.radius = 0.6
			a.max_hp = 40; a.dmg_min = 4; a.dmg_max = 7; a.walk_speed = 2.6; a.run_speed = 7.2
			a.attack_range = 1.5; a.attack_interval = 1.2; a.level = 1; a.xp_value = 14; a.aggro_range = 15.0
			a.gold_drop = Vector2i(0, 3); a.loot_level = 1
		"goblin":
			a.display_name = "Goblin Raider"
			a.setup_model("res://assets/chars/goblin.glb", 0.8)
			a.height = 1.6
			a.radius = 0.45
			a.max_hp = 48; a.dmg_min = 5; a.dmg_max = 8; a.walk_speed = 2.4; a.run_speed = 5.6
			a.attack_range = 1.6; a.attack_interval = 1.3; a.level = 2; a.xp_value = 20; a.aggro_range = 13.0
			a.gold_drop = Vector2i(3, 12); a.loot_level = 2
		"chieftain":
			a.display_name = "Chieftain Grub"
			a.setup_model("res://assets/chars/orc.glb", 0.72)
			a.height = 2.6
			a.radius = 0.8
			a.max_hp = 300; a.armor = 6; a.dmg_min = 11; a.dmg_max = 17; a.walk_speed = 2.2; a.run_speed = 4.8
			a.attack_range = 2.2; a.attack_interval = 1.8; a.level = 3; a.xp_value = 120; a.aggro_range = 12.0
			a.gold_drop = Vector2i(50, 80); a.loot_level = 3; a.loot_boost = 0.7; a.stagger_resist = 0.3
		"skeleton":
			a.display_name = "Risen Skeleton"
			a.setup_model("res://assets/chars/Skeleton_Minion.glb", 0.8)
			a.max_hp = 62; a.dmg_min = 7; a.dmg_max = 11; a.walk_speed = 2.2; a.run_speed = 5.0
			a.attack_range = 1.8; a.attack_interval = 1.4; a.level = 3; a.xp_value = 28; a.aggro_range = 12.0
			a.gold_drop = Vector2i(4, 14); a.loot_level = 3
			a.set_weapon_model(Assets.model_path("weapons", "Skeleton_Blade"))
		"skeleton_warrior":
			a.display_name = "Skeleton Warrior"
			a.setup_model("res://assets/chars/Skeleton_Warrior.glb", 0.82)
			a.max_hp = 100; a.armor = 8; a.dmg_min = 9; a.dmg_max = 14; a.walk_speed = 2.0; a.run_speed = 4.6
			a.attack_range = 1.9; a.attack_interval = 1.6; a.level = 4; a.xp_value = 40; a.aggro_range = 12.0
			a.gold_drop = Vector2i(6, 18); a.loot_level = 3; a.loot_boost = 0.1
			a.set_weapon_model(Assets.model_path("weapons", "Skeleton_Axe"))
			a.set_offhand_model(Assets.model_path("weapons", "Skeleton_Shield_Small_A"))
		"skeleton_archer":
			a.display_name = "Skeleton Archer"
			a.setup_model("res://assets/chars/Skeleton_Rogue.glb", 0.8)
			a.max_hp = 50; a.dmg_min = 7; a.dmg_max = 10; a.walk_speed = 2.2; a.run_speed = 4.6
			a.attack_kind = "ranged"; a.projectile = "skel_bolt"; a.attack_range = 14.0; a.attack_interval = 2.0
			a.level = 3; a.xp_value = 30; a.aggro_range = 16.0; a.gold_drop = Vector2i(4, 12); a.loot_level = 3
			a.set_weapon_model(Assets.model_path("weapons", "Skeleton_Crossbow"))
		"skeleton_mage":
			a.display_name = "Skeleton Mage"
			a.setup_model("res://assets/chars/Skeleton_Mage.glb", 0.8)
			a.max_hp = 55; a.dmg_min = 9; a.dmg_max = 13; a.walk_speed = 2.0; a.run_speed = 4.4
			a.attack_kind = "magic"; a.projectile = "dark_spark"; a.attack_range = 13.0; a.attack_interval = 2.2
			a.level = 4; a.xp_value = 36; a.aggro_range = 15.0; a.gold_drop = Vector2i(6, 16); a.loot_level = 3; a.loot_boost = 0.1
			a.set_weapon_model(Assets.model_path("weapons", "Skeleton_Staff"))
		"boss":
			a.display_name = "The Bone Warden"
			a.setup_model("res://assets/chars/Skeleton_Warrior.glb", 1.9)
			a.height = 4.6
			a.radius = 1.3
			a.max_hp = 1500; a.armor = 10; a.dmg_min = 18; a.dmg_max = 28; a.walk_speed = 2.2; a.run_speed = 4.8
			a.attack_range = 3.0; a.attack_interval = 2.2; a.level = 6; a.xp_value = 600; a.aggro_range = 15.0; a.leash = 60.0
			a.gold_drop = Vector2i(200, 300); a.loot_level = 5; a.loot_boost = 0.9; a.is_boss = true; a.stagger_resist = 1.0
			a.set_weapon_model(Assets.model_path("weapons", "Skeleton_Axe"))
			a.set_offhand_model(Assets.model_path("weapons", "Skeleton_Shield_Large_A"))
			var eye := OmniLight3D.new()
			eye.light_color = Color(0.4, 1.0, 0.45)
			eye.light_energy = 2.5
			eye.omni_range = 6.0
			eye.position = Vector3(0, 4.2, 0.4)
			a.add_child(eye)
	a.hp = a.max_hp
	if type == "skeleton" or type == "skeleton_warrior" or type == "boss":
		a.stagger_resist = max(a.stagger_resist, 0.15)
	add_child(a)
	a.global_position = ground_point(pos) + Vector3.UP * 0.05
	if type.begins_with("skeleton") or type == "boss":
		a.set_mesh_visible("Skeleton_Warrior_Eyes", true)
		for mi in a.model.find_children("*Eyes*", "MeshInstance3D", true, false):
			var em := StandardMaterial3D.new()
			em.albedo_color = Color(0.4, 1.0, 0.45)
			em.emission_enabled = true
			em.emission = Color(0.4, 1.0, 0.45)
			em.emission_energy_multiplier = 4.0
			(mi as MeshInstance3D).material_override = em
	return a

func _spawn_group(group: String, type: String, center: Vector3, n: int, spread: float, dormant: bool = false) -> void:
	if Game.flags.get("cleared_" + group, false):
		return
	var dead_n := int(Game.flags.get("dead_" + group, 0))
	for i in n - dead_n:
		var off := Vector3(randf_range(-spread, spread), 0, randf_range(-spread, spread))
		make_enemy(type, center + off, group, dormant, randf() * TAU)

func _spawn_enemies() -> void:
	_spawn_group("wolves1", "wolf", Vector3(-16, 0, -58), 3, 3.0)
	_spawn_group("wolves2", "wolf", Vector3(22, 0, -95), 3, 3.0)
	_spawn_group("wolves3", "wolf", Vector3(-20, 0, -158), 4, 3.5)
	_spawn_group("road_goblins", "goblin", Vector3(14, 0, -132), 3, 2.5)
	var c := Layout.CAMP
	if not Game.flags.get("cleared_camp", false):
		var dead_n := int(Game.flags.get("dead_camp", 0))
		for i in 6 - dead_n:
			var a := i * TAU / 6.0
			make_enemy("goblin", c + Vector3(cos(a) * 4.5, 0, sin(a) * 4.5), "camp", false, -a - PI * 0.5)
	if not Game.flags.get("cleared_chief", false):
		make_enemy("chieftain", c + Vector3(-7, 0, -6), "chief", false, 0.6)
	_spawn_group("crypt_mouth", "skeleton", Vector3(0, 0, -214), 2, 1.5, true)
	_spawn_group("crypt_hall", "skeleton", Vector3(0, 0, -240), 5, 9.0, true)
	_spawn_group("crypt_hall_w", "skeleton_warrior", Vector3(8, 0, -246), 1, 1.0)
	_spawn_group("ossuary", "skeleton_archer", Vector3(-50, 0, -232), 2, 4.0)
	_spawn_group("ossuary_m", "skeleton", Vector3(-46, 0, -246), 2, 3.0, true)
	_spawn_group("ossuary_mage", "skeleton_mage", Vector3(-54, 0, -250), 1, 1.0)
	_spawn_group("chapel", "skeleton_mage", Vector3(44, 0, -234), 2, 3.0)
	_spawn_group("chapel_w", "skeleton_warrior", Vector3(40, 0, -244), 2, 3.0)
	_spawn_group("north_pass", "skeleton_archer", Vector3(0, 0, -262), 2, 1.5)
	_spawn_group("throne_guard", "skeleton_warrior", Vector3(0, 0, -280), 2, 6.0, true)
	if not Game.flags.get("boss_dead", false):
		boss = make_enemy("boss", Vector3(0, 0, -289), "boss", false, 0.0)
		boss.aggro_range = 13.0

func _spawn_party() -> void:
	player = Hero.new()
	player.name = "Hero"
	add_child(player)
	player.setup()
	player.global_position = ground_point(Layout.PLAYER_START)
	player.face_yaw = PI
	respawn_village = ground_point(Vector3(4, 0, 10))
	if Game.respawn_point == Vector3.ZERO:
		Game.respawn_point = respawn_village
	var bryn := Actor.new()
	bryn.kind = "companion"
	bryn.team = Actor.Team.PARTY
	bryn.display_name = "Bryn"
	bryn.setup_model("res://assets/chars/Barbarian.glb", 0.8, ["1H_Axe_Offhand", "Barbarian_Round_Shield", "1H_Axe", "2H_Axe", "Mug"])
	bryn.set_weapon_model(Assets.model_path("weapons", "axe_1handed"))
	bryn.set_offhand_model(Assets.model_path("weapons", "shield_round_color"))
	bryn.max_hp = 170; bryn.hp = 170; bryn.armor = 9; bryn.dmg_min = 7; bryn.dmg_max = 12; bryn.attack_interval = 1.3
	bryn.run_speed = 6.2; bryn.walk_speed = 3.2; bryn.slot_index = 0; bryn.hp_regen = 1.0
	var elara := Actor.new()
	elara.kind = "companion"
	elara.team = Actor.Team.PARTY
	elara.display_name = "Elara"
	elara.setup_model("res://assets/chars/Mage.glb", 0.8, ["Spellbook", "Spellbook_open", "1H_Wand", "2H_Staff"])
	elara.set_weapon_model(Assets.model_path("weapons", "staff"))
	elara.max_hp = 100; elara.hp = 100; elara.armor = 3; elara.dmg_min = 6; elara.dmg_max = 10; elara.attack_interval = 1.5
	elara.attack_kind = "magic"; elara.projectile = "spark"; elara.attack_range = 13.0
	elara.max_mana = 140; elara.mana = 140; elara.mana_regen = 3.0; elara.run_speed = 6.2; elara.walk_speed = 3.2; elara.slot_index = 1
	elara.spell_cd = {"heal": 0.0, "fireball": 2.0}
	elara.hp_regen = 0.8
	for c in [bryn, elara]:
		c.leader = player
		c.behavior = party_behavior
		add_child(c)
		c.global_position = ground_point(Layout.PLAYER_START + Vector3(randf_range(-3, 3), 0, 3))
		companions.append(c)
	_scale_companions()
	Game.stats_changed.connect(_scale_companions)

func _scale_companions() -> void:
	var lvl := 1 + Game.hero_level() / 3
	for c in companions:
		var a := c as Actor
		var frac := a.hp / a.max_hp if a.max_hp > 0 else 1.0
		a.level = lvl
		if a.display_name == "Bryn":
			a.max_hp = 170 + lvl * 24
			a.dmg_min = 7 + lvl * 1.6
			a.dmg_max = 12 + lvl * 2.2
		else:
			a.max_hp = 100 + lvl * 14
			a.dmg_min = 6 + lvl * 1.5
			a.dmg_max = 10 + lvl * 2.0
		if not a.dead:
			a.hp = a.max_hp * frac

func set_formation(f: String) -> void:
	formation = f
	party_changed.emit()

func set_behavior(b: String) -> void:
	party_behavior = b
	for c in companions:
		(c as Actor).behavior = b
		if b == "passive":
			(c as Actor).target = null
	party_changed.emit()

func formation_slot(i: int) -> Vector3:
	var f := Vector3(sin(player.face_yaw), 0, cos(player.face_yaw))
	var r := Vector3(f.z, 0, -f.x)
	var off := Vector3.ZERO
	match formation:
		"wedge":
			off = (-r * 2.3 if i == 0 else r * 2.3) - f * 2.4
		"line":
			off = (-r * 2.6 if i == 0 else r * 2.6) - f * 0.3
		"column":
			off = -f * (2.6 + i * 2.6)
	return player.global_position + off

# ================================================================== projectiles & loot
func spawn_projectile(src: Actor, t: Actor, type: String, dmg: float, kind_: String) -> void:
	var p := Projectile.new()
	add_child(p)
	p.global_position = src.global_position + Vector3.UP * src.height * 0.55 + Vector3(sin(src.face_yaw), 0, cos(src.face_yaw)) * 0.6
	p.setup(src, t, type, dmg, kind_)
	p.dir = (t.center() - p.global_position).normalized()

func spawn_projectile_dir(src: Actor, dir: Vector3, type: String, dmg: float, kind_: String) -> void:
	var p := Projectile.new()
	add_child(p)
	p.global_position = src.global_position + Vector3.UP * src.height * 0.55 + dir * 0.6
	p.setup(src, null, type, dmg, kind_)
	p.dir = dir
	p.life = 0.7

func spawn_fireball(src: Actor, at: Vector3, dmg: float) -> void:
	var p := Projectile.new()
	add_child(p)
	p.global_position = src.global_position + Vector3.UP * src.height * 0.7 + Vector3(sin(src.face_yaw), 0, cos(src.face_yaw)) * 0.7
	p.setup(src, null, "fireball", dmg, "fire")
	p.goal = at + Vector3.UP * 0.4
	p.has_goal = true
	p.dir = (p.goal - p.global_position).normalized()
	p.life = 3.0
	Audio.play_at("fire", p.global_position, -4.0)

func drop_item(pos: Vector3, it: Dictionary) -> LootDrop:
	var l := LootDrop.new()
	l.setup(it, 0)
	add_child(l)
	l.global_position = ground_point(pos)
	if int(it.get("rarity", 0)) >= 2:
		Audio.play_at("item_gem_01", pos, -2.0)
	return l

func drop_gold(pos: Vector3, n: int) -> void:
	if n <= 0:
		return
	var l := LootDrop.new()
	l.setup({}, n)
	add_child(l)
	l.global_position = ground_point(pos)

# ================================================================== events
func on_actor_died(a: Actor, killer: Actor) -> void:
	if a.kind == "enemy":
		Game.kills += 1
		if a.enemy_type.begins_with("skeleton") or a.enemy_type == "boss":
			Audio.play_at("bones", a.global_position, 0.0)
			Fx.dust(a.global_position + Vector3.UP * 0.3, 10, Color(0.8, 0.78, 0.7))
		elif a.enemy_type == "wolf":
			Audio.play_at("bite", a.global_position, -6.0)
		else:
			Audio.play_at("creature_die_01", a.global_position, -3.0)
		# skill XP for the kill goes to whatever the hero is using
		if killer == player:
			Game.add_skill_xp(Game.weapon_skill(), a.xp_value * 0.5)
		elif killer != null and killer.team == Actor.Team.PARTY:
			Game.add_skill_xp(Game.weapon_skill(), a.xp_value * 0.2)
		# loot
		var pos := a.global_position
		drop_gold(pos + Vector3(randf_range(-0.8, 0.8), 0, randf_range(-0.8, 0.8)), randi_range(a.gold_drop.x, a.gold_drop.y))
		var chance := 0.3 + a.loot_boost
		if a.enemy_type == "wolf":
			chance = 0.18
		if randf() < chance:
			drop_item(pos + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)), Game.roll_loot(a.loot_level, a.loot_boost))
		if randf() < 0.18:
			drop_item(pos + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)), Game.make_item("potion_health" if randf() < 0.6 else "potion_mana", 0))
		if a.enemy_type == "chieftain":
			drop_item(pos + Vector3(1.2, 0, 0), Game.roll_loot(3, 1.0))
		if a.is_boss:
			drop_item(pos + Vector3(0, 0, 2.0), Game.make_legendary(["axe", "staff", "bow"][randi() % 3]))
			drop_item(pos + Vector3(1.5, 0, 1.0), Game.roll_loot(5, 1.0))
		# group bookkeeping and quests
		var g := a.group_id
		if g != "":
			Game.flags["dead_" + g] = int(Game.flags.get("dead_" + g, 0)) + 1
			var alive := 0
			for o in get_tree().get_nodes_in_group("enemies"):
				if (o as Actor).group_id == g and not (o as Actor).dead:
					alive += 1
			if alive == 0:
				Game.flags["cleared_" + g] = true
		if g == "camp":
			Game.flags["camp_kills"] = int(Game.flags.get("camp_kills", 0)) + 1
			Game.set_progress("goblins", "camp_goblins", int(Game.flags["camp_kills"]))
		if a.enemy_type == "chieftain":
			Game.flags["chief_dead"] = true
			Game.set_progress("goblins", "chieftain", 1)
		if a.is_boss:
			Game.flags["boss_dead"] = true
			boss_active = false
			Game.set_progress("warden", "warden", 1)
			Game.notify.emit("The Bone Warden has fallen!", Color(1.0, 0.8, 0.3))
			shake(0.8)
	elif a.kind == "companion":
		Game.notify.emit("%s has fallen! They will recover after the fight." % a.display_name, Color(1, 0.45, 0.35))

func on_boss_engaged(b: Actor) -> void:
	boss_active = true
	if ui:
		ui.show_boss(b)

func boss_summon(b: Actor, n: int) -> void:
	for i in n:
		var a := i * TAU / n
		var p := b.global_position + Vector3(cos(a) * 5.0, 0, sin(a) * 5.0)
		var e := make_enemy("skeleton", p, "boss_adds", false, randf() * TAU)
		e.play("spawn", 0.0, 1.0, true)
		e.anim_lock = 1.6
		e.target = player
		e.ai_state = "chase"
		Fx.dust(e.global_position, 14, Color(0.4, 0.5, 0.35))
		Fx.burst(e.global_position + Vector3.UP * 0.2, Color(0.4, 1.0, 0.5), 24, 3.0, 0.2, 0.8, 2.0)

func on_player_died() -> void:
	Game.notify.emit("You have fallen...", Color(1, 0.3, 0.25))
	Audio.play("creature_hurt_01", 0.0, 0.0)
	death_t = 3.0

func respawn() -> void:
	death_t = -1.0
	var at := Game.respawn_point if Game.has_bed_respawn else respawn_village
	var lost := int(Game.gold * 0.1)
	Game.gold -= lost
	Game.resources_changed.emit()
	player.revive(at + Vector3.UP * 0.15)
	for c in companions:
		(c as Actor).revive(at + Vector3(randf_range(-1.0, 1.0), 0.15, randf_range(-1.0, 1.0)))
	for o in get_tree().get_nodes_in_group("enemies"):
		var e := o as Actor
		e.target = null
		e.threat.clear()
		if e.ai_state != "dormant":
			e.ai_state = "return"
	if boss and is_instance_valid(boss) and not boss.dead:
		boss.hp = boss.max_hp
		boss.boss_phase = 0
		boss_active = false
		if ui:
			ui.hide_boss()
	Game.notify.emit("You wake %s. (Lost %d gold)" % ["in your bed" if Game.has_bed_respawn else "in the village", lost], Color(0.9, 0.85, 0.7))

func shake(a: float) -> void:
	shake_amt = max(shake_amt, a)

func on_quest_complete(q: String) -> void:
	Audio.play("ui_maximize_003", -2.0, 0.0)
	Fx.level_up(player)
	if q == "goblins" and npcs.has("elder"):
		_quest_marker(npcs["elder"])

func _on_quest_changed() -> void:
	pass

# ================================================================== resources
func wiggle_resource(r: ResourceNode) -> void:
	var data: Dictionary = trees[r.index] if r.kind == "tree" else rocks[r.index]
	var mms: Array = tree_mm[data["type"]] if r.kind == "tree" else rock_mm[data["type"]]
	var base := Transform3D(Basis(Vector3.UP, data["yaw"]).scaled(Vector3.ONE * data["scale"]), data["pos"])
	var tilt := Transform3D(Basis(Vector3(1, 0, 0.3).normalized(), 0.05), Vector3.ZERO)
	for pair in mms:
		(pair[0] as MultiMeshInstance3D).multimesh.set_instance_transform(data["mm_i"], base * tilt * (pair[1] as Transform3D))
	get_tree().create_timer(0.12).timeout.connect(func():
		if data["alive"]:
			for pair in mms:
				(pair[0] as MultiMeshInstance3D).multimesh.set_instance_transform(data["mm_i"], base * (pair[1] as Transform3D)))

func harvest(r: ResourceNode) -> void:
	var is_tree := r.kind == "tree"
	var data: Dictionary = trees[r.index] if is_tree else rocks[r.index]
	data["alive"] = false
	var key := "harvested_trees" if is_tree else "harvested_rocks"
	if not Game.flags.has(key):
		Game.flags[key] = []
	Game.flags[key].append(r.index)
	var mms: Array = tree_mm[data["type"]] if is_tree else rock_mm[data["type"]]
	r.queue_free()
	if is_tree:
		Audio.play_at("creak1", data["pos"], 2.0)
		# topple the tree away from the player, then sink it
		var away: Vector3 = (data["pos"] - player.global_position)
		away.y = 0
		away = away.normalized() if away.length() > 0.1 else Vector3.FORWARD
		var axis := Vector3.UP.cross(away).normalized()
		var base := Transform3D(Basis(Vector3.UP, data["yaw"]).scaled(Vector3.ONE * data["scale"]), data["pos"])
		var tw := create_tween()
		tw.tween_method(func(f: float):
			var t := Transform3D(Basis(axis, f * f * PI * 0.48), Vector3.ZERO)
			var sink := Transform3D(Basis(), Vector3.DOWN * max(f - 1.0, 0.0) * 3.0)
			var x := Transform3D(Basis(), data["pos"]) * sink * t * Transform3D(Basis(), -data["pos"]) * base
			if f >= 1.9:
				x = Transform3D(Basis().scaled(Vector3.ZERO), data["pos"])
			for pair in mms:
				(pair[0] as MultiMeshInstance3D).multimesh.set_instance_transform(data["mm_i"], x * (pair[1] as Transform3D)), 0.0, 1.0, 1.3)
		tw.tween_callback(func():
			Fx.dust(data["pos"] + away * 4.0, 18)
			Audio.play_at("chop", data["pos"] + away * 4.0, 2.0))
		tw.tween_method(func(f: float):
			var t := Transform3D(Basis(axis, PI * 0.48), Vector3.ZERO)
			var sink := Transform3D(Basis(), Vector3.DOWN * f * 2.5)
			var x := Transform3D(Basis(), data["pos"]) * sink * t * Transform3D(Basis(), -data["pos"]) * base
			if f >= 0.99:
				x = Transform3D(Basis().scaled(Vector3.ZERO), data["pos"])
			for pair in mms:
				(pair[0] as MultiMeshInstance3D).multimesh.set_instance_transform(data["mm_i"], x * (pair[1] as Transform3D)), 0.0, 1.0, 2.0).set_delay(1.5)
	else:
		Fx.dust(data["pos"] + Vector3.UP, 20, Color(0.55, 0.55, 0.55))
		for pair in mms:
			(pair[0] as MultiMeshInstance3D).multimesh.set_instance_transform(data["mm_i"], Transform3D(Basis().scaled(Vector3.ZERO), data["pos"]))

# ================================================================== home interactions
func enemies_near(p: Vector3, r: float) -> bool:
	for o in get_tree().get_nodes_in_group("enemies"):
		var e := o as Actor
		if not e.dead and e.ai_state != "dormant" and e.global_position.distance_to(p) < r:
			return true
	return false

func sleep_in_bed(bed: BuildPiece) -> void:
	if bed.lot != build.player_lot:
		Game.notify.emit("This isn't your bed.", Color(1, 0.6, 0.4))
		return
	if enemies_near(bed.global_position, 30.0):
		Game.notify.emit("You can't rest with enemies nearby!", Color(1, 0.45, 0.35))
		return
	Game.respawn_point = bed.global_position + bed.global_transform.basis.z * 2.2
	Game.has_bed_respawn = true
	var night := is_night() or Game.time_of_day > 17.5
	if ui:
		ui.fade_sleep(night)
	var finish := func():
		if night:
			if Game.time_of_day > 6.5:
				Game.day += 1
			Game.time_of_day = 6.6
		else:
			Game.time_of_day = min(Game.time_of_day + 2.0, 17.0)
		player.hp = player.max_hp
		player.mana = player.max_mana
		for c in companions:
			if (c as Actor).dead:
				(c as Actor).revive(ground_point(player.global_position + Vector3(1.5, 0, 1.5)))
			(c as Actor).hp = (c as Actor).max_hp
		_update_daylight(0.0, true)
		Game.set_progress("hearth", "sleep", 1)
		Game.notify.emit("%s Your bed is now your respawn point." % ("You sleep until morning." if night else "You rest a while."), Color(0.9, 0.85, 0.6))
		if not Game.test_mode:
			Game.save_game()
	if Game.test_mode or ui == null:
		finish.call()
	else:
		get_tree().create_timer(1.2).timeout.connect(finish)

func open_chest(c: BuildPiece) -> void:
	if c.lot != build.player_lot:
		Game.notify.emit("That chest isn't yours.", Color(1, 0.6, 0.4))
		return
	Audio.play_at("creak1", c.global_position, -2.0)
	if ui:
		ui.open_chest(c)

func open_crafting(b: BuildPiece) -> void:
	if ui:
		ui.open_crafting(b)

# ================================================================== npcs / dialogue
func talk(npc: Actor) -> void:
	npc.face_towards(player.global_position, true)
	npc.play("talk", 0.2, 1.0, true)
	if ui == null:
		return
	var who: String = npc.get_meta("talk", "")
	match who:
		"elder":
			_talk_elder(npc)
		"tobin":
			ui.open_dialog(npc.display_name, "Welcome, welcome! Potions, timber, stone, a blade or two - Tobin has it all. And I'll buy whatever you drag back from the woods.", [["Show me your wares", func(): ui.open_shop()], ["Goodbye", func(): ui.close_dialog()]])
		"guard":
			ui.open_dialog(npc.display_name, "The north road runs through Wolfwood up to the Hollowmere crags. Wolves hunt in packs - pull them back to your friends. And if you go into that crypt... bring potions.", [["Thanks", func(): ui.close_dialog()]])
		"villager":
			ui.open_dialog(npc.display_name, "Fine day! If you're building, the big rocks east of your plot are good for stone, and any tree will give you timber. Tobin sells both if your arms get tired.", [["Good to know", func(): ui.close_dialog()]])

func _talk_elder(npc: Actor) -> void:
	var g := Game.quest_state("goblins")
	var h := Game.quest_state("hearth")
	var w := Game.quest_state("warden")
	if g == "inactive":
		ui.open_dialog("Elder Maren", "Ah, the traveller who answered our letter. Welcome to Hearthvale. Two things trouble us: goblins camping west of the north road, raiding anyone who passes... and an empty plot of land with no one to call it home. Take both, if you will. The plot east of the square is yours.",
			[["I'll deal with the goblins and build a home.", func():
				Game.start_quest("goblins")
				Game.start_quest("hearth")
				build.update_quest()
				_clear_marker(npc)
				ui.close_dialog()], ["Not yet.", func(): ui.close_dialog()]])
	elif g == "active":
		ui.open_dialog("Elder Maren", "The goblin camp lies west of the north road, past the second bend. Their chieftain, Grub, is a brute - keep Bryn in front and let Elara's fire do the rest.", [["On my way.", func(): ui.close_dialog()]])
	elif w == "active":
		ui.open_dialog("Elder Maren", "You did it! The road is safe again... but Grub's raiders were fleeing something. The old crypt of Hollowmere at the end of the north road has woken. Its warden must be laid to rest.", [["I'll go down into the crypt.", func():
			_clear_marker(npc)
			ui.close_dialog()]])
	elif w == "done":
		ui.open_dialog("Elder Maren", "Hearthvale owes you everything. Stay as long as you like - that house of yours is the finest on the hill." if h == "done" else "Hearthvale owes you everything. Now, about that house of yours...", [["Farewell.", func(): ui.close_dialog()]])
	else:
		ui.open_dialog("Elder Maren", "How is the house coming along?", [["Farewell.", func(): ui.close_dialog()]])

# ================================================================== navigation
func bake_navigation() -> void:
	if not nav_regions.is_empty():
		return
	var map := get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, 0.4)
	NavigationServer3D.map_set_cell_height(map, 0.25)
	var tiles := [[-120, -310, 60, 75], [-60, -310, 60, 75], [0, -310, 60, 75], [60, -310, 60, 75]]
	tiles.clear()
	var x := -120.0
	while x < 120.0:
		var z := -306.0
		while z < 120.0:
			tiles.append([x, z, 60.0, 71.0])
			z += 71.0
		x += 60.0
	for t in tiles:
		var nr := NavigationRegion3D.new()
		var nm := NavigationMesh.new()
		nm.cell_size = 0.4
		nm.cell_height = 0.25
		nm.agent_radius = 0.5
		nm.agent_height = 1.8
		nm.agent_max_climb = 0.5
		nm.agent_max_slope = 46.0
		nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
		nm.geometry_collision_mask = 1 | 16
		nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
		nm.filter_baking_aabb = AABB(Vector3(t[0], -10, t[1]), Vector3(t[2], 50, t[3]))
		nm.border_size = 1.2
		nm.agent_height = 2.0
		nm.agent_radius = 0.4
		nr.navigation_mesh = nm
		add_child(nr)
		nav_regions.append(nr)
	nav_pending = nav_regions.size()
	for nr in nav_regions:
		_bake_region(nr)

func _bake_region(nr: NavigationRegion3D) -> void:
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nr.navigation_mesh, src, self)
	NavigationServer3D.bake_from_source_geometry_data_async(nr.navigation_mesh, src, func():
		nr.navigation_mesh = nr.navigation_mesh
		nav_pending -= 1
		if nav_pending <= 0:
			nav_ready = true)

func request_nav_rebake() -> void:
	nav_dirty = true
	nav_dirty_t = 1.0

func _rebake_plot() -> void:
	var r := Layout.plot_rect()
	for nr in nav_regions:
		var a: AABB = (nr as NavigationRegion3D).navigation_mesh.filter_baking_aabb
		if a.intersects(AABB(Vector3(r.position.x - 2, -10, r.position.y - 2), Vector3(r.size.x + 4, 50, r.size.y + 4))):
			nav_pending += 1
			_bake_region(nr)

# ================================================================== zones / music
func zone_at(p: Vector3) -> String:
	if Layout.in_dungeon(p.x, p.z, 0.5) and p.z < -197.0:
		return "dungeon"
	if Vector2(p.x - Layout.CAMP.x, p.z - Layout.CAMP.z).length() < 30.0:
		return "camp"
	if Vector2(p.x, p.z).length() < 55.0 or Layout.plot_rect().grow(12).has_point(Vector2(p.x, p.z)):
		return "village"
	return "forest"

func surface_at(p: Vector3) -> String:
	if zone == "dungeon":
		return "stone"
	for lot in build.lots:
		if lot.contains_xz(p, -0.2) and p.y > lot.origin.y - 0.2:
			return "wood"
	var w := terrain.weights_at(p.x, p.z)
	if w.b > 0.5:
		return "stone"
	return "grass"

func _update_zone(delta: float) -> void:
	var z := zone_at(player.global_position)
	if z != zone:
		zone = z
		if ui:
			var names := {"village": "Hearthvale", "forest": "Wolfwood Road", "camp": "Goblin Camp", "dungeon": "Hollowmere Crypt"}
			ui.show_zone(names.get(z, z))
		if dust_motes:
			dust_motes.emitting = z == "dungeon"
	# combat detection
	var fighting := false
	for o in get_tree().get_nodes_in_group("enemies"):
		var e := o as Actor
		if not e.dead and e.target != null and is_instance_valid(e.target) and e.target.team == Actor.Team.PARTY and e.dist_to(player) < 30.0:
			fighting = true
			break
	if fighting:
		combat_t = 4.0
	else:
		combat_t = max(combat_t - delta, 0.0)
	in_combat = combat_t > 0.0
	var music := ""
	if boss_active and boss and is_instance_valid(boss) and not boss.dead:
		music = "boss"
	elif in_combat:
		music = "battle"
	elif zone == "dungeon":
		music = "dungeon"
	elif zone == "village":
		music = "night" if is_night() else "village"
	elif zone == "camp":
		music = "forest"
	else:
		music = "night" if is_night() else "forest"
	if player.dead:
		music = ""
	Audio.set_music(music)
	var night := is_night()
	var amb := {}
	if zone == "dungeon":
		amb = {"amb_dungeon": 0.8, "amb_drips": 0.5}
	else:
		amb["amb_birds"] = 0.0 if night else (0.55 if zone == "forest" else 0.35)
		amb["amb_crickets"] = 0.6 if night else 0.0
		amb["amb_wind"] = 0.35 if zone == "forest" else 0.15
		var dl := Vector2(player.global_position.x - Layout.LAKE.x, player.global_position.z - Layout.LAKE.z).length()
		amb["amb_river"] = clampf(1.0 - (dl - Layout.LAKE_R) / 25.0, 0.0, 1.0) * 0.5
	Audio.set_ambience(amb)
	# revive downed companions once the fight is over
	if not in_combat and not player.dead:
		for c in companions:
			var a := c as Actor
			if a.dead:
				a.revive(ground_point(player.global_position - Vector3(sin(player.face_yaw), 0, cos(player.face_yaw)) * 2.0))
				a.hp = a.max_hp * 0.35
				Fx.heal(a)

# ================================================================== frame
func _process(delta: float) -> void:
	if player == null:
		return
	_update_daylight(delta)
	_update_zone(delta)
	build.update_cutaway(player.global_position)
	if fireflies:
		fireflies.global_position = player.global_position
	if dust_motes:
		dust_motes.global_position = player.global_position
	if nav_dirty:
		nav_dirty_t -= delta
		if nav_dirty_t <= 0.0 and nav_ready:
			nav_dirty = false
			_rebake_plot()
	if death_t > 0.0:
		death_t -= delta
		if death_t <= 0.0 and ui:
			ui.show_death()
	if plot_outline:
		plot_outline.visible = build.active or player.global_position.distance_to(Layout.PLOT_CENTER) < 30.0

# ================================================================== save state
func get_save_state() -> Dictionary:
	var comp := []
	for c in companions:
		comp.append({"hp": (c as Actor).hp, "mana": (c as Actor).mana})
	return {
		"player": [player.global_position.x, player.global_position.y, player.global_position.z, player.hp, player.mana, player.face_yaw],
		"companions": comp,
		"formation": formation, "behavior": party_behavior,
		"house": build.serialize(),
	}

func apply_save_state(d: Dictionary) -> void:
	var p: Array = d["player"]
	player.global_position = Vector3(p[0], p[1] + 0.1, p[2])
	player.refresh_stats(true)
	player.hp = min(float(p[3]), player.max_hp)
	player.mana = min(float(p[4]), player.max_mana)
	player.face_yaw = float(p[5])
	set_formation(d.get("formation", "wedge"))
	set_behavior(d.get("behavior", "aggressive"))
	var comp: Array = d.get("companions", [])
	for i in min(comp.size(), companions.size()):
		var c := companions[i] as Actor
		c.global_position = ground_point(player.global_position + Vector3(randf_range(-2, 2), 0, 2.5))
		c.hp = clampf(float(comp[i]["hp"]), 1.0, c.max_hp)
		c.mana = float(comp[i]["mana"])
	build.deserialize(d.get("house", []))
	if Game.quest_state("goblins") != "inactive":
		_clear_marker(npcs["elder"])
	_update_daylight(0.0, true)

# ================================================================== demo house (tests + screenshots)
## Builds a furnished 3x2 cottage on the player's plot through the normal placement rules.
## Returns the list of pieces that failed to place (empty = all fine).
func build_demo_house(i0: int = 2, j0: int = 2, free_mats: bool = true) -> Array:
	var fails := []
	var b := build
	var w := 3
	var d := 2
	var steps := []
	for i in w:
		for j in d:
			steps.append(["timber_floor", {"i": i0 + i, "j": j0 + j, "level": 0}])
	for i in w:
		steps.append(["window_wall" if i == 1 else "stone_wall", {"i": i0 + i, "j": j0, "side": 0, "level": 0}])
		steps.append(["door_wall" if i == 1 else "window_wall", {"i": i0 + i, "j": j0 + d, "side": 0, "level": 0}])
	for j in d:
		steps.append(["window_wall" if j == 0 else "wall", {"i": i0, "j": j0 + j, "side": 1, "level": 0}])
		steps.append(["stone_wall", {"i": i0 + w, "j": j0 + j, "side": 1, "level": 0}])
	steps.append(["door", {"i": i0 + 1, "j": j0 + d, "side": 0, "level": 0}])
	for i in w:
		steps.append(["roof", {"i": i0 + i, "j": j0, "level": 0, "rot": 2}])
		steps.append(["roof", {"i": i0 + i, "j": j0 + 1, "level": 0, "rot": 0}])
	for j in d:
		steps.append(["gable", {"i": i0, "j": j0 + j, "side": 1, "level": 0, "rot": 1 if j == 0 else 0}])
		steps.append(["gable", {"i": i0 + w, "j": j0 + j, "side": 1, "level": 0, "rot": 1 if j == 0 else 0}])
	var o: Vector3 = b.player_lot.origin + Vector3(i0 * 4.0, 0, j0 * 4.0)
	var furn := [["bed", Vector3(1.6, 0, 2.3), PI * 0.5], ["fireplace", Vector3(6.0, 0, 0.95), 0.0], ["chest", Vector3(1.2, 0, 6.6), PI * 0.5],
		["table", Vector3(8.4, 0, 4.6), 0.0], ["chair", Vector3(8.4, 0, 3.3), 0.0], ["bench", Vector3(9.8, 0, 1.45), PI * 0.5],
		["rug", Vector3(5.6, 0, 4.0), 0.0], ["lamp", Vector3(3.6, 0, 0.9), 0.0], ["shelf", Vector3(11.1, 0, 5.6), -PI * 0.5]]
	for f in furn:
		steps.append([f[0], {"pos": o + f[1] + Vector3.UP * 0.02, "yaw": f[2]}])
	for st in steps:
		if free_mats:
			Game.add_resources(20, 20)
			Game.add_gold(40)
		if b.place(st[0], st[1]) == null:
			var r: Array = b.check(b.player_lot, st[0], st[1])
			fails.append("%s: %s" % [st[0], r[1]])
	return fails
