class_name BuildSystem
extends Node3D
## Snap-based house building. Lots are 4 m grids; the player's plot is editable, village houses
## are lots built with the same pieces. Handles piece meshes, ghost preview, validity, support
## rules, placement/refund and (de)serialisation of the player's house.

const CELL := 4.0
const WALL_H := 3.2
const ROOF_RISE := 2.0
const FOUND_H := 0.45
const FURN_SCALE := 0.8

const PIECES := {
	"foundation": {"name": "Stone Foundation", "cat": "Structure", "kind": "found", "cost": {"stone": 4}, "desc": "The base of every home. Walls and furniture stand on it."},
	"timber_floor": {"name": "Timber-Floored Foundation", "cat": "Structure", "kind": "found", "cost": {"stone": 3, "wood": 2}, "desc": "A foundation with a warm plank floor."},
	"floor": {"name": "Upper Floor", "cat": "Structure", "kind": "floor", "cost": {"wood": 4}, "desc": "A plank floor resting on the walls below (upper storey)."},
	"wall": {"name": "Timber Wall", "cat": "Structure", "kind": "wall", "cost": {"wood": 3}, "desc": "Half-timbered plaster wall."},
	"stone_wall": {"name": "Stone Wall", "cat": "Structure", "kind": "wall", "cost": {"stone": 4}, "desc": "Sturdy fieldstone wall."},
	"window_wall": {"name": "Window Wall", "cat": "Structure", "kind": "wall", "cost": {"wood": 3}, "desc": "Timber wall with a glazed window."},
	"door_wall": {"name": "Doorway", "cat": "Structure", "kind": "wall", "cost": {"wood": 2}, "desc": "Timber wall with an opening for a door."},
	"door": {"name": "Door", "cat": "Structure", "kind": "door", "cost": {"wood": 2, "gold": 10}, "desc": "Hangs in a doorway. Click it to open and close."},
	"roof": {"name": "Roof", "cat": "Structure", "kind": "roof", "cost": {"wood": 3}, "desc": "Tiled roof slope on top of the walls. R rotates the slope."},
	"gable": {"name": "Gable End", "cat": "Structure", "kind": "gable", "cost": {"wood": 2}, "desc": "Closes the triangle under a roof slope. R flips it."},
	"stairs": {"name": "Stairs", "cat": "Structure", "kind": "stairs", "cost": {"wood": 5}, "desc": "Climb to an upper floor. R rotates."},
	"bed": {"name": "Bed", "cat": "Furniture", "kind": "free", "cost": {"wood": 6, "gold": 20}, "desc": "Sleep until morning and wake here if you fall.", "model": ["furniture", "bed_double_A"]},
	"fireplace": {"name": "Fireplace", "cat": "Furniture", "kind": "free", "cost": {"stone": 8}, "desc": "A stone hearth with a crackling fire.", "size": Vector3(2.4, 3.4, 1.3)},
	"chest": {"name": "Storage Chest", "cat": "Furniture", "kind": "free", "cost": {"wood": 4}, "desc": "Stores up to 24 items safely at home.", "model": ["dungeon", "chest"]},
	"bench": {"name": "Crafting Bench", "cat": "Furniture", "kind": "free", "cost": {"wood": 5, "stone": 2}, "desc": "Craft potions and gear from your materials.", "model": ["dungeon", "table_long_decorated_A"]},
	"salvage": {"name": "Dismantling Bench", "cat": "Outdoors", "kind": "free", "outdoor": true, "cost": {"wood": 6, "stone": 4, "gold": 15}, "desc": "Break crafted gear back down: about half of its main material (at least 1) and half of the rest.", "size": Vector3(2.0, 1.2, 1.1)},
	"table": {"name": "Table", "cat": "Furniture", "kind": "free", "cost": {"wood": 3}, "desc": "A sturdy oak table.", "model": ["furniture", "table_medium"]},
	"chair": {"name": "Chair", "cat": "Furniture", "kind": "free", "cost": {"wood": 1}, "desc": "Sit a spell.", "model": ["furniture", "chair_A_wood"]},
	"shelf": {"name": "Bookshelf", "cat": "Furniture", "kind": "free", "cost": {"wood": 3}, "desc": "Shelves of books and trinkets.", "model": ["furniture", "shelf_B_large_decorated"]},
	"cabinet": {"name": "Cabinet", "cat": "Furniture", "kind": "free", "cost": {"wood": 3}, "desc": "A decorated cabinet.", "model": ["furniture", "cabinet_medium_decorated"]},
	"rug": {"name": "Rug", "cat": "Decor", "kind": "free", "cost": {"gold": 12}, "desc": "A striped wool rug.", "model": ["furniture", "rug_rectangle_stripes_A"], "flat": true},
	"lamp": {"name": "Standing Lamp", "cat": "Decor", "kind": "free", "cost": {"gold": 15}, "desc": "Warm light for long nights.", "model": ["furniture", "lamp_standing"]},
	"armchair": {"name": "Armchair", "cat": "Furniture", "kind": "free", "cost": {"wood": 2, "gold": 8}, "desc": "Comfy.", "model": ["furniture", "armchair_pillows"]},
	"barrel": {"name": "Barrel", "cat": "Decor", "kind": "free", "cost": {"wood": 2}, "desc": "For ale, or apples.", "model": ["dungeon", "barrel_large"]},
	"banner": {"name": "Banner", "cat": "Decor", "kind": "free", "cost": {"gold": 10}, "desc": "Show your colours.", "model": ["dungeon", "banner_patternA_red"]},
	"bed_single": {"name": "Single Bed", "cat": "Furniture", "kind": "free", "cost": {"wood": 4, "gold": 10}, "desc": "A narrow bed. Sleep until morning and wake here if you fall.", "model": ["furniture", "bed_single_A"]},
	"couch": {"name": "Couch", "cat": "Furniture", "kind": "free", "cost": {"wood": 4, "gold": 15}, "desc": "Room for the whole party.", "model": ["furniture", "couch_pillows"]},
	"stool": {"name": "Stool", "cat": "Furniture", "kind": "free", "cost": {"wood": 1}, "desc": "A three-legged stool.", "model": ["furniture", "chair_stool_wood"]},
	"table_small": {"name": "Side Table", "cat": "Furniture", "kind": "free", "cost": {"wood": 2}, "desc": "A small round table.", "model": ["furniture", "table_small"]},
	"table_long": {"name": "Dining Table", "cat": "Furniture", "kind": "free", "cost": {"wood": 5}, "desc": "A long table for feasts.", "model": ["furniture", "table_medium_long"]},
	"shelf_plain": {"name": "Shelves", "cat": "Furniture", "kind": "free", "cost": {"wood": 3}, "desc": "Tall open shelves.", "model": ["furniture", "shelf_A_big"]},
	"rug_oval": {"name": "Oval Rug", "cat": "Decor", "kind": "free", "cost": {"gold": 10}, "desc": "A round woven rug.", "model": ["furniture", "rug_oval_A"], "flat": true},
	"wall_torch": {"name": "Wall Torch", "cat": "Decor", "kind": "free", "cost": {"wood": 1, "gold": 4}, "desc": "A torch in an iron bracket. Place it against a wall. Click to light or snuff.", "model": ["dungeon", "torch_mounted"], "size": Vector3(0.5, 0.5, 0.5)},
	"candles": {"name": "Candles", "cat": "Decor", "kind": "free", "cost": {"gold": 6}, "desc": "Three candles. Click to light or snuff.", "model": ["dungeon", "candle_triple"]},
	"picture": {"name": "Painting", "cat": "Decor", "kind": "free", "cost": {"gold": 20}, "desc": "A framed landscape of the vale.", "model": ["furniture", "pictureframe_standing_A"]},
	"books": {"name": "Book Pile", "cat": "Decor", "kind": "free", "cost": {"gold": 8}, "desc": "Well-thumbed books.", "model": ["furniture", "book_set"]},
	"keg": {"name": "Keg", "cat": "Decor", "kind": "free", "cost": {"wood": 2}, "desc": "Cider for the cold months.", "model": ["dungeon", "keg"]},
	"crates": {"name": "Crates", "cat": "Decor", "kind": "free", "cost": {"wood": 2}, "desc": "Stacked supply crates.", "model": ["dungeon", "crates_stacked"]},
	"garden": {"name": "Garden Bed", "cat": "Outdoors", "kind": "free", "outdoor": true, "cost": {"wood": 4}, "desc": "Plant carrots, turnips, pumpkins, wheat or herbs (seeds or one of the crop). Harvest when grown.", "size": Vector3(2.6, 0.5, 1.5)},
	"campfire": {"name": "Campfire", "cat": "Outdoors", "kind": "free", "outdoor": true, "cost": {"wood": 3, "stone": 2}, "desc": "Cook meals outdoors. Works like the hearth.", "size": Vector3(1.6, 1.0, 1.6)},
	"smelter": {"name": "Smelter", "cat": "Outdoors", "kind": "free", "outdoor": true, "cost": {"stone": 14, "wood": 4}, "desc": "A clay-and-stone furnace. Smelt ore into ingots, with coal as fuel.", "size": Vector3(2.0, 2.8, 2.0)},
	"forge": {"name": "Forge & Anvil", "cat": "Outdoors", "kind": "free", "outdoor": true, "cost": {"stone": 10, "wood": 6, "gold": 40}, "desc": "Hammer ingots into weapons, armour, tools and lanterns.", "size": Vector3(2.8, 1.4, 1.6)},
	"torch_post": {"name": "Torch Post", "cat": "Outdoors", "kind": "free", "outdoor": true, "cost": {"wood": 2}, "desc": "A tall torch to light a yard or a path. Click to light or snuff.", "size": Vector3(0.5, 2.4, 0.5)},
	# ---- v0.15: base defence (outdoor, with health). Build within 20 m of a workbench.
	"workbench": {"name": "Field Workbench", "cat": "Defense", "kind": "free", "outdoor": true, "cost": {"wood": 8, "stone": 4}, "desc": "Put it down anywhere in the wilds. You can build outdoor pieces and defences within 20 m of any workbench, and craft at it. Upgrade your home tier here.", "size": Vector3(2.0, 1.2, 1.1)},
	"palisade": {"name": "Palisade", "cat": "Defense", "kind": "free", "outdoor": true, "cost": {"wood": 6}, "desc": "Sharpened logs, 4 m wide. 400 health.", "size": Vector3(4.0, 3.0, 0.7)},
	"spikes": {"name": "Spike Trap", "cat": "Defense", "kind": "free", "outdoor": true, "cost": {"wood": 4, "stone": 1}, "desc": "Stakes that bite whoever steps on them (22 damage). Wears out.", "size": Vector3(1.6, 0.3, 1.6)},
	"wood_gate": {"name": "Palisade Gate", "cat": "Defense", "kind": "free", "outdoor": true, "cost": {"wood": 10, "gold": 10}, "desc": "A double gate in a palisade. Click to open or close. 500 health. Needs a Homestead.", "size": Vector3(4.0, 3.2, 0.7)},
	"watchtower": {"name": "Watchtower", "cat": "Defense", "kind": "free", "outdoor": true, "cost": {"wood": 18, "stone": 4}, "desc": "A timber tower; guards you hire from Captain Hale man its platform with crossbows (two at a Holdfast). 700 health. Needs a Homestead.", "size": Vector3(3.0, 5.6, 3.0)},
	"rampart": {"name": "Stone Rampart", "cat": "Defense", "kind": "free", "outdoor": true, "cost": {"stone": 12}, "desc": "A thick fieldstone wall, 4 m wide. 1200 health. Needs a Holdfast.", "size": Vector3(4.0, 3.4, 1.3)},
	"bear_trap": {"name": "Bear Trap", "cat": "Defense", "kind": "free", "outdoor": true, "cost": {"stone": 2, "iron_ingot": 2}, "desc": "Iron jaws: 45 damage and a crippling limp. Needs a Holdfast.", "size": Vector3(1.2, 0.3, 1.2)},
	"iron_gate": {"name": "Iron-bound Gate", "cat": "Defense", "kind": "free", "outdoor": true, "cost": {"stone": 10, "wood": 6, "iron_ingot": 4}, "desc": "A gate of oak and iron set in stone. 1600 health. Needs a Keep.", "size": Vector3(4.0, 3.6, 1.3)},
	"stone_tower": {"name": "Stone Tower", "cat": "Defense", "kind": "free", "outdoor": true, "cost": {"stone": 30, "wood": 6, "iron_ingot": 2}, "desc": "A crenellated stone tower with room for two crossbow guards. 1800 health. Needs a Keep.", "size": Vector3(3.6, 7.0, 3.6)},
	"ballista": {"name": "Ballista", "cat": "Defense", "kind": "free", "outdoor": true, "cost": {"wood": 14, "iron_ingot": 2, "hide": 2}, "desc": "A giant crossbow on a turning mount: heavy bolts at raiders up to 40 m away - but only while a hired guard or a follower on Guard home works it. 600 health. Needs a Homestead.", "size": Vector3(2.0, 1.8, 2.4)},
	"homesite": {"name": "Homesite Stake", "cat": "Outdoors", "kind": "free", "outdoor": true, "cost": {"wood": 10, "stone": 6}, "desc": "Needs a shovel. Clears trees and rocks and levels a 20 x 20 m plot anywhere in the wilds, so you can build a new home there.", "size": Vector3(20.0, 0.4, 20.0)},
}
const HOMESITE_CELLS := 5
const YARD := 24.0            # metres around a home where outdoor pieces may go
const MAX_HOMESITES := 4
const ORDER := ["foundation", "timber_floor", "wall", "stone_wall", "window_wall", "door_wall", "door", "roof", "gable", "floor", "stairs",
	"bed", "bed_single", "fireplace", "chest", "bench", "table", "table_long", "table_small", "chair", "stool", "armchair", "couch", "shelf", "shelf_plain", "cabinet",
	"rug", "rug_oval", "lamp", "wall_torch", "candles", "picture", "books", "banner", "barrel", "keg", "crates",
	"garden", "campfire", "torch_post", "smelter", "forge", "salvage", "homesite",
	"workbench", "palisade", "wood_gate", "spikes", "watchtower", "rampart", "bear_trap", "iron_gate", "stone_tower", "ballista"]
const CATS := ["Structure", "Furniture", "Decor", "Outdoors", "Defense"]
const LIGHTS := ["lamp", "wall_torch", "candles", "torch_post"]

class BuildLot:
	var name := ""
	var origin := Vector3.ZERO   # min corner, y = top of foundations
	var w := 7
	var d := 7
	var editable := false
	var pieces := {}             # key -> BuildPiece
	var root: Node3D
	var next_free := 0
	var cutaway := false

	func contains_xz(p: Vector3, grow: float = 0.0) -> bool:
		return p.x >= origin.x - grow and p.x <= origin.x + w * 4.0 + grow and p.z >= origin.z - grow and p.z <= origin.z + d * 4.0 + grow

var lots: Array = []
var player_lot: BuildLot
var mats := {}
var ghost_mat: ShaderMaterial

# build mode state
var active := false
var current := "foundation"
var rot := 0
var build_level := 0
var ghost: Node3D
var ghost_slot := {}
var ghost_ok := false
var ghost_reason := ""
var hover_piece: BuildPiece
var cur_lot: BuildLot          # the lot the ghost is over (the plot or a homesite, v0.4)
var homesite_lots: Array = []  # editable lots levelled with a shovel
var siege: Siege               # v0.15: set by the world

func _ready() -> void:
	ghost_mat = ShaderMaterial.new()
	ghost_mat.shader = load("res://shaders/ghost.gdshader")
	mats["stone"] = Assets.pbr("stone", 0.35)
	mats["cobble"] = Assets.pbr("brick", 0.3, Color(0.85, 0.82, 0.78))
	mats["plaster"] = Assets.pbr("plaster", 0.3, Color(0.93, 0.86, 0.72))
	mats["timber"] = Assets.pbr("wood", 0.45, Color(0.42, 0.3, 0.2))
	mats["planks"] = Assets.pbr("planks", 0.28)
	mats["siding"] = Assets.pbr("siding", 0.3)
	var roofm := Assets.pbr("roof", 1.0, Color(0.92, 0.78, 0.7), false)
	roofm.uv1_scale = Vector3(2.2, 2.4, 1)
	mats["roof"] = roofm
	var thatch := Assets.pbr("thatch", 1.0, Color.WHITE, false)
	thatch.uv1_scale = Vector3(1.6, 1.8, 1)
	mats["thatch"] = thatch
	mats["iron"] = Assets.flat(Color(0.12, 0.12, 0.13), 0.5)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.55, 0.7, 0.85, 0.35)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	glass.metallic = 0.3
	glass.emission_enabled = true
	glass.emission = Color(1.0, 0.75, 0.4)
	glass.emission_energy_multiplier = 0.0
	mats["glass"] = glass

func add_lot(name_: String, corner: Vector3, w: int, d: int, editable: bool) -> BuildLot:
	var lot := BuildLot.new()
	lot.name = name_
	lot.origin = corner
	lot.w = w
	lot.d = d
	lot.editable = editable
	lot.root = Node3D.new()
	lot.root.name = "Lot_" + name_
	add_child(lot.root)
	lots.append(lot)
	return lot

# ------------------------------------------------------------------ keys & transforms
static func kind_of(id: String) -> String:
	return PIECES[id]["kind"]

func slot_key(id: String, s: Dictionary) -> String:
	norm(s)
	match kind_of(id):
		"found", "floor":
			return "G:%d:%d:%d" % [s.i, s.j, s.level]
		"roof":
			return "R:%d:%d:%d" % [s.i, s.j, s.level]
		"stairs":
			return "S:%d:%d:%d" % [s.i, s.j, s.level]
		"wall":
			return "E:%d:%d:%d:%d" % [s.i, s.j, s.side, s.level]
		"door":
			return "D:%d:%d:%d:%d" % [s.i, s.j, s.side, s.level]
		"gable":
			return "A:%d:%d:%d:%d" % [s.i, s.j, s.side, s.level]
	return "F:%d" % s.get("fid", 0)

static func norm(s: Dictionary) -> Dictionary:
	for key in ["i", "j", "side", "level", "rot"]:
		if not s.has(key):
			s[key] = 0
	return s

func slot_transform(lot: BuildLot, id: String, s: Dictionary) -> Transform3D:
	norm(s)
	var k := kind_of(id)
	var o := lot.origin
	var y: float = o.y + s.level * WALL_H
	var t := Transform3D.IDENTITY
	match k:
		"found", "floor", "stairs":
			t.origin = Vector3(o.x + s.i * CELL + CELL * 0.5, y, o.z + s.j * CELL + CELL * 0.5)
			if k == "stairs":
				t.basis = Basis(Vector3.UP, -s.rot * PI * 0.5)
		"roof":
			t.origin = Vector3(o.x + s.i * CELL + CELL * 0.5, y + WALL_H, o.z + s.j * CELL + CELL * 0.5)
			t.basis = Basis(Vector3.UP, -s.rot * PI * 0.5)
		"wall", "door", "gable":
			var yy := y + (WALL_H if k == "gable" else 0.0)
			if s.side == 0:
				t.origin = Vector3(o.x + s.i * CELL + CELL * 0.5, yy, o.z + s.j * CELL)
				t.basis = Basis(Vector3.UP, 0.0 if (k != "gable" or s.rot % 2 == 0) else PI)
			else:
				t.origin = Vector3(o.x + s.i * CELL, yy, o.z + s.j * CELL + CELL * 0.5)
				t.basis = Basis(Vector3.UP, PI * 0.5 if (k != "gable" or s.rot % 2 == 0) else -PI * 0.5)
		"free":
			t.origin = s.pos
			t.basis = Basis(Vector3.UP, s.yaw)
	return t

# ------------------------------------------------------------------ mesh construction
func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot_: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot_
	parent.add_child(mi)
	return mi

func _col_box(body: CollisionObject3D, size: Vector3, pos: Vector3, rot_: Vector3 = Vector3.ZERO) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	cs.rotation = rot_
	body.add_child(cs)

func _wall_panel(vis: Node3D, body: CollisionObject3D, x0: float, x1: float, y0: float, y1: float, mat: Material, thick: float = 0.28) -> void:
	if x1 - x0 < 0.01 or y1 - y0 < 0.01:
		return
	var size := Vector3(x1 - x0, y1 - y0, thick)
	var pos := Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, 0)
	_box(vis, size, pos, mat)
	if body:
		_col_box(body, size, pos)

func _frame(vis: Node3D, x0: float, x1: float, y0: float, y1: float, thick: float = 0.36) -> void:
	var tm: Material = mats["timber"]
	var b := 0.16
	_box(vis, Vector3(b, y1 - y0, thick), Vector3(x0 - b * 0.5, (y0 + y1) * 0.5, 0), tm)
	_box(vis, Vector3(b, y1 - y0, thick), Vector3(x1 + b * 0.5, (y0 + y1) * 0.5, 0), tm)
	_box(vis, Vector3(x1 - x0 + b * 2, b, thick), Vector3((x0 + x1) * 0.5, y1 + b * 0.5, 0), tm)
	if y0 > 0.05:
		_box(vis, Vector3(x1 - x0 + b * 2, b, thick + 0.08), Vector3((x0 + x1) * 0.5, y0 - b * 0.5, 0.04), tm)

## Builds visuals (and colliders on `body` unless ghost) for a piece in its local frame.
func build_visual(id: String, vis: Node3D, body: CollisionObject3D, piece: BuildPiece = null) -> void:
	var H := WALL_H
	var tm: Material = mats["timber"]
	match id:
		"foundation", "timber_floor":
			var h := FOUND_H + 1.0
			_box(vis, Vector3(CELL, h, CELL), Vector3(0, -h * 0.5, 0), mats["stone"])
			if body:
				_col_box(body, Vector3(CELL, h, CELL), Vector3(0, -h * 0.5, 0))
			if id == "timber_floor":
				_box(vis, Vector3(CELL - 0.02, 0.04, CELL - 0.02), Vector3(0, 0.005, 0), mats["planks"])
		"floor":
			_box(vis, Vector3(CELL, 0.18, CELL), Vector3(0, -0.09, 0), mats["planks"])
			_box(vis, Vector3(CELL, 0.22, 0.2), Vector3(0, -0.28, -1.0), tm)
			_box(vis, Vector3(CELL, 0.22, 0.2), Vector3(0, -0.28, 1.0), tm)
			if body:
				_col_box(body, Vector3(CELL, 0.2, CELL), Vector3(0, -0.1, 0))
		"wall", "window_wall", "door_wall":
			var pm: Material = mats["plaster"]
			if id == "wall":
				_wall_panel(vis, body, -2.0, 2.0, 0.0, H, pm)
				_box(vis, Vector3(4.6, 0.16, 0.34), Vector3(0, H * 0.5, 0), tm, Vector3(0, 0, atan2(H * 0.8, 3.4) * 0.6))
			elif id == "window_wall":
				var wx := 0.75
				var wy0 := 1.05
				var wy1 := 2.35
				_wall_panel(vis, body, -2.0, -wx, 0.0, H, pm)
				_wall_panel(vis, body, wx, 2.0, 0.0, H, pm)
				_wall_panel(vis, body, -wx, wx, 0.0, wy0, pm)
				_wall_panel(vis, body, -wx, wx, wy1, H, pm)
				_frame(vis, -wx, wx, wy0, wy1)
				_box(vis, Vector3(0.08, wy1 - wy0, 0.1), Vector3(0, (wy0 + wy1) * 0.5, 0), tm)
				_box(vis, Vector3(wx * 2, 0.08, 0.1), Vector3(0, (wy0 + wy1) * 0.5, 0), tm)
				var g := _box(vis, Vector3(wx * 2, wy1 - wy0, 0.03), Vector3(0, (wy0 + wy1) * 0.5, 0), mats["glass"])
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if body:
					_col_box(body, Vector3(wx * 2, wy1 - wy0, 0.1), Vector3(0, (wy0 + wy1) * 0.5, 0))
			else:
				var dx := 0.82
				var dy := 2.45
				_wall_panel(vis, body, -2.0, -dx, 0.0, H, pm)
				_wall_panel(vis, body, dx, 2.0, 0.0, H, pm)
				_wall_panel(vis, body, -dx, dx, dy, H, pm)
				_frame(vis, -dx, dx, 0.0, dy)
			# timber framing common to all timber walls
			_box(vis, Vector3(0.26, H, 0.38), Vector3(-2.0 + 0.13, H * 0.5, 0), tm)
			_box(vis, Vector3(0.26, H, 0.38), Vector3(2.0 - 0.13, H * 0.5, 0), tm)
			_box(vis, Vector3(4.0, 0.22, 0.38), Vector3(0, H - 0.11, 0), tm)
			_box(vis, Vector3(4.0, 0.26, 0.4), Vector3(0, 0.13, 0), tm)
		"stone_wall":
			_wall_panel(vis, body, -2.0, 2.0, 0.0, H, mats["cobble"], 0.42)
			_box(vis, Vector3(4.0, 0.2, 0.46), Vector3(0, H - 0.1, 0), tm)
		"door":
			var hinge := Node3D.new()
			hinge.position = Vector3(-0.8, 0, 0)
			vis.add_child(hinge)
			_box(hinge, Vector3(1.6, 2.42, 0.1), Vector3(0.8, 1.21, 0), mats["planks"])
			for yy in [0.45, 1.9]:
				_box(hinge, Vector3(1.5, 0.08, 0.13), Vector3(0.8, yy, 0), mats["iron"])
			_box(hinge, Vector3(0.08, 0.22, 0.18), Vector3(1.4, 1.15, 0), mats["iron"])
			if body:
				var lb := StaticBody3D.new()
				lb.collision_layer = 16
				lb.collision_mask = 0
				_col_box(lb, Vector3(1.6, 2.42, 0.14), Vector3(0.8, 1.21, 0))
				hinge.add_child(lb)
				if piece:
					lb.set_meta("piece", piece)
			if piece:
				piece.door_hinge = hinge
		"gable":
			var am := ArrayMesh.new()
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var tk := 0.14
			var a := Vector3(-2, 0, 0)
			var b := Vector3(2, 0, 0)
			var c := Vector3(2, ROOF_RISE, 0)
			for zz in [tk, -tk]:
				var n := Vector3(0, 0, sign(zz))
				st.set_normal(n)
				for p in ([a, b, c] if zz > 0 else [a, c, b]):
					var v: Vector3 = p + Vector3(0, 0, zz)
					st.set_uv(Vector2(v.x, -v.y) * 0.5)
					st.add_vertex(v)
			st.generate_tangents()
			st.commit(am)
			var mi := MeshInstance3D.new()
			mi.mesh = am
			mi.material_override = mats["plaster"]
			vis.add_child(mi)
			var slope := atan2(ROOF_RISE, CELL)
			_box(vis, Vector3(sqrt(CELL * CELL + ROOF_RISE * ROOF_RISE), 0.18, 0.34), Vector3(0, ROOF_RISE * 0.5, 0), tm, Vector3(0, 0, slope))
			_box(vis, Vector3(0.2, ROOF_RISE, 0.34), Vector3(1.9, ROOF_RISE * 0.5, 0), tm)
			if body:
				var cs := CollisionShape3D.new()
				var cp := ConvexPolygonShape3D.new()
				cp.points = PackedVector3Array([a + Vector3(0, 0, tk), b + Vector3(0, 0, tk), c + Vector3(0, 0, tk), a - Vector3(0, 0, tk), b - Vector3(0, 0, tk), c - Vector3(0, 0, tk)])
				cs.shape = cp
				body.add_child(cs)
		"roof":
			var slope := atan2(ROOF_RISE, CELL)
			var length := sqrt(CELL * CELL + ROOF_RISE * ROOF_RISE)
			var sn := Node3D.new()
			sn.position = Vector3(0, ROOF_RISE * 0.5 + 0.12, 0)
			sn.rotation.x = slope
			vis.add_child(sn)
			var pl := MeshInstance3D.new()
			var pmesh := PlaneMesh.new()
			pmesh.size = Vector2(CELL + 0.5, length + 0.55)
			pl.mesh = pmesh
			pl.material_override = mats["roof"]
			pl.position = Vector3(0, 0.08, 0.22)
			sn.add_child(pl)
			_box(sn, Vector3(CELL + 0.5, 0.14, length + 0.55), Vector3(0, 0.0, 0.22), tm)
			_box(vis, Vector3(CELL + 0.5, 0.22, 0.26), Vector3(0, ROOF_RISE + 0.16, -CELL * 0.5), tm)
			if body:
				_col_box(body, Vector3(CELL, 0.2, length), sn.position, Vector3(slope, 0, 0))
		"stairs":
			var steps := 8
			var sw := 1.9
			for k in steps:
				var sy := (k + 1) * H / steps
				var sz := CELL * 0.5 - (k + 0.5) * CELL / steps
				_box(vis, Vector3(sw, 0.12, CELL / steps + 0.04), Vector3(0, sy - 0.06, sz), mats["planks"])
			var ang := atan2(H, CELL)
			var ln := sqrt(H * H + CELL * CELL)
			for sx in [-sw * 0.5 - 0.06, sw * 0.5 + 0.06]:
				_box(vis, Vector3(0.12, 0.35, ln), Vector3(sx, H * 0.5, 0), tm, Vector3(ang, 0, 0))
			if body:
				_col_box(body, Vector3(sw, 0.1, ln), Vector3(0, H * 0.5 - 0.02, 0), Vector3(ang, 0, 0))
		"fireplace":
			var sm: Material = mats["cobble"]
			_box(vis, Vector3(2.4, 0.3, 1.3), Vector3(0, 0.15, 0), sm)
			_box(vis, Vector3(0.5, 1.4, 1.1), Vector3(-0.95, 1.0, -0.05), sm)
			_box(vis, Vector3(0.5, 1.4, 1.1), Vector3(0.95, 1.0, -0.05), sm)
			_box(vis, Vector3(2.4, 0.5, 1.2), Vector3(0, 1.95, -0.05), sm)
			_box(vis, Vector3(2.6, 0.14, 1.35), Vector3(0, 2.25, 0.0), mats["timber"])
			_box(vis, Vector3(1.5, 1.4, 0.3), Vector3(0, 1.0, -0.5), sm)
			_box(vis, Vector3(1.2, 1.4, 0.8), Vector3(0, 2.95, -0.2), sm)
			var logs := Assets.model("nature", "bonfire")
			logs.scale = Vector3.ONE * 2.6
			logs.position = Vector3(0, 0.3, 0.05)
			vis.add_child(logs)
			if body:
				_col_box(body, Vector3(2.4, 3.6, 1.3), Vector3(0, 1.8, 0))
			if piece:
				var f := Fx.fire(1.1, true, 5.0)
				f.position = Vector3(0, 0.45, 0.05)
				vis.add_child(f)
				piece.fire_node = f
				var snd := AudioStreamPlayer3D.new()
				snd.stream = Audio.streams.get("amb_fire")
				if snd.stream is AudioStreamOggVorbis:
					(snd.stream as AudioStreamOggVorbis).loop = true
				snd.unit_size = 4.0
				snd.max_distance = 22.0
				snd.volume_db = -6.0
				snd.bus = "SFX"
				vis.add_child(snd)
				piece.sound = snd
		"garden":
			var tmw: Material = mats["timber"]
			_box(vis, Vector3(2.6, 0.32, 0.14), Vector3(0, 0.16, 0.68), tmw)
			_box(vis, Vector3(2.6, 0.32, 0.14), Vector3(0, 0.16, -0.68), tmw)
			_box(vis, Vector3(0.14, 0.32, 1.5), Vector3(1.23, 0.16, 0), tmw)
			_box(vis, Vector3(0.14, 0.32, 1.5), Vector3(-1.23, 0.16, 0), tmw)
			var soil := Assets.pbr("forest", 0.5, Color(0.55, 0.42, 0.32))
			_box(vis, Vector3(2.36, 0.26, 1.24), Vector3(0, 0.13, 0), soil)
			if body:
				_col_box(body, Vector3(2.6, 0.34, 1.5), Vector3(0, 0.17, 0))
			if piece:
				var crops := Node3D.new()
				crops.name = "Crops"
				vis.add_child(crops)
				piece.crop_root = crops
		"workbench":
			var wb := Assets.model("dungeon", "table_medium")
			vis.add_child(wb)
			_box(vis, Vector3(0.9, 0.08, 0.2), Vector3(0.2, 1.05, 0.1), mats["planks"], Vector3(0, 0.4, 0))
			var saw := Assets.flat(Color(0.6, 0.62, 0.66), 0.3)
			saw.metallic = 0.8
			_box(vis, Vector3(0.6, 0.12, 0.02), Vector3(-0.4, 1.08, -0.1), saw, Vector3(0, 0.3, 0))
			var logs := Assets.model("hex", "resource_lumber")
			logs.scale = Vector3.ONE * 0.9
			logs.position = Vector3(1.4, 0, 0.3)
			vis.add_child(logs)
			if body:
				_col_box(body, Vector3(1.9, 1.0, 1.0), Vector3(0, 0.5, 0))
		"palisade", "wood_gate":
			var logm: Material = mats["timber"]
			var gate := id == "wood_gate"
			var xs := []
			for k in 9:
				xs.append(-1.78 + k * 0.445)
			var leaves := {}
			if gate:
				for side in ["LeafL", "LeafR"]:
					var h := Node3D.new()
					h.name = side
					h.position = Vector3(-1.8 if side == "LeafL" else 1.8, 0, 0)
					vis.add_child(h)
					leaves[side] = h
			for x in xs:
				var lg := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.2
				cm.bottom_radius = 0.23
				var hgt := 3.0 + (0.25 if int(x * 10) % 2 == 0 else 0.0)
				cm.height = hgt
				lg.mesh = cm
				lg.material_override = logm
				var tip := MeshInstance3D.new()
				var tc := CylinderMesh.new()
				tc.top_radius = 0.0
				tc.bottom_radius = 0.2
				tc.height = 0.5
				tip.mesh = tc
				tip.material_override = logm
				var parent: Node3D = vis
				var px: float = x
				if gate:
					parent = leaves["LeafL"] if x < 0 else leaves["LeafR"]
					px = x - parent.position.x
				lg.position = Vector3(px, hgt * 0.5 - 0.3, 0)
				tip.position = Vector3(px, hgt - 0.05, 0)
				parent.add_child(lg)
				parent.add_child(tip)
			for yy in [0.7, 2.2]:   # cross rails
				if gate:
					for side in leaves:
						var hn: Node3D = leaves[side]
						_box(hn, Vector3(1.75, 0.16, 0.12), Vector3(0.9 if side == "LeafL" else -0.9, yy, 0.24), mats["planks"])
				else:
					_box(vis, Vector3(3.9, 0.16, 0.12), Vector3(0, yy, 0.24), mats["planks"])
			if gate:
				for sx in [-2.1, 2.1]:
					_box(vis, Vector3(0.36, 4.0, 0.36), Vector3(sx, 1.7, 0), mats["timber"])
				_box(vis, Vector3(4.6, 0.3, 0.4), Vector3(0, 3.7, 0), mats["timber"])
				if body:
					for sx in [-2.1, 2.1]:
						_col_box(body, Vector3(0.36, 4.0, 0.36), Vector3(sx, 1.7, 0))
					for sx2 in [-0.95, 0.95]:
						var cs := CollisionShape3D.new()
						var bs := BoxShape3D.new()
						bs.size = Vector3(1.9, 3.0, 0.6)
						cs.shape = bs
						cs.position = Vector3(sx2, 1.4, 0)
						cs.name = "GateLeaf%d" % (0 if sx2 < 0 else 1)
						body.add_child(cs)
			elif body:
				_col_box(body, Vector3(4.0, 3.0, 0.6), Vector3(0, 1.3, 0))
		"rampart", "iron_gate":
			var sm: Material = mats["stone"]
			if id == "rampart":
				_box(vis, Vector3(4.0, 3.0, 1.3), Vector3(0, 1.2, 0), sm)
				for k in 4:
					_box(vis, Vector3(0.6, 0.5, 1.3), Vector3(-1.5 + k * 1.0, 2.95, 0), sm)
				if body:
					_col_box(body, Vector3(4.0, 3.4, 1.3), Vector3(0, 1.4, 0))
			else:
				for sx in [-1.75, 1.75]:
					_box(vis, Vector3(0.7, 4.0, 1.4), Vector3(sx, 1.7, 0), sm)
				_box(vis, Vector3(4.2, 0.6, 1.4), Vector3(0, 3.9, 0), sm)
				var ironm: Material = mats["iron"]
				for side in ["LeafL", "LeafR"]:
					var h2 := Node3D.new()
					h2.name = side
					h2.position = Vector3(-1.4 if side == "LeafL" else 1.4, 0, 0)
					vis.add_child(h2)
					var dx := 0.7 if side == "LeafL" else -0.7
					_box(h2, Vector3(1.38, 3.2, 0.22), Vector3(dx, 1.4, 0), mats["planks"])
					for yy2 in [0.5, 1.5, 2.5]:
						_box(h2, Vector3(1.4, 0.12, 0.26), Vector3(dx, yy2, 0), ironm)
				if body:
					for sx3 in [-1.75, 1.75]:
						_col_box(body, Vector3(0.7, 4.0, 1.4), Vector3(sx3, 1.7, 0))
					for sx4 in [-0.7, 0.7]:
						var cs2 := CollisionShape3D.new()
						var bs2 := BoxShape3D.new()
						bs2.size = Vector3(1.4, 3.2, 0.5)
						cs2.shape = bs2
						cs2.position = Vector3(sx4, 1.4, 0)
						cs2.name = "GateLeaf%d" % (0 if sx4 < 0 else 1)
						body.add_child(cs2)
		"watchtower":
			for lx in [-1.2, 1.2]:
				for lz in [-1.2, 1.2]:
					_box(vis, Vector3(0.3, 4.4, 0.3), Vector3(lx, 2.0, lz), tm)
			_box(vis, Vector3(3.0, 0.25, 3.0), Vector3(0, 4.1, 0), mats["planks"])
			for k in 4:
				var a := k * PI * 0.5
				_box(vis, Vector3(3.0, 0.9, 0.12), Vector3(sin(a) * 1.45, 4.6, cos(a) * 1.45), mats["planks"], Vector3(0, a, 0))
			_box(vis, Vector3(3.4, 0.15, 3.4), Vector3(0, 5.6, 0), mats["roof"] if mats.has("roof") else tm)
			for lx2 in [-1.2, 1.2]:
				for lz2 in [-1.2, 1.2]:
					_box(vis, Vector3(0.14, 1.4, 0.14), Vector3(lx2, 4.9, lz2), tm)
			for r in 8:   # ladder
				_box(vis, Vector3(0.6, 0.06, 0.06), Vector3(0, 0.4 + r * 0.5, 1.6), tm)
			if body:
				for lx3 in [-1.2, 1.2]:
					for lz3 in [-1.2, 1.2]:
						_col_box(body, Vector3(0.3, 4.2, 0.3), Vector3(lx3, 2.0, lz3))
				_col_box(body, Vector3(3.0, 0.25, 3.0), Vector3(0, 4.1, 0))
				for k2 in 4:
					var a2 := k2 * PI * 0.5
					_col_box(body, Vector3(3.0, 0.9, 0.12), Vector3(sin(a2) * 1.45, 4.6, cos(a2) * 1.45), Vector3(0, a2, 0))
		"stone_tower":
			_box(vis, Vector3(3.6, 5.4, 3.6), Vector3(0, 2.7, 0), mats["stone"])
			_box(vis, Vector3(3.9, 0.3, 3.9), Vector3(0, 5.5, 0), mats["cobble"])
			for k3 in 8:
				var a3 := k3 * PI * 0.25
				_box(vis, Vector3(0.6, 0.7, 0.4), Vector3(sin(a3) * 1.75, 6.0, cos(a3) * 1.75), mats["stone"], Vector3(0, a3, 0))
			var banner := Assets.model("dungeon", "banner_patternA_red")
			banner.position = Vector3(0, 2.6, 1.85)
			vis.add_child(banner)
			if body:
				_col_box(body, Vector3(3.6, 5.6, 3.6), Vector3(0, 2.8, 0))
				for k4 in 8:
					var a4 := k4 * PI * 0.25
					_col_box(body, Vector3(0.6, 0.7, 0.4), Vector3(sin(a4) * 1.75, 6.0, cos(a4) * 1.75), Vector3(0, a4, 0))
		"ballista":
			# a turning mount with a big crossbow (the Turret node faces its target)
			_box(vis, Vector3(1.8, 0.3, 1.8), Vector3(0, 0.15, 0), mats["planks"])
			_box(vis, Vector3(0.35, 0.8, 0.35), Vector3(0, 0.65, 0), tm)
			var tur := Node3D.new()
			tur.name = "Turret"
			tur.position = Vector3(0, 1.1, 0)
			vis.add_child(tur)
			_box(tur, Vector3(0.32, 0.26, 2.4), Vector3(0, 0.1, 0.3), tm)          # stock
			_box(tur, Vector3(2.4, 0.14, 0.18), Vector3(0, 0.2, 1.2), tm, Vector3(0, 0, 0))   # bow arms
			for sx in [-1.0, 1.0]:
				_box(tur, Vector3(0.9, 0.1, 0.12), Vector3(sx * 0.75, 0.2, 0.85), tm, Vector3(0, sx * 0.55, 0))
			var irn2 := Assets.flat(Color(0.25, 0.25, 0.27), 0.4)
			irn2.metallic = 0.8
			_box(tur, Vector3(0.08, 0.08, 1.9), Vector3(0, 0.3, 0.5), irn2)        # the bolt
			_box(tur, Vector3(0.5, 0.3, 0.3), Vector3(0, 0.05, -0.8), irn2)        # winch
			if body:
				_col_box(body, Vector3(1.8, 1.4, 1.8), Vector3(0, 0.7, 0))
		"spikes", "bear_trap":
			var jaws := Node3D.new()
			jaws.name = "Jaws"
			vis.add_child(jaws)
			if id == "spikes":
				_box(vis, Vector3(1.6, 0.08, 1.6), Vector3(0, 0.04, 0), mats["planks"])
				for k5 in 16:
					var sp := MeshInstance3D.new()
					var sc5 := CylinderMesh.new()
					sc5.top_radius = 0.0
					sc5.bottom_radius = 0.06
					sc5.height = 0.42
					sp.mesh = sc5
					sp.material_override = mats["timber"]
					sp.position = Vector3(-0.6 + (k5 % 4) * 0.4, 0.25, -0.6 + (k5 / 4) * 0.4)
					sp.rotation = Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2))
					jaws.add_child(sp)
			else:
				var irn := Assets.flat(Color(0.2, 0.2, 0.22), 0.4)
				irn.metallic = 0.85
				var ring := MeshInstance3D.new()
				var tor := TorusMesh.new()
				tor.inner_radius = 0.42
				tor.outer_radius = 0.52
				ring.mesh = tor
				ring.material_override = irn
				ring.position.y = 0.05
				vis.add_child(ring)
				for k6 in 12:
					var a6 := k6 * TAU / 12.0
					var tooth := MeshInstance3D.new()
					var tc6 := CylinderMesh.new()
					tc6.top_radius = 0.0
					tc6.bottom_radius = 0.04
					tc6.height = 0.18
					tooth.mesh = tc6
					tooth.material_override = irn
					tooth.position = Vector3(cos(a6) * 0.45, 0.14, sin(a6) * 0.45)
					jaws.add_child(tooth)
			if body:
				_col_box(body, Vector3(1.2, 0.06, 1.2), Vector3(0, 0.03, 0))
		"salvage":
			var top := Assets.model("dungeon", "table_medium")
			vis.add_child(top)
			var anv2 := Assets.flat(Color(0.18, 0.18, 0.2), 0.4)
			anv2.metallic = 0.7
			_box(vis, Vector3(0.5, 0.12, 0.26), Vector3(-0.45, 1.06, 0.05), anv2)          # a small anvil block
			_box(vis, Vector3(0.06, 0.06, 0.42), Vector3(0.25, 1.04, 0.1), mats["timber"], Vector3(0, 0.5, 0))   # hammer haft
			_box(vis, Vector3(0.16, 0.1, 0.1), Vector3(0.33, 1.06, -0.08), anv2, Vector3(0, 0.5, 0))           # hammer head
			var junk := Assets.model("dungeon", "sword_shield_broken")
			junk.position = Vector3(0.75, 0, 0.75)
			vis.add_child(junk)
			if body:
				_col_box(body, Vector3(1.9, 1.0, 1.0), Vector3(0, 0.5, 0))
		"smelter":
			var tower := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.62
			cm.bottom_radius = 0.95
			cm.height = 2.1
			tower.mesh = cm
			tower.material_override = mats["stone"]
			tower.position.y = 1.05
			vis.add_child(tower)
			var chim := MeshInstance3D.new()
			var cm2 := CylinderMesh.new()
			cm2.top_radius = 0.3
			cm2.bottom_radius = 0.42
			cm2.height = 0.7
			chim.mesh = cm2
			chim.material_override = mats["cobble"]
			chim.position.y = 2.45
			vis.add_child(chim)
			_box(vis, Vector3(0.62, 0.5, 0.3), Vector3(0, 0.45, 0.78), Assets.flat(Color(1.0, 0.45, 0.1), 0.5, 3.0))
			_box(vis, Vector3(0.9, 0.12, 0.5), Vector3(0, 0.76, 0.82), mats["iron"])
			_box(vis, Vector3(1.0, 0.12, 0.5), Vector3(0, 0.12, 0.85), mats["stone"])
			var bag := Assets.model("hex", "sack")
			bag.scale = Vector3.ONE * 1.6
			bag.position = Vector3(1.1, 0, 0.2)
			vis.add_child(bag)
			if body:
				_col_box(body, Vector3(1.8, 2.6, 1.8), Vector3(0, 1.3, 0))
			if piece:
				var f3 := Fx.fire(0.45, true, 3.0)
				f3.position = Vector3(0, 0.45, 0.8)
				vis.add_child(f3)
				piece.fire_node = f3
		"forge":
			_box(vis, Vector3(1.4, 0.9, 1.2), Vector3(-0.6, 0.45, 0), mats["stone"])
			_box(vis, Vector3(1.0, 0.1, 0.8), Vector3(-0.6, 0.93, 0), Assets.flat(Color(1.0, 0.35, 0.08), 0.6, 3.5))
			_box(vis, Vector3(0.18, 1.3, 0.18), Vector3(-1.15, 1.5, -0.45), mats["cobble"])
			# anvil on a stump
			var stump := MeshInstance3D.new()
			var sc := CylinderMesh.new()
			sc.top_radius = 0.3
			sc.bottom_radius = 0.34
			sc.height = 0.5
			stump.mesh = sc
			stump.material_override = mats["timber"]
			stump.position = Vector3(0.75, 0.25, 0)
			vis.add_child(stump)
			var anv := Assets.flat(Color(0.16, 0.16, 0.18), 0.35)
			anv.metallic = 0.8
			_box(vis, Vector3(0.28, 0.25, 0.22), Vector3(0.75, 0.62, 0), anv)
			_box(vis, Vector3(0.7, 0.16, 0.3), Vector3(0.75, 0.82, 0), anv)
			_box(vis, Vector3(0.22, 0.1, 0.14), Vector3(1.18, 0.84, 0), anv, Vector3(0, 0, -0.3))
			var bucket := Assets.model("hex", "bucket_water")
			bucket.scale = Vector3.ONE * 1.5
			bucket.position = Vector3(1.0, 0, 0.6)
			vis.add_child(bucket)
			if body:
				_col_box(body, Vector3(2.6, 1.0, 1.4), Vector3(0, 0.5, 0))
			if piece:
				var f4 := Fx.fire(0.4, true, 2.6)
				f4.position = Vector3(-0.6, 0.95, 0)
				vis.add_child(f4)
				piece.fire_node = f4
		"torch_post":
			_box(vis, Vector3(0.14, 2.0, 0.14), Vector3(0, 1.0, 0), mats["timber"])
			_box(vis, Vector3(0.4, 0.08, 0.4), Vector3(0, 0.04, 0), mats["stone"])
			var tpm := Assets.model("dungeon", "torch")
			tpm.position = Vector3(0, 1.95, 0)
			tpm.scale = Vector3.ONE * 0.9
			vis.add_child(tpm)
			if body:
				_col_box(body, Vector3(0.3, 2.2, 0.3), Vector3(0, 1.1, 0))
			if piece:
				var tl := OmniLight3D.new()
				tl.light_color = Color(1.0, 0.62, 0.32)
				tl.light_energy = 2.6
				tl.omni_range = 12.0
				tl.shadow_enabled = false
				tl.position.y = 2.6
				vis.add_child(tl)
				piece.lamp_light = tl
				var tf2 := Fx.fire(0.3, false, 2.0)
				tf2.position = Vector3(0, 2.45, 0)
				vis.add_child(tf2)
				piece.fire_node = tf2
				if piece.data.get("off", false):
					tl.visible = false
					tf2.visible = false
		"homesite":
			# survey stakes and a rope square
			var hs := HOMESITE_CELLS * CELL * 0.5
			for cx in [-hs, hs]:
				for cz in [-hs, hs]:
					_box(vis, Vector3(0.14, 1.3, 0.14), Vector3(cx, 0.65, cz), mats["timber"])
			for e in [[Vector3(0, 1.0, -hs), Vector3(hs * 2, 0.04, 0.04)], [Vector3(0, 1.0, hs), Vector3(hs * 2, 0.04, 0.04)],
					[Vector3(-hs, 1.0, 0), Vector3(0.04, 0.04, hs * 2)], [Vector3(hs, 1.0, 0), Vector3(0.04, 0.04, hs * 2)]]:
				_box(vis, e[1], e[0], Assets.flat(Color(0.85, 0.75, 0.5)))
		"campfire":
			var ring := Node3D.new()
			vis.add_child(ring)
			for k in 8:
				var a := k * TAU / 8.0
				var st := MeshInstance3D.new()
				var sm2 := SphereMesh.new()
				sm2.radius = 0.2
				sm2.height = 0.3
				st.mesh = sm2
				st.material_override = mats["stone"]
				st.position = Vector3(cos(a) * 0.62, 0.1, sin(a) * 0.62)
				ring.add_child(st)
			var logs2 := Assets.model("nature", "bonfire")
			logs2.scale = Vector3.ONE * 2.4
			vis.add_child(logs2)
			# spit for roasting
			for sx in [-0.75, 0.75]:
				_box(vis, Vector3(0.06, 1.0, 0.06), Vector3(sx, 0.5, 0), mats["timber"])
			_box(vis, Vector3(1.6, 0.05, 0.05), Vector3(0, 0.95, 0), mats["iron"])
			if body:
				_col_box(body, Vector3(1.5, 0.6, 1.5), Vector3(0, 0.3, 0))
			if piece:
				var f2 := Fx.fire(0.8, true, 4.0)
				f2.position = Vector3(0, 0.25, 0)
				vis.add_child(f2)
				piece.fire_node = f2
		_:
			var md: Array = PIECES[id]["model"]
			var m := Assets.model(md[0], md[1])
			m.scale = Vector3.ONE * FURN_SCALE
			vis.add_child(m)
			var ab := Assets.aabb_of(Assets.model_path(md[0], md[1]))
			var sz := ab.size * FURN_SCALE
			var ctr := (ab.position + ab.size * 0.5) * FURN_SCALE
			if body and not PIECES[id].get("flat", false):
				_col_box(body, Vector3(max(sz.x, 0.3), max(sz.y, 0.2), max(sz.z, 0.3)), ctr)
			elif body:
				_col_box(body, Vector3(sz.x, 0.04, sz.z), Vector3(ctr.x, 0.02, ctr.z))
			if id == "wall_torch":
				# bracket hangs at head height; the back of the model faces the wall behind it
				m.position.y = 1.5
				if body:
					for c in body.get_children():
						if c is CollisionShape3D:
							(c as CollisionShape3D).position.y += 1.5
			if id in LIGHTS and piece:
				var l := OmniLight3D.new()
				l.light_color = Color(1.0, 0.75, 0.45) if id == "lamp" else Color(1.0, 0.62, 0.32)
				l.light_energy = 3.0 if id == "lamp" else (2.4 if id == "wall_torch" else 1.2)
				l.omni_range = 10.0 if id != "candles" else 5.0
				l.shadow_enabled = id != "candles"
				l.position.y = sz.y * 0.85 if id != "wall_torch" else 2.1
				vis.add_child(l)
				piece.lamp_light = l
				if id == "wall_torch":
					var tf := Fx.fire(0.32, false, 2.0)
					tf.position = Vector3(0, 2.05, 0.18)
					vis.add_child(tf)
					piece.fire_node = tf
				if piece.data.get("off", false):
					l.visible = false
					if piece.fire_node:
						piece.fire_node.visible = false

func footprint(id: String) -> Vector3:
	if PIECES[id].has("size"):
		return PIECES[id]["size"]
	var md: Array = PIECES[id]["model"]
	return Assets.aabb_of(Assets.model_path(md[0], md[1])).size * FURN_SCALE

# ------------------------------------------------------------------ placement
func get_piece(lot: BuildLot, key: String) -> BuildPiece:
	return lot.pieces.get(key)

func has_kind_at(lot: BuildLot, prefix: String, i: int, j: int, level: int) -> bool:
	return lot.pieces.has("%s:%d:%d:%d" % [prefix, i, j, level])

func has_floor(lot: BuildLot, i: int, j: int, level: int) -> bool:
	return lot.pieces.has("G:%d:%d:%d" % [i, j, level])

func wall_at(lot: BuildLot, i: int, j: int, side: int, level: int) -> BuildPiece:
	return lot.pieces.get("E:%d:%d:%d:%d" % [i, j, side, level])

func cell_has_wall(lot: BuildLot, i: int, j: int, level: int) -> bool:
	return wall_at(lot, i, j, 0, level) != null or wall_at(lot, i, j + 1, 0, level) != null or wall_at(lot, i, j, 1, level) != null or wall_at(lot, i + 1, j, 1, level) != null

## Edge (i,j,side) touches cells: side 0 -> (i,j-1) and (i,j); side 1 -> (i-1,j) and (i,j).
func edge_cells(i: int, j: int, side: int) -> Array:
	return [Vector2i(i, j - 1), Vector2i(i, j)] if side == 0 else [Vector2i(i - 1, j), Vector2i(i, j)]

## Returns "" if the piece in slot s would be supported, else a reason.
func support_reason(lot: BuildLot, id: String, s: Dictionary, ignore_key: String = "") -> String:
	norm(s)
	var k := kind_of(id)
	var saved = null
	if ignore_key != "" and lot.pieces.has(ignore_key):
		saved = lot.pieces[ignore_key]
		lot.pieces.erase(ignore_key)
	var why := ""
	match k:
		"found":
			if s.level != 0:
				why = "Foundations go on the ground"
		"floor":
			if s.level < 1:
				why = "Upper floors need level 1+ (PgUp)"
			elif not (cell_has_wall(lot, s.i, s.j, s.level - 1) or has_floor(lot, s.i - 1, s.j, s.level) or has_floor(lot, s.i + 1, s.j, s.level) or has_floor(lot, s.i, s.j - 1, s.level) or has_floor(lot, s.i, s.j + 1, s.level)):
				why = "Needs walls below or a neighbouring floor"
		"wall":
			var ok := false
			for c in edge_cells(s.i, s.j, s.side):
				if has_floor(lot, c.x, c.y, s.level):
					ok = true
			if not ok:
				why = "Walls need a foundation or floor beside them"
		"door":
			var wp := wall_at(lot, s.i, s.j, s.side, s.level)
			if wp == null or wp.def_id != "door_wall":
				why = "Doors hang in a Doorway wall"
		"gable":
			if wall_at(lot, s.i, s.j, s.side, s.level) == null:
				why = "Gables sit on top of a wall"
		"roof":
			if not (cell_has_wall(lot, s.i, s.j, s.level) or has_kind_at(lot, "R", s.i - 1, s.j, s.level) or has_kind_at(lot, "R", s.i + 1, s.j, s.level) or has_kind_at(lot, "R", s.i, s.j - 1, s.level) or has_kind_at(lot, "R", s.i, s.j + 1, s.level)):
				why = "Roofs need walls below or a neighbouring roof"
		"stairs":
			if not has_floor(lot, s.i, s.j, s.level):
				why = "Stairs need a floor under them"
		"free":
			why = ""
	if saved != null:
		lot.pieces[ignore_key] = saved
	return why

func in_lot(lot: BuildLot, id: String, s: Dictionary) -> bool:
	match kind_of(id):
		"found", "floor", "roof", "stairs":
			return s.i >= 0 and s.j >= 0 and s.i < lot.w and s.j < lot.d
		"wall", "door", "gable":
			if s.side == 0:
				return s.i >= 0 and s.i < lot.w and s.j >= 0 and s.j <= lot.d
			return s.j >= 0 and s.j < lot.d and s.i >= 0 and s.i <= lot.w
	if lot.editable and PIECES[id].get("outdoor", false):
		# v0.15: a field workbench goes anywhere; other outdoor pieces within 20 m of a workbench
		if id == "workbench" or (siege != null and siege.near_bench(s.pos) != null):
			return true
		return lot.contains_xz(s.pos, YARD)   # v0.4: yards - outdoor pieces around any home
	return lot.contains_xz(s.pos)

## Full validity check for placing `id` at slot `s`. Returns [ok, reason].
func check(lot: BuildLot, id: String, s: Dictionary) -> Array:
	norm(s)
	if s.is_empty():
		return [false, "Point at your plot"]
	if not in_lot(lot, id, s):
		return [false, "Too far from a workbench (build within 20 m of one, or put down a Field Workbench)" if PIECES[id].get("outdoor", false) else "Outside your plot"]
	if Siege.piece_tier(id) > Siege.home_tier():
		return [false, "Needs a %s (home tier %d) - upgrade at a workbench" % [Siege.tier_name(Siege.piece_tier(id)), Siege.piece_tier(id)]]
	if PIECES[id].get("outdoor", false) and not lot.contains_xz(s.pos):
		var wr := wild_reason(s.pos, 2.0, true)
		if wr != "":
			return [false, wr]
	if s.level > 2:
		return [false, "Too high"]
	var key := slot_key(id, s)
	if kind_of(id) != "free" and lot.pieces.has(key):
		return [false, "Something is already there"]
	if kind_of(id) == "stairs" and has_kind_at(lot, "S", s.i, s.j, s.level):
		return [false, "Something is already there"]
	var why := support_reason(lot, id, s)
	if why != "":
		return [false, why]
	if kind_of(id) == "free":
		var r := _free_check(lot, id, s)
		if r != "":
			return [false, r]
	elif kind_of(id) in ["found", "wall", "stairs"] and _actor_blocking(lot, id, s):
		return [false, "Someone is standing there"]
	if not GameUI.cost_ok(PIECES[id]["cost"]):
		return [false, "Not enough materials"]
	return [true, ""]

func _actor_blocking(lot: BuildLot, id: String, s: Dictionary) -> bool:
	var t := slot_transform(lot, id, s)
	for o in get_tree().get_nodes_in_group("actors"):
		var a := o as Actor
		if a.dead:
			continue
		var lp := t.affine_inverse() * a.global_position
		if kind_of(id) == "wall":
			if abs(lp.x) < 2.0 and abs(lp.z) < 0.6 and lp.y > -1.0 and lp.y < WALL_H:
				return true
		elif abs(lp.x) < 2.2 and abs(lp.z) < 2.2 and lp.y > -0.6 and lp.y < 1.0:
			return kind_of(id) == "found" and lp.y < 0.2
	return false

func _free_check(lot: BuildLot, id: String, s: Dictionary) -> String:
	var space := get_world_3d().direct_space_state
	if PIECES[id].get("outdoor", false):
		var fp2 := footprint(id)
		var sh2 := BoxShape3D.new()
		sh2.size = Vector3(fp2.x - 0.1, max(fp2.y - 0.1, 0.2), fp2.z - 0.1)
		var sq2 := PhysicsShapeQueryParameters3D.new()
		sq2.shape = sh2
		sq2.collision_mask = 1 | 16
		sq2.transform = Transform3D(Basis(Vector3.UP, s.yaw), s.pos + Vector3.UP * (sh2.size.y * 0.5 + 0.12))
		for r in space.intersect_shape(sq2, 8):
			var c = r.collider
			if c is StaticBody3D and (c as StaticBody3D).has_meta("terrain"):
				continue
			return "Blocked by something"
		return ""
	# must stand on a floor of this lot
	var q := PhysicsRayQueryParameters3D.create(s.pos + Vector3.UP * 0.6, s.pos + Vector3.DOWN * 0.6, 16)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return "Furniture must stand on a floor"
	var under = hit.collider
	if not (under is BuildPiece) or not (kind_of(under.def_id) in ["found", "floor"]) or under.lot != lot:
		return "Furniture must stand on a floor"
	var fp := footprint(id)
	var shape := BoxShape3D.new()
	var flat_: bool = PIECES[id].get("flat", false)
	shape.size = Vector3(max(fp.x - 0.15, 0.2), (0.05 if flat_ else max(fp.y - 0.2, 0.2)), max(fp.z - 0.15, 0.2))
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.shape = shape
	sq.collision_mask = 16
	sq.transform = Transform3D(Basis(Vector3.UP, s.yaw), s.pos + Vector3.UP * (shape.size.y * 0.5 + 0.08))
	for r in space.intersect_shape(sq, 16):
		var c = r.collider
		if c is BuildPiece and kind_of(c.def_id) in ["found", "floor"]:
			continue
		if c is BuildPiece and flat_ and PIECES[c.def_id].get("flat", false) == false and kind_of(c.def_id) == "free":
			continue
		if flat_ and c is BuildPiece and kind_of(c.def_id) == "free":
			if PIECES[c.def_id].get("flat", false):
				return "Overlaps another rug"
			continue
		return "Blocked by something"
	# must stay inside the house footprint (on the floor) - check the four corners
	var b := Basis(Vector3.UP, s.yaw)
	for cx in [-0.5, 0.5]:
		for cz in [-0.5, 0.5]:
			var corner: Vector3 = s.pos + b * Vector3(fp.x * cx * 0.8, 0, fp.z * cz * 0.8)
			var q2 := PhysicsRayQueryParameters3D.create(corner + Vector3.UP * 0.5, corner + Vector3.DOWN * 0.5, 16)
			var h2 := space.intersect_ray(q2)
			if h2.is_empty() or not (h2.collider is BuildPiece) or not (kind_of(h2.collider.def_id) in ["found", "floor"]):
				return "Not enough floor here"
	return ""

## Creates the piece without any cost/validity checks (used by placement, saves and villages).
func spawn(lot: BuildLot, id: String, s: Dictionary, data: Dictionary = {}) -> BuildPiece:
	norm(s)
	var p := BuildPiece.new()
	p.def_id = id
	p.lot = lot
	p.i = s.get("i", 0)
	p.j = s.get("j", 0)
	p.side = s.get("side", 0)
	p.level = s.get("level", 0)
	p.rot = s.get("rot", 0)
	p.free_pos = s.get("pos", Vector3.ZERO)
	p.free_yaw = s.get("yaw", 0.0)
	p.data = data.duplicate(true)
	p.collision_layer = 16
	p.collision_mask = 0
	if kind_of(id) == "free":
		lot.next_free = max(lot.next_free, int(s.get("fid", lot.next_free))) + 1
		s["fid"] = lot.next_free
	p.key = slot_key(id, s)
	p.transform = slot_transform(lot, id, s)
	lot.root.add_child(p)
	build_visual(id, p, p, p)
	if id == "chest" and not p.data.has("items"):
		var items := []
		items.resize(Game.CHEST_SIZE)
		p.data["items"] = items
	if id == "fireplace" or id == "campfire":
		p.set_lit(p.data.get("lit", true))
	if id == "garden":
		p.refresh_garden()
	if Siege.DEF.has(id):
		p.add_to_group("defences")
		if p.data.get("open", false):
			p.data["open"] = false
			if siege:
				siege.set_gate(p, true)
		if siege and p.data.has("hp"):
			siege._hp_label(p)
	lot.pieces[p.key] = p
	if id == "door_wall" and p.level == 0:
		_add_door_steps(lot, p)
	if p.is_interactive():
		p.add_to_group("interactable")
	return p

## Outside an exterior doorway on the ground floor, add a low wooden step so the threshold is
## easy to climb from the ground (works on any side of the house).
func _add_door_steps(lot: BuildLot, p: BuildPiece) -> void:
	var a := Vector2i(p.i, p.j - 1) if p.side == 0 else Vector2i(p.i - 1, p.j)
	var b := Vector2i(p.i, p.j) if p.side == 0 else Vector2i(p.i, p.j)
	var fa := has_floor(lot, a.x, a.y, 0)
	var fb := has_floor(lot, b.x, b.y, 0)
	if fa == fb:
		return
	# local +z points toward cell b (south for side 0, east for side 1)
	var out_sign := 1.0 if not fb else -1.0
	var steps := Node3D.new()
	steps.name = "DoorSteps"
	p.add_child(steps)
	var drop := FOUND_H
	var wood: Material = mats["planks"]
	var t1 := -drop * 0.33       # upper step top (relative to the floor)
	var t2 := -drop * 0.66       # lower step top
	_box(steps, Vector3(1.9, 0.9, 0.5), Vector3(0, t1 - 0.45, out_sign * 0.4), wood)
	_box(steps, Vector3(1.9, 0.9, 0.5), Vector3(0, t2 - 0.45, out_sign * 0.88), wood)
	_col_box(p, Vector3(1.9, 0.9, 0.5), Vector3(0, t1 - 0.45, out_sign * 0.4))
	_col_box(p, Vector3(1.9, 0.9, 0.5), Vector3(0, t2 - 0.45, out_sign * 0.88))

func place(id: String, s: Dictionary, lot: BuildLot = null) -> BuildPiece:
	if lot == null:
		lot = player_lot
	if id == "homesite":
		return null
	var r := check(lot, id, s)
	if not r[0]:
		return null
	GameUI.pay_cost(PIECES[id]["cost"])
	var p := spawn(lot, id, s)
	var snd := "build_wood"
	if id in ["foundation", "timber_floor", "stone_wall", "fireplace"]:
		snd = "mine"
	Audio.play_at(snd, p.global_position, 0.0)
	Fx.dust(p.global_position + Vector3.UP * 0.2, 10)
	var tw := p.create_tween()
	var final_y := p.position.y
	p.position.y += 0.35
	tw.tween_property(p, "position:y", final_y, 0.22).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_after_change()
	return p

## Removes a player piece with a full refund. Returns "" or a reason it can't be removed.
func remove(p: BuildPiece) -> String:
	if p == null or not p.lot.editable:
		return "That isn't yours to remove"
	var lot: BuildLot = p.lot
	# would anything else lose its support?
	for other in lot.pieces.values():
		if other == p:
			continue
		var s := piece_slot(other)
		if support_reason(lot, other.def_id, s, p.key) != "":
			return "Something rests on it - remove that first"
		if kind_of(other.def_id) == "free" and kind_of(p.def_id) in ["found", "floor"]:
			var fp := footprint(other.def_id)
			if Rect2(Vector2(p.global_position.x - 2.0, p.global_position.z - 2.0), Vector2(4, 4)).grow(fp.x * 0.3).has_point(Vector2(other.global_position.x, other.global_position.z)) and abs(other.global_position.y - p.global_position.y) < 0.5:
				return "Move the furniture off it first"
	if p.def_id == "chest":
		for it in p.data.get("items", []):
			if it != null:
				return "Empty the chest first"
	lot.pieces.erase(p.key)
	Game.pay(PIECES[p.def_id]["cost"], -1)
	for k in PIECES[p.def_id]["cost"]:   # v0.15: item costs come back too
		if not (k in ["wood", "stone", "gold"]):
			Game.add_item(Game.make_item(k, 0, int(PIECES[p.def_id]["cost"][k])))
	Audio.play_at("wood_03", p.global_position, 0.0)   # v0.16: guards just move to another post
	Fx.chips(p.global_position + Vector3.UP, true)
	p.queue_free()
	_after_change()
	return ""

func piece_slot(p: BuildPiece) -> Dictionary:
	return {"i": p.i, "j": p.j, "side": p.side, "level": p.level, "rot": p.rot, "pos": p.free_pos, "yaw": p.free_yaw, "fid": int(p.key.substr(2)) if p.key.begins_with("F:") else 0}

func _after_change() -> void:
	update_quest()
	if Game.world:
		Game.world.request_nav_rebake()

func count(lot: BuildLot, ids: Array) -> int:
	var n := 0
	for p in lot.pieces.values():
		if (p as BuildPiece).def_id in ids:
			n += 1
	return n

func update_quest() -> void:
	if player_lot == null:
		return
	Game.set_progress("hearth", "walls", count(player_lot, ["wall", "stone_wall", "window_wall", "door_wall"]))
	Game.set_progress("hearth", "door", count(player_lot, ["door"]))
	Game.set_progress("hearth", "roof", count(player_lot, ["roof"]))
	Game.set_progress("hearth", "bed", count(player_lot, ["bed", "bed_single"]))
	Game.set_progress("hearth", "fireplace", count(player_lot, ["fireplace"]))

# ------------------------------------------------------------------ build mode (ghost)
func enter() -> void:
	active = true
	_make_ghost()

func exit() -> void:
	active = false
	if ghost:
		ghost.queue_free()
		ghost = null
	_set_hover(null)

func select(id: String) -> void:
	current = id
	rot = 0
	if active:
		_make_ghost()

func _make_ghost() -> void:
	if ghost:
		ghost.queue_free()
	ghost = Node3D.new()
	add_child(ghost)
	build_visual(current, ghost, null, null)
	for gi in ghost.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).material_override = ghost_mat
		(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for l in ghost.find_children("*", "Light3D", true, false):
		l.queue_free()
	ghost.visible = false

## Computes the slot under a world hit point for the current piece.
func slot_from_hit(pos: Vector3, normal: Vector3, collider: Object) -> Dictionary:
	var lot := cur_lot if cur_lot else player_lot
	var local := pos - lot.origin
	var k := kind_of(current)
	var lvl := build_level
	if collider is BuildPiece and normal.y > 0.7:
		var cp := collider as BuildPiece
		if kind_of(cp.def_id) in ["found", "floor"]:
			lvl = cp.level
	if k == "free":
		var p := Vector3(snappedf(pos.x, 0.25), pos.y, snappedf(pos.z, 0.25))
		return {"pos": p, "yaw": rot * PI * 0.25, "level": 0}
	var fi := local.x / CELL
	var fj := local.z / CELL
	var i := int(floor(fi))
	var j := int(floor(fj))
	var s := {"i": i, "j": j, "side": 0, "level": lvl, "rot": rot}
	if k in ["roof"]:
		s.level = build_level if not (collider is BuildPiece) else max(build_level, (collider as BuildPiece).level)
	if k in ["wall", "door", "gable"]:
		var fx := fi - i
		var fz := fj - j
		var dmin: float = min(min(fz, 1.0 - fz), min(fx, 1.0 - fx))
		if dmin == fz:
			s.side = 0
		elif dmin == 1.0 - fz:
			s.side = 0
			s.j = j + 1
		elif dmin == fx:
			s.side = 1
		else:
			s.side = 1
			s.i = i + 1
		if collider is BuildPiece and kind_of((collider as BuildPiece).def_id) in ["wall", "door"]:
			var cw := collider as BuildPiece
			s.i = cw.i
			s.j = cw.j
			s.side = cw.side
			s.level = cw.level
	if k == "found":
		s.level = 0
	return s

func update_ghost(pos: Vector3, normal: Vector3, collider: Object, valid_hit: bool) -> void:
	if not active or ghost == null:
		return
	if not valid_hit:
		ghost.visible = false
		ghost_slot = {}
		ghost_ok = false
		ghost_reason = "Point at your plot"
		return
	cur_lot = lot_at(pos, collider)
	ghost_slot = slot_from_hit(pos, normal, collider)
	var r := check(cur_lot, current, ghost_slot)
	if current == "homesite":
		ghost_slot["pos"] = homesite_center(pos)
		var why := homesite_reason(ghost_slot["pos"])
		r = [why == "", why]
	ghost_ok = r[0]
	ghost_reason = r[1]
	ghost.transform = slot_transform(cur_lot, current, ghost_slot)
	ghost.visible = true
	ghost_mat.set_shader_parameter("color", Color(0.25, 1.0, 0.45) if ghost_ok else Color(1.0, 0.25, 0.2))

func try_place() -> BuildPiece:
	if not ghost_ok or ghost_slot.is_empty():
		Audio.play("ui_error_004", -6.0, 0.0)
		if ghost_reason != "":
			Game.notify.emit(ghost_reason, Color(1, 0.5, 0.4))
		return null
	if current == "homesite":
		return place_homesite(ghost_slot["pos"])
	return place(current, ghost_slot.duplicate(), cur_lot)

func _set_hover(p: BuildPiece) -> void:
	if hover_piece == p:
		return
	if hover_piece and is_instance_valid(hover_piece):
		for gi in hover_piece.find_children("*", "GeometryInstance3D", true, false):
			(gi as GeometryInstance3D).material_overlay = null
	hover_piece = p
	if p:
		var m := ghost_mat.duplicate() as ShaderMaterial
		m.set_shader_parameter("color", Color(1.0, 0.55, 0.15))
		for gi in p.find_children("*", "GeometryInstance3D", true, false):
			(gi as GeometryInstance3D).material_overlay = m

func set_hover_from(collider: Object) -> void:
	var p: BuildPiece = null
	if collider is BuildPiece:
		p = collider
	elif collider is Node and (collider as Node).has_meta("piece"):
		p = (collider as Node).get_meta("piece")
	if p and p.lot != player_lot:
		p = null
	_set_hover(p)

# ------------------------------------------------------------------ roof cut-away
func update_cutaway(player_pos: Vector3) -> void:
	for lot in lots:
		var inside: bool = lot.contains_xz(player_pos, -0.2)
		var want := false
		if inside:
			var i := int(floor((player_pos.x - lot.origin.x) / CELL))
			var j := int(floor((player_pos.z - lot.origin.z) / CELL))
			var lvl := int(round((player_pos.y - lot.origin.y) / WALL_H))
			for L in range(0, 3):
				if lot.pieces.has("R:%d:%d:%d" % [i, j, L]) or lot.pieces.has("G:%d:%d:%d" % [i, j, L + 1]):
					want = true
			want = want and player_pos.y < lot.origin.y + WALL_H * (lvl + 1)
		if want != lot.cutaway:
			lot.cutaway = want
			var lvl2 := int(round((player_pos.y - lot.origin.y) / WALL_H))
			for p in lot.pieces.values():
				var bp := p as BuildPiece
				var k := kind_of(bp.def_id)
				var hide: bool = want and (k in ["roof", "gable"] or (bp.level > lvl2 and k != "free") or (k == "free" and bp.free_pos.y > lot.origin.y + (lvl2 + 0.8) * WALL_H))
				for gi in bp.find_children("*", "GeometryInstance3D", true, false):
					(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if hide else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

# ------------------------------------------------------------------ save / load
func serialize(lot: BuildLot = null) -> Array:
	if lot == null:
		lot = player_lot
	var out := []
	for p in lot.pieces.values():
		var bp := p as BuildPiece
		var d := {"id": bp.def_id, "i": bp.i, "j": bp.j, "side": bp.side, "level": bp.level, "rot": bp.rot,
			"pos": [bp.free_pos.x, bp.free_pos.y, bp.free_pos.z], "yaw": bp.free_yaw, "data": bp.data.duplicate(true)}
		if bp.def_id == "door":
			d["data"]["open"] = bp.door_open
		out.append(d)
	# foundations first so supports exist when loading
	var order := {"found": 0, "floor": 1, "wall": 2, "stairs": 3, "door": 4, "gable": 5, "roof": 6, "free": 7}
	out.sort_custom(func(a, b): return order[kind_of(a["id"])] * 10 + int(a["level"]) < order[kind_of(b["id"])] * 10 + int(b["level"]))
	return out

func clear_player_lot(lot: BuildLot = null) -> void:
	if lot == null:
		lot = player_lot
	for p in lot.pieces.values():
		(p as Node).queue_free()
	lot.pieces.clear()
	lot.next_free = 0

func deserialize(arr: Array, shift: Vector3 = Vector3.ZERO, lot: BuildLot = null) -> void:
	if lot == null:
		lot = player_lot
	clear_player_lot(lot)
	for d in arr:
		var pos: Array = d["pos"]
		var fp := Vector3(pos[0], pos[1], pos[2])
		if kind_of(d["id"]) == "free":
			fp += shift
		var s := {"i": int(d["i"]), "j": int(d["j"]), "side": int(d["side"]), "level": int(d["level"]), "rot": int(d["rot"]),
			"pos": fp, "yaw": float(d["yaw"])}
		var data: Dictionary = d.get("data", {})
		if data.has("items"):
			data["items"] = Game._fix_items(data["items"])
			(data["items"] as Array).resize(Game.CHEST_SIZE)
		var p := spawn(lot, d["id"], s, data)
		if p.def_id == "door" and data.get("open", false):
			p.door_open = true
			p.door_hinge.rotation.y = deg_to_rad(-100.0)
	update_quest()

# ------------------------------------------------------------------ v0.4: homesites
## The editable lot under a point (the plot or a homesite); outdoor pieces use the nearest home.
func lot_at(pos: Vector3, collider: Object = null) -> BuildLot:
	if collider is BuildPiece and (collider as BuildPiece).lot.editable:
		return (collider as BuildPiece).lot
	var best: BuildLot = player_lot
	var bd := INF
	for lot in [player_lot] + homesite_lots:
		var l: BuildLot = lot
		if l.contains_xz(pos, 1.0):
			return l
		var c := l.origin + Vector3(l.w * CELL * 0.5, 0, l.d * CELL * 0.5)
		var dd := Vector2(pos.x - c.x, pos.z - c.z).length()
		if dd < bd:
			bd = dd
			best = l
	return best

## Why the wilds at p are off-limits for building ("" if fine): villages, landmarks, roads, the crypt.
func wild_reason(p: Vector3, margin: float, near_village_ok := false) -> String:
	if not near_village_ok and Layout.in_safe(p, 6.0 + margin):
		return "Too close to Hearthvale"
	if Layout.dungeon_dist(p.x, p.z) < 8.0 + margin:
		return "Too close to the crypt"
	for q in Layout.pois:
		var k: String = q["kind"]
		if k in ["deer", "birds", "plot", "village"]:
			continue
		if Vector2(p.x - q["pos"].x, p.z - q["pos"].z).length() < float(q["r"]) * 0.8 + margin:
			return "Too close to %s" % (q["name"] if q["name"] != "" else "a landmark")
	for lot in lots:
		var l: BuildLot = lot
		if not l.editable and l.contains_xz(p, 4.0 + margin):
			return "Too close to a house"
	return ""

func homesite_center(p: Vector3) -> Vector3:
	return Vector3(snappedf(p.x, Layout.STEP), p.y, snappedf(p.z, Layout.STEP))

func homesite_rect(c: Vector3) -> Rect2:
	var hs := HOMESITE_CELLS * CELL * 0.5
	return Rect2(c.x - hs, c.z - hs, hs * 2.0, hs * 2.0)

## Validity for staking a homesite centred at c ("" if fine).
func homesite_reason(c: Vector3) -> String:
	if Game.tool_tier("digging") <= 0:
		return "You need a shovel to level a homesite (forge one from iron)"
	if homesite_lots.size() >= MAX_HOMESITES:
		return "You already have %d homesites" % MAX_HOMESITES
	var r := homesite_rect(c)
	var span := r.grow(Terrain.BLEND)
	if c.x - span.size.x * 0.5 < Layout.X_MIN + 30.0 or c.x + span.size.x * 0.5 > Layout.X_MAX - 30.0 or c.z - span.size.y * 0.5 < Layout.Z_MIN + 30.0 or c.z + span.size.y * 0.5 > Layout.Z_MAX - 30.0:
		return "Too close to the edge of the vale"
	for lot in lots:
		var l: BuildLot = lot
		var lr := Rect2(l.origin.x, l.origin.z, l.w * CELL, l.d * CELL)
		if lr.grow(Terrain.BLEND + 4.0).intersects(r):
			return "Too close to another building"
	var wr := wild_reason(c, 14.0)
	if wr != "":
		return wr
	for v in get_tree().get_nodes_in_group("ore_veins"):
		if r.grow(Terrain.BLEND + 2.0).has_point(Vector2((v as Node3D).global_position.x, (v as Node3D).global_position.z)):
			return "An ore vein is in the way - mine somewhere else"
	if Layout.road_dist(c.x, c.z) < 18.0:
		return "Too close to the road"
	var lo := INF
	var hi := -INF
	for i in 5:
		for j in 5:
			var h := Layout.height(r.position.x + r.size.x * i / 4.0, r.position.y + r.size.y * j / 4.0)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	if lo < Layout.WATER_Y + 0.4:
		return "Too wet to build here"
	if hi - lo > 7.0:
		return "Too steep to level here"
	if not Game.can_afford(PIECES["homesite"]["cost"]):
		return "Not enough materials"
	return ""

## Stakes and levels a homesite (through the world: terrain, trees, rocks, navigation).
func place_homesite(c: Vector3) -> BuildPiece:
	var why := homesite_reason(c)
	if why != "":
		Game.notify.emit(why, Color(1, 0.5, 0.4))
		return null
	Game.pay(PIECES["homesite"]["cost"])
	if Game.world:
		Game.world.make_homesite(c)
	return null

## Adds the editable lot for a homesite record {x, z, size, h}.
func add_homesite_lot(hs: Dictionary) -> BuildLot:
	var lot := add_lot("homesite_%d" % homesite_lots.size(), Vector3(float(hs["x"]), float(hs["h"]) + FOUND_H, float(hs["z"])), HOMESITE_CELLS, HOMESITE_CELLS, true)
	homesite_lots.append(lot)
	var hsz := HOMESITE_CELLS * CELL
	for p in [Vector2(0, 0), Vector2(hsz, 0), Vector2(0, hsz), Vector2(hsz, hsz)]:
		var post := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.1
		cm.bottom_radius = 0.13
		cm.height = 1.3
		post.mesh = cm
		post.material_override = mats["timber"]
		post.position = Vector3(lot.origin.x + p.x, lot.origin.y - FOUND_H + 0.65, lot.origin.z + p.y)
		lot.root.add_child(post)
	return lot

# ------------------------------------------------------------------ village houses
## Builds a furnished house on a non-editable lot. w,d in cells (d = 1 or 2). Door on the south side.
func build_house(name_: String, corner: Vector3, w: int, d: int, roof_mat: String = "roof", stone: bool = false, furnish: Array = []) -> BuildLot:
	var lot := add_lot(name_, corner, w, d, false)
	var door_i := w / 2
	for i in w:
		for j in d:
			spawn(lot, "timber_floor", {"i": i, "j": j, "level": 0})
	for i in w:
		spawn(lot, "stone_wall" if stone else ("window_wall" if i % 2 == 1 else "wall"), {"i": i, "j": 0, "side": 0, "level": 0})
		var south := "door_wall" if i == door_i else ("window_wall" if (i % 2 == 0 and not stone) else ("stone_wall" if stone else "wall"))
		spawn(lot, south, {"i": i, "j": d, "side": 0, "level": 0})
	for j in d:
		spawn(lot, "stone_wall" if stone else "window_wall", {"i": 0, "j": j, "side": 1, "level": 0})
		spawn(lot, "stone_wall" if stone else "wall", {"i": w, "j": j, "side": 1, "level": 0})
	spawn(lot, "door", {"i": door_i, "j": d, "side": 0, "level": 0})
	for i in w:
		if d == 2:
			spawn(lot, "roof", {"i": i, "j": 0, "level": 0, "rot": 2})
			spawn(lot, "roof", {"i": i, "j": 1, "level": 0, "rot": 0})
		else:
			spawn(lot, "roof", {"i": i, "j": 0, "level": 0, "rot": 0})
	for j in d:
		var r := (1 if j == 0 else 0) if d == 2 else 0
		spawn(lot, "gable", {"i": 0, "j": j, "side": 1, "level": 0, "rot": r})
		spawn(lot, "gable", {"i": w, "j": j, "side": 1, "level": 0, "rot": r})
	if roof_mat == "thatch":
		for p in lot.pieces.values():
			if (p as BuildPiece).def_id == "roof":
				for mi in (p as Node).find_children("*", "MeshInstance3D", true, false):
					if (mi as MeshInstance3D).mesh is PlaneMesh:
						(mi as MeshInstance3D).material_override = mats["thatch"]
	for f in furnish:
		spawn(lot, f[0], {"pos": corner + f[1], "yaw": f[2]})
	return lot
