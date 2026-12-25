extends RefCounted
## Offline club schema, original designs and procedural kit pattern sampling.
const KIT_KEYS = ["home", "away", "goalkeeper"]
const KIT_LABELS = {"home":"HOME", "away":"AWAY", "goalkeeper":"GOALKEEPER"}
const COLOR_FIELDS = ["shirt", "accent", "trim", "shorts", "socks"]
const SHAPES = ["Shield", "Round", "Diamond", "Hexagon"]
const SYMBOLS = ["Peak", "Bolt", "Orbit", "Crown", "Monogram"]
const PATTERNS = ["Solid", "Center stripe", "Hoops", "Sash", "Split", "Chevron", "Pinstripes"]
const HEX_DIGITS = "0123456789abcdefABCDEF"

static func default_profile() -> Dictionary:
	return {
		"name":"Custom Arena FC", "abbreviation":"CAF",
		"badge":{"shape":"Shield","symbol":"Peak","primary":"#0D2037","secondary":"#168B92","trim":"#F0C76A"},
		"kits":{
			"home":{"pattern":"Center stripe","shirt":"#0D2037","accent":"#168B92","trim":"#F0C76A","shorts":"#0D2037","socks":"#168B92"},
			"away":{"pattern":"Sash","shirt":"#E9EFF5","accent":"#375FCB","trim":"#0D2037","shorts":"#E9EFF5","socks":"#375FCB"},
			"goalkeeper":{"pattern":"Chevron","shirt":"#39844F","accent":"#17222F","trim":"#F0C76A","shorts":"#17222F","socks":"#39844F"}
		}
	}

static func valid_hex(value: Variant) -> bool:
	if not value is String or value.length() != 7 or not value.begins_with("#"):
		return false
	for i in range(1, 7):
		if not HEX_DIGITS.contains(value.substr(i,1)):
			return false
	return true

static func hex_of(color: Color) -> String:
	return "#" + color.to_html(false).to_upper()

static func clean_abbreviation(value: String) -> String:
	return value.strip_edges().to_upper()

static func valid_abbreviation(value: Variant) -> bool:
	if not value is String or value.length() < 2 or value.length() > 5:
		return false
	for i in range(value.length()):
		if not "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789".contains(value.substr(i,1)):
			return false
	return true

static func valid_name(value: Variant) -> bool:
	if not value is String or value.length() > 32 or value.strip_edges().is_empty() or value != value.strip_edges():
		return false
	for i in range(value.length()):
		var point: int = value.unicode_at(i)
		if point < 32 or point == 127:
			return false
	return true

static func valid_badge(value: Variant) -> bool:
	if not value is Dictionary or not value.get("shape") in SHAPES or not value.get("symbol") in SYMBOLS:
		return false
	for field in ["primary","secondary","trim"]:
		if not valid_hex(value.get(field)):
			return false
	return true

static func valid_kit(value: Variant) -> bool:
	if not value is Dictionary or not value.get("pattern") in PATTERNS:
		return false
	for field in COLOR_FIELDS:
		if not valid_hex(value.get(field)):
			return false
	return true

static func validate(value: Variant) -> String:
	if not value is Dictionary:
		return "Invalid club profile."
	if not valid_name(value.get("name")):
		return "Club name must contain 1–32 printable characters."
	if not valid_abbreviation(value.get("abbreviation")):
		return "Abbreviation must contain 2–5 letters or digits."
	if not valid_badge(value.get("badge")):
		return "Invalid badge shape, symbol or color."
	if not value.get("kits") is Dictionary:
		return "Kit definitions are missing."
	for key in KIT_KEYS:
		if not valid_kit(value.kits.get(key)):
			return "Invalid %s kit design." % key
	return ""

static func normalize(value: Dictionary) -> Dictionary:
	# Only normalize fields after validation. Retain a clean versioned schema.
	var result := {"name":value.name, "abbreviation":value.abbreviation, "badge":{}, "kits":{}}
	result.badge = {"shape":value.badge.shape, "symbol":value.badge.symbol}
	for key in ["primary","secondary","trim"]:
		result.badge[key] = value.badge[key].to_upper()
	for slot in KIT_KEYS:
		result.kits[slot] = {"pattern":value.kits[slot].pattern}
		for key in COLOR_FIELDS:
			result.kits[slot][key] = value.kits[slot][key].to_upper()
	return result

static func kit_colors(kit: Dictionary) -> Dictionary:
	var result := {"pattern":kit.pattern}
	for field in COLOR_FIELDS:
		result[field] = Color(kit[field])
	return result

static func is_accent(pattern: String, u: float, v: float) -> bool:
	match pattern:
		"Center stripe":
			return absf(u - 0.5) < 0.135
		"Hoops":
			return fposmod(v + 0.04, 0.28) < 0.105
		"Sash":
			return absf(u - (0.13 + 0.74 * v)) < 0.125
		"Split":
			return u >= 0.5
		"Chevron":
			return absf(v - (0.21 + absf(u - 0.5) * 0.75)) < 0.09
		"Pinstripes":
			return fposmod(u + 0.02, 0.19) < 0.027
	return false

static func make_shirt_image(kit: Dictionary, side: int = 96) -> Image:
	var image := Image.create(side,side,false,Image.FORMAT_RGBA8)
	var shirt := Color(kit.shirt)
	var accent := Color(kit.accent)
	for y in range(side):
		for x in range(side):
			var u := (float(x) + 0.5) / side
			var v := (float(y) + 0.5) / side
			image.set_pixel(x,y,accent if is_accent(kit.pattern,u,v) else shirt)
	return image

static func readable_on(color: Color) -> Color:
	return Color("10202d") if color.get_luminance() > 0.45 else Color("f4f7f8")

static func kit_clash_score(first: Dictionary, second: Dictionary) -> float:
	# Simple color-distance flag; not a guarantee of accessibility or match visibility.
	var a := Color(first.shirt)
	var b := Color(second.shirt)
	return Vector3(a.r,a.g,a.b).distance_to(Vector3(b.r,b.g,b.b))

static func make_match_materials(kit: Dictionary) -> Dictionary:
	## Optional native material resources for a future UV-mapped footballer mesh.
	var shirt_material := StandardMaterial3D.new()
	shirt_material.albedo_texture = ImageTexture.create_from_image(make_shirt_image(kit,128))
	shirt_material.roughness = 0.88
	var result := {"shirt":shirt_material}
	for key in ["accent","trim","shorts","socks"]:
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(kit[key])
		material.roughness = 0.88
		result[key] = material
	return result
