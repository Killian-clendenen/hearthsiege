extends Node
## Live check of the updater's network side: the GitHub API answer and the zip download/unpack.
func run(_m, _args) -> void:
	var h := HTTPRequest.new()
	h.max_redirects = 10
	h.use_threads = true
	add_child(h)
	h.request(Updater.API_URL, ["User-Agent: Hearthsiege/" + Game.VERSION, "Accept: application/vnd.github+json"])
	var r = await h.request_completed
	print("API result ", r[0], " http ", r[1])
	var info := Updater.parse_release((r[3] as PackedByteArray).get_string_from_utf8())
	print("LATEST ", info.get("version"), " url ", info.get("url"), " size ", info.get("size"), " newer-than-0.11.0 ", Updater.is_newer(info, "0.11.0"), " newer-than-this ", Updater.is_newer(info))
	if _args.has("download"):
		h.download_file = "user://probe_dl.zip"
		h.request(info["url"], ["User-Agent: Hearthsiege/" + Game.VERSION])
		r = await h.request_completed
		print("DL result ", r[0], " http ", r[1], " bytes ", FileAccess.get_size("user://probe_dl.zip"))
		print("EXTRACT '", Updater.extract_zip("user://probe_dl.zip", "user://probe_staging"), "' files ", DirAccess.get_files_at("user://probe_staging"))
		var bat := Updater.bat_text(ProjectSettings.globalize_path("user://probe_staging"), "C:/Games/Hearthsiege", Game.VERSION, 1234)
		var f := FileAccess.open("user://probe_apply_update.bat", FileAccess.WRITE)
		f.store_string(bat)
		f.close()
		print("BAT ", ProjectSettings.globalize_path("user://probe_apply_update.bat"))
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://probe_dl.zip"))
		Updater.remove_tree("user://probe_staging")
	get_tree().quit()
