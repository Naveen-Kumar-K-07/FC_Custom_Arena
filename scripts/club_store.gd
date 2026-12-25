extends Node
## Independent saved club identity: never modifies collection or squad files.
signal changed
const Rules = preload("res://scripts/club_rules.gd")
const SAVE_PATH = "user://club.json"
const TEMP_PATH = "user://club.json.tmp"
var profile: Dictionary = Rules.default_profile()
var writable := true
var last_error := ""

func _ready() -> void:
	load_club()

func get_profile() -> Dictionary:
	return profile.duplicate(true)

func get_kit(slot: String) -> Dictionary:
	if not slot in Rules.KIT_KEYS:
		return {}
	return profile.kits[slot].duplicate(true)

func get_match_style(slot: String) -> Dictionary:
	var kit := get_kit(slot)
	if kit.is_empty():
		return {}
	return {"name":profile.name,"abbreviation":profile.abbreviation,"badge":profile.badge.duplicate(true),"kit":Rules.kit_colors(kit)}

func get_match_materials(slot: String) -> Dictionary:
	var kit := get_kit(slot)
	return {} if kit.is_empty() else Rules.make_match_materials(kit)

func load_club() -> bool:
	writable = true
	last_error = ""
	if not FileAccess.file_exists(SAVE_PATH):
		return commit(Rules.default_profile())
	var file := FileAccess.open(SAVE_PATH,FileAccess.READ)
	if file == null:
		return reject("Cannot read club save.")
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return reject("Invalid club save JSON.")
	var payload: Variant = parser.data
	if not payload is Dictionary or payload.get("schema_version") != 1:
		return reject("Invalid club save version.")
	var error := Rules.validate(payload.get("profile"))
	if not error.is_empty():
		return reject(error)
	profile = Rules.normalize(payload.profile)
	changed.emit()
	return true

func save_club(candidate: Dictionary) -> bool:
	if not writable:
		return fail("Club save is locked. Back up and repair or remove the damaged save, then restart.")
	var error := Rules.validate(candidate)
	if not error.is_empty():
		return fail(error)
	return commit(Rules.normalize(candidate))

func commit(candidate: Dictionary) -> bool:
	var file := FileAccess.open(TEMP_PATH,FileAccess.WRITE)
	if file == null:
		return fail("Cannot write club save.")
	file.store_string(JSON.stringify({"schema_version":1,"profile":candidate},"\t"))
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		return fail("Cannot finish writing club save.")
	var error := DirAccess.rename_absolute(ProjectSettings.globalize_path(TEMP_PATH),ProjectSettings.globalize_path(SAVE_PATH))
	if error != OK:
		return fail("Cannot replace club save: " + error_string(error))
	profile = candidate.duplicate(true)
	last_error = ""
	changed.emit()
	return true

func reject(message: String) -> bool:
	writable = false
	last_error = message + " Club edits cannot be saved. Back up and repair or remove the save."
	changed.emit()
	return false

func fail(message: String) -> bool:
	last_error = message
	return false
