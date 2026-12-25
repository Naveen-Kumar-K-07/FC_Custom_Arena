extends Node
const Rules = preload("res://scripts/club_rules.gd")
const BadgeArt = preload("res://scripts/club_badge_art.gd")
const Menu = preload("res://scenes/main_menu.tscn")
var failures := 0

func check(condition: bool, caption: String) -> void:
	if condition:
		print("PASS: ",caption)
	else:
		failures += 1
		push_error("FAIL: "+caption)

func finish(label: String) -> void:
	print(label, ": ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	get_tree().quit(0 if failures == 0 else 1)

func _ready() -> void:
	var root := OS.get_environment("XDG_DATA_HOME")
	if OS.get_environment("FCA_TEST_MODE") != "1" or root.is_empty() or not OS.get_user_data_dir().begins_with(root+"/"):
		push_error("Run tests/run_phase4_tests.sh with isolated user data.")
		get_tree().quit(1)
		return
	if OS.get_environment("FCA_TEST_RESTART") == "1":
		var restored := ClubStore.get_profile()
		check(restored.name == "Naveen Arena FC" and restored.abbreviation == "NAFC","Fresh process restores club identity")
		check(restored.badge.shape == "Diamond" and restored.badge.symbol == "Bolt" and restored.badge.primary == "#162C53","Fresh process restores badge design")
		check(restored.kits.home.pattern == "Pinstripes" and restored.kits.home.shirt == "#126B91","Fresh process restores home kit")
		check(restored.kits.away.pattern == "Hoops" and restored.kits.away.shorts == "#EFE9C7","Fresh process restores away kit")
		check(restored.kits.goalkeeper.pattern == "Split" and restored.kits.goalkeeper.socks == "#663399","Fresh process restores goalkeeper kit")
		check(CollectionStore.get_owned_players().size() == 11 and SquadStore.get_metrics().starters == 11,"Existing owned pool and starting eleven survive restart")
		finish("Phase 4 restart")
		return
	await run_tests()

func run_tests() -> void:
	var defaults := Rules.default_profile()
	check(Rules.validate(defaults).is_empty(),"Default club schema is valid")
	check(ClubStore.get_profile() == defaults and FileAccess.file_exists(ClubStore.SAVE_PATH),"First launch persists original club profile")
	check(defaults.kits.size() == 3,"Exactly three default independent kit designs")
	check(Rules.valid_hex("#aB01fF") and not Rules.valid_hex("ABCDEF") and not Rules.valid_hex("#12Z456") and not Rules.valid_hex("#AABBCCFF"),"Strict RGB hex validation")
	check(Rules.hex_of(Color("123456")) == "#123456","Color picker RGB normalization")
	check(Rules.valid_abbreviation("FC12") and not Rules.valid_abbreviation("X") and not Rules.valid_abbreviation("ABCDEF") and not Rules.valid_abbreviation("A C") and not Rules.valid_abbreviation("fc"),"Abbreviation validation")
	check(Rules.clean_abbreviation(" ab1 ") == "AB1","Abbreviation case and whitespace normalization")
	check(Rules.valid_name("Arena FC") and not Rules.valid_name("") and not Rules.valid_name("   ") and not Rules.valid_name("Bad\nName") and not Rules.valid_name("A".repeat(33)),"Club name validation")
	var copy := ClubStore.get_profile()
	copy.kits.home.shirt = "#000000"
	check(ClubStore.get_kit("home").shirt == defaults.kits.home.shirt,"Profile getter is a deep copy")
	var kit_copy := ClubStore.get_kit("away")
	kit_copy.shorts = "#000000"
	check(ClubStore.get_kit("away").shorts == defaults.kits.away.shorts,"Kit getter is a deep copy")
	check(ClubStore.get_kit("invalid").is_empty() and ClubStore.get_match_style("invalid").is_empty(),"Unknown kit slot rejected")
	for shape in Rules.SHAPES:
		var points := BadgeArt.outline(shape)
		check(points.size() >= 6 and Geometry2D.triangulate_polygon(points).size() >= 3,shape+" has valid original crest geometry")
		var candidate := defaults.duplicate(true)
		candidate.badge.shape = shape
		check(Rules.validate(candidate).is_empty(),shape+" valid badge option")
	for symbol in Rules.SYMBOLS:
		var candidate := defaults.duplicate(true)
		candidate.badge.symbol = symbol
		check(Rules.validate(candidate).is_empty(),symbol+" valid crest symbol")
	var texture_signatures: Dictionary = {}
	for pattern in Rules.PATTERNS:
		var kit: Dictionary = defaults.kits.home.duplicate(true)
		kit.pattern = pattern
		kit.shirt = "#112233"
		kit.accent = "#FFFFFF"
		var img := Rules.make_shirt_image(kit,48)
		var shirt_count := 0
		var accent_count := 0
		for y in range(48):
			for x in range(48):
				var hex := Rules.hex_of(img.get_pixel(x,y))
				if hex == kit.shirt:
					shirt_count += 1
				elif hex == kit.accent:
					accent_count += 1
		check(img.get_width()==48 and img.get_height()==48 and shirt_count+accent_count==48*48,pattern+" creates a valid procedural shirt texture")
		check((accent_count==0 and shirt_count==48*48) if pattern=="Solid" else (accent_count>0 and shirt_count>0),pattern+" produces expected color coverage")
		texture_signatures[img.get_data().hex_encode().sha256_text()] = true
	check(texture_signatures.size()==Rules.PATTERNS.size(),"Seven patterns produce seven different textures")
	check(Rules.kit_clash_score(defaults.kits.home,defaults.kits.home)==0.0 and Rules.kit_clash_score(defaults.kits.home,defaults.kits.away)>0.25,"Base shirt color similarity calculation")
	var style := ClubStore.get_match_style("home")
	check(style.name==defaults.name and style.kit.shirt==Color(defaults.kits.home.shirt) and style.kit.pattern==defaults.kits.home.pattern,"Future match style returns identity, badge, typed colors and pattern")
	var materials := ClubStore.get_match_materials("away")
	check(materials.size()==5 and materials.shirt is StandardMaterial3D and materials.shirt.albedo_texture!=null,"Future match material API creates shirt texture and four solid materials")
	check(materials.shorts.albedo_color==Color(defaults.kits.away.shorts),"Shorts material matches saved kit color")
	var save_before := FileAccess.get_file_as_string(ClubStore.SAVE_PATH)
	var bad := defaults.duplicate(true)
	bad.badge.shape = "Unknown"
	check(not ClubStore.save_club(bad) and FileAccess.get_file_as_string(ClubStore.SAVE_PATH)==save_before,"Invalid badge does not overwrite saved profile")
	bad = defaults.duplicate(true)
	bad.kits.erase("away")
	check(not ClubStore.save_club(bad),"Missing kit rejected")
	bad = defaults.duplicate(true)
	bad.kits.home.pattern = "Unknown"
	check(not ClubStore.save_club(bad),"Unknown jersey pattern rejected")
	bad = defaults.duplicate(true)
	bad.kits.goalkeeper.socks = "#GGGGGG"
	check(not ClubStore.save_club(bad),"Invalid kit color rejected")
	var collection_before := FileAccess.get_file_as_string(CollectionStore.SAVE_PATH)
	var squads_before := FileAccess.get_file_as_string(SquadStore.SAVE_PATH)
	# UI exercises actual menu entry, editing controls and preview state.
	var menu := Menu.instantiate()
	add_child(menu)
	await get_tree().process_frame
	var nav := find_button(menu,"CUSTOMIZE CLUB")
	check(nav!=null,"Home menu includes club customizer")
	if nav==null:
		finish("Phase 4")
		return
	nav.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	var screen: Control = menu.club_screen
	check(is_instance_valid(screen) and screen.tab_buttons.size()==5,"Editor creates five working tabs")
	check(screen.kit_previews.size()==3 and screen.preview_buttons.size()==3 and screen.badge_preview!=null,"Badge and three kit previews constructed")
	check(screen.editor_scroll.get_global_rect().end.x<=1281 and screen.editor_scroll.get_global_rect().end.y<=721,"Editor panel fits logical viewport")
	check(screen.status.get_global_rect().end.x<=1281 and screen.status.get_global_rect().end.y<=721,"Footer fits logical viewport")
	for slot in Rules.KIT_KEYS:
		var rect: Rect2 = screen.kit_previews[slot].get_global_rect()
		check(rect.position.x>=0 and rect.position.y>=0 and rect.end.x<=1281 and rect.end.y<=721,slot+" preview fits logical viewport")
	check(screen.save_button.disabled and not screen.is_dirty(),"Saved default opens as a clean draft")
	screen.name_input.text = "Naveen Arena FC"
	screen.name_input.text_changed.emit("Naveen Arena FC")
	screen.abbr_input.text = "nafc"
	screen.abbr_input.text_changed.emit("nafc")
	check(screen.preview_name.text=="Naveen Arena FC" and screen.preview_abbr.text=="NAFC","Identity text edits update live preview and normalize abbreviation")
	check(screen.is_dirty() and not screen.save_button.disabled and ClubStore.get_profile()==defaults,"Draft not written before Save")
	screen.abbr_input.text = "!"
	screen.abbr_input.text_changed.emit("!")
	check(screen.save_button.disabled and not screen.validation_error().is_empty(),"Invalid abbreviation prevents saving")
	screen.abbr_input.text = "nafc"
	screen.abbr_input.text_changed.emit("nafc")
	check(not screen.save_button.disabled,"Correcting abbreviation re-enables save")
	screen.tab_buttons.badge.pressed.emit()
	check(screen.active_tab=="badge" and screen.color_rows.size()==3,"Badge tab has three color controls")
	var shape_index := Rules.SHAPES.find("Diamond")
	screen.shape_picker.select(shape_index)
	screen.shape_picker.item_selected.emit(shape_index)
	var symbol_index := Rules.SYMBOLS.find("Bolt")
	screen.symbol_picker.select(symbol_index)
	screen.symbol_picker.item_selected.emit(symbol_index)
	check(screen.draft.badge.shape=="Diamond" and screen.badge_preview.badge.symbol=="Bolt","Crest shape and symbol controls update actual preview")
	screen.color_rows.primary.hex.text = "#162C53"
	screen.color_rows.primary.hex.text_changed.emit("#162C53")
	check(screen.badge_preview.badge.primary=="#162C53","Hex badge color updates preview")
	screen.color_rows.secondary.picker.color = Color("E3AF45")
	screen.color_rows.secondary.picker.color_changed.emit(Color("E3AF45"))
	check(screen.draft.badge.secondary=="#E3AF45" and screen.color_rows.secondary.hex.text=="#E3AF45","Color picker synchronizes hex field")
	screen.preview_buttons.home.pressed.emit()
	check(screen.active_tab=="home" and screen.color_rows.size()==5,"Home preview button opens five-color kit editor")
	var p := Rules.PATTERNS.find("Pinstripes")
	screen.pattern_picker.select(p)
	screen.pattern_picker.item_selected.emit(p)
	screen.color_rows.shirt.hex.text = "#126B91"
	screen.color_rows.shirt.hex.text_changed.emit("#126B91")
	check(screen.kit_previews.home.kit.pattern=="Pinstripes" and screen.kit_previews.home.kit.shirt=="#126B91","Home pattern and shirt preview update")
	check(screen.kit_previews.away.kit==defaults.kits.away and screen.kit_previews.goalkeeper.kit==defaults.kits.goalkeeper,"Home changes leave other kit designs untouched")
	screen.color_rows.accent.hex.text = "#XYZ"
	screen.color_rows.accent.hex.text_changed.emit("#XYZ")
	check(screen.save_button.disabled and screen.invalid_hex.has("home.accent"),"Invalid hex disables saves without changing preview")
	screen.tab_buttons.away.pressed.emit()
	check(screen.save_button.disabled and screen.invalid_hex.has("home.accent"),"Invalid hex persists across tabs until corrected")
	p = Rules.PATTERNS.find("Hoops")
	screen.pattern_picker.select(p)
	screen.pattern_picker.item_selected.emit(p)
	screen.color_rows.shorts.picker.color = Color("EFE9C7")
	screen.color_rows.shorts.picker.color_changed.emit(Color("EFE9C7"))
	check(screen.kit_previews.away.kit.pattern=="Hoops" and screen.kit_previews.away.kit.shorts=="#EFE9C7","Away kit edits update its preview independently")
	screen.tab_buttons.goalkeeper.pressed.emit()
	p = Rules.PATTERNS.find("Split")
	screen.pattern_picker.select(p)
	screen.pattern_picker.item_selected.emit(p)
	screen.color_rows.socks.hex.text="#663399"
	screen.color_rows.socks.hex.text_changed.emit("#663399")
	check(screen.kit_previews.goalkeeper.kit.pattern=="Split" and screen.kit_previews.goalkeeper.kit.socks=="#663399","Goalkeeper kit edits update its preview independently")
	# Trigger and clear a warning using real hex controls.
	screen.color_rows.shirt.hex.text="#126B91"
	screen.color_rows.shirt.hex.text_changed.emit("#126B91")
	check(screen.clash_label.text.contains("HOME / GOALKEEPER"),"Similar kit base colors trigger nonblocking warning")
	screen.color_rows.shirt.hex.text=defaults.kits.goalkeeper.shirt
	screen.color_rows.shirt.hex.text_changed.emit(defaults.kits.goalkeeper.shirt)
	screen.tab_buttons.home.pressed.emit()
	check(screen.color_rows.accent.hex.text=="#XYZ","Invalid text restored when revisiting its tab")
	screen.color_rows.accent.picker.color = Color("F0C76A")
	screen.color_rows.accent.picker.color_changed.emit(Color("F0C76A"))
	check(screen.invalid_hex.is_empty() and not screen.save_button.disabled,"Picker fixes invalid hex and enables save")
	screen.save_button.pressed.emit()
	var finalized := ClubStore.get_profile()
	check(finalized.name=="Naveen Arena FC" and finalized.abbreviation=="NAFC" and not screen.is_dirty(),"Save persists normalized identity and clears dirty state")
	check(finalized.badge.shape=="Diamond" and finalized.badge.symbol=="Bolt" and finalized.badge.primary=="#162C53","Saved customized badge")
	check(finalized.kits.home.pattern=="Pinstripes" and finalized.kits.away.pattern=="Hoops" and finalized.kits.goalkeeper.pattern=="Split","Saved all three independent jersey patterns")
	check(finalized.kits.home.shirt=="#126B91" and finalized.kits.away.shorts=="#EFE9C7" and finalized.kits.goalkeeper.socks=="#663399","Saved independent color fields")
	check(ClubStore.load_club() and ClubStore.get_profile()==finalized,"Saved profile reloads exactly")
	screen.reset_button.pressed.emit()
	check(screen.reset_dialog.visible,"Reset requests confirmation")
	screen.reset_dialog.confirmed.emit()
	screen.reset_dialog.hide()
	check(screen.draft==defaults and ClubStore.get_profile()==finalized and screen.is_dirty(),"Reset only changes draft, not persisted profile")
	screen.request_back()
	check(screen.discard_dialog.visible,"Leaving dirty editor requests discard confirmation")
	screen.discard_dialog.confirmed.emit()
	screen.discard_dialog.hide()
	await get_tree().process_frame
	check(menu.home_club_name.text=="Naveen Arena FC" and menu.home_badge.badge.shape=="Diamond","Home shows saved club and badge, not discarded default draft")
	find_button(menu,"CUSTOMIZE CLUB").pressed.emit()
	await get_tree().process_frame
	screen = menu.club_screen
	check(screen.draft==finalized and screen.save_button.disabled,"Reopening editor loads last saved design")
	screen.request_back()
	await get_tree().process_frame
	check(find_button(menu,"CUSTOMIZE CLUB")!=null,"Clean Home navigation does not require discard")
	find_button(menu,"SQUAD BUILDER").pressed.emit()
	await get_tree().process_frame
	check(find_label(menu,"NAFC  •  Tactics & selection")!=null,"Squad screen integrates saved club abbreviation")
	check(FileAccess.get_file_as_string(CollectionStore.SAVE_PATH)==collection_before and FileAccess.get_file_as_string(SquadStore.SAVE_PATH)==squads_before,"Club edits leave existing collection and squad saves unchanged")
	# Corrupt save recovery and defensive validation.
	var saved_bytes := FileAccess.get_file_as_string(ClubStore.SAVE_PATH)
	var file := FileAccess.open(ClubStore.SAVE_PATH,FileAccess.WRITE)
	file.store_string("broken")
	file.close()
	check(not ClubStore.load_club() and not ClubStore.writable,"Corrupt club save locks edits")
	check(not ClubStore.save_club(defaults) and FileAccess.get_file_as_string(ClubStore.SAVE_PATH)=="broken","Corrupt bytes are not overwritten")
	file = FileAccess.open(ClubStore.SAVE_PATH,FileAccess.WRITE)
	file.store_string(saved_bytes)
	file.close()
	check(ClubStore.load_club() and ClubStore.writable and ClubStore.get_profile()==finalized,"Repaired club save restores fully customized profile")
	finish("Phase 4")

func find_button(node: Node, caption: String) -> Button:
	if node is Button and node.text==caption:
		return node
	for child in node.get_children():
		var result := find_button(child,caption)
		if result!=null:
			return result
	return null

func find_label(node: Node, caption: String) -> Label:
	if node is Label and node.text==caption:
		return node
	for child in node.get_children():
		var result := find_label(child,caption)
		if result!=null:
			return result
	return null
