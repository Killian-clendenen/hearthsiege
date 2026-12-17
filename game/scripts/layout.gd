class_name Layout
## Seeded procedural layout of the region (v0.2): biomes, heights, roads and points of interest
## are generated from one integer seed. Everything is in metres; -Z is north.
## The heightmap is sampled on a 2 m grid that the Terrain, the minimap and placement all share.

const HALF := 400.0
const STEP := 2.0
const N := 401
const X_MIN := -400.0
const X_MAX := 400.0
const Z_MIN := -400.0
const Z_MAX := 400.0
const WATER_Y := -0.7
const CELL := 4.0
const PLOT_CELLS := 7
const SAFE_R := 78.0            # the village safe zone: no hostile ever spawns or stays inside
const CRYPT_DEPTH := 4.0        # the crypt is one storey below the ground at its entrance
const RAMP_LEN := 12.0          # length of the stairway down into the crypt

enum Biome { MEADOW, FOREST, DEEP, HILLS, MARSH }
const BIOME_NAMES := ["Meadow", "Forest", "Deep Woods", "Hills", "Marsh"]

## Crypt room template [x0, z0, x1, z1] in crypt-local metres (entrance at 0,0, extending to -Z).
const CRYPT_TEMPLATE := [
	[-4, -32, 4, 0],        # entrance hall (stairs in the first 12 m)
	[-16, -56, 16, -32],    # hall of the risen
	[-36, -48, -16, -40],   # west passage
	[-60, -60, -36, -28],   # ossuary
	[16, -44, 32, -36],     # east passage
	[32, -56, 52, -28],     # chapel
	[-4, -72, 4, -56],      # north passage
	[-20, -104, 20, -72],   # warden's throne room
]

static var seed_value := 0
static var generated := false
static var VILLAGE := Vector3.ZERO
static var PLOT_CENTER := Vector3(54, 0, 0)
static var LAKE := Vector3(-80, 0, 40)
static var LAKE_R := 26.0
static var CAMP := Vector3(-60, 0, -180)
static var WINDMILL := Vector3(-30, 0, 30)
static var PLAYER_START := Vector3(4, 0, 14)
static var CRYPT := Vector3(0, 0, -280)
static var crypt_rot := 0
static var crypt_top := 5.0
static var crypt_floor := 1.0
static var crypt_basis := Basis.IDENTITY
static var DUNGEON_RECTS: Array = []
# ---- v0.10: the east coast, the port of Stoneford, Wreckers' Cove and the Saltrun river
const COAST_X := 338.0          # mean x of the shoreline (the sea lies east of it)
static var PORT := Vector3(300, 0, 0)
static var COVE := Vector3(310, 0, 160)
static var RIVER_PTS := PackedVector2Array()   # from the spring (Reedford Landing) to the sea
static var REEDFORD := Vector3(180, 0, 60)     # upper river landing
static var _nc: FastNoiseLite
static var pois: Array = []          # [{id, kind, name, pos, r}]
static var roads: Array = []         # [{pts: PackedVector2Array, w: float}]
static var heights := PackedFloat32Array()
static var heights_orig := PackedFloat32Array()   # as generated, before any homesite levelling (v0.4)
static var road_d := PackedFloat32Array()
static var biome := PackedByteArray()
static var tint := PackedColorArray()
static var control: Image
static var _dirt := PackedFloat32Array()
static var _rock := PackedFloat32Array()

static var _n1: FastNoiseLite
static var _n2: FastNoiseLite
static var _ne: FastNoiseLite
static var _nm: FastNoiseLite
static var _nd: FastNoiseLite

static func _mk_noise(s: int, f: float, oct: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = s
	n.frequency = f
	n.fractal_octaves = oct
	return n

static func noise(x: float, z: float) -> float:
	if _n1 == null:
		_n1 = _mk_noise(7, 0.012, 4)
	return _n1.get_noise_2d(x, z)

static func smooth(e0: float, e1: float, x: float) -> float:
	return smoothstep(e0, e1, x)

static func seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)

static func poly_dist(p: Vector2, pts) -> float:
	var d := 1e9
	for i in pts.size() - 1:
		d = min(d, seg_dist(p, pts[i], pts[i + 1]))
	return d

static func v2(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

static func gi(x: float, z: float) -> int:
	var ix := clampi(int(round((x - X_MIN) / STEP)), 0, N - 1)
	var iz := clampi(int(round((z - Z_MIN) / STEP)), 0, N - 1)
	return iz * N + ix

# ---------------------------------------------------------------- queries

## Bilinear terrain height at a world position.
static func height(x: float, z: float) -> float:
	if heights.is_empty():
		return 0.0
	var fx := clampf((x - X_MIN) / STEP, 0.0, N - 1.001)
	var fz := clampf((z - Z_MIN) / STEP, 0.0, N - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var i := iz * N + ix
	return lerpf(lerpf(heights[i], heights[i + 1], tx), lerpf(heights[i + N], heights[i + N + 1], tx), tz)

static func road_dist(x: float, z: float) -> float:
	if road_d.is_empty():
		return 99.0
	return road_d[gi(x, z)]

static func biome_at(x: float, z: float) -> int:
	if biome.is_empty():
		return Biome.MEADOW
	return biome[gi(x, z)]

static func biome_name(x: float, z: float) -> String:
	return BIOME_NAMES[biome_at(x, z)]

## v0.19: well-separated dry-ish spots deep in the marsh (for hags, vipers, wasps and slimes).
static func marsh_spots(max_n: int, min_sep: float) -> Array:
	var cands: Array = []
	var x := X_MIN + 30.0
	while x < X_MAX - 30.0:
		var z := Z_MIN + 30.0
		while z < Z_MAX - 30.0:
			var ok := true
			for dx in [-10.0, 0.0, 10.0]:
				for dz in [-10.0, 0.0, 10.0]:
					if biome_at(x + dx, z + dz) != Biome.MARSH:
						ok = false
			if ok and height(x, z) > WATER_Y + 0.15 and not in_safe(Vector3(x, 0, z), 40.0) and not in_dungeon(x, z, 10.0) and water_depth(x, z) < -0.2:
				cands.append(Vector3(x, height(x, z), z))
			z += 12.0
		x += 12.0
	cands.sort_custom(func(a: Vector3, b: Vector3) -> bool: return hash(Vector2i(int(a.x), int(a.z))) < hash(Vector2i(int(b.x), int(b.z))))
	var out: Array = []
	for c in cands:
		var far := true
		for o in out:
			if (o as Vector3).distance_to(c) < min_sep:
				far = false
		if far:
			out.append(c)
			if out.size() >= max_n:
				break
	return out

const PORT_SAFE_R := 46.0       # v0.10: Stoneford is a safe town too

static func in_safe(p: Vector3, margin: float = 0.0) -> bool:
	if Vector2(p.x, p.z).distance_to(v2(PORT)) < PORT_SAFE_R + margin:
		return true
	return Vector2(p.x, p.z).distance_to(v2(VILLAGE)) < SAFE_R + margin

static func in_dungeon(x: float, z: float, margin: float = 0.0) -> bool:
	for r in DUNGEON_RECTS:
		if x > r[0] - margin and x < r[2] + margin and z > r[1] - margin and z < r[3] + margin:
			return true
	return false

## v0.10: x of the shoreline at a given z (the sea is east of it).
static func coast_x(z: float) -> float:
	if _nc == null:
		_nc = _mk_noise(seed_value * 19 + 4, 0.006, 2)
	return COAST_X + _nc.get_noise_1d(z) * 14.0

## v0.10: metres of water above the ground at (x, z) (negative on dry land).
static func water_depth(x: float, z: float) -> float:
	if x < -1000.0:
		return Sea.island_depth(x, z)
	if x > 1000.0:
		return -1.0
	return WATER_Y - height(x, z)

static func river_dist(x: float, z: float) -> float:
	if RIVER_PTS.size() < 2:
		return 1e9
	return poly_dist(Vector2(x, z), RIVER_PTS)

static func dungeon_dist(x: float, z: float) -> float:
	var d := 1e9
	for r in DUNGEON_RECTS:
		var dx: float = max(max(r[0] - x, x - r[2]), 0.0)
		var dz: float = max(max(r[1] - z, z - r[3]), 0.0)
		d = min(d, sqrt(dx * dx + dz * dz))
	return d

## Crypt-local point -> world point (template authored with the entrance at 0,0 going to -Z).
static func cw(lx: float, lz: float, y: float = 0.0) -> Vector3:
	var v := crypt_basis * Vector3(lx, 0, lz)
	return Vector3(CRYPT.x + v.x, y, CRYPT.z + v.z)

## World point -> crypt-local (x, z).
static func cl(p: Vector3) -> Vector2:
	var v := crypt_basis.inverse() * Vector3(p.x - CRYPT.x, 0, p.z - CRYPT.z)
	return Vector2(v.x, v.z)

static func crypt_yaw(local_yaw: float) -> float:
	return local_yaw - crypt_rot * PI * 0.5

## Where the player should stand outside the crypt mouth.
static func crypt_outside() -> Vector3:
	return cw(0, 7, crypt_top)

static func plot_rect() -> Rect2:
	var half := PLOT_CELLS * CELL * 0.5
	return Rect2(PLOT_CENTER.x - half, PLOT_CENTER.z - half, half * 2, half * 2)

static func poi(id: String) -> Dictionary:
	for p in pois:
		if p["id"] == id:
			return p
	return {}

static func pois_of(kind: String) -> Array:
	var out := []
	for p in pois:
		if p["kind"] == kind:
			out.append(p)
	return out

# ---------------------------------------------------------------- generation

static func generate(s: int) -> void:
	seed_value = s
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	_n1 = _mk_noise(s * 3 + 7, 0.012, 4)
	_n2 = _mk_noise(s * 5 + 21, 0.0045, 3)
	_ne = _mk_noise(s * 7 + 3, 0.0032, 3)
	_nm = _mk_noise(s * 11 + 5, 0.0036, 2)
	_nd = _mk_noise(s * 13 + 9, 0.006, 2)
	_nc = _mk_noise(s * 19 + 4, 0.006, 2)
	pois.clear()
	roads.clear()
	_place_pois(rng)
	_build_grids(rng)
	heights_orig = heights.duplicate()
	generated = true

static func _add_poi(id: String, kind: String, name: String, pos: Vector3, r: float) -> Dictionary:
	var p := {"id": id, "kind": kind, "name": name, "pos": pos, "r": r}
	pois.append(p)
	return p

static func _ok_spot(p: Vector2, clear_r: float, min_v: float, road_clear: float = 0.0) -> bool:
	var m := 70.0 + clear_r
	if p.x < X_MIN + m or p.x > X_MAX - m or p.y < Z_MIN + m or p.y > Z_MAX - m:
		return false
	if p.distance_to(v2(VILLAGE)) < min_v:
		return false
	for q in pois:
		if p.distance_to(v2(q["pos"])) < q["r"] + clear_r + 14.0:
			return false
	if not DUNGEON_RECTS.is_empty() and dungeon_dist(p.x, p.y) < clear_r + 26.0:
		return false
	if road_clear > 0.0:
		for rd in roads:
			if poly_dist(p, rd["pts"]) < road_clear:
				return false
	return true

static func _pick(rng: RandomNumberGenerator, dmin: float, dmax: float, clear_r: float, min_v: float, road_clear: float = 0.0) -> Vector3:
	for i in 400:
		var a := rng.randf() * TAU
		var dd := rng.randf_range(dmin, dmax)
		var p := v2(VILLAGE) + Vector2(cos(a), sin(a)) * dd
		if _ok_spot(p, clear_r, min_v, road_clear):
			return Vector3(p.x, 0, p.y)
	# relax: anywhere valid
	for i in 600:
		var p := Vector2(rng.randf_range(X_MIN + 90, X_MAX - 90), rng.randf_range(Z_MIN + 90, Z_MAX - 90))
		if _ok_spot(p, clear_r * 0.6, min_v * 0.8):
			return Vector3(p.x, 0, p.y)
	return Vector3.INF

static func _place_pois(rng: RandomNumberGenerator) -> void:
	DUNGEON_RECTS = []
	VILLAGE = Vector3(snappedf(rng.randf_range(-36, 36), 4.0), 0, snappedf(rng.randf_range(-36, 36), 4.0))
	_add_poi("village", "village", "Hearthvale", VILLAGE, 46.0)
	# --- the crypt: far out, extending away from the village
	for i in 300:
		var a := rng.randf() * TAU
		var dd := rng.randf_range(230, 290)
		var e := v2(VILLAGE) + Vector2(cos(a), sin(a)) * dd
		e = Vector2(snappedf(e.x, 4.0), snappedf(e.y, 4.0))
		var dir := (e - v2(VILLAGE)).normalized()
		var k := 0
		if abs(dir.x) > abs(dir.y):
			k = 1 if dir.x > 0 else 3
		else:
			k = 0 if dir.y < 0 else 2
		CRYPT = Vector3(e.x, 0, e.y)
		crypt_rot = k
		crypt_basis = Basis(Vector3.UP, -k * PI * 0.5)
		var rects := []
		var ok := true
		for r in CRYPT_TEMPLATE:
			var a1 := cw(r[0], r[1])
			var b1 := cw(r[2], r[3])
			var rr := [min(a1.x, b1.x), min(a1.z, b1.z), max(a1.x, b1.x), max(a1.z, b1.z)]
			if rr[0] < X_MIN + 80 or rr[2] > X_MAX - 80 or rr[1] < Z_MIN + 80 or rr[3] > Z_MAX - 80:
				ok = false
			rects.append(rr)
		if ok:
			DUNGEON_RECTS = rects
			break
	if DUNGEON_RECTS.is_empty():
		CRYPT = Vector3(0, 0, -240)
		crypt_rot = 0
		crypt_basis = Basis.IDENTITY
		for r in CRYPT_TEMPLATE:
			var a1 := cw(r[0], r[1])
			var b1 := cw(r[2], r[3])
			DUNGEON_RECTS.append([min(a1.x, b1.x), min(a1.z, b1.z), max(a1.x, b1.x), max(a1.z, b1.z)])
	_add_poi("crypt", "crypt", "Hollowmere Crypt", CRYPT, 30.0)
	_place_coast(rng)
	# --- major danger areas
	CAMP = _pick(rng, 160, 240, 34, SAFE_R + 80)
	_add_poi("goblins", "goblins", "Goblin Village", CAMP, 34.0)
	var bear := _pick(rng, 170, 300, 22, SAFE_R + 80)
	_add_poi("bearcave", "bearcave", "Bear Cave", bear, 22.0)
	var troll := _pick(rng, 180, 300, 24, SAFE_R + 90)
	_add_poi("trolls", "trolls", "Troll Camp", troll, 24.0)
	var were := _pick(rng, 190, 310, 30, SAFE_R + 100)
	_add_poi("werewolves", "werewolves", "Moonfell Hollow", were, 30.0)
	# --- the village block is a fixed prefab: plot to the east, windmill south-west and three
	# gates (north, west, south) where roads leave between the houses
	PLOT_CENTER = VILLAGE + Vector3(44, 0, 6)
	_add_poi("plot", "plot", "Your Plot", PLOT_CENTER, 22.0)
	WINDMILL = VILLAGE + Vector3(-30, 0, 30)
	_add_poi("windmill", "windmill", "", WINDMILL, 10.0)
	_add_road_raw(PackedVector2Array([v2(VILLAGE) + Vector2(10, 4), v2(VILLAGE) + Vector2(22, 5), v2(VILLAGE) + Vector2(30, 6)]), 0.55)
	# --- roads: crypt first, the rest branch off the nearest road outside the village
	_add_road(rng, _gate_for(v2(crypt_outside())), v2(crypt_outside()) + (v2(crypt_outside()) - v2(CRYPT)).normalized() * 4.0, 1.0, true)
	for id in ["goblins", "trolls", "werewolves", "bearcave"]:
		var target := v2(poi(id)["pos"])
		var gate := _gate_for(target)
		var start: Vector2 = gate[1]
		var best := target.distance_to(start) - 40.0
		var from_road := false
		for rd in roads:
			for q in rd["pts"]:
				if q.distance_to(v2(VILLAGE)) > SAFE_R and target.distance_to(q) < best:
					best = target.distance_to(q)
					start = q
					from_road = true
		if from_road:
			_add_road(rng, [start, start], target, 1.0 if id == "goblins" else 0.75, false)
		else:
			_add_road(rng, gate, target, 1.0 if id == "goblins" else 0.75, true)
	# --- a lake somewhere in the meadows, with a lane from the nearest gate
	LAKE = Vector3.INF
	for i in 500:
		var a := rng.randf() * TAU
		var r := rng.randf_range(20, 28) if i < 300 else 18.0
		var p := v2(VILLAGE) + Vector2(cos(a), sin(a)) * rng.randf_range(88, 126)
		if p.distance_to(v2(PLOT_CENTER)) < r + 34 or p.distance_to(v2(WINDMILL)) < r + 20:
			continue
		if _ok_spot(p, r, 0.0, r + 14.0):
			LAKE = Vector3(p.x, 0, p.y)
			LAKE_R = r
			break
	if LAKE == Vector3.INF:
		LAKE = Vector3(X_MAX - 120, 0, Z_MAX - 120)
		LAKE_R = 18.0
	_add_poi("lake", "lake", "Mirror Lake", LAKE, LAKE_R + 8.0)
	var lg := _gate_for(v2(LAKE))
	_add_road(rng, lg, v2(LAKE) - (v2(LAKE) - lg[1]).normalized() * (LAKE_R + 2.0), 0.5, true)
	# --- wildlife and lesser dangers
	for i in 3:
		var p := _pick(rng, 120, 320, 16, SAFE_R + 50)
		if p != Vector3.INF:
			_add_poi("wolfden%d" % i, "wolfden", "Wolf Den", p, 16.0)
	var dkinds := ["d_wolves", "d_goblins", "d_bear", "d_troll", "d_wolves", "d_goblins"]
	for i in 4:
		var p := _pick(rng, 130, 330, 14, SAFE_R + 50)
		if p != Vector3.INF:
			var k: String = dkinds[rng.randi() % dkinds.size()]
			var nm: String = {"d_wolves": "Wolf Pack", "d_goblins": "Goblin Scouts", "d_bear": "Bear Den", "d_troll": "Troll Lair"}[k]
			_add_poi("danger%d" % i, k, nm, p, 14.0)
	for i in 5:
		var p := _pick(rng, SAFE_R + 30, 300, 18, SAFE_R + 24)
		if p != Vector3.INF:
			_add_poi("deer%d" % i, "deer", "", p, 18.0)
	for i in 7:
		var p := _pick(rng, SAFE_R + 16, 320, 8, SAFE_R + 12)
		if p != Vector3.INF:
			_add_poi("birds%d" % i, "birds", "", p, 8.0)
	PLAYER_START = VILLAGE + Vector3(4, 0, 14)
	_place_landmarks()
	var crr := RandomNumberGenerator.new()
	crr.seed = seed_value * 29 + 1
	_coast_roads(crr)

## v0.5 landmarks: a castle, a cemetery over catacombs, a cave, two abandoned houses and a hidden
## grove. They use their own random stream so the older places keep their spots.
const LANDMARKS := [
	["castle", "Fort Varn", 230.0, 330.0, 34.0, 1.0],
	["cemetery", "Greyholm Cemetery", 120.0, 250.0, 24.0, 0.85],
	["cave", "Mossback Cave", 150.0, 300.0, 22.0, 0.75],
	["farmstead", "Abandoned Farmstead", 95.0, 210.0, 14.0, 0.6],
	["cottage", "Widow's Cottage", 110.0, 280.0, 12.0, 0.0],
	["grove", "", 170.0, 320.0, 12.0, 0.0],
]

## v0.10: Stoneford on the east coast, Wreckers' Cove further along the shore and the Saltrun, a
## river that springs at Reedford Landing and runs past Stoneford into the sea.
static func _place_coast(rng: RandomNumberGenerator) -> void:
	var cr := RandomNumberGenerator.new()
	cr.seed = seed_value * 23 + 5
	PORT = Vector3.INF
	for i in 200:
		var z := cr.randf_range(-200.0, 200.0)
		var p := Vector2(coast_x(z) - 40.0, z)
		if not DUNGEON_RECTS.is_empty() and dungeon_dist(p.x, p.y) < 90.0:
			continue
		PORT = Vector3(p.x, 0, p.y)
		break
	if PORT == Vector3.INF:
		PORT = Vector3(coast_x(0.0) - 40.0, 0, 0.0)
	_add_poi("port", "port", "Stoneford", PORT, 32.0)
	# the cove: along the shore, on whichever side has more room
	var side := -1.0 if PORT.z > 0.0 else 1.0
	COVE = Vector3.INF
	for i in 200:
		var z := PORT.z + side * cr.randf_range(120.0, 190.0)
		var p := Vector2(coast_x(z) - 24.0, z)
		if absf(z) > 300.0 or (not DUNGEON_RECTS.is_empty() and dungeon_dist(p.x, p.y) < 60.0):
			continue
		COVE = Vector3(p.x, 0, p.y)
		break
	if COVE == Vector3.INF:
		COVE = Vector3(coast_x(PORT.z + side * 150.0) - 24.0, 0, PORT.z + side * 150.0)
	_add_poi("cove", "cove", "Wreckers' Cove", COVE, 22.0)
	# the river: mouth on the far side of the port from the cove, spring 130-150 m inland
	var best := PackedVector2Array()
	var best_h := 1e9
	for t in 48:
		var rs := -side if t < 32 else side
		var mz := PORT.z + rs * 62.0
		if absf(mz) > 320.0:
			continue
		var mouth := Vector2(coast_x(mz) + 12.0, mz)
		var src := Vector2(mouth.x - cr.randf_range(125.0, 155.0), clampf(mz + cr.randf_range(-50.0, 50.0), -290.0, 290.0))
		if absf(src.y - COVE.z) < 40.0 or absf(mz - COVE.z) < 50.0:
			continue
		if src.distance_to(v2(VILLAGE)) < SAFE_R + 60.0:
			continue
		if not DUNGEON_RECTS.is_empty() and dungeon_dist(src.x, src.y) < 50.0:
			continue
		var ph := cr.randf() * TAU
		var pts := PackedVector2Array()
		var n := int(src.distance_to(mouth) / 4.0)
		var perp := (mouth - src).orthogonal().normalized()
		var ok := true
		for k in n + 1:
			var f := float(k) / n
			var q := src.lerp(mouth, f) + perp * sin(f * PI * 2.4 + ph) * 13.0 * (1.0 - f * 0.6)
			if not DUNGEON_RECTS.is_empty() and dungeon_dist(q.x, q.y) < 30.0:
				ok = false
				break
			pts.append(q)
		if not ok:
			continue
		# prefer low ground (the base noise only; the grids aren't built yet)
		var hs := 0.0
		for q in pts:
			hs += _ne.get_noise_2d(q.x, q.y) + 0.5 * _n2.get_noise_2d(q.x, q.y)
		if hs < best_h:
			best_h = hs
			best = pts
	if best.is_empty():
		var fz := PORT.z - side * 62.0
		var fm := Vector2(coast_x(fz) + 12.0, fz)
		for k in 36:
			best.append(fm - Vector2(140.0 - k * 4.0, 0.0))
	RIVER_PTS = best
	REEDFORD = Vector3(best[0].x, 0, best[0].y)
	for k in range(0, best.size(), 6):
		_add_poi("river%d" % k, "river", "", Vector3(best[k].x, 0, best[k].y), 12.0)
	_add_poi("reedford", "reedford", "Reedford Landing", REEDFORD + Vector3((best[0] - best[3]).normalized().x * 10.0, 0, (best[0] - best[3]).normalized().y * 10.0), 12.0)

## v0.10: roads to Stoneford, the cove and Reedford Landing (after every other road, so they branch).
static func _coast_roads(rng: RandomNumberGenerator) -> void:
	for id in ["port", "cove", "reedford"]:
		var target := v2(poi(id)["pos"])
		var stop := target + Vector2(-1, 0) * (float(poi(id)["r"]) * 0.4)
		var gate := _gate_for(target)
		var start: Vector2 = gate[1]
		var bd := target.distance_to(start) - 30.0
		var from_road := false
		for rd in roads:
			for rq in rd["pts"]:
				if rq.distance_to(v2(VILLAGE)) > SAFE_R and target.distance_to(rq) < bd and absf(rq.x) < 330.0:
					bd = target.distance_to(rq)
					start = rq
					from_road = true
		if from_road:
			_add_road(rng, [start, start], stop, 1.0 if id == "port" else 0.7, false)
		else:
			_add_road(rng, gate, stop, 1.0 if id == "port" else 0.7, true)

static func in_interior(p: Vector3) -> bool:
	return p.x > 1000.0

static func _place_landmarks() -> void:
	var lr := RandomNumberGenerator.new()
	lr.seed = seed_value * 17 + 3
	for d in LANDMARKS:
		var p := _pick(lr, d[2], d[3], d[4], SAFE_R + 40)
		if p == Vector3.INF:
			continue
		var q := _add_poi("lm_" + d[0], d[0], d[1], p, d[4])
		if d[0] == "grove":
			q["hidden"] = true
		if float(d[5]) <= 0.0:
			continue
		# a track from the nearest road (or gate) to the landmark's door
		var target := v2(p)
		var gate := _gate_for(target)
		var start: Vector2 = gate[1]
		var best := target.distance_to(start) - 40.0
		var from_road := false
		for rd in roads:
			for rq in rd["pts"]:
				if rq.distance_to(v2(VILLAGE)) > SAFE_R and target.distance_to(rq) < best:
					best = target.distance_to(rq)
					start = rq
					from_road = true
		var stop := target + (start - target).normalized() * (float(d[4]) + 4.0)
		if from_road:
			_add_road(lr, [start, start], stop, d[5], false)
		else:
			_add_road(lr, gate, stop, d[5], true)

## Village gates: [inner point, outer point] relative to the village centre.
const GATES := [[Vector2(2, -14), Vector2(3, -46)], [Vector2(-10, 8), Vector2(-46, 22)], [Vector2(6, 14), Vector2(5, 48)]]

static func _gate_for(target: Vector2) -> Array:
	var best: Array = []
	var bd := 1e9
	for g in GATES:
		var outer: Vector2 = v2(VILLAGE) + g[1]
		var d := outer.distance_to(target)
		if d < bd:
			bd = d
			best = [v2(VILLAGE) + g[0], outer]
	return best

static func _add_road_raw(pts: PackedVector2Array, w: float) -> void:
	var out := PackedVector2Array()
	for i in pts.size() - 1:
		var n := maxi(1, int(ceil(pts[i].distance_to(pts[i + 1]) / 4.0)))
		for j in n:
			out.append(pts[i].lerp(pts[i + 1], float(j) / n))
	out.append(pts[-1])
	roads.append({"pts": out, "w": w})

## Road from a gate ([inner, outer]) to b: a straight lane out of the village, then a wandering track.
static func _add_road(rng: RandomNumberGenerator, gate: Array, b: Vector2, w: float, lane: bool) -> void:
	var a: Vector2 = gate[1]
	var pts := [a, b]
	var levels := 4 if a.distance_to(b) > 120 else 3
	for level in levels:
		var np := [pts[0]]
		for i in pts.size() - 1:
			var p0: Vector2 = pts[i]
			var p1: Vector2 = pts[i + 1]
			var mid := (p0 + p1) * 0.5
			var perp := (p1 - p0).orthogonal().normalized()
			mid += perp * rng.randf_range(-0.16, 0.16) * p0.distance_to(p1)
			# keep roads out of the crypt itself
			if not DUNGEON_RECTS.is_empty() and dungeon_dist(mid.x, mid.y) < 8.0:
				mid = (p0 + p1) * 0.5
			np.append(mid)
			np.append(p1)
		pts = np
	if lane:
		pts.push_front(gate[0])
	# resample to ~4 m
	var out := PackedVector2Array()
	for i in pts.size() - 1:
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[i + 1]
		var n := maxi(1, int(ceil(p0.distance_to(p1) / 4.0)))
		for j in n:
			out.append(p0.lerp(p1, float(j) / n))
	out.append(pts[-1])
	roads.append({"pts": out, "w": w})

# forced-biome influence on a coarse 8 m grid
const CG := 8.0
const CN := 101

static func _coarse(kinds: Dictionary) -> PackedFloat32Array:
	var g := PackedFloat32Array()
	g.resize(CN * CN)
	for p in pois:
		if not kinds.has(p["kind"]):
			continue
		var rad: float = kinds[p["kind"]]
		var c := v2(p["pos"])
		var i0 := clampi(int((c.x - rad - 30 - X_MIN) / CG), 0, CN - 1)
		var i1 := clampi(int((c.x + rad + 30 - X_MIN) / CG) + 1, 0, CN - 1)
		var j0 := clampi(int((c.y - rad - 30 - Z_MIN) / CG), 0, CN - 1)
		var j1 := clampi(int((c.y + rad + 30 - Z_MIN) / CG) + 1, 0, CN - 1)
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var q := Vector2(X_MIN + i * CG, Z_MIN + j * CG)
				var v := smooth(rad + 26.0, rad, q.distance_to(c))
				g[j * CN + i] = max(g[j * CN + i], v)
	return g

static func _cs(g: PackedFloat32Array, x: float, z: float) -> float:
	var fx := clampf((x - X_MIN) / CG, 0.0, CN - 1.001)
	var fz := clampf((z - Z_MIN) / CG, 0.0, CN - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var i := iz * CN + ix
	return lerpf(lerpf(g[i], g[i + 1], tx), lerpf(g[i + CN], g[i + CN + 1], tx), tz)

static func _build_grids(rng: RandomNumberGenerator) -> void:
	var total := N * N
	heights = PackedFloat32Array()
	heights.resize(total)
	biome = PackedByteArray()
	biome.resize(total)
	tint = PackedColorArray()
	tint.resize(total)
	road_d = PackedFloat32Array()
	road_d.resize(total)
	road_d.fill(99.0)
	var road_h := PackedFloat32Array()
	road_h.resize(total)
	_dirt = PackedFloat32Array()
	_dirt.resize(total)
	_rock = PackedFloat32Array()
	_rock.resize(total)
	var fh := _coarse({"crypt": 60.0, "bearcave": 40.0, "trolls": 40.0, "d_troll": 20.0, "d_bear": 20.0})
	var fd := _coarse({"werewolves": 60.0, "wolfden": 26.0})
	var fm := _coarse({"village": 110.0, "deer": 22.0, "lake": 10.0, "plot": 20.0})
	var fc := _coarse({"goblins": 16.0, "deer": 8.0, "wolfden": 6.0})   # clearings: no marsh pools / hills
	var vx := VILLAGE.x
	var vz := VILLAGE.z
	var c_meadow := Color(0.86, 0.95, 0.72)
	var c_forest := Color(0.78, 0.9, 0.64)
	var c_deep := Color(0.56, 0.7, 0.5)
	var c_hills := Color(0.9, 0.88, 0.68)
	var c_marsh := Color(0.66, 0.7, 0.46)
	for iz in N:
		var z := Z_MIN + iz * STEP
		for ix in N:
			var x := X_MIN + ix * STEP
			var i := iz * N + ix
			var n1 := _n1.get_noise_2d(x, z)
			var n2 := _n2.get_noise_2d(x, z)
			var e := _ne.get_noise_2d(x, z)
			var m := _nm.get_noise_2d(x, z)
			var nd := _nd.get_noise_2d(x, z)
			var dv := sqrt((x - vx) * (x - vx) + (z - vz) * (z - vz))
			var f_m := _cs(fm, x, z)
			var f_c := _cs(fc, x, z)
			var meadow_w := clampf(smooth(150.0, 100.0, dv + n1 * 24.0) + f_m, 0.0, 1.0)
			var hills_w := clampf(smooth(0.16, 0.4, e) + _cs(fh, x, z), 0.0, 1.0) * (1.0 - meadow_w) * (1.0 - f_c * 0.8)
			var marsh_w := smooth(0.2, 0.36, m) * (1.0 - hills_w) * (1.0 - meadow_w) * (1.0 - f_c) * smooth(150.0, 210.0, dv)
			var deep_w := clampf(smooth(0.04, 0.26, nd) + _cs(fd, x, z), 0.0, 1.0) * (1.0 - meadow_w) * (1.0 - marsh_w)
			var h := n1 * 2.0 + n2 * 5.0 + 1.6
			h += hills_w * (11.0 + abs(n2) * 10.0) + smooth(0.4, 0.7, e) * 10.0 * (1.0 - meadow_w)
			if marsh_w > 0.0:
				var pool := -1.6 if (n1 > 0.12 and marsh_w > 0.6) else 0.0
				h = lerpf(h, 0.3 + n1 * 0.4 + pool, marsh_w)
			elif h < 0.4:
				h = 0.4 + (h - 0.4) * 0.12
			# v0.10: no mountain wall on the east side - the land runs down to the sea there
			var edge: float = min(x - X_MIN, min(z - Z_MIN, Z_MAX - z))
			h += smooth(64.0, 0.0, edge) * (30.0 + n1 * 10.0)
			h = lerpf(h, n1 * 0.25, smooth(64.0, 30.0, dv))
			var sd := x - coast_x(z)
			if sd > -40.0:
				var beach := lerpf(1.1, -1.0, smooth(-30.0, 0.0, sd)) + n1 * 0.2
				if sd > 0.0:
					beach = -1.0 - smooth(0.0, 50.0, sd) * 8.0 + n1 * 0.6
				h = lerpf(h, beach, smooth(-40.0, -16.0, sd))
			heights[i] = h
			var b := Biome.FOREST
			var best := 0.4
			if meadow_w > best:
				b = Biome.MEADOW
				best = meadow_w
			if hills_w > best:
				b = Biome.HILLS
				best = hills_w
			if marsh_w > best:
				b = Biome.MARSH
				best = marsh_w
			if deep_w > best:
				b = Biome.DEEP
			biome[i] = b
			var forest_w := clampf(1.0 - meadow_w - hills_w - marsh_w - deep_w, 0.0, 1.0)
			var col := c_meadow * meadow_w + c_forest * forest_w + c_deep * deep_w + c_hills * hills_w + c_marsh * marsh_w
			var ws := meadow_w + forest_w + deep_w + hills_w + marsh_w
			tint[i] = col / max(ws, 0.01)
			if x - coast_x(z) > -18.0:
				tint[i] = tint[i].lerp(Color(1.05, 0.98, 0.78), smooth(-18.0, -8.0, x - coast_x(z)))
			_dirt[i] = clampf((0.22 + n1 * 0.9) * (forest_w + deep_w * 1.4), 0.0, 0.8) + marsh_w * 0.55 + f_c * 0.5
			_rock[i] = hills_w * 0.35 + smooth(40.0, 10.0, edge) * 0.6
			if sd > -20.0:
				_dirt[i] = max(_dirt[i], smooth(-20.0, -8.0, sd) * 0.7)
				_rock[i] *= smooth(-6.0, -20.0, sd)
	# --- POI stamps: flat clearings
	for p in pois:
		var k: String = p["kind"]
		if k in ["village", "lake", "crypt", "plot", "windmill", "birds", "river", "port", "cove"]:
			continue
		var c := v2(p["pos"])
		var target := clampf(height(c.x, c.y), 0.6, 14.0)
		var rad: float = p["r"]
		_stamp(c, rad + 14.0, func(i, x, z, d):
			var n := _n1.get_noise_2d(x * 2.0, z * 2.0)
			heights[i] = lerpf(heights[i], target + n * 0.3, smooth(rad + 14.0, rad * 0.7, d)))
		p["pos"] = Vector3(c.x, target, c.y)
	# v0.10: Stoneford sits on a flat terrace above the beach; its quay drops to the water
	var pc := v2(PORT)
	_stamp(pc, 56.0, func(i, x, z, d):
		var sd2: float = x - coast_x(z)
		var w: float = smooth(56.0, 36.0, d) * smooth(-2.0, -14.0, sd2)
		heights[i] = lerpf(heights[i], 1.3 + _n1.get_noise_2d(x * 2.0, z * 2.0) * 0.12, w))
	PORT.y = 1.3
	# windmill knoll
	_stamp(v2(WINDMILL), 16.0, func(i, x, z, d): heights[i] += smooth(14.0, 2.0, d) * 2.2)
	# the plot: perfectly flat square
	var pr := plot_rect().grow(2.0)
	_stamp(v2(PLOT_CENTER), 40.0, func(i, x, z, d):
		var pdx: float = max(max(pr.position.x - x, x - pr.end.x), 0.0)
		var pdz: float = max(max(pr.position.y - z, z - pr.end.y), 0.0)
		heights[i] = lerpf(heights[i], 0.0, smooth(14.0, 0.0, sqrt(pdx * pdx + pdz * pdz))))
	# lake bowl
	_stamp(v2(LAKE), LAKE_R + 12.0, func(i, x, z, d):
		var dl: float = d + _n1.get_noise_2d(x, z) * 4.0
		heights[i] = lerpf(heights[i], -3.6, smooth(LAKE_R + 8.0, LAKE_R - 6.0, dl))
		_dirt[i] = max(_dirt[i], smooth(LAKE_R + 2.0, LAKE_R - 4.0, dl) * 0.9))
	# crypt mound: the ground around the crypt sits at the entrance height
	crypt_top = clampf(height(CRYPT.x, CRYPT.z), WATER_Y + CRYPT_DEPTH + 1.2, 10.0)
	crypt_floor = crypt_top - CRYPT_DEPTH
	var cc := v2(cw(0, -52))
	_stamp(cc, 110.0, func(i, x, z, d):
		var dd := dungeon_dist(x, z)
		var dd2 := v2(CRYPT).distance_to(Vector2(x, z))
		var t: float = max(smooth(34.0, 8.0, dd), smooth(30.0, 14.0, dd2))
		heights[i] = lerpf(heights[i], crypt_top + _n1.get_noise_2d(x, z) * 0.25, t)
		_rock[i] = max(_rock[i], smooth(26.0, 6.0, dd) * 0.45))
	# --- roads: smoothed height profile, then cut into the land
	for rd in roads:
		var pts: PackedVector2Array = rd["pts"]
		var prof := PackedFloat32Array()
		prof.resize(pts.size())
		for j in pts.size():
			prof[j] = height(pts[j].x, pts[j].y)
		for pass_i in 3:
			var sm := prof.duplicate()
			for j in pts.size():
				var acc := 0.0
				var cnt := 0
				for o in range(-4, 5):
					var jj := clampi(j + o, 0, pts.size() - 1)
					acc += prof[jj]
					cnt += 1
				sm[j] = acc / cnt
			prof = sm
		var w: float = rd["w"]
		for j in pts.size() - 1:
			var a := pts[j]
			var b := pts[j + 1]
			var ha := prof[j]
			var hb := prof[j + 1]
			var lo := Vector2(min(a.x, b.x), min(a.y, b.y)) - Vector2(14, 14)
			var hi := Vector2(max(a.x, b.x), max(a.y, b.y)) + Vector2(14, 14)
			var i0 := clampi(int((lo.x - X_MIN) / STEP), 0, N - 1)
			var i1 := clampi(int((hi.x - X_MIN) / STEP) + 1, 0, N - 1)
			var j0 := clampi(int((lo.y - Z_MIN) / STEP), 0, N - 1)
			var j1 := clampi(int((hi.y - Z_MIN) / STEP) + 1, 0, N - 1)
			var ab := b - a
			var l2: float = max(ab.length_squared(), 0.0001)
			for gz in range(j0, j1 + 1):
				for gx in range(i0, i1 + 1):
					var q := Vector2(X_MIN + gx * STEP, Z_MIN + gz * STEP)
					var t := clampf((q - a).dot(ab) / l2, 0.0, 1.0)
					var dd := q.distance_to(a + ab * t) / w
					var gi2 := gz * N + gx
					if dd < road_d[gi2]:
						road_d[gi2] = dd
						road_h[gi2] = lerpf(ha, hb, t)
	for i in total:
		var dd := road_d[i]
		if dd < 12.0:
			heights[i] = lerpf(heights[i], road_h[i], smooth(11.0, 3.5, dd))
	# --- v0.10: the Saltrun river, cut after the roads (timber bridges carry the roads over it)
	if RIVER_PTS.size() > 1:
		var rb := Rect2(RIVER_PTS[0], Vector2.ZERO)
		for q in RIVER_PTS:
			rb = rb.expand(q)
		rb = rb.grow(16.0)
		var ri0 := clampi(int((rb.position.x - X_MIN) / STEP), 0, N - 1)
		var ri1 := clampi(int((rb.end.x - X_MIN) / STEP) + 1, 0, N - 1)
		var rj0 := clampi(int((rb.position.y - Z_MIN) / STEP), 0, N - 1)
		var rj1 := clampi(int((rb.end.y - Z_MIN) / STEP) + 1, 0, N - 1)
		for gz in range(rj0, rj1 + 1):
			for gx in range(ri0, ri1 + 1):
				var x := X_MIN + gx * STEP
				var z := Z_MIN + gz * STEP
				var dd := poly_dist(Vector2(x, z), RIVER_PTS) + _n1.get_noise_2d(x * 3.0, z * 3.0) * 1.2
				if dd > 15.0:
					continue
				var gi3 := gz * N + gx
				var bed := lerpf(WATER_Y - 1.5, heights[gi3], smooth(3.5, 12.0, dd))
				heights[gi3] = min(heights[gi3], bed)
				_dirt[gi3] = max(_dirt[gi3], smooth(9.0, 4.0, dd) * 0.8)
				_rock[gi3] = 0.0
	# --- the crypt pit and its stairway (after roads so nothing raises the floor)
	_stamp(cc, 120.0, func(i, x, z, d):
		if in_dungeon(x, z, 0.6):
			var l := cl(Vector3(x, 0, z))
			var h := crypt_floor
			if l.x > -5.0 and l.x < 5.0 and l.y > -RAMP_LEN - 1.0:
				h = lerpf(crypt_top, crypt_floor, clampf(-l.y / RAMP_LEN, 0.0, 1.0))
			heights[i] = h
			_dirt[i] = 0.0
			_rock[i] = 0.0)
	# --- control image: r = forest dirt, g = road, b = paving, a = rock
	var data := PackedByteArray()
	data.resize(total * 4)
	for i in total:
		var x := X_MIN + (i % N) * STEP
		var z := Z_MIN + (i / N) * STEP
		var n := _n1.get_noise_2d(x * 2.0, z * 2.0)
		var road := smooth(4.2, 2.2, road_d[i] + n * 1.2)
		var dv := sqrt((x - vx) * (x - vx) + (z - vz) * (z - vz))
		var pave := smooth(12.5, 10.5, dv + n)
		var lc := cl(Vector3(x, 0, z))
		if abs(lc.x) < 7.0 and lc.y > -1.0 and lc.y < 8.0:
			pave = max(pave, 0.8)
		if in_dungeon(x, z, 0.6):
			road = 0.0
			pave = 0.0
		data[i * 4] = int(clampf(_dirt[i], 0, 1) * 255)
		data[i * 4 + 1] = int(clampf(road, 0, 1) * 255)
		data[i * 4 + 2] = int(clampf(pave, 0, 1) * 255)
		data[i * 4 + 3] = int(clampf(_rock[i], 0, 1) * 255)
		if road > 0.4 and biome[i] == Biome.MARSH:
			biome[i] = Biome.FOREST
	control = Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, data)
	# final POI heights
	for p in pois:
		var c := v2(p["pos"])
		p["pos"] = Vector3(c.x, height(c.x, c.y), c.y)
	CAMP = poi("goblins")["pos"]

static func _stamp(c: Vector2, rad: float, f: Callable) -> void:
	var i0 := clampi(int((c.x - rad - X_MIN) / STEP), 0, N - 1)
	var i1 := clampi(int((c.x + rad - X_MIN) / STEP) + 1, 0, N - 1)
	var j0 := clampi(int((c.y - rad - Z_MIN) / STEP), 0, N - 1)
	var j1 := clampi(int((c.y + rad - Z_MIN) / STEP) + 1, 0, N - 1)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var x := X_MIN + i * STEP
			var z := Z_MIN + j * STEP
			var d := Vector2(x, z).distance_to(c)
			if d <= rad:
				f.call(j * N + i, x, z, d)
