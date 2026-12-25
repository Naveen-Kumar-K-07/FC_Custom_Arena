extends Node
## Persistent per-formation lineups; references the owned collection by stable ID.
signal changed
const Rules = preload("res://scripts/squad_rules.gd")
const SAVE_PATH = "user://squads.json"
const TEMP_PATH = "user://squads.json.tmp"
var active_formation := "4-3-3"
var lineups: Dictionary = {}
var writable := true
var last_error := ""

func _ready() -> void:
	load_squads()
	CollectionStore.changed.connect(on_collection_changed)
	on_collection_changed()

func can_edit() -> bool:
	return writable and CollectionStore.writable and not PlayerDB.players.is_empty()

func available_table() -> Dictionary:
	return Rules.index_players(CollectionStore.get_owned_players())

func get_lineup(formation: String = "") -> Array[String]:
	var key := active_formation if formation.is_empty() else formation
	var result := Rules.empty_lineup()
	var raw: Array = lineups.get(key, result)
	var available := available_table()
	# Retain unavailable-but-owned IDs in the saved data, but hide them in the XI.
	for slot in range(Rules.SLOT_COUNT):
		if available.has(raw[slot]):
			result[slot] = raw[slot]
	return result

func get_metrics() -> Dictionary:
	return Rules.metrics(active_formation, get_lineup(), available_table())

func reject_save(message: String) -> bool:
	writable = false
	last_error = message + " Squad edits disabled. Back up and repair or remove the save."
	changed.emit()
	return false

func validate_lineup(raw: Variant) -> bool:
	if not raw is Array or raw.size() != Rules.SLOT_COUNT:
		return false
	var seen: Dictionary = {}
	for id in raw:
		if not id is String or (not id.is_empty() and (id.strip_edges().is_empty() or seen.has(id))):
			return false
		if not id.is_empty():
			seen[id] = true
	return true

func load_squads() -> bool:
	writable = true
	last_error = ""
	if not FileAccess.file_exists(SAVE_PATH):
		if not can_edit():
			lineups = {}
			last_error = "Load a valid catalogue and collection before creating a squad."
			changed.emit()
			return false
		return commit("4-3-3", {"4-3-3": Rules.auto_pick("4-3-3", CollectionStore.get_owned_players())})
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return reject_save("Cannot read squad save.")
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return reject_save("Invalid squad JSON.")
	var data: Variant = parser.data
	if not data is Dictionary or data.get("schema_version") != 1 or not data.get("lineups") is Dictionary or not data.get("active_formation") in Rules.FORMATIONS:
		return reject_save("Invalid squad save schema.")
	var candidate: Dictionary = data.lineups
	if not candidate.has(data.active_formation):
		return reject_save("Active formation is missing.")
	for key in candidate:
		if not key in Rules.FORMATIONS or not validate_lineup(candidate[key]):
			return reject_save("Invalid formation lineup or duplicate ID.")
	active_formation = data.active_formation
	lineups = candidate.duplicate(true)
	changed.emit()
	return true

func activate(formation: String) -> bool:
	if not can_edit() or not formation in Rules.FORMATIONS:
		return fail("Cannot select that formation.")
	if active_formation == formation and lineups.has(formation):
		last_error = ""
		return true
	var next := lineups.duplicate(true)
	if not next.has(formation):
		next[formation] = Rules.auto_pick(formation, CollectionStore.get_owned_players())
	return commit(formation, next)

func assign(slot: int, player_id: String) -> bool:
	if not can_edit() or slot < 0 or slot >= Rules.SLOT_COUNT:
		return fail("Cannot edit this slot.")
	if not player_id.is_empty() and not available_table().has(player_id):
		return fail("Player must be available and owned.")
	var next := lineups.duplicate(true)
	var raw: Array = next.get(active_formation, Rules.empty_lineup())
	var prior: String = raw[slot]
	if prior == player_id:
		last_error = ""
		return true
	# Selecting a player already in the same starting XI/bench swaps the two slots.
	if not player_id.is_empty():
		var source := raw.find(player_id)
		if source != -1 and source != slot:
			raw[source] = prior
	raw[slot] = player_id
	next[active_formation] = raw
	return commit(active_formation, next)

func auto_fill() -> bool:
	if not can_edit():
		return fail("Cannot auto-pick while saves are locked.")
	var next := lineups.duplicate(true)
	next[active_formation] = Rules.auto_pick(active_formation, CollectionStore.get_owned_players())
	return commit(active_formation, next)

func on_collection_changed() -> void:
	if not CollectionStore.writable or not writable:
		changed.emit()
		return
	var next := lineups.duplicate(true)
	var dirty := false
	for key in next:
		for slot in range(Rules.SLOT_COUNT):
			var id: String = next[key][slot]
			if not id.is_empty() and not CollectionStore.is_owned(id):
				next[key][slot] = ""
				dirty = true
	if dirty:
		commit(active_formation, next)
	else:
		changed.emit()

func fail(message: String) -> bool:
	last_error = message
	return false

func commit(formation: String, candidate: Dictionary) -> bool:
	var file := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	if file == null:
		return fail("Cannot write squad save.")
	file.store_string(JSON.stringify({"schema_version":1,"active_formation":formation,"lineups":candidate}, "\t"))
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		return fail("Cannot finish writing squad save.")
	var error := DirAccess.rename_absolute(ProjectSettings.globalize_path(TEMP_PATH), ProjectSettings.globalize_path(SAVE_PATH))
	if error != OK:
		return fail("Cannot replace squad save: " + error_string(error))
	lineups = candidate.duplicate(true)
	active_formation = formation
	last_error = ""
	changed.emit()
	return true
