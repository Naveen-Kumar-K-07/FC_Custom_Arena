extends Node
const Game=preload("res://scripts/gameplay_rules.gd")
const Field=preload("res://scripts/stadium_rules.gd")
const Keep=preload("res://scripts/keeper_rules.gd")
const Laws=preload("res://scripts/match_laws.gd")
const Practice=preload("res://scenes/training_match.tscn")
const Full=preload("res://scenes/full_match.tscn")
var failures:=0
func check(ok: bool, label: String) -> void:
	if ok:
		print("PASS: ",label)
	else:
		failures+=1
		push_error("FAIL: "+label)
func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame
func finish() -> void:
	print("Phase 8: ","PASS" if failures==0 else "FAIL"," (",failures," failures)")
	get_tree().quit(0 if failures==0 else 1)
func _ready() -> void:
	var root:=OS.get_environment("XDG_DATA_HOME")
	if OS.get_environment("FCA_TEST_MODE")!="1" or root.is_empty() or not OS.get_user_data_dir().begins_with(root+"/"):
		push_error("Use run_phase8_tests.sh with isolated saves")
		get_tree().quit(1)
		return
	await run()

func run() -> void:
	var low:=Game.guest(0,"GK",true)
	var high: Dictionary=low.duplicate(true)
	low.attributes.goalkeeping=30
	high.attributes.goalkeeping=145
	check(Keep.reaction_seconds(high)<Keep.reaction_seconds(low) and Keep.reaction_seconds(high)>=0.17,"Goalkeeping stat affects bounded reaction time")
	check(Keep.reach(high)>Keep.reach(low) and Keep.reach(high)<=1.48 and Keep.vertical_reach(high)<Field.GOAL_HEIGHT,"Even strongest keeper has bounded reach")
	var axis:=Vector3.FORWARD
	var keeper:=Vector3(0,0,51.0)
	check(Keep.goal_prediction(Vector3(0,0.2,42),Vector3(0,0,15),axis).has("seconds"),"Keeper predicts incoming shot at own goal")
	check(Keep.goal_prediction(Vector3(0,0.2,42),Vector3(0,0,-15),axis).is_empty(),"Keeper ignores ball travelling away from goal")
	check(Keep.goal_prediction(Vector3(10,0.2,42),Vector3(0,0,15),axis).is_empty(),"Keeper does not dive for shot far outside posts")
	var catch_result:=Keep.save_result(high,keeper,Vector3(0.20,0.6,50.55),Vector3(0,0,12),axis,0.45,0)
	check(catch_result==Keep.CATCH,"Moderate aligned shot within settled keeper reach is catchable")
	check(Keep.save_result(high,keeper,Vector3(0.6,0.85,50.6),Vector3(0,0,23),axis,0.45,0)==Keep.PARRY,"Powerful reachable shot is parried instead of magnetically caught")
	check(Keep.save_result(high,keeper,Vector3(2.6,0.6,50.65),Vector3(0,0,23),axis,0.45,0)==Keep.MISS,"Well-placed corner shot beyond reach beats keeper")
	check(Keep.save_result(high,keeper,Vector3(0.2,2.30,50.6),Vector3(0,0,18),axis,0.45,0)==Keep.MISS,"High shot above reach beats keeper")
	check(Keep.save_result(high,keeper,Vector3(0.2,0.5,50.6),Vector3(0,0,23),axis,0.05,0)==Keep.MISS,"Very close fast shot can beat reaction delay")
	check(Keep.save_result(high,keeper,Vector3(0.2,0.5,50.6),Vector3(0,0,15),axis,0.45,0.4)==Keep.MISS,"Recovery cooldown prevents consecutive instant saves")
	check(Keep.save_result(high,keeper,Vector3(0.2,0.5,49.5),Vector3(0,0,14),axis,0.45,0)==Keep.MISS,"No catching ball metres ahead of keeper")
	check(Keep.save_result(high,Vector3(0,0,25),Vector3(0.2,0.5,24.7),Vector3(0,0,12),axis,0.45,0)==Keep.MISS,"Keeper cannot use hands outside own penalty area")
	check(Keep.save_result(high,keeper,Vector3(0.2,0.4,50.6),Vector3(0,0,2),axis,0,0)==Keep.CATCH,"Keeper can gather a nearby slow loose ball")
	check(Keep.save_result(high,-keeper,Vector3(-0.2,0.6,-50.55),Vector3(0,0,-12),-axis,0.45,0)==catch_result,"Identical mirrored shot yields same keeper outcome")
	check(Keep.parry_velocity(keeper,Vector3(0.6,0.4,50.6),Vector3(0,0,23),axis).z<0 and Keep.parry_velocity(keeper,Vector3(0.6,0.4,50.6),Vector3(0,0,23),axis).x>0,"Parry deflects loose ball away from goal with lateral velocity")
	var positioning:=Keep.position_target(Vector3(22,0,0),Vector3.ZERO,keeper,axis,false,true)
	check(positioning.z>48 and absf(positioning.x)<=2.55,"Keeper stays near goal on midfield attack")
	var near_target:=Keep.position_target(Vector3(1,0,46),Vector3(0,0,1),keeper,axis,true,true)
	check(near_target.z>=45 and near_target.z<keeper.z,"Keeper may collect a nearby slow loose ball but advance bounded")
	var results: Dictionary={Keep.CATCH:0,Keep.PARRY:0,Keep.MISS:0}
	for x in [0.0,0.5,1.0,1.5,2.6]:
		for spd in [10.0,20.0,28.0]:
			var result:=Keep.save_result(high,keeper,Vector3(x,0.5,50.6),Vector3(0,0,spd),axis,0.45,0)
			results[result]+=1
	check(results[Keep.CATCH]>0 and results[Keep.PARRY]>0 and results[Keep.MISS]>0,"Deterministic 15-scenario shot grid contains catches, parries and misses")
	print("Keeper shot grid (not a real-world save-rate estimate): ",results)
	var m:=Practice.instantiate()
	add_child(m)
	await frames(4)
	m.ai_enabled=false
	var touch: Control=m.hud.controls
	check(touch.action_rects.keys()==Game.ATTACK_ACTIONS,"Attack offers Through, Shoot, Pass and Sprint & Skill")
	var fits:=true
	var circles:=true
	var non_overlap:=true
	var rects: Array=touch.action_rects.values()
	for i in range(rects.size()):
		var rect: Rect2=rects[i]
		fits=fits and rect.position.x>=0 and rect.position.y>=0 and rect.end.x<=1280 and rect.end.y<=720
		circles=circles and rect.size==Vector2(90,90) and touch.hit_action(rect.get_center())!="" and touch.hit_action(rect.position+Vector2(2,2))==""
		for j in range(i+1,rects.size()):
			non_overlap=non_overlap and rect.get_center().distance_to(rects[j].get_center())>=90
	check(fits and circles and non_overlap,"Medium 90 logical-pixel circular hit regions fit and do not overlap")
	check(touch.hit_action(Vector2(1200,400))=="","Unused pitch space is not an action button")
	var p: CharacterBody3D=m.controlled
	check(p.left_knee!=null and p.right_knee!=null and p.left_elbow!=null and p.left_ankle!=null,"Original model has independently articulated knees, elbows and ankles")
	check(p.mesh_cache.size()<28 and p.mesh_cache==m.away_players[4].mesh_cache,"Mesh resources are shared across original footballers")
	check(m.stadium.turf_tiles[0].material_override.albedo_texture!=null and m.stadium.turf_tiles[0].material_override.albedo_texture==m.stadium.turf_tiles[1].material_override.albedo_texture,"Pitch stripes share mipmapped grass texture")
	check(ProjectSettings.get_setting("physics/common/physics_interpolation") and Engine.physics_ticks_per_second==60,"Physics interpolation configured with fixed 60 Hz simulation")
	var initial_quality: String=m.stadium.quality_mode
	m.hud.quality_button.pressed.emit()
	check(m.stadium.quality_mode!=initial_quality,"Match graphics quality button switches Eco/Standard")
	check(touch.pointer_down(1,touch.pad_center+Vector2(60,0)) and touch.pointer_down(2,touch.action_rects["SPRINT & SKILL"].get_center()),"Independent fingers captured for movement and sprint")
	# Use an elapsed hold (not wall-clock assumptions about headless frame speed).
	touch.down_times[2]=Time.get_ticks_msec()-400
	var before: Vector3=p.global_position
	var max_step:=0.0
	var max_speed:=0.0
	var max_delta:=0.0
	var prior_velocity:=Game.horizontal(p.velocity)
	for i in range(90):
		await frames(1)
		var vel:=Game.horizontal(p.velocity)
		max_speed=maxf(max_speed,vel.length())
		max_delta=maxf(max_delta,(vel-prior_velocity).length())
		max_step=maxf(max_step,p.global_position.distance_to(before))
		before=p.global_position
		prior_velocity=vel
	check(max_speed>5.0 and max_speed<=8.4 and max_step<0.18,"Held sprint reaches bounded athletic speed without teleport steps")
	check(max_delta<0.31,"Acceleration increases gradually rather than changing velocity abruptly")
	check(p.stride_phase>=0 and p.stride_phase<1 and p.left_knee.rotation.x<=0.01 and p.left_knee.rotation.x>=-1.66,"Speed-driven gait keeps knee bend within anatomical limit")
	var last_yaw: float=p.rotation.y
	touch.move_pointer(1,touch.pad_center+Vector2(-60,0))
	await frames(1)
	check(absf(wrapf(p.rotation.y-last_yaw,-PI,PI))<=p.TURN_RATE/60.0+0.002,"Reversing joystick respects turn-rate limit")
	touch.pointer_up(2)
	check(touch.movement.x< -0.6 and not touch.is_held("SPRINT") and p.skill_time==0,"Long sprint release keeps movement and does not trigger skill")
	touch.pointer_up(1)
	await frames(35)
	check(Game.horizontal(p.velocity).length()<0.12 and p.gait_speed<0.25,"Releasing joystick brakes smoothly into idle")
	m.reset_match()
	await frames(3)
	p=m.controlled
	var sprint_center: Vector2=touch.action_rects["SPRINT & SKILL"].get_center()
	check(touch.pointer_down(3,sprint_center) and touch.pointer_up(3),"Short Sprint & Skill tap captured")
	await frames(3)
	check(p.skill_time>0 and p.skill_cooldown>0 and m.possessor==p,"Short tap executes body feint while retaining possession")
	check(not m.perform_action("SKILL"),"Skill cooldown prevents spam")
	touch.pointer_down(4,sprint_center)
	touch.pointer_up(4,true)
	check(not touch.active_actions.has(4),"Canceled touch clears pointer without converting to skill")
	var opponent: CharacterBody3D=m.away_players[5]
	opponent.reset_pose(Vector3(0,0,3))
	p.reset_pose(Vector3(0,0,4.12))
	m.award_possession(opponent)
	m.select_player(p)
	await get_tree().process_frame
	await get_tree().process_frame
	check(touch.action_rects.keys()==Game.DEFENCE_ACTIONS,"Defence offers 2nd Def, Slide, Switch and Sprint & Tackle")
	var def_center: Vector2=touch.action_rects["2ND DEF"].get_center()
	check(touch.pointer_down(5,def_center) and touch.is_held("PRESS"),"2nd Defender button holds teammate pressure")
	touch.pointer_up(5)
	check(not touch.is_held("PRESS"),"Releasing 2nd Defender ends pressure")
	check(touch.pointer_down(6,touch.action_rects["SPRINT & TACKLE"].get_center()) and touch.is_held("SPRINT"),"Sprint & Tackle press begins sprint and standing challenge")
	await frames(3)
	check(m.possessor==p,"Defensive button actually wins reachable ball")
	touch.pointer_up(6)
	check(not touch.is_held("SPRINT"),"Context change/release does not leave sprint stuck")
	# Exercise the other five actual touchscreen action routes, not just method calls.
	var touch_id:=20
	for action in ["PASS","THROUGH","SHOOT"]:
		m.reset_match()
		await frames(3)
		await get_tree().process_frame
		await get_tree().process_frame
		var center: Vector2=touch.action_rects[action].get_center()
		var pressed: bool=touch.pointer_down(touch_id,center)
		touch.pointer_up(touch_id)
		touch_id+=1
		await frames(2)
		check(pressed and m.possessor==null and not m.ball.freeze and m.ball.linear_velocity.length()>7.0,"Touch "+action+" launches a real football")
	m.reset_match()
	await frames(3)
	p=m.controlled
	opponent=m.away_players[6]
	opponent.reset_pose(Vector3(0,0,3))
	p.reset_pose(Vector3(0,0,4.8))
	m.award_possession(opponent)
	m.select_player(p)
	await get_tree().process_frame
	await get_tree().process_frame
	var previous: CharacterBody3D=m.controlled
	touch.pointer_down(24,touch.action_rects.SWITCH.get_center())
	touch.pointer_up(24)
	await frames(2)
	check(m.controlled!=previous,"Touch SWITCH selects another footballer")
	m.select_player(p)
	p.tackle_cooldown=0
	touch.pointer_down(25,touch.action_rects.SLIDE.get_center())
	touch.pointer_up(25)
	await frames(2)
	check(m.possessor==p and p.slide_time>0,"Touch SLIDE executes a reachable slide challenge")
	# 2nd Defender: nearest unselected teammate actually approaches the ball.
	m.reset_match()
	p=m.home_players[5]
	opponent=m.away_players[5]
	for player in m.home_players:
		if player!=p:
			player.reset_pose(Vector3(19+player.slot*0.3,0,18))
	var helper: CharacterBody3D=m.home_players[6]
	helper.reset_pose(Vector3(5,0,1))
	p.reset_pose(Vector3(0,0,2))
	opponent.reset_pose(Vector3(0,0,0))
	m.award_possession(opponent)
	m.select_player(p)
	m.ai_enabled=true
	m.decision_timer=5.0
	await get_tree().process_frame
	await get_tree().process_frame
	var initial_dist: float=Game.horizontal(helper.global_position-opponent.global_position).length()
	touch.pointer_down(26,touch.action_rects["2ND DEF"].get_center())
	await frames(22)
	check(Game.horizontal(helper.global_position-opponent.global_position).length()<initial_dist-0.1,"Held 2nd Defender sends a supporting teammate toward opponent")
	touch.pointer_up(26)
	m.ai_enabled=false
	# Confirm keeper catch and parry affect the real match ball.
	m.reset_match()
	m.ai_enabled=true
	var gk: CharacterBody3D=m.away_players[0]
	gk.record.attributes.goalkeeping=145
	gk.reset_pose(Vector3(0,0,-51))
	gk.keeper_reaction=0.5
	m.possessor=null
	m.last_kicker=null
	m.pickup_lock=0
	m.kicker_lock=0
	m.ball.reset_ball(Vector3(0.1,0.5,-50.65))
	m.ball.enable_physics()
	m.ball.linear_velocity=Vector3(0,0,-12)
	check(m.try_keeper_saves() and m.possessor==gk and m.ball.freeze and m.keeper_catches[1]==1 and gk.keeper_holding and m.ball.global_position.y>1.0,"Keeper catch transfers possession and holds physical ball at chest height")
	var challenger: CharacterBody3D=m.home_players[4]
	challenger.reset_pose(Vector3(0,0,-50.1))
	check(not m.attempt_tackle(challenger) and m.possessor==gk,"A keeper holding the ball cannot be tackled out of their hands")
	m.ai_enabled=false
	gk.keeper_hold_seconds=4
	m.drive_ai(1.0/60)
	check(m.possessor==null and not gk.keeper_holding and not m.ball.freeze,"Keeper automatically distributes after bounded hold time")
	m.ai_enabled=true
	m.possessor=null
	gk.keeper_holding=false
	gk.keeper_recovery=0
	gk.keeper_reaction=0.5
	m.last_kicker=null
	m.kicker_lock=0
	m.pickup_lock=0
	m.ball.reset_ball(Vector3(0.6,0.7,-50.6))
	m.ball.enable_physics()
	m.ball.linear_velocity=Vector3(0,0,-23)
	check(m.try_keeper_saves() and not m.ball.freeze and m.ball.linear_velocity.z>0 and m.keeper_parries[1]==1 and m.last_touch_team==Game.AWAY,"Keeper parry leaves ball physical and updates last touch")
	# Two physical shot trajectories: one reachable, one too quick/wide.
	m.reset_match()
	m.ai_enabled=true
	for player in m.all_players:
		if player.role!="GK":
			player.reset_pose(Vector3(27 if player.team==Game.HOME else -27,0,20+player.slot))
	gk=m.away_players[0]
	gk.reset_pose(Vector3(0,0,-51))
	gk.record.attributes.goalkeeping=145
	m.possessor=null
	m.last_kicker=null
	m.kick_serial+=1
	m.pickup_lock=0
	m.ball.reset_ball(Vector3(0,0.13,-42))
	m.ball.enable_physics()
	m.ball.linear_velocity=Vector3(0,0,-13)
	await frames(57)
	check(m.keeper_catches[1]+m.keeper_parries[1]>0 and m.score_home==0,"Moving reachable shot intercepted during normal physics ticks")
	m.reset_match()
	m.ai_enabled=true
	for player in m.all_players:
		if player.role!="GK":
			player.reset_pose(Vector3(27 if player.team==Game.HOME else -27,0,20+player.slot))
	gk=m.away_players[0]
	gk.reset_pose(Vector3(0,0,-51))
	gk.record.attributes.goalkeeping=145
	m.possessor=null
	m.last_kicker=null
	m.last_touch_team=Game.HOME
	m.kick_serial+=1
	m.pickup_lock=0
	m.ball.reset_ball(Vector3(2.8,0.13,-50.7))
	m.ball.enable_physics()
	m.ball.linear_velocity=Vector3(0,0,-28)
	await frames(20)
	check(m.score_home==1 and m.keeper_catches[1]+m.keeper_parries[1]==0,"Fast placed shot physically beats even high-rated goalkeeper")
	m.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	var full:=Full.instantiate()
	add_child(full)
	await frames(3)
	full.ai_enabled=false
	full.begin_restart(Laws.PENALTY,Game.HOME,Laws.penalty_spot(Game.HOME,1))
	await get_tree().process_frame
	await get_tree().process_frame
	check(full.hud.controls.action_rects.keys()==["SHOOT"] and full.hud.controls.action_rects.SHOOT.size==Vector2(90,90),"Full match set-piece actions also use medium circles")
	full.restart_wait=1
	check(full.execute_restart("SHOOT") and full.state==Laws.LIVE and not full.ball.freeze,"Full-match penalty works with refined animation and physics")
	full.queue_free()
	await get_tree().process_frame
	finish()
