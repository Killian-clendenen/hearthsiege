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
var veg: Vegetation
var navs: NavStream
var spawners: Spawners
var forage: Array = []           # ForageNode list (index = save id)
var grid := {}                   # Vector2i(16 m cell) -> Array of interactable nodes (trees, rocks, forage)
var nav_dirty := false
var nav_dirty_t := 0.0
var ox := 0.0                    # offset applied by put()/prop() while building the village prefab
var oz := 0.0
var slow_t := 0.0
var cull_t := 0.0
var exit_portal: Node3D
var camp_gate_yaw := 0.0
var dungeon_cells := {}
var _was_night := false
var shake_amt := 0.0
var crypt_roofs: Array = []
var quest_board: QuestBoard
var hero_glow: OmniLight3D
var combat_light := 0.0      # 0..1, lifts the night when a fight is on around the hero (v0.3.1)
var _combat_scan_t := 0.0
var _combat_near := 0
var cut_active := false        # crypt camera cutaway on (set by the camera rig)
var lantern_t := 0.0
var combat_t := 0.0
var npcs := {}
var respawn_village := Vector3(4, 0, 10)
var fireflies: GPUParticles3D
var dust_motes: GPUParticles3D
var death_t := -1.0
var build_quick := false         # tests: skip heavy decoration


# ================================================================== construction
func build_world(quick: bool = false) -> void:
	build_quick = quick
	Game.world = self
	if not Layout.generated or Layout.seed_value != Game.world_seed:
		Layout.generate(Game.world_seed)
	var rng := RandomNumberGenerator.new()
	rng.seed = Game.world_seed * 31 + 7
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
	for hs in Game.flags.get("homesites", []):
		build.add_homesite_lot(hs)
	_build_village()
	PoiBuilder.build_all(self, rng)
	landmarks = Landmarks.new()
	landmarks.name = "Landmarks"
	landmarks.world = self
	add_child(landmarks)
	var lrng := RandomNumberGenerator.new()
	lrng.seed = Game.world_seed * 41 + 11
	landmarks.build_outdoor(lrng)
	harbor = Harbor.new()
	harbor.name = "Harbor"
	harbor.world = self
	add_child(harbor)
	harbor.build()
	veg = Vegetation.new()
	veg.name = "Vegetation"
	veg.world = self
	veg.quick = quick
	add_child(veg)
	veg.build_static(rng)
	_build_ore_veins()
	PoiBuilder.build_forage(self, rng)
	story = Story.new()
	story.name = "Story"
	story.world = self
	add_child(story)
	story.build()
	act2 = Act2.new()
	act2.name = "Act2"
	act2.world = self
	add_child(act2)
	act2.build()
	act2b = Act2b.new()
	act2b.name = "Act2b"
	act2b.world = self
	add_child(act2b)
	act2b.build()
	_build_ambient_particles()
	navs = NavStream.new()
	navs.name = "NavStream"
	navs.world = self
	add_child(navs)
	_spawn_party()
	spawners = Spawners.new()
	spawners.name = "Spawners"
	spawners.world = self
	add_child(spawners)
	spawners.setup()
	encounters = Encounters.new()
	encounters.name = "Encounters"
	encounters.world = self
	add_child(encounters)
	siege = Siege.new()
	siege.name = "Siege"
	siege.world = self
	build.siege = siege
	add_child(siege)
	tutorial = Tutorial.new()
	tutorial.name = "Tutorial"
	tutorial.world = self
	add_child(tutorial)
	apply_graphics()
	Game.graphics_changed.connect(apply_graphics)
	Game.quest_changed.connect(_on_quest_changed)
	_update_daylight(0.0, true)

# ------------------------------------------------------------------ v0.4: ore veins
var ore_veins: Array = []
var landmarks: Landmarks
var harbor: Harbor
var encounters: Encounters
var siege: Siege   ## v0.15 base defence
var tutorial: Tutorial
var story: Story
var act2: Act2
var act2b: Act2b

## Seeded ore veins: copper, tin and coal close to Hearthvale; iron further out; silver beside the
## bear cave, troll camp and crypt; gem veins far out in the wilds.
func _build_ore_veins() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = Game.world_seed * 977 + 41
	var vc := Vector2(Layout.VILLAGE.x, Layout.VILLAGE.z)
	var plan := []
	for o in ["copper_ore", "tin_ore", "coal", "copper_ore", "tin_ore", "coal"]:
		plan.append([o, vc, 60.0, 130.0])
	for i in 5:
		plan.append(["iron_ore", vc, 130.0, 260.0])
	for o in ["coal", "copper_ore", "tin_ore", "coal"]:
		plan.append([o, vc, 120.0, 300.0])
	for k in ["bearcave", "trolls", "crypt"]:
		var qs := Layout.pois_of(k)
		if not qs.is_empty():
			var q: Dictionary = qs[0]
			plan.append(["silver_ore", Vector2(q["pos"].x, q["pos"].z), float(q["r"]) * 0.75 + 9.0, float(q["r"]) * 0.75 + 30.0])
	for i in 3:
		plan.append(["gems", vc, 200.0, 330.0])
	var id := 0
	for pl in plan:
		var placed := false
		for tries in 60:
			var a := r.randf() * TAU
			var d := r.randf_range(pl[2], pl[3])
			var c: Vector2 = pl[1]
			var x := c.x + cos(a) * d
			var z := c.y + sin(a) * d
			if x < Layout.X_MIN + 30 or x > Layout.X_MAX - 30 or z < Layout.Z_MIN + 30 or z > Layout.Z_MAX - 30:
				continue
			if not clear_spot(x, z, 3.0, 6.0):
				continue
			var on_site := false
			for hs in Game.flags.get("homesites", []):
				if Rect2(float(hs["x"]), float(hs["z"]), float(hs["size"]), float(hs["size"])).grow(Terrain.BLEND + 3.0).has_point(Vector2(x, z)):
					on_site = true
			if on_site:
				continue
			var h := terrain.height_at(x, z)
			if h < Layout.WATER_Y + 0.4 or terrain.normal_at(x, z).y < 0.85:
				continue
			var crowded := false
			for n in grid_near(Vector3(x, h, z), 4.0):
				if (n as Node3D).global_position.distance_to(Vector3(x, h, z)) < 3.5:
					crowded = true
					break
			if crowded:
				continue
			var v := OreVein.new()
			v.setup(pl[0], id, Vector3(x, h - 0.15, z), r.randf() * TAU)
			add_child(v)
			ore_veins.append(v)
			placed = true
			break
		id += 1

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
	x += ox
	z += oz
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
var water_mat: ShaderMaterial

## v0.17 (Dad: "sharpen the graphics to make up the difference"): inside, the nearest torches
## cast real shadows, ambient occlusion is stronger and texture detail is pushed. Outside it's
## back to the normal settings.
var _gfx_t := 0.0
var _indoor_on := false
var _shadow_lights: Array = []
var _lantern: OmniLight3D
func _indoor_gfx(delta: float) -> void:
	_gfx_t -= delta
	if _gfx_t > 0.0:
		return
	_gfx_t = 0.5
	var inside := zone == "dungeon"
	var g := Game.graphics
	if inside != _indoor_on:
		_indoor_on = inside
		env.ssao_intensity = 2.6 if inside else 2.0
		env.ssao_radius = 1.4 if inside else 1.0
		env.ssao_detail = 0.8 if inside else 0.5
		env.ssil_enabled = g >= 2 or (inside and g >= 1)
		var vp := get_viewport()
		if vp:
			vp.texture_mipmap_bias = -0.6 if inside and g >= 1 else 0.0
			vp.anisotropic_filtering_level = Viewport.ANISOTROPY_16X if g >= 1 else Viewport.ANISOTROPY_4X
			if inside and g >= 1:
				vp.msaa_3d = Viewport.MSAA_4X
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if g == 1 else Viewport.SCREEN_SPACE_AA_DISABLED
			else:
				vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][g]
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if g == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
		if not inside:
			for l in _shadow_lights:
				if is_instance_valid(l):
					(l as Light3D).shadow_enabled = false
			_shadow_lights.clear()
	# a soft lantern glow around the hero indoors, so the low camera can read the rock
	if _lantern == null:
		_lantern = OmniLight3D.new()
		_lantern.light_color = Color(1.0, 0.82, 0.6)
		_lantern.light_energy = 0.9
		_lantern.omni_range = 10.0
		_lantern.omni_attenuation = 1.4
		_lantern.position = Vector3(0, 2.4, 0)
		player.add_child(_lantern)
	_lantern.visible = inside
	if not inside or landmarks == null:
		return
	# torch shadows: the nearest few lights in this interior
	var want: int = [0, 3, 6][g]
	var root: Node3D = landmarks.built.get(landmarks.inside) if landmarks.inside != "" else null
	if root == null or not is_instance_valid(root):
		return
	var lights := root.find_children("*", "OmniLight3D", true, false)
	var pp := player.global_position
	lights.sort_custom(func(a, b): return (a as Node3D).global_position.distance_squared_to(pp) < (b as Node3D).global_position.distance_squared_to(pp))
	var now := []
	for i in mini(want, lights.size()):
		var l := lights[i] as OmniLight3D
		if l.global_position.distance_to(pp) > 26.0:
			break
		now.append(l)
		if not l.shadow_enabled:
			l.shadow_enabled = true
			l.shadow_bias = 0.08
			l.shadow_normal_bias = 1.5
			l.shadow_blur = 1.2
	for l in _shadow_lights:
		if is_instance_valid(l) and not now.has(l):
			(l as Light3D).shadow_enabled = false
	_shadow_lights = now
	set_meta("indoor_shadows", now.size())

func apply_graphics() -> void:
	_indoor_on = not (zone == "dungeon")   # v0.17: re-apply the indoor settings next tick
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
		sun.light_energy = 0.8 * mf + float(k[1])   # brighter moon (v0.3: night combat must stay readable)
		sun.light_color = Color(0.55, 0.65, 1.0).lerp(k[2], 1.0 - mf)
		sky_mat.set_shader_parameter("sun_color", Color(0.5, 0.55, 0.7))
	else:
		sun.rotation = Vector3(-elev, azim + PI * 0.5, 0)
		sun.light_energy = float(k[1])
		sun.light_color = k[2]
		sky_mat.set_shader_parameter("sun_color", Color(1.0, 0.85, 0.6))
	sun.light_energy *= 1.0 - dungeon_blend * 0.85
	# moon shadows are softer than sun shadows, so fights under trees stay readable (v0.3)
	sun.shadow_opacity = lerpf(1.0, 0.55, clampf(1.0 - float(k[1]) / 0.4, 0.0, 1.0)) if moon else 1.0
	# the hero carries a faint lantern glow after dark and in the crypt
	if player and is_instance_valid(player):
		if hero_glow == null:
			hero_glow = OmniLight3D.new()
			hero_glow.light_color = Color(1.0, 0.82, 0.6)
			hero_glow.omni_range = 9.0
			hero_glow.omni_attenuation = 1.2
			hero_glow.shadow_enabled = false
			hero_glow.light_specular = 0.05
			hero_glow.position = Vector3(0, 2.6, 0)
			player.add_child(hero_glow)
		var nf2 := clampf((0.55 - float(k[3])) / 0.3, 0.0, 1.0)
		# big night fights: count hostiles close to the hero now and then, and fade a "battle light" in
		_combat_scan_t -= delta
		if _combat_scan_t <= 0.0 or force:
			_combat_scan_t = 0.4
			_combat_near = 0
			for e in get_tree().get_nodes_in_group("enemies"):
				var ea := e as Actor
				if ea and not ea.dead and ea.global_position.distance_to(player.global_position) < 18.0:
					_combat_near += 1
		var want_cl := clampf((_combat_near - 1) / 3.0, 0.0, 1.0) * nf2 * (1.0 - dungeon_blend)
		combat_light = want_cl if force else move_toward(combat_light, want_cl, delta * 0.7)
		hero_glow.light_energy = maxf(nf2 * 0.9, dungeon_blend * 0.7) + combat_light * 1.2
		hero_glow.omni_range = 9.0 + combat_light * 7.0
		hero_glow.visible = hero_glow.light_energy > 0.02
	# ambient: sky light by day; a cool moonlit fill at night; a warm torchlit fill in the crypt
	var nf := clampf((0.55 - float(k[3])) / 0.3, 0.0, 1.0)
	var out_amb := maxf(float(k[3]), 0.34 + 0.36 * nf) + combat_light * 0.22
	env.ambient_light_energy = lerpf(out_amb, 0.95, dungeon_blend)
	env.ambient_light_color = Color(0.3, 0.32, 0.36).lerp(Color(0.42, 0.5, 0.78), nf).lerp(Color(0.62, 0.5, 0.4), dungeon_blend)
	env.ambient_light_sky_contribution = lerpf(lerpf(0.75, 0.35, nf), 0.0, dungeon_blend)
	sky_mat.set_shader_parameter("top_color", k[4])
	sky_mat.set_shader_parameter("horizon_color", k[5])
	sky_mat.set_shader_parameter("ground_color", (k[6] as Color) * 0.5)
	var night_f := clampf(1.0 - float(k[3]) / 0.5, 0.0, 1.0)
	sky_mat.set_shader_parameter("star_amount", night_f)
	sky_mat.set_shader_parameter("cloud_color", (k[5] as Color).lerp(Color(1, 1, 1), 0.4) * (0.35 + 0.65 * float(k[3])))
	var fogc: Color = k[6]
	env.fog_light_color = fogc.lerp(Color(0.05, 0.05, 0.07), dungeon_blend)
	env.fog_density = lerp(0.0022, 0.006, dungeon_blend) + night_f * 0.0015 * (1.0 - combat_light)
	env.volumetric_fog_albedo = fogc.lerp(Color(0.5, 0.45, 0.4), dungeon_blend)
	env.volumetric_fog_density = lerp(0.0025, 0.02, dungeon_blend) * (1.0 - combat_light * 0.6)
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
	# one big water plane at the water line: the lake bowl and the marsh pools dip below it
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(Layout.X_MAX - Layout.X_MIN, Layout.Z_MAX - Layout.Z_MIN)
	pm.subdivide_width = 120
	pm.subdivide_depth = 120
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
	mi.position = Vector3(0, Layout.WATER_Y, 0)
	mi.name = "Water"
	add_child(mi)
	# v0.10: the open sea past the east coast, out to the horizon, over a dark sea bed
	water_mat = m
	var sea := MeshInstance3D.new()
	var spm := PlaneMesh.new()
	spm.size = Vector2(600.0, 1800.0)
	spm.subdivide_width = 30
	spm.subdivide_depth = 90
	sea.mesh = spm
	sea.material_override = m
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sea.position = Vector3(Layout.X_MAX + 300.0, Layout.WATER_Y, 0)
	sea.name = "OpenSea"
	add_child(sea)
	var bed := MeshInstance3D.new()
	var bpm := PlaneMesh.new()
	bpm.size = Vector2(700.0, 1800.0)
	bed.mesh = bpm
	bed.material_override = Assets.flat(Color(0.08, 0.12, 0.13))
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bed.position = Vector3(Layout.X_MAX + 340.0, Layout.WATER_Y - 9.5, 0)
	bed.name = "SeaBed"
	add_child(bed)
	if build_quick:
		return
	# reeds around the lake shore and in the marsh pools
	var xf := []
	for i in 110:
		var a := randf() * TAU
		var r := Layout.LAKE_R + randf_range(-4.0, 1.0)
		var x := Layout.LAKE.x + cos(a) * r
		var z := Layout.LAKE.z + sin(a) * r
		var y := terrain.height_at(x, z)
		if y > Layout.WATER_Y - 0.4 and y < Layout.WATER_Y + 0.8:
			xf.append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * randf_range(0.8, 1.4)), Vector3(x, y - 0.1, z)))
	Assets.scatter(self, "res://assets/nature/grass_tall.glb", xf, false, 90.0)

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
	x += ox
	z += oz
	var hmax := -100.0
	for ix in range(0, w * 4 + 1, 2):
		for iz in range(0, d * 4 + 1, 2):
			hmax = max(hmax, terrain.height_at(x + ix, z + iz))
	return Vector3(x, hmax + 0.35, z)

func _build_village() -> void:
	# the village prefab is authored around (0,0); offset everything to the generated village spot
	ox = Layout.VILLAGE.x
	oz = Layout.VILLAGE.z
	_build_village_prefab()
	ox = 0.0
	oz = 0.0
	_setup_wardens()
	if Game.quest_state("goblins") == "inactive":
		_quest_marker(npcs["elder"])

func _build_village_prefab() -> void:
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
	var wm := prop("hex", "building_windmill_blue", Layout.WINDMILL.x - ox, Layout.WINDMILL.z - oz, 0.6, 9.0)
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
	npcs["elder"] = _npc("Lady Ilse Vey", "human:elder", Vector3(-20, 0, -7.2), PI, ["Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Knife", "Throwable"], 0.0)
	npcs["tobin"] = _npc("Tobin the Trader", "human:trader", Vector3(12, 0, -6.2), PI, ["Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Knife", "Throwable"], 0.0)
	npcs["guard"] = _npc("Guard Aldric", "human:guard", Vector3(4.5, 0, -30), PI * 0.9, ["1H_Sword_Offhand", "Badge_Shield", "Round_Shield", "Spike_Shield", "2H_Sword"], 0.0)
	npcs["villager"] = _npc("Villager Pell", "human:villager", Vector3(-4, 0, 6), 0.4, ["1H_Axe_Offhand", "Barbarian_Round_Shield", "1H_Axe", "2H_Axe", "Barbarian_Hat"], 5.0)
	npcs["elder"].set_meta("talk", "elder")
	npcs["tobin"].set_meta("talk", "tobin")
	npcs["guard"].set_meta("talk", "guard")
	npcs["villager"].set_meta("talk", "villager")
	quest_board = QuestBoard.new()
	quest_board.name = "QuestBoard"
	quest_board.position = Vector3(ox + 6.5, 0, oz + 6.0)
	quest_board.position.y = ground_height(quest_board.position)
	quest_board.rotation.y = atan2(-6.5, -6.0)   # face the well
	add_child(quest_board)
	npcs["hunter"] = _npc("Hunter Wren", "human:hunter", Vector3(-6, 0, -12), 0.3, ["Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Throwable"], 0.0)
	npcs["hunter"].set_meta("talk", "hunter")
	# v0.5: more villagers
	var hide_r := ["Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Knife", "Throwable"]
	var more := [
		["marta", "Marta", "human:marta", Vector3(-12, 0, 2.5), 0.6, 0.0, true],
		["hessa", "Old Hessa", "human:hessa", Vector3(9, 0, 11), -2.4, 0.0, true],
		["hale", "Captain Hale", "human:captain", Vector3(-1.5, 0, -27), PI * 1.1, 0.0, true],
		["oswin", "Farmer Oswin", "human:farmer", Vector3(19, 0, 24), 0.0, 4.0, false],
		["aldo", "Brother Aldo", "human:monk", Vector3(-14, 0, -3), 1.2, 3.0, false],
		["pip", "Pip", "human:child", Vector3(3, 0, 11), 2.0, 7.0, false],
	]
	for m in more:
		var hide: Array = hide_r
		if m[2].ends_with("Knight.glb"):
			hide = ["1H_Sword_Offhand", "Badge_Shield", "Round_Shield", "Spike_Shield", "2H_Sword"]
		elif m[2].ends_with("Barbarian.glb"):
			hide = ["1H_Axe_Offhand", "Barbarian_Round_Shield", "1H_Axe", "2H_Axe", "Mug"]
		elif m[2].ends_with("Mage.glb"):
			hide = ["Spellbook", "Spellbook_open", "1H_Wand", "2H_Staff"]
		var n := _npc(m[1], m[2], m[3], m[4], hide, m[5])
		n.set_meta("talk", m[0])
		npcs[m[0]] = n
		if m[0] == "pip":
			n.scale = Vector3.ONE * 0.62
			n.height = 1.3
		if m[6]:
			var q: String = {"marta": "rescue", "hessa": "locket", "hale": "castle"}[m[0]]
			if Game.quest_state(q) == "inactive":
				_quest_marker(n)
	if Game.flags.get("pell_freed", false):
		spawn_freed_captive()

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
	a.position = ground_point(pos + Vector3(ox, 0, oz))
	add_child(a)
	a.add_to_group("interactable")
	a.add_to_group("npcs")
	return a

## v0.7.1: Guard Aldric and Captain Hale really do hold the line when raiders come
## (Actor._ai_warden). They can be beaten down but never killed.
func _setup_wardens() -> void:
	for k in ["guard", "hale"]:
		if not npcs.has(k):
			continue
		var a: Actor = npcs[k]
		a.set_meta("warden", true)
		a.ai_enabled = true
		a.leash = 0.0
		a.home = a.global_position
		a.max_hp = 320.0
		a.hp = 320.0
		a.armor = 14
		a.dmg_min = 9.0
		a.dmg_max = 15.0
		a.attack_interval = 1.25
		a.set_weapon_model(Assets.model_path("weapons", "sword_1handed"))

## Tamsin, back home beside her mother after the rescue.
func spawn_freed_captive() -> void:
	var t := _npc("Tamsin", "human:tamsin", Layout.VILLAGE + Vector3(-10.5, 0, 4.0) - Vector3(ox, 0, oz), 0.8, ["Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Knife", "Throwable"], 2.0)
	t.set_meta("talk", "tamsin")
	npcs["tamsin"] = t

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

# ------------------------------------------------------------------ placement helpers
## True when (x, z) is free of roads, buildings, points of interest, water and the crypt.
func clear_spot(x: float, z: float, margin: float = 2.0, road_margin: float = 6.0) -> bool:
	if Layout.road_dist(x, z) < road_margin:
		return false
	var p := Vector2(x, z)
	if p.distance_to(Vector2(Layout.VILLAGE.x, Layout.VILLAGE.z)) < 42.0 + margin:
		return false
	if Layout.plot_rect().grow(8.0 + margin).has_point(p):
		return false
	if p.distance_to(Vector2(Layout.PORT.x, Layout.PORT.z)) < 44.0 + margin:
		return false
	for q in Layout.pois:
		var k: String = q["kind"]
		if k == "deer" or k == "birds":
			continue
		var r: float = q["r"] * (0.75 if k != "lake" else 1.0)
		if p.distance_to(Vector2(q["pos"].x, q["pos"].z)) < r + margin:
			return false
	if Layout.dungeon_dist(x, z) < 7.0 + margin:
		return false
	if Layout.cl(Vector3(x, 0, z)).y > 0.0 and Layout.cl(Vector3(x, 0, z)).y < 14.0 and abs(Layout.cl(Vector3(x, 0, z)).x) < 9.0:
		return false
	return true

## Spatial index of trees, rocks and forage so "nearest interactable" stays cheap on a big map.
func grid_add(n: Node3D) -> void:
	var c := Vector2i(int(floor(n.global_position.x / 16.0)), int(floor(n.global_position.z / 16.0)))
	n.set_meta("gcell", c)
	if not grid.has(c):
		grid[c] = []
	grid[c].append(n)

func grid_remove(n: Node3D) -> void:
	if not n.has_meta("gcell"):
		return
	var c: Vector2i = n.get_meta("gcell")
	if grid.has(c):
		grid[c].erase(n)

func grid_near(p: Vector3, r: float) -> Array:
	var out := []
	var c0 := Vector2i(int(floor((p.x - r) / 16.0)), int(floor((p.z - r) / 16.0)))
	var c1 := Vector2i(int(floor((p.x + r) / 16.0)), int(floor((p.z + r) / 16.0)))
	for cx in range(c0.x, c1.x + 1):
		for cz in range(c0.y, c1.y + 1):
			for n in grid.get(Vector2i(cx, cz), []):
				if is_instance_valid(n):
					out.append(n)
	return out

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
func pos_of_loot(a: Actor) -> Vector3:
	return a.get_meta("loot_at") if a.has_meta("loot_at") else a.global_position

func make_enemy(type: String, pos: Vector3, group: String, dormant: bool = false, yaw: float = 0.0, terr := Vector3.INF, terr_r := 30.0) -> Actor:
	var a := Actor.new()
	a.group_id = group
	a.dormant = dormant
	a.rotation.y = yaw
	Creatures.configure(a, type)
	if terr != Vector3.INF:
		a.territory = terr
		a.territory_r = terr_r
	# position BEFORE entering the tree so the actor's home is where it spawned
	# (v0.1 set it afterwards, so every creature's home was the village square)
	a.position = ground_point(pos) + Vector3.UP * 0.05
	add_child(a)
	if group != "net":
		Families.vary(a)            # v0.13.1: no two wolves quite alike
		Families.maybe_elite(a, group)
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

func _spawn_party() -> void:
	player = Hero.new()
	player.name = "Hero"
	add_child(player)
	player.setup()
	player.global_position = ground_point(Layout.PLAYER_START)
	player.face_yaw = PI
	respawn_village = ground_point(Layout.VILLAGE + Vector3(4, 0, 10))
	if Game.respawn_point == Vector3.ZERO:
		Game.respawn_point = respawn_village
	var bryn := Actor.new()
	bryn.kind = "companion"
	bryn.team = Actor.Team.PARTY
	bryn.display_name = "Bryn"
	bryn.setup_model("human:bryn", 0.8, ["1H_Axe_Offhand", "Barbarian_Round_Shield", "1H_Axe", "2H_Axe", "Mug"])
	bryn.set_weapon_model(Assets.model_path("weapons", "axe_1handed"))
	bryn.set_offhand_model(Assets.model_path("weapons", "shield_round_color"))
	bryn.max_hp = 170; bryn.hp = 170; bryn.armor = 9; bryn.dmg_min = 7; bryn.dmg_max = 12; bryn.attack_interval = 1.3
	bryn.run_speed = 6.2; bryn.walk_speed = 3.2; bryn.slot_index = 0; bryn.hp_regen = 1.0
	var elara := Actor.new()
	elara.kind = "companion"
	elara.team = Actor.Team.PARTY
	elara.display_name = "Elara"
	elara.setup_model("human:elara", 0.8, ["Spellbook", "Spellbook_open", "1H_Wand", "2H_Staff"])
	elara.set_weapon_model(Assets.model_path("weapons", "staff"))
	elara.max_hp = 100; elara.hp = 100; elara.armor = 3; elara.dmg_min = 6; elara.dmg_max = 10; elara.attack_interval = 1.5
	elara.attack_kind = "magic"; elara.projectile = "spark"; elara.attack_range = 13.0
	elara.max_mana = 140; elara.mana = 140; elara.mana_regen = 3.0; elara.run_speed = 6.2; elara.walk_speed = 3.2; elara.slot_index = 1
	elara.spell_cd = {"heal": 0.0, "fireball": 2.0}
	elara.hp_regen = 0.8
	bryn.set_meta("def_kind", "melee"); bryn.set_meta("def_proj", ""); bryn.set_meta("def_range", bryn.attack_range)
	bryn.set_meta("def_weapon", Assets.model_path("weapons", "axe_1handed")); bryn.set_meta("def_offhand", Assets.model_path("weapons", "shield_round_color"))
	bryn.set_meta("base_armor", 9.0)
	elara.set_meta("def_kind", "magic"); elara.set_meta("def_proj", "spark"); elara.set_meta("def_range", 13.0)
	elara.set_meta("def_weapon", Assets.model_path("weapons", "staff")); elara.set_meta("def_offhand", "")
	elara.set_meta("base_armor", 3.0)
	for c in [bryn, elara]:
		c.leader = player
		c.behavior = party_behavior
		add_child(c)
		c.global_position = ground_point(Layout.PLAYER_START + Vector3(randf_range(-3, 3), 0, 3))
		companions.append(c)
	_scale_companions()
	Game.stats_changed.connect(_scale_companions)
	_spawn_recruits()

## v0.13 (A Tale of Vael): two more companions wait in Hearthvale until you ask them along.
## They join the party list (and the save) only once recruited ("joined_<name>" flag).
const RECRUITS := {
	"Garran": {"title": "Garran Tull", "off": Vector3(8.0, 0, -26.5), "yaw": PI * 1.05},
	"Snikket": {"title": "Snikket", "off": Vector3(15.5, 0, -3.8), "yaw": PI * 0.8},
	# v0.16: two more who'll take your coin
	"Kestra": {"title": "Kestra Vane", "off": Vector3(-4.0, 0, -24.0), "yaw": PI * 0.9, "cost": 150},
	"Wynn": {"title": "Wynn of the Green", "off": Vector3(11.8, 0, 8.6), "yaw": -2.0, "cost": 200},
}
var recruits := {}   # name -> Actor, while still waiting in the village

func _spawn_recruits() -> void:
	for n in RECRUITS:
		var a := Actor.new()
		a.kind = "companion"
		a.team = Actor.Team.PARTY
		a.display_name = n
		if n == "Garran":
			a.setup_model("human:scout", 0.8, ["Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Knife", "Throwable"])
			a.set_weapon_model(Assets.model_path("weapons", "crossbow_1handed"))
			a.attack_kind = "ranged"; a.projectile = "bolt"; a.attack_range = 15.0; a.attack_interval = 1.7
			a.max_hp = 120; a.hp = 120; a.armor = 5; a.dmg_min = 7; a.dmg_max = 12
			a.set_meta("def_kind", "ranged"); a.set_meta("def_proj", "bolt"); a.set_meta("def_range", 15.0)
			a.set_meta("def_weapon", Assets.model_path("weapons", "crossbow_1handed")); a.set_meta("def_offhand", "")
			a.set_meta("base_armor", 5.0)
			a.slot_index = 2
		elif n == "Kestra":
			# a Legion shield-sergeant turned sellsword: sword and board, the toughest of the lot
			a.setup_model("human:kestra", 0.8, ["Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Knife", "Throwable"])
			a.set_weapon_model(Assets.model_path("weapons", "sword_1handed"))
			a.set_offhand_model(Assets.model_path("weapons", "shield_round_color"))
			a.max_hp = 190; a.hp = 190; a.armor = 11; a.dmg_min = 8; a.dmg_max = 13; a.attack_interval = 1.2
			a.set_meta("def_kind", "melee"); a.set_meta("def_proj", ""); a.set_meta("def_range", a.attack_range)
			a.set_meta("def_weapon", Assets.model_path("weapons", "sword_1handed")); a.set_meta("def_offhand", Assets.model_path("weapons", "shield_round_color"))
			a.set_meta("base_armor", 11.0)
			a.slot_index = 4
		elif n == "Wynn":
			# a hedge-druid Old Hessa taught: thorn bolts and mending
			a.setup_model("human:wynn", 0.8, ["Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Knife", "Throwable"])
			a.set_weapon_model(Assets.model_path("weapons", "staff"))
			a.attack_kind = "magic"; a.projectile = "spark"; a.attack_range = 12.0; a.attack_interval = 1.6
			a.max_hp = 105; a.hp = 105; a.armor = 3; a.dmg_min = 6; a.dmg_max = 10
			a.max_mana = 120; a.mana = 120; a.mana_regen = 3.0
			a.spell_cd = {"heal": 0.0}
			a.set_meta("def_kind", "magic"); a.set_meta("def_proj", "spark"); a.set_meta("def_range", 12.0)
			a.set_meta("def_weapon", Assets.model_path("weapons", "staff")); a.set_meta("def_offhand", "")
			a.set_meta("base_armor", 3.0)
			a.slot_index = 5
		else:
			a.setup_model("ual:goblin", 0.7)
			a.set_weapon_model(Assets.model_path("weapons", "dagger"))
			a.height = 1.6
			a.radius = 0.45
			a.max_hp = 95; a.hp = 95; a.armor = 4; a.dmg_min = 6; a.dmg_max = 10; a.attack_interval = 0.9; a.attack_range = 1.6
			a.set_meta("def_kind", "melee"); a.set_meta("def_proj", ""); a.set_meta("def_range", 1.6)
			a.set_meta("def_weapon", Assets.model_path("weapons", "dagger")); a.set_meta("def_offhand", "")
			a.set_meta("base_armor", 4.0)
			a.slot_index = 3
		a.run_speed = 6.2; a.walk_speed = 3.2; a.hp_regen = 0.9
		a.leader = player
		a.behavior = party_behavior
		add_child(a)
		recruits[n] = a
		var r: Dictionary = RECRUITS[n]
		set_waiting(a, ground_point(Layout.VILLAGE + r["off"]), r["yaw"])

## Puts recruited companions in the party (after loading a save / starting a new game).
func sync_recruits() -> void:
	for n in RECRUITS:
		var a: Actor = recruits.get(n)
		if a == null or not is_instance_valid(a):
			continue
		var joined: bool = Game.flags.get("joined_" + n, false)
		if joined and not companions.has(a):
			a.waiting = false
			_clear_marker(a)
			if a.is_in_group("interactable"):
				a.remove_from_group("interactable")
			companions.append(a)
			a.place_at(ground_point(player.global_position + Vector3(randf_range(-2, 2), 0, 2.5)) + Vector3.UP * 0.1)
		elif not joined and companions.has(a):
			companions.erase(a)
			var r: Dictionary = RECRUITS[n]
			if a.dead:
				a.revive(ground_point(Layout.VILLAGE + r["off"]))
			set_waiting(a, ground_point(Layout.VILLAGE + r["off"]), r["yaw"])
		Party.apply(a)
	companions.sort_custom(func(x, y): return (x as Actor).slot_index < (y as Actor).slot_index)
	_scale_companions()
	party_changed.emit()

## Co-op clients don't run companions: the waiting recruits go too.
func drop_recruits() -> void:
	for n in recruits:
		var a: Actor = recruits[n]
		if is_instance_valid(a) and not companions.has(a):
			a.queue_free()
	recruits.clear()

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
		elif a.display_name == "Garran":
			a.max_hp = 120 + lvl * 16
			a.dmg_min = 7 + lvl * 1.5
			a.dmg_max = 12 + lvl * 2.1
		elif a.display_name == "Snikket":
			a.max_hp = 95 + lvl * 15
			a.dmg_min = 6 + lvl * 1.5
			a.dmg_max = 10 + lvl * 2.0
		else:
			a.max_hp = 100 + lvl * 14
			a.dmg_min = 6 + lvl * 1.5
			a.dmg_max = 10 + lvl * 2.0
		a.set_meta("base_dmg_min", a.dmg_min)
		a.set_meta("base_dmg_max", a.dmg_max)
		Party.apply(a)
		if not a.dead:
			a.hp = a.max_hp * frac

func set_formation(f: String) -> void:
	formation = f
	party_changed.emit()

func set_behavior(b: String) -> void:
	party_behavior = b
	for c in companions:
		Party.data((c as Actor).display_name)["stance"] = b
		Party.apply(c as Actor)
		(c as Actor).behavior = b
		if b == "passive":
			(c as Actor).target = null
	party_changed.emit()

func formation_slot(i: int) -> Vector3:
	var f := Vector3(sin(player.face_yaw), 0, cos(player.face_yaw))
	var r := Vector3(f.z, 0, -f.x)
	var off := Vector3.ZERO
	var side := -1.0 if i % 2 == 0 else 1.0
	var row := float(i / 2)
	match formation:
		"wedge":
			off = r * side * (2.3 + row * 2.0) - f * (2.4 + row * 2.2)
		"line":
			off = r * side * (2.6 + row * 2.6) - f * 0.3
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

## Where a drop should land so the party can walk to it: the nearest point on the navmesh
## (the walkable ground), not the top of a rock, den or wall it happened to fall on.
func reachable_point(pos: Vector3) -> Vector3:
	var gp := ground_point(pos)
	if Layout.in_dungeon(pos.x, pos.z, 0.5) or Layout.in_interior(pos):
		return gp
	var th := terrain.height_at(pos.x, pos.z) if terrain else gp.y
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) > 0:
		var q := NavigationServer3D.map_get_closest_point(map, Vector3(pos.x, minf(gp.y, th + 0.5), pos.z))
		if q != Vector3.ZERO and Vector2(q.x - pos.x, q.z - pos.z).length() < 8.0 and absf(q.y - th) < 1.5:
			return ground_point(q + Vector3.UP * 0.3)
	if gp.y > th + 1.0 and th > Layout.WATER_Y - 0.2:
		# landed on top of something tall: drop it beside, on the ground (not off a pier into the sea)
		return Vector3(pos.x, th, pos.z)
	return gp

func drop_item(pos: Vector3, it: Dictionary) -> LootDrop:
	var l := LootDrop.new()
	l.setup(it, 0)
	add_child(l)
	l.global_position = reachable_point(pos)
	if int(it.get("rarity", 0)) >= 2:
		Audio.play_at("item_gem_01", pos, -2.0)
	return l

func drop_gold(pos: Vector3, n: int) -> void:
	if n <= 0:
		return
	var l := LootDrop.new()
	l.setup({}, n)
	add_child(l)
	l.global_position = reachable_point(pos)

# ================================================================== events
## Quest board window: every bounty with its state; accept the ones that are free.
func open_quest_board() -> void:
	if ui == null:
		return
	var rows := []
	for q in Game.BOUNTIES:
		var d: Dictionary = Game.QUEST_DEFS[q]
		var st := Game.quest_state(q)
		var rw: Dictionary = d["reward"]
		var o: Array = d["objectives"][0]
		var radiant: bool = d.get("radiant", false)
		if radiant:
			# v0.19.2: a radiant contract shows the one it's running, or the fresh offer on the board
			var ro: Dictionary = Game.quests[q]["r"] if st == "active" else Game.radiant_offer(q)
			o = [ro["key"], ro["text"], int(ro["n"])]
			rw = {"gold": int(ro["gold"]), "xp": int(ro["xp"])}
		var row := {"title": d["title"] + (" (radiant)" if radiant else ""), "objective": ("%s" % o[1]) if radiant else ("%s: %d" % [o[1], int(o[2])]),
			"reward": "Reward: %d gold, %d XP" % [int(rw["gold"]), int(rw["xp"])], "status": "", "take": null}
		if radiant and not Game.radiant_open(q):
			row["status"] = "Opens once Warden Corwin is free"
			rows.append(row)
			continue
		if st == "active":
			row["status"] = "In progress: %d / %d" % [mini(Game.quest_progress(q, o[0]), int(o[2])), int(o[2])]
		else:
			var qq: String = q
			row["take"] = func():
				Game.accept_bounty(qq)
				open_quest_board()
			if Game.bounty_times(q) > 0:
				row["status"] = "Completed %d time(s)" % Game.bounty_times(q)
		rows.append(row)
	ui.open_board(rows)

## Quest-board bounty counters for a death (any kill counts, the party is the only one fighting).
func _bounty_kill(a: Actor) -> void:
	var t := a.enemy_type
	if t == "wolf":
		Game.bounty_event("wolf")
	elif t.begins_with("goblin") or t == "chieftain":
		Game.bounty_event("goblin")
	elif t == "deer" or t == "stag":
		Game.bounty_event("deer")
	elif t == "troll":
		Game.bounty_event("troll")
	if (t.begins_with("skeleton") or t == "boss") and Layout.in_dungeon(a.global_position.x, a.global_position.z, 0.5):
		Game.bounty_event("undead")
	Game.radiant_event(Game.radiant_group(t))

func on_actor_died(a: Actor, killer: Actor) -> void:
	if spawners and a.spawner_id != "":
		spawners.on_death(a)
	_bounty_kill(a)
	if a.kind == "animal":
		Game.flags["hunted"] = int(Game.flags.get("hunted", 0)) + 1
		if killer == player or (killer != null and killer.team == Actor.Team.PARTY):
			Game.add_skill_xp(Game.weapon_skill(), a.xp_value * 0.5)
		_drop_materials(a)
		return
	if a.kind == "enemy":
		Game.kills += 1
		Families.on_death(a)
		if a.enemy_type.begins_with("skeleton") or a.enemy_type == "boss":
			Fx.dust(a.global_position + Vector3.UP * 0.3, 10, Color(0.8, 0.78, 0.7))
		if a.has_meta("elite"):
			drop_item(pos_of_loot(a) + Vector3(0.8, 0, -0.6), Game.roll_loot(a.loot_level + 1, 0.8))
			Game.notify.emit("%s has fallen!" % a.display_name, Color(1.0, 0.82, 0.35))
		# skill XP for the kill goes to whatever the hero is using
		if killer == player:
			Game.add_skill_xp(Game.weapon_skill(), a.xp_value * 0.5)
		elif killer != null and killer.team == Actor.Team.PARTY:
			# v0.7.1: companions land many killing blows; the hero still learns from the fight
			Game.add_skill_xp(Game.weapon_skill(), a.xp_value * 0.35)
		# loot
		# v0.10: a creature out in the water drops its spoils where the party can reach them
		var pos: Vector3 = a.get_meta("loot_at") if a.has_meta("loot_at") else a.global_position
		drop_gold(pos + Vector3(randf_range(-0.8, 0.8), 0, randf_range(-0.8, 0.8)), randi_range(a.gold_drop.x, a.gold_drop.y))
		var chance := 0.3 + a.loot_boost
		if a.enemy_type == "wolf":
			chance = 0.18
		if randf() < chance:
			drop_item(pos + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)), Game.roll_loot(a.loot_level, a.loot_boost))
		if randf() < 0.18:
			drop_item(pos + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)), Game.make_item("potion_health" if randf() < 0.6 else "potion_mana", 0))
		_drop_materials(a)
		if a.enemy_type == "werewolf":
			Game.flags["werewolf_kills"] = int(Game.flags.get("werewolf_kills", 0)) + 1
		if a.enemy_type == "chieftain":
			drop_item(pos + Vector3(1.2, 0, 0), Game.roll_loot(3, 1.0))
		if a.is_boss:
			drop_item(pos + Vector3(0, 0, 2.0), Game.make_legendary(["axe", "staff", "bow"][randi() % 3]))
			drop_item(pos + Vector3(1.5, 0, 1.0), Game.roll_loot(5, 1.0))
		if harbor:
			harbor.on_actor_died(a)
		if story:
			story.on_actor_died(a)
		if act2:
			act2.on_actor_died(a)
		if act2b:
			act2b.on_actor_died(a)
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
		if a.enemy_type == "bandit_lord":
			Game.flags["bandit_lord_dead"] = true
			Game.set_progress("castle", "bandit_lord", 1)
			boss_active = false
			Game.notify.emit("Varn the Bandit Lord is dead! Fort Varn is free.", Color(1.0, 0.8, 0.3))
		elif a.enemy_type == "dark_elf_archmage":
			boss_active = false
			Game.flags["archmage_dead"] = true
			Game.set_progress("underhalls", "archmage", 1)
			Game.notify.emit("Malyth the Seck-Touched is destroyed! The Underhalls fall quiet... for now.", Color(0.85, 0.7, 1.0))
			shake(0.6)
		elif a.enemy_type == "broodmother":
			boss_active = false
			Game.flags["broodmother_dead"] = true
			Game.set_progress("broodmother", "broodmother", 1)
			Game.notify.emit("The Broodmother is dead! No more spiders in the vale.", Color(1.0, 0.8, 0.3))
			shake(0.6)
		elif a.enemy_type in ["giant", "dragon"]:
			boss_active = false
			Game.flags[a.enemy_type + "_kills"] = int(Game.flags.get(a.enemy_type + "_kills", 0)) + 1
			Game.notify.emit("%s is slain!" % a.display_name, Color(1.0, 0.8, 0.3))
			shake(0.6)
		if a.is_boss and a.enemy_type == "boss":
			Game.flags["boss_dead"] = true
			boss_active = false
			Game.set_progress("warden", "warden", 1)
			Game.notify.emit("The Bone Warden has fallen!", Color(1.0, 0.8, 0.3))
			shake(0.8)
			get_tree().create_timer(2.5).timeout.connect(func(): PoiBuilder.open_exit_portal(true))
		elif a.is_boss:
			boss_active = false
	elif a.kind == "companion":
		Game.notify.emit("%s has fallen! They will recover after the fight." % a.display_name, Color(1, 0.45, 0.35))

## Meat, leather, bone and feathers from hunted animals and slain monsters.
func _drop_materials(a: Actor) -> void:
	for d in Creatures.roll_drops(a.enemy_type):
		var off := Vector3(randf_range(-1.0, 1.0), 0, randf_range(-1.0, 1.0))
		var at: Vector3 = a.get_meta("loot_at") if a.has_meta("loot_at") else a.global_position
		drop_item(at + off, Game.make_item(d[0], 0, d[1]))

func on_boss_engaged(b: Actor) -> void:
	boss_active = true
	if ui:
		ui.show_boss(b)

func boss_summon(b: Actor, n: int) -> void:
	if b.enemy_type != "boss":
		# v0.5 bosses: the bandit lord calls his men, the giant stamps, the dragon breathes fire
		match b.enemy_type:
			"bandit_lord":
				for i in 2:
					var e2 := make_enemy("bandit", b.global_position + Vector3(cos(i * PI) * 4.0, 0, sin(i * PI) * 4.0), b.group_id, false)
					e2.target = player
					e2.ai_state = "chase"
				Game.notify.emit("\"To me, lads!\"", Color(1.0, 0.6, 0.4))
			"dark_elf_archmage":
				# a ring of shadow bursts around the hero, and two blades step out of the dark
				for i in 3:
					var sp := player.global_position + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
					Fx.burst(sp + Vector3.UP * 0.5, Color(0.6, 0.25, 1.0), 30, 4.0, 0.25, 0.8, 1.0)
					for o in get_tree().get_nodes_in_group("party"):
						var pa2 := o as Actor
						if not pa2.dead and pa2.flat_dist(sp) < 2.8:
							pa2.take_damage(randf_range(b.dmg_min, b.dmg_max) * 0.5, b, "magic")
				for i in 2:
					var e3 := make_enemy("dark_elf", b.global_position + Vector3(cos(i * PI) * 4.0, 0, sin(i * PI) * 4.0), b.group_id, false)
					e3.target = player
					e3.ai_state = "chase"
				Game.notify.emit("\"Shadows, rise!\"", Color(0.8, 0.6, 1.0))
			"broodmother":
				for i in 2:
					var e4 := make_enemy("giant_spider", b.global_position + Vector3(cos(i * PI + 0.7) * 4.0, 0, sin(i * PI + 0.7) * 4.0), b.group_id, false)
					e4.target = player
					e4.ai_state = "chase"
				Game.notify.emit("Spiders pour out of the egg sacs!", Color(0.9, 0.85, 0.7))
			"dragon":
				for i in 3:
					var fp := player.global_position + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
					Fx.fire_explosion(fp, 3.0)
					for o in get_tree().get_nodes_in_group("party"):
						var pa := o as Actor
						if not pa.dead and pa.flat_dist(fp) < 3.0:
							pa.take_damage(randf_range(b.dmg_min, b.dmg_max) * 0.6, b, "fire")
			"pirate_captain":
				for i in 2:
					var e5 := make_enemy("pirate" if i == 0 else "pirate_gunner", b.global_position + Vector3(cos(i * PI + 0.4) * 4.5, 0, sin(i * PI + 0.4) * 4.5), b.group_id, false)
					e5.target = player
					e5.ai_state = "chase"
				Game.notify.emit("\"All hands! Cut them down!\"", Color(1.0, 0.6, 0.4))
			"giant_squid":
				if harbor:
					harbor.squid_special(b, n)
			_:
				shake(0.6)
		return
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
		if (c as Actor).waiting or ((c as Actor).garrison and not (c as Actor).dead):
			continue
		if (c as Actor).garrison:
			(c as Actor).revive((c as Actor).home + Vector3.UP * 0.15)
			continue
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
func _res_data(r: ResourceNode) -> Dictionary:
	return veg.trees[r.index] if r.kind == "tree" else veg.rocks[r.index]

func _set_inst(data: Dictionary, x: Transform3D) -> void:
	for pair in data["mm"]:
		(pair[0] as MultiMeshInstance3D).multimesh.set_instance_transform(data["mm_i"], x * (pair[1] as Transform3D))

func wiggle_resource(r: ResourceNode) -> void:
	var data := _res_data(r)
	var base := Transform3D(Basis(Vector3.UP, data["yaw"]).scaled(Vector3.ONE * data["scale"]), data["pos"])
	var tilt := Transform3D(Basis(Vector3(1, 0, 0.3).normalized(), 0.05), Vector3.ZERO)
	_set_inst(data, base * tilt)
	get_tree().create_timer(0.12).timeout.connect(func():
		if data["alive"]:
			_set_inst(data, base))

func harvest(r: ResourceNode) -> void:
	var is_tree := r.kind == "tree"
	var data := _res_data(r)
	data["alive"] = false
	var key := "harvested_trees" if is_tree else "harvested_rocks"
	if not Game.flags.has(key):
		Game.flags[key] = []
	Game.flags[key].append(r.index)
	r.queue_free()
	var gone := Transform3D(Basis().scaled(Vector3.ZERO), data["pos"])
	if is_tree:
		Audio.play_at("creak1", data["pos"], 2.0)
		var away: Vector3 = (data["pos"] - player.global_position)
		away.y = 0
		away = away.normalized() if away.length() > 0.1 else Vector3.FORWARD
		var axis := Vector3.UP.cross(away).normalized()
		var base := Transform3D(Basis(Vector3.UP, data["yaw"]).scaled(Vector3.ONE * data["scale"]), data["pos"])
		var piv := Transform3D(Basis(), data["pos"])
		var tw := create_tween()
		tw.tween_method(func(f: float):
			var t := Transform3D(Basis(axis, f * f * PI * 0.48), Vector3.ZERO)
			_set_inst(data, piv * t * piv.affine_inverse() * base), 0.0, 1.0, 1.3)
		tw.tween_callback(func():
			Fx.dust(data["pos"] + away * 4.0, 18)
			Audio.play_at("chop", data["pos"] + away * 4.0, 2.0))
		tw.tween_method(func(f: float):
			var t := Transform3D(Basis(axis, PI * 0.48), Vector3.ZERO)
			var sink := Transform3D(Basis(), Vector3.DOWN * f * 2.5)
			_set_inst(data, gone if f >= 0.99 else piv * sink * t * piv.affine_inverse() * base), 0.0, 1.0, 2.0).set_delay(1.5)
	else:
		Fx.dust(data["pos"] + Vector3.UP, 20, Color(0.55, 0.55, 0.55))
		_set_inst(data, gone)

# ================================================================== home interactions
func enemies_near(p: Vector3, r: float) -> bool:
	for o in get_tree().get_nodes_in_group("enemies"):
		var e := o as Actor
		if not e.dead and e.ai_state != "dormant" and e.global_position.distance_to(p) < r:
			return true
	return false

func sleep_in_bed(bed: BuildPiece) -> void:
	if not bed.lot.editable:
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
				(c as Actor).revive((c as Actor).home + Vector3.UP * 0.15 if (c as Actor).garrison else ground_point(player.global_position + Vector3(1.5, 0, 1.5)))
			(c as Actor).hp = (c as Actor).max_hp
		_update_daylight(0.0, true)
		Game.set_progress("hearth", "sleep", 1)
		if night and story:
			story.dream()
		Game.notify.emit("%s Your bed is now your respawn point." % ("You sleep until morning." if night else "You rest a while."), Color(0.9, 0.85, 0.6))
		if not Game.test_mode:
			Game.save_game()
	if Game.test_mode or ui == null:
		finish.call()
	else:
		get_tree().create_timer(1.2).timeout.connect(finish)

func open_chest(c: BuildPiece) -> void:
	if not c.lot.editable:
		Game.notify.emit("That chest isn't yours.", Color(1, 0.6, 0.4))
		return
	Audio.play_at("creak1", c.global_position, -2.0)
	if ui:
		ui.open_chest(c)

func open_crafting(b: BuildPiece) -> void:
	if ui:
		ui.open_crafting(b)

func open_cooking(f: BuildPiece) -> void:
	if ui:
		ui.open_cooking(f)

## Moves the hero and companions to `p` (portal, unstuck).
## A spot beside `p` for the i-th companion that is not in the water (piers and jetties are narrow).
func _dry_spot_near(p: Vector3, i: int) -> Vector3:
	var offs := [Vector3(-1.5, 0, 2.0), Vector3(1.5, 0, 2.0), Vector3(-1.5, 0, -2.0), Vector3(1.5, 0, -2.0),
		Vector3(-1.2, 0, 0), Vector3(1.2, 0, 0), Vector3(0, 0, 1.2), Vector3(0, 0, -1.2)]
	var tried := 0
	var k := i * 2
	while tried < offs.size():
		var g := ground_point(p + (offs[k % offs.size()] as Vector3))
		if g.y > Layout.WATER_Y + 0.25 or p.x > 1000.0:
			return g
		k += 1
		tried += 1
	return p

func teleport_party(p: Vector3) -> void:
	player.velocity = Vector3.ZERO
	player.place_at(p)
	player.stop()
	var i := 0
	for c in companions:
		var a := c as Actor
		if a.waiting:
			continue
		a.place_at(_dry_spot_near(p, i) + Vector3.UP * 0.1)
		a.velocity = Vector3.ZERO
		i += 1
	navs.update(p)
	veg.stream(p, 999, true)
	_update_zone(0.0)
	Fx.burst(p + Vector3.UP, Color(0.6, 0.8, 1.0), 30, 3.0, 0.25, 0.8, -1.0)

## Pause-menu escape hatch: out of the crypt to its entrance, otherwise to the nearest road
## (or the village if the road is far).
func unstuck() -> Vector3:
	var pp := player.global_position
	var dest: Vector3
	if landmarks and Layout.in_interior(pp) and landmarks.inside != "":
		dest = landmarks.spawn_point(landmarks.inside) + Vector3.UP * 0.3
		teleport_party(dest)
		return dest
	if zone == "dungeon" or Layout.in_dungeon(pp.x, pp.z, 0.5):
		dest = Layout.crypt_outside()
	else:
		var best := Vector2.INF
		var bd := 1e9
		var p2 := Vector2(pp.x, pp.z)
		for rd in Layout.roads:
			for pt in (rd["pts"] as PackedVector2Array):
				var d := pt.distance_to(p2)
				if d < bd and d > 3.0:
					bd = d
					best = pt
		dest = Vector3(best.x, 0, best.y) if bd < 80.0 else respawn_village
	dest = ground_point(dest) + Vector3.UP * 0.3
	teleport_party(dest)
	Game.notify.emit("You find your footing again.", Color(0.85, 0.9, 1.0))
	return dest

# ================================================================== npcs / dialogue
func talk(npc: Actor) -> void:
	npc.face_towards(player.global_position, true)
	npc.play("talk", 0.2, 1.0, true)
	if ui == null:
		return
	var who: String = npc.get_meta("talk", "")
	if harbor and harbor.talks(who):
		harbor.talk(npc, who)
		return
	match who:
		"elder":
			_talk_elder(npc)
		"tobin":
			if Game.can_turn_in("ledger"):
				_turn_in_dialog(npc, "ledger", "My ledger, safe and sound! Business as usual, friend.")
				return
			ui.open_dialog(npc.display_name, "Welcome, welcome! Potions, timber, stone, a blade or two - Tobin has it all. And I'll buy whatever you drag back from the woods.", [["Show me your wares", func(): ui.open_shop()],
				["You look worried, Tobin.", func(): _quest_line(npc, "ledger", "My ledger! Every debt in Hearthvale, written in my own hand. I left it in the cellar of the old farmstead %s when goblins ran me off. The cellar's hidden behind the pantry wall - knock on the cracked boards." % direction_to("lm_farmstead"),
					"The Abandoned Farmstead is %s. Cellar's behind the pantry wall." % direction_to("lm_farmstead"), "My ledger, safe and sound! Business as usual, friend.", "I'll fetch it.")],
				["Goodbye", func(): ui.close_dialog()]])
		"guard":
			ui.open_dialog(npc.display_name, "Nothing hostile gets past these walls. Out there it's another story: wolves in the deep woods, a bear cave %s, trolls %s - and %s, Moonfell Hollow. Don't go there after dark. The Hollowmere crypt lies %s. Bring potions." % [direction_to("bearcave"), direction_to("trolls"), direction_to("werewolves"), direction_to("crypt")], [["Thanks", func(): ui.close_dialog()]])
		"villager":
			ui.open_dialog(npc.display_name, "Fine day! If you're building, rocks give stone and any tree gives timber - and the more you chop and mine, the more you get. Twisted trees give hardwood; dark rocks sometimes hide gems. Steps outside a door help you up onto a floor, and Space jumps.", [["Good to know", func(): ui.close_dialog()]])
		"envoy":
			if story:
				story.talk_envoy(npc)
		"gate_corwin":
			if act2b:
				act2b.talk_corwin(npc)
		"warden_corwin":   # (the harbor already has a "corwin")
			if act2:
				act2.talk_corwin(npc)
		"marta", "hessa", "hale", "oswin", "aldo", "pip", "tamsin", "captive":
			_talk_v05(npc, who)
		"":
			if npc.enemy_type == "hermit":
				ui.open_dialog(npc.display_name, "Leave me be, stranger. And leave the Hollow before the moon is up... we are not ourselves at night.", [["...", func(): ui.close_dialog()]])
			elif encounters:
				encounters.talk(npc, who)
		"hunter" when Game.flags.get("unlock_deep_catacombs", false) and Game.quest_state("broodmother") != "done" and not Game.flags.get("broodmother_dead", false):
			_quest_line(npc, "broodmother", "Giant spiders have been dragging my deer underground - I followed the trail to Greyholm and lost it in the dark. Old hunters' tale says the spiders' road runs under the catacombs, behind a stone carved with a spider. Find their nest and kill the mother.",
				"Under Greyholm, past the Underhalls. Look for the stone with the spider carved on it - turn it.", "The deer are back in the meadows. You've my thanks, and my arrows if you need them.", "I'll find the nest.")
		"hunter":
			ui.open_dialog(npc.display_name, "Deer graze in the meadows and bolt when you get close - a bow helps. Pigeons take off if you rush them. Meat goes on the fire (use your hearth or a campfire), and leather, bone and feathers make hunter's leathers, bone tools and bolts at a crafting bench. Herbs, berries and mushrooms grow all over - the moonpetal in Moonfell Hollow glows at night.", [["Thanks, Wren", func(): ui.close_dialog()]])
		_:
			if encounters:
				encounters.talk(npc, who)

func _quest_line(npc: Actor, q: String, offer: String, active: String, done: String, accept: String, on_accept := Callable()) -> void:
	var st := Game.quest_state(q)
	if Game.can_turn_in(q):
		_turn_in_dialog(npc, q, done)
		return
	if st == "inactive":
		ui.open_dialog(npc.display_name, offer, [[accept, func():
			Game.start_quest(q)
			_clear_marker(npc)
			if on_accept.is_valid():
				on_accept.call()
			ui.close_dialog()], ["Not now.", func(): ui.close_dialog()]])
	elif st == "active":
		ui.open_dialog(npc.display_name, active, [["I'm on it.", func(): ui.close_dialog()]])
	else:
		ui.open_dialog(npc.display_name, done, [["Farewell.", func(): ui.close_dialog()]])

## v0.8 gold sink: a trainer teaches for gold.
func _training_dialog(npc: Actor, which: Array, msg := "") -> void:
	var opts := []
	for sk in which:
		var s: String = sk
		var lbl := "%s (level %d) - %d gold" % [Game.TRAIN_NAMES[s], int(Game.skills[s]["lvl"]), Game.train_cost(s)]
		if Game.trained_today(s):
			lbl = "%s - done for today" % Game.TRAIN_NAMES[s]
		opts.append([lbl, func():
			var err := Game.train(s)
			if err == "":
				Audio.play("handleCoins", -4.0)
				_training_dialog(npc, which, "Good. Again, slower... there. You've learned something today. (%s +xp)" % Game.TRAIN_NAMES[s])
			else:
				_training_dialog(npc, which, err)])
	opts.append(["That's all.", func(): ui.close_dialog()])
	ui.open_dialog(npc.display_name, msg if msg != "" else "Lessons cost coin, and they're worth every piece. One a day per skill - any more and it won't stick.", opts)

## v0.8: the giver takes the quest item back and pays out (rare materials, sometimes a new place).
func _turn_in_dialog(npc: Actor, q: String, done: String) -> void:
	var d: Dictionary = Game.QUEST_DEFS[q]
	var item_name: String = Game.BASES[d["turnin"]]["name"]
	ui.open_dialog(npc.display_name, d.get("turnin_say", "You have it!"), [["Give %s" % item_name, func():
		Game.turn_in(q)
		_clear_marker(npc)
		Audio.play("handleCoins", -4.0)
		var extra := ""
		match str(d["reward"].get("unlock", "")):
			"deep_catacombs":
				extra = "\n\nEdwin used to say there were stairs under Greyholm that went down further than any grave should. Take his old key-stone; it turns where the others won't."
			"tobin_backroom":
				extra = "\n\nAnd for you, friend, the back room is open: ingots, gems and the good stuff. Fair prices. Mostly."
		ui.open_dialog(npc.display_name, done + extra, [["Farewell.", func(): ui.close_dialog()]])], ["Not yet.", func(): ui.close_dialog()]])

## v0.5 villagers: new quest givers and townsfolk.
func _talk_v05(npc: Actor, who: String) -> void:
	match who:
		"marta":
			_quest_line(npc, "rescue", "Please, you have to help me! My Tamsin went gathering reeds by Mossback Cave, %s, and the lizardmen took her. I heard them hissing in the dark..." % direction_to("lm_cave"),
				"Mossback Cave is %s. Please hurry - lizardmen keep their captives in the deepest chamber." % direction_to("lm_cave"),
				"Tamsin is home safe because of you. I'll never forget it.", "I'll bring her home.")
		"tamsin":
			ui.open_dialog(npc.display_name, "Those lizardmen had a shaman who threw green fire. I hid behind the rocks... and there was a cracked wall in the big cavern that sounded hollow when they walked past it.", [["Glad you're safe.", func(): ui.close_dialog()]])
		"captive":
			ui.open_dialog(npc.display_name, "You came! Please, cut these ropes - I know the way out, I'll run straight home to Mum.", [["You're free. Go!", func():
				ui.close_dialog()
				landmarks.free_captive(npc)], ["Wait a moment", func(): ui.close_dialog()]])
		"hessa":
			if Game.quest_state("locket") == "done":
				ui.open_dialog(npc.display_name, "Edwin's locket is back where it belongs. Bless you, dear. My grandmother taught me the old ways - the green magic and the other kind. I could teach you, for a little coin.",
					[["Teach me (gold)", func(): _training_dialog(npc, ["nature_magic", "combat_magic"])], ["Farewell.", func(): ui.close_dialog()]])
				return
			_quest_line(npc, "locket", "Grave robbers dug up my Edwin at Greyholm Cemetery (%s) and took the locket I buried with him. They say the catacombs under the mausoleum have hidden rooms... robbers love a hidden room." % direction_to("lm_cemetery"),
				"Search the catacombs under Greyholm's mausoleum. Look for a cracked wall - knock on it.",
				"Edwin's locket is back where it belongs. Bless you, dear.", "I'll find your locket.")
		"hale":
			if Game.quest_state("castle") == "inactive":
				_quest_line(npc, "castle", "Captain Hale - Ninth Legion, once, before the Fracture broke it; now I keep Lady Vey's watch. A bandit lord has taken the old Legion fort at Varn and calls himself after it - he's holed up in the ruins of Fort Varn, %s, and bleeds every caravan on the roads. Clear the keep and end him." % direction_to("lm_castle"),
					"", "", "Consider it done.")
			else:
				_hale_raid_option(npc, Game.quest_state("castle") == "done")
		"oswin":
			ui.open_dialog(npc.display_name, "Raiders come every few days now - goblins, bones, orcs, even lizardmen out of the fen. When the horn sounds, the war band comes in through one of the gates. Stand with us!", [["I will.", func(): ui.close_dialog()]])
		"aldo":
			ui.open_dialog(npc.display_name, "Brother Aldo. I tend the dead at Greyholm - or I did, until the catacombs filled with risen bones. Old builders loved secret doors: a cracked wall is never just a cracked wall.", [["Thanks, Brother.", func(): ui.close_dialog()]])
		"pip":
			ui.open_dialog(npc.display_name, "Mum says don't go past the gates. But a pedlar told me there's a dragon in the hills! A real one! It only comes out sometimes.", [["Stay inside the walls, Pip.", func(): ui.close_dialog()]])

func _hale_raid_option(npc: Actor, castle_done := false) -> void:
	var rs := Game.quest_state("raid")
	var txt := "Varn is dead and the roads breathe again. " if castle_done else "Varn sits on a stolen throne at the back of Fort Varn's keep - bring friends, he calls his men when wounded. "
	if encounters and not encounters.raid.is_empty():
		ui.open_dialog(npc.display_name, txt + "The raiders are here - to the gates!", [["Go!", func(): ui.close_dialog()]])
		return
	if Game.early_ramp():
		ui.open_dialog(npc.display_name, txt + "The war bands are licking their wounds for now. Settle in first - learn the village, build yourself a roof. When you're ready, I'll be here with the horn.", [["Train me (gold)", func(): _training_dialog(npc, ["melee", "ranged"])], ["Guards for my home...", func(): _hale_guards(npc)], ["Understood.", func(): ui.close_dialog()]])
		return
	ui.open_dialog(npc.display_name, txt + "Our scouts see war bands gathering. If you're ready, I'll sound the horn and we'll meet the next one at the gate instead of waiting for it.", [["Sound the horn - I'm ready.", func():
		if rs != "active":
			Game.accept_bounty("raid")
		encounters.raid_soon(12.0)
		ui.close_dialog()], ["Train me (gold)", func(): _training_dialog(npc, ["melee", "ranged"])], ["Guards for my home...", func(): _hale_guards(npc)], ["Not yet.", func(): ui.close_dialog()]])

## v0.16: hire Hearthvale guards to man your towers and ballistas (gold up front plus daily upkeep).
func _hale_guards(npc: Actor, msg := "") -> void:
	var n := Siege.hired_count()
	var cap := Siege.max_guards()
	var txt := msg if msg != "" else "I can spare Hearthvale men for your walls - %d gold to take one on, and %d a day each to keep him fed and paid. They man your towers and ballistas first, then walk the yard. Your %s can quarter %d." % [Siege.GUARD_HIRE, Siege.GUARD_UPKEEP, Siege.tier_name().to_lower(), cap]
	txt += "\n\n[Guards at your home: %d / %d]" % [n, cap]
	ui.open_dialog(npc.display_name, txt, [
		["Hire a guard (%d gold, %d/day)" % [Siege.GUARD_HIRE, Siege.GUARD_UPKEEP], func():
			var err := siege.hire_guard()
			if err == "":
				Audio.play("handleCoins", -4.0)
				_hale_guards(npc, "Good man, that one. He'll be at your home by nightfall.")
			else:
				_hale_guards(npc, err)],
		["Dismiss a guard", func():
			var err2 := siege.dismiss_guard()
			_hale_guards(npc, "He'll be glad of the rest." if err2 == "" else err2)],
		["That's all.", func(): ui.close_dialog()]])

func _talk_elder(npc: Actor) -> void:
	if tutorial and Tutorial.active():
		_talk_elder_tutorial(npc)
		return
	if story and Game.quest_state("goblins") != "inactive" and story.talk_ilse(npc, func(): _talk_elder_rest(npc)):
		return
	_talk_elder_rest(npc)

func _talk_elder_rest(npc: Actor) -> void:
	var g := Game.quest_state("goblins")
	var h := Game.quest_state("hearth")
	var w := Game.quest_state("warden")
	if g == "inactive":
		ui.open_dialog("Lady Ilse Vey", "Ah, the sellsword who answered my letter. Welcome to Hearthvale - I'm Ilse Vey; this is my family's holding, for what that's worth. Three things trouble us. Farmer Oswin's sheep keep vanishing from the south pasture without a drop of blood. A free goblin clan that never signed the treaty has built a village %s and raids anyone who passes. And there's an empty plot of land with no one to call it home. Take all three, if you will. The plot east of the square is yours." % direction_to("goblins"),
			[["I'll deal with the goblins and build a home.", func():
				Game.start_quest("goblins")
				Game.start_quest("hearth")
				build.update_quest()
				_clear_marker(npc)
				ui.close_dialog()], ["Not yet.", func(): ui.close_dialog()]])
	elif g == "active":
		ui.open_dialog("Lady Ilse Vey", "The goblin village lies %s - follow the road. Their chieftain, Grub, is a brute - keep Bryn in front and let Elara's fire do the rest." % direction_to("goblins"), [["On my way.", func(): ui.close_dialog()]])
	elif w == "active":
		ui.open_dialog("Lady Ilse Vey", "You did it! The road is safe again... but Grub's raiders were fleeing something. The old crypt of Hollowmere, %s, has woken. Its warden must be laid to rest. The stairs lead down - and back up again." % direction_to("crypt"), [["I'll go down into the crypt.", func():
			_clear_marker(npc)
			ui.close_dialog()]])
	elif w == "done":
		ui.open_dialog("Lady Ilse Vey", "Hearthvale owes you everything. Stay as long as you like - that house of yours is the finest on the hill." if h == "done" else "Hearthvale owes you everything. Now, about that house of yours...", [["Farewell.", func(): ui.close_dialog()]])
	else:
		ui.open_dialog("Lady Ilse Vey", "How is the house coming along?", [["Farewell.", func(): ui.close_dialog()]])

## v0.7: Lady Ilse Vey walks a new arrival through their first day.
func _talk_elder_tutorial(npc: Actor) -> void:
	match Tutorial.step_id():
		"talk":
			ui.open_dialog("Lady Ilse Vey", "So you're the one who answered our letters. Welcome to Hearthvale. I'm Ilse Vey - my family holds this corner of the Western Reach for the crown, for whatever the crown is worth out here. Don't call me 'my lady'; I'm a farmer with a seal ring. You've had a long road. Before I pile our troubles on you, get your bearings: walk to the well in the middle of the square, and see that your blade is out of your pack and in your hand. The road isn't as quiet as it was.",
				[["I'll take a look around.", func():
					_clear_marker(npc)
					ui.close_dialog()
					tutorial.advance("talk")]])
		"report":
			ui.open_dialog("Lady Ilse Vey", "Look at you - a roof, a full belly, Bryn at your side and coin from the board. You'll do. Now our real trouble: goblins have built a village %s and raid anyone who passes. Their chieftain, Grub, is a brute. Deal with them - and finish that house of yours. Hearthvale is your home now, if you'll have it." % direction_to("goblins"),
				[["I'll deal with the goblins.", func():
					Game.start_quest("goblins")
					Game.start_quest("hearth")
					build.update_quest()
					_clear_marker(npc)
					ui.close_dialog()
					tutorial.advance("report")]])
		_:
			var o := tutorial.objective()
			ui.open_dialog("Lady Ilse Vey", "One thing at a time, friend. %s - the golden light will show you the way." % (o[2].split("\n")[0] if o.size() > 2 else "Look around"),
				[["Right.", func(): ui.close_dialog()], ["I know my way around - skip the lessons.", func():
					ui.close_dialog()
					tutorial.skip()]])

## v0.7: a companion who has not joined yet waits at their spot in the village.
func set_waiting(a: Actor, at: Vector3, yaw: float) -> void:
	a.waiting = true
	a.home = at
	a.place_at(at + Vector3.UP * 0.1)
	a.face_yaw = yaw
	a.target = null
	a.stop()
	if not a.is_in_group("interactable"):
		a.add_to_group("interactable")
	_quest_marker(a)

func recruit(a: Actor, silent := false) -> void:
	if RECRUITS.has(a.display_name):
		Game.flags["joined_" + a.display_name] = true
		sync_recruits()
	a.waiting = false
	Game.flags["wait_" + a.display_name] = false
	_clear_marker(a)
	if a.is_in_group("interactable"):
		a.remove_from_group("interactable")
	a.stop()
	if not silent:
		Game.notify.emit("%s joins your party!" % a.display_name, Color(0.6, 1.0, 0.6))
		Audio.play("ui_select_003", 0.0, 0.0)
	party_changed.emit()

## v0.16: station a follower at home (or call them back). Their post is picked by Siege.
func station_home(a: Actor, on: bool) -> void:
	if on == a.garrison:
		return
	a.garrison = on
	a.target = null
	a.interact_target = null
	a.stop()
	if on:
		var c := siege.home_center() if siege else Vector3.INF
		if c != Vector3.INF:
			a.home = ground_point(c + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)))
			if is_inside_tree() and a.is_inside_tree():
				a.place_at(a.home + Vector3.UP * 0.1)
	else:
		if a.has_meta("tower"):
			a.remove_meta("tower")
		if a.has_meta("post_piece"):
			a.remove_meta("post_piece")
		a.run_speed = 6.2
		a.walk_speed = 3.2
		a.follow_dist = 0.4
		if player and a.is_inside_tree():
			a.place_at(ground_point(player.global_position - Vector3(sin(player.face_yaw), 0, cos(player.face_yaw)) * 2.5) + Vector3.UP * 0.1)
	party_changed.emit()

func talk_recruit(a: Actor) -> void:
	a.face_towards(player.global_position, true)
	if ui == null:
		recruit(a)
		return
	var txt := ""
	var yes := ""
	if a.display_name == "Garran":
		txt = "Garran Tull. Scout, Ninth Legion, thirty-one years, until the Fracture made the Legion a dirty word and a cheap one. I've walked every goat track between Fort Varn and the Hollow Peaks. My knees are done with soldiering. My eyes aren't. If you're going where I think you're going, you'll want someone who knows where the roads used to be."
		yes = "Your eyes are welcome, Garran."
	elif a.display_name == "Snikket":
		txt = "Snikket! Trader, treaty-goblin, honest-ish. My clan signed the Pact of Thornwall like good little neighbours, and look - Grub's lot raid the roads and everyone blames ME. Bad for business. You kill raiders, I sell what they drop, everybody happy. Also I stab. Small knife, very fast. You want?"
		yes = "Welcome aboard, Snikket."
	elif a.display_name == "Kestra":
		txt = "Kestra Vane, shield-sergeant, Ninth Legion - what's left of it. Fort Varn was my posting until Varn's thugs took it and the Legion didn't come. I hold lines. I don't do it for free any more: %d gold and I'm yours, on the road or on your wall." % int(RECRUITS["Kestra"]["cost"])
		yes = "Done - %d gold." % int(RECRUITS["Kestra"]["cost"])
	elif a.display_name == "Wynn":
		txt = "Wynn. Hessa taught me the green way - thorns that bite and moss that mends. The Circle would call it hedge-magic. The Circle can call it what it likes. I need %d gold for my mother's roof before I go anywhere; after that I'll patch you up and sting whatever's chewing on you." % int(RECRUITS["Wynn"]["cost"])
		yes = "Here's %d gold. Welcome, Wynn." % int(RECRUITS["Wynn"]["cost"])
	elif a.display_name == "Bryn":
		txt = "Bryn. My da keeps the Vey flocks up on the east pasture; I grew up chasing his sheep and swinging his hammer. An axe too, when the goblins come calling. Ilse says you're staying. Then you'll want someone to stand in front of you. I'm good at standing in front of things."
		yes = "Welcome aboard, Bryn."
	else:
		txt = "Elara. I was an apprentice of the Circle of the Ashen Staff until I asked my masters why the seals under Greyhaven need mending every year, if the Seck are only a story. They burned my notes and showed me the door. A village with goblins on one side and a waking crypt on the other... I could be useful. If you'll have a mage."
		yes = "I'd be glad of the company."
	var cost := int(RECRUITS.get(a.display_name, {}).get("cost", 0))
	ui.open_dialog(a.display_name, txt, [[yes, func():
		ui.close_dialog()
		if cost > 0:
			if Game.gold < cost:
				Game.notify.emit("You need %d gold to hire %s." % [cost, a.display_name], Color(1, 0.7, 0.5))
				return
			Game.add_gold(-cost)
			Audio.play("handleCoins", -4.0)
		recruit(a)], ["Not yet.", func(): ui.close_dialog()]])

## "to the north-east" style hint for dialogue.
func direction_to(poi_id: String) -> String:
	var q := Layout.poi(poi_id)
	if q.is_empty():
		return "somewhere in the wilds"
	var d: Vector3 = q["pos"] - Layout.VILLAGE
	var names := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
	var ang := fposmod(atan2(d.x, -d.z), TAU)
	var i := int(round(ang / (TAU / 8.0))) % 8
	return "to the %s (about %d paces)" % [names[i], int(d.length() / 10.0) * 10]

# ================================================================== navigation
func bake_navigation() -> void:
	navs.update(player.global_position)

func request_nav_rebake() -> void:
	nav_dirty = true
	nav_dirty_t = 0.6

## v0.4: a shovel-levelled homesite - flatten the ground, clear trees and rocks (you keep some of
## the timber and stone), add an editable lot, and rebake navigation + grass around it.
func make_homesite(c: Vector3) -> BuildSystem.BuildLot:
	var r := build.homesite_rect(c)
	var h := 0.0
	var n := 0
	for i in 5:
		for j in 5:
			h += terrain.height_at(r.position.x + r.size.x * i / 4.0, r.position.y + r.size.y * j / 4.0)
			n += 1
	h = snappedf(h / n, 0.05)
	var cleared := clear_resources(r.grow(Terrain.BLEND + 1.0))
	terrain.flatten(r, h)
	var hs := {"x": r.position.x, "z": r.position.y, "size": r.size.x, "h": h}
	if not Game.flags.has("homesites"):
		Game.flags["homesites"] = []
	Game.flags["homesites"].append(hs)
	var lot := build.add_homesite_lot(hs)
	# re-seat everything standing in the levelled area
	for o in get_tree().get_nodes_in_group("actors"):
		var a := o as Actor
		if r.grow(Terrain.BLEND).has_point(Vector2(a.global_position.x, a.global_position.z)):
			a.global_position = ground_point(a.global_position + Vector3.UP * 3.0) + Vector3.UP * 0.1
	for l in get_children():
		if l is LootDrop and r.grow(Terrain.BLEND).has_point(Vector2(l.global_position.x, l.global_position.z)):
			l.global_position = ground_point(l.global_position + Vector3.UP * 3.0)
	if navs:
		navs.invalidate(r.grow(Terrain.BLEND + 4.0))
	if veg:
		veg.reset_stream()
		veg.stream(player.global_position, 0, true)
	Fx.dust(Vector3(c.x, h + 0.5, c.z), 40)
	Audio.play_at("mine", Vector3(c.x, h, c.z), 2.0)
	Game.notify.emit("Homesite levelled%s. Build your new home inside the stakes!" % ("" if cleared.is_empty() else " (cleared %s)" % ", ".join(cleared)), Color(0.7, 1.0, 0.6))
	Game.flags["homesites_made"] = int(Game.flags.get("homesites_made", 0)) + 1
	return lot

## Removes trees and rocks in a rectangle for good (as if harvested). Returns a short summary.
func clear_resources(rect: Rect2) -> Array:
	var c3 := Vector3(rect.get_center().x, 0, rect.get_center().y)
	var nt := 0
	var nr := 0
	for o in grid_near(c3, rect.size.length() * 0.5 + 2.0):
		if not (o is ResourceNode) or not rect.has_point(Vector2(o.global_position.x, o.global_position.z)):
			continue
		var rn := o as ResourceNode
		if rn is OreVein:
			continue
		var data := _res_data(rn)
		data["alive"] = false
		var key := "harvested_trees" if rn.kind == "tree" else "harvested_rocks"
		if not Game.flags.has(key):
			Game.flags[key] = []
		Game.flags[key].append(rn.index)
		_set_inst(data, Transform3D(Basis().scaled(Vector3.ZERO), data["pos"]))
		if rn.kind == "tree":
			nt += 1
		else:
			nr += 1
		rn.queue_free()
	if nt > 0:
		Game.add_resources(nt * 2, 0)
	if nr > 0:
		Game.add_resources(0, nr * 2)
	var out := []
	if nt > 0:
		out.append("%d trees" % nt)
	if nr > 0:
		out.append("%d rocks" % nr)
	return out

func _rebake_plot() -> void:
	navs.invalidate(Layout.plot_rect().grow(3.0))

# ================================================================== zones / music
func zone_at(p: Vector3) -> String:
	if Layout.in_interior(p):
		return "dungeon"
	if Layout.in_dungeon(p.x, p.z, 0.5) and Layout.cl(p).y < -1.0 and p.y < Layout.crypt_top - 1.0:
		return "dungeon"
	if Sea.in_island_area(p):
		return "sea" if Layout.water_depth(p.x, p.z) > 0.6 else "island"
	if Vector2(p.x - Layout.PORT.x, p.z - Layout.PORT.z).length() < Layout.PORT_SAFE_R:
		return "port"
	if Layout.in_safe(p) or Layout.plot_rect().grow(12).has_point(Vector2(p.x, p.z)):
		return "village"
	if Vector2(p.x - Layout.COVE.x, p.z - Layout.COVE.z).length() < 34.0:
		return "cove"
	if p.x > Layout.coast_x(p.z) - 22.0:
		return "coast"
	for q in Layout.pois:
		if q["kind"] in ["goblins", "bearcave", "trolls", "werewolves"] and Vector2(p.x - q["pos"].x, p.z - q["pos"].z).length() < float(q["r"]) + 6.0:
			return q["kind"] if q["kind"] != "goblins" else "camp"
	return "biome_%d" % Layout.biome_at(p.x, p.z)

func zone_display(z: String) -> String:
	var names := {"port": "Stoneford", "cove": "Wreckers' Cove", "coast": "The Saltshore", "island": "Skerrow Isle", "sea": "The Grey Sea",
		"village": "Hearthvale", "camp": "Goblin Village", "dungeon": "Hollowmere Crypt", "bearcave": "Bear Cave",
		"trolls": "Troll Camp", "werewolves": "Moonfell Hollow"}
	if z == "dungeon" and landmarks and landmarks.inside != "":
		return String(Landmarks.PLANS[landmarks.inside]["title"])
	if names.has(z):
		return names[z]
	if z.begins_with("biome_"):
		return ["Greenmead Meadows", "Wolfwood", "The Deep Woods", "Hollowmere Hills", "Mirefen Marsh"][int(z.substr(6))]
	return z

func is_wild_zone(z: String) -> bool:
	return z.begins_with("biome_")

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
			ui.show_zone(zone_display(z))
		if dust_motes:
			dust_motes.emitting = z == "dungeon"
		for r in crypt_roofs:
			(r as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if z == "dungeon" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if z == "trolls" and not Game.flags.get("hint_troll", false):
			Game.flags["hint_troll"] = true
			Game.notify.emit("Trolls regenerate - unless they are burned. Elara's fireballs stop it.", Color(1.0, 0.75, 0.4))
		if z == "werewolves" and not Game.flags.get("hint_were", false):
			Game.flags["hint_were"] = true
			Game.notify.emit("The hermits of Moonfell Hollow seem harmless... by daylight.", Color(0.7, 0.75, 1.0))
	# combat detection
	var fighting := false
	for o in get_tree().get_nodes_in_group("enemies"):
		var e := o as Actor
		if not e.dead and e.target != null and is_instance_valid(e.target) and e.target.team == Actor.Team.PARTY and e.dist_to(player) < 30.0 and not e.is_queued_for_deletion():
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
	elif zone == "village" or zone == "port":
		music = "night" if is_night() else "village"
	elif zone == "camp" or zone == "trolls" or zone == "bearcave":
		music = "forest"
	elif zone == "werewolves":
		music = "night" if is_night() else "dungeon"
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
		var woods := zone == "biome_1" or zone == "biome_2"
		amb["amb_birds"] = 0.0 if night else (0.55 if woods else 0.35)
		amb["amb_crickets"] = 0.6 if night else 0.0
		amb["amb_wind"] = 0.45 if zone == "biome_3" else (0.35 if woods else 0.15)
		var dl := Vector2(player.global_position.x - Layout.LAKE.x, player.global_position.z - Layout.LAKE.z).length()
		var river := clampf(1.0 - (dl - Layout.LAKE_R) / 25.0, 0.0, 1.0) * 0.5
		# v0.10: the river and the surf
		var pp := player.global_position
		river = max(river, clampf(1.0 - (Layout.river_dist(pp.x, pp.z) - 6.0) / 20.0, 0.0, 1.0) * 0.45)
		if Sea.in_island_area(pp):
			river = max(river, clampf(1.0 - (Vector2(pp.x - Sea.ISLAND.x, pp.z - Sea.ISLAND.z).length() - Sea.ISLAND_R + 30.0) / 40.0, 0.2, 1.0) * 0.6)
		else:
			river = max(river, clampf(1.0 - (Layout.coast_x(pp.z) - pp.x) / 40.0, 0.0, 1.0) * 0.6)
		amb["amb_river"] = river
	Audio.set_ambience(amb)
	# revive downed companions once the fight is over
	if not in_combat and not player.dead:
		for c in companions:
			var a := c as Actor
			if a.dead and not a.garrison:
				a.revive(ground_point(player.global_position - Vector3(sin(player.face_yaw), 0, cos(player.face_yaw)) * 2.0))
				a.hp = a.max_hp * 0.35
				Fx.heal(a)

# ================================================================== frame
func _process(delta: float) -> void:
	if player == null:
		return
	_update_daylight(delta)
	_update_zone(delta)
	_indoor_gfx(delta)
	build.update_cutaway(player.global_position)
	if fireflies:
		fireflies.global_position = player.global_position
	if dust_motes:
		dust_motes.global_position = player.global_position
	if nav_dirty:
		nav_dirty_t -= delta
		if nav_dirty_t <= 0.0:
			nav_dirty = false
			_rebake_plot()
	Game.play_time += delta
	veg.stream(player.global_position, 2)
	slow_t -= delta
	if slow_t <= 0.0:
		slow_t = 1.0
		_slow_tick()
	if death_t > 0.0:
		death_t -= delta
		if death_t <= 0.0 and ui:
			ui.show_death()
	if plot_outline:
		plot_outline.visible = build.active or player.global_position.distance_to(Layout.PLOT_CENTER) < 30.0

## Once a second: navmesh streaming, buffs, forage regrowth, garden growth and actor culling.
var restock_t := 0.0

## v0.8: looted chests, urns and barrels refill on their own staggered clocks - out of the hero's sight.
func restock_containers(force_near := false) -> int:
	var n := 0
	for o in get_tree().get_nodes_in_group("containers"):
		var tc := o as TreasureChest
		if tc == null or tc.is_queued_for_deletion() or not tc.restock_due():
			continue
		if not force_near and tc.global_position.distance_to(player.global_position) < 22.0:
			continue
		tc.restock()
		n += 1
	return n

func _slow_tick() -> void:
	restock_t -= 1.0
	if restock_t <= 0.0:
		restock_t = 6.0
		restock_containers()
	navs.update(player.global_position)
	nav_ready = navs.is_ready_at(player.global_position)
	Game.tick_buffs()
	var pp := player.global_position
	for f in grid_near(pp, 60.0):
		if f is ForageNode and not (f as ForageNode).model.visible and (f as ForageNode).ready_to_pick():
			(f as ForageNode).refresh()
		elif f is ForageNode and (f as ForageNode).kind in ["apple", "berries"] and not (f as ForageNode).fruit.visible and (f as ForageNode).ready_to_pick():
			(f as ForageNode).refresh()
	for p in build.player_lot.pieces.values():
		var bp := p as BuildPiece
		if bp.def_id == "garden" and bp.data.get("crop", "") != "":
			var g := snappedf(0.25 + 0.75 * bp.garden_progress(), 0.1)
			if g != float(bp.data.get("_g", -1.0)):
				bp.refresh_garden()
	# actors far from the player stop thinking (spawners unload them further out)
	for o in get_tree().get_nodes_in_group("actors"):
		var a := o as Actor
		if a == player or a.kind == "companion":
			continue
		var far := a.global_position.distance_to(pp) > 130.0
		a.process_mode = Node.PROCESS_MODE_DISABLED if far else Node.PROCESS_MODE_INHERIT
		a.visible = not far

# ================================================================== save state
## Saving inside a landmark interior puts you back at its door on load (interiors are built on entry).
func _save_pos() -> Array:
	var sp := player.global_position
	# v0.10: saved mid-voyage (or riding the ferry): wake on Stoneford's pier
	if harbor and (harbor.riding or (harbor.skerrow and harbor.skerrow.voyaging)):
		sp = harbor.docks["saltmere"]["stand"]
	if landmarks and Layout.in_interior(sp):
		var o := landmarks.outside_point()
		if o != Vector3.INF:
			sp = o
	return [sp.x, sp.y, sp.z]

func get_save_state() -> Dictionary:
	var comp := []
	for c in companions:
		comp.append({"hp": (c as Actor).hp, "mana": (c as Actor).mana})
	return {
		"player": _save_pos() + [player.hp, player.mana, player.face_yaw],
		"companions": comp,
		"formation": formation, "behavior": party_behavior,
		"house": build.serialize(),
		"homesite_pieces": build.homesite_lots.map(func(l): return build.serialize(l)),
		"lot_origin": [build.player_lot.origin.x, build.player_lot.origin.y, build.player_lot.origin.z],
		"seed": Game.world_seed,
	}

func apply_save_state(d: Dictionary) -> void:
	var p: Array = d["player"]
	player.global_position = Vector3(p[0], p[1] + 0.1, p[2])
	player.refresh_stats(true)
	player.hp = min(float(p[3]), player.max_hp)
	player.mana = min(float(p[4]), player.max_mana)
	player.face_yaw = float(p[5])
	set_formation(d.get("formation", "wedge"))
	party_behavior = d.get("behavior", "aggressive")
	for c in companions:
		Party.apply(c as Actor)   # v0.5: each companion keeps their own stance and gear
	party_changed.emit()
	var comp: Array = d.get("companions", [])
	for i in min(comp.size(), companions.size()):
		var c := companions[i] as Actor
		c.global_position = ground_point(player.global_position + Vector3(randf_range(-2, 2), 0, 2.5))
		c.hp = clampf(float(comp[i]["hp"]), 1.0, c.max_hp)
		c.mana = float(comp[i]["mana"])
	# free furniture is stored in world coordinates: shift it if the plot has moved
	# (v0.1 saves have no lot_origin; their plot corner was (30, 0.47, -8))
	var lo: Array = d.get("lot_origin", [30.0, 0.47, -8.0] if not d.has("seed") else [build.player_lot.origin.x, build.player_lot.origin.y, build.player_lot.origin.z])
	build.deserialize(d.get("house", []), build.player_lot.origin - Vector3(float(lo[0]), float(lo[1]), float(lo[2])))
	var hp_arr: Array = d.get("homesite_pieces", [])
	for i in mini(hp_arr.size(), build.homesite_lots.size()):
		build.deserialize(hp_arr[i], Vector3.ZERO, build.homesite_lots[i])
	if not d.has("seed"):
		# a v0.1 save: the world has changed shape, start at the village with the house kept
		player.global_position = ground_point(Layout.PLAYER_START) + Vector3.UP * 0.1
		Game.respawn_point = ground_point(Layout.PLAYER_START)
		if Game.has_bed_respawn:
			var beds := build.player_lot.pieces.values().filter(func(pc): return pc.def_id in ["bed", "bed_single"])
			if beds.is_empty():
				Game.has_bed_respawn = false
			else:
				var bd: BuildPiece = beds[0]
				Game.respawn_point = bd.global_position + bd.global_transform.basis.z * 2.2
	if Layout.in_dungeon(player.global_position.x, player.global_position.z, 0.3) and player.global_position.y < Layout.crypt_floor - 1.0:
		player.global_position = ground_point(player.global_position) + Vector3.UP * 0.1
	for c in companions:
		(c as Actor).place_at(ground_point(player.global_position + Vector3(randf_range(-2, 2), 0, 2.5)) + Vector3.UP * 0.1)
	navs.update(player.global_position)
	veg.reset_stream()
	veg.stream(player.global_position, 999, true)
	tutorial.restore()
	sync_recruits()
	if Game.quest_state("goblins") != "inactive":
		_clear_marker(npcs["elder"])
	_update_daylight(0.0, true)

# ================================================================== demo house (tests + screenshots)
## Builds a furnished 3x2 cottage on the player's plot through the normal placement rules.
## Returns the list of pieces that failed to place (empty = all fine).
func build_demo_house(i0: int = 2, j0: int = 2, free_mats: bool = true, back_door: bool = false) -> Array:
	var fails := []
	var b := build
	var w := 3
	var d := 2
	var steps := []
	for i in w:
		for j in d:
			steps.append(["timber_floor", {"i": i0 + i, "j": j0 + j, "level": 0}])
	for i in w:
		steps.append([("door_wall" if back_door else "window_wall") if i == 1 else "stone_wall", {"i": i0 + i, "j": j0, "side": 0, "level": 0}])
		steps.append(["door_wall" if i == 1 else "window_wall", {"i": i0 + i, "j": j0 + d, "side": 0, "level": 0}])
	for j in d:
		steps.append(["window_wall" if j == 0 else "wall", {"i": i0, "j": j0 + j, "side": 1, "level": 0}])
		steps.append(["stone_wall", {"i": i0 + w, "j": j0 + j, "side": 1, "level": 0}])
	steps.append(["door", {"i": i0 + 1, "j": j0 + d, "side": 0, "level": 0}])
	if back_door:
		steps.append(["door", {"i": i0 + 1, "j": j0, "side": 0, "level": 0}])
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
