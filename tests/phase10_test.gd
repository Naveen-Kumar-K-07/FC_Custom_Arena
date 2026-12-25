extends Node
const Menu=preload("res://scenes/main_menu.tscn")
const Practice=preload("res://scenes/training_match.tscn")
const Full=preload("res://scenes/full_match.tscn")
const Laws=preload("res://scripts/match_laws.gd")
var failures:=0

func check(ok: bool, description: String) -> void:
	if ok:
		print("PASS: ", description)
	else:
		failures+=1
		push_error("FAIL: "+description)

func frames(count: int) -> void:
	for i in range(count):
		await get_tree().process_frame

func find_button(node: Node,text: String) -> Button:
	if node is Button and node.text==text:
		return node
	for child in node.get_children():
		var found:=find_button(child,text)
		if found!=null:
			return found
	return null

func finish() -> void:
	print("Phase 10: ", "PASS" if failures==0 else "FAIL"," (",failures," failures)")
	get_tree().quit(0 if failures==0 else 1)

func _ready() -> void:
	var root:=OS.get_environment("XDG_DATA_HOME")
	if OS.get_environment("FCA_TEST_MODE")!="1" or root.is_empty() or not OS.get_user_data_dir().begins_with(root+"/"):
		push_error("Use isolated tests/run_phase10_tests.sh")
		get_tree().quit(1)
		return
	if OS.get_environment("FCA_TEST_RESTART")=="1":
		check(DeviceSettings.quality=="Eco" and DeviceSettings.frame_target==30 and DeviceSettings.show_fps,"Independent process restores all graphics preferences")
		check(Engine.max_fps==30 and Engine.physics_ticks_per_second==60,"Frame target restoration leaves 60 Hz football physics")
		finish()
		return
	check(DeviceSettings.frame_target==60 and DeviceSettings.quality=="Standard","Desktop defaults are Standard and 60 FPS target")
	check(Engine.physics_ticks_per_second==60,"Physics ticks stay at 60")
	check(not DeviceSettings.set_quality("Invalid") and not DeviceSettings.set_frame_target(999),"Unsupported preferences rejected")
	check(DeviceSettings.set_quality("Eco") and DeviceSettings.set_frame_target(30) and DeviceSettings.set_show_fps(true),"Graphics, performance and FPS preferences save")
	check(Engine.max_fps==30 and Engine.physics_ticks_per_second==60,"Performance setting changes render cap, not football physics")
	DeviceSettings.reload()
	check(DeviceSettings.quality=="Eco" and DeviceSettings.frame_target==30 and DeviceSettings.show_fps,"Preferences reload from device-local configuration")
	var config:=ConfigFile.new()
	config.set_value("graphics","quality","Unknown")
	config.set_value("graphics","frame_target",-4)
	config.set_value("graphics","show_fps",123)
	config.save(DeviceSettings.SAVE_PATH)
	DeviceSettings.reload()
	check(DeviceSettings.quality=="Standard" and DeviceSettings.frame_target==60 and not DeviceSettings.show_fps,"Invalid config fields fall back safely")
	DeviceSettings.set_quality("Eco")
	DeviceSettings.set_show_fps(true)
	var menu:=Menu.instantiate()
	add_child(menu)
	await frames(3)
	check(find_button(menu,"LOCAL MULTIPLAYER")!=null and find_button(menu,"PLAY MATCH")!=null,"Release menu retains all match modes")
	find_button(menu,"SETTINGS / DATABASE").pressed.emit()
	await frames(2)
	check(menu.active_page=="settings","Game settings accessible from the main menu")
	menu.handle_android_back()
	await frames(2)
	check(menu.active_page=="home","Android Back returns from settings to home without ending app")
	find_button(menu,"CUSTOMIZE CLUB").pressed.emit()
	await frames(2)
	menu.handle_android_back()
	await frames(2)
	check(menu.active_page=="home","Android Back uses club's existing unsaved-change guard")
	find_button(menu,"PRACTICE MATCH").pressed.emit()
	await frames(3)
	var match_node:Node3D=menu.match_screen
	check(match_node.stadium.quality_mode=="Eco" and not match_node.stadium.sunlight.shadow_enabled,"Saved Eco preference applied in new match")
	var p:CharacterBody3D=match_node.all_players[0]
	var entry:Array=p.detail_meshes[0]
	var child_mesh:MeshInstance3D=entry[0]
	var original:PrimitiveMesh=entry[1]
	check(child_mesh.mesh!=original and child_mesh.mesh.radial_segments<original.radial_segments,"Eco player mesh has fewer radial segments")
	var peer_entry:Array=match_node.all_players[1].detail_meshes[0]
	check(child_mesh.mesh==peer_entry[0].mesh,"Eco mesh resource shared across player instances")
	var shape_node:CollisionShape3D
	for c in p.get_children():
		if c is CollisionShape3D:
			shape_node=c
	check(is_instance_valid(shape_node) and is_equal_approx(shape_node.shape.height,1.76),"Eco preserves original physical player collider")
	check(is_instance_valid(p.left_knee) and is_instance_valid(p.right_elbow),"Eco preserves articulated animation joints")
	check(match_node.hud.fps_label.visible,"Optional FPS monitor enabled during gameplay")
	match_node.toggle_quality()
	check(match_node.stadium.quality_mode=="Standard" and child_mesh.mesh==original and DeviceSettings.quality=="Standard","Standard restores detailed player mesh and saves preference")
	var grass:ImageTexture=match_node.stadium.make_turf_texture()
	check(grass==match_node.stadium.make_turf_texture(),"Stadium reuses cached texture")
	match_node.hud.controls.pointer_down(0,match_node.hud.controls.pad_center+Vector2(30,0))
	match_node._notification(NOTIFICATION_APPLICATION_PAUSED)
	check(match_node.match_paused and match_node.ball.freeze and match_node.hud.controls.movement==Vector2.ZERO,"App background pauses offline practice and clears held touches")
	check(match_node.hud.controls.active_actions.is_empty(),"No held action survives app background")
	menu.handle_android_back()
	await frames(3)
	check(menu.active_page=="home","Android Back leaves offline match safely")
	DeviceSettings.set_quality("Eco")
	find_button(menu,"PLAY MATCH").pressed.emit()
	await frames(3)
	var full:Node3D=menu.match_screen
	check(full.all_players.size()==22 and full.stadium.quality_mode=="Eco","Full match uses saved quality and all 22 players")
	check(full.stadium.make_turf_texture()==grass,"New fixture reuses the cached pitch texture")
	full._notification(NOTIFICATION_APPLICATION_PAUSED)
	check(full.match_paused and full.ball.freeze,"Background pauses full match without changing score")
	menu.handle_android_back()
	await frames(3)
	find_button(menu,"LOCAL MULTIPLAYER").pressed.emit()
	await frames(3)
	check(LanSession.host(24579),"Local host opens for background lifecycle check")
	LanSession._notification(NOTIFICATION_APPLICATION_PAUSED)
	await frames(4)
	check(LanSession.state==LanSession.IDLE and LanSession.connection==null,"Background ends LAN session and releases ENet peer")
	menu.handle_android_back()
	await frames(3)
	check(menu.active_page=="home","Android Back returns from idle lobby")
	check(DeviceSettings.set_quality("Eco") and DeviceSettings.set_frame_target(30) and DeviceSettings.set_show_fps(true),"Preferences persisted for independent restart test")
	finish()
