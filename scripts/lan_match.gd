extends "res://scripts/full_match.gd"
## One authoritative full match; guest renders snapshots and sends intents only.
const Protocol=preload("res://scripts/lan_protocol.gd")
const LanHUD=preload("res://scripts/lan_match_hud.gd")
var fixture:Dictionary={}
var authority_host:=false
var remote_controlled: CharacterBody3D
var away_formation:="4-3-3"
var remote_move:=Vector2.ZERO
var remote_sprint:=false
var remote_press:=false
var remote_tackle:=false
var remote_actions:Array[String]=[]
var remote_input_age:=100.0
var match_epoch:=0
var snapshot_seq:=0
var last_snapshot_seq:=-1
var snapshot_time:=0.0
var send_time:=0.0
var client_clock:=0
var targets:Array=[]
var ball_target:=Vector3.ZERO
var ball_rotation_target:=Vector3.ZERO
var remote_action_count:=0
var remote_input_count:=0
var received_snapshots:=0

func _ready() -> void:
	authority_host=LanSession.is_host
	fixture=LanSession.settings.duplicate(true)
	if fixture.is_empty():
		return
	super._ready()
	if not authority_host:
		for p in all_players:
			p.collision_layer=0
			p.collision_mask=0
		ball.freeze=true
		ball.collision_layer=0
		ball.collision_mask=0
	LanSession.attach_match(self)

func create_hud() -> CanvasLayer:
	return LanHUD.new()

func viewer_team() -> int:
	return Game.HOME if authority_host else Game.AWAY

func formation_for(team: int) -> String:
	return formation if team==Game.HOME else away_formation

func team_abbreviation(team: int) -> String:
	var home: String=fixture.home.club.abbreviation
	var away: String=fixture.away.club.abbreviation
	if home==away:
		return home+(" H" if team==Game.HOME else " A")
	return home if team==Game.HOME else away

func build_teams() -> void:
	formation=fixture.home.formation
	away_formation=fixture.away.formation
	var home_spawns:=Field.formation_positions(formation,true)
	var away_spawns:=Field.formation_positions(away_formation,false)
	var home_style: Dictionary=fixture.home.club.kits.home
	var away_style:=Protocol.choose_away_kit(home_style,fixture.away.club)
	var home_kit:=ClubRules.make_match_materials(home_style)
	var away_kit:=ClubRules.make_match_materials(away_style)
	var hk:=ClubRules.make_match_materials(fixture.home.club.kits.goalkeeper)
	var ak:=ClubRules.make_match_materials(fixture.away.club.kits.goalkeeper)
	for i in range(11):
		var home:=Player.new()
		home.name="HomePlayer%02d"%i
		var role:=Squad.role_for(formation,i)
		home.configure(fixture.home.players[i],Game.HOME,i,role,home_spawns[i],hk if role=="GK" else home_kit)
		add_child(home)
		home_players.append(home)
		all_players.append(home)
		var away:=Player.new()
		away.name="AwayPlayer%02d"%i
		var rival_role:=Squad.role_for(away_formation,i)
		away.configure(fixture.away.players[i],Game.AWAY,i,rival_role,away_spawns[i],ak if rival_role=="GK" else away_kit)
		add_child(away)
		away_players.append(away)
		all_players.append(away)

func set_team_player(p: CharacterBody3D) -> bool:
	if p==null:
		return false
	if p.team==viewer_team():
		if is_instance_valid(controlled):
			controlled.set_selected(false)
		controlled=p
		p.set_selected(true)
		return true
	if authority_host and p.team==Game.AWAY:
		remote_controlled=p
		return true
	return false

func select_possession_player(p: CharacterBody3D) -> void:
	set_team_player(p)

func select_restart_players(team: int, spot: Vector3) -> void:
	set_team_player(restart_taker)
	set_team_player(nearest(Laws.other(team),spot,false,false))

func selected_for(team: int) -> CharacterBody3D:
	return controlled if team==viewer_team() else remote_controlled

func nearest_other(team: int, point: Vector3, exclude: CharacterBody3D=null) -> CharacterBody3D:
	var group:=home_players if team==Game.HOME else away_players
	var nearest_player: CharacterBody3D
	var best:=INF
	for p in group:
		if p==exclude or p.role=="GK":
			continue
		var distance: float=Game.horizontal(p.global_position-point).length_squared()
		if distance<best:
			best=distance
			nearest_player=p
	return nearest_player

func action_mode() -> bool:
	return restart_team==viewer_team() if state==Laws.RESTART else (possessor!=null and possessor.team==viewer_team())

func clock_seconds() -> int:
	return super.clock_seconds() if authority_host else client_clock

func reset_match() -> void:
	if not authority_host and LanSession.state==LanSession.PLAYING:
		return
	super.reset_match()

func begin_restart(kind: String, team: int, spot: Vector3, preferred: CharacterBody3D=null) -> void:
	match_epoch+=1
	reset_remote_input()
	super.begin_restart(kind,team,spot,preferred)

func finish_period() -> void:
	match_epoch+=1
	reset_remote_input()
	super.finish_period()

func next_period() -> void:
	if authority_host and LanSession.state==LanSession.PLAYING:
		super.next_period()

func toggle_pause() -> void:
	if not authority_host or LanSession.state!=LanSession.PLAYING or state in [Laws.HALF_TIME,Laws.FULL_TIME]:
		return
	match_epoch+=1
	reset_remote_input()
	super.toggle_pause()

func reset_remote_input() -> void:
	remote_move=Vector2.ZERO
	remote_sprint=false
	remote_press=false
	remote_tackle=false
	remote_actions.clear()
	remote_input_age=100.0

func receive_input(move: Vector2, sprint: bool, press: bool, tackle: bool) -> void:
	if not authority_host or match_paused:
		return
	remote_input_count+=1
	remote_move=move
	remote_sprint=sprint
	remote_press=press
	remote_tackle=tackle
	remote_input_age=0.0

func receive_action(action: String) -> void:
	if authority_host and not match_paused and remote_actions.size()<8:
		remote_action_count+=1
		remote_actions.append(action)

func queue_action(action: String) -> void:
	if LanSession.state!=LanSession.PLAYING or not action in Protocol.ACTIONS or match_paused or state in [Laws.HALF_TIME,Laws.FULL_TIME]:
		return
	if authority_host:
		if action_queue.size()<8:
			action_queue.append(action)
	else:
		LanSession.send_action(match_epoch,action)

func team_direction(team: int, movement: Vector2, set_piece: bool=false) -> Vector3:
	var axis:=attack_axis(team)
	if set_piece:
		return (Vector3(-axis.z,0,0)*movement.x-axis*movement.y).limit_length(1.0)
	return (axis*movement.x-Vector3(axis.z,0,0)*movement.y).limit_length(1.0)

func restart_direction() -> Vector3:
	var move:=user_direction if restart_team==Game.HOME else remote_move
	return team_direction(restart_team,move,restart_kind in [Laws.PENALTY,Laws.FREE_KICK,Laws.INDIRECT])

func controls_available() -> bool:
	return LanSession.state==LanSession.PLAYING and (authority_host or last_snapshot_seq>=0) and not match_paused and state not in [Laws.HALF_TIME,Laws.FULL_TIME] and (state!=Laws.RESTART or restart_team==viewer_team())

func execute_restart(action: String) -> bool:
	var ok:=super.execute_restart(action)
	if ok:
		match_epoch+=1
		reset_remote_input()
	return ok

func perform_for(team: int, action: String) -> bool:
	if match_paused or not authority_host:
		return false
	if state==Laws.RESTART:
		return restart_team==team and execute_restart(action)
	if state!=Laws.LIVE:
		return false
	var p:=selected_for(team)
	if p==null or p.team!=team:
		return false
	var aim:=team_direction(team,user_direction if team==Game.HOME else remote_move)
	match action:
		"PASS": return pass_ball(p,aim)
		"THROUGH": return pass_ball(p,aim,true)
		"CHIP": return pass_ball(p,aim,false,true)
		"SHOOT": return shoot_ball(p,aim)
		"SWITCH": return set_team_player(nearest_other(team,ball.global_position,p))
		"TACKLE": return attempt_tackle(p)
		"SLIDE": return attempt_tackle(p,true)
		"SKILL": return possessor==p and p.begin_skill(aim)
		"CLEAR":
			if possessor==p or (possessor==null and Game.horizontal(p.global_position-ball.global_position).length()<1.15):
				return launch(p,attack_axis(team),23,4.2)
	return false

func perform_action(action: String) -> bool:
	return perform_for(Game.HOME,action)

func sample_local() -> void:
	var keyboard:=Input.get_vector("fca_left","fca_right","fca_up","fca_down")
	user_direction=keyboard if keyboard.length_squared()>0.01 else hud.controls.movement
	sprint_held=Input.is_action_pressed("fca_sprint") or hud.controls.is_held("SPRINT")
	press_held=not action_mode() and (Input.is_action_pressed("fca_action3") or hud.controls.is_held("PRESS"))
	tackle_held=not action_mode() and hud.controls.is_held("SPRINT & TACKLE")
	if state==Laws.RESTART:
		if restart_team!=viewer_team():
			return
		if Input.is_action_just_pressed("fca_action1"):
			queue_action("PASS")
		if Input.is_action_just_pressed("fca_action2") or Input.is_action_just_pressed("fca_action4"):
			queue_action("CHIP")
		if Input.is_action_just_pressed("fca_action3"):
			queue_action("SHOOT")
		return
	if Input.is_action_just_pressed("fca_skill") and action_mode():
		queue_action("SKILL")
	if Input.is_action_just_pressed("fca_action1"):
		queue_action("PASS" if action_mode() else "TACKLE")
	if Input.is_action_just_pressed("fca_action2"):
		queue_action("THROUGH" if action_mode() else "SLIDE")
	if Input.is_action_just_pressed("fca_action3") and action_mode():
		queue_action("SHOOT")
	if Input.is_action_just_pressed("fca_action4"):
		queue_action("CHIP" if action_mode() else "CLEAR")
	if Input.is_action_just_pressed("fca_switch"):
		queue_action("SWITCH")

func drive_ai(delta: float) -> void:
	# Host alone advances both sets of players, using mirrored human inputs.
	if possessor!=null and possessor.keeper_holding:
		possessor.keeper_hold_seconds+=delta
		if possessor.keeper_hold_seconds>=4.0:
			pass_ball(possessor,attack_axis(possessor.team))
	var point:=Game.horizontal(ball.global_position)
	update_keeper_reactions(delta)
	var home_chaser:=nearest_other(Game.HOME,point,controlled)
	var away_chaser:=nearest_other(Game.AWAY,point,remote_controlled)
	for p in all_players:
		var team: int=p.team
		var selected:=selected_for(team)
		var axis:=attack_axis(team)
		var own: bool=possessor!=null and possessor.team==team
		var sprint:=sprint_held if team==Game.HOME else remote_sprint
		var press:=press_held if team==Game.HOME else remote_press
		var tackle:=tackle_held if team==Game.HOME else remote_tackle
		if p==selected:
			var manual:=team_direction(team,user_direction if team==Game.HOME else remote_move)
			if tackle and possessor!=null and not own and manual.length_squared()<0.01:
				manual=Game.horizontal(possessor.global_position-p.global_position).limit_length(1.0)
			p.drive(manual.limit_length(0.72) if p.keeper_holding else manual,sprint and not p.keeper_holding,p==possessor,delta)
			continue
		if p.role=="GK":
			var target:=Keeper.position_target(point,ball.linear_velocity,p.global_position,axis,p.keeper_reaction>=Keeper.reaction_seconds(p.record),possessor==null)
			if p==possessor:
				target=p.global_position
			var offset:=Game.horizontal(target-p.global_position)
			p.drive(offset.limit_length(0.82) if offset.length()>0.22 else Vector3.ZERO,false,p==possessor,delta)
			continue
		var chaser: bool=p==(home_chaser if team==Game.HOME else away_chaser)
		var destination: Vector3
		var run:=false
		if not own and chaser and (press or possessor==null or (selected!=null and selected.global_position.distance_to(point)>12.0)):
			destination=point
			run=true
		else:
			var shift:=clampf(point.z*0.62+axis.z*(17 if own else 8),-33,33)
			destination=Vector3(p.anchor.x*0.88+point.x*0.15,0,p.anchor.z+shift)
			if own:
				destination.z+=axis.z*5
		var offset:=Game.horizontal(Game.clamp_position(destination,-1.5)-p.global_position)
		p.drive(offset.limit_length(1.0)*clampf(offset.length()/2.0,0,1) if offset.length()>0.35 else Vector3.ZERO,run,p==possessor,delta)
	if possessor!=null and not possessor.keeper_holding:
		var defending:=Laws.other(possessor.team)
		var selected:=selected_for(defending)
		var held:=tackle_held if defending==Game.HOME else remote_tackle
		if held and selected!=null and selected.tackle_cooldown<=0 and Game.horizontal(selected.global_position-possessor.global_position).length()<=Game.tackle_range(selected.record,false):
			attempt_tackle(selected)
		elif possessor!=null:
			var support:=home_chaser if defending==Game.HOME else away_chaser
			if support!=null and support.tackle_cooldown<=0 and Game.horizontal(support.global_position-possessor.global_position).length()<1.0:
				attempt_tackle(support)

func process_actions() -> void:
	var epoch:=match_epoch
	var local:=action_queue.duplicate()
	var remote:=remote_actions.duplicate()
	action_queue.clear()
	remote_actions.clear()
	# Alternate first priority each snapshot to avoid a permanent home tie bias.
	var first:=Game.HOME if snapshot_seq%2==0 else Game.AWAY
	for team in [first,Laws.other(first)]:
		var actions: Array=local if team==Game.HOME else remote
		for action in actions:
			if match_epoch!=epoch or match_paused:
				return
			var old_state:=state
			perform_for(team,action)
			if state!=old_state:
				return

func step_host(delta: float) -> void:
	if Input.is_action_just_pressed("fca_pause"):
		toggle_pause()
	if match_paused:
		return
	if state in [Laws.HALF_TIME,Laws.FULL_TIME]:
		return
	remote_input_age+=delta
	if remote_input_age>0.4:
		remote_move=Vector2.ZERO
		remote_sprint=false
		remote_press=false
		remote_tackle=false
	sample_local()
	if state==Laws.RESTART:
		restart_wait+=delta
		var move:=user_direction if restart_team==Game.HOME else remote_move
		kick_aim=clampf(kick_aim+move.x*delta*1.5,-1,1)
		process_actions()
		return
	half_seconds=minf(half_seconds+delta,half_real_seconds)
	elapsed=2700.0*(half-1)+2700.0*half_seconds/half_real_seconds
	if half_seconds>=half_real_seconds:
		finish_period()
		return
	message_timer=maxf(0,message_timer-delta)
	pickup_lock=maxf(0,pickup_lock-delta)
	kicker_lock=maxf(0,kicker_lock-delta)
	process_actions()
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

func _physics_process(delta: float) -> void:
	if camera==null or hud==null or LanSession.state!=LanSession.PLAYING:
		return
	if authority_host:
		step_host(delta)
		snapshot_time+=delta
		if snapshot_time>=1.0/Protocol.SNAPSHOT_HZ:
			snapshot_time=fmod(snapshot_time,1.0/Protocol.SNAPSHOT_HZ)
			LanSession.publish(make_snapshot())
	else:
		if last_snapshot_seq>=0:
			if not match_paused and not state in [Laws.HALF_TIME,Laws.FULL_TIME]:
				sample_local()
			else:
				user_direction=Vector2.ZERO
				sprint_held=false
				press_held=false
				tackle_held=false
			send_time+=delta
			if send_time>=1.0/Protocol.INPUT_HZ:
				send_time=fmod(send_time,1.0/Protocol.INPUT_HZ)
				LanSession.send_input(match_epoch,user_direction,sprint_held,press_held,tackle_held)
			apply_targets(delta,false)
	update_camera(delta)

func index_of(p: CharacterBody3D) -> int:
	return all_players.find(p) if p!=null else -1

func from_index(index: int) -> CharacterBody3D:
	return all_players[index] if index>=0 and index<all_players.size() else null

func make_snapshot() -> Dictionary:
	snapshot_seq+=1
	var meta:=PackedInt32Array([snapshot_seq,match_epoch,half,clock_seconds(),score_home,score_away,index_of(controlled),index_of(remote_controlled),index_of(possessor),index_of(restart_taker),restart_team,1 if match_paused else 0,shots[0],shots[1],fouls[0],fouls[1],offsides[0],offsides[1],keeper_catches[0],keeper_catches[1],keeper_parries[0],keeper_parries[1],last_touch_team,kick_serial])
	return {"m":meta,"p":Protocol.encode_players(all_players),"b":ball.global_position,"r":ball.rotation,"s":state,"k":restart_kind,"spot":restart_spot,"a":Vector2(restart_wait,kick_aim),"note":message.left(96)}

func accept_snapshot(data: Dictionary) -> bool:
	if authority_host or not data.get("m") is PackedInt32Array or data.m.size()!=24 or not data.get("p") is PackedByteArray or data.p.size()!=Protocol.WORLD_BYTES:
		return false
	if not Protocol.finite_3(data.get("b")) or not Protocol.finite_3(data.get("r")) or not Protocol.finite_3(data.get("spot")) or not data.get("a") is Vector2 or not data.a.is_finite():
		return false
	if not data.get("s") in [Laws.LIVE,Laws.RESTART,Laws.HALF_TIME,Laws.FULL_TIME] or not data.get("k") is String or not data.get("note") is String:
		return false
	var m: PackedInt32Array=data.m
	if m[0]<=last_snapshot_seq or m[1]<match_epoch and last_snapshot_seq>=0 or m[2] not in [1,2] or m[3]<0 or m[3]>5400 or m[10] not in [0,1]:
		return false
	var snap: bool=last_snapshot_seq<0 or m[1]!=match_epoch or state!=data.s
	last_snapshot_seq=m[0]
	match_epoch=m[1]
	half=m[2]
	client_clock=m[3]
	elapsed=float(client_clock)
	score_home=m[4]
	score_away=m[5]
	state=data.s
	restart_kind=data.k
	restart_spot=data.spot
	restart_team=m[10]
	restart_wait=data.a.x
	kick_aim=data.a.y
	match_paused=m[11]==1
	shots=[m[12],m[13]]
	fouls=[m[14],m[15]]
	offsides=[m[16],m[17]]
	keeper_catches=[m[18],m[19]]
	keeper_parries=[m[20],m[21]]
	last_touch_team=m[22]
	kick_serial=m[23]
	possessor=from_index(m[8])
	restart_taker=from_index(m[9])
	var local:=from_index(m[7])
	if local!=null:
		set_team_player(local)
	message=data.note.left(96)
	targets.clear()
	for i in range(22):
		targets.append(Protocol.decode_player(data.p,i))
	ball_target=data.b
	ball_rotation_target=data.r
	received_snapshots+=1
	if snap:
		hud.controls.clear_inputs()
		apply_targets(0,true)
		camera_focus=Game.horizontal(ball_target)
		update_camera(1.0)
		camera.reset_physics_interpolation()
	return true

func apply_targets(delta: float, snap: bool) -> void:
	if targets.size()!=22:
		return
	var alpha:=1.0 if snap else 1.0-exp(-19.0*delta)
	for i in range(22):
		var p: CharacterBody3D=all_players[i]
		var target: Dictionary=targets[i]
		p.global_position=p.global_position.lerp(target.position,alpha)
		p.rotation.y=lerp_angle(p.rotation.y,target.yaw,alpha)
		p.facing=Vector3(-sin(p.rotation.y),0,-cos(p.rotation.y))
		p.velocity=target.velocity
		p.stamina=target.stamina
		p.slide_time=target.slide
		p.kick_time=target.kick
		p.kick_power=target.power
		p.skill_time=target.skill
		p.skill_side=target.skill_side
		p.keeper_dive=target.dive
		p.keeper_side=target.keeper_side
		p.keeper_holding=target.holding
		p.animate(delta if not match_paused else 0)
		if snap:
			p.reset_physics_interpolation()
	ball.global_position=ball.global_position.lerp(ball_target,alpha)
	ball.rotation=ball_rotation_target
	if snap:
		ball.reset_physics_interpolation()

func update_camera(delta: float) -> void:
	if camera==null:
		return
	var desired:=Game.horizontal(ball.global_position)
	var viewer:=viewer_team()
	var axis:=attack_axis(viewer)
	if state==Laws.RESTART and restart_team==viewer and restart_kind in [Laws.PENALTY,Laws.FREE_KICK,Laws.INDIRECT]:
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
	var side:=-axis.z
	camera.position=camera_focus+(Vector3(side*39,25,0) if wide_camera else Vector3(side*27,18,0))
	camera.look_at(camera_focus,Vector3.UP)
