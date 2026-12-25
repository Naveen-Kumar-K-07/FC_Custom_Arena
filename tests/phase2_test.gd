extends Node
const Query = preload("res://scripts/collection_query.gd")
const MenuScene = preload("res://scenes/main_menu.tscn")
var failures := 0

func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)

func _ready() -> void:
	if OS.get_environment("FCA_TEST_MODE") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty() or not OS.get_user_data_dir().begins_with(OS.get_environment("XDG_DATA_HOME") + "/"):
		push_error("Run tests/run_phase2_tests.sh to isolate user data.")
		get_tree().quit(1)
		return
	if OS.get_environment("FCA_TEST_RESTART") == "1":
		check(CollectionStore.get_owned_players().size() == 12, "Fresh Godot process restores twelve owned players")
		check(CollectionStore.is_owned("FCA040"), "Fresh Godot process sees saved acquisition")
		print("Restart tests: ", "PASS" if failures == 0 else "FAIL")
		get_tree().quit(0 if failures == 0 else 1)
		return
	await run_tests()

func run_tests() -> void:
	check(PlayerDB.players.size() == 40, "Original 40-player JSON loads in Godot")
	check(CollectionStore.get_owned_players().size() == 11, "First launch grants an eleven-player starter pool")
	var positions: Dictionary = {}
	for p in CollectionStore.get_owned_players():
		positions[p.position] = positions.get(p.position, 0) + 1
	check(positions == {"GK":1,"LB":1,"CB":2,"RB":1,"CDM":1,"CM":2,"LW":1,"ST":1,"RW":1}, "Starter positions fit 4-3-3")
	check(FileAccess.file_exists(CollectionStore.SAVE_PATH), "Starter collection is persisted")
	var initial_ids: Array[String] = CollectionStore.owned_ids.duplicate()
	var all := Query.select(PlayerDB.players, initial_ids, "All", "All", "", false, 0)
	check(all.size() == 40 and all[0].ovr == 130 and all[-1].ovr == 120, "Descending OVR sort")
	all = Query.select(PlayerDB.players, initial_ids, "All", "All", "", false, 1)
	check(all[0].ovr == 120 and all[-1].ovr == 130, "Ascending OVR sort")
	for category in PlayerDB.CATEGORIES:
		var filtered := Query.select(PlayerDB.players, initial_ids, category, "All", "", false, 0)
		check(filtered.size() == 10, "%s category filter" % category)
	var st := Query.select(PlayerDB.players, initial_ids, "All", "ST", "", false, 2)
	check(st.size() == 3 and st.all(func(p): return p.position == "ST"), "Position filter")
	var combination := Query.select(PlayerDB.players, initial_ids, "Hero", "ST", "solven", false, 2)
	check(combination.size() == 1 and combination[0].id == "FCA021", "Combined category, position and case-insensitive search")
	check(Query.select(PlayerDB.players, initial_ids, "All", "All", "  FCA001 ", false, 2).size() == 1, "Trimmed ID search")
	check(Query.select(PlayerDB.players, initial_ids, "All", "All", "Harbor FC", false, 0).size() == 8, "Club search")
	check(Query.select(PlayerDB.players, initial_ids, "All", "All", "Aster", false, 0).size() == 10, "Nation search")
	check(Query.select(PlayerDB.players, initial_ids, "All", "All", "Arena Premier", false, 0).size() == 20, "League search")
	var names := Query.select(PlayerDB.players, initial_ids, "All", "All", "", false, 2)
	check(names[0].name.begins_with("Aren") and names[-1].name.begins_with("Tavi"), "Alphabetical sorting")
	var roles := Query.select(PlayerDB.players, initial_ids, "All", "All", "", false, 3)
	check(roles[0].position == "CAM" and roles[-1].position == "ST", "Position sorting")
	check(Query.select(PlayerDB.players, initial_ids, "All", "All", "", true, 0).size() == 11, "Owned-only filter")
	check(Query.select(PlayerDB.players, initial_ids, "All", "All", "no player", false, 0).is_empty(), "No-result search")
	# Interactive screen: invoke the actual button signals and callbacks.
	var menu := MenuScene.instantiate()
	add_child(menu)
	await get_tree().process_frame
	var nav := find_button(menu, "PLAYER COLLECTION")
	check(nav != null, "Home menu has player collection entry")
	if nav == null:
		get_tree().quit(1)
		return
	nav.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	var screen: Control = menu.collection_screen
	check(is_instance_valid(screen) and screen.cards.size() == 40, "Opening collection instantiates forty actual cards")
	check(screen.grid.get_global_rect().end.x <= screen.get_global_rect().end.x + 1, "Card grid lies within menu canvas")
	check(screen.detail.get_global_rect().end.x <= 1281, "Details column fits 1280-wide canvas")
	check(screen.detail.get_global_rect().end.y <= 721, "Details panel fits 720-high canvas")
	check(screen.ownership_button.get_global_rect().end.y <= 721, "Ownership action visible within base viewport")
	check(screen.ownership_button != null and screen.detail.get_child_count() >= 14, "Details show attributes and ownership action")
	screen.categories["Hero"].pressed.emit()
	screen.position_picker.select(PlayerDB.POSITIONS.find("ST") + 1)
	screen.position_picker.item_selected.emit(PlayerDB.POSITIONS.find("ST") + 1)
	screen.search_box.text = "Solven"
	screen.search_box.text_changed.emit("Solven")
	check(screen.cards.size() == 1 and screen.selected_id == "FCA021", "UI controls combine filters")
	screen.search_box.text = "nothing"
	screen.search_box.text_changed.emit("nothing")
	check(screen.cards.is_empty() and screen.empty.visible and screen.ownership_button == null, "Empty UI clears detail and displays help")
	screen.reset_filters()
	check(screen.cards.size() == 40 and screen.search_box.text.is_empty(), "Reset clears filters and restores grid")
	screen.sort_picker.select(1)
	screen.sort_picker.item_selected.emit(1)
	check(screen.visible_players[0].ovr == 120, "Sort picker changes order")
	screen.scope_button.pressed.emit()
	check(screen.cards.size() == 11 and screen.owned_only, "My Players button shows owned cards")
	screen.scope_button.pressed.emit()
	var new_id := "FCA040"
	check(not CollectionStore.is_owned(new_id), "Acquisition test starts with unowned player")
	screen.cards[new_id].pressed.emit()
	check(screen.selected_id == new_id and screen.ownership_button.text == "ADD TO CLUB", "Card tap selects corresponding detail")
	screen.ownership_button.pressed.emit()
	check(CollectionStore.is_owned(new_id) and screen.ownership_button.text == "REMOVE FROM CLUB", "Add-to-club button saves ownership")
	check(CollectionStore.load_collection() and CollectionStore.is_owned(new_id), "Added player restored from disk")
	screen.ownership_button.pressed.emit()
	check(not CollectionStore.is_owned(new_id) and screen.ownership_button.text == "ADD TO CLUB", "Remove-from-club button saves change")
	check(CollectionStore.load_collection() and CollectionStore.owned_ids == initial_ids, "Removed player stays removed on reload")
	check(not CollectionStore.set_owned("not-a-real-id", true), "Unknown ownership ID rejected")
	# Preserve a temporarily unavailable player ID across catalogue overrides.
	var save_file := FileAccess.open(CollectionStore.SAVE_PATH, FileAccess.WRITE)
	var unknown_ids: Array[String] = initial_ids.duplicate()
	unknown_ids.append("temporarily-missing")
	save_file.store_string(JSON.stringify({"schema_version":1,"owned_ids":unknown_ids}))
	save_file.close()
	check(CollectionStore.load_collection() and CollectionStore.owned_ids.has("temporarily-missing") and CollectionStore.get_owned_players().size() == 11, "Missing catalogue IDs retained without phantom cards")
	# Malformed data must not be silently overwritten.
	save_file = FileAccess.open(CollectionStore.SAVE_PATH, FileAccess.WRITE)
	save_file.store_string("broken")
	save_file.close()
	check(not CollectionStore.load_collection() and not CollectionStore.writable, "Corrupt save disables ownership writes")
	check(not CollectionStore.set_owned(new_id, true) and FileAccess.get_file_as_string(CollectionStore.SAVE_PATH) == "broken", "Corrupt save bytes are preserved")
	save_file = FileAccess.open(CollectionStore.SAVE_PATH, FileAccess.WRITE)
	save_file.store_string(JSON.stringify({"schema_version":1,"owned_ids":initial_ids}))
	save_file.close()
	check(CollectionStore.load_collection() and CollectionStore.writable, "Restored save loads successfully")
	screen.reset_filters()
	screen.back_requested.emit()
	await get_tree().process_frame
	check(find_button(menu, "PLAYER COLLECTION") != null, "Back returns to Phase 1 menu")
	check(CollectionStore.set_owned("FCA040", true), "Persist a new acquisition for cross-process restart test")
	print("Phase 2 tests: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	get_tree().quit(0 if failures == 0 else 1)

func find_button(node: Node, caption: String) -> Button:
	if node is Button and node.text == caption:
		return node
	for child in node.get_children():
		var button := find_button(child, caption)
		if button != null:
			return button
	return null
