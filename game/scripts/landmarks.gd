class_name Landmarks
extends Node
## v0.5 landmarks (Dad: "cemetery, abandoned houses, caves, catacombs and a castle"). Each one has
## an outdoor shell in the world and, behind its door, an interior: a separate set of rooms built
## the first time you go in, far outside the map (x > 1000), reached through a fade. Interiors
## have their own monsters (spawners that only wake while you are inside), chests, quest items and
## secret doors - cracked walls that slide away when you search them.

const CELL := 4.0
const IX := 1400.0          # interiors live at x = IX + n * 420
const WALL_H := 4.0

## Interior plans on a 4 m grid: rooms [x0, z0, x1, z1) in cells. Cell (0, 0) holds the way out.
## secret: the hidden cell and the side the secret wall faces (the room it opens from).
const PLANS := {
	"catacombs": {"title": "Greyholm Catacombs", "style": "crypt",
		"rooms": [[0, 0, 2, 3], [0, 3, 1, 5], [-2, 5, 4, 9], [4, 6, 6, 7], [6, 4, 9, 9], [-4, 7, -2, 8], [-7, 5, -4, 10], [6, 10, 9, 12],
			# v0.19.1: the vast catacombs - a west ossuary wing down to the Deep Ossuary, an east crypt hall with a lever vault
			[-6, 10, -5, 13], [-9, 13, -3, 17], [-12, 14, -9, 15], [-15, 12, -12, 18], [9, 5, 12, 6], [12, 2, 17, 8], [13, 9, 16, 12]],
		"secrets": [{"cell": [14, 8], "from": [0, -1]}],
		"puzzles": [{"kind": "levers", "at": [[12.5, 3.5], [14.5, 2.5], [16.5, 3.5]], "signs": ["moon", "sun", "star"], "code": [1, 0, 2], "opens": "#1"}],
		"inscriptions": [[[14.5, 6.5], "A worn plaque", "Here lie the honoured of the Ninth, who marched by day, kept watch by night and slept beneath the stars.\n\n[i]Three iron levers stand along the far wall, each marked with a sign.[/i]"],
			[[-6.5, 15.5], "Ossuary niche", "Skulls stacked to the ceiling, thousands of them, each with a Legion number painted on the brow. Cold air breathes up from further west, from somewhere deeper."]],
		"secret": {"cell": [7, 9], "from": [0, -1]},
		"spawns": [["skeleton", [1, 7], 3, true], ["skeleton_archer", [7, 6], 2, false], ["skeleton_mage", [-5.5, 7.5], 1, false], ["skeleton_warrior", [7.5, 7.5], 1, true], ["skeleton", [-5.5, 6], 2, true],
			["dark_elf", [2.5, 5.8], 2, false], ["giant_bat", [-5.5, 9.0], 2, false],   # v0.13: Seck thralls stand watch over the dead
			["skeleton", [-6.0, 15.0], 3, true], ["skeleton_archer", [-4.0, 13.5], 2, false], ["skeleton_warrior", [-13.5, 13.5], 2, true], ["giant_bat", [-10.5, 14.5], 2, false],
			["skeleton_mage", [14.5, 5.5], 1, false], ["skeleton", [13.0, 6.5], 3, true], ["skeleton_warrior", [16.0, 6.5], 1, true]],
		"chests": [[[-6.5, 9.4], "sarcophagus", 4], [[-4.5, 9.4], "sarcophagus", 3], [[2.5, 8.4], "urn", 3], [[8.4, 4.6], "bone_pile", 3], [[8.4, 11.4], "treasure", 5],
			[[-8.4, 16.4], "sarcophagus", 4], [[-3.6, 16.4], "urn", 4], [[-14.4, 12.6], "bone_pile", 4], [[12.6, 7.4], "sarcophagus", 4],
			[[13.6, 11.4], "treasure", 6], [[15.4, 11.4], "sarcophagus", 5], [[14.5, 9.6], "urn", 5]],
		"item": ["heirloom_locket", [7.5, 11.0]],
		# v0.8.1: behind the hidden room, a barred stair down into the Underhalls (opened by Hessa's quest)
		"stairs": [["underhalls", [6.5, 11.3], "unlock_deep_catacombs", "A stairway into the dark, barred by a rusted gate. Its lock is shaped like a locket - Old Hessa might know something."],
			["ossuary", [-13.5, 16.5], "", ""]]},
	"keep": {"title": "Fort Varn Keep", "style": "castle",
		"rooms": [[0, 0, 3, 2], [1, 2, 2, 4], [-2, 4, 5, 10], [-6, 5, -3, 8], [-3, 6, -2, 7], [0, 10, 3, 14], [4, 11, 7, 14],
			# v0.19.1: the bigger castle - barracks and chapel to the east, the upper court, kitchens over the cellars
			[5, 6, 7, 7], [7, 3, 12, 9], [12, 5, 14, 6], [14, 2, 18, 9], [9, 9, 10, 17], [3, 17, 10, 21], [-5, 8, -4, 11], [-8, 11, -2, 15], [14, 10, 18, 13]],
		"secret": {"cell": [3, 12], "from": [-1, 0]},
		"secrets": [{"cell": [16, 9], "from": [0, -1]}],
		"puzzles": [{"kind": "braziers", "at": [[14.5, 2.5], [17.5, 2.5], [14.5, 8.5], [17.5, 8.5]], "time": 25.0, "opens": "#1"}],
		"inscriptions": [[[16.0, 5.5], "Chapel altar", "Carved along the altar: [i]Four flames for the four gates of Varn. Light them together and the saint's door will open.[/i]\n\nThe braziers in the corners are cold. Lit ones won't stay lit for long on their own."]],
		"spawns": [["bandit", [1.5, 6], 3, false], ["bandit_archer", [3.5, 8.5], 2, false], ["bandit", [-4.5, 6.5], 3, false], ["bandit_lord", [1.5, 12.5], 1, false], ["bandit", [0.5, 11.5], 1, false],
			["bandit", [9.5, 5.5], 4, false], ["bandit_archer", [10.5, 3.5], 2, false], ["orc_raider", [16.0, 6.0], 2, false], ["ogre", [6.0, 19.0], 1, false], ["bandit_archer", [4.0, 18.0], 2, false],
			["bandit", [-5.0, 13.0], 3, false]],
		"chests": [[[-5.5, 7.4], "chest", 4], [[-0.8, 9.4], "barrel", 3], [[4.5, 9.4], "crate", 3], [[5.5, 13.4], "treasure", 6], [[6.4, 11.6], "treasure", 5],
			[[7.6, 8.4], "crate", 4], [[11.4, 8.4], "chest", 4], [[8.4, 20.4], "chest", 5], [[3.6, 20.4], "barrel", 4], [[-7.4, 14.4], "barrel", 3],
			[[14.6, 12.4], "treasure", 7], [[17.4, 12.4], "chest", 6]],
		"stairs": [["keep_dungeon", [-6.5, 12.5], "", ""]],
		"item": []},
	"cave": {"title": "Mossback Cave", "style": "cave",
		"rooms": [[0, 0, 2, 2], [0, 2, 1, 5], [-3, 5, 3, 9], [3, 6, 6, 7], [6, 4, 9, 8], [-7, 6, -4, 9], [9, 6, 12, 7], [12, 3, 16, 10]],
		"secret": {"cell": [-4, 7], "from": [1, 0]},
		"spawns": [["lizardman", [0, 7], 3, false], ["lizardman", [7.5, 5], 2, false], ["lizard_shaman", [7.5, 7], 1, false], ["giant_bat", [-5.5, 7.5], 3, false],
			["giant_snake", [14.0, 6.5], 2, false], ["green_slime", [13.5, 4.5], 2, false]],
		"chests": [[[-6.5, 8.4], "treasure", 5], [[2.4, 8.4], "bone_pile", 3], [[-2.4, 5.4], "urn", 3], [[15.4, 9.4], "bone_pile", 4]],
		"stairs": [["deep_cave", [14.5, 8.5], "", ""]],
		"captive": [8.0, 6.5], "item": []},
	"farmhouse": {"title": "Abandoned Farmhouse", "style": "house",
		"rooms": [[0, 0, 3, 2], [3, 0, 5, 2], [0, 2, 2, 4], [4, 3, 6, 5]],
		"secret": {"cell": [4, 2], "from": [0, -1]},
		"spawns": [["goblin_scout", [1.5, 1], 2, false], ["goblin", [1, 3], 1, false]],
		"chests": [[[4.5, 0.4], "barrel", 2], [[0.4, 3.5], "chest", 2], [[5.4, 4.6], "chest", 3]],
		"item": ["lost_ledger", [4.6, 4.0]]},
	"cottage": {"title": "Widow's Cottage", "style": "house",
		"rooms": [[0, 0, 3, 3], [3, 1, 5, 3], [0, 4, 3, 6]],
		"secret": {"cell": [1, 3], "from": [0, -1]},
		"spawns": [["cultist", [1.5, 1.5], 2, false], ["cultist", [4, 2], 1, false]],
		"chests": [[[4.5, 2.6], "chest", 3], [[1.5, 5.6], "treasure", 4]],
		"item": []},
	# ---- v0.8.1: hidden depths under Greyholm (reached by stairs, no door outside)
	"underhalls": {"title": "The Underhalls", "style": "crypt", "dark": true, "up": ["catacombs", [6.2, 10.2]],
		"rooms": [[0, 0, 2, 3], [0, 3, 1, 6], [-3, 6, 4, 10], [4, 7, 7, 8], [7, 5, 11, 11], [8, 11, 9, 14], [6, 14, 11, 18], [-6, 8, -3, 9], [-9, 6, -6, 12]],
		"secret": {"cell": [-8, 12], "from": [0, -1], "stone": true},
		"stones": [[[-8.55, 7.5], "moon"], [[-8.55, 9.0], "spider"], [[-8.55, 10.5], "skull"]],
		"stairs": [["spider_lair", [-7.5, 12.7], "", ""]],
		"spawns": [["dark_elf", [1, 8], 3, false], ["dark_elf_mage", [2.5, 6.8], 1, false], ["dark_elf_mage", [9, 7], 2, false], ["dark_elf", [9, 9.5], 2, false],
			["dark_elf", [-7.5, 8.5], 2, false], ["dark_elf_mage", [7, 15], 1, false], ["dark_elf_archmage", [8.5, 16.5], 1, false], ["green_slime", [-4.5, 8.5], 2, false]],
		"chests": [[[-2.4, 9.4], "chest", 5], [[10.4, 5.6], "urn", 5], [[10.4, 10.4], "sarcophagus", 6], [[10.4, 17.4], "treasure", 7], [[6.6, 17.4], "treasure", 6], [[-6.6, 6.6], "bone_pile", 5]],
		"item": []},
	"spider_lair": {"title": "Lair of the Broodmother", "style": "cave", "webs": true, "up": ["underhalls", [-7.5, 11.4]],
		"rooms": [[0, 0, 2, 2], [0, 2, 1, 5], [-3, 5, 4, 10], [4, 6, 7, 7], [7, 4, 12, 10], [-6, 7, -3, 8], [-9, 5, -6, 10], [8, 10, 10, 13], [6, 13, 12, 19]],
		"web_patches": [[0.5, 4.0, 1.6], [-1.0, 7.5, 2.2], [2.5, 8.8, 1.8], [5.5, 6.5, 1.4], [9.5, 7.5, 2.4], [-7.5, 7.0, 2.0], [9.0, 11.5, 1.6], [8.0, 15.5, 2.2], [10.5, 17.0, 2.0]],
		"spawns": [["giant_spider", [1, 7], 3, false], ["giant_spider", [9.5, 6], 2, false], ["giant_spider", [-7.5, 7.5], 2, false], ["giant_spider", [9, 11.5], 1, false],
			["giant_spider", [7.5, 15], 2, false], ["broodmother", [9, 16.8], 1, false], ["giant_bat", [-7.5, 9.0], 2, false]],
		"chests": [[[11.4, 18.4], "treasure", 7], [[6.6, 18.4], "bone_pile", 6], [[-8.6, 9.4], "bone_pile", 5], [[11.4, 4.6], "urn", 5], [[-2.4, 9.4], "bone_pile", 4]],
		"item": []},
	# ---- v0.19.1: deeper levels. Catacombs -> Deep Ossuary -> Vault of the Ninth; Fort Varn Keep -> the
	# cellars and cells; Mossback Cave -> the Glowing Deep. Each has a puzzle-locked secret and a boss.
	"ossuary": {"title": "The Deep Ossuary", "style": "crypt", "dark": true, "up": ["catacombs", [-13.5, 15.5]],
		"rooms": [[0, 0, 2, 3], [0, 3, 1, 6], [-3, 6, 4, 11], [4, 8, 8, 9], [8, 5, 13, 12], [9, 12, 10, 15], [6, 15, 13, 20], [-7, 8, -3, 9], [-11, 5, -7, 13], [-3, 12, 1, 15]],
		"secret": {"cell": [-1, 11], "from": [0, -1], "puzzle": true},
		"puzzles": [{"kind": "braziers", "at": [[-2.5, 6.5], [3.5, 6.5], [-2.5, 10.5], [3.5, 10.5]], "time": 20.0, "opens": ""}],
		"inscriptions": [[[0.5, 8.5], "Bone-mosaic floor", "A mosaic of finger bones: four flames around a sealed door. Under it, in Legion script: [i]Light the dead home, all at once.[/i]"]],
		"spawns": [["skeleton", [0.5, 8.5], 3, true], ["skeleton_archer", [10.5, 6.5], 2, false], ["skeleton_warrior", [10.5, 10.0], 2, true], ["skeleton_mage", [-9.0, 6.5], 1, false],
			["skeleton", [-9.0, 11.0], 3, true], ["giant_bat", [6.0, 8.5], 3, false], ["green_slime", [-5.0, 8.5], 2, false], ["skeleton_warrior", [9.5, 17.5], 2, true], ["skeleton_mage", [11.5, 17.5], 1, false]],
		"chests": [[[-10.4, 5.6], "sarcophagus", 5], [[-7.6, 12.4], "urn", 5], [[12.4, 5.6], "bone_pile", 5], [[12.4, 11.4], "sarcophagus", 6],
			[[-2.6, 14.4], "treasure", 7], [[0.4, 14.4], "sarcophagus", 6], [[6.6, 19.4], "urn", 6]],
		"stairs": [["bone_vault", [10.5, 19.0], "", ""]],
		"item": []},
	"bone_vault": {"title": "Vault of the Ninth", "style": "crypt", "dark": true, "up": ["ossuary", [10.5, 18.0]],
		"rooms": [[0, 0, 2, 2], [0, 2, 1, 6], [-4, 6, 5, 14], [-8, 8, -4, 10], [5, 9, 9, 11], [0, 14, 1, 16], [-4, 16, 5, 22], [10, 8, 13, 13]],
		"secret": {"cell": [9, 10], "from": [-1, 0], "puzzle": true},
		"puzzles": [{"kind": "levers", "at": [[-3.5, 6.5], [0.5, 6.5], [4.5, 6.5]], "signs": ["star", "moon", "sun"], "code": [2, 1, 0], "opens": ""}],
		"inscriptions": [[[0.5, 12.5], "The Ninth's oath", "Carved over the hall: [i]We rise with the sun, we march by the moon, we rest under the stars. So the Ninth keeps the seals.[/i]\n\nThree levers stand along the entry wall, marked with a sun, a moon and a star."],
			[[-6.5, 9.5], "A dying soldier's scratching", "[i]The King of Bones was our own captain once. He swore to guard the seal past death. He kept his word. Pray he never wakes.[/i]"]],
		"spawns": [["skeleton_warrior", [0.5, 9.0], 3, true], ["skeleton_archer", [3.5, 12.5], 2, false], ["skeleton_mage", [-6.5, 8.5], 2, false], ["skeleton", [7.0, 10.0], 3, true],
			["ossuary_king", [0.5, 19.5], 1, true], ["skeleton_warrior", [-3.0, 20.5], 2, true]],
		"chests": [[[-7.6, 9.4], "sarcophagus", 6], [[8.4, 9.6], "urn", 6], [[11.5, 12.4], "treasure", 8], [[12.4, 8.6], "sarcophagus", 7], [[4.4, 21.4], "treasure", 8], [[-3.4, 21.4], "sarcophagus", 7]],
		"item": []},
	"keep_dungeon": {"title": "Cellars of Fort Varn", "style": "castle", "dark": true, "up": ["keep", [-6.5, 11.5]],
		"rooms": [[0, 0, 2, 2], [0, 2, 1, 5], [-4, 5, 5, 8], [-4, 8, -3, 10], [-2, 8, -1, 10], [1, 8, 2, 10], [3, 8, 4, 10], [5, 6, 9, 7], [9, 3, 14, 11], [-9, 4, -5, 9]],
		"secret": {"cell": [-5, 6], "from": [1, 0], "puzzle": true},
		"puzzles": [{"kind": "levers", "at": [[-3.5, 5.5], [0.5, 5.5], [4.5, 5.5]], "signs": ["key", "chain", "skull"], "code": [1, 0, 2], "opens": ""}],
		"inscriptions": [[[10.5, 9.5], "The gaoler's slate", "Chalked on a slate by the door: [i]Strongroom - chain first, then the key, then the skull. Forget the order and the bolts slam back. - B.[/i]"]],
		"spawns": [["bandit", [0.5, 6.5], 3, false], ["bandit_archer", [7.0, 6.5], 2, false], ["orc_raider", [11.5, 5.0], 2, false], ["gaoler", [11.5, 8.0], 1, false], ["green_slime", [-3.5, 9.0], 1, false], ["giant_bat", [1.5, 9.0], 2, false]],
		"chests": [[[-1.5, 9.4], "crate", 4], [[3.5, 9.4], "barrel", 4], [[13.4, 3.6], "chest", 6], [[13.4, 10.4], "treasure", 7], [[-8.4, 4.6], "treasure", 8], [[-8.4, 8.4], "chest", 7]],
		"item": []},
	"deep_cave": {"title": "The Glowing Deep", "style": "cave", "up": ["cave", [13.5, 8.5]],
		"rooms": [[0, 0, 2, 2], [0, 2, 1, 6], [-4, 6, 4, 11], [4, 8, 8, 9], [8, 5, 13, 13], [-9, 7, -4, 9], [-12, 4, -9, 12], [9, 13, 10, 16], [6, 16, 13, 21], [-12, 13, -9, 16]],
		"secret": {"cell": [-11, 12], "from": [0, -1], "puzzle": true},
		"puzzles": [{"kind": "stones", "at": [[[-11.5, 5.0], "moon"], [[-11.5, 7.5], "spider"], [[-11.5, 10.0], "skull"]], "answer": "moon", "opens": ""}],
		"inscriptions": [[[-10.5, 8.5], "Scratched into the rock", "An old miner's marks: [i]Only the moon sees into the deep. Turn her face to us.[/i]"]],
		"spawns": [["giant_bat", [0.5, 8.5], 4, false], ["green_slime", [-2.0, 9.5], 2, false], ["giant_snake", [10.5, 7.0], 2, false], ["lizardman", [10.5, 11.0], 3, false],
			["lizard_shaman", [-10.5, 6.0], 1, false], ["giant_snake", [-7.0, 8.0], 1, false], ["viper_queen", [9.5, 19.0], 1, false], ["giant_snake", [7.5, 17.5], 2, false]],
		"chests": [[[12.4, 5.6], "bone_pile", 5], [[-11.4, 4.6], "urn", 5], [[12.4, 20.4], "treasure", 7], [[6.6, 20.4], "bone_pile", 6], [[-11.4, 15.4], "treasure", 8], [[-9.6, 15.4], "bone_pile", 7]],
		"item": []},
}
const BOSS_TYPES := ["bandit_lord", "dark_elf_archmage", "broodmother", "ossuary_king", "gaoler", "viper_queen"]   # interior bosses don't respawn
const OF_KIND := {"cemetery": "catacombs", "castle": "keep", "cave": "cave", "farmstead": "farmhouse", "cottage": "cottage"}

var world: World
var sites := {}          # interior id -> {poi, door (outside stand point), yaw, index}
var built := {}          # interior id -> Node3D
var inside := ""         # interior the party is in
var secret_walls := {}   # interior id -> SecretWall
var shrine: Node3D

# ================================================================== outdoors
func build_outdoor(rng: RandomNumberGenerator) -> void:
	var idx := 0
	for q in Layout.pois:
		var k: String = q["kind"]
		if k == "grove":
			_grove(q)
			continue
		if not OF_KIND.has(k):
			continue
		var c: Vector3 = q["pos"]
		var yaw := PoiBuilder._face_road(c)
		var root := Node3D.new()
		root.name = "LM_" + k
		world.add_child(root)
		root.position = Vector3(c.x, world.terrain.height_at(c.x, c.z), c.z)
		root.rotation.y = yaw
		var door_local := Vector3.ZERO
		match k:
			"cemetery": door_local = _cemetery(root, q, rng)
			"castle": door_local = _castle(root, q, rng)
			"cave": door_local = _cave_mouth(root, q, rng)
			"farmstead": door_local = _ruin_house(root, q, rng, 9.0, 7.0)
			"cottage": door_local = _ruin_house(root, q, rng, 7.0, 6.0)
		var iid: String = OF_KIND[k]
		var door_w := root.global_transform * door_local
		var out_dir := Basis(Vector3.UP, yaw) * Vector3(0, 0, 1)
		var stand := door_w + out_dir * 2.4
		stand.y = world.terrain.height_at(stand.x, stand.z)
		sites[iid] = {"poi": q, "stand": stand, "yaw": yaw, "index": idx}
		idx += 1
		var e := Entrance.new()
		e.lm = self
		e.interior = iid
		e.label = "Enter " + String(PLANS[iid]["title"])
		world.add_child(e)
		e.global_position = Vector3(door_w.x, world.terrain.height_at(door_w.x, door_w.z), door_w.z) + out_dir * 0.6
		e.rotation.y = yaw

func _y(root: Node3D, lx: float, lz: float) -> float:
	## local y that puts something on the ground at local (lx, lz)
	var wp := root.global_transform * Vector3(lx, 0, lz)
	return world.terrain.height_at(wp.x, wp.z) - root.position.y

func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, collide := true, rot_y := 0.0) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = rot_y
	parent.add_child(mi)
	if collide:
		var b := StaticBody3D.new()
		b.collision_layer = 1
		b.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		b.add_child(cs)
		b.position = pos
		b.rotation.y = rot_y
		parent.add_child(b)
	return mi

func _model(parent: Node3D, dir: String, name: String, pos: Vector3, yaw := 0.0, s := 1.0) -> Node3D:
	var m := Assets.model(dir, name)
	m.position = pos
	m.rotation.y = yaw
	m.scale = Vector3.ONE * s
	parent.add_child(m)
	return m

func _light(parent: Node3D, pos: Vector3, col: Color, energy: float, rng_: float, night_only := true) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng_
	l.position = pos
	parent.add_child(l)
	if night_only:
		world.night_lights.append(l)
	return l

## A graveyard inside a low wall, dead trees, crooked headstones and a stone mausoleum whose
## door leads down into the catacombs.
func _cemetery(root: Node3D, q: Dictionary, rng: RandomNumberGenerator) -> Vector3:
	var stone := Assets.pbr("stone", 0.5, Color(0.62, 0.62, 0.6))
	var dark := Assets.pbr("stone", 0.5, Color(0.42, 0.42, 0.44))
	var hw := 17.0
	for side in 4:
		var yaw := side * PI * 0.5
		var b := Basis(Vector3.UP, yaw)
		var segs := 8
		for i in segs:
			var t := -hw + (i + 0.5) * (2.0 * hw / segs)
			if side == 0 and abs(t) < 4.0:
				continue   # gate in the front wall
			var lp := b * Vector3(t, 0, hw)
			_box(root, Vector3(2.0 * hw / segs + 0.05, 1.1, 0.5), Vector3(lp.x, _y(root, lp.x, lp.z) + 0.45, lp.z), stone, true, yaw)
	for sx in [-4.2, 4.2]:
		_box(root, Vector3(0.8, 2.4, 0.8), Vector3(sx, _y(root, sx, hw) + 1.1, hw), dark)
	# headstones in rows
	for row in 4:
		for col in 7:
			if rng.randf() < 0.2:
				continue
			var lx := -12.0 + col * 4.0 + rng.randf_range(-0.5, 0.5)
			var lz := -8.0 + row * 5.0 + rng.randf_range(-0.4, 0.4) + 4.0
			if abs(lx) < 4.5 and lz < 0.0:
				continue
			var gs := _box(root, Vector3(0.8, 1.0 + rng.randf() * 0.5, 0.22), Vector3(lx, _y(root, lx, lz) + 0.45, lz), stone if rng.randf() < 0.6 else dark, false)
			gs.rotation = Vector3(rng.randf_range(-0.15, 0.15), rng.randf_range(-0.2, 0.2), rng.randf_range(-0.12, 0.12))
			_box(root, Vector3(0.9, 0.1, 1.8), Vector3(lx, _y(root, lx, lz + 1.0) + 0.02, lz + 1.0), Assets.pbr("dirt", 0.5, Color(0.5, 0.42, 0.34)), false)
			if rng.randf() < 0.25:
				_model(root, "dungeon", "candle_lit", Vector3(lx + 0.6, _y(root, lx + 0.6, lz + 0.3), lz + 0.3), 0.0, 1.2)
	for p in [Vector3(-13, 0, -12), Vector3(12, 0, 10), Vector3(-14, 0, 12)]:
		_model(root, "nature", "dead_tree_%d" % (1 + rng.randi() % 2), Vector3(p.x, _y(root, p.x, p.z), p.z), rng.randf() * TAU, 1.6)
	# mausoleum
	var my := _y(root, 0, -10)
	_box(root, Vector3(7.0, 0.5, 7.0), Vector3(0, my + 0.1, -10), dark)
	_box(root, Vector3(6.0, 4.0, 0.6), Vector3(0, my + 2.3, -13.2), stone)
	_box(root, Vector3(0.6, 4.0, 6.0), Vector3(-2.7, my + 2.3, -10), stone)
	_box(root, Vector3(0.6, 4.0, 6.0), Vector3(2.7, my + 2.3, -10), stone)
	_box(root, Vector3(2.0, 4.0, 0.6), Vector3(-2.0, my + 2.3, -7.0), stone)
	_box(root, Vector3(2.0, 4.0, 0.6), Vector3(2.0, my + 2.3, -7.0), stone)
	_box(root, Vector3(2.0, 1.2, 0.6), Vector3(0, my + 3.7, -7.0), stone)
	_box(root, Vector3(7.0, 0.5, 7.4), Vector3(0, my + 4.5, -10.0), dark)
	var roof := PrismMesh.new()
	roof.size = Vector3(7.2, 1.8, 7.6)
	var rmi := MeshInstance3D.new()
	rmi.mesh = roof
	rmi.material_override = Assets.pbr("roof", 0.5, Color(0.5, 0.52, 0.58))
	rmi.position = Vector3(0, my + 5.65, -10.0)
	root.add_child(rmi)
	_box(root, Vector3(2.0, 2.8, 0.1), Vector3(0, my + 1.7, -6.95), Assets.flat(Color(0.02, 0.02, 0.025)), false)
	for sx in [-1.4, 1.4]:
		_model(root, "dungeon", "torch_mounted", Vector3(sx, my + 2.4, -6.6), 0.0)
		_light(root, Vector3(sx, my + 3.0, -6.2), Color(1.0, 0.55, 0.3), 1.4, 8.0, false)
	return Vector3(0, my, -6.7)

## A ruined castle: curtain walls with gaps, four round towers and a gatehouse keep.
func _castle(root: Node3D, q: Dictionary, rng: RandomNumberGenerator) -> Vector3:
	var stone := Assets.pbr("stone", 0.35, Color(0.7, 0.68, 0.64))
	var dark := Assets.pbr("stone", 0.35, Color(0.5, 0.48, 0.46))
	var hw := 24.0
	for side in 4:
		var yaw := side * PI * 0.5
		var b := Basis(Vector3.UP, yaw)
		var segs := 8
		for i in segs:
			var t := -hw + (i + 0.5) * (2.0 * hw / segs)
			if side == 0 and abs(t) < 5.0:
				continue   # the gate
			if rng.randf() < 0.12:
				continue   # collapsed section
			var lp := b * Vector3(t, 0, hw)
			var h := 5.0 + rng.randf() * 1.5
			_box(root, Vector3(2.0 * hw / segs + 0.05, h, 1.6), Vector3(lp.x, _y(root, lp.x, lp.z) + h * 0.5 - 0.4, lp.z), stone, true, yaw)
			# crenellations
			if i % 2 == 0:
				_box(root, Vector3(1.2, 0.8, 1.7), Vector3(lp.x, _y(root, lp.x, lp.z) + h, lp.z), stone, false, yaw)
	for cx in [-hw, hw]:
		for cz in [-hw, hw]:
			var cm := CylinderMesh.new()
			cm.top_radius = 3.2
			cm.bottom_radius = 3.6
			cm.height = 10.0
			var mi := MeshInstance3D.new()
			mi.mesh = cm
			mi.material_override = dark
			mi.position = Vector3(cx, _y(root, cx, cz) + 4.6, cz)
			root.add_child(mi)
			var cone := CylinderMesh.new()
			cone.top_radius = 0.1
			cone.bottom_radius = 3.9
			cone.height = 4.0
			var ci := MeshInstance3D.new()
			ci.mesh = cone
			ci.material_override = Assets.pbr("roof", 0.4, Color(0.45, 0.3, 0.28))
			ci.position = mi.position + Vector3(0, 7.0, 0)
			root.add_child(ci)
			var body := StaticBody3D.new()
			body.collision_layer = 1
			var cs := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = 3.6
			cyl.height = 12.0
			cs.shape = cyl
			body.add_child(cs)
			body.position = mi.position
			body.set_meta("no_climb", true)
			root.add_child(body)
	for sx in [-4.6, 4.6]:
		_box(root, Vector3(2.2, 8.0, 2.4), Vector3(sx, _y(root, sx, hw) + 3.6, hw), dark)
		_model(root, "dungeon", "banner_red", Vector3(sx, _y(root, sx, hw) + 3.0, hw + 1.25), 0.0, 1.4)
	# the keep
	var ky := _y(root, 0, -6)
	_box(root, Vector3(18.0, 11.0, 12.0), Vector3(0, ky + 5.0, -10.0), stone)
	_box(root, Vector3(19.0, 0.8, 13.0), Vector3(0, ky + 10.8, -10.0), dark, false)
	for i in 7:
		_box(root, Vector3(1.3, 1.0, 1.3), Vector3(-8.5 + i * 2.85, ky + 11.6, -3.9), stone, false)
	_box(root, Vector3(3.2, 4.2, 0.1), Vector3(0, ky + 2.1, -3.95), Assets.flat(Color(0.03, 0.025, 0.02)), false)
	_box(root, Vector3(4.2, 0.5, 0.5), Vector3(0, ky + 4.4, -3.8), dark, false)
	for sx in [-2.4, 2.4]:
		_model(root, "dungeon", "torch_mounted", Vector3(sx, ky + 2.6, -3.7), 0.0)
		_light(root, Vector3(sx, ky + 3.2, -3.2), Color(1.0, 0.6, 0.32), 1.6, 9.0, false)
	for p in [Vector3(-12, 0, 8), Vector3(10, 0, 12), Vector3(14, 0, -2)]:
		_model(root, "dungeon", ["rubble_large", "rubble_half"][rng.randi() % 2], Vector3(p.x, _y(root, p.x, p.z), p.z), rng.randf() * TAU, 1.6)
	return Vector3(0, ky, -3.6)

## A cave mouth in a heap of boulders, the way into the lizardmen's den.
func _cave_mouth(root: Node3D, q: Dictionary, rng: RandomNumberGenerator) -> Vector3:
	var rock := Assets.pbr("rock", 0.35, Color(0.62, 0.6, 0.55))
	var cy := _y(root, 0, -4)
	var hill := SphereMesh.new()
	hill.radius = 11.0
	hill.height = 13.0
	var hm := MeshInstance3D.new()
	hm.mesh = hill
	hm.material_override = rock
	hm.position = Vector3(0, cy - 1.0, -10.0)
	hm.scale = Vector3(1.2, 0.75, 1.0)
	root.add_child(hm)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.set_meta("no_climb", true)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 10.5
	cyl.height = 10.0
	cs.shape = cyl
	body.add_child(cs)
	body.position = Vector3(0, cy + 3.0, -10.5)
	root.add_child(body)
	for i in 9:
		var a := -0.3 * PI + i * 0.075 * PI
		var p := Vector3(sin(a) * 6.0, 0, -6.0 + cos(a) * 1.0)
		if abs(p.x) < 1.8:
			continue
		var rk := _model(root, "nature", "rocks_dark", Vector3(p.x, _y(root, p.x, p.z) - 0.2, p.z), rng.randf() * TAU, rng.randf_range(0.9, 1.4))
		var ab := Assets.aabb_of(Assets.model_path("nature", "rocks_dark"))
		var rb := Assets.box_body(root, Vector3(ab.size.x, ab.size.y, ab.size.z) * rk.scale.x * 0.8, Vector3(0, ab.size.y * rk.scale.x * 0.4, 0))
		rb.position = rk.position
		rb.rotation.y = rk.rotation.y
	_box(root, Vector3(3.6, 3.6, 0.2), Vector3(0, cy + 1.6, -1.9), Assets.flat(Color(0.01, 0.012, 0.01)), false)
	_model(root, "nature", "mushrooms", Vector3(2.6, _y(root, 2.6, -1.0), -1.0), 0.4, 1.4)
	_model(root, "dungeon", "torch_lit", Vector3(-2.4, _y(root, -2.4, -0.8), -0.8), 0.0, 1.0)
	_light(root, Vector3(-2.4, cy + 2.0, -0.4), Color(1.0, 0.6, 0.3), 1.2, 8.0, false)
	return Vector3(0, cy, -1.6)

## A roofless, half-collapsed farmhouse; the door still opens.
func _ruin_house(root: Node3D, q: Dictionary, rng: RandomNumberGenerator, wx: float, wz: float) -> Vector3:
	var plaster := Assets.pbr("plaster", 0.5, Color(0.72, 0.66, 0.58))
	var timber: Material = world.build.mats["timber"]
	var hy := _y(root, 0, 0)
	_box(root, Vector3(wx + 0.6, 0.6, wz + 0.6), Vector3(0, hy + 0.0, 0), Assets.pbr("stone", 0.5, Color(0.55, 0.53, 0.5)))
	var h := 3.2
	_box(root, Vector3(wx, h, 0.4), Vector3(0, hy + h * 0.5, -wz * 0.5), plaster)
	_box(root, Vector3(0.4, h * 0.7, wz), Vector3(-wx * 0.5, hy + h * 0.35, 0), plaster)
	_box(root, Vector3(0.4, h, wz), Vector3(wx * 0.5, hy + h * 0.5, 0), plaster)
	var side := (wx - 1.6) * 0.5
	_box(root, Vector3(side, h, 0.4), Vector3(-(side + 1.6) * 0.5, hy + h * 0.5, wz * 0.5), plaster)
	_box(root, Vector3(side, h * 0.6, 0.4), Vector3((side + 1.6) * 0.5, hy + h * 0.3, wz * 0.5), plaster)
	_box(root, Vector3(1.8, 0.4, 0.5), Vector3(0, hy + 2.6, wz * 0.5), timber, false)
	_box(root, Vector3(1.4, 2.3, 0.1), Vector3(0, hy + 1.2, wz * 0.5 + 0.05), Assets.flat(Color(0.03, 0.025, 0.02)), false)
	# what is left of the roof: a tilted, holed slab and bare rafters
	var roof := _box(root, Vector3(wx + 1.2, 0.25, wz * 0.55), Vector3(0, hy + h + 0.9, -wz * 0.25), world.build.mats["thatch"], false)
	roof.rotation.x = 0.35
	for i in 4:
		var r := _box(root, Vector3(0.2, 0.2, wz * 0.55), Vector3(-wx * 0.5 + 1.0 + i * (wx - 2.0) / 3.0, hy + h + 0.8, wz * 0.25), timber, false)
		r.rotation.x = -0.35
	for p in [Vector3(-wx * 0.5 - 2.0, 0, wz * 0.5 + 2.0), Vector3(wx * 0.5 + 2.4, 0, -1.0)]:
		_model(root, "dungeon", "rubble_half", Vector3(p.x, _y(root, p.x, p.z), p.z), rng.randf() * TAU, 1.3)
	for i in 4:
		_model(root, "nature", "fence", Vector3(-wx * 0.5 - 4.0, _y(root, -wx * 0.5 - 4.0, -4.0 + i * 3.2), -4.0 + i * 3.2), PI * 0.5 + rng.randf_range(-0.2, 0.2), 1.0)
	return Vector3(0, hy, wz * 0.5 + 0.1)

## The hidden grove: off every road and missing from the map until you stumble into it. A ring of
## glowing mushrooms around an old shrine that blesses whoever prays there (once a day).
func _grove(q: Dictionary) -> void:
	var c: Vector3 = q["pos"]
	var root := Node3D.new()
	root.name = "LM_grove"
	world.add_child(root)
	root.position = Vector3(c.x, world.terrain.height_at(c.x, c.z), c.z)
	if Game.flags.get("found_grove", false):
		q["name"] = "Hidden Grove"
	for i in 12:
		var a := i * TAU / 12.0
		var p := Vector3(cos(a) * 7.0, 0, sin(a) * 7.0)
		_model(root, "nature", "mushrooms", Vector3(p.x, _y(root, p.x, p.z), p.z), a, 1.6)
		if i % 3 == 0:
			var orb := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.15
			sm.height = 0.3
			orb.mesh = sm
			orb.material_override = Assets.flat(Color(0.45, 1.0, 0.8), 0.4, 5.0)
			orb.position = Vector3(p.x, _y(root, p.x, p.z) + 0.9, p.z)
			root.add_child(orb)
	_light(root, Vector3(0, 2.5, 0), Color(0.5, 1.0, 0.85), 1.6, 12.0, false)
	shrine = Shrine.new()
	shrine.lm = self
	root.add_child(shrine)
	shrine.position = Vector3(0, _y(root, 0, 0), 0)

func _process(_d: float) -> void:
	if world == null or world.player == null or Engine.get_process_frames() % 20 != 0:
		return
	if inside != "" and not Layout.in_interior(world.player.global_position):
		inside = ""   # died and woke up at home, or used a portal
	if inside != "" and PLANS.has(inside) and PLANS[inside].get("webs", false):
		_webs_tick()
	if not Game.flags.get("found_grove", false):
		var g := Layout.poi("lm_grove")
		if not g.is_empty() and Vector2(world.player.global_position.x - g["pos"].x, world.player.global_position.z - g["pos"].z).length() < 22.0:
			Game.flags["found_grove"] = true
			g["name"] = "Hidden Grove"
			Game.flags["secrets_found"] = int(Game.flags.get("secrets_found", 0)) + 1
			Game.notify.emit("You found a hidden place: the Hidden Grove", Color(0.6, 1.0, 0.85))
			Game.add_skill_xp(Game.weapon_skill(), 60.0)

# ================================================================== interiors
func origin_of(iid: String) -> Vector3:
	return Vector3(IX + int(sites.get(iid, {}).get("index", PLANS.keys().find(iid))) * 420.0, 0.0, 0.0)

func cell_pos(iid: String, cx: float, cz: float) -> Vector3:
	return origin_of(iid) + Vector3(cx * CELL + CELL * 0.5, 0.0, cz * CELL + CELL * 0.5)

func spawn_point(iid: String) -> Vector3:
	return cell_pos(iid, 0.5, 0.3)

func ensure_built(iid: String) -> Node3D:
	if built.has(iid):
		return built[iid]
	var plan: Dictionary = PLANS[iid]
	var o := origin_of(iid)
	var root := Node3D.new()
	root.name = "Interior_" + iid
	world.add_child(root)
	built[iid] = root
	var cells := {}
	for r in plan["rooms"]:
		for x in range(r[0], r[2]):
			for z in range(r[1], r[3]):
				cells[Vector2i(x, z)] = true
	var sec: Dictionary = plan.get("secret", {})
	var sc := Vector2i(-999, -999)
	if not sec.is_empty():
		sc = Vector2i(sec["cell"][0], sec["cell"][1])
		cells[sc] = true
	for sx in plan.get("secrets", []):
		cells[Vector2i(sx["cell"][0], sx["cell"][1])] = true
	var style: String = plan["style"]
	var floor_mat: Material
	var wall_mat: Material
	match style:
		"cave":
			floor_mat = Assets.pbr("dirt", 0.35, Color(0.55, 0.5, 0.42))
			wall_mat = Assets.pbr("rock", 0.3, Color(0.72, 0.68, 0.62))
		"house":
			floor_mat = Assets.pbr("planks", 0.5, Color(0.7, 0.6, 0.5))
			wall_mat = Assets.pbr("plaster", 0.5, Color(0.7, 0.64, 0.56))
		"castle":
			floor_mat = Assets.pbr("stone", 0.35, Color(0.62, 0.6, 0.58))
			wall_mat = Assets.pbr("brick", 0.35, Color(0.7, 0.66, 0.62))
		_:
			floor_mat = null
			wall_mat = null
	# floors
	if style == "crypt":
		var floors := ["floor_tile_large", "floor_tile_large", "floor_tile_large_rocks", "floor_dirt_large"]
		var xf := {}
		for c in cells.keys():
			var f: String = floors[abs(hash(c)) % floors.size()]
			if not xf.has(f):
				xf[f] = []
			xf[f].append(Transform3D(Basis(Vector3.UP, (abs(hash(c * 3)) % 4) * PI * 0.5), o + Vector3(c.x * CELL + 2, 0.02, c.y * CELL + 2)))
		for f in xf:
			Assets.scatter(root, Assets.model_path("dungeon", f), xf[f], false)
	# one floor slab per 4 m cell: small pieces bake into navmesh tiles cleanly
	var fm: Material = floor_mat if floor_mat else Assets.flat(Color(0.2, 0.2, 0.2))
	for c in cells.keys():
		var slab := _box(root, Vector3(CELL + 0.02, 0.5, CELL + 0.02), o + Vector3(c.x * CELL + 2, -0.27, c.y * CELL + 2), fm, true)
		if style == "crypt" or style == "cave":
			slab.visible = false
	# walls on every open edge (the secret cell gets walls too, plus its sliding stone)
	var dirs := [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]
	var cave_st := SurfaceTool.new()
	cave_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cave_bodies := Node3D.new()
	cave_bodies.name = "CaveWallBodies"
	root.add_child(cave_bodies)
	var crypt_walls := ["wall", "wall", "wall_cracked", "wall", "wall_pillar"]
	var wall_xf := {}
	var n_edge := 0
	for c in cells.keys():
		for dv in dirs:
			var nb: Vector2i = c + dv
			if cells.has(nb):
				continue   # open between cells (the secret cell's room side is closed by the SecretWall)
			var center := o + Vector3(c.x * CELL + 2, 0, c.y * CELL + 2)
			var e := center + Vector3(dv.x, 0, dv.y) * 2.0
			var lyaw := 0.0 if dv.y != 0 else PI * 0.5
			n_edge += 1
			if style == "crypt":
				var wn: String = crypt_walls[abs(hash(c + dv * 7)) % crypt_walls.size()]
				if not wall_xf.has(wn):
					wall_xf[wn] = []
				wall_xf[wn].append(Transform3D(Basis(Vector3.UP, lyaw), e))
				var b := StaticBody3D.new()
				b.collision_layer = 1
				var cs := CollisionShape3D.new()
				var bs := BoxShape3D.new()
				bs.size = Vector3(4.2, 6.0, 1.0)
				cs.shape = bs
				b.add_child(cs)
				b.position = e + Vector3.UP * 3.0
				b.rotation.y = lyaw
				root.add_child(b)
			elif style == "cave":
				_cave_wall(cave_st, cave_bodies, cells, c, dv, e, 5.2)
			else:
				var thick := 0.8 if style == "cave" else 0.5
				var wm := _box(root, Vector3(4.2, WALL_H if style != "cave" else 5.0, thick), e + Vector3(0, (WALL_H if style != "cave" else 5.0) * 0.5, 0) + Vector3(dv.x, 0, dv.y) * 0.1, wall_mat, true, lyaw)
				if style == "cave":
					wm.scale = Vector3(1.0, 1.0 + (abs(hash(c + dv)) % 5) * 0.08, 1.0 + (abs(hash(c * 5 + dv)) % 4) * 0.4)
			# wall lights
			if n_edge % 5 == 0 and not (c == Vector2i(0, 0)):
				var inward := -Vector3(dv.x, 0, dv.y)
				if style == "cave":
					var mush := Assets.model("nature", "mushrooms")
					mush.position = e + inward * 0.9
					mush.scale = Vector3.ONE * 1.3
					root.add_child(mush)
					var gl := OmniLight3D.new()
					gl.light_color = Color(0.45, 0.9, 0.75)
					gl.light_energy = 1.0
					gl.omni_range = 9.0
					gl.position = e + inward * 1.2 + Vector3.UP * 1.0
					root.add_child(gl)
				else:
					var t := Assets.model("dungeon", "torch_mounted")
					t.position = e + inward * 0.45 + Vector3.UP * 2.3
					t.rotation.y = atan2(inward.x, inward.z)
					root.add_child(t)
					var f := Fx.fire(0.45, true, 3.0)
					f.position = t.position + Vector3.UP * 0.55 + inward * 0.12
					root.add_child(f)
					var lt: OmniLight3D = f.get_child(1)
					lt.omni_range = 11.0
					lt.light_color = Color(1.0, 0.62, 0.32) if not plan.get("dark", false) else Color(0.62, 0.36, 1.0)
	for wn in wall_xf:
		Assets.scatter(root, Assets.model_path("dungeon", wn), wall_xf[wn], true)
	if style == "cave":
		cave_st.generate_normals()
		var cwm := MeshInstance3D.new()
		cwm.name = "CaveWalls"
		cwm.mesh = cave_st.commit()
		cwm.material_override = wall_mat
		root.add_child(cwm)
		var fst := SurfaceTool.new()
		fst.begin(Mesh.PRIMITIVE_TRIANGLES)
		for c in cells.keys():
			_cave_floor(fst, o, c)
		fst.generate_normals()
		var cfm := MeshInstance3D.new()
		cfm.name = "CaveFloor"
		cfm.mesh = fst.commit()
		cfm.material_override = floor_mat
		root.add_child(cfm)
		# v0.18: a dim rock ceiling so caves aren't pure black above. It faces down only, so from the
		# overhead camera (above it) it's back-face culled and the cutaway view is unchanged.
		var cst := SurfaceTool.new()
		cst.begin(Mesh.PRIMITIVE_TRIANGLES)
		for c in cells.keys():
			_cave_ceiling(cst, o, c)
		cst.generate_normals()
		var ccm := MeshInstance3D.new()
		ccm.name = "CaveCeiling"
		ccm.mesh = cst.commit()
		var ceil_mat := StandardMaterial3D.new()
		ceil_mat.albedo_color = Color(0.42, 0.38, 0.33)
		ceil_mat.roughness = 1.0
		ceil_mat.cull_mode = BaseMaterial3D.CULL_BACK
		ceil_mat.emission_enabled = true   # just enough to read as rock in the gloom
		ceil_mat.emission = Color(0.12, 0.105, 0.09)
		if wall_mat is StandardMaterial3D and (wall_mat as StandardMaterial3D).albedo_texture:
			ceil_mat.albedo_texture = (wall_mat as StandardMaterial3D).albedo_texture
			ceil_mat.uv1_triplanar = true
			ceil_mat.uv1_scale = Vector3.ONE * 0.35
		ccm.material_override = ceil_mat
		ccm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ccm)
	else:
		# v0.17: chamfer outside corners of built rooms
		var hh := 6.0 if style == "crypt" else WALL_H
		for c in cells.keys():
			if c == sc or c == Vector2i(0, 0):
				continue
			for dx in [-1, 1]:
				for dz in [-1, 1]:
					if not cells.has(c + Vector2i(dx, 0)) and not cells.has(c + Vector2i(0, dz)):
						_chamfer(root, wall_mat if wall_mat else Assets.pbr("stone", 0.4), o + Vector3(c.x * CELL + 2, 0, c.y * CELL + 2), dx, dz, hh, style)
	# soft fill light in every room so the rooms read even without torches nearby
	for r in plan["rooms"]:
		var sx: float = (r[2] - r[0]) * CELL
		var sz: float = (r[3] - r[1]) * CELL
		var l := OmniLight3D.new()
		l.light_color = Color(0.55, 0.6, 0.75) if style != "house" else Color(0.9, 0.75, 0.55)
		l.light_energy = 0.7
		if plan.get("dark", false):
			l.light_color = Color(0.5, 0.38, 0.78)
			l.light_energy = 0.5
		elif plan.get("webs", false):
			l.light_color = Color(0.7, 0.78, 0.68)
			l.light_energy = 1.0
		l.omni_range = maxf(sx, sz) * 0.8 + 4.0
		l.position = o + Vector3(r[0] * CELL + sx * 0.5, 3.6, r[1] * CELL + sz * 0.5)
		root.add_child(l)
	_decorate(iid, root, plan, cells, sc)
	# the way out
	var ex := ExitDoor.new()
	ex.lm = self
	ex.interior = iid
	root.add_child(ex)
	ex.global_position = o + Vector3(2, 0, 0.5)
	# the secret wall
	if not sec.is_empty():
		var sw := SecretWall.new()
		sw.lm = self
		sw.interior = iid
		var from := Vector2i(sec["from"][0], sec["from"][1])
		var edge := o + Vector3(sc.x * CELL + 2, 0, sc.y * CELL + 2) + Vector3(from.x, 0, from.y) * 2.0
		sw.yaw = 0.0 if from.y != 0 else PI * 0.5
		sw.inward = Vector3(from.x, 0, from.y)
		sw.style = style
		sw.build()
		root.add_child(sw)
		sw.global_position = edge
		sw.stone_locked = bool(sec.get("stone", false)) or bool(sec.get("puzzle", false))
		sw.setup(Game.flags.get("secret_" + iid, false))
		secret_walls[iid] = sw
	# v0.19.1: more secret walls per level ("<iid>#1", ...), some opened only by a puzzle
	var sxi := 1
	for sx in plan.get("secrets", []):
		_secret_wall(iid, root, sx, "%s#%d" % [iid, sxi], style)
		sxi += 1
	_build_puzzles(iid, plan, root)
	# v0.8.1: stairs down, the turning stones and spider webs
	for st in plan.get("stairs", []):
		var ds := DeepStairs.new()
		ds.lm = self
		ds.target = st[0]
		ds.need_flag = st[2]
		ds.locked_msg = st[3]
		ds.build()
		root.add_child(ds)
		ds.global_position = cell_pos(iid, st[1][0] - 0.5, st[1][1] - 0.5)
	var si := 0
	for stn in plan.get("stones", []):
		var ts := TurnStone.new()
		ts.lm = self
		ts.interior = iid
		ts.sigil = stn[1]
		ts.idx = si
		ts.build()
		root.add_child(ts)
		ts.global_position = cell_pos(iid, stn[0][0] - 0.5, stn[0][1] - 0.5)
		ts.rotation.y = PI * 0.5
		si += 1
	for wp in plan.get("web_patches", []):
		var wb := WebPatch.new()
		wb.radius = wp[2]
		wb.build()
		root.add_child(wb)
		wb.global_position = cell_pos(iid, wp[0] - 0.5, wp[1] - 0.5)
	# containers and quest items
	var k := 0
	for ch in plan["chests"]:
		var p := cell_pos(iid, ch[0][0] - 0.5, ch[0][1] - 0.5)
		var tc := PoiBuilder.container("int_%s_%d" % [iid, k], ch[1], ch[2], p + Vector3(0, 0.01, 0), randf() * 0.4 - 0.2)
		tc.reparent(root)
		k += 1
	_place_traps(iid, plan, root)
	var item: Array = plan.get("item", [])
	if not item.is_empty() and not Game.flags.get("got_" + item[0], false) and Game.count_item(item[0]) == 0:
		var l := world.drop_item(cell_pos(iid, item[1][0] - 0.5, item[1][1] - 0.5), Game.make_item(item[0], 3))
		l.reparent(root)
	if plan.has("captive") and not Game.flags.get("pell_freed", false):
		var cp: Array = plan["captive"]
		var a := world._npc("Tamsin", "human:tamsin", cell_pos(iid, cp[0] - 0.5, cp[1] - 0.5) - Vector3(world.ox, 0, world.oz), PI, ["Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Knife", "Throwable"], 0.0)
		a.set_meta("talk", "captive")
		a.play("sit", 0.0, 1.0, true)
		a.reparent(root)
		# rope posts
		_box(root, Vector3(0.25, 2.2, 0.25), a.global_position + Vector3(0.8, 1.1, -0.5), world.build.mats["timber"], true)
	# monsters: one spawner per group, so they come back (slowly) and unload when you leave
	var gi := 0
	for sp in plan["spawns"]:
		var c := cell_pos(iid, sp[1][0] - 0.5, sp[1][1] - 0.5)
		var sid := "int_%s_%d" % [iid, gi]
		if not world.spawners.by_id.has(sid):
			var resp := 0.0 if sp[0] in BOSS_TYPES else 1500.0
			var s := world.spawners.add(sid, [sp[0]], c, 14.0, sp[2], resp, {"dormant": sp[3], "spread": 2.0, "group": "int_" + iid})
			s["interior"] = true
		gi += 1
	Assets.cutaway(root)
	world.navs.invalidate(Rect2(o.x - 100, o.z - 100, 200, 200))   # v0.19.1: deep levels reach 24 cells out
	return root

func _secret_wall(iid: String, root: Node3D, sx: Dictionary, key: String, style: String) -> void:
	var o := origin_of(iid)
	var c := Vector2i(sx["cell"][0], sx["cell"][1])
	var sw := SecretWall.new()
	sw.lm = self
	sw.interior = key
	var from := Vector2i(sx["from"][0], sx["from"][1])
	sw.yaw = 0.0 if from.y != 0 else PI * 0.5
	sw.inward = Vector3(from.x, 0, from.y)
	sw.style = style
	sw.build()
	root.add_child(sw)
	sw.global_position = o + Vector3(c.x * CELL + 2, 0, c.y * CELL + 2) + Vector3(from.x, 0, from.y) * 2.0
	sw.stone_locked = bool(sx.get("puzzle", false)) or _opened_by_puzzle(iid, key)
	sw.setup(Game.flags.get("secret_" + key, false))
	secret_walls[key] = sw

func _opened_by_puzzle(iid: String, key: String) -> bool:
	for pz in PLANS[iid].get("puzzles", []):
		if iid + String(pz.get("opens", "")) == key:
			return true
	return false

## v0.19.1 puzzles: levers pulled in the right order, braziers lit together before they gutter
## out, and carved stones (one of them is right). Inscriptions nearby give the clue.
func _build_puzzles(iid: String, plan: Dictionary, root: Node3D) -> void:
	var pi_ := 0
	for pz in plan.get("puzzles", []):
		var key: String = iid + String(pz.get("opens", ""))
		var i := 0
		match String(pz["kind"]):
			"levers":
				for at in pz["at"]:
					var lv := Lever.new()
					lv.lm = self
					lv.key = key
					lv.idx = i
					lv.code = pz["code"]
					lv.sigil = pz["signs"][i]
					lv.build()
					root.add_child(lv)
					lv.global_position = cell_pos(iid, at[0] - 0.5, at[1] - 0.5)
					i += 1
			"braziers":
				for at in pz["at"]:
					var br := Brazier.new()
					br.lm = self
					br.key = key
					br.burn_time = float(pz.get("time", 20.0))
					br.build()
					root.add_child(br)
					br.global_position = cell_pos(iid, at[0] - 0.5, at[1] - 0.5)
					i += 1
			"stones":
				for at in pz["at"]:
					var ts := TurnStone.new()
					ts.lm = self
					ts.interior = iid
					ts.key = key
					ts.answer = pz["answer"]
					ts.sigil = at[1]
					ts.idx = i
					ts.build()
					root.add_child(ts)
					ts.global_position = cell_pos(iid, at[0][0] - 0.5, at[0][1] - 0.5)
					ts.rotation.y = PI * 0.5
					i += 1
		pi_ += 1
	for ins in plan.get("inscriptions", []):
		var sg := Inscription.new()
		sg.title = ins[1]
		sg.text = ins[2]
		sg.build()
		root.add_child(sg)
		sg.global_position = cell_pos(iid, ins[0][0] - 0.5, ins[0][1] - 0.5)

## Points (in plan cells) puzzles and signs stand on, so traps and clutter keep off them.
static func feature_points(plan: Dictionary) -> Array:
	var out := []
	for pz in plan.get("puzzles", []):
		for at in pz["at"]:
			out.append(at[0] if at[0] is Array else at)
	for ins in plan.get("inscriptions", []):
		out.append(ins[0])
	return out

var lever_seq := {}
func lever_pulled(lv: Lever) -> void:
	var sw = secret_walls.get(lv.key)
	if sw == null or sw.is_open:
		Game.notify.emit("The lever clanks. Whatever it worked is already open.", Color(0.8, 0.8, 0.8))
		return
	var seq: Array = lever_seq.get(lv.key, [])
	seq.append(lv.idx)
	lever_seq[lv.key] = seq
	var code: Array = lv.code
	if seq != code.slice(0, seq.size()):
		lever_seq[lv.key] = []
		Game.notify.emit("The levers snap back with a bang. That wasn't the right order.", Color(1.0, 0.7, 0.5))
		Audio.play_at("chain_01", lv.global_position, -2.0)
		for o in get_tree().get_nodes_in_group("levers"):
			if (o as Lever).key == lv.key:
				(o as Lever).set_down(false)
		return
	if seq.size() == code.size():
		Game.flags["puzzle_" + lv.key] = true
		Game.add_skill_xp("thievery", 30.0)
		sw.open()
	else:
		Game.notify.emit("Clunk. Something shifts inside the walls.", Color(0.85, 0.85, 0.75))

func brazier_lit(br: Brazier) -> void:
	var sw = secret_walls.get(br.key)
	if sw == null or sw.is_open:
		return
	for o in get_tree().get_nodes_in_group("braziers"):
		var b := o as Brazier
		if b.key == br.key and not b.lit:
			return
	Game.flags["puzzle_" + br.key] = true
	Game.add_skill_xp("thievery", 30.0)
	for o in get_tree().get_nodes_in_group("braziers"):
		if (o as Brazier).key == br.key:
			(o as Brazier).keep_lit()
	sw.open()

## v0.18: traps. Tripwires across narrow passages, pressure plates in big rooms (clear of chests,
## spawns and stairs), and locks / poison needles on the better containers. All deterministic per
## interior so a reload finds the same ones; disarmed or sprung traps stay that way (Game.flags).
func _place_traps(iid: String, plan: Dictionary, root: Node3D) -> void:
	if plan.get("no_traps", false):
		return
	var lvl := 2
	for ch in plan["chests"]:
		lvl = maxi(lvl, int(ch[2]))
	# containers
	var k := 0
	for tc in root.get_children():
		if tc is TreasureChest:
			var c := tc as TreasureChest
			if c.kind in ["treasure", "chest", "sarcophagus"] and not c.opened:
				var h := absi(hash(c.chest_id))
				if h % 100 < 35:
					c.add_needle(c.level)
				if (h / 100) % 100 < 40:
					c.add_lock(clampi(1 + c.level / 3, 1, 3))
			k += 1
	# keep-clear points (in plan cells)
	var avoid: Array[Vector2] = [Vector2(0.5, 0.3)]
	for ch in plan["chests"]:
		avoid.append(Vector2(ch[0][0], ch[0][1]))
	for sp in plan["spawns"]:
		if sp[0] != "giant_bat":   # v0.19: bats fly, so a trap may sit under them
			avoid.append(Vector2(sp[1][0], sp[1][1]))
	for st in plan.get("stairs", []):
		avoid.append(Vector2(st[1][0], st[1][1]))
	for stn in plan.get("stones", []):
		avoid.append(Vector2(stn[0][0], stn[0][1]))
	for fp in feature_points(plan):
		avoid.append(Vector2(fp[0], fp[1]))
	for sx in plan.get("secrets", []):
		avoid.append(Vector2(sx["cell"][0] + 0.5, sx["cell"][1] + 0.5))
	if plan.has("secret"):
		avoid.append(Vector2(plan["secret"]["cell"][0] + 0.5, plan["secret"]["cell"][1] + 0.5))
	var item: Array = plan.get("item", [])
	if not item.is_empty():
		avoid.append(Vector2(item[1][0], item[1][1]))
	var placed := 0
	var rooms: Array = plan["rooms"]
	for i in range(1, rooms.size()):
		if placed >= 4:
			break
		var r: Array = rooms[i]
		var w := float(r[2] - r[0])
		var d := float(r[3] - r[1])
		var roll := absi(hash(iid + "_trap_" + str(i))) % 100
		var at := Vector2((r[0] + r[2]) * 0.5, (r[1] + r[3]) * 0.5)
		var tkind := ""
		var yaw := 0.0
		if w == 1.0 and d >= 2.0 and roll < 65:
			tkind = "tripwire"
		elif d == 1.0 and w >= 2.0 and roll < 65:
			tkind = "tripwire"
			yaw = PI * 0.5
		elif w >= 3.0 and d >= 3.0 and roll < 50:
			tkind = "plate"
			at += Vector2(0.6 if roll % 2 == 0 else -0.6, 0.4)
		if tkind == "":
			continue
		var clear := true
		for av in avoid:
			if av.distance_to(at) < 1.1:
				clear = false
		if not clear:
			continue
		var t := Trap.new()
		t.span = 3.0 if style_of(plan) != "cave" else 2.6
		t.setup("%s_%d" % [iid, i], tkind, lvl)
		root.add_child(t)
		t.global_position = cell_pos(iid, at.x - 0.5, at.y - 0.5) + Vector3(0, 0.02, 0)
		t.rotation.y = yaw
		avoid.append(at)
		placed += 1

func style_of(plan: Dictionary) -> String:
	return str(plan.get("style", ""))

## v0.16: clutter that never needs a collider (you can brush past it).
const SMALL_PROPS := ["candle_triple", "mushrooms", "mushroom_shelf", "banner_thin_green", "banner_red", "chair", "stool", "barrel_small", "cobweb"]

## Puts a prop's real bottom on the floor (some models' origins aren't at their base, so they
## floated or sank) and gives solid props a collider the size and turn of what you see.
func _seat_and_solidify(root: Node3D, m: Node3D, path: String, solid: bool) -> void:
	var ab := Assets.aabb_of(path)
	if ab.size == Vector3.ZERO:
		return
	var sc := m.scale.x
	var floor_y := m.position.y
	var space := world.get_world_3d().direct_space_state if world and world.is_inside_tree() else null
	if space:
		var q := PhysicsRayQueryParameters3D.create(m.position + Vector3.UP * 1.5, m.position + Vector3.DOWN * 3.0, 1)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			floor_y = hit.position.y
	m.position.y = floor_y - ab.position.y * sc
	if not solid:
		return
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	b.name = "PropCollider"
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(maxf(ab.size.x * sc * 0.85, 0.3), maxf(ab.size.y * sc, 0.5), maxf(ab.size.z * sc * 0.85, 0.3))
	cs.shape = bs
	cs.position = (ab.position + ab.size * 0.5) * sc
	cs.position.y = bs.size.y * 0.5
	b.add_child(cs)
	b.position = Vector3(m.position.x, floor_y, m.position.z)
	b.rotation.y = m.rotation.y
	root.add_child(b)
	cs.position = Vector3(cs.position.x, cs.position.y, cs.position.z)

## Furniture and clutter by style (outside the walking lines where possible).
func _decorate(iid: String, root: Node3D, plan: Dictionary, cells: Dictionary, sc: Vector2i) -> void:
	var o := origin_of(iid)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(iid)
	var style: String = plan["style"]
	var props: Array = {
		"crypt": [["dungeon", "pillar_decorated"], ["dungeon", "candle_triple"], ["dungeon", "rubble_half"], ["dungeon", "column"], ["dungeon", "banner_thin_green"]],
		"castle": [["dungeon", "barrel_large"], ["dungeon", "crates_stacked"], ["dungeon", "table_medium"], ["dungeon", "banner_red"], ["dungeon", "shelves"], ["dungeon", "keg"], ["hex", "weaponrack"]],
		"cave": [["nature", "rocks_dark"], ["nature", "rock_1"], ["nature", "mushrooms"], ["nature", "mushroom_shelf"], ["nature", "rocks_pair"]],
		"house": [["dungeon", "table_medium"], ["dungeon", "chair"], ["dungeon", "shelves"], ["dungeon", "barrel_small"], ["dungeon", "bed_frame"], ["dungeon", "box_stacked"], ["dungeon", "stool"]],
	}[style]
	var keep_clear := {}   # v0.8.1: no clutter in front of stairs or carved stones
	for st in plan.get("stairs", []) + plan.get("stones", []):
		keep_clear[Vector2i(floori(st[1][0] if st.size() > 2 else st[0][0]), floori(st[1][1] if st.size() > 2 else st[0][1]))] = true
	for fp in feature_points(plan):
		keep_clear[Vector2i(floori(fp[0]), floori(fp[1]))] = true
	for sx in plan.get("secrets", []):
		keep_clear[Vector2i(sx["cell"][0], sx["cell"][1])] = true
	for c in cells.keys():
		if c == sc or c == Vector2i(0, 0) or keep_clear.has(c) or rng.randf() < 0.45:
			continue
		# v0.16: corridors (2 or fewer open sides) only get small clutter, so nothing looks like it
		# blocks a passage; rooms get the big pieces
		var open_n := 0
		for dv0 in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			if cells.has(c + dv0):
				open_n += 1
		var narrow := open_n <= 2
		# only against a wall: find a missing neighbour
		for dv in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			if cells.has(c + dv):
				continue
			var pr: Array = props[rng.randi() % props.size()]
			if narrow and not (pr[1] in SMALL_PROPS):
				if style == "cave":
					pr = ["nature", "mushrooms"]
				else:
					break
			var side := Vector3(dv.y, 0, dv.x) * rng.randf_range(-1.0, 1.0)
			var p := o + Vector3(c.x * CELL + 2, 0, c.y * CELL + 2) + Vector3(dv.x, 0, dv.y) * 1.35 + side
			if style == "cave":   # v0.17: up against the rock skin, wherever it stands
				var edge_pt := o + Vector3(c.x * CELL + 2, 0, c.y * CELL + 2) + Vector3(dv.x, 0, dv.y) * 2.0 + side
				p = edge_pt - Vector3(dv.x, 0, dv.y) * (cave_inset(edge_pt) + 0.75)
			var m := Assets.model(pr[0], pr[1])
			m.position = p
			m.rotation.y = atan2(-dv.x, -dv.y) + (rng.randf_range(-0.3, 0.3) if style == "cave" else 0.0)
			if style == "cave":
				m.scale = Vector3.ONE * (rng.randf_range(0.8, 1.15) if pr[1].begins_with("rock") else rng.randf_range(0.8, 1.3))
				# keep the middle of the cell clear: big rocks sit back into the rock skin, and
				# shrink if they'd still reach the walking line
				var ab0 := Assets.aabb_of(Assets.model_path(pr[0], pr[1]))
				var rad := maxf(ab0.size.x, ab0.size.z) * 0.5 * m.scale.x * 0.85
				if rad > 0.75:
					m.scale *= 0.75 / rad
					rad = 0.75
				var ep := o + Vector3(c.x * CELL + 2, 0, c.y * CELL + 2) + Vector3(dv.x, 0, dv.y) * 2.0 + side
				var back := clampf(cave_inset(ep) + rad * 0.5, 0.2, 1.55 - rad)
				m.position = ep - Vector3(dv.x, 0, dv.y) * back
			root.add_child(m)
			_seat_and_solidify(root, m, Assets.model_path(pr[0], pr[1]), not (pr[1] in SMALL_PROPS))
			break
	if style == "castle":
		# a throne and long tables
		var th := cell_pos(iid, 1.0, 13.3)
		var seat := _box(root, Vector3(1.6, 0.6, 1.2), th + Vector3(0, 0.3, 0), Assets.pbr("wood", 0.6, Color(0.5, 0.3, 0.2)), true)
		seat.name = "Throne"
		_box(root, Vector3(1.6, 2.6, 0.3), th + Vector3(0, 1.3, 0.55), Assets.pbr("wood", 0.6, Color(0.5, 0.3, 0.2)), false)
		_model(root, "dungeon", "banner_patternA_red", th + Vector3(-2.2, 0, 1.3), 0.0, 1.5)
		_model(root, "dungeon", "banner_patternA_red", th + Vector3(2.2, 0, 1.3), 0.0, 1.5)
		_model(root, "dungeon", "table_long_decorated_A", cell_pos(iid, 0.0, 7.0), PI * 0.5, 1.0)
		_model(root, "dungeon", "table_long_decorated_A", cell_pos(iid, 2.0, 7.0), PI * 0.5, 1.0)
	if style == "crypt" and iid == "catacombs":
		for i in 3:
			_model(root, "dungeon", "candle_triple", cell_pos(iid, 7.0 + i * 0.4, 10.6), 0.0, 1.2)
	if plan.get("webs", false) or plan.get("dark", false):
		# cobwebs (Quaternius, CC0) in the upper corners
		var n_web := 0
		for c in cells.keys():
			if c == sc or rng.randf() < (0.35 if plan.get("webs", false) else 0.8):
				continue
			for dv in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
				if cells.has(c + dv):
					continue
				var wpos := o + Vector3(c.x * CELL + 2, 0, c.y * CELL + 2) + Vector3(dv.x, 0, dv.y) * 1.75 + Vector3(dv.y, 0, dv.x) * rng.randf_range(-1.2, 1.2)
				var web := _model(root, "dungeon", "cobweb", wpos + Vector3.UP * rng.randf_range(1.6, 3.0), atan2(-dv.x, -dv.y), rng.randf_range(1.6, 2.6))
				web.rotation.x = rng.randf_range(-0.3, 0.3)
				n_web += 1
				break

# ================================================================== going in and out
func enter(iid: String, fade := true) -> void:
	if not sites.has(iid) and not PLANS.has(iid):
		return
	if NetSession.is_client():
		Game.notify.emit("In co-op only the host can go inside for now.", Color(1, 0.7, 0.5))
		return
	if fade and world.ui:
		world.ui.fade_through(func(): _do_enter(iid))
	else:
		_do_enter(iid)

func _do_enter(iid: String) -> void:
	ensure_built(iid)
	inside = iid
	Game.flags["visited_" + iid] = true
	# v0.8.1: the deep levels carry their own quests
	if iid == "underhalls":
		Game.start_quest("underhalls")
	elif iid == "spider_lair":
		Game.start_quest("broodmother")
	world.teleport_party(spawn_point(iid) + Vector3.UP * 0.2)
	world.spawners.tick()
	Game.notify.emit(String(PLANS[iid]["title"]), Color(0.85, 0.85, 1.0))
	Audio.play("doorOpen_1", -4.0)

func leave(fade := true) -> void:
	if inside == "":
		return
	if fade and world.ui:
		world.ui.fade_through(_do_leave)
	else:
		_do_leave()

func _do_leave() -> void:
	var iid := inside
	# v0.8.1: a deep level leads back up to the level above, next to its stairs
	if PLANS.has(iid) and PLANS[iid].has("up"):
		var up: Array = PLANS[iid]["up"]
		var parent: String = up[0]
		ensure_built(parent)
		inside = parent
		world.teleport_party(cell_pos(parent, up[1][0] - 0.5, up[1][1] - 0.5) + Vector3.UP * 0.2)
		world.spawners.tick()
		Game.notify.emit(String(PLANS[parent]["title"]), Color(0.85, 0.85, 1.0))
		return
	inside = ""
	var st: Vector3 = sites[iid]["stand"] if sites.has(iid) else world.respawn_village
	world.teleport_party(world.ground_point(st + Vector3.UP * 0.5) + Vector3.UP * 0.1)

## Where to put the party if a game is saved inside an interior.
func outside_point() -> Vector3:
	var i := inside
	while i != "" and not sites.has(i) and PLANS.has(i) and PLANS[i].has("up"):
		i = PLANS[i]["up"][0]
	if i != "" and sites.has(i):
		return sites[i]["stand"]
	return Vector3.INF

## v0.8.1: party members standing in spider webs are slowed.
var _web_note_t := -100.0
var _cave_noise: FastNoiseLite

# ================================================================== v0.17 organic caves
## Dad: "more natural looking instead of square and rectangle shaped rooms". Cave walls are a
## noise-displaced rock skin over the 4 m grid: they bulge in and out (passages vary in width),
## lean in towards the top and have ragged crowns; floors are lumpy. Collision follows the skin
## (three boxes per wall edge, set at the skin's innermost point at body height). Openings stay
## full width: the skin tapers to the grid line where a wall turns away into a passage.
const CAVE_INSET := 0.85

func _noise() -> FastNoiseLite:
	if _cave_noise == null:
		_cave_noise = FastNoiseLite.new()
		_cave_noise.seed = 9173
		_cave_noise.frequency = 0.22
		_cave_noise.fractal_octaves = 3
	return _cave_noise

## How far the rock skin stands in from the grid line at a point on the wall (0..CAVE_INSET).
func cave_inset(p: Vector3) -> float:
	var n := _noise().get_noise_2d(p.x * 0.7, p.z * 0.7) * 0.5 + 0.5
	return clampf(0.1 + n * CAVE_INSET, 0.1, CAVE_INSET)

func _cave_wall(st: SurfaceTool, bodies: Node3D, cells: Dictionary, c: Vector2i, dv: Vector2i, e: Vector3, h: float) -> void:
	var t := Vector3(1, 0, 0) if dv.y != 0 else Vector3(0, 0, 1)
	var tv := Vector2i(int(t.x), int(t.z))
	var nrm := -Vector3(dv.x, 0, dv.y)   # into the room
	# taper ends that open into a passage (the wall turns away there)
	var open_lo := cells.has(c - tv) and cells.has(c - tv + dv)
	var open_hi := cells.has(c + tv) and cells.has(c + tv + dv)
	var nu := 10
	var nv := 7
	var grid := []
	for iu in nu + 1:
		var u := -2.3 + 4.6 * float(iu) / nu
		var row := []
		for iv in nv + 1:
			var v := h * float(iv) / nv
			var base := e + t * u
			var ins := cave_inset(base)
			var taper := 1.0
			if open_lo and u < -1.0:
				taper = clampf((u + 2.0) / 1.0, 0.0, 1.0)
			if open_hi and u > 1.0:
				taper = minf(taper, clampf((2.0 - u) / 1.0, 0.0, 1.0))
			var vf := v / h
			var bulge := _noise().get_noise_3d(base.x * 1.3, v * 1.1, base.z * 1.3) * 0.35
			var lean := vf * vf * 1.4          # overhang near the top
			var d := (ins + bulge * (0.4 + vf)) * taper + lean * maxf(taper, 0.35) - 0.25 * (1.0 - taper)
			var crown := 0.0
			if iv == nv:
				crown = _noise().get_noise_2d(base.x * 2.1, base.z * 2.1) * 1.2
			var uu := u
			if (open_lo and u < -2.0) or (open_hi and u > 2.0):
				uu = clampf(u, -2.0, 2.0)
			row.append(e + t * uu + Vector3.UP * (v + crown) + nrm * d)
		grid.append(row)
	for iu in nu:
		for iv in nv:
			var a: Vector3 = grid[iu][iv]
			var b: Vector3 = grid[iu + 1][iv]
			var cc: Vector3 = grid[iu + 1][iv + 1]
			var dd: Vector3 = grid[iu][iv + 1]
			# wind so the face looks into the room
			var face := (b - a).cross(dd - a)
			if face.dot(nrm) > 0.0:
				st.add_vertex(a); st.add_vertex(b); st.add_vertex(cc)
				st.add_vertex(a); st.add_vertex(cc); st.add_vertex(dd)
			else:
				st.add_vertex(a); st.add_vertex(cc); st.add_vertex(b)
				st.add_vertex(a); st.add_vertex(dd); st.add_vertex(cc)
	# collision: three segments, each at the skin's innermost point between ankle and head height
	for k in 3:
		var u0 := -2.0 + k * (4.0 / 3.0)
		var mid := u0 + 2.0 / 3.0
		var dmin := 99.0
		for su in 4:
			var uu2 := u0 + (4.0 / 3.0) * su / 3.0
			var base2 := e + t * uu2
			var taper2 := 1.0
			if open_lo and uu2 < -1.0:
				taper2 = clampf((uu2 + 2.0) / 1.0, 0.0, 1.0)
			if open_hi and uu2 > 1.0:
				taper2 = minf(taper2, clampf((2.0 - uu2) / 1.0, 0.0, 1.0))
			for vv in [0.3, 1.0, 1.8]:
				var bl: float = _noise().get_noise_3d(base2.x * 1.3, vv * 1.1, base2.z * 1.3) * 0.35
				var vf2: float = vv / h
				var dd2: float = (cave_inset(base2) + bl * (0.4 + vf2)) * taper2 + vf2 * vf2 * 1.4 * maxf(taper2, 0.35) - 0.25 * (1.0 - taper2)
				dmin = minf(dmin, dd2)
		var b := StaticBody3D.new()
		b.collision_layer = 1
		b.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(4.0 / 3.0 + 0.05, h, 1.2)
		cs.shape = bs
		b.add_child(cs)
		b.position = e + t * mid + Vector3.UP * h * 0.5 + nrm * (dmin - 0.6)
		b.rotation.y = 0.0 if dv.y != 0 else PI * 0.5
		bodies.add_child(b)

## Lumpy cave floor over the flat collision slabs (dips more than bumps, so feet don't float).
func _cave_floor(st: SurfaceTool, o: Vector3, c: Vector2i) -> void:
	var n := 6
	var pts := []
	for ix in n + 1:
		var row := []
		for iz in n + 1:
			var x := o.x + c.x * CELL + CELL * float(ix) / n
			var z := o.z + c.y * CELL + CELL * float(iz) / n
			var hgt := _noise().get_noise_2d(x * 1.7, z * 1.7) * 0.11 - 0.03
			row.append(Vector3(x, o.y + hgt, z))
		pts.append(row)
	for ix in n:
		for iz in n:
			var a: Vector3 = pts[ix][iz]
			var b: Vector3 = pts[ix + 1][iz]
			var cc: Vector3 = pts[ix + 1][iz + 1]
			var d: Vector3 = pts[ix][iz + 1]
			st.add_vertex(a); st.add_vertex(b); st.add_vertex(cc)
			st.add_vertex(a); st.add_vertex(cc); st.add_vertex(d)

func _cave_ceiling(st: SurfaceTool, o: Vector3, c: Vector2i) -> void:
	var n := 4
	var pts := []
	for ix in n + 1:
		var row := []
		for iz in n + 1:
			var x := o.x + c.x * CELL + CELL * float(ix) / n
			var z := o.z + c.y * CELL + CELL * float(iz) / n
			var hgt := clampf(4.75 + _noise().get_noise_2d(x * 0.9 + 40.0, z * 0.9) * 0.9, 4.4, 5.1)
			row.append(Vector3(x, o.y + hgt, z))
		pts.append(row)
	for ix in n:
		for iz in n:
			var a: Vector3 = pts[ix][iz]
			var b: Vector3 = pts[ix + 1][iz]
			var cc: Vector3 = pts[ix + 1][iz + 1]
			var d: Vector3 = pts[ix][iz + 1]
			st.add_vertex(a); st.add_vertex(cc); st.add_vertex(b)
			st.add_vertex(a); st.add_vertex(d); st.add_vertex(cc)

## v0.17: built rooms (crypts, keeps, houses) lose their square corners: a slanted chamfer in
## every outside corner, so rooms read as octagonal halls rather than boxes.
func _chamfer(root: Node3D, mat: Material, center: Vector3, dx: int, dz: int, h: float, style: String) -> void:
	var corner := center + Vector3(dx * 2.0, 0, dz * 2.0)
	var inward := -Vector3(dx, 0, dz).normalized()
	var pos := corner + inward * 0.55
	var yaw := atan2(float(dx), float(dz)) + PI * 0.5
	if style == "crypt":
		var col := Assets.model("dungeon", "pillar")
		col.position = corner + inward * 0.75
		root.add_child(col)
		Assets.cyl_body(root, 0.45, h).position = corner + inward * 0.75
		return
	_box(root, Vector3(1.9, h, 0.7), pos + Vector3.UP * h * 0.5, mat, true, yaw)

func _webs_tick() -> void:
	var webs := get_tree().get_nodes_in_group("webs")
	if webs.is_empty():
		return
	for o in get_tree().get_nodes_in_group("party"):
		var a := o as Actor
		if a == null or a.dead:
			continue
		for wn in webs:
			var w := wn as WebPatch
			if Vector2(a.global_position.x - w.global_position.x, a.global_position.z - w.global_position.z).length() < w.radius:
				if a == world.player and Game.gear_mod("web_walk") > 0.0:
					break   # v0.18: spider-silk boots
				if a == world.player and a.slow_t <= 0.0 and Game.play_time - _web_note_t > 6.0:
					_web_note_t = Game.play_time
					Game.notify.emit("Sticky webs - you're slowed", Color(0.85, 0.85, 0.8))
				a.slow_t = 0.5
				break

func interior_at(p: Vector3) -> String:
	if not Layout.in_interior(p):
		return ""
	for iid in PLANS:
		var o := origin_of(iid)
		if absf(p.x - o.x - 4.0) < 200.0:
			return iid
	return ""

# ------------------------------------------------------------------ quest hooks
func on_item_picked(base: String) -> void:
	match base:
		"heirloom_locket":
			Game.flags["got_heirloom_locket"] = true
			Game.set_progress("locket", "locket", 1)
		"lost_ledger":
			Game.flags["got_lost_ledger"] = true
			Game.set_progress("ledger", "ledger", 1)
		"binding_shard", "circle_letter":
			if world.story:
				world.story.on_item(base)
		"saltmere_strongbox":
			Game.flags["got_saltmere_strongbox"] = true
			Game.set_progress("skerrow", "strongbox", 1)

func free_captive(npc: Actor) -> void:
	Game.flags["pell_freed"] = true
	Game.set_progress("rescue", "rescue", 1)
	Game.notify.emit("Tamsin is free - she runs for home", Color(0.7, 1.0, 0.7))
	Fx.burst(npc.global_position + Vector3.UP, Color(0.9, 0.9, 0.6), 20, 2.0, 0.2, 0.6, -1.0)
	npc.queue_free()
	world.spawn_freed_captive()

# ================================================================== interactables
class Entrance extends StaticBody3D:
	var lm: Landmarks
	var interior := ""
	var label := ""
	func _ready() -> void:
		collision_layer = 8
		collision_mask = 0
		add_to_group("interactable")
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(2.4, 3.0, 0.6)
		cs.shape = bs
		cs.position.y = 1.5
		add_child(cs)
	func interact_name() -> String:
		return label
	func interact_reach() -> float:
		return 3.2
	func interact(_by: Actor) -> void:
		lm.enter(interior)

class ExitDoor extends StaticBody3D:
	var lm: Landmarks
	var interior := ""
	func _ready() -> void:
		collision_layer = 8
		collision_mask = 0
		add_to_group("interactable")
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(2.4, 3.0, 0.6)
		cs.shape = bs
		cs.position.y = 1.5
		add_child(cs)
		var door := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.0, 2.8, 0.15)
		door.mesh = bm
		door.material_override = Assets.pbr("planks", 0.5, Color(0.55, 0.42, 0.3))
		door.position = Vector3(0, 1.4, -0.35)
		add_child(door)
		var glow := OmniLight3D.new()
		glow.light_color = Color(0.85, 0.9, 1.0)
		glow.light_energy = 1.2
		glow.omni_range = 6.0
		glow.position = Vector3(0, 2.4, 0.8)
		add_child(glow)
		var lbl := Label3D.new()
		lbl.text = "EXIT"
		lbl.font_size = 48
		lbl.pixel_size = 0.006
		lbl.position = Vector3(0, 3.2, -0.2)
		lbl.modulate = Color(0.9, 0.95, 1.0)
		lbl.outline_size = 10
		add_child(lbl)
	func interact_name() -> String:
		return "Climb back up" if Landmarks.PLANS.get(interior, {}).has("up") else "Leave (back outside)"
	func interact_reach() -> float:
		return 3.2
	func interact(_by: Actor) -> void:
		lm.leave()

## A cracked stretch of wall. Search it and it grinds down into the floor.
class SecretWall extends StaticBody3D:
	var lm: Landmarks
	var interior := ""
	var yaw := 0.0
	var inward := Vector3.ZERO
	var style := "crypt"
	var is_open := false
	var stone_locked := false   # v0.8.1: opened by turning the right stone, not by searching
	var vis: Node3D
	var cs: CollisionShape3D
	## Shapes are made before the wall enters the tree, so the physics space (and so the
	## navmesh bake that queries it) sees them the same frame the interior is built.
	func build() -> void:
		collision_layer = 1 | 8
		collision_mask = 0
		rotation.y = yaw
		cs = CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(4.2, 6.0, 1.0)
		cs.shape = bs
		cs.position.y = 3.0
		add_child(cs)
		if style == "crypt":
			vis = Assets.model("dungeon", "wall_cracked")
		else:
			vis = Node3D.new()
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(4.2, Landmarks.WALL_H, 0.6)
			mi.mesh = bm
			mi.material_override = {"cave": Assets.pbr("rock", 0.3, Color(0.46, 0.44, 0.4)), "house": Assets.pbr("planks", 0.5, Color(0.6, 0.5, 0.4)), "castle": Assets.pbr("brick", 0.35, Color(0.62, 0.58, 0.55))}.get(style, Assets.pbr("stone", 0.4))
			mi.position.y = Landmarks.WALL_H * 0.5
			vis.add_child(mi)
		add_child(vis)
	func setup(already: bool) -> void:
		if already:
			_set_open()
		elif not stone_locked:
			add_to_group("interactable")
	func interact_name() -> String:
		return "Search the cracked wall"
	func interact_reach() -> float:
		return 3.4
	func interact(_by: Actor) -> void:
		open()
	func open() -> void:
		if is_open:
			return
		Game.flags["secret_" + interior] = true
		Game.flags["secrets_found"] = int(Game.flags.get("secrets_found", 0)) + 1
		Game.notify.emit("A hidden passage!", Color(0.7, 0.95, 1.0))
		Game.add_skill_xp(Game.weapon_skill(), 40.0)
		Fx.dust(global_position + Vector3.UP * 0.5, 24, Color(0.6, 0.58, 0.5))
		if Game.world:
			Game.world.shake(0.25)
		var tw := create_tween()
		tw.tween_property(vis, "position:y", -4.4, 1.4)
		_set_open(false)
	func _set_open(move_vis := true) -> void:
		is_open = true
		remove_from_group("interactable")
		cs.disabled = true
		if move_vis:
			vis.position.y = -4.4
		if Game.world and Game.world.navs:
			Game.world.navs.invalidate(Rect2(global_position.x - 6, global_position.z - 6, 12, 12))

## The grove shrine: pray once a day for a full heal and a blessing.
class Shrine extends StaticBody3D:
	var lm: Landmarks
	func _ready() -> void:
		collision_layer = 1 | 8
		collision_mask = 0
		add_to_group("interactable")
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.6, 2.0, 1.6)
		cs.shape = bs
		cs.position.y = 1.0
		add_child(cs)
		var stone := Assets.pbr("stone", 0.5, Color(0.6, 0.68, 0.62))
		var base := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.6, 1.1, 1.6)
		base.mesh = bm
		base.material_override = stone
		base.position.y = 0.55
		add_child(base)
		var orb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.35
		sm.height = 0.7
		orb.mesh = sm
		orb.material_override = Assets.flat(Color(0.5, 1.0, 0.85), 0.3, 6.0)
		orb.position.y = 1.55
		add_child(orb)
	func interact_name() -> String:
		return "Pray at the old shrine"
	func interact_reach() -> float:
		return 3.0
	func interact(_by: Actor) -> void:
		if int(Game.flags.get("shrine_day", -1)) == Game.day:
			Game.notify.emit("The shrine is quiet. Come back tomorrow.", Color(0.8, 0.8, 0.8))
			return
		Game.flags["shrine_day"] = Game.day
		var w := Game.world
		for a in [w.player] + w.companions:
			var ac := a as Actor
			if not ac.dead:
				ac.hp = ac.max_hp
				ac.mana = ac.max_mana
		Game.add_buff("blessed", "Blessed", 600.0, {"hp_regen": 2.0, "armor": 5, "dmg_pct": 10})
		Fx.burst(global_position + Vector3.UP * 1.6, Color(0.5, 1.0, 0.85), 40, 3.0, 0.25, 1.0, -1.0)
		Game.notify.emit("The grove blesses you: healed, and Blessed for 10 minutes", Color(0.6, 1.0, 0.85))

## v0.8.1: stairs that lead down to a deeper level (optionally barred until a quest flag is set).
class DeepStairs extends StaticBody3D:
	var lm: Landmarks
	var target := ""
	var need_flag := ""
	var locked_msg := ""
	var gate: MeshInstance3D
	func build() -> void:
		collision_layer = 8
		collision_mask = 0
		add_to_group("interactable")
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(2.4, 2.0, 2.4)
		cs.shape = bs
		cs.position.y = 1.0
		add_child(cs)
		var stone := Assets.pbr("stone", 0.45, Color(0.5, 0.48, 0.5))
		# a dark stairwell: a raised stone rim round a black hole, with steps going down into it
		for rim in [[Vector3(2.6, 0.5, 0.3), Vector3(0, 0.25, -1.15)], [Vector3(2.6, 0.5, 0.3), Vector3(0, 0.25, 1.15)],
				[Vector3(0.3, 0.5, 2.0), Vector3(-1.15, 0.25, 0)], [Vector3(0.3, 0.5, 2.0), Vector3(1.15, 0.25, 0)]]:
			var rm := MeshInstance3D.new()
			var rb := BoxMesh.new()
			rb.size = rim[0]
			rm.mesh = rb
			rm.material_override = stone
			rm.position = rim[1]
			add_child(rm)
		var pit := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(2.0, 0.04, 2.0)
		pit.mesh = pm
		pit.material_override = Assets.flat(Color(0.0, 0.0, 0.0), 1.0)
		pit.position.y = 0.1
		add_child(pit)
		for i in 4:
			var st := MeshInstance3D.new()
			var sm := BoxMesh.new()
			sm.size = Vector3(1.7, 0.1, 0.4)
			st.mesh = sm
			st.material_override = stone
			st.position = Vector3(0, 0.42 - i * 0.09, -0.75 + i * 0.42)
			st.scale = Vector3(1.0 - i * 0.1, 1.0, 1.0)
			add_child(st)
		for sx in [-1.15, 1.15]:
			var post := MeshInstance3D.new()
			var po := BoxMesh.new()
			po.size = Vector3(0.35, 2.4, 0.35)
			post.mesh = po
			post.material_override = stone
			post.position = Vector3(sx, 1.2, -1.15)
			add_child(post)
		var lintel := MeshInstance3D.new()
		var lm_ := BoxMesh.new()
		lm_.size = Vector3(2.8, 0.4, 0.45)
		lintel.mesh = lm_
		lintel.material_override = stone
		lintel.position = Vector3(0, 2.5, -1.15)
		add_child(lintel)
		gate = MeshInstance3D.new()
		var gm := BoxMesh.new()
		gm.size = Vector3(2.1, 0.06, 2.1)
		gate.mesh = gm
		var iron := Assets.flat(Color(0.25, 0.16, 0.12), 0.7)
		iron.metallic = 0.6
		gate.material_override = iron
		gate.position.y = 0.55
		add_child(gate)
		var glow := OmniLight3D.new()
		glow.light_color = Color(0.55, 0.3, 1.0) if target == "underhalls" else Color(0.6, 0.75, 0.55)
		glow.light_energy = 1.2
		glow.omni_range = 5.0
		glow.position = Vector3(0, 0.4, 0)
		add_child(glow)
		gate.visible = need_flag != "" and not Game.flags.get(need_flag, false)
	func is_locked() -> bool:
		return need_flag != "" and not Game.flags.get(need_flag, false)
	func interact_name() -> String:
		if is_locked():
			return "Barred stairway (locked)"
		return "Descend into " + String(Landmarks.PLANS[target]["title"])
	func interact_reach() -> float:
		return 3.0
	func interact(_by: Actor) -> void:
		if is_locked():
			Game.notify.emit(locked_msg, Color(0.85, 0.8, 0.7))
			Audio.play_at("chain_01", global_position, -6.0)
			return
		gate.visible = false
		lm.enter(target)

## v0.8.1: one of three carved stones. The right one, turned, slides the hidden wall away.
class TurnStone extends StaticBody3D:
	var lm: Landmarks
	var interior := ""
	var sigil := "moon"
	var idx := 0
	var key := ""          # v0.19.1: which secret wall it opens ("" = the level's own)
	var answer := "spider"
	var body: Node3D
	const DESC := {"moon": "a crescent moon", "spider": "a spider", "skull": "a skull"}
	func build() -> void:
		collision_layer = 1 | 8
		collision_mask = 0
		add_to_group("interactable")
		add_to_group("turn_stones")
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.0, 1.7, 1.0)
		cs.shape = bs
		cs.position.y = 0.85
		add_child(cs)
		body = Node3D.new()
		add_child(body)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.9, 1.6, 0.9)
		mi.mesh = bm
		mi.material_override = Assets.pbr("stone", 0.4, Color(0.62, 0.6, 0.58))
		mi.position.y = 0.8
		body.add_child(mi)
		# the carving: a faintly glowing sigil on the face
		var glow := Assets.flat(Color(0.7, 0.55, 1.0), 0.4, 2.0)
		var face := Node3D.new()
		face.position = Vector3(0, 1.05, 0.46)
		body.add_child(face)
		match sigil:
			"spider":
				var c := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 0.1
				sm.height = 0.16
				c.mesh = sm
				c.material_override = glow
				face.add_child(c)
				for i in 8:
					var leg := MeshInstance3D.new()
					var lb := BoxMesh.new()
					lb.size = Vector3(0.24, 0.025, 0.02)
					leg.mesh = lb
					leg.material_override = glow
					var side := -1.0 if i < 4 else 1.0
					leg.position = Vector3(side * 0.16, -0.09 + (i % 4) * 0.06, 0)
					leg.rotation.z = side * (0.5 - (i % 4) * 0.33)
					face.add_child(leg)
			"moon":
				var t := MeshInstance3D.new()
				var tm := TorusMesh.new()
				tm.inner_radius = 0.12
				tm.outer_radius = 0.17
				t.mesh = tm
				t.material_override = glow
				t.rotation.x = PI * 0.5
				face.add_child(t)
			_:
				var sk := MeshInstance3D.new()
				var ss := SphereMesh.new()
				ss.radius = 0.15
				ss.height = 0.26
				sk.mesh = ss
				sk.material_override = glow
				face.add_child(sk)
	func interact_name() -> String:
		return "Turn the stone carved with %s" % DESC.get(sigil, "a sign")
	func interact_reach() -> float:
		return 2.6
	func interact(_by: Actor) -> void:
		var sw = lm.secret_walls.get(key if key != "" else interior)
		Audio.play_at("mine", global_position, -4.0, 0.2)
		var tw := create_tween()
		tw.tween_property(body, "rotation:y", body.rotation.y + PI * 0.5, 0.6)
		if sw == null or sw.is_open:
			Game.notify.emit("The stone turns freely. The passage is already open.", Color(0.8, 0.8, 0.8))
			return
		if sigil == answer:
			Game.flags["stone_turned_" + interior] = true
			tw.tween_callback(sw.open)
		else:
			tw.tween_property(body, "rotation:y", body.rotation.y, 0.5)
			Game.notify.emit("The stone grinds round... and clicks back. Nothing happens.", Color(0.8, 0.78, 0.7))

## v0.8.1: a sticky web on the floor of the spider lair. Party members in it are slowed.
class WebPatch extends Node3D:
	var radius := 2.0
	func build() -> void:
		add_to_group("webs")
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = radius
		cm.bottom_radius = radius
		cm.height = 0.02
		cm.radial_segments = 12
		mi.mesh = cm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.9, 0.9, 0.88, 0.32)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 1.0
		mi.material_override = m
		mi.position.y = 0.04
		add_child(mi)
		var web := Assets.model("dungeon", "cobweb")
		web.scale = Vector3.ONE * radius * 1.3
		web.rotation.x = -PI * 0.5
		web.position.y = 0.06
		add_child(web)


## v0.19.1: a wall lever marked with a sign. Pull them in the right order.
class Lever extends StaticBody3D:
	var lm: Landmarks
	var key := ""
	var idx := 0
	var code: Array = []
	var sigil := "sun"
	var arm: Node3D
	var down := false
	const DESC := {"sun": "a sun", "moon": "a moon", "star": "a star", "key": "a key", "chain": "a chain", "skull": "a skull"}
	func build() -> void:
		collision_layer = 1 | 8
		collision_mask = 0
		add_to_group("interactable")
		add_to_group("levers")
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.8, 1.4, 0.5)
		cs.shape = bs
		cs.position.y = 0.7
		add_child(cs)
		var stone := Assets.pbr("stone", 0.45, Color(0.55, 0.53, 0.52))
		var base := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.7, 1.2, 0.35)
		base.mesh = bm
		base.material_override = stone
		base.position.y = 0.6
		add_child(base)
		arm = Node3D.new()
		arm.position = Vector3(0, 0.95, 0.2)
		add_child(arm)
		var iron := Assets.flat(Color(0.2, 0.18, 0.17), 0.6)
		iron.metallic = 0.7
		var rod := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = 0.04
		rm.bottom_radius = 0.04
		rm.height = 0.7
		rod.mesh = rm
		rod.material_override = iron
		rod.position.y = 0.32
		arm.add_child(rod)
		var knob := MeshInstance3D.new()
		var km := SphereMesh.new()
		km.radius = 0.08
		km.height = 0.16
		knob.mesh = km
		knob.material_override = iron
		knob.position.y = 0.68
		arm.add_child(knob)
		arm.rotation.x = -0.6
		var lab := Label3D.new()
		lab.text = sigil.to_upper()
		lab.font_size = 64
		lab.pixel_size = 0.004
		lab.modulate = Color(0.95, 0.85, 0.55)
		lab.position = Vector3(0, 0.45, 0.18)
		add_child(lab)
	func set_down(d: bool) -> void:
		down = d
		var tw := create_tween()
		tw.tween_property(arm, "rotation:x", 0.6 if d else -0.6, 0.25)
	func interact_name() -> String:
		return "Pull the lever marked with %s" % DESC.get(sigil, "a sign")
	func interact_reach() -> float:
		return 2.6
	func interact(_by: Actor) -> void:
		Audio.play_at("chop", global_position, -6.0, 0.3)
		set_down(true)
		lm.lever_pulled(self)

## v0.19.1: a cold brazier. Lit ones burn out after a while unless every brazier is lit at once.
class Brazier extends StaticBody3D:
	var lm: Landmarks
	var key := ""
	var burn_time := 20.0
	var lit := false
	var forever := false
	var _t := 0.0
	var flame: Node3D
	func build() -> void:
		collision_layer = 1 | 8
		collision_mask = 0
		add_to_group("interactable")
		add_to_group("braziers")
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.9, 1.2, 0.9)
		cs.shape = bs
		cs.position.y = 0.6
		add_child(cs)
		var iron := Assets.flat(Color(0.22, 0.2, 0.19), 0.6)
		iron.metallic = 0.6
		var leg := MeshInstance3D.new()
		var lm_ := CylinderMesh.new()
		lm_.top_radius = 0.1
		lm_.bottom_radius = 0.25
		lm_.height = 0.9
		leg.mesh = lm_
		leg.material_override = iron
		leg.position.y = 0.45
		add_child(leg)
		var bowl := MeshInstance3D.new()
		var bwm := CylinderMesh.new()
		bwm.top_radius = 0.45
		bwm.bottom_radius = 0.22
		bwm.height = 0.28
		bowl.mesh = bwm
		bowl.material_override = iron
		bowl.position.y = 1.0
		add_child(bowl)
		flame = Fx.fire(0.45, true, 2.0)
		flame.position.y = 1.12
		flame.visible = false
		add_child(flame)
	func interact_name() -> String:
		return "The brazier burns" if lit else "Light the brazier"
	func interact_reach() -> float:
		return 2.6
	func interact(_by: Actor) -> void:
		if lit:
			return
		lit = true
		_t = burn_time
		flame.visible = true
		Audio.play_at("fire", global_position, -6.0)
		lm.brazier_lit(self)
	func keep_lit() -> void:
		forever = true
		lit = true
		flame.visible = true
		remove_from_group("interactable")
	func _process(delta: float) -> void:
		if not lit or forever:
			return
		_t -= delta
		if _t <= 0.0:
			lit = false
			flame.visible = false
			Game.notify.emit("A brazier gutters out.", Color(0.9, 0.7, 0.5))

## v0.19.1: a carved plaque, a scratched wall, a slate: read it for a clue.
class Inscription extends StaticBody3D:
	var title := ""
	var text := ""
	func build() -> void:
		collision_layer = 8
		collision_mask = 0
		add_to_group("interactable")
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.9, 1.2, 0.5)
		cs.shape = bs
		cs.position.y = 0.6
		add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.8, 1.0, 0.18)
		mi.mesh = bm
		mi.material_override = Assets.pbr("stone", 0.45, Color(0.6, 0.58, 0.55))
		mi.position.y = 0.5
		mi.rotation.x = -0.25
		add_child(mi)
		var glow := OmniLight3D.new()
		glow.light_color = Color(0.9, 0.8, 0.55)
		glow.light_energy = 0.5
		glow.omni_range = 2.5
		glow.position = Vector3(0, 1.2, 0.4)
		add_child(glow)
	func interact_name() -> String:
		return "Read: " + title
	func interact_reach() -> float:
		return 2.6
	func interact(_by: Actor) -> void:
		if Game.world and Game.world.ui:
			Game.world.ui.open_lore(title, text)
