extends Node
## Local graphics and frame-rate preferences; never changes simulation ticks.
const SAVE_PATH := "user://device_settings.cfg"
const QUALITY_MODES := ["Eco", "Standard"]
const FRAME_TARGETS := [30, 60]
var quality: String = "Standard"
var frame_target: int = 60
var show_fps: bool = false
var last_error: String = ""

func _ready() -> void:
	reload()

func reload() -> void:
	quality = "Eco" if OS.has_feature("mobile") else "Standard"
	frame_target = 60
	show_fps = false
	last_error = ""
	var cfg := ConfigFile.new()
	var result := cfg.load(SAVE_PATH)
	if result == OK:
		var q: Variant = cfg.get_value("graphics", "quality", quality)
		var f: Variant = cfg.get_value("graphics", "frame_target", frame_target)
		var show: Variant = cfg.get_value("graphics", "show_fps", false)
		if q is String and q in QUALITY_MODES:
			quality = q
		if f is int and f in FRAME_TARGETS:
			frame_target = f
		if show is bool:
			show_fps = show
	elif result != ERR_FILE_NOT_FOUND:
		last_error = "Graphics settings could not be read; using defaults."
	Engine.max_fps = frame_target

func save() -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("graphics", "quality", quality)
	cfg.set_value("graphics", "frame_target", frame_target)
	cfg.set_value("graphics", "show_fps", show_fps)
	var result := cfg.save(SAVE_PATH)
	last_error = "" if result == OK else "Settings could not be saved; changes apply for this session."
	return result == OK

func set_quality(mode: String) -> bool:
	if not mode in QUALITY_MODES:
		return false
	quality = mode
	return save()

func set_frame_target(target: int) -> bool:
	if not target in FRAME_TARGETS:
		return false
	frame_target = target
	Engine.max_fps = target
	return save()

func set_show_fps(enabled: bool) -> bool:
	show_fps = enabled
	return save()
