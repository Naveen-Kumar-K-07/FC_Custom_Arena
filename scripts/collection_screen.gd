extends Control
signal back_requested
const UI = preload("res://scripts/arena_ui.gd")
const Card = preload("res://scripts/player_card.gd")
const Query = preload("res://scripts/collection_query.gd")
var category := "All"
var position_filter := "All"
var search := ""
var sort_mode := 0
var owned_only := false
var selected_id := ""
var visible_players: Array = []
var cards: Dictionary = {}
var categories: Dictionary = {}
var grid: GridContainer
var summary: Label
var owned_count: Label
var detail: VBoxContainer
var empty: Label
var ownership_button: Button
var status: Label
var scope_button: Button
var search_box: LineEdit
var position_picker: OptionButton
var sort_picker: OptionButton
var scroll: ScrollContainer

func _ready() -> void:
	theme = UI.theme()
	build()
	refresh()

func clear_children(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func build() -> void:
	var background := ColorRect.new()
	background.color = UI.BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 24)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	margin.add_child(page)
	var header := HBoxContainer.new()
	page.add_child(header)
	UI.button(header, "‹  HOME", func(): back_requested.emit(), 128)
	var heading := VBoxContainer.new()
	heading.add_theme_constant_override("separation", 0)
	header.add_child(heading)
	UI.title(heading, "PLAYER COLLECTION", 40)
	owned_count = UI.text(heading, "", 16, UI.MUTED)
	UI.spacer(header)
	scope_button = UI.button(header, "ALL PLAYERS", toggle_scope, 190)
	scope_button.tooltip_text = "Toggle between all catalogue players and your owned players."
	var filters := HBoxContainer.new()
	page.add_child(filters)
	search_box = LineEdit.new()
	search_box.placeholder_text = "Search name, club, nation or ID"
	search_box.clear_button_enabled = true
	search_box.custom_minimum_size = Vector2(300, 48)
	search_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_box.text_changed.connect(set_search)
	filters.add_child(search_box)
	position_picker = make_picker(filters, ["All positions"] + PlayerDB.POSITIONS, 164)
	position_picker.item_selected.connect(func(i: int): set_position_filter("All" if i == 0 else PlayerDB.POSITIONS[i-1]))
	sort_picker = make_picker(filters, Query.SORTS, 202)
	sort_picker.item_selected.connect(set_sort)
	UI.button(filters, "RESET", reset_filters, 110)
	var category_row := HBoxContainer.new()
	page.add_child(category_row)
	for value in ["All"] + PlayerDB.CATEGORIES:
		var b := UI.button(category_row, value.to_upper(), set_category.bind(value))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		categories[value] = b
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 18)
	page.add_child(row)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 784
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	summary = UI.text(left, "", 17, UI.MUTED)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.scroll_deadzone = 12
	left.add_child(scroll)
	grid = GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)
	empty = UI.text(left, "No matching players. Change or reset your filters.", 20, UI.MUTED)
	empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 362
	panel.add_theme_stylebox_override("panel", UI.box(UI.PANEL, UI.BORDER, 12))
	row.add_child(panel)
	var detail_scroll := ScrollContainer.new()
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.scroll_deadzone = 12
	panel.add_child(detail_scroll)
	detail = VBoxContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_theme_constant_override("separation", 6)
	detail_scroll.add_child(detail)
	status = UI.text(page, "", 15, UI.GOLD)
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

func make_picker(parent: Node, values: Array, width_px: int) -> OptionButton:
	var picker := OptionButton.new()
	picker.custom_minimum_size = Vector2(width_px, 48)
	for value in values:
		picker.add_item(value)
	picker.selected = 0
	parent.add_child(picker)
	return picker

func set_search(value: String) -> void:
	search = value
	refresh()
func set_position_filter(value: String) -> void:
	position_filter = value
	refresh()
func set_sort(value: int) -> void:
	sort_mode = value
	refresh()
func set_category(value: String) -> void:
	category = value
	refresh()
func toggle_scope() -> void:
	owned_only = not owned_only
	refresh()

func reset_filters() -> void:
	category = "All"
	position_filter = "All"
	search = ""
	sort_mode = 0
	owned_only = false
	search_box.text = ""
	position_picker.selected = 0
	sort_picker.selected = 0
	refresh()

func refresh() -> void:
	visible_players = Query.select(PlayerDB.players, CollectionStore.owned_ids, category, position_filter, search, owned_only, sort_mode)
	var found := false
	for p in visible_players:
		if p.id == selected_id:
			found = true
			break
	if not found:
		selected_id = "" if visible_players.is_empty() else visible_players[0].id
	owned_count.text = "%d owned  /  %d available  •  Offline collection" % [CollectionStore.get_owned_players().size(), PlayerDB.players.size()]
	scope_button.text = "MY PLAYERS" if owned_only else "ALL PLAYERS"
	scope_button.add_theme_stylebox_override("normal", UI.box(Color("254b50") if owned_only else UI.PANEL, UI.CYAN if owned_only else UI.BORDER))
	for value in categories:
		var b: Button = categories[value]
		var accent: Color = UI.CYAN if value == "All" else Card.ART[value][0]
		b.add_theme_stylebox_override("normal", UI.box(Color("263948") if category == value else UI.PANEL, accent if category == value else UI.BORDER))
		b.add_theme_color_override("font_color", accent if category == value else UI.MUTED)
	summary.text = "%d %s  •  %s" % [visible_players.size(), "player" if visible_players.size() == 1 else "players", "Tap a card to inspect"]
	clear_children(grid)
	cards.clear()
	for p in visible_players:
		var card := Card.new()
		card.configure(p, CollectionStore.is_owned(p.id), p.id == selected_id)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.pressed.connect(select_player.bind(p.id))
		grid.add_child(card)
		cards[p.id] = card
	scroll.scroll_vertical = 0
	empty.visible = visible_players.is_empty()
	scroll.visible = not visible_players.is_empty()
	show_detail()
	status.text = CollectionStore.last_error if not CollectionStore.last_error.is_empty() else "Offline • Add or remove players freely; changes are saved on this device."

func select_player(id: String) -> void:
	if not cards.has(id):
		return
	selected_id = id
	for key in cards:
		cards[key].set_state(CollectionStore.is_owned(key), key == id)
	show_detail()

func show_detail() -> void:
	clear_children(detail)
	ownership_button = null
	var p := PlayerDB.get_player(selected_id)
	if p.is_empty():
		UI.title(detail, "PLAYER DETAILS", 32)
		UI.text(detail, "Select a player to view attributes.", 16, UI.MUTED).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return
	var accent: Color = Card.ART[p.category][0]
	var top := HBoxContainer.new()
	detail.add_child(top)
	UI.title(top, str(int(p.ovr)), 60, accent)
	var head := VBoxContainer.new()
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_theme_constant_override("separation", 0)
	top.add_child(head)
	var name_label := UI.title(head, p.name, 32)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UI.text(head, "%s  /  %s" % [p.position, p.category.to_upper()], 16, accent, true)
	var meta := UI.text(detail, "%s • %s\n%s" % [p.club, p.nation, p.league], 16, UI.MUTED)
	meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var line := HSeparator.new()
	detail.add_child(line)
	UI.text(detail, "PLAYER ATTRIBUTES", 15, UI.MUTED, true)
	for attribute in PlayerDB.ATTRIBUTES:
		var stat := HBoxContainer.new()
		stat.add_theme_constant_override("separation", 8)
		detail.add_child(stat)
		var caption := UI.text(stat, attribute.capitalize(), 16)
		caption.custom_minimum_size.x = 105
		var bar := ProgressBar.new()
		bar.max_value = 150
		bar.value = p.attributes[attribute]
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(85, 10)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.add_theme_stylebox_override("background", UI.box(Color("0b1728"), Color.TRANSPARENT, 4))
		bar.add_theme_stylebox_override("fill", UI.box(accent, Color.TRANSPARENT, 4))
		stat.add_child(bar)
		var number := UI.text(stat, str(int(p.attributes[attribute])), 16, UI.INK, true)
		number.custom_minimum_size.x = 36
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UI.text(detail, "Attribute scale: 0–150", 13, UI.MUTED)
	var is_owned := CollectionStore.is_owned(p.id)
	UI.text(detail, "OWNED" if is_owned else "NOT IN YOUR CLUB", 15, UI.CYAN if is_owned else UI.MUTED, true)
	ownership_button = UI.button(detail, "REMOVE FROM CLUB" if is_owned else "ADD TO CLUB", toggle_selected_owned)
	ownership_button.disabled = not CollectionStore.writable
	ownership_button.add_theme_stylebox_override("normal", UI.box(Color("23394d") if is_owned else Color("1f514f"), UI.BORDER if is_owned else UI.CYAN))

func toggle_selected_owned() -> void:
	var id := selected_id
	if id.is_empty():
		return
	var player := PlayerDB.get_player(id)
	var adding := not CollectionStore.is_owned(id)
	if not CollectionStore.set_owned(id, adding):
		status.text = CollectionStore.last_error
		return
	# Do not rebuild the card grid unnecessarily (preserves scrolling).
	if owned_only and not adding:
		refresh()
	else:
		for key in cards:
			cards[key].set_state(CollectionStore.is_owned(key), key == id)
		owned_count.text = "%d owned  /  %d available  •  Offline collection" % [CollectionStore.get_owned_players().size(), PlayerDB.players.size()]
		show_detail()
	status.text = "%s %s. Saved locally." % [player.name, "added to club" if adding else "removed from club"]
