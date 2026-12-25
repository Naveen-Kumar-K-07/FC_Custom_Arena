extends Control

const NAVY = Color("091526")
const PANEL = Color("14283e")
const CYAN = Color("49e3df")
const GOLD = Color("f3c66c")
var content: VBoxContainer
var status: Label
const CollectionScene = preload("res://scenes/player_collection.tscn")
var collection_screen: Control
const SquadScene = preload("res://scenes/squad_builder.tscn")
var squad_screen: Control
const ClubScene = preload("res://scenes/club_customizer.tscn")
const BadgeArt = preload("res://scripts/club_badge_art.gd")
var club_screen: Control
var home_club_name: Label
var home_badge: Control
const StadiumScene = preload("res://scenes/stadium_preview.tscn")
var stadium_screen: Node3D
const MatchScene = preload("res://scenes/full_match.tscn")
const PracticeScene = preload("res://scenes/training_match.tscn")
var match_screen: Node3D
const LanLobbyScene=preload("res://scenes/lan_lobby.tscn")
var lan_lobby: Control
var active_page := "home"

func _ready() -> void:
	show_home()

func style(color: Color) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(14)
	s.content_margin_left = 20
	s.content_margin_right = 20
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	return s

func label(parent: Node, value: String, size: int, color: Color = Color.WHITE) -> Label:
	var l = Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

func button(parent: Node, value: String, action: Callable) -> Button:
	var b = Button.new()
	b.text = value
	b.custom_minimum_size = Vector2(0, 53)
	b.add_theme_font_size_override("font_size", 23)
	b.add_theme_stylebox_override("normal", style(PANEL))
	b.add_theme_stylebox_override("hover", style(Color("24516a")))
	b.add_theme_stylebox_override("pressed", style(Color("28666e")))
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func reset_screen() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var bg = ColorRect.new()
	bg.color = NAVY
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var margin = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 28)
	add_child(margin)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	margin.add_child(content)

func show_home() -> void:
	active_page="home"
	reset_screen()
	label(content, "FC / CUSTOM ARENA", 42, CYAN)
	label(content, "BUILD YOUR LEGACY   •   OFFLINE EDITION", 19, GOLD)
	var row = HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 20)
	content.add_child(row)
	var left = VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	var club_row := HBoxContainer.new()
	left.add_child(club_row)
	home_badge = BadgeArt.new()
	home_badge.custom_minimum_size = Vector2(88, 92)
	var profile := ClubStore.get_profile()
	home_badge.set_design(profile.badge, profile.abbreviation)
	club_row.add_child(home_badge)
	var club_info := VBoxContainer.new()
	club_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	club_info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	club_row.add_child(club_info)
	home_club_name = label(club_info, profile.name, 30, CYAN)
	home_club_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label(club_info, profile.abbreviation, 18, GOLD)
	label(left, "40 original players • Ratings 120–130", 22, CYAN).text = "%d original players • Ratings 120–130" % PlayerDB.players.size()
	var pitch = TextureRect.new()
	pitch.texture = preload("res://assets/pitch.svg")
	pitch.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pitch.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pitch.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(pitch)
	var nav = VBoxContainer.new()
	nav.custom_minimum_size.x = 430
	nav.add_theme_constant_override("separation", 8)
	row.add_child(nav)
	button(nav, "PLAYER COLLECTION", show_collection)
	button(nav, "SQUAD BUILDER", show_squad)
	button(nav, "CUSTOMIZE CLUB", show_club)
	button(nav, "STADIUM PREVIEW", show_stadium)
	button(nav, "PLAY MATCH", show_match)
	button(nav, "PRACTICE MATCH", func(): show_match(true))
	button(nav, "LOCAL MULTIPLAYER", show_lan)
	button(nav, "SETTINGS / DATABASE", show_settings)
	status = label(content, "OFFLINE EDITION  |  v1.0.0" if PlayerDB.last_error.is_empty() else PlayerDB.last_error, 18, GOLD)

func pending(feature: String, phase: int) -> void:
	status.text = "%s is planned for phase %d; not implemented yet." % [feature, phase]

func show_collection() -> void:
	active_page="collection"
	for child in get_children():
		remove_child(child)
		child.queue_free()
	collection_screen = CollectionScene.instantiate()
	collection_screen.back_requested.connect(show_home)
	add_child(collection_screen)

func show_squad() -> void:
	active_page="squad"
	for child in get_children():
		remove_child(child)
		child.queue_free()
	squad_screen = SquadScene.instantiate()
	squad_screen.back_requested.connect(show_home)
	add_child(squad_screen)

func show_club() -> void:
	active_page="club"
	for child in get_children():
		remove_child(child)
		child.queue_free()
	club_screen = ClubScene.instantiate()
	club_screen.back_requested.connect(show_home)
	add_child(club_screen)

func show_stadium() -> void:
	active_page="stadium"
	for child in get_children():
		remove_child(child)
		child.queue_free()
	stadium_screen = StadiumScene.instantiate()
	stadium_screen.back_requested.connect(show_home)
	add_child(stadium_screen)

func show_match(practice: bool = false) -> void:
	active_page="match"
	for child in get_children():
		remove_child(child)
		child.queue_free()
	match_screen = PracticeScene.instantiate() if practice else MatchScene.instantiate()
	match_screen.back_requested.connect(show_home)
	add_child(match_screen)

func show_lan() -> void:
	active_page="lan"
	for child in get_children():
		remove_child(child)
		child.queue_free()
	lan_lobby=LanLobbyScene.instantiate()
	lan_lobby.back_requested.connect(show_home)
	add_child(lan_lobby)

func show_settings() -> void:
	active_page="settings"
	reset_screen()
	button(content, "BACK", show_home)
	label(content, "GAME SETTINGS", 34, CYAN)
	build_device_options()
	label(content, "Offline player records: %d" % PlayerDB.players.size(), 24)
	label(content, "Owned players: %d • user://collection.json" % CollectionStore.get_owned_players().size(), 22)
	label(content, "Saved squads: user://squads.json", 22)
	label(content, "Club identity: user://club.json", 22)
	label(content, "Override: user://players.json", 22)
	status = label(content, PlayerDB.last_error if not PlayerDB.last_error.is_empty() else (CollectionStore.last_error if not CollectionStore.last_error.is_empty() else "Ready"), 18, GOLD)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button(content, "RELOAD DATABASE", reload_database)

func reload_database() -> void:
	if PlayerDB.reload():
		show_settings()
		status.text = "Reloaded successfully."
	else:
		status.text = PlayerDB.last_error

func build_device_options() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	content.add_child(row)
	label(row, "Graphics", 20, CYAN)
	var quality := OptionButton.new()
	quality.custom_minimum_size = Vector2(190, 48)
	quality.add_theme_font_size_override("font_size", 20)
	for mode in DeviceSettings.QUALITY_MODES:
		quality.add_item(mode)
	quality.select(DeviceSettings.QUALITY_MODES.find(DeviceSettings.quality))
	quality.item_selected.connect(func(i): 
		DeviceSettings.set_quality(DeviceSettings.QUALITY_MODES[i])
		status.text = "Graphics saved." if DeviceSettings.last_error.is_empty() else DeviceSettings.last_error)
	row.add_child(quality)
	label(row, "Frame target", 20, CYAN)
	var fps := OptionButton.new()
	fps.custom_minimum_size = Vector2(150, 48)
	fps.add_theme_font_size_override("font_size", 20)
	for target in DeviceSettings.FRAME_TARGETS:
		fps.add_item("%d FPS" % target)
	fps.select(DeviceSettings.FRAME_TARGETS.find(DeviceSettings.frame_target))
	fps.item_selected.connect(func(i):
		DeviceSettings.set_frame_target(DeviceSettings.FRAME_TARGETS[i])
		status.text = "Frame target saved." if DeviceSettings.last_error.is_empty() else DeviceSettings.last_error)
	row.add_child(fps)
	var display := CheckButton.new()
	display.text = "FPS display"
	display.add_theme_font_size_override("font_size", 20)
	display.button_pressed = DeviceSettings.show_fps
	display.toggled.connect(func(enabled):
		DeviceSettings.set_show_fps(enabled)
		status.text = "FPS display saved." if DeviceSettings.last_error.is_empty() else DeviceSettings.last_error)
	row.add_child(display)
	label(content, "Eco reduces graphics detail. Frame target does not alter match physics.", 16, GOLD)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		handle_android_back.call_deferred()

func handle_android_back() -> void:
	match active_page:
		"club":
			if is_instance_valid(club_screen):
				club_screen.request_back()
		"lan":
			if is_instance_valid(lan_lobby):
				if LanSession.state != LanSession.IDLE:
					LanSession.close("You left the local session.")
				else:
					lan_lobby.leave_lobby()
		"home":
			get_tree().quit()
		_:
			show_home()
