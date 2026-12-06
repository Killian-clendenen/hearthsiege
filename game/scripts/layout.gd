class_name Layout
## Hand-authored layout of the region: where the village, plot, road, camp, lake and crypt are,
## plus the terrain height function. Everything is in metres; -Z is north.

const X_MIN := -170.0
const X_MAX := 170.0
const Z_MIN := -330.0
const Z_MAX := 150.0
const WATER_Y := -0.7

const VILLAGE := Vector3(0, 0, 0)
const PLOT_CENTER := Vector3(44, 0, 6)
const PLOT_CELLS := 7
const CELL := 4.0
const LAKE := Vector3(-58, 0, 36)
const LAKE_R := 26.0
const CAMP := Vector3(-52, 0, -122)
const WINDMILL := Vector3(-30, 0, 30)
const PLAYER_START := Vector3(4, 0, 14)
const DUNGEON_Z := -200.0

## Road polyline from the village to the crypt mouth.
const ROAD := [Vector2(0, -14), Vector2(3, -40), Vector2(8, -62), Vector2(-2, -88), Vector2(-6, -108),
	Vector2(4, -132), Vector2(10, -152), Vector2(2, -176), Vector2(0, -196)]
## Side path to the goblin camp and a lane to the player's plot, plus a lakeside path.
const CAMP_PATH := [Vector2(-5, -110), Vector2(-22, -116), Vector2(-40, -121)]
const PLOT_PATH := [Vector2(10, 4), Vector2(22, 5), Vector2(30, 6)]
const LAKE_PATH := [Vector2(-10, 8), Vector2(-24, 18), Vector2(-34, 24)]

## Crypt rooms as rects [x0, z0, x1, z1] on the 4 m grid (floor at y = 0).
const DUNGEON_RECTS := [
	[-4, -228, 4, -196],     # entrance hall
	[-16, -252, 16, -228],   # hall of the risen
	[-36, -244, -16, -236],  # west passage
	[-60, -256, -36, -224],  # ossuary
	[16, -240, 32, -232],    # east passage
	[32, -252, 52, -224],    # chapel
	[-4, -268, 4, -252],     # north passage
	[-20, -300, 20, -268],   # warden's throne room
]

static var _noise: FastNoiseLite
static var _noise2: FastNoiseLite

static func _init_noise() -> void:
	if _noise != null:
		return
	_noise = FastNoiseLite.new()
	_noise.seed = 7
	_noise.frequency = 0.012
	_noise.fractal_octaves = 4
	_noise2 = FastNoiseLite.new()
	_noise2.seed = 21
	_noise2.frequency = 0.0045
	_noise2.fractal_octaves = 3

static func noise(x: float, z: float) -> float:
	_init_noise()
	return _noise.get_noise_2d(x, z)

static func seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)

static func poly_dist(p: Vector2, pts: Array) -> float:
	var d := 1e9
	for i in pts.size() - 1:
		d = min(d, seg_dist(p, pts[i], pts[i + 1]))
	return d

static func road_dist(x: float, z: float) -> float:
	return poly_dist(Vector2(x, z), ROAD)

static func path_dist(x: float, z: float) -> float:
	var p := Vector2(x, z)
	return min(poly_dist(p, CAMP_PATH), min(poly_dist(p, PLOT_PATH), poly_dist(p, LAKE_PATH)))

static func in_dungeon(x: float, z: float, margin: float = 0.0) -> bool:
	for r in DUNGEON_RECTS:
		if x > r[0] - margin and x < r[2] + margin and z > r[1] - margin and z < r[3] + margin:
			return true
	return false

static func dungeon_dist(x: float, z: float) -> float:
	var d := 1e9
	for r in DUNGEON_RECTS:
		var dx: float = max(max(r[0] - x, x - r[2]), 0.0)
		var dz: float = max(max(r[1] - z, z - r[3]), 0.0)
		d = min(d, sqrt(dx * dx + dz * dz))
	return d

static func plot_rect() -> Rect2:
	var half := PLOT_CELLS * CELL * 0.5
	return Rect2(PLOT_CENTER.x - half, PLOT_CENTER.z - half, half * 2, half * 2)

static func smooth(e0: float, e1: float, x: float) -> float:
	return smoothstep(e0, e1, x)

## Raw terrain height (before sampling into the heightmap).
static func height(x: float, z: float) -> float:
	_init_noise()
	var n := _noise.get_noise_2d(x, z)
	var n2 := _noise2.get_noise_2d(x, z)
	var h := n * 2.2 + n2 * 7.0 + 1.5
	# rim mountains keep the player in the valley
	var edge: float = min(min(x - X_MIN, X_MAX - x), Z_MAX - z)
	h += smooth(36.0, 0.0, edge) * (26.0 + n * 8.0)
	# west and east ridges along the forest
	h += smooth(70.0, 120.0, abs(x)) * 14.0 * smooth(-10.0, -60.0, z)
	# no accidental ponds: soften anything that dips toward the water line
	if h < 0.4:
		h = 0.4 + (h - 0.4) * 0.12
	# village basin
	var dv := Vector2(x, z).distance_to(Vector2(VILLAGE.x, VILLAGE.z))
	h = lerp(h, 0.0 + n * 0.25, smooth(46.0, 22.0, dv))
	# windmill knoll
	h += smooth(14.0, 2.0, Vector2(x, z).distance_to(Vector2(WINDMILL.x, WINDMILL.z))) * 2.2
	# the plot: perfectly flat square
	var pr := plot_rect().grow(2.0)
	var pdx: float = max(max(pr.position.x - x, x - pr.end.x), 0.0)
	var pdz: float = max(max(pr.position.y - z, z - pr.end.y), 0.0)
	var pd := sqrt(pdx * pdx + pdz * pdz)
	h = lerp(h, 0.0, smooth(14.0, 0.0, pd))
	# lake bowl
	var dl := Vector2(x, z).distance_to(Vector2(LAKE.x, LAKE.z)) + n * 4.0
	h = lerp(h, -3.6, smooth(LAKE_R + 8.0, LAKE_R - 6.0, dl))
	# goblin camp clearing
	var dc := Vector2(x, z).distance_to(Vector2(CAMP.x, CAMP.z))
	h = lerp(h, 0.8 + n * 0.3, smooth(32.0, 16.0, dc))
	# roads are cut into the land
	var dr := road_dist(x, z)
	var road_h := n * 0.5
	if z < -170:
		road_h = 0.0
	h = lerp(h, road_h, smooth(11.0, 3.5, dr))
	var dp := path_dist(x, z)
	h = lerp(h, n * 0.4 + 0.2, smooth(7.0, 2.0, dp) * (0.0 if dc < 18.0 else 1.0))
	# the crags and the crypt
	if z < -168:
		var plateau = 5.2 + abs(n) * 0.6
		var dd := dungeon_dist(x, z)
		var mount = plateau + smooth(4.0, 44.0, dd) * (24.0 + n * 10.0)
		var t := smooth(-168.0, -200.0, z)
		h = lerp(h, mount, t)
		if in_dungeon(x, z, 0.6):
			h = 0.0
	return h

## Ground "control" weights at a point: x = forest dirt, y = dirt road, z = village paving.
static func ground_weights(x: float, z: float) -> Vector3:
	var n := noise(x * 2.0, z * 2.0)
	var dirt := 0.0
	if z < -24:
		dirt = clampf(0.25 + n * 0.9, 0.0, 0.8)
	var dc := Vector2(x, z).distance_to(Vector2(CAMP.x, CAMP.z))
	dirt = max(dirt, smooth(20.0, 8.0, dc + n * 5.0))
	var dl := Vector2(x, z).distance_to(Vector2(LAKE.x, LAKE.z))
	dirt = max(dirt, smooth(LAKE_R + 2.0, LAKE_R - 4.0, dl + n * 3.0) * 0.9)
	var road := smooth(4.2, 2.2, road_dist(x, z) + n * 1.2)
	road = max(road, smooth(2.6, 1.2, path_dist(x, z) + n * 0.8))
	var dv := Vector2(x, z).distance_to(Vector2(VILLAGE.x, VILLAGE.z))
	var pave := smooth(12.5, 10.5, dv + n * 1.0)
	if z > -200 and z < -192 and abs(x) < 7:
		pave = max(pave, 0.8)
	return Vector3(dirt, road, pave)
