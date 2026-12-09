class_name Sea
extends RefCounted
## v0.10: the open sea east of the vale and the island out on it. The island and the waters around
## it live far west of the map (x < -1000) so they never overlap the vale or the interiors.

const ISLAND := Vector3(-1700.0, 0.0, 0.0)
const ISLAND_R := 78.0            # mean shoreline radius
const SEA_HALF := 520.0           # half-size of the island's sea area
const DOCK_DIR := Vector2(0, 1)   # the island's jetty points south (+z)

static var _n: FastNoiseLite
static var _n2: FastNoiseLite

static func _noise() -> void:
	if _n == null:
		_n = FastNoiseLite.new()
		_n.seed = 4242
		_n.frequency = 0.018
		_n.fractal_octaves = 3
		_n2 = FastNoiseLite.new()
		_n2.seed = 777
		_n2.frequency = 0.006

static func in_island_area(p: Vector3) -> bool:
	return p.x < -1000.0

## Shoreline radius in a direction (a lumpy, bay-cut outline).
static func shore_r(x: float, z: float) -> float:
	_noise()
	var a := atan2(z - ISLAND.z, x - ISLAND.x)
	var r := ISLAND_R + sin(a * 3.0 + 0.7) * 10.0 + _n2.get_noise_2d(cos(a) * 100.0, sin(a) * 100.0) * 16.0
	# a sheltered bay on the jetty side
	var bay := Vector2(cos(a), sin(a)).dot(DOCK_DIR)
	r -= smoothstep(0.85, 1.0, bay) * 16.0
	return r

static func island_height(x: float, z: float) -> float:
	_noise()
	var d := Vector2(x - ISLAND.x, z - ISLAND.z).length()
	var sr := shore_r(x, z)
	var n := _n.get_noise_2d(x, z)
	if d > sr:
		return Layout.WATER_Y - 0.3 - smoothstep(sr, sr + 70.0, d) * 10.0 + n * 0.4
	var t := 1.0 - d / sr
	var h := lerpf(-0.9, 1.2, smoothstep(0.0, 0.12, t))
	# hills inland, with a high rocky crown in the north
	h += smoothstep(0.15, 0.6, t) * (4.0 + n * 5.0)
	var north := Vector2(x - ISLAND.x, z - ISLAND.z + 30.0).length()
	h += smoothstep(40.0, 8.0, north) * 9.0
	return h

static func island_depth(x: float, z: float) -> float:
	return Layout.WATER_Y - island_height(x, z)
