extends Control
signal back_requested
const UI = preload("res://scripts/arena_ui.gd")
const Rules = preload("res://scripts/squad_rules.gd")
const Pitch = preload("res://scripts/squad_pitch.gd")
const NATURAL = Color("72e1b4")
const RELATED = Color("f0c66d")
const MISMATCH = Color("ff9b91")
const CHIP_SIZE = Vector2(124, 57)
var pitch: Control
var formation_buttons: Dictionary = {}
var slot_buttons: Dictionary = {}
var player_choices: Dictionary = {}
var selected_slot := 0
var selected_label: Label
var selected_subtitle: Label
var team_ovr: Label
var chemistry: Label
var roster_count: Label
var status: Label
var search_box: LineEdit
var filter_picker: OptionButton
var picker_scroll: ScrollContainer
var choices: VBoxContainer
var remove_button: Button
var auto_button: Button
var bench: HBoxContainer
var confirmation: ConfirmationDialog

func _ready() -> void:
	theme = UI.theme()
	build()
	refresh()
	SquadStore.changed.connect(refresh)

func build() -> void:
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 20)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	margin.add_child(page)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	page.add_child(header)
	UI.button(header, "‹  HOME", func(): back_requested.emit(), 112)
	var heading := VBoxContainer.new()
	heading.add_theme_constant_override("separation", 0)
	header.add_child(heading)
	UI.title(heading, "SQUAD BUILDER", 36)
	UI.text(heading, ClubStore.get_profile().abbreviation + "  •  Tactics & selection", 14, UI.MUTED)
	UI.spacer(header)
	team_ovr = metric(header, "TEAM OVR", "—", UI.GOLD)
	chemistry = metric(header, "CHEMISTRY", "0 / 55", UI.CYAN)
	roster_count = metric(header, "STARTERS • BENCH", "0/11 • 0/7", UI.INK)

	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 8)
	page.add_child(toolbar)
	for formation in Rules.FORMATIONS:
		var b := UI.button(toolbar, formation, change_formation.bind(formation), 112)
		formation_buttons[formation] = b
	UI.spacer(toolbar)
	auto_button = UI.button(toolbar, "AUTO PICK", func(): confirmation.popup_centered(), 142)
	auto_button.tooltip_text = "Replace this formation with the best available positional fits, then fill the bench."
	confirmation = ConfirmationDialog.new()
	confirmation.title = "Auto pick this formation?"
	confirmation.dialog_text = "Replace this formation's starters and substitutes with a new automatic selection? Other formations are not changed."
	confirmation.ok_button_text = "Auto pick"
	confirmation.confirmed.connect(auto_pick)
	add_child(confirmation)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	page.add_child(body)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.custom_minimum_size.x = 766
	left.add_theme_constant_override("separation", 6)
	body.add_child(left)
	pitch = Pitch.new()
	pitch.custom_minimum_size = Vector2(766, 390)
	pitch.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pitch.clip_contents = true
	left.add_child(pitch)
	pitch.resized.connect(layout_slots)
	for i in range(Rules.STARTERS):
		var b := Button.new()
		b.custom_minimum_size = CHIP_SIZE
		b.size = CHIP_SIZE
		b.add_theme_font_size_override("font_size", 13)
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.pressed.connect(select_slot.bind(i))
		pitch.add_child(b)
		slot_buttons[i] = b
	var bench_header := HBoxContainer.new()
	left.add_child(bench_header)
	UI.text(bench_header, "SUBSTITUTES", 15, UI.MUTED, true)
	UI.spacer(bench_header)
	UI.text(bench_header, "Select a slot  •  choose an owned player", 14, UI.MUTED)
	bench = HBoxContainer.new()
	bench.add_theme_constant_override("separation", 6)
	left.add_child(bench)
	for i in range(Rules.STARTERS, Rules.SLOT_COUNT):
		var b := UI.button(bench, "", select_slot.bind(i))
		b.custom_minimum_size = Vector2(90, 56)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 12)
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		slot_buttons[i] = b
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 444
	panel.add_theme_stylebox_override("panel", UI.box(UI.PANEL, UI.BORDER, 12))
	body.add_child(panel)
	var detail := VBoxContainer.new()
	detail.add_theme_constant_override("separation", 8)
	panel.add_child(detail)
	var slot_header := HBoxContainer.new()
	detail.add_child(slot_header)
	selected_label = UI.title(slot_header, "", 30)
	selected_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	remove_button = UI.button(slot_header, "REMOVE", remove_selected, 100)
	remove_button.custom_minimum_size.y = 44
	selected_subtitle = UI.text(detail, "", 15, UI.MUTED)
	selected_subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var selection_row := HBoxContainer.new()
	detail.add_child(selection_row)
	search_box = LineEdit.new()
	search_box.placeholder_text = "Find owned player"
	search_box.clear_button_enabled = true
	search_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_box.custom_minimum_size.y = 44
	search_box.text_changed.connect(func(_value: String): refresh_choices())
	selection_row.add_child(search_box)
	filter_picker = OptionButton.new()
	filter_picker.custom_minimum_size = Vector2(142, 44)
	for value in ["All owned","Fit only","Unused"]:
		filter_picker.add_item(value)
	filter_picker.item_selected.connect(func(_idx: int): refresh_choices())
	selection_row.add_child(filter_picker)
	UI.text(detail, "PLAYER POOL    •    FIT / OVR", 13, UI.MUTED, true)
	picker_scroll = ScrollContainer.new()
	picker_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picker_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	picker_scroll.scroll_deadzone = 12
	detail.add_child(picker_scroll)
	choices = VBoxContainer.new()
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choices.add_theme_constant_override("separation", 6)
	picker_scroll.add_child(choices)
	UI.text(detail, "Natural +2   Related +1   •   Club / nation / league +1 each", 11, UI.MUTED)
	status = UI.text(page, "Changes are saved on this device.", 15, UI.GOLD)
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

func metric(parent: Node, key: String, value: String, tint: Color) -> Label:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 135
	panel.add_theme_stylebox_override("panel", UI.box(UI.PANEL, UI.BORDER))
	parent.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	panel.add_child(col)
	UI.text(col, key, 12, UI.MUTED, true)
	return UI.title(col, value, 30, tint)

func layout_slots() -> void:
	if pitch == null:
		return
	var formation: Array = Rules.LAYOUTS[SquadStore.active_formation]
	for i in range(Rules.STARTERS):
		if not slot_buttons.has(i):
			continue
		var b: Button = slot_buttons[i]
		var coord := Vector2(formation[i][2], formation[i][3])
		b.size = CHIP_SIZE
		var origin := pitch.size * coord - CHIP_SIZE / 2
		b.position = Vector2(clampf(origin.x, 5, maxf(5, pitch.size.x - CHIP_SIZE.x - 5)), clampf(origin.y, 5, maxf(5, pitch.size.y - CHIP_SIZE.y - 5)))

func refresh() -> void:
	if pitch == null:
		return
	var lineup := SquadStore.get_lineup()
	var table := SquadStore.available_table()
	var stats := SquadStore.get_metrics()
	var formation := SquadStore.active_formation
	team_ovr.text = "—" if stats.starters == 0 else str(stats.ovr)
	chemistry.text = "%d / 55" % stats.chemistry
	chemistry.tooltip_text = "%d%% chemistry — up to 5 per starter; empty or out-of-position slots earn zero." % stats.chemistry_percent
	roster_count.text = "%d/11 • %d/7" % [stats.starters, stats.bench]
	for key in formation_buttons:
		var b: Button = formation_buttons[key]
		b.disabled = not SquadStore.can_edit()
		b.add_theme_stylebox_override("normal", UI.box(Color("214447") if key == formation else UI.PANEL, UI.CYAN if key == formation else UI.BORDER))
		b.add_theme_color_override("font_color", UI.CYAN if key == formation else UI.INK)
	auto_button.disabled = not SquadStore.can_edit()
	for slot in range(Rules.SLOT_COUNT):
		var b: Button = slot_buttons[slot]
		var p: Dictionary = table.get(lineup[slot], {})
		var role := Rules.label_for(formation, slot)
		var tint := UI.MUTED
		var fill := Color("0d2630") if slot < Rules.STARTERS else Color("122336")
		if p.is_empty():
			b.text = "%s\n+ EMPTY" % role
			b.tooltip_text = "Select %s, then choose a player." % role
		else:
			if slot < Rules.STARTERS:
				var value: int = stats.fit[slot]
				tint = [MISMATCH, RELATED, NATURAL][value]
				b.text = "%s · %d  |  %d/5\n%s" % [role, p.ovr, stats.points[slot], p.name]
				b.tooltip_text = "%s · %s · %s · chemistry %d/5" % [p.name,p.position,Rules.fit_name(value),stats.points[slot]]
			else:
				tint = UI.CYAN
				b.text = "%s · %d\n%s" % [p.position,p.ovr,p.name]
				b.tooltip_text = "%s · %s · %s" % [role,p.name,p.position]
		b.add_theme_color_override("font_color", tint if slot != selected_slot else UI.INK)
		b.add_theme_stylebox_override("normal", UI.box(Color("285252") if slot == selected_slot else fill, UI.CYAN if slot == selected_slot else tint, 7))
		b.add_theme_stylebox_override("hover", UI.box(Color("26505a"), UI.CYAN, 7))
	layout_slots()
	var assigned: Dictionary = table.get(lineup[selected_slot], {})
	var desired := Rules.role_for(formation, selected_slot)
	selected_label.text = "SELECT  " + Rules.label_for(formation, selected_slot)
	if assigned.is_empty():
		selected_subtitle.text = "Empty slot • select an owned player"
	else:
		selected_subtitle.text = "%s  ·  %d OVR  ·  %s" % [assigned.name, assigned.ovr, "Substitute" if desired.is_empty() else Rules.fit_name(Rules.fit(assigned.position, desired))]
	remove_button.disabled = assigned.is_empty() or not SquadStore.can_edit()
	status.text = SquadStore.last_error if not SquadStore.last_error.is_empty() else ("Collection unavailable. Restore the player save." if not CollectionStore.writable else "Changes are saved locally • Chemistry: %d%% • Team OVR averages assigned XI only" % stats.chemistry_percent)
	refresh_choices()

func clear_choices() -> void:
	for child in choices.get_children():
		choices.remove_child(child)
		child.queue_free()
	player_choices.clear()

func refresh_choices() -> void:
	if choices == null:
		return
	clear_choices()
	var lineup := SquadStore.get_lineup()
	var desired := Rules.role_for(SquadStore.active_formation, selected_slot)
	var players := CollectionStore.get_owned_players()
	var needle := search_box.text.strip_edges().to_lower()
	var filtered: Array = []
	for p in players:
		if not needle.is_empty() and not (p.name + " " + p.id + " " + p.position).to_lower().contains(needle):
			continue
		if filter_picker.selected == 1 and not desired.is_empty() and Rules.fit(p.position, desired) == 0:
			continue
		if filter_picker.selected == 2 and lineup.has(p.id):
			continue
		filtered.append(p)
	filtered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var af := Rules.fit(a.position, desired)
		var bf := Rules.fit(b.position, desired)
		if af != bf:
			return af > bf
		return a.ovr > b.ovr if a.ovr != b.ovr else a.id < b.id
	)
	for p in filtered:
		var source := lineup.find(p.id)
		var value := Rules.fit(p.position, desired)
		var tag := "Bench eligible" if desired.is_empty() else Rules.fit_name(value)
		var assignment := "Unused" if source == -1 else ("Selected" if source == selected_slot else "In " + Rules.label_for(SquadStore.active_formation, source) + " · swap")
		var b := UI.button(choices, "%d  %s   %s\n%s  •  %s" % [p.ovr,p.position,p.name,tag,assignment], choose_player.bind(p.id))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 57
		b.add_theme_font_size_override("font_size", 14)
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var tint: Color = UI.CYAN if desired.is_empty() else [MISMATCH, RELATED, NATURAL][value]
		b.add_theme_color_override("font_color", tint)
		b.add_theme_stylebox_override("normal", UI.box(Color("203d48") if source == selected_slot else Color("142b3d"), UI.CYAN if source == selected_slot else UI.BORDER, 7))
		b.disabled = not SquadStore.can_edit()
		b.tooltip_text = p.name + " • " + p.club + " • " + p.nation + " • " + p.league
		player_choices[p.id] = b
	if filtered.is_empty():
		var empty := UI.text(choices, "No matching owned players. Change the filter, or add more players in Player Collection.", 15, UI.MUTED)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	picker_scroll.scroll_vertical = 0

func select_slot(slot: int) -> void:
	if slot < 0 or slot >= Rules.SLOT_COUNT:
		return
	selected_slot = slot
	refresh()

func change_formation(formation: String) -> void:
	if not SquadStore.activate(formation):
		status.text = SquadStore.last_error
		return
	selected_slot = 0
	refresh()
	status.text = formation + " loaded • independent lineup"

func choose_player(id: String) -> void:
	var lineup := SquadStore.get_lineup()
	var name_text: String = PlayerDB.get_player(id).get("name", id)
	var source := lineup.find(id)
	if not SquadStore.assign(selected_slot, id):
		status.text = SquadStore.last_error
		return
	refresh()
	status.text = "%s %s • saved" % [name_text,"swapped" if source != -1 and source != selected_slot else "assigned"]

func remove_selected() -> void:
	if SquadStore.assign(selected_slot, ""):
		refresh()
		status.text = "Player removed from lineup, still owned • saved"
	else:
		status.text = SquadStore.last_error

func auto_pick() -> void:
	if SquadStore.auto_fill():
		refresh()
		status.text = "Auto pick complete • saved"
	else:
		status.text = SquadStore.last_error
