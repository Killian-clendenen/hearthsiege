extends Node
## v0.14.0 screenshots: inventory with tool belt and backpack, a drag in progress, chest with sort, hotbar bound items.
var main
var w: World
var dir := ""

func secs(t: float) -> void:
	await get_tree().create_timer(t).timeout

func shot(name_: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name_ + ".png"))
	print("SHOT ", dir.path_join(name_ + ".png"))

func run(m, args: Dictionary) -> void:
	main = m
	dir = str(args.get("shotdir", "/tmp/shots_v18"))
	DirAccess.make_dir_recursive_absolute(dir)
	Game.graphics = 2
	Game.hints_enabled = false
	Game.save_path = "user://shot_save.json"
	main.args["seed"] = "424242"
	await main.show_title()
	await main.start_new(Game.world_seed)
	w = main.world
	w.apply_graphics()
	Game.time_of_day = 11.0
	w.time_frozen = true
	w.god_mode = true
	var ui: GameUI = main.ui
	await secs(3.0)
	for id in ["iron_pick", "iron_woodaxe", "lantern", "iron_shovel"]:
		Game.add_item(Game.make_item(id))
	for it in [Game.make_item("iron_sword", 2, 1, 6), Game.make_item("steel_plate", 1, 1, 6), Game.make_item("bronze_helm", 0),
			Game.make_item("potion_health", 0, 6), Game.make_item("apple", 0, 9), Game.make_item("hide", 0, 14),
			Game.make_item("iron_ingot", 0, 7), Game.make_item("herb", 0, 5), Game.make_item("pack_reinforced"), Game.make_item("ring", 2, 1, 5),
			Game.make_item("bone_pick"), Game.make_item("crossbow", 1), Game.make_item("berries", 0, 4), Game.make_item("torch", 0, 3)]:
		Game.add_item(it)
	# scatter them so Sort has work to do
	var inv: Array = Game.inventory
	for k in [[0, 23], [2, 37], [4, 11], [6, 30]]:
		var t = inv[k[1]]
		inv[k[1]] = inv[k[0]]
		inv[k[0]] = t
	Game.hotbar_set(6, "apple")
	Game.hotbar_set(7, "lantern")
	ui.open_window("inventory")
	Game.inventory_changed.emit()
	await secs(1.0)
	await shot("01_inventory_belt_unsorted")
	Game.sort_items(Game.inventory)
	await secs(0.5)
	await shot("02_inventory_sorted")
	var bi := -1
	for i in Game.INV_SIZE:
		if Game.inventory[i] != null and Game.inventory[i]["base"] == "pack_reinforced":
			bi = i
	ui._inv_right(bi)
	await secs(0.8)
	await shot("03_reinforced_backpack_56_slots")
	# chest beside the pack
	var chest := BuildPiece.new()
	chest.def_id = "chest"
	chest.data = {"items": []}
	chest.data["items"].resize(Game.CHEST_SIZE)
	add_child(chest)
	for it2 in [Game.make_item("hide", 0, 5), Game.make_item("stone_block", 0, 3) if Game.BASES.has("stone_block") else Game.make_item("coal", 0, 6), Game.make_item("axe", 1), Game.make_item("potion_mana", 0, 4), Game.make_item("herb", 0, 2)]:
		Game.put_into(chest.data["items"], it2)
	ui.open_chest(chest)
	await secs(1.0)
	await shot("04_chest_sort_take_all_stack_matching")
	ui.close_window("chest")
	ui.close_window("inventory")
	await secs(0.6)
	await shot("05_hotbar_apple_and_lantern")
	get_tree().quit()
