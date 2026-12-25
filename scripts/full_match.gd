extends "res://scripts/training_match.gd"
## Separate timed arcade match; practice retains the previous phase's behaviour.
const Laws = preload("res://scripts/match_laws.gd")
const FullHUD = preload("res://scripts/full_match_hud.gd")
@export_range(30.0,300.0,1.0) var half_real_seconds := 90.0
var half := 1
var state := Laws.RESTART
var half_seconds := 0.0
var restart_kind := Laws.KICKOFF
var restart_team := Game.HOME
var restart_spot := Vector3.ZERO
var restart_taker: CharacterBody3D
var restart_wait := 0.0
var taking_restart := false
var restart_kicker: CharacterBody3D
var direct_restart_kind := ""
var previous_ball := Vector3.ZERO
var offside_players: Array = []
var fouls: Array[int] = [0,0]
var offsides: Array[int] = [0,0]
var shots: Array[int] = [0,0]
var last_restart := ""
var kick_aim := 0.0

func create_hud() -> CanvasLayer:
	return FullHUD.new()

func attack_axis(team: int) -> Vector3:
	return Laws.axis(team,half)

func reset_match() -> void:
	half=1
	half_seconds=0.0
	elapsed=0.0
	score_home=0
	score_away=0
	fouls=[0,0]
	offsides=[0,0]
	shots=[0,0]
	keeper_catches=[0,0]
	keeper_parries=[0,0]
	match_paused=false
	action_queue.clear()
	last_restart=""
	set_anchors()
	begin_restart(Laws.KICKOFF,Game.HOME,Vector3.ZERO)
	notify("First half • kickoff",2.0)
	update_camera(1.0)

func formation_for(team: int) -> String:
	return formation if team==Game.HOME else "4-3-3"

func set_anchors() -> void:
	for group in [home_players,away_players]:
		var home: bool=group==home_players
		var layout := Field.formation_positions(formation_for(Game.HOME if home else Game.AWAY),home)
		for p in group:
			p.anchor=layout[p.slot] if half==1 else -layout[p.slot]
			p.reset_pose(p.anchor)
			p.update_facing(attack_axis(p.team))

func clock_seconds() -> int:
	return mini(5400,2700*(half-1)+int(floor(2700.0*half_seconds/half_real_seconds)))

func result_text() -> String:
	if score_home>score_away:
		return "HOME WIN"
	if score_away>score_home:
		return "AWAY WIN"
	return "DRAW"

func stop_play() -> void:
	possessor=null
	last_kicker=null
	intended_receiver=null
	offside_players.clear()
	restart_kicker=null
	direct_restart_kind=""
	pickup_lock=0
	kicker_lock=0
	action_queue.clear()
	user_direction=Vector2.ZERO
	sprint_held=false
	press_held=false
	tackle_held=false
	if hud!=null:
		hud.controls.clear_inputs()
	for p in all_players:
		p.velocity=Vector3.ZERO
		p.slide_time=0
		p.keeper_holding=false
		p.animate(0)
	ball.freeze=true
	ball.linear_velocity=Vector3.ZERO
	ball.angular_velocity=Vector3.ZERO

func next_period() -> void:
	if state==Laws.HALF_TIME:
		half=2
		half_seconds=0
		set_anchors()
		begin_restart(Laws.KICKOFF,Game.AWAY,Vector3.ZERO)
		notify("Second half • sides switched",2.0)
	elif state==Laws.FULL_TIME:
		reset_match()

func finish_period() -> void:
	half_seconds=half_real_seconds
	elapsed=2700.0*half
	stop_play()
	state=Laws.HALF_TIME if half==1 else Laws.FULL_TIME
	notify("Half time" if half==1 else "Full time",1000.0)

func choose_taker(kind: String, team: int, spot: Vector3, preferred: CharacterBody3D) -> CharacterBody3D:
	var group := home_players if team==Game.HOME else away_players
	if kind==Laws.GOAL_KICK:
		return group[0]
	if kind==Laws.KICKOFF:
		for p in group:
			if p.role=="ST":
				return p
	if kind==Laws.PENALTY:
		var best: CharacterBody3D=group[1]
		for p in group:
			if p.role!="GK" and Game.stat(p.record,"shooting")>Game.stat(best.record,"shooting"):
				best=p
		return best
	if is_instance_valid(preferred) and preferred.team==team:
		return preferred
	return nearest(team,spot,false,false)

func begin_restart(kind: String, team: int, spot: Vector3, preferred: CharacterBody3D=null) -> void:
	stop_play()
	state=Laws.RESTART
	restart_kind=kind
	last_restart=kind
	restart_team=team
	restart_spot=Game.horizontal(spot)
	restart_wait=0.0
	kick_aim=0.0
	if kind==Laws.KICKOFF:
		for p in all_players:
			# Preserve stamina across ordinary goal celebrations; new half resets it.
			var energy: float=p.stamina
			p.reset_pose(p.anchor)
			p.stamina=energy
			p.update_facing(attack_axis(p.team))
	restart_taker=choose_taker(kind,team,restart_spot,preferred)
	var axis := attack_axis(team)
	var approach := axis
	if kind==Laws.THROW_IN:
		approach=Vector3(-signf(spot.x),0,0)
	elif kind==Laws.CORNER:
		approach=(Vector3(0,0,axis.z*(Field.HALF_LENGTH-10))-spot).normalized()
	# For a penalty, only the taker and defending goalkeeper stay in the box.
	if kind==Laws.PENALTY:
		var defenders := away_players if team==Game.HOME else home_players
		defenders[0].reset_pose(Vector3(0,0,axis.z*(Field.HALF_LENGTH-0.18)))
		defenders[0].update_facing(-axis)
		var i:=0
		for p in all_players:
			if p==restart_taker or p==defenders[0]:
				continue
			place_player(p,Vector3((float(i%10)-4.5)*3.5,0,axis.z*(Field.HALF_LENGTH-Field.PENALTY_DEPTH-3.0-float(i/10)*2)))
			i+=1
	else:
		space_restart_players(kind,team,spot)
		if kind==Laws.FREE_KICK:
			form_wall(team,spot)
	var offset:=0.8 if kind!=Laws.PENALTY else 2.3
	place_player(restart_taker,Game.clamp_position(spot-approach*offset,0.8))
	restart_taker.update_facing(approach)
	ball.reset_ball(restart_spot+Vector3.UP*(Field.BALL_RADIUS+0.012))
	previous_ball=ball.global_position
	last_touch_team=team
	if camera!=null:
		camera_focus=restart_spot
		update_camera(1.0)
		camera.reset_physics_interpolation()
	select_restart_players(team,spot)
	notify(kind+" • "+("Your team" if team==Game.HOME else "Rival"),1000.0)

func select_restart_players(team: int, spot: Vector3) -> void:
	if team==Game.HOME:
		select_player(restart_taker)
	else:
		select_player(nearest(Game.HOME,spot,false,true))

func restart_direction() -> Vector3:
	return camera_direction(user_direction)

func place_player(p: CharacterBody3D, point: Vector3) -> void:
	p.global_position=point
	p.velocity=Vector3.ZERO
	p.slide_time=0
	p.keeper_holding=false
	p.reset_physics_interpolation()
	p.update_facing(attack_axis(p.team))

func space_restart_players(kind: String, team: int, spot: Vector3) -> void:
	var radius := 2.0 if kind==Laws.THROW_IN else 9.15
	var opponent_axis := attack_axis(team)
	var index:=0
	for p in all_players:
		if p==restart_taker:
			continue
		var position := Game.horizontal(p.global_position)
		var enemy: bool=p.team!=team
		var offset := position-spot
		if kind==Laws.GOAL_KICK and enemy and Laws.in_penalty(position,team,half):
			position.z=attack_axis(team).z*(-Field.HALF_LENGTH+Field.PENALTY_DEPTH+1.5)
		if (enemy and offset.length()<radius) or offset.length()<1.1:
			# Fan nearby players back toward the field. Opponents cannot start on the ball.
			var fallback := Vector3(-signf(spot.x),0,-signf(spot.z))
			if fallback.length_squared()<0.1:
				fallback=-opponent_axis if enemy else opponent_axis
			var outward := offset.normalized() if offset.length()>0.1 else fallback.normalized()
			var clearance := radius+0.5 if enemy else 2.0
			position=Game.clamp_position(spot+outward*clearance,-0.3)
			if enemy and position.distance_to(spot)<radius:
				position=Game.clamp_position(spot+fallback.normalized()*(radius+1.0),-0.3)
			position.x+=0.12*float(index%5)
			position=Game.clamp_position(position,-0.2)
		# Kickoff opponents must stay in their own half.
		if kind==Laws.KICKOFF and enemy and position.dot(opponent_axis)<0.3:
			position.z=opponent_axis.z*maxf(radius,absf(position.z))
		place_player(p,position)
		index+=1

func form_wall(team: int, spot: Vector3) -> void:
	var axis:=attack_axis(team)
	var to_goal:=Vector3(0,0,axis.z*Field.HALF_LENGTH)-spot
	if to_goal.length()>32.0 or to_goal.length()<10.0:
		return
	var direction:=to_goal.normalized()
	var across:=Vector3(-direction.z,0,direction.x)
	var candidates:Array=[]
	for p in all_players:
		if p.team!=team and p.role!="GK":
			candidates.append(p)
	candidates.sort_custom(func(a,b): return a.global_position.distance_squared_to(spot)<b.global_position.distance_squared_to(spot))
	for i in range(mini(3,candidates.size())):
		place_player(candidates[i],Game.clamp_position(spot+direction*9.4+across*(float(i)-1.0)*0.76,-0.2))
		candidates[i].update_facing(-direction)

func action_mode() -> bool:
	return restart_team==Game.HOME if state==Laws.RESTART else super.action_mode()

func launch_origin(source: CharacterBody3D, flat: Vector3) -> Vector3:
	if not taking_restart:
		return super.launch_origin(source,flat)
	var origin:=restart_spot+Vector3.UP*(Field.BALL_RADIUS+0.035)
	if restart_kind==Laws.THROW_IN:
		origin.x-=signf(restart_spot.x)*0.22
		origin.y=1.65
	return origin

func launch(source: CharacterBody3D, direction: Vector3, speed: float, lift: float, receiver: CharacterBody3D=null) -> bool:
	if state!=Laws.LIVE:
		return false
	offside_players.clear()
	var source_position := restart_spot if taking_restart else ball.global_position
	if not (taking_restart and Laws.offside_exempt(restart_kind)):
		var team: int=source.team
		var defenders: Array=[]
		for p in all_players:
			if p.team!=team:
				defenders.append(p.global_position)
		for p in all_players:
			if p.team==team and p!=source and Laws.offside_position(p.global_position,source_position,defenders,attack_axis(team)):
				offside_players.append(p)
	var ok := super.launch(source,direction,speed,lift,receiver)
	if ok:
		previous_ball=ball.global_position
	return ok

func execute_restart(action: String) -> bool:
	if state!=Laws.RESTART or match_paused or restart_wait<0.45 or action not in Laws.allowed_actions(restart_kind):
		return false
	var source := restart_taker
	var axis := attack_axis(restart_team)
	var aim := restart_direction()
	var receiver: CharacterBody3D
	var direction := axis
	var speed := 15.0
	var lift := 0.0
	if action=="SHOOT":
		var target:=Vector3(-axis.z*kick_aim*2.65,0,axis.z*(Field.HALF_LENGTH+0.6))
		direction=target-restart_spot
		speed=Game.shot_speed(source.record)*0.92
		lift=1.5 if restart_kind==Laws.PENALTY else 3.4
		shots[restart_team]+=1
	else:
		var group := home_players if restart_team==Game.HOME else away_players
		var points: Array=[]
		var candidates: Array=[]
		if aim.length_squared()<0.05:
			aim=axis
			if restart_kind==Laws.CORNER or restart_kind==Laws.THROW_IN:
				aim=Vector3(-signf(restart_spot.x),0,axis.z*0.4).normalized()
		for p in group:
			if p!=source:
				candidates.append(p)
				points.append(p.global_position)
		var idx:=Game.choose_pass(restart_spot,aim,points,restart_team,false,axis)
		if idx>=0:
			receiver=candidates[idx]
			direction=receiver.global_position-restart_spot
		else:
			direction=aim
		speed=clampf(9+Game.horizontal(direction).length()*0.38,11,22)
		if restart_kind==Laws.THROW_IN:
			if direction.x*restart_spot.x>=-0.01:
				direction.x=-signf(restart_spot.x)*maxf(2.0,absf(direction.x))
			speed=minf(speed,15.0)
			lift=2.6
		elif action=="CHIP":
			lift=5.6
	if direction.length_squared()<0.01:
		direction=axis
	state=Laws.LIVE
	taking_restart=true
	var ok:=launch(source,direction,speed,lift,receiver)
	taking_restart=false
	if not ok:
		state=Laws.RESTART
		return false
	restart_kicker=source
	direct_restart_kind=restart_kind
	decision_timer=0.8
	message_timer=1.0
	hud.controls.clear_inputs()
	notify(restart_kind+" taken",1.2)
	return true

func perform_action(action: String) -> bool:
	if state==Laws.RESTART:
		return restart_team==Game.HOME and execute_restart(action)
	if state!=Laws.LIVE:
		return false
	return super.perform_action(action)

func shoot_ball(source: CharacterBody3D, aim: Vector3) -> bool:
	var ok:=super.shoot_ball(source,aim)
	if ok:
		shots[source.team]+=1
	return ok

func award_possession(player: CharacterBody3D) -> void:
	if state!=Laws.LIVE or player==null:
		return
	if player in offside_players:
		offsides[player.team]+=1
		begin_restart(Laws.INDIRECT,Laws.other(player.team),Game.clamp_position(Game.horizontal(player.global_position),-0.2))
		notify("Offside • indirect free kick",1000.0)
		return
	if player==restart_kicker:
		begin_restart(Laws.INDIRECT,Laws.other(player.team),Game.clamp_position(Game.horizontal(player.global_position),-0.2))
		notify("Double touch • indirect free kick",1000.0)
		return
	offside_players.clear()
	restart_kicker=null
	direct_restart_kind=""
	super.award_possession(player)

func on_keeper_parry() -> void:
	restart_kicker=null
	direct_restart_kind=""

func attempt_tackle(player: CharacterBody3D, slide: bool=false) -> bool:
	if state!=Laws.LIVE or (possessor!=null and possessor.keeper_holding):
		return false
	if slide and player!=null and player.tackle_cooldown<=0 and possessor!=null and possessor.team!=player.team:
		var distance:=Game.horizontal(player.global_position-possessor.global_position).length()
		if distance<=Game.tackle_range(player.record,true) and Laws.rear_slide(player.global_position,possessor.global_position,possessor.facing):
			var victim:=possessor
			var spot:=Game.horizontal(victim.global_position)
			var team: int=victim.team
			fouls[player.team]+=1
			var penalty:=Laws.in_penalty(spot,player.team,half)
			begin_restart(Laws.PENALTY if penalty else Laws.FREE_KICK,team,Laws.penalty_spot(team,half) if penalty else Game.clamp_position(spot,-0.2),null if penalty else victim)
			notify("Foul • "+restart_kind,1000.0)
			return false
	return super.attempt_tackle(player,slide)

func team_abbreviation(team: int) -> String:
	return ClubStore.get_profile().abbreviation if team==Game.HOME else "RIV"

func check_boundaries() -> void:
	if state!=Laws.LIVE:
		return
	var event:=Laws.classify_boundary(ball.global_position,last_touch_team,half,previous_ball)
	previous_ball=ball.global_position
	if event.is_empty():
		return
	if event.kind==Laws.GOAL:
		var scoring: int=event.team
		if not direct_restart_kind.is_empty():
			# A restart cannot be kicked directly into one's own goal; an
			# indirect free kick or throw-in cannot score without another touch.
			if scoring!=last_touch_team:
				var e: int=event.end
				begin_restart(Laws.CORNER,scoring,Vector3(Field.HALF_WIDTH-0.3,0,e*(Field.HALF_LENGTH-0.3)))
				return
			if direct_restart_kind in [Laws.INDIRECT,Laws.THROW_IN,Laws.DROP]:
				begin_restart(Laws.GOAL_KICK,Laws.other(scoring),Laws.goal_kick_spot(event.end,0))
				return
		if scoring==Game.HOME:
			score_home+=1
		else:
			score_away+=1
		begin_restart(Laws.KICKOFF,Laws.other(scoring),Vector3.ZERO)
		notify("GOAL • "+team_abbreviation(scoring),1000.0)
	else:
		begin_restart(event.kind,event.team,event.spot)

func gather_restart_input(delta: float) -> void:
	var keyboard:=Input.get_vector("fca_left","fca_right","fca_up","fca_down")
	user_direction=keyboard if keyboard.length_squared()>0.01 else hud.controls.movement
	kick_aim=clampf(kick_aim+user_direction.x*delta*1.5,-1,1)
	if Input.is_action_just_pressed("fca_action1"):
		queue_action("PASS")
	if Input.is_action_just_pressed("fca_action2") or Input.is_action_just_pressed("fca_action4"):
		queue_action("CHIP")
	if Input.is_action_just_pressed("fca_action3"):
		queue_action("SHOOT")

func _physics_process(delta: float) -> void:
	if camera==null or hud==null:
		return
	if Input.is_action_just_pressed("fca_restart"):
		reset_match()
	if Input.is_action_just_pressed("fca_pause"):
		toggle_pause()
	if match_paused:
		return
	if state in [Laws.HALF_TIME,Laws.FULL_TIME]:
		if Input.is_action_just_pressed("fca_action1"):
			next_period()
		return
	if state==Laws.RESTART:
		restart_wait+=delta
		if restart_team==Game.HOME:
			gather_restart_input(delta)
			var pending:=action_queue.duplicate()
			action_queue.clear()
			for action in pending:
				if perform_action(action):
					break
		elif ai_enabled and restart_wait>=1.25:
			var action: String="SHOOT" if restart_kind==Laws.PENALTY or (restart_kind==Laws.FREE_KICK and restart_spot.dot(attack_axis(restart_team))>28.0) else ("CHIP" if restart_kind==Laws.CORNER or restart_kind==Laws.GOAL_KICK else "PASS")
			execute_restart(action)
		update_camera(delta)
		return
	half_seconds=minf(half_seconds+delta,half_real_seconds)
	elapsed=2700.0*(half-1)+2700.0*half_seconds/half_real_seconds
	if half_seconds>=half_real_seconds:
		finish_period()
		return
	message_timer=maxf(0,message_timer-delta)
	pickup_lock=maxf(0,pickup_lock-delta)
	kicker_lock=maxf(0,kicker_lock-delta)
	decision_timer=maxf(0,decision_timer-delta)
	gather_input()
	var pending:=action_queue.duplicate()
	action_queue.clear()
	for action in pending:
		perform_action(action)
	if state!=Laws.LIVE:
		return
	drive_ai(delta)
	if state!=Laws.LIVE:
		return
	if possessor!=null:
		update_possessed_ball()
	check_boundaries()
	if state==Laws.LIVE:
		collect_free_ball()
	update_camera(delta)

func update_camera(delta: float) -> void:
	var desired:=Game.horizontal(ball.global_position)
	if state==Laws.RESTART and restart_kind in [Laws.PENALTY,Laws.FREE_KICK,Laws.INDIRECT] and restart_team==Game.HOME:
		var axis:=attack_axis(restart_team)
		var target:=Vector3(-axis.z*kick_aim*2.65,0,axis.z*Field.HALF_LENGTH)
		var aim:=Game.horizontal(target-restart_spot).normalized()
		if aim.length_squared()<0.05:
			aim=axis
		camera.position=restart_spot-aim*8.5+Vector3(0,3.3,0)
		camera.look_at(restart_spot+aim*11+Vector3.UP*0.8,Vector3.UP)
		camera_focus=restart_spot
		return
	if controlled!=null and state==Laws.LIVE:
		desired=desired.lerp(Game.horizontal(controlled.global_position),0.25)
	desired.x=clampf(desired.x,-25,25)
	desired.z=clampf(desired.z,-44,44)
	camera_focus=camera_focus.lerp(desired,1.0-exp(-5.8*delta))
	var side := -attack_axis(Game.HOME).z
	var offset := Vector3(side*39,25,0) if wide_camera else Vector3(side*27,18,0)
	camera.position=camera_focus+offset
	camera.look_at(camera_focus,Vector3.UP)

func toggle_pause() -> void:
	if state not in [Laws.HALF_TIME,Laws.FULL_TIME]:
		super.toggle_pause()
