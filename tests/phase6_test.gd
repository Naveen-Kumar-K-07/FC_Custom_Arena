extends Node
const Game=preload("res://scripts/gameplay_rules.gd")
const Field=preload("res://scripts/stadium_rules.gd")
const Menu=preload("res://scenes/main_menu.tscn")
var failures:=0

func check(condition: bool, caption: String) -> void:
	if condition:
		print("PASS: ",caption)
	else:
		failures+=1
		push_error("FAIL: "+caption)

func finish() -> void:
	print("Phase 6: ","PASS" if failures==0 else "FAIL"," (",failures," failures)")
	get_tree().quit(0 if failures==0 else 1)

func _ready() -> void:
	var root:=OS.get_environment("XDG_DATA_HOME")
	if OS.get_environment("FCA_TEST_MODE")!="1" or root.is_empty() or not OS.get_user_data_dir().begins_with(root+"/"):
		push_error("Run tests/run_phase6_tests.sh with isolated user data.")
		get_tree().quit(1)
		return
	await run_tests()

func frames(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame

func run_tests() -> void:
	var slow: Dictionary=Game.guest(0,"ST",true)
	var fast: Dictionary=slow.duplicate(true)
	slow.attributes.pace=20
	fast.attributes.pace=140
	check(Game.speed(fast,false,false,1)>Game.speed(slow,false,false,1),"Pace affects player speed")
	check(Game.speed(fast,true,false,1)>Game.speed(fast,false,false,1) and Game.speed(fast,true,false,0)==Game.speed(fast,false,false,0),"Sprint boosts speed when stamina available")
	check(Game.speed(fast,false,true,1)<Game.speed(fast,false,false,1),"Dribbling is slower than free running")
	fast.attributes.passing=145
	slow.attributes.passing=25
	fast.attributes.shooting=145
	slow.attributes.shooting=25
	fast.attributes.defending=145
	slow.attributes.defending=25
	check(Game.pass_speed(fast,false)>Game.pass_speed(slow,false),"Passing affects kick speed")
	check(Game.shot_speed(fast)>Game.shot_speed(slow),"Shooting affects shot speed")
	check(Game.tackle_range(fast,false)>Game.tackle_range(slow,false) and Game.tackle_range(fast,true)>Game.tackle_range(fast,false),"Defending and slide affect tackle range")
	check(Game.choose_pass(Vector3.ZERO,Vector3.FORWARD,[Vector3(0,0,-12),Vector3(8,0,0),Vector3(0,0,10)],Game.HOME)==0,"Directional pass assistance favors aligned teammate")
	check(Game.choose_pass(Vector3.ZERO,Vector3.ZERO,[],Game.HOME)==-1,"No available pass target safely returns fallback")
	var temp_roster:=Game.home_roster("4-3-3",[],{})
	check(temp_roster.size()==11 and temp_roster.all(func(x):return x.guest),"Empty squad receives temporary training guests without inventing ownership")
	var own_bytes:=FileAccess.get_file_as_string(CollectionStore.SAVE_PATH)
	var squad_bytes:=FileAccess.get_file_as_string(SquadStore.SAVE_PATH)
	var club_bytes:=FileAccess.get_file_as_string(ClubStore.SAVE_PATH)
	var menu:=Menu.instantiate()
	add_child(menu)
	await get_tree().process_frame
	var button:=find_button(menu,"PRACTICE MATCH")
	check(button!=null,"Main menu exposes Practice Match")
	if button==null:
		finish()
		return
	button.pressed.emit()
	await frames(5)
	var match_node: Node3D=menu.match_screen
	check(is_instance_valid(match_node),"Practice Match instantiates real training scene")
	if not is_instance_valid(match_node):
		finish()
		return
	match_node.ai_enabled=false
	check(match_node.home_players.size()==11 and match_node.away_players.size()==11 and match_node.all_players.size()==22,"22 independent CharacterBody3D footballers")
	check(match_node.guest_count==0 and match_node.home_players[0].record.id==SquadStore.get_lineup()[0],"Saved owned starting XI used without changing identity")
	check(match_node.home_players[1].kit_materials.shirt.albedo_texture!=null and match_node.home_players[0].role=="GK","Saved home and goalkeeper kit material resources integrated")
	check(match_node.home_players.all(func(p):return p is CharacterBody3D and p.left_leg!=null and p.right_leg!=null),"Articulated original player models constructed")
	check(match_node.possessor!=null and match_node.possessor.team==Game.HOME and match_node.controlled==match_node.possessor and match_node.ball.freeze,"Kickoff gives selected home striker possession")
	check(match_node.controlled.marker.visible and match_node.controlled.name_label.visible,"Selected player marker and label visible in scene")
	check(match_node.camera.current and match_node.camera_direction(Vector2.RIGHT).z<0,"Camera-relative movement and active broadcast tracking camera")
	check(match_node.hud.scoreboard.get_global_rect().end.x<=1281 and match_node.hud.radar.get_global_rect().end.y<=721,"Scoreboard and radar fit logical screen")
	var touch: Control=match_node.hud.controls
	check(touch.action_rects.size()==4 and touch.action_rects.has("SHOOT") and touch.action_rects.has("PASS"),"Four attack touch action regions")
	check(touch.pad_center.y+touch.PAD_RADIUS<=721 and touch.action_rects["SPRINT & SKILL"].end.x<=1281 and touch.action_rects["SPRINT & SKILL"].end.y<=721,"Touch joystick and action regions inside screen")
	var start: Vector3=match_node.controlled.global_position
	Input.action_press("fca_right")
	await frames(42)
	Input.action_release("fca_right")
	await frames(5)
	check(match_node.controlled.global_position.z<start.z-1.3 and match_node.controlled.global_position.y>-0.12,"Keyboard action moves grounded footballer toward attack")
	check(match_node.ball.global_position.distance_to(match_node.controlled.global_position)<1.0,"Dribbling ball follows controlled player foot")
	check(absf(match_node.controlled.left_leg.rotation.x)>0.01 or absf(match_node.controlled.right_leg.rotation.x)>0.01,"Limb animation updates during movement")
	var before_stamina: float=match_node.controlled.stamina
	check(touch.pointer_down(10,touch.pad_center+Vector2(60,0)) and touch.pointer_down(11,touch.action_rects["SPRINT & SKILL"].get_center()),"Independent joystick and sprint touch pointers captured")
	await frames(30)
	check(touch.movement.x>0.6 and touch.is_held("SPRINT") and match_node.controlled.stamina<before_stamina-0.025,"Simultaneous movement+sprint consumes stamina")
	touch.pointer_up(11)
	check(not touch.is_held("SPRINT") and touch.movement.x>0.5,"Releasing sprint does not release joystick")
	touch.pointer_up(10)
	check(touch.movement==Vector2.ZERO,"Releasing joystick clears movement")
	var previous: CharacterBody3D=match_node.controlled
	check(match_node.switch_player() and match_node.controlled!=previous and not previous.marker.visible and match_node.controlled.marker.visible,"Switch changes selected player and marker")
	match_node.reset_match()
	await frames(3)
	var kicker: CharacterBody3D=match_node.controlled
	var pass_from: Vector3=match_node.ball.global_position
	check(match_node.perform_action("PASS") and match_node.possessor==null and not match_node.ball.freeze,"Pass launches real rigid body and releases possession")
	check(match_node.intended_receiver!=null and match_node.controlled==match_node.intended_receiver,"Pass selects assisted target")
	await frames(14)
	check(match_node.ball.global_position.distance_to(pass_from)>1.0,"Physical passed football travels across pitch")
	match_node.reset_match()
	await frames(3)
	check(match_node.perform_action("THROUGH") and match_node.possessor==null and match_node.ball.linear_velocity.length()>8,"Through pass launches ball")
	match_node.reset_match()
	await frames(3)
	check(match_node.perform_action("CHIP") and match_node.ball.linear_velocity.y>3.0,"Chip has lofted vertical velocity")
	match_node.reset_match()
	await frames(3)
	check(match_node.perform_action("SHOOT") and match_node.ball.linear_velocity.z< -15.0 and match_node.ball.linear_velocity.y>0,"Shot aims toward opponent goal with real velocity")
	await frames(10)
	check(not match_node.ball.freeze,"Shot remains free for physics simulation")
	# Free ball pickup.
	match_node.reset_match()
	await frames(3)
	var candidate: CharacterBody3D=match_node.home_players[5]
	match_node.possessor=null
	match_node.pickup_lock=0
	match_node.kicker_lock=0
	match_node.last_kicker=null
	match_node.ball.reset_ball(candidate.global_position+Vector3(0,Field.BALL_RADIUS,0.35))
	match_node.ball.enable_physics()
	await frames(5)
	check(match_node.possessor==candidate and match_node.controlled==candidate,"Nearby loose football is collected and user control switches")
	# Tackle and defence HUD.
	var opponent: CharacterBody3D=match_node.away_players[5]
	opponent.reset_pose(Vector3(0,0,3))
	candidate.reset_pose(Vector3(0,0,4.15))
	match_node.award_possession(opponent)
	match_node.select_player(candidate)
	await get_tree().process_frame
	await get_tree().process_frame
	check(not match_node.action_mode() and touch.action_rects.has("SPRINT & TACKLE") and touch.action_rects.has("2ND DEF"),"Defensive controls appear when opponent owns ball")
	check(touch.action_rects.has("2ND DEF") and touch.pointer_down(20,touch.action_rects.get("2ND DEF",Rect2()).get_center()) and touch.is_held("PRESS"),"Second defender press hold captured")
	touch.pointer_up(20)
	check(match_node.perform_action("TACKLE") and match_node.possessor==candidate,"Close-range tackle transfers possession")
	opponent.reset_pose(Vector3(0,0,0))
	candidate.reset_pose(Vector3(0,0,2.2))
	match_node.award_possession(opponent)
	match_node.select_player(candidate)
	candidate.tackle_cooldown=0
	check(match_node.perform_action("SLIDE") and candidate.slide_time>0 and match_node.possessor==candidate,"Slide tackle extends reach and starts slide pose")
	# AI chase and teammate shape adjustment; assert movement with no user command.
	match_node.reset_match()
	match_node.ai_enabled=true
	var ai_runner: CharacterBody3D=match_node.away_players[8]
	var initial_ai: Vector3=ai_runner.global_position
	await frames(65)
	check(ai_runner.global_position.distance_to(initial_ai)>0.3,"Offline opponent AI moves without human input")
	match_node.ai_enabled=false
	# Practice scoring only: whole-ball gate + reset, no repeated score.
	match_node.possessor=null
	match_node.ball.reset_ball(Vector3(0,0.15,-53.0))
	match_node.check_boundaries()
	check(match_node.score_home==1 and match_node.possessor.team==Game.AWAY,"Whole ball at away goal awards home practice score and opposing kickoff")
	match_node.check_boundaries()
	check(match_node.score_home==1,"Goal reset prevents duplicate score")
	match_node.possessor=null
	match_node.ball.reset_ball(Vector3(0,0.15,53.0))
	match_node.check_boundaries()
	check(match_node.score_away==1 and match_node.possessor.team==Game.HOME,"Home goal awards opponent practice score")
	match_node.possessor=null
	match_node.ball.reset_ball(Vector3(35,0.15,0))
	match_node.check_boundaries()
	check(match_node.score_home==1 and match_node.score_away==1 and match_node.message.contains("Out of play"),"Sideline out-of-play triggers practice restart without false score")
	# Pause and reset HUD controls.
	var elapsed_before: float=match_node.elapsed
	match_node.hud.pause_button.pressed.emit()
	await frames(8)
	check(match_node.match_paused and is_equal_approx(match_node.elapsed,elapsed_before) and match_node.ball.freeze,"Pause freezes game time and ball")
	match_node.hud.pause_button.pressed.emit()
	await frames(8)
	check(not match_node.match_paused and match_node.elapsed>elapsed_before,"Resume advances elapsed practice time")
	var prior_wide: bool=match_node.wide_camera
	match_node.hud.view_button.pressed.emit()
	check(match_node.wide_camera!=prior_wide,"View switches camera zoom preset")
	match_node.hud.reset_button.pressed.emit()
	check(match_node.score_home==0 and match_node.score_away==0 and match_node.possessor.team==Game.HOME,"Reset control restores initial score and possession")
	await get_tree().process_frame
	await get_tree().process_frame
	check(match_node.hud.score_label.text.contains("0  :  0") and match_node.hud.player_label.text.contains(match_node.controlled.record.name),"HUD displays current score and selected player")
	check(FileAccess.get_file_as_string(CollectionStore.SAVE_PATH)==own_bytes and FileAccess.get_file_as_string(SquadStore.SAVE_PATH)==squad_bytes and FileAccess.get_file_as_string(ClubStore.SAVE_PATH)==club_bytes,"Training session does not modify management saves")
	match_node.hud.home_button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	check(not is_instance_valid(match_node) and find_button(menu,"PRACTICE MATCH")!=null,"Home returns and frees match scene plus HUD")
	finish()

func find_button(node: Node, caption: String) -> Button:
	if node is Button and node.text==caption:
		return node
	for child in node.get_children():
		var result:=find_button(child,caption)
		if result!=null:
			return result
	return null
