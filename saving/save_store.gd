class_name SaveStore
extends RefCounted
## Writes and reads saved games in the user's data folder.

const FOLDER: String = "user://saves"
const EXTENSION: String = "village"
const VERSION: int = 1
## Automatic saves replace the oldest automatic one.
const AUTOMATIC_SLOTS: int = 3


## Returns an empty text when it worked, or what went wrong.
static func save_game(sim: Simulation, is_automatic: bool = false) -> String:
	var error: Error = DirAccess.make_dir_recursive_absolute(FOLDER)
	if error != OK:
		return "The save folder cannot be created (%s)." % error_string(error)
	var now: int = int(Time.get_unix_time_from_system())
	var path: String = "%s/save_%d_%d.%s" % [FOLDER, now, Time.get_ticks_msec(), EXTENSION]
	if is_automatic:
		path = _get_automatic_path()
	return write_to(path, sim, is_automatic)


static func write_to(path: String, sim: Simulation, is_automatic: bool = false) -> String:
	var error: Error
	# Write beside the old file first, so that a crash never leaves a broken save.
	var draft: String = path + ".part"
	var file: FileAccess = FileAccess.open_compressed(
			draft, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		return "The game cannot be saved (%s)." % error_string(FileAccess.get_open_error())
	file.store_var({
		"version": VERSION,
		"village": sim.get_village_name(),
		"year": Calendar.get_year(sim.tick),
		"people": sim.villagers.size(),
		"seed": sim.run_seed,
		"saved_at": int(Time.get_unix_time_from_system()),
		"is_automatic": is_automatic,
	})
	file.store_var(ObjectGraph.new().encode(sim))
	error = file.get_error()
	file.close()
	if error == OK:
		error = DirAccess.rename_absolute(draft, path)
	return "" if error == OK else "The game cannot be saved (%s)." % error_string(error)


## Returns null if the file is damaged or from a newer version.
static func load_game(path: String) -> Simulation:
	var file: FileAccess = _open(path)
	if file == null or _read_info(file, path) == null:
		return null
	var records: Variant = file.get_var()
	if not records is Array:
		return null
	return ObjectGraph.new().decode(records) as Simulation


## All saved games, newest first.
static func list_saves() -> Array[SaveInfo]:
	var saves: Array[SaveInfo] = []
	if not DirAccess.dir_exists_absolute(FOLDER):
		return saves
	for name: String in DirAccess.get_files_at(FOLDER):
		if name.get_extension() != EXTENSION:
			continue
		var path: String = "%s/%s" % [FOLDER, name]
		var file: FileAccess = _open(path)
		var info: SaveInfo = _read_info(file, path) if file != null else null
		if info != null:
			saves.append(info)
	saves.sort_custom(func(a: SaveInfo, b: SaveInfo) -> bool: return a.saved_at > b.saved_at)
	return saves


static func _open(path: String) -> FileAccess:
	return FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)


static func _read_info(file: FileAccess, path: String) -> SaveInfo:
	var data: Variant = file.get_var()
	if not data is Dictionary or data.get("version", 0) < 1 or data["version"] > VERSION:
		return null
	var info: SaveInfo = SaveInfo.new()
	info.path = path
	info.village = data.get("village", "")
	info.year = data.get("year", 1)
	info.people = data.get("people", 0)
	info.run_seed = data.get("seed", 0)
	info.saved_at = data.get("saved_at", 0)
	info.is_automatic = data.get("is_automatic", false)
	return info


static func _get_automatic_path() -> String:
	var oldest: String = ""
	var oldest_time: int = 0
	for slot: int in AUTOMATIC_SLOTS:
		var path: String = "%s/automatic_%d.%s" % [FOLDER, slot, EXTENSION]
		if not FileAccess.file_exists(path):
			return path
		var time: int = FileAccess.get_modified_time(path)
		if oldest.is_empty() or time < oldest_time:
			oldest = path
			oldest_time = time
	return oldest


static func delete_save(path: String) -> void:
	DirAccess.remove_absolute(path)
