extends Node
## v0.12 screenshots: the update button and panel, and the Backups screen.
var main
var dir := ""

func shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name_ + ".png"))
	print("SHOT ", dir.path_join(name_ + ".png"))

func run(m, args) -> void:
	main = m
	dir = str(args.get("shotdir", "user://shots"))
	DirAccess.make_dir_recursive_absolute(dir)
	Game.test_mode = false
	await main.show_title()
	await get_tree().create_timer(2.0).timeout
	var notes := "## Enemies feel distinct\n- Goblins cackle and skirmish in packs, trolls charge and slam, wolves circle and dart in.\n- Bandits and pirates shout to each other and taunt you.\n- Named elite enemies.\n\nFull notes: https://github.com/Killian-clendenen/hearthsiege/releases"
	main.ui.show_update({"version": "0.12.1", "notes": notes, "url": "https://example/Hearthsiege-win64.zip", "size": 180000000, "page": Updater.RELEASES_PAGE})
	await get_tree().create_timer(0.5).timeout
	await shot("01_title_update_available")
	main.ui._open_update()
	await get_tree().create_timer(0.5).timeout
	await shot("02_update_panel")
	main.ui.update_root.visible = false
	Updater.make_backup("user://", "0.11.0", "before-update")
	Updater.make_backup("user://", "0.12.0", "manual")
	main.ui.open_backups()
	await get_tree().create_timer(0.5).timeout
	await shot("03_backups")
	get_tree().quit()
