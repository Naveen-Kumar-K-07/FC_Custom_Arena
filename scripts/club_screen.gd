extends Control
signal back_requested
const UI = preload("res://scripts/arena_ui.gd")
const Rules = preload("res://scripts/club_rules.gd")
const BadgeArt = preload("res://scripts/club_badge_art.gd")
const KitArt = preload("res://scripts/club_kit_art.gd")
const TABS = ["identity","badge","home","away","goalkeeper"]
const TAB_LABELS = {"identity":"IDENTITY","badge":"BADGE","home":"HOME KIT","away":"AWAY KIT","goalkeeper":"GK KIT"}
const COLOR_LABELS = {"primary":"Base","secondary":"Field","trim":"Trim","shirt":"Shirt","accent":"Pattern","shorts":"Shorts","socks":"Socks"}
var draft: Dictionary
var saved: Dictionary
var active_tab := "identity"
var invalid_hex: Dictionary = {}
var tab_buttons: Dictionary = {}
var preview_buttons: Dictionary = {}
var kit_previews: Dictionary = {}
var color_rows: Dictionary = {}
var editor: VBoxContainer
var editor_scroll: ScrollContainer
var save_button: Button
var reset_button: Button
var status: Label
var preview_name: Label
var preview_abbr: Label
var badge_preview: Control
var clash_label: Label
var name_input: LineEdit
var abbr_input: LineEdit
var shape_picker: OptionButton
var symbol_picker: OptionButton
var pattern_picker: OptionButton
var discard_dialog: ConfirmationDialog
var reset_dialog: ConfirmationDialog

func _ready() -> void:
	theme = UI.theme()
	saved = ClubStore.get_profile()
	draft = saved.duplicate(true)
	build()
	build_editor()
	refresh()

func build() -> void:
	var background := ColorRect.new()
	background.color = UI.BG
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_" + edge,20)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation",8)
	margin.add_child(page)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation",12)
	page.add_child(header)
	UI.button(header,"‹  HOME",request_back,112)
	var heading := VBoxContainer.new()
	heading.add_theme_constant_override("separation",0)
	header.add_child(heading)
	UI.title(heading,"CLUB CUSTOMIZATION",36)
	UI.text(heading,"Club identity & apparel",14,UI.MUTED)
	UI.spacer(header)
	reset_button = UI.button(header,"RESET DEFAULTS",func(): reset_dialog.popup_centered(),175)
	save_button = UI.button(header,"SAVE CLUB",save_profile,148)
	save_button.add_theme_stylebox_override("normal",UI.box(Color("214447"),UI.CYAN))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation",8)
	page.add_child(tabs)
	for key in TABS:
		tab_buttons[key] = UI.button(tabs,TAB_LABELS[key],select_tab.bind(key),124)
	UI.spacer(tabs)
	var live := UI.text(tabs,"LIVE PREVIEW",14,UI.MUTED,true)
	live.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",14)
	page.add_child(body)
	var left := PanelContainer.new()
	left.custom_minimum_size.x = 432
	left.add_theme_stylebox_override("panel",UI.box(UI.PANEL,UI.BORDER,12))
	body.add_child(left)
	editor_scroll = ScrollContainer.new()
	editor_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	editor_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	editor_scroll.scroll_deadzone = 12
	left.add_child(editor_scroll)
	editor = VBoxContainer.new()
	editor.add_theme_constant_override("separation",12)
	editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	editor_scroll.add_child(editor)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.custom_minimum_size.x = 770
	right.add_theme_constant_override("separation",8)
	body.add_child(right)
	var club_card := PanelContainer.new()
	club_card.add_theme_stylebox_override("panel",UI.box(Color("102738"),UI.BORDER,12))
	right.add_child(club_card)
	var club_row := HBoxContainer.new()
	club_row.add_theme_constant_override("separation",14)
	club_card.add_child(club_row)
	badge_preview = BadgeArt.new()
	badge_preview.custom_minimum_size = Vector2(108,114)
	club_row.add_child(badge_preview)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation",2)
	club_row.add_child(info)
	UI.text(info,"CLUB",14,UI.MUTED,true)
	preview_name = UI.title(info,"",38)
	preview_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	preview_abbr = UI.text(info,"",18,UI.GOLD,true)
	var edit_badge := UI.button(club_row,"EDIT BADGE",select_tab.bind("badge"),132)
	edit_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var kit_row := HBoxContainer.new()
	kit_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	kit_row.add_theme_constant_override("separation",8)
	right.add_child(kit_row)
	for key in Rules.KIT_KEYS:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size.x = 230
		card.add_theme_stylebox_override("panel",UI.box(Color("102032"),UI.BORDER,12))
		kit_row.add_child(card)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation",6)
		card.add_child(col)
		var button := UI.button(col,Rules.KIT_LABELS[key],select_tab.bind(key))
		button.custom_minimum_size.y = 42
		preview_buttons[key] = button
		var art := KitArt.new()
		art.custom_minimum_size = Vector2(178,238)
		art.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(art)
		kit_previews[key] = art
	clash_label = UI.text(right,"",13,UI.GOLD)
	clash_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	status = UI.text(page,"",15,UI.GOLD)
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	discard_dialog = ConfirmationDialog.new()
	discard_dialog.title = "Discard unsaved club changes?"
	discard_dialog.dialog_text = "Your last saved badge, club name and kits will be kept."
	discard_dialog.ok_button_text = "Discard"
	discard_dialog.confirmed.connect(func(): back_requested.emit())
	add_child(discard_dialog)
	reset_dialog = ConfirmationDialog.new()
	reset_dialog.title = "Restore defaults?"
	reset_dialog.dialog_text = "Replace the editor draft with the original club name, badge and three kits. Press SAVE CLUB to keep the defaults."
	reset_dialog.ok_button_text = "Restore draft"
	reset_dialog.confirmed.connect(reset_draft)
	add_child(reset_dialog)

func select_tab(key: String) -> void:
	if not key in TABS:
		return
	active_tab = key
	build_editor()
	refresh()

func clear_editor() -> void:
	for child in editor.get_children():
		editor.remove_child(child)
		child.queue_free()
	color_rows.clear()
	name_input = null
	abbr_input = null
	shape_picker = null
	symbol_picker = null
	pattern_picker = null

func build_editor() -> void:
	clear_editor()
	editor_scroll.scroll_vertical = 0
	match active_tab:
		"identity":
			UI.title(editor,"CLUB IDENTITY",32)
			UI.text(editor,"Club name",16,UI.MUTED,true)
			name_input = LineEdit.new()
			name_input.text = draft.name
			name_input.max_length = 32
			name_input.placeholder_text = "Enter club name"
			name_input.custom_minimum_size.y = 48
			name_input.text_changed.connect(func(value: String): draft.name = value; refresh())
			editor.add_child(name_input)
			UI.text(editor,"Abbreviation",16,UI.MUTED,true)
			abbr_input = LineEdit.new()
			abbr_input.text = draft.abbreviation
			abbr_input.max_length = 5
			abbr_input.placeholder_text = "2–5 letters or digits"
			abbr_input.custom_minimum_size.y = 48
			abbr_input.text_changed.connect(func(value: String): draft.abbreviation = value; refresh())
			editor.add_child(abbr_input)
			var hint := UI.text(editor,"The name and abbreviation appear on the main menu and squad screen after saving.",15,UI.MUTED)
			hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		"badge":
			UI.title(editor,"BADGE DESIGN",32)
			shape_picker = option_field("Crest shape",Rules.SHAPES,draft.badge.shape,on_badge_option.bind("shape"))
			symbol_picker = option_field("Symbol",Rules.SYMBOLS,draft.badge.symbol,on_badge_option.bind("symbol"))
			for field in ["primary","secondary","trim"]:
				color_field("badge",field)
		_:
			UI.title(editor,kit_label(active_tab)+" KIT",32)
			pattern_picker = option_field("Jersey pattern",Rules.PATTERNS,draft.kits[active_tab].pattern,on_kit_pattern.bind(active_tab))
			for field in Rules.COLOR_FIELDS:
				color_field(active_tab,field)
	UI.text(editor,"Colors: tap the swatch or enter a 6-digit hex value." if active_tab!="identity" else "Edits remain a draft until saved.",13,UI.MUTED).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func kit_label(key: String) -> String:
	return Rules.KIT_LABELS.get(key,key.to_upper())

func option_field(caption: String, items: Array, current: String, callback: Callable) -> OptionButton:
	UI.text(editor,caption,15,UI.MUTED,true)
	var option := OptionButton.new()
	option.custom_minimum_size.y = 44
	for item in items:
		option.add_item(item)
	option.select(items.find(current))
	option.item_selected.connect(callback)
	editor.add_child(option)
	return option

func on_badge_option(index: int, field: String) -> void:
	var options: Array = Rules.SHAPES if field == "shape" else Rules.SYMBOLS
	if index >= 0 and index < options.size():
		draft.badge[field] = options[index]
		refresh()

func on_kit_pattern(index: int, key: String) -> void:
	if index >= 0 and index < Rules.PATTERNS.size():
		draft.kits[key].pattern = Rules.PATTERNS[index]
		refresh()

func color_dict(key: String) -> Dictionary:
	return draft.badge if key == "badge" else draft.kits[key]

func field_path(key: String, field: String) -> String:
	return key + "." + field

func color_field(key: String, field: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	editor.add_child(row)
	var caption := UI.text(row,COLOR_LABELS[field],16,UI.MUTED,true)
	caption.custom_minimum_size.x = 88
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var picker := ColorPickerButton.new()
	picker.edit_alpha = false
	picker.color = Color(color_dict(key)[field])
	picker.custom_minimum_size = Vector2(95,44)
	picker.color_changed.connect(on_picker_color.bind(key,field))
	row.add_child(picker)
	var hex_input := LineEdit.new()
	hex_input.custom_minimum_size = Vector2(130,44)
	hex_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hex_input.max_length = 7
	hex_input.placeholder_text = "#RRGGBB"
	var path := field_path(key,field)
	hex_input.text = invalid_hex.get(path,color_dict(key)[field])
	if invalid_hex.has(path):
		hex_input.add_theme_color_override("font_color",Color("ff9b91"))
	hex_input.text_changed.connect(on_hex_changed.bind(key,field))
	row.add_child(hex_input)
	color_rows[field] = {"picker":picker,"hex":hex_input}

func on_picker_color(value: Color, key: String, field: String) -> void:
	var hex := Rules.hex_of(value)
	color_dict(key)[field] = hex
	invalid_hex.erase(field_path(key,field))
	if active_tab == key and color_rows.has(field):
		var hex_input: LineEdit = color_rows[field].hex
		hex_input.text = hex
		hex_input.remove_theme_color_override("font_color")
	refresh()

func on_hex_changed(value: String, key: String, field: String) -> void:
	var hex := value.strip_edges()
	var path := field_path(key,field)
	var valid := Rules.valid_hex(hex)
	if valid:
		color_dict(key)[field] = hex.to_upper()
		invalid_hex.erase(path)
	else:
		invalid_hex[path] = value
	if active_tab == key and color_rows.has(field):
		var hex_input: LineEdit = color_rows[field].hex
		if valid:
			hex_input.remove_theme_color_override("font_color")
			var picker: ColorPickerButton = color_rows[field].picker
			picker.color = Color(hex)
		else:
			hex_input.add_theme_color_override("font_color",Color("ff9b91"))
	refresh()

func candidate() -> Dictionary:
	var clean := draft.duplicate(true)
	clean.name = clean.name.strip_edges()
	clean.abbreviation = Rules.clean_abbreviation(clean.abbreviation)
	return clean

func is_dirty() -> bool:
	return not invalid_hex.is_empty() or candidate() != saved

func validation_error() -> String:
	if not invalid_hex.is_empty():
		return "Correct invalid hex color: " + str(invalid_hex.keys()[0]) + " (use #RRGGBB)."
	return Rules.validate(candidate())

func refresh() -> void:
	var clean := candidate()
	var short_name: String = clean.abbreviation if not clean.abbreviation.is_empty() else "—"
	preview_name.text = clean.name if not clean.name.is_empty() else "Unnamed club"
	preview_abbr.text = short_name
	badge_preview.set_design(draft.badge,short_name)
	for key in Rules.KIT_KEYS:
		kit_previews[key].set_design(draft.kits[key],draft.badge,short_name)
		var b: Button = preview_buttons[key]
		b.add_theme_stylebox_override("normal",UI.box(Color("214447") if active_tab==key else UI.PANEL,UI.CYAN if active_tab==key else UI.BORDER))
	for key in TABS:
		var button: Button = tab_buttons[key]
		button.add_theme_stylebox_override("normal",UI.box(Color("214447") if active_tab==key else UI.PANEL,UI.CYAN if active_tab==key else UI.BORDER))
		button.add_theme_color_override("font_color",UI.CYAN if active_tab==key else UI.INK)
	var warnings: Array[String] = []
	for pair in [["home","away"],["home","goalkeeper"],["away","goalkeeper"]]:
		if Rules.kit_clash_score(draft.kits[pair[0]],draft.kits[pair[1]]) < 0.25:
			warnings.append("%s / %s" % [Rules.KIT_LABELS[pair[0]],Rules.KIT_LABELS[pair[1]]])
	clash_label.text = "Similar shirt colors: " + ", ".join(warnings) if not warnings.is_empty() else "Shirt colors are distinct by base-color check."
	var error := validation_error()
	var needs_initial_save := not FileAccess.file_exists(ClubStore.SAVE_PATH)
	save_button.disabled = not ClubStore.writable or not error.is_empty() or (not is_dirty() and not needs_initial_save)
	if not ClubStore.writable:
		status.text = ClubStore.last_error
	elif not error.is_empty():
		status.text = error
	elif needs_initial_save:
		status.text = "Club profile not saved yet. Press Save Club to retry." if ClubStore.last_error.is_empty() else ClubStore.last_error
	elif is_dirty():
		status.text = "Unsaved changes • Save Club to keep your design."
	else:
		status.text = "Club design saved locally."

func save_profile() -> void:
	var error := validation_error()
	if not error.is_empty():
		status.text = error
		return
	if not ClubStore.save_club(candidate()):
		status.text = ClubStore.last_error
		return
	saved = ClubStore.get_profile()
	draft = saved.duplicate(true)
	invalid_hex.clear()
	build_editor()
	refresh()
	status.text = "Club identity and all three kits saved."

func reset_draft() -> void:
	draft = Rules.default_profile()
	invalid_hex.clear()
	build_editor()
	refresh()

func request_back() -> void:
	if is_dirty():
		discard_dialog.popup_centered()
	else:
		back_requested.emit()
