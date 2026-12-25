extends Node3D
signal back_requested
const UI = preload("res://scripts/arena_ui.gd")
const Rules = preload("res://scripts/stadium_rules.gd")
const Stadium = preload("res://scenes/arena_stadium.tscn")
const CameraRig = preload("res://scripts/stadium_camera.gd")
var stadium: Node3D
var rig: Node3D
var overlay: Control
var header: PanelContainer
var footer: PanelContainer
var cam_picker: OptionButton
var lighting_picker: OptionButton
var quality_picker: OptionButton
var status: Label
var club_label: Label
var home_button: Button

func _ready() -> void:
	stadium = Stadium.instantiate()
	stadium.name = "ArenaStadium"
	add_child(stadium)
	rig = CameraRig.new()
	rig.name = "CameraRig"
	add_child(rig)
	build_overlay()
	refresh_info()

func build_overlay() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "PreviewHUD"
	canvas.layer = 10
	add_child(canvas)
	overlay = Control.new()
	overlay.name = "Overlay"
	overlay.theme = UI.theme()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+edge,16)
	overlay.add_child(margin)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation",8)
	margin.add_child(column)
	header = PanelContainer.new()
	header.add_theme_stylebox_override("panel",UI.box(Color("142535d9"),UI.BORDER,10))
	column.add_child(header)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	header.add_child(row)
	home_button = UI.button(row,"‹ HOME",func(): back_requested.emit(),105)
	var title_col := VBoxContainer.new()
	title_col.add_theme_constant_override("separation",0)
	row.add_child(title_col)
	UI.title(title_col,"STADIUM PREVIEW",29,UI.INK)
	club_label = UI.text(title_col,stadium.club_profile.name,13,UI.CYAN)
	club_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_col.custom_minimum_size.x = 235
	UI.spacer(row)
	cam_picker = picker(row,"CAMERA",Rules.CAMERA_MODES,Rules.CAMERA_MODES.find(rig.mode),set_camera,188)
	lighting_picker = picker(row,"LIGHT",Rules.LIGHT_MODES,Rules.LIGHT_MODES.find(stadium.day_mode),set_light,122)
	quality_picker = picker(row,"GRAPHICS",Rules.QUALITY_MODES,Rules.QUALITY_MODES.find(stadium.quality_mode),set_graphics,142)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)
	footer = PanelContainer.new()
	footer.add_theme_stylebox_override("panel",UI.box(Color("142535d9"),UI.BORDER,10))
	column.add_child(footer)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation",12)
	footer.add_child(bottom)
	UI.text(bottom,"105 × 68 m  •  OFFLINE 3D ARENA",15,UI.INK,true)
	UI.spacer(bottom)
	status = UI.text(bottom,"",14,UI.GOLD)
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

func picker(parent: Node, caption: String, items: Array, selected: int, callback: Callable, width: float) -> OptionButton:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation",2)
	parent.add_child(col)
	UI.text(col,caption,11,UI.MUTED,true)
	var result := OptionButton.new()
	result.custom_minimum_size = Vector2(width,44)
	result.add_theme_font_size_override("font_size",16)
	for value in items:
		result.add_item(value)
	result.select(selected)
	result.item_selected.connect(callback)
	col.add_child(result)
	return result

func set_camera(index: int) -> void:
	if index>=0 and index<Rules.CAMERA_MODES.size():
		rig.set_mode(Rules.CAMERA_MODES[index])
		refresh_info()

func set_light(index: int) -> void:
	if index>=0 and index<Rules.LIGHT_MODES.size():
		stadium.set_lighting(Rules.LIGHT_MODES[index])
		refresh_info()

func set_graphics(index: int) -> void:
	if index>=0 and index<Rules.QUALITY_MODES.size():
		DeviceSettings.set_quality(Rules.QUALITY_MODES[index])
		stadium.set_quality(DeviceSettings.quality)
		refresh_info()

func refresh_info() -> void:
	status.text = "%s  •  %s  •  Preview only; gameplay in Phase 6+" % [rig.mode,stadium.quality_mode]
