extends Node

const SOURCE = "res://data/players.json"
const OVERRIDE = "user://players.json"
const POSITIONS = ["GK", "CB", "LB", "RB", "LWB", "RWB", "CDM", "CM", "CAM", "LM", "RM", "LW", "RW", "ST"]
const CATEGORIES = ["Legendary", "Icon", "Hero", "Modern"]
const ATTRIBUTES = ["pace", "shooting", "passing", "dribbling", "defending", "physical", "goalkeeping"]
var players: Array = []
var last_error := ""

func _ready() -> void:
	if not reload():
		push_error(last_error)

func reload() -> bool:
	var path = OVERRIDE if FileAccess.file_exists(OVERRIDE) else SOURCE
	var file = FileAccess.open(path, FileAccess.READ)
	if file == null:
		last_error = "Cannot open " + path
		return false
	var parser = JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		last_error = parser.get_error_message()
		return false
	var root = parser.data
	if not root is Dictionary or root.get("schema_version") != 1 or not root.get("players") is Array:
		last_error = "Invalid database schema"
		return false
	var seen := {}
	var candidate: Array = root["players"]
	if candidate.is_empty():
		last_error = "Empty player database"
		return false
	for p in candidate:
		if not valid_player(p) or seen.has(p["id"]):
			last_error = "Invalid or duplicate player record"
			return false
		seen[p["id"]] = true
	players = candidate
	last_error = ""
	return true

func valid_player(p: Variant) -> bool:
	if not p is Dictionary:
		return false
	for key in ["id", "name", "nation", "club", "league"]:
		if not p.get(key) is String or p[key].strip_edges().is_empty():
			return false
	if not p.get("category") in CATEGORIES or not p.get("position") in POSITIONS:
		return false
	if not valid_number(p.get("ovr"), 120, 130):
		return false
	if not p.get("attributes") is Dictionary:
		return false
	for key in ATTRIBUTES:
		if not valid_number(p["attributes"].get(key), 0, 150):
			return false
	return true

func valid_number(v: Variant, low: int, high: int) -> bool:
	return (v is int or v is float) and v >= low and v <= high and v == floor(v)

func get_player(id: String) -> Dictionary:
	for p in players:
		if p["id"] == id:
			return p.duplicate(true)
	return {}

func filter_players(category: String = "All", position: String = "All") -> Array:
	var result: Array = []
	for p in players:
		if (category == "All" or p["category"] == category) and (position == "All" or p["position"] == position):
			result.append(p.duplicate(true))
	return result
