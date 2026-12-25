extends Node
const Laws = preload("res://scripts/match_laws.gd")
const Game = preload("res://scripts/gameplay_rules.gd")
const Field = preload("res://scripts/stadium_rules.gd")
const Menu = preload("res://scenes/main_menu.tscn")
var failures:=0
func check(ok: bool, description: String) -> void:
	if ok:
		print("PASS: ",description)
	else:
		failures+=1
		push_error("FAIL: "+description)
func finish() -> void:
	print("Phase 7: ","PASS" if failures==0 else "FAIL"," (",failures," failures)")
	get_tree().quit(0 if failures==0 else 1)
func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame
func find_button(node: Node, title: String) -> Button:
	if node is Button and node.text==title:
		return node
	for child in node.get_children():
		var result:=find_button(child,title)
		if result!=null:
			return result
	return null
func _ready() -> void:
	var root:=OS.get_environment("XDG_DATA_HOME")
	if OS.get_environment("FCA_TEST_MODE")!="1" or root.is_empty() or not OS.get_user_data_dir().begins_with(root+"/"):
		push_error("Use run_phase7_tests.sh with isolated saves")
		get_tree().quit(1)
		return
	await run()
func boundary(point: Vector3, team: int, half: int=1, prior: Vector3=Vector3.ZERO) -> Dictionary:
	return Laws.classify_boundary(point,team,half,prior)
func run() -> void:
	check(Laws.axis(Game.HOME,1)==Vector3.FORWARD and Laws.axis(Game.HOME,2)==Vector3.BACK,"Home attack reverses at halftime")
	check(Laws.defending_team(-1,1)==Game.AWAY and Laws.defending_team(-1,2)==Game.HOME,"Goal ownership reverses at halftime")
	check(boundary(Vector3(34.05,0.12,0),Game.HOME).is_empty(),"Partially crossed touchline not out")
	check(boundary(Vector3(34.2,0.12,8),Game.HOME).kind==Laws.THROW_IN and boundary(Vector3(-34.2,0.12,8),Game.HOME).team==Game.AWAY,"Throw-in goes to opposite last-touch team")
	check(boundary(Vector3(3,0.13,-52.7),Game.HOME,1,Vector3(3,0.13,-52.4)).kind==Laws.GOAL,"Whole ball between posts scores")
	check(boundary(Vector3(0,2.5,-52.7),Game.HOME,1,Vector3(0,2.5,-52.4)).kind==Laws.GOAL_KICK,"Above crossbar is not a goal")
	check(boundary(Vector3(5,0.13,-53),Game.AWAY,1,Vector3(5,0.13,-52)).kind==Laws.CORNER,"Defender last touch beyond own goal line awards corner")
	check(boundary(Vector3(5,0.13,-53),Game.HOME,1,Vector3(5,0.13,-52)).kind==Laws.GOAL_KICK,"Attacker last touch beyond goal line awards goal kick")
	check(boundary(Vector3(5,0.13,53),Game.AWAY,2,Vector3(5,0.13,52)).kind==Laws.CORNER,"Corner recognized on reversed ends")
	check(boundary(Vector3(35,0.13,54),Game.HOME,1,Vector3(33,0.13,50)).kind==Laws.THROW_IN,"Diagonal crossing uses first boundary")
	check(Laws.in_penalty(Vector3(19.8,0,39),Game.HOME,1) and not Laws.in_penalty(Vector3(21,0,39),Game.HOME,1),"Penalty area geometry distinguishes inside and outside")
	check(Laws.penalty_spot(Game.HOME,1)==Vector3(0,0,-41.5) and Laws.penalty_spot(Game.HOME,2)==Vector3(0,0,41.5),"Penalty marks correct for both halves")
	var defenders: Array=[Vector3(0,0,-48),Vector3(2,0,-30),Vector3(5,0,-10)]
	check(Laws.offside_position(Vector3(3,0,-38),Vector3(0,0,-18),defenders,Vector3.FORWARD),"Attacker ahead of ball and second-last opponent flagged")
	check(not Laws.offside_position(Vector3(3,0,-30),Vector3(0,0,-18),defenders,Vector3.FORWARD),"Level with second-last defender is onside")
	check(not Laws.offside_position(Vector3(3,0,-38),Vector3(0,0,-40),defenders,Vector3.FORWARD),"Behind ball is onside")
	check(not Laws.offside_position(Vector3(3,0,5),Vector3(0,0,10),[Vector3(0,0,1),Vector3(0,0,3)],Vector3.FORWARD),"Own half is onside")
	check(Laws.offside_position(Vector3(3,0,38),Vector3(0,0,18),[Vector3(0,0,48),Vector3(0,0,30)],Vector3.BACK),"Offside works when attack reverses")
	check(Laws.offside_exempt(Laws.THROW_IN) and Laws.offside_exempt(Laws.CORNER) and Laws.offside_exempt(Laws.GOAL_KICK) and not Laws.offside_exempt(Laws.FREE_KICK),"Direct restart offside exceptions")
	check(Laws.rear_slide(Vector3(0,0,1),Vector3.ZERO,Vector3.FORWARD) and not Laws.rear_slide(Vector3(0,0,-1),Vector3.ZERO,Vector3.FORWARD),"Rear slide versus front challenge classification")
	check(Laws.allowed_actions(Laws.PENALTY)==["SHOOT"] and "SHOOT" not in Laws.allowed_actions(Laws.THROW_IN),"Restart controls expose only permitted actions")
	var menu:=Menu.instantiate()
	add_child(menu)
	await get_tree().process_frame
	var saved_collection:=FileAccess.get_file_as_string(CollectionStore.SAVE_PATH)
	var saved_squad:=FileAccess.get_file_as_string(SquadStore.SAVE_PATH)
	var saved_club:=FileAccess.get_file_as_string(ClubStore.SAVE_PATH)
	var button:=find_button(menu,"PLAY MATCH")
	check(button!=null and find_button(menu,"PRACTICE MATCH")!=null,"Main menu exposes both full match and practice")
	if button==null:
		finish()
		return
	button.pressed.emit()
	await frames(4)
	var m: Node3D=menu.match_screen
	if not is_instance_valid(m) or not m.has_method("execute_restart"):
		check(false,"Full match scene loads")
		finish()
		return
	m.ai_enabled=false
	check(m.state==Laws.RESTART and m.restart_kind==Laws.KICKOFF and m.restart_team==Game.HOME,"Full match starts at home kickoff")
	check(m.home_players.size()==11 and m.away_players.size()==11,"Twenty-two footballers in timed match")
	check(m.ball.freeze and m.clock_seconds()==0,"Clock and ball stopped for kickoff")
	check(not m.execute_restart("PASS"),"Opening readiness delay prevents premature kick")
	await frames(40)
	await get_tree().process_frame
	await get_tree().process_frame
	check(m.hud.controls.action_rects.has("PASS") and not m.hud.controls.action_rects.has("TACKLE"),"Kickoff exposes original set-piece controls")
	check(m.execute_restart("PASS") and m.state==Laws.LIVE and not m.ball.freeze,"Legal kickoff launches physical football")
	await frames(20)
	check(m.clock_seconds()>0 and m.half==1,"Scaled game clock advances during live play")
	var now: int=m.clock_seconds()
	m.toggle_pause()
	await frames(15)
	check(m.clock_seconds()==now and m.ball.freeze,"Pause stops match clock and ball")
	m.toggle_pause()
	# Real throw in from touchline.
	m.state=Laws.LIVE
	m.last_touch_team=Game.AWAY
	m.direct_restart_kind=""
	m.previous_ball=Vector3(33.95,0.13,9)
	m.ball.reset_ball(Vector3(34.25,0.13,9))
	m.check_boundaries()
	check(m.state==Laws.RESTART and m.restart_kind==Laws.THROW_IN and m.restart_team==Game.HOME,"Actual touchline exit produces home throw-in")
	check(is_equal_approx(m.restart_spot.x,Field.HALF_WIDTH) and absf(m.restart_spot.z-9)<0.01,"Throw-in uses actual crossing location")
	m.restart_wait=1
	check(not m.execute_restart("SHOOT"),"Throw-in cannot shoot")
	check(m.execute_restart("PASS") and m.ball.linear_velocity.x<0 and m.ball.global_position.y>1.0,"Throw-in launches from hand height inward")
	check(m.offside_players.is_empty(),"Throw-in launch exempts direct receivers from offside")
	# Goal kicks and corners from the correct side.
	m.state=Laws.LIVE
	m.direct_restart_kind=""
	m.last_touch_team=Game.AWAY
	m.previous_ball=Vector3(10,0.13,-52.4)
	m.ball.reset_ball(Vector3(10,0.13,-52.9))
	m.check_boundaries()
	check(m.restart_kind==Laws.CORNER and m.restart_team==Game.HOME,"Defender last touch creates home corner")
	check(absf(m.restart_spot.x)>33 and absf(m.restart_spot.z)>51,"Corner placed beside flag")
	m.restart_wait=1
	check(m.execute_restart("CHIP") and m.ball.linear_velocity.y>4,"Corner cross launches lofted ball")
	m.state=Laws.LIVE
	m.direct_restart_kind=""
	m.last_touch_team=Game.HOME
	m.previous_ball=Vector3(10,0.13,-52.4)
	m.ball.reset_ball(Vector3(10,0.13,-52.9))
	m.check_boundaries()
	check(m.restart_kind==Laws.GOAL_KICK and m.restart_team==Game.AWAY and m.restart_taker.role=="GK","Goal kick assigned to defending goalkeeper")
	m.ai_enabled=true
	await frames(85)
	check(m.state==Laws.LIVE,"Rival automatically executes its restart")
	m.ai_enabled=false
	# Foul/penalty decisions via actual tackle method.
	m.state=Laws.LIVE
	var home: CharacterBody3D=m.home_players[5]
	var away: CharacterBody3D=m.away_players[5]
	m.offside_players.clear()
	m.restart_kicker=null
	home.reset_pose(Vector3(0,0,-24))
	away.reset_pose(Vector3(0,0,-22.8))
	m.award_possession(home)
	check(not m.attempt_tackle(away,true) and m.restart_kind==Laws.FREE_KICK and m.fouls[Game.AWAY]==1,"Rear slide outside box creates free kick and foul statistic")
	check(m.restart_taker==home,"Fouled footballer takes free kick")
	var wall_count:=0
	for p in m.away_players:
		if p.role!="GK" and absf(p.global_position.distance_to(m.restart_spot)-9.4)<0.15:
			wall_count+=1
	check(wall_count>=3,"Free kick creates three-player defensive wall")
	m.update_camera(1)
	check(m.camera.position.distance_to(m.restart_spot)<10,"Free kick camera moves behind taker")
	m.state=Laws.LIVE
	m.offside_players.clear()
	m.restart_kicker=null
	home.reset_pose(Vector3(0,0,-40))
	away.reset_pose(Vector3(0,0,-38.8))
	m.award_possession(home)
	check(not m.attempt_tackle(away,true) and m.restart_kind==Laws.PENALTY and m.restart_team==Game.HOME,"Rear slide in defending box creates penalty")
	check(m.restart_spot==Vector3(0,0,-41.5) and m.away_players[0].global_position.z<-52,"Penalty taker spot and goalkeeper line")
	var outside:=true
	for p in m.all_players:
		if p!=m.restart_taker and p!=m.away_players[0] and Laws.in_penalty(p.global_position,Game.AWAY,1):
			outside=false
	check(outside,"Other footballers moved outside penalty area")
	m.restart_wait=1
	check(not m.execute_restart("PASS") and m.execute_restart("SHOOT") and m.shots[Game.HOME]==1,"Penalty only accepts shoot and records a shot")
	check(m.ball.linear_velocity.z< -15 and not m.ball.freeze,"Penalty physically launched toward goal")
	# Offside is captured at the kick and only penalized when involved.
	m.state=Laws.LIVE
	m.offside_players.clear()
	m.restart_kicker=null
	m.direct_restart_kind=""
	home.reset_pose(Vector3(0,0,-20))
	var receiver: CharacterBody3D=m.home_players[9]
	receiver.reset_pose(Vector3(0,0,-39))
	for p in m.away_players:
		p.reset_pose(Vector3(float(p.slot)-5,0,-25 if p.slot!=0 else -50))
	m.award_possession(home)
	check(m.launch(home,Vector3.FORWARD,15,0,receiver) and receiver in m.offside_players and m.state==Laws.LIVE,"Offside snapshot at pass does not stop play immediately")
	receiver.global_position.z=-27
	m.award_possession(receiver)
	check(m.state==Laws.RESTART and m.restart_kind==Laws.INDIRECT and m.restart_team==Game.AWAY and m.offsides[Game.HOME]==1,"Offside reception uses kick-time snapshot and indirect restart")
	# Direct throw-in into goal disallowed, same player double touch disallowed.
	m.begin_restart(Laws.THROW_IN,Game.HOME,Vector3(34,0,-30))
	m.restart_wait=1
	m.execute_restart("PASS")
	m.last_touch_team=Game.HOME
	m.previous_ball=Vector3(0,0.13,-52.4)
	m.ball.reset_ball(Vector3(0,0.13,-52.9))
	m.check_boundaries()
	check(m.score_home==0 and m.restart_kind==Laws.GOAL_KICK,"Direct throw-in into opposing goal does not score")
	m.begin_restart(Laws.KICKOFF,Game.HOME,Vector3.ZERO)
	m.restart_wait=1
	var kicker: CharacterBody3D=m.restart_taker
	m.execute_restart("PASS")
	m.award_possession(kicker)
	check(m.restart_kind==Laws.INDIRECT and m.restart_team==Game.AWAY,"Restart taker cannot touch twice before another player")
	# Goals, halftime and fulltime retain score and switch sides.
	m.state=Laws.LIVE
	m.direct_restart_kind=""
	m.previous_ball=Vector3(0,0.13,-52.4)
	m.ball.reset_ball(Vector3(0,0.13,-52.8))
	m.check_boundaries()
	check(m.score_home==1 and m.restart_kind==Laws.KICKOFF and m.restart_team==Game.AWAY,"Goal awards score and opponent kickoff")
	m.check_boundaries()
	check(m.score_home==1,"Restart freezes scoring and avoids duplicate goal")
	m.state=Laws.LIVE
	m.half_seconds=m.half_real_seconds-0.01
	await frames(4)
	check(m.state==Laws.HALF_TIME and m.clock_seconds()==2700 and m.ball.freeze,"First half ends at 45:00 and freezes play")
	await get_tree().process_frame
	await get_tree().process_frame
	check(m.hud.intermission.visible and m.hud.period_title.text=="HALF TIME","Halftime overlay visible")
	var prior: Vector3=m.home_players[0].anchor
	m.hud.continue_button.pressed.emit()
	check(m.half==2 and m.restart_team==Game.AWAY and m.home_players[0].anchor==-prior and m.score_home==1,"Second half switches ends, opponent kicks off, score persists")
	check(m.clock_seconds()==2700 and m.attack_axis(Game.HOME)==Vector3.BACK,"Second half clock and attack direction")
	m.state=Laws.LIVE
	m.direct_restart_kind=""
	m.previous_ball=Vector3(0,0.13,52.4)
	m.ball.reset_ball(Vector3(0,0.13,52.8))
	m.check_boundaries()
	check(m.score_home==2,"Home goal counts correctly on reversed ends")
	m.state=Laws.LIVE
	m.half_seconds=m.half_real_seconds-0.01
	await frames(4)
	check(m.state==Laws.FULL_TIME and m.clock_seconds()==5400 and m.result_text()=="HOME WIN","Full time at 90:00 computes result")
	await get_tree().process_frame
	await get_tree().process_frame
	check(m.hud.intermission.visible and m.hud.period_title.text.contains("HOME WIN") and m.hud.stats_label.text.contains("Fouls"),"Full-time result and stats shown")
	m.hud.continue_button.pressed.emit()
	check(m.half==1 and m.score_home==0 and m.score_away==0 and m.fouls==[0,0] and m.clock_seconds()==0,"Rematch resets match-only state")
	# Let the real physics step carry a free ball over the goal line.
	m.state=Laws.LIVE
	m.possessor=null
	m.direct_restart_kind=""
	m.restart_kicker=null
	m.last_touch_team=Game.HOME
	m.ball.reset_ball(Vector3(0,0.13,-51.9))
	m.previous_ball=m.ball.global_position
	m.pickup_lock=0.5
	m.ball.enable_physics()
	m.ball.linear_velocity=Vector3(0,0,-8)
	await frames(25)
	check(m.score_home==1 and m.restart_kind==Laws.KICKOFF,"Physical ball travels through goal line and automatically scores")
	# End-to-end accelerated match, no injected period or goal transitions.
	m.half_real_seconds=3.0
	m.ai_enabled=true
	m.reset_match()
	var saw_half_time:=false
	for i in range(950):
		await frames(1)
		if m.state==Laws.HALF_TIME:
			saw_half_time=true
			m.next_period()
		elif m.state==Laws.RESTART and m.restart_team==Game.HOME and m.restart_wait>=0.5:
			m.execute_restart("SHOOT" if m.restart_kind==Laws.PENALTY else "PASS")
		elif m.state==Laws.FULL_TIME:
			break
	check(saw_half_time and m.state==Laws.FULL_TIME and m.clock_seconds()==5400,"Accelerated end-to-end match reaches half and full time through normal physics ticks")
	check(FileAccess.get_file_as_string(CollectionStore.SAVE_PATH)==saved_collection and FileAccess.get_file_as_string(SquadStore.SAVE_PATH)==saved_squad and FileAccess.get_file_as_string(ClubStore.SAVE_PATH)==saved_club,"Full match leaves management saves unchanged")
	m.hud.home_button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	check(not is_instance_valid(m) and find_button(menu,"PLAY MATCH")!=null,"Home returns and removes full match scene")
	finish()
