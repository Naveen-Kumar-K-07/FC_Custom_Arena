extends Node3D
## Offline arcade training match; full laws, set pieces and multiplayer come later.
signal back_requested
const Game = preload("res://scripts/gameplay_rules.gd")
const Field = preload("res://scripts/stadium_rules.gd")
const Keeper = preload("res://scripts/keeper_rules.gd")
const Squad = preload("res://scripts/squad_rules.gd")
const ClubRules = preload("res://scripts/club_rules.gd")
const Stadium = preload("res://scenes/arena_stadium.tscn")
const Player = preload("res://scripts/match_player.gd")
const HUD = preload("res://scripts/match_hud.gd")
var stadium: Node3D
var ball: RigidBody3D
var camera: Camera3D
var hud: CanvasLayer
var home_players: Array = []
var away_players: Array = []
var all_players: Array = []
var controlled: CharacterBody3D
var possessor: CharacterBody3D
var last_kicker: CharacterBody3D
var intended_receiver: CharacterBody3D
var last_touch_team := Game.HOME
var pickup_lock := 0.0
var kicker_lock := 0.0
var decision_timer := 0.0
var score_home := 0
var score_away := 0
var elapsed := 0.0
var match_paused := false
var saved_ball_velocity := Vector3.ZERO
var saved_ball_angular := Vector3.ZERO
var saved_ball_frozen := true
var ai_enabled := true
var wide_camera := false
var camera_focus := Vector3.ZERO
var user_direction := Vector2.ZERO
var sprint_held := false
var press_held := false
var tackle_held := false
var kick_serial := 0
var keeper_catches: Array[int] = [0,0]
var keeper_parries: Array[int] = [0,0]
var action_queue: Array[String] = []
var message := "Practice match"
var message_timer := 0.0
var formation := "4-3-3"
var guest_count := 0

func _ready() -> void:
	add_input_actions()
	stadium=Stadium.instantiate()
	stadium.name="MatchStadium"
	add_child(stadium)
	ball=stadium.ball
	formation=SquadStore.active_formation
	build_teams()
	apply_match_quality()
	camera=Camera3D.new()
	camera.name="FollowCamera"
	camera.fov=56
	camera.near=0.08
	camera.far=200
	add_child(camera)
	camera.make_current()
	hud=create_hud()
	hud.name="MatchHUD"
	hud.match_host=self
	add_child(hud)
	hud.back_requested.connect(back_requested.emit)
	hud.action_requested.connect(queue_action)
	hud.pause_requested.connect(toggle_pause)
	hud.reset_requested.connect(reset_match)
	hud.zoom_requested.connect(toggle_zoom)
	hud.quality_requested.connect(toggle_quality)
	reset_match()

func attack_axis(team: int) -> Vector3:
	return Game.attack_axis(team)

func create_hud() -> CanvasLayer:
	return HUD.new()

func launch_origin(source: CharacterBody3D, flat: Vector3) -> Vector3:
	var start: Vector3=source.global_position+flat*0.76
	start.y=Field.BALL_RADIUS+0.035
	return start

func toggle_quality() -> void:
	DeviceSettings.set_quality("Eco" if stadium.quality_mode=="Standard" else "Standard")
	apply_match_quality()
	notify("Graphics: "+stadium.quality_mode,1.0)

func add_input_actions() -> void:
	var bindings := {
		"fca_left":[KEY_A,KEY_LEFT],"fca_right":[KEY_D,KEY_RIGHT],
		"fca_up":[KEY_W,KEY_UP],"fca_down":[KEY_S,KEY_DOWN],
		"fca_sprint":[KEY_SHIFT],"fca_action1":[KEY_J],"fca_action2":[KEY_K],
		"fca_action3":[KEY_L],"fca_action4":[KEY_I],"fca_switch":[KEY_TAB],
		"fca_pause":[KEY_P],"fca_restart":[KEY_R],"fca_skill":[KEY_Q]
	}
	for action in bindings:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key in bindings[action]:
			var event := InputEventKey.new()
			event.physical_keycode=key
			InputMap.action_add_event(action,event)

func build_teams() -> void:
	var home_records := Game.home_roster(formation,SquadStore.get_lineup(),SquadStore.available_table())
	var away_records := Game.away_roster("4-3-3")
	var home_spawns := Field.formation_positions(formation,true)
	var away_spawns := Field.formation_positions("4-3-3",false)
	var home_kit := ClubStore.get_match_materials("home")
	var keeper_kit := ClubStore.get_match_materials("goalkeeper")
	# A distinct original opponent kit, chosen to contrast with the user's shirt.
	var base_color := Color(ClubStore.get_kit("home").shirt)
	var rival_dark := base_color.get_luminance()>0.42
	var rival_kit := {"pattern":"Hoops","shirt":"#25334D" if rival_dark else "#EDF1DF","accent":"#89B7D8" if rival_dark else "#B5454C","trim":"#F3C270","shorts":"#25334D" if rival_dark else "#D9DFD3","socks":"#89B7D8" if rival_dark else "#B5454C"}
	var rival_keeper := {"pattern":"Solid","shirt":"#AE6429","accent":"#493522","trim":"#FFE2A9","shorts":"#493522","socks":"#AE6429"}
	var away_materials := ClubRules.make_match_materials(rival_kit)
	var away_keeper := ClubRules.make_match_materials(rival_keeper)
	for i in range(11):
		var home := Player.new()
		home.name="HomePlayer%02d"%i
		var role := Squad.role_for(formation,i)
		home.configure(home_records[i],Game.HOME,i,role,home_spawns[i],keeper_kit if role=="GK" else home_kit)
		add_child(home)
		home_players.append(home)
		all_players.append(home)
		if home_records[i].get("guest",false):
			guest_count+=1
		var away := Player.new()
		away.name="AwayPlayer%02d"%i
		var rival_role := Squad.role_for("4-3-3",i)
		away.configure(away_records[i],Game.AWAY,i,rival_role,away_spawns[i],away_keeper if rival_role=="GK" else away_materials)
		add_child(away)
		away_players.append(away)
		all_players.append(away)

func reset_match() -> void:
	score_home=0
	score_away=0
	keeper_catches=[0,0]
	keeper_parries=[0,0]
	elapsed=0
	match_paused=false
	action_queue.clear()
	kickoff(Game.HOME)
	notify("Practice kickoff",2.0)
	update_camera(1.0)

func kickoff(team: int) -> void:
	for p in all_players:
		p.reset_pose(p.anchor)
		p.update_facing(attack_axis(p.team))
	possessor=null
	last_kicker=null
	intended_receiver=null
	pickup_lock=0
	kicker_lock=0
	decision_timer=0.6
	var group: Array = home_players if team==Game.HOME else away_players
	var striker: CharacterBody3D = group[9]
	for p in group:
		if p.role=="ST":
			striker=p
			break
	striker.reset_pose(-attack_axis(team)*0.80)
	striker.update_facing(attack_axis(team))
	ball.reset_ball()
	award_possession(striker)
	if team==Game.AWAY:
		select_player(nearest(Game.HOME,ball.global_position,false,true))
	camera_focus=ball.global_position
	if camera!=null:
		camera.reset_physics_interpolation()

func select_player(player: CharacterBody3D) -> bool:
	if player==null or not player in home_players:
		return false
	if is_instance_valid(controlled):
		controlled.set_selected(false)
	controlled=player
	controlled.set_selected(true)
	return true

func nearest(team: int, point: Vector3, ignore_controlled: bool=false, include_keeper: bool=false) -> CharacterBody3D:
	var group := home_players if team==Game.HOME else away_players
	var closest: CharacterBody3D
	var best := INF
	for p in group:
		if (ignore_controlled and p==controlled) or (not include_keeper and p.role=="GK"):
			continue
		var distance: float = Game.horizontal(p.global_position-point).length_squared()
		if distance<best:
			best=distance
			closest=p
	return closest

func switch_player() -> bool:
	var target := nearest(Game.HOME,ball.global_position,true,false)
	return select_player(target)

func award_possession(player: CharacterBody3D) -> void:
	if player==null:
		return
	if possessor!=null and possessor!=player:
		possessor.keeper_holding=false
	possessor=player
	last_touch_team=player.team
	intended_receiver=null
	pickup_lock=0
	kicker_lock=0
	ball.freeze=true
	ball.linear_velocity=Vector3.ZERO
	ball.angular_velocity=Vector3.ZERO
	select_possession_player(player)
	decision_timer=0.48
	update_possessed_ball()

func select_possession_player(player: CharacterBody3D) -> void:
	if player.team==Game.HOME:
		select_player(player)

func update_possessed_ball() -> void:
	if possessor==null:
		return
	var foot: Vector3 = possessor.global_position+possessor.facing*0.66
	foot.y=Field.BALL_RADIUS+0.012
	if possessor.keeper_holding:
		if Keeper.own_box(possessor.global_position,attack_axis(possessor.team)):
			foot=possessor.global_position+possessor.facing*0.43
			foot.y=1.10
		else:
			possessor.keeper_holding=false
	ball.global_position=foot

func launch(source: CharacterBody3D, direction: Vector3, speed: float, lift: float, receiver: CharacterBody3D=null) -> bool:
	var flat := Game.horizontal(direction).normalized()
	if source==null or flat.length_squared()<0.01:
		return false
	var start := launch_origin(source,flat)
	kick_serial+=1
	source.keeper_holding=false
	source.keeper_hold_seconds=0
	source.begin_kick(clampf(speed/30.0,0,1))
	ball.reset_ball(start)
	possessor=null
	last_kicker=source
	last_touch_team=source.team
	intended_receiver=receiver
	pickup_lock=0.14
	kicker_lock=0.55
	ball.enable_physics()
	ball.linear_velocity=flat*speed+Vector3.UP*lift
	ball.angular_velocity=Vector3(flat.z,0,-flat.x)*speed/Field.BALL_RADIUS*0.45
	if receiver!=null:
		select_possession_player(receiver)
	return true

func pass_ball(source: CharacterBody3D, aim: Vector3, through: bool=false, chip: bool=false) -> bool:
	if possessor!=source:
		return false
	var group := home_players if source.team==Game.HOME else away_players
	var candidates: Array = []
	var options: Array = []
	for p in group:
		if p!=source:
			candidates.append(p)
			options.append(p.global_position)
	var idx := Game.choose_pass(source.global_position,aim,options,source.team,through,attack_axis(source.team))
	if idx<0:
		return launch(source,attack_axis(source.team) if aim.length_squared()<0.01 else aim,Game.pass_speed(source.record,through),4.8 if chip else 0.0)
	var target: CharacterBody3D=candidates[idx]
	var target_point: Vector3=target.global_position
	if through:
		target_point+=attack_axis(source.team)*3.3
	target_point=Game.clamp_position(target_point,-0.5)
	var distance := Game.horizontal(target_point-source.global_position).length()
	var speed := clampf(Game.pass_speed(source.record,through)*0.66+distance*0.47,9,22)
	return launch(source,target_point-source.global_position,speed,4.8 if chip else 0.0,target)

func shoot_ball(source: CharacterBody3D, aim: Vector3) -> bool:
	if possessor!=source:
		return false
	var target := Vector3(clampf(aim.x*2.55,-2.6,2.6),0, attack_axis(source.team).z*(Field.HALF_LENGTH+1))
	return launch(source,target-source.global_position,Game.shot_speed(source.record),2.3)

func attempt_tackle(player: CharacterBody3D, slide: bool=false) -> bool:
	if player==null or player.tackle_cooldown>0 or (possessor!=null and possessor.keeper_holding):
		return false
	player.tackle_cooldown=1.05 if slide else 0.65
	if slide:
		player.slide_time=0.32
	if possessor==null or possessor.team==player.team:
		return false
	var distance := Game.horizontal(possessor.global_position-player.global_position).length()
	if distance>Game.tackle_range(player.record,slide):
		return false
	var former := possessor
	award_possession(player)
	former.tackle_cooldown=0.8
	notify("Ball recovered" if player.team==Game.HOME else "Opponent recovered",1.1)
	return true

func collect_free_ball() -> void:
	if possessor!=null or pickup_lock>0:
		return
	if ai_enabled and try_keeper_saves():
		return
	if ball.global_position.y>0.85:
		return
	var nearest_player: CharacterBody3D
	var best := INF
	for p in all_players:
		if p==last_kicker and kicker_lock>0:
			continue
		var distance: float=Game.horizontal(p.global_position-ball.global_position).length()
		var radius := 1.10 if p==intended_receiver else 0.88
		var speed_limit := lerpf(17,25,Game.stat(p.record,"dribbling"))
		if p.role=="GK":
			# Fast shots require the keeper-specific reaction and reach gate,
			# never the ordinary instant foot-possession mechanism.
			if p.keeper_recovery>0:
				continue
			radius=0.73
			speed_limit=4.8 if Keeper.own_box(ball.global_position,attack_axis(p.team)) else 8.0
		if distance<=radius and ball.linear_velocity.length()<=speed_limit and distance<best:
			best=distance
			nearest_player=p
	if nearest_player!=null:
		award_possession(nearest_player)

func update_keeper_reactions(delta: float) -> void:
	for p in [home_players[0],away_players[0]]:
		if p.keeper_serial!=kick_serial:
			p.keeper_serial=kick_serial
			p.keeper_reaction=0
		if possessor==null and not Keeper.goal_prediction(ball.global_position,ball.linear_velocity,attack_axis(p.team)).is_empty():
			p.keeper_reaction+=delta
		else:
			p.keeper_reaction=0

func try_keeper_saves() -> bool:
	for p in [home_players[0],away_players[0]]:
		if p==last_kicker and kicker_lock>0:
			continue
		var axis:=attack_axis(p.team)
		var result:=Keeper.save_result(p.record,p.global_position,ball.global_position,ball.linear_velocity,axis,p.keeper_reaction,p.keeper_recovery)
		if result==Keeper.MISS:
			continue
		var side: float=ball.global_position.x-p.global_position.x
		p.begin_keeper_save(side,result==Keeper.PARRY)
		if result==Keeper.CATCH:
			keeper_catches[p.team]+=1
			award_possession(p)
			if possessor==p:
				p.keeper_holding=true
				p.keeper_hold_seconds=0
				update_possessed_ball()
				ball.reset_physics_interpolation()
			notify("Keeper catch",1.0)
			return true
		keeper_parries[p.team]+=1
		ball.linear_velocity=Keeper.parry_velocity(p.global_position,ball.global_position,ball.linear_velocity,axis)
		ball.sleeping=false
		last_kicker=p
		last_touch_team=p.team
		intended_receiver=null
		pickup_lock=0.20
		kicker_lock=0.75
		kick_serial+=1
		on_keeper_parry()
		notify("Keeper parry",1.0)
		return true
	return false

func on_keeper_parry() -> void:
	pass

func notify(text: String, seconds: float=1.0) -> void:
	message=text
	message_timer=seconds

func queue_action(action: String) -> void:
	if not match_paused:
		action_queue.append(action)

func camera_direction(input: Vector2) -> Vector3:
	if camera==null:
		return Vector3.ZERO
	var right := Game.horizontal(camera.global_transform.basis.x).normalized()
	var forward := Game.horizontal(-camera.global_transform.basis.z).normalized()
	return (right*input.x-forward*input.y).limit_length(1.0)

func action_mode() -> bool:
	return possessor!=null and possessor.team==Game.HOME

func perform_action(action: String) -> bool:
	if controlled==null or match_paused:
		return false
	var aim := camera_direction(user_direction)
	match action:
		"SKILL":
			if possessor==controlled and controlled.begin_skill(aim):
				notify("Body feint",0.8)
				return true
		"PASS":
			if pass_ball(controlled,aim):
				notify("Ground pass")
				return true
		"THROUGH":
			if pass_ball(controlled,aim,true):
				notify("Through pass")
				return true
		"CHIP":
			if pass_ball(controlled,aim,false,true):
				notify("Lofted pass")
				return true
		"SHOOT":
			if shoot_ball(controlled,aim):
				notify("Shot")
				return true
		"SWITCH":
			return switch_player()
		"TACKLE":
			return attempt_tackle(controlled)
		"SLIDE":
			return attempt_tackle(controlled,true)
		"CLEAR":
			if possessor==controlled or (possessor==null and Game.horizontal(controlled.global_position-ball.global_position).length()<1.15):
				return launch(controlled,attack_axis(Game.HOME),23,4.2)
	return false

func gather_input() -> void:
	var keyboard := Input.get_vector("fca_left","fca_right","fca_up","fca_down")
	user_direction=keyboard if keyboard.length_squared()>0.01 else hud.controls.movement
	sprint_held=Input.is_action_pressed("fca_sprint") or hud.controls.is_held("SPRINT")
	press_held=(not action_mode() and Input.is_action_pressed("fca_action3")) or hud.controls.is_held("PRESS")
	tackle_held=not action_mode() and hud.controls.is_held("SPRINT & TACKLE")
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
	if possessor!=null and possessor.keeper_holding:
		possessor.keeper_hold_seconds+=delta
		if possessor.keeper_hold_seconds>=4.0:
			# Restrict indefinitely holding the ball in an arcade match.
			pass_ball(possessor,attack_axis(possessor.team))
			notify("Keeper distributes",0.9)
	var point := Game.horizontal(ball.global_position)
	if ai_enabled:
		update_keeper_reactions(delta)
	var home_chaser := nearest(Game.HOME,point,true,false)
	var away_chaser := nearest(Game.AWAY,point,false,false)
	for p in all_players:
		if p==controlled:
			var manual:=camera_direction(user_direction)
			if tackle_held and possessor!=null and possessor.team!=Game.HOME and manual.length_squared()<0.01:
				manual=Game.horizontal(possessor.global_position-p.global_position).limit_length(1.0)
			p.drive(manual.limit_length(0.72) if p.keeper_holding else manual,sprint_held and not p.keeper_holding,p==possessor,delta)
			continue
		if not ai_enabled:
			p.drive(Vector3.ZERO,false,p==possessor,delta)
			continue
		var team: int=p.team
		var direction := attack_axis(team)
		var attacking: bool = possessor!=null and possessor.team==team
		var destination: Vector3
		var run := false
		if p.role=="GK":
			destination=Keeper.position_target(point,ball.linear_velocity,p.global_position,direction,p.keeper_reaction>=Keeper.reaction_seconds(p.record),possessor==null)
			if p==possessor:
				destination=p.global_position
			var gk_offset:=Game.horizontal(destination-p.global_position)
			p.drive(gk_offset.limit_length(0.82) if gk_offset.length()>0.22 else Vector3.ZERO,false,p==possessor,delta)
			continue
		elif p==possessor:
			destination=Vector3(clampf(p.global_position.x*0.6,-22,22),0,direction.z*(Field.HALF_LENGTH-8))
			run=team==Game.AWAY
		else:
			var is_chaser: bool = p==home_chaser if team==Game.HOME else p==away_chaser
			var manual_near := controlled!=null and Game.horizontal(controlled.global_position-point).length()<4
			if not attacking and is_chaser and (team==Game.AWAY or possessor==null or press_held or (not manual_near and controlled.global_position.distance_to(point)>12.0)):
				destination=point
				run=true
			else:
				# Translate tactical anchors with ball progress while preserving lanes.
				var shift := clampf(point.z*0.62+direction.z*(17 if attacking else 8),-33,33)
				destination=Vector3(p.anchor.x*0.88+point.x*0.15,0,p.anchor.z+shift)
				if attacking:
					destination.z+=direction.z*5
		destination=Game.clamp_position(destination,-1.5)
		var offset := Game.horizontal(destination-p.global_position)
		# Decelerate into tactical anchors instead of repeatedly overshooting.
		var input_vector:=offset.limit_length(1.0)*clampf(offset.length()/2.0,0,1)
		p.drive(input_vector if offset.length()>0.35 else Vector3.ZERO,run,p==possessor,delta)
	if tackle_held and possessor!=null and possessor.team!=Game.HOME and controlled.tackle_cooldown<=0 and Game.horizontal(controlled.global_position-possessor.global_position).length()<=Game.tackle_range(controlled.record,false):
		attempt_tackle(controlled)
	if not ai_enabled:
		return
	# Simplified automatic defenders challenge at close range; user may call a second press.
	if possessor!=null:
		var defender := away_chaser if possessor.team==Game.HOME else home_chaser
		if defender!=null and defender!=controlled and defender.tackle_cooldown<=0 and Game.horizontal(defender.global_position-possessor.global_position).length()<1.0:
			attempt_tackle(defender)
	# AI ball carrier progresses, passes under pressure, or shoots near goal.
	if possessor!=null and possessor.team==Game.AWAY and decision_timer<=0:
		var distance_to_goal := Field.HALF_LENGTH-possessor.global_position.z*attack_axis(Game.AWAY).z
		if distance_to_goal<24:
			# Aim away from the keeper rather than repeatedly shooting dead centre.
			var keeper_x: float=home_players[0].global_position.x
			var side:=1.0 if keeper_x<=0 else -1.0
			shoot_ball(possessor,Vector3(side*0.78,0,0))
			decision_timer=1.3
		elif possessor.role=="GK" or (controlled!=null and Game.horizontal(controlled.global_position-possessor.global_position).length()<3.7):
			pass_ball(possessor,attack_axis(Game.AWAY))
			decision_timer=1.0
		else:
			decision_timer=0.82

func check_boundaries() -> void:
	var point := ball.global_position
	if Field.ball_crossed_goal_line(point,-1):
		score_home+=1
		kickoff(Game.AWAY)
		notify("GOAL — "+ClubStore.get_profile().abbreviation,2.4)
	elif Field.ball_crossed_goal_line(point,1):
		score_away+=1
		kickoff(Game.HOME)
		notify("Goal — RIV",2.4)
	elif not Field.in_pitch(point,Field.BALL_RADIUS+0.035) or point.y < -1:
		kickoff(Game.AWAY if last_touch_team==Game.HOME else Game.HOME)
		notify("Out of play • practice restart",1.6)

func _physics_process(delta: float) -> void:
	if camera==null or hud==null:
		return
	if Input.is_action_just_pressed("fca_pause"):
		toggle_pause()
	if Input.is_action_just_pressed("fca_restart"):
		reset_match()
	if match_paused:
		return
	elapsed+=delta
	message_timer=maxf(0,message_timer-delta)
	pickup_lock=maxf(0,pickup_lock-delta)
	kicker_lock=maxf(0,kicker_lock-delta)
	decision_timer=maxf(0,decision_timer-delta)
	gather_input()
	var pending := action_queue.duplicate()
	action_queue.clear()
	for action in pending:
		perform_action(action)
	drive_ai(delta)
	if possessor!=null:
		update_possessed_ball()
	# Award boundary/goal before collection can capture a crossed ball.
	check_boundaries()
	collect_free_ball()
	update_camera(delta)

func update_camera(delta: float) -> void:
	var desired := Game.horizontal(ball.global_position)
	if controlled!=null:
		desired=desired.lerp(Game.horizontal(controlled.global_position),0.25)
	desired.x=clampf(desired.x,-23,23)
	desired.z=clampf(desired.z,-42,42)
	camera_focus=camera_focus.lerp(desired,1.0-exp(-5.8*delta))
	var offset := Vector3(39,25,0) if wide_camera else Vector3(27,18,0)
	camera.position=camera_focus+offset
	camera.look_at(camera_focus+Vector3(0,0,0),Vector3.UP)

func toggle_zoom() -> void:
	wide_camera=not wide_camera
	notify("Wide view" if wide_camera else "Broadcast view",1.0)

func toggle_pause() -> void:
	match_paused=not match_paused
	action_queue.clear()
	if match_paused:
		saved_ball_velocity=ball.linear_velocity
		saved_ball_angular=ball.angular_velocity
		saved_ball_frozen=ball.freeze
		ball.freeze=true
		user_direction=Vector2.ZERO
		tackle_held=false
		hud.controls.clear_inputs()
	else:
		ball.freeze=saved_ball_frozen
		ball.linear_velocity=saved_ball_velocity
		ball.angular_velocity=saved_ball_angular
		if not ball.freeze:
			ball.sleeping=false

func apply_match_quality() -> void:
	stadium.set_quality(DeviceSettings.quality)
	for player in all_players:
		player.set_visual_quality(DeviceSettings.quality)

func release_local_inputs() -> void:
	user_direction=Vector2.ZERO
	sprint_held=false
	press_held=false
	tackle_held=false
	action_queue.clear()
	if is_instance_valid(hud):
		hud.controls.clear_inputs()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and is_instance_valid(hud):
		release_local_inputs()
		# LAN session handles backgrounding independently; never resume a
		# local match automatically when the player returns to the app.
		if LanSession.state==LanSession.IDLE and not match_paused:
			toggle_pause()
