class_name Updater
extends Node
## v0.12 self-updater and save backups.
##
## On the title screen the game asks GitHub for the latest release (in the background). If it is
## newer, the menu offers "Update to vX.Y.Z". Updating backs the saves up, downloads the release
## zip, unpacks it into user://updates/staging, writes a small .bat that waits for the game to
## close, copies the current files into <game folder>/old_versions/v<current>/, copies the new
## files over and starts the game again. The swap itself only runs on Windows.
##
## Backups: copies of the save files (every file at the top of user://) in
## user://backups/v<version>_<YYYYMMDD-HHMMSS>[_reason]/, newest 10 kept. Made before an update,
## on the first launch of a new version and before a restore.

signal checked(info: Dictionary)          # {} when there is nothing newer
signal progress(text: String, frac: float)
signal failed(why: String)

const API_URL := "https://api.github.com/repos/Killian-clendenen/hearthsiege/releases/latest"
const RELEASES_PAGE := "https://github.com/Killian-clendenen/hearthsiege/releases/latest"
const ASSET_NAME := "Hearthsiege-win64.zip"
const KEEP_BACKUPS := 10
const KEEP_OLD_VERSIONS := 5
const GAME_FILES := ["Hearthsiege.exe", "Hearthsiege.pck", "README.txt", "CREDITS.txt"]

static var latest: Dictionary = {}        # cached result of the last check this session
static var checked_once := false

var http: HTTPRequest
var busy := false
var _mode := ""
var _info := {}

# ================================================================== versions
## "v0.12.1" / "0.12" -> [0, 12, 1]
static func parse_version(v: String) -> Array:
	v = v.strip_edges().trim_prefix("v").trim_prefix("V")
	var core := v.split("-")[0].split("+")[0]
	var out := []
	for p in core.split("."):
		out.append(int(p) if p.is_valid_int() else 0)
	while out.size() < 3:
		out.append(0)
	return out

## -1 if a < b, 0 if equal, 1 if a > b.
static func compare_versions(a: String, b: String) -> int:
	var pa := parse_version(a)
	var pb := parse_version(b)
	for i in maxi(pa.size(), pb.size()):
		var x: int = pa[i] if i < pa.size() else 0
		var y: int = pb[i] if i < pb.size() else 0
		if x != y:
			return -1 if x < y else 1
	return 0

## Reads the GitHub "latest release" JSON. Returns {} if it is not usable.
static func parse_release(json_text: String) -> Dictionary:
	var d = JSON.parse_string(json_text)
	if typeof(d) != TYPE_DICTIONARY or not d.has("tag_name"):
		return {}
	if d.get("draft", false) or d.get("prerelease", false):
		return {}
	var out := {"version": String(d["tag_name"]).trim_prefix("v"), "tag": d["tag_name"],
		"notes": str(d.get("body", "")), "name": str(d.get("name", d["tag_name"])),
		"page": str(d.get("html_url", RELEASES_PAGE)), "url": "", "size": 0}
	for a in d.get("assets", []):
		if typeof(a) == TYPE_DICTIONARY and a.get("name", "") == ASSET_NAME:
			out["url"] = str(a.get("browser_download_url", ""))
			out["size"] = int(a.get("size", 0))
	return out

static func is_newer(info: Dictionary, current: String = "") -> bool:
	if info.is_empty():
		return false
	if current == "":
		current = Game.VERSION
	return compare_versions(info["version"], current) > 0

## The swap needs the Windows .bat and a real exported game.
static func can_self_update() -> bool:
	return OS.has_feature("windows") and not OS.has_feature("editor") and OS.has_feature("template")

static func game_dir() -> String:
	return OS.get_executable_path().get_base_dir()

# ================================================================== the check (non-blocking)
func check() -> void:
	if busy:
		return
	if checked_once:
		checked.emit(latest if is_newer(latest) else {})
		return
	_ensure_http()
	_mode = "check"
	busy = true
	http.download_file = ""
	http.timeout = 15.0
	var err := http.request(API_URL, ["User-Agent: Hearthsiege/" + Game.VERSION, "Accept: application/vnd.github+json"])
	if err != OK:
		busy = false
		checked.emit({})

func _ensure_http() -> void:
	if http == null:
		http = HTTPRequest.new()
		http.use_threads = true
		http.max_redirects = 10
		add_child(http)
		http.request_completed.connect(_on_done)

func _on_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	busy = false
	if _mode == "check":
		checked_once = true
		if result == HTTPRequest.RESULT_SUCCESS and code == 200:
			latest = parse_release(body.get_string_from_utf8())
		checked.emit(latest if is_newer(latest) else {})
		return
	if _mode == "download":
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			failed.emit("The download failed (result %d, HTTP %d). Check your internet connection and try again." % [result, code])
			return
		_after_download()

func _process(_d: float) -> void:
	if busy and _mode == "download" and http and _info.get("size", 0) > 0:
		var got := http.get_downloaded_bytes()
		progress.emit("Downloading v%s... %d of %d MB" % [_info["version"], got / 1048576, int(_info["size"]) / 1048576],
			clampf(float(got) / float(_info["size"]), 0.0, 1.0) * 0.8)

# ================================================================== the update
func start_update(info: Dictionary) -> void:
	if busy:
		return
	if info.get("url", "") == "":
		failed.emit("This release has no %s to download." % ASSET_NAME)
		return
	if not can_self_update():
		failed.emit("Self-update only works in the Windows game. Download it from the releases page instead.")
		return
	if not dir_writable(game_dir()):
		failed.emit("The game folder (%s) can't be written to. Move the Hearthsiege folder somewhere like Documents\\Games and try again." % game_dir())
		return
	_info = info
	make_backup("user://", Game.VERSION, "before-update")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://updates"))
	_ensure_http()
	_mode = "download"
	busy = true
	http.download_file = "user://updates/" + ASSET_NAME
	http.timeout = 0.0
	progress.emit("Downloading v%s..." % info["version"], 0.0)
	var err := http.request(info["url"], ["User-Agent: Hearthsiege/" + Game.VERSION])
	if err != OK:
		busy = false
		failed.emit("Could not start the download (error %d)." % err)

func _after_download() -> void:
	var zip := "user://updates/" + ASSET_NAME
	var sz := FileAccess.get_size(zip) if FileAccess.file_exists(zip) else 0
	if int(_info.get("size", 0)) > 0 and sz != int(_info["size"]):
		failed.emit("The download is incomplete (%d of %d bytes). Try again." % [sz, int(_info["size"])])
		return
	progress.emit("Unpacking...", 0.85)
	var staging := "user://updates/staging"
	var r := extract_zip(zip, staging)
	if r != "":
		failed.emit(r)
		return
	if not FileAccess.file_exists(staging.path_join("Hearthsiege.exe")):
		failed.emit("The update doesn't contain Hearthsiege.exe.")
		return
	var bat := "user://updates/apply_update.bat"
	var txt := bat_text(ProjectSettings.globalize_path(staging), game_dir(), Game.VERSION, OS.get_process_id())
	var f := FileAccess.open(bat, FileAccess.WRITE)
	if f == null:
		failed.emit("Could not write the update script.")
		return
	f.store_string(txt)
	f.close()
	progress.emit("Restarting into v%s..." % _info["version"], 1.0)
	OS.create_process("cmd.exe", ["/c", ProjectSettings.globalize_path(bat)], true)
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()

## Unpacks `zip_path` into `dest` (emptied first). Returns "" or an error message.
static func extract_zip(zip_path: String, dest: String) -> String:
	var zr := ZIPReader.new()
	if zr.open(zip_path) != OK:
		return "The downloaded file isn't a valid zip."
	remove_tree(dest)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dest))
	for name_ in zr.get_files():
		if name_.ends_with("/"):
			continue
		if name_.contains("..") or name_.begins_with("/") or name_.contains(":"):
			zr.close()
			return "The update contains an unsafe path: " + name_
		var out := dest.path_join(name_)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out.get_base_dir()))
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f == null:
			zr.close()
			return "Could not write " + out
		f.store_buffer(zr.read_file(name_))
		f.close()
	zr.close()
	return ""

## The Windows script that swaps the files once the game (pid) has closed.
static func bat_text(staging: String, game: String, cur_version: String, pid: int) -> String:
	staging = staging.replace("/", "\\")
	game = game.replace("/", "\\")
	var old := game + "\\old_versions\\v" + cur_version
	var files := " ".join(GAME_FILES)
	var L := []
	L.append("@echo off")
	L.append("chcp 65001 >nul")
	L.append("setlocal")
	L.append("title Updating Hearthsiege")
	L.append("set \"GAME=%s\"" % game)
	L.append("set \"STAGE=%s\"" % staging)
	L.append("set \"OLD=%s\"" % old)
	L.append("echo Waiting for Hearthsiege to close...")
	L.append(":wait")
	L.append("tasklist /FI \"PID eq %d\" 2>nul | find \" %d \" >nul" % [pid, pid])
	L.append("if not errorlevel 1 (ping -n 2 127.0.0.1 >nul & goto wait)")
	L.append("if not exist \"%OLD%\" mkdir \"%OLD%\"")
	L.append("for %%%%F in (%s) do if exist \"%%GAME%%\\%%%%F\" copy /y \"%%GAME%%\\%%%%F\" \"%%OLD%%\\\" >nul" % files)
	L.append("set TRIES=0")
	L.append(":swap")
	L.append("copy /y \"%STAGE%\\Hearthsiege.exe\" \"%GAME%\\Hearthsiege.exe\" >nul")
	L.append("if not errorlevel 1 goto swapped")
	L.append("set /a TRIES+=1")
	L.append("if %TRIES% GEQ 20 goto rollback")
	L.append("ping -n 2 127.0.0.1 >nul")
	L.append("goto swap")
	L.append(":swapped")
	L.append("for %%%%F in (%s) do if exist \"%%STAGE%%\\%%%%F\" copy /y \"%%STAGE%%\\%%%%F\" \"%%GAME%%\\%%%%F\" >nul || goto rollback" % files)
	L.append("echo Updated.")
	L.append("start \"\" \"%GAME%\\Hearthsiege.exe\"")
	L.append("exit /b 0")
	L.append(":rollback")
	L.append("echo The update could not replace the game files. Putting the old version back.")
	L.append("for %%%%F in (%s) do if exist \"%%OLD%%\\%%%%F\" copy /y \"%%OLD%%\\%%%%F\" \"%%GAME%%\\%%%%F\" >nul" % files)
	L.append("start \"\" \"%GAME%\\Hearthsiege.exe\"")
	L.append("exit /b 1")
	return "\r\n".join(L) + "\r\n"

static func dir_writable(dir: String) -> bool:
	var p := dir.path_join(".hearthsiege_write_test")
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f == null:
		return false
	f.close()
	DirAccess.remove_absolute(p)
	return true

## Keeps only the newest KEEP_OLD_VERSIONS folders in <game>/old_versions.
static func prune_old_versions(game: String = "") -> void:
	if game == "":
		game = game_dir()
	var root := game.path_join("old_versions")
	var d := DirAccess.open(root)
	if d == null:
		return
	var vs := Array(d.get_directories())
	vs.sort_custom(func(a, b): return compare_versions(a, b) > 0)
	for i in range(KEEP_OLD_VERSIONS, vs.size()):
		remove_tree(root.path_join(vs[i]))

# ================================================================== backups
static func remove_tree(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	for f in d.get_files():
		d.remove(f)
	for sub in d.get_directories():
		remove_tree(path.path_join(sub))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

## The files a backup holds: everything at the top of `root` (saves, character, settings).
static func save_files(root: String) -> Array:
	var d := DirAccess.open(root)
	if d == null:
		return []
	var out := []
	for f in d.get_files():
		if f.ends_with(".json") or f.ends_with(".cfg") or f.ends_with(".txt"):
			out.append(f)
	return out

static func stamp() -> String:
	var t := Time.get_datetime_dict_from_system()
	return "%04d%02d%02d-%02d%02d%02d" % [t["year"], t["month"], t["day"], t["hour"], t["minute"], t["second"]]

## Copies the save files into root/backups/v<version>_<stamp>_<reason>/. Returns the folder name
## ("" if there was nothing to back up).
static func make_backup(root: String = "user://", version: String = "", reason: String = "") -> String:
	if version == "":
		version = Game.VERSION
	var files := save_files(root)
	if files.is_empty():
		return ""
	var nm := "v%s_%s" % [version, stamp()]
	if reason != "":
		nm += "_" + reason
	var dest := root.path_join("backups").path_join(nm)
	var n := 2
	while DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(dest)):
		dest = root.path_join("backups").path_join(nm + "-%d" % n)
		n += 1
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dest))
	for f in files:
		DirAccess.copy_absolute(ProjectSettings.globalize_path(root.path_join(f)), ProjectSettings.globalize_path(dest.path_join(f)))
	prune_backups(root)
	return dest.get_file()

## Newest first: [{name, version, when, reason, files}]
static func list_backups(root: String = "user://") -> Array:
	var d := DirAccess.open(root.path_join("backups"))
	if d == null:
		return []
	var out := []
	for nm in d.get_directories():
		var parts: PackedStringArray = nm.split("_")
		var when := parts[1] if parts.size() > 1 else ""
		out.append({"name": nm, "version": parts[0].trim_prefix("v"), "when": when,
			"reason": "_".join(parts.slice(2)) if parts.size() > 2 else "",
			"files": Array(DirAccess.get_files_at(root.path_join("backups").path_join(nm)))})
	out.sort_custom(func(a, b): return a["when"] + a["name"] > b["when"] + b["name"])
	return out

static func prune_backups(root: String = "user://") -> void:
	var all := list_backups(root)
	for i in range(KEEP_BACKUPS, all.size()):
		remove_tree(root.path_join("backups").path_join(all[i]["name"]))

## Puts a backup's files back (after backing up the current ones). Returns "" or an error.
static func restore_backup(name_: String, root: String = "user://") -> String:
	var src := root.path_join("backups").path_join(name_)
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(src)):
		return "That backup is gone."
	var files := Array(DirAccess.get_files_at(src))
	if files.is_empty():
		return "That backup is empty."
	make_backup(root, Game.VERSION, "before-restore")
	for f in files:
		var err := DirAccess.copy_absolute(ProjectSettings.globalize_path(src.path_join(f)), ProjectSettings.globalize_path(root.path_join(f)))
		if err != OK:
			return "Could not restore %s (error %d)." % [f, err]
	return ""

## On the first launch of a new version, back up the saves the older version left behind.
static func first_launch_backup(root: String = "user://") -> String:
	var marker := root.path_join("last_version.txt")
	var prev := ""
	if FileAccess.file_exists(marker):
		prev = FileAccess.get_file_as_string(marker).strip_edges()
	if prev == Game.VERSION:
		return ""
	var made := make_backup(root, prev if prev != "" else "older", "first-launch-v" + Game.VERSION)
	var f := FileAccess.open(marker, FileAccess.WRITE)
	if f:
		f.store_string(Game.VERSION)
		f.close()
	return made
