extends Node
const Rules = preload("res://scripts/squad_rules.gd")
const Menu = preload("res://scenes/main_menu.tscn")
var failures := 0

func check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: ", label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _ready() -> void:
	var test_root := OS.get_environment("XDG_DATA_HOME")
	if OS.get_environment("FCA_TEST_MODE") != "1" or test_root.is_empty() or not OS.get_user_data_dir().begins_with(test_root + "/"):
		push_error("Use tests/run_phase3_tests.sh for isolated test data.")
		get_tree().quit(1)
		return
	if OS.get_environment("FCA_TEST_RESTART") == "1":
		check(SquadStore.active_formation == "3-5-2", "Fresh process restores active formation")
		check(SquadStore.get_lineup()[11] == "FCA040", "Fresh process restores bench ID")
		check(SquadStore.get_lineup("4-3-3")[0] == "FCA001", "Fresh process restores another formation independently")
		check(SquadStore.get_lineup("4-4-2").size() == 18 and SquadStore.lineups.has("4-4-2"), "Fresh process restores all visited formations")
		check(CollectionStore.is_owned("FCA040"), "Ownership also persists across restart")
		finish("Phase 3 restart")
		return
	await run_tests()

func finish(label: String) -> void:
	print(label, ": ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	get_tree().quit(0 if failures == 0 else 1)

func filled(lineup: Array, start: int, end: int) -> int:
	var count := 0
	for i in range(start, end):
		if not lineup[i].is_empty():
			count += 1
	return count

func unique(lineup: Array) -> bool:
	var seen := {}
	for id in lineup:
		if not id.is_empty():
			if seen.has(id):
				return false
			seen[id] = true
	return true

func run_tests() -> void:
	check(PlayerDB.players.size() == 40 and CollectionStore.get_owned_players().size() == 11, "Original data and eleven owned starter players load")
	check(SquadStore.active_formation == "4-3-3" and FileAccess.file_exists(SquadStore.SAVE_PATH), "First launch creates persisted default 4-3-3")
	var initial := SquadStore.get_lineup()
	check(initial.size() == 18 and unique(initial), "Eleven starter and seven substitute slots without duplicate IDs")
	check(filled(initial,0,11) == 11 and filled(initial,11,18) == 0, "Default squad uses eleven starters; no invented bench players")
	check(SquadStore.get_metrics().ovr == 125, "Initial XI average OVR rounds to 125")
	check(SquadStore.get_metrics().starters == 11 and SquadStore.get_metrics().bench == 0, "Initial roster counts are correct")
	check(Rules.fit("CB", "CB") == 2 and Rules.fit("CM", "CDM") == 1 and Rules.fit("ST", "GK") == 0, "Natural, related and out-of-position rules")
	check(Rules.fit("LW", "LM") == 1 and Rules.fit("RW", "RM") == 1 and Rules.fit("GK", "ST") == 0, "Wide role alternatives and goalkeeper distinction")

	# Independent exact expected chemistry: two compatible starters share club and league,
	# while an out-of-position player shares nation with both, but receives zero personally.
	var synthetic := {
		"a":{"id":"a","position":"GK","ovr":120,"club":"C","nation":"N","league":"L"},
		"b":{"id":"b","position":"LWB","ovr":130,"club":"C","nation":"N","league":"L"},
		"c":{"id":"c","position":"ST","ovr":127,"club":"D","nation":"N","league":"M"}
	}
	var sample := Rules.empty_lineup()
	sample[0] = "a"
	sample[1] = "b"
	sample[2] = "c"
	var math := Rules.metrics("4-3-3", sample, synthetic)
	check(math.ovr == 126 and math.starters == 3, "Partial squad OVR averages assigned starters, rounds nearest")
	check(math.points[0] == 5 and math.points[1] == 4 and math.points[2] == 0, "Chemistry grants exact/related and shared fields, zero for mismatch")
	check(math.chemistry == 9 and math.chemistry_percent == 16, "Team chemistry sums points out of 55 and reports percentage")
	sample[11] = "a" # Metrics ignores bench for OVR/chemistry; store separately prevents duplicate IDs.
	check(Rules.metrics("4-3-3", sample, synthetic).ovr == 126 and Rules.metrics("4-3-3", sample, synthetic).chemistry == 9, "Bench does not affect starting XI metrics")
	check(Rules.metrics("4-3-3", Rules.empty_lineup(), {}).ovr == 0 and Rules.metrics("4-3-3", Rules.empty_lineup(), {}).chemistry == 0, "Empty squad has zero metric values")

	for formation in Rules.FORMATIONS:
		var layout: Array = Rules.LAYOUTS[formation]
		check(layout.size() == 11 and Rules.role_for(formation,0) == "GK", formation + " has eleven tactical slots including keeper")
		check(SquadStore.activate(formation), formation + " activates successfully")
		check(unique(SquadStore.get_lineup()) and filled(SquadStore.get_lineup(),0,11) == 11, formation + " auto-pick has eleven unique owned starters")
		var legal := true
		for id in SquadStore.get_lineup():
			if not id.is_empty() and not CollectionStore.is_owned(id):
				legal = false
		check(legal, formation + " uses only owned players")
		check(Rules.auto_pick(formation, CollectionStore.get_owned_players()) == Rules.auto_pick(formation, CollectionStore.get_owned_players()), formation + " autofill is deterministic")
	var full_pick := Rules.auto_pick("3-5-2", PlayerDB.players)
	check(filled(full_pick,0,11) == 11 and filled(full_pick,11,18) == 7 and unique(full_pick), "Expanded collection fills full XI plus seven unique substitutes")
	var no_keepers: Array = PlayerDB.players.filter(func(p): return p.position != "GK")
	check(Rules.auto_pick("4-3-3", no_keepers)[0].is_empty(), "Auto pick leaves keeper vacant rather than assigning an outfield player")
	check(filled(Rules.auto_pick("4-3-3", []),0,18) == 0, "Auto pick handles a completely empty owned pool")
	check(not SquadStore.activate("5-5-5"), "Invalid formation rejected")
	check(SquadStore.activate("4-3-3") and SquadStore.get_lineup() == initial, "Switching formation preserves original XI")
	check(not SquadStore.assign(-1, initial[0]) and not SquadStore.assign(18, initial[0]), "Invalid slot indices rejected")
	check(not SquadStore.assign(11, "FCA040"), "Unowned player cannot be inserted")
	check(SquadStore.assign(11, initial[0]) and SquadStore.get_lineup()[0].is_empty() and SquadStore.get_lineup()[11] == initial[0], "Moving current starter to empty bench slot clears old slot")
	check(SquadStore.get_metrics().starters == 10 and SquadStore.get_metrics().bench == 1, "Counters update after starter-to-bench move")
	check(SquadStore.assign(0, initial[0]) and SquadStore.get_lineup() == initial, "Move back restores original squad")
	check(SquadStore.assign(1, initial[2]) and SquadStore.get_lineup()[2] == initial[1] and SquadStore.get_lineup()[1] == initial[2], "Two occupied starting slots swap without duplicates")
	check(unique(SquadStore.get_lineup()), "Swap retains unique IDs")
	check(SquadStore.assign(1, initial[1]) and SquadStore.get_lineup() == initial, "Swap back restores exact XI")
	check(SquadStore.assign(0, "") and CollectionStore.is_owned(initial[0]), "Removing starter does not release ownership")
	check(SquadStore.get_lineup()[0].is_empty(), "Remove action empties slot")
	check(SquadStore.activate("4-4-2") and filled(SquadStore.get_lineup(),0,11) == 11, "Editing one formation leaves other formation untouched")
	check(SquadStore.activate("4-3-3") and SquadStore.get_lineup()[0].is_empty(), "Manual vacancy persists when switching back")
	check(SquadStore.auto_fill() and SquadStore.get_lineup() == initial, "Auto pick restores correct XI")
	check(CollectionStore.set_owned("FCA040", true) and SquadStore.assign(11,"FCA040"), "Newly acquired player can be assigned as substitute")
	check(SquadStore.get_metrics().bench == 1 and SquadStore.get_metrics().ovr == 125, "Bench assignment changes bench count only")
	check(SquadStore.activate("3-5-2") and SquadStore.assign(11,"FCA040"), "Same owned player allowed in different formations")
	check(CollectionStore.set_owned("FCA040", false), "Releasing player succeeds in collection")
	check(not SquadStore.get_lineup("4-3-3").has("FCA040") and not SquadStore.get_lineup("3-5-2").has("FCA040") and not SquadStore.lineups["3-5-2"].has("FCA040"), "Released player removed from all saved formations")
	check(CollectionStore.set_owned("FCA040", true), "Reacquire player")
	check(not SquadStore.get_lineup().has("FCA040"), "Reacquiring does not restore removed assignments")

	# Check a temporarily missing-but-owned catalogue record is hidden without losing its ID.
	check(SquadStore.assign(11,"FCA040"), "Assign player for missing-catalogue test")
	var catalogue: Array = PlayerDB.players.duplicate(true)
	PlayerDB.players = catalogue.filter(func(p): return p.id != "FCA040")
	check(SquadStore.get_lineup()[11].is_empty() and SquadStore.lineups["3-5-2"][11] == "FCA040", "Unavailable but owned record is hidden while its saved ID is retained")
	PlayerDB.players = catalogue
	check(SquadStore.get_lineup()[11] == "FCA040", "Restoring catalogue record restores slot")
	check(SquadStore.validate_lineup(Rules.empty_lineup()), "Valid save lineup schema accepted")
	var duplicate := Rules.empty_lineup()
	duplicate[0] = "FCA001"
	duplicate[11] = "FCA001"
	check(not SquadStore.validate_lineup(duplicate) and not SquadStore.validate_lineup(["FCA001"]), "Duplicate and wrong-length save data rejected")
	var valid_bytes := FileAccess.get_file_as_string(SquadStore.SAVE_PATH)
	var broken := FileAccess.open(SquadStore.SAVE_PATH, FileAccess.WRITE)
	broken.store_string("broken")
	broken.close()
	check(not SquadStore.load_squads() and not SquadStore.writable, "Corrupt squad file locks editing")
	check(not SquadStore.assign(0, "FCA001") and FileAccess.get_file_as_string(SquadStore.SAVE_PATH) == "broken", "Corrupt bytes not overwritten")
	var restored := FileAccess.open(SquadStore.SAVE_PATH, FileAccess.WRITE)
	restored.store_string(valid_bytes)
	restored.close()
	check(SquadStore.load_squads() and SquadStore.writable and SquadStore.get_lineup()[11] == "FCA040", "Repaired file loads roster")

	# Exercise the actual menu and UI controls, not just the model.
	var menu := Menu.instantiate()
	add_child(menu)
	await get_tree().process_frame
	var nav := find_button(menu, "SQUAD BUILDER")
	check(nav != null, "Home menu contains working squad builder entry")
	if nav == null:
		finish("Phase 3")
		return
	nav.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	var screen: Control = menu.squad_screen
	check(is_instance_valid(screen) and screen.slot_buttons.size() == 18, "Squad screen constructs all eleven pitch and seven bench buttons")
	check(screen.formation_buttons.size() == 4 and screen.player_choices.size() == 12, "Four formation buttons and owned player picker constructed")
	check(screen.pitch.get_global_rect().end.x <= 1281 and screen.pitch.get_global_rect().end.y <= 721, "Pitch panel lies inside base viewport")
	check(screen.picker_scroll.get_global_rect().end.x <= 1281 and screen.picker_scroll.get_global_rect().end.y <= 721, "Owned player picker is within base viewport")
	check(screen.status.get_global_rect().end.y <= 721 and screen.slot_buttons[17].get_global_rect().end.y <= 721, "Bench and status fit base viewport")
	for formation in Rules.FORMATIONS:
		screen.formation_buttons[formation].pressed.emit()
		await get_tree().process_frame
		check(SquadStore.active_formation == formation, formation + " button changes active formation")
		var pitch_inside := true
		var no_overlap := true
		for i in range(11):
			if not Rect2(Vector2.ZERO,screen.pitch.size).encloses(screen.slot_buttons[i].get_rect()):
				pitch_inside = false
			for j in range(i+1,11):
				if screen.slot_buttons[i].get_rect().intersects(screen.slot_buttons[j].get_rect()):
					no_overlap = false
		check(pitch_inside and no_overlap, formation + " all pitch buttons inside field with no overlap")
	screen.formation_buttons["4-3-3"].pressed.emit()
	screen.slot_buttons[11].pressed.emit()
	check(screen.selected_slot == 11 and screen.selected_label.text.contains("SUB 1"), "Bench slot selection updates picker header")
	screen.search_box.text = "FCA040"
	screen.search_box.text_changed.emit("FCA040")
	check(screen.player_choices.size() == 1 and screen.player_choices.has("FCA040"), "Owned player search")
	screen.player_choices["FCA040"].pressed.emit()
	check(SquadStore.get_lineup()[11] == "FCA040", "Owned player button fills chosen bench slot")
	screen.remove_button.pressed.emit()
	check(SquadStore.get_lineup()[11].is_empty(), "Remove button clears bench assignment")
	screen.search_box.text = ""
	screen.search_box.text_changed.emit("")
	screen.slot_buttons[0].pressed.emit()
	screen.filter_picker.select(1)
	screen.filter_picker.item_selected.emit(1)
	check(screen.player_choices.size() == 1 and screen.player_choices.has("FCA001"), "Fit-only filter for goalkeeper")
	screen.filter_picker.select(2)
	screen.filter_picker.item_selected.emit(2)
	check(screen.player_choices.size() == 1 and screen.player_choices.has("FCA040"), "Unused-only filter excludes all assigned IDs")
	screen.auto_button.pressed.emit()
	check(screen.confirmation.visible, "Auto pick requests confirmation")
	screen.confirmation.confirmed.emit()
	screen.confirmation.hide()
	check(SquadStore.get_metrics().starters == 11 and SquadStore.get_metrics().bench == 1, "Confirmed auto pick fills XI and available bench")
	check(screen.team_ovr.text == str(SquadStore.get_metrics().ovr) and screen.chemistry.text == "%d / 55" % SquadStore.get_metrics().chemistry, "Header displays actual live metrics")
	screen.back_requested.emit()
	await get_tree().process_frame
	check(find_button(menu, "SQUAD BUILDER") != null, "Home navigation returns to original menu")
	check(SquadStore.activate("3-5-2") and SquadStore.assign(11,"FCA040"), "Prepare independent formation and bench for process restart")
	finish("Phase 3")

func find_button(node: Node, caption: String) -> Button:
	if node is Button and node.text == caption:
		return node
	for child in node.get_children():
		var result := find_button(child, caption)
		if result != null:
			return result
	return null
