extends Node
## Offline ownership, separate from the editable player catalogue.
signal changed
const SAVE_PATH = "user://collection.json"
const TEMP_PATH = "user://collection.json.tmp"
const STARTER_POSITIONS = ["GK", "LB", "CB", "CB", "RB", "CDM", "CM", "CM", "LW", "ST", "RW"]
var owned_ids: Array[String] = []
var last_error := ""
var writable := true

func _ready() -> void:
	load_collection()

func load_collection() -> bool:
	last_error = ""
	writable = true
	if not FileAccess.file_exists(SAVE_PATH):
		# Don't commit a starter collection when the catalogue could not load.
		if PlayerDB.players.is_empty():
			writable = false
			last_error = "Load a valid player database, then restart the game."
			return false
		var initial: Array[String] = []
		for position in STARTER_POSITIONS:
			var candidates: Array = PlayerDB.filter_players("All", position)
			for record in candidates:
				if not initial.has(record.id):
					initial.append(record.id)
					break
		return commit(initial)
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return reject_save("Cannot read collection save.")
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return reject_save("Collection save is invalid JSON.")
	var data: Variant = parser.data
	if not data is Dictionary or data.get("schema_version") != 1 or not data.get("owned_ids") is Array:
		return reject_save("Invalid collection save schema.")
	var ids: Array[String] = []
	for id in data["owned_ids"]:
		if not id is String or id.strip_edges().is_empty() or ids.has(id):
			return reject_save("Invalid or duplicate ownership ID.")
		ids.append(id)
	owned_ids = ids
	changed.emit()
	return true

func reject_save(message: String) -> bool:
	writable = false
	last_error = message + " Ownership changes disabled. Recover the save or remove it to start fresh."
	changed.emit()
	return false

func is_owned(id: String) -> bool:
	return owned_ids.has(id)

func get_owned_players() -> Array:
	var result: Array = []
	for p in PlayerDB.players:
		if is_owned(p.id):
			result.append(p.duplicate(true))
	return result

func set_owned(id: String, value: bool) -> bool:
	if not writable:
		return false
	if PlayerDB.get_player(id).is_empty():
		last_error = "Unknown player ID."
		return false
	if is_owned(id) == value:
		last_error = ""
		return true
	var next: Array[String] = owned_ids.duplicate()
	if value:
		next.append(id)
	else:
		next.erase(id)
	return commit(next)

func commit(next: Array[String]) -> bool:
	var file := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	if file == null:
		last_error = "Cannot write collection save."
		return false
	file.store_string(JSON.stringify({"schema_version": 1, "owned_ids": next}, "\t"))
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		last_error = "Cannot finish writing collection save."
		return false
	# Replace the live file only after a successful write to the temporary file.
	var error := DirAccess.rename_absolute(ProjectSettings.globalize_path(TEMP_PATH), ProjectSettings.globalize_path(SAVE_PATH))
	if error != OK:
		last_error = "Cannot replace collection save: " + error_string(error)
		return false
	owned_ids = next.duplicate()
	last_error = ""
	changed.emit()
	return true
