extends Node
const Protocol=preload("res://scripts/lan_protocol.gd")
const Game=preload("res://scripts/gameplay_rules.gd")
const Laws=preload("res://scripts/match_laws.gd")
const Menu=preload("res://scenes/main_menu.tscn")
var failures:=0
var role:=""
var sync:=""
var port:=Protocol.PORT
var menu:Control
var lobby:Control
var m:Node3D
var own_collection:=""
var own_squad:=""
var own_club:=""

func check(ok: bool, description: String) -> bool:
	if ok:
		print("PASS: ",role," | ",description)
	else:
		failures+=1
		push_error("FAIL: "+role+" | "+description)
	return ok

func until(predicate: Callable, seconds: float=8.0) -> bool:
	var deadline:=Time.get_ticks_msec()+int(seconds*1000)
	while Time.get_ticks_msec()<deadline:
		if m!=null and not is_instance_valid(m):
			return false
		if predicate.call():
			return true
		await get_tree().process_frame
	return is_instance_valid(m) and predicate.call() if m!=null else predicate.call()==true

func frames(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame

func flag(name: String) -> void:
	var file:=FileAccess.open(sync+"/"+name,FileAccess.WRITE)
	file.store_string("1")
	file.close()

func seen(name: String) -> bool:
	return FileAccess.file_exists(sync+"/"+name)

func find_button(node: Node,text: String) -> Button:
	if node is Button and node.text==text:
		return node
	for child in node.get_children():
		var found:=find_button(child,text)
		if found!=null:
			return found
	return null

func finish() -> void:
	if LanSession.state!=LanSession.IDLE:
		LanSession.close("Test complete")
	print("Phase 9 ",role,": ","PASS" if failures==0 else "FAIL"," (",failures," failures)")
	get_tree().quit(0 if failures==0 else 1)

func _ready() -> void:
	role=OS.get_environment("FCA_LAN_ROLE")
	sync=OS.get_environment("FCA_LAN_SYNC")
	port=int(OS.get_environment("FCA_LAN_PORT"))
	var root:=OS.get_environment("XDG_DATA_HOME")
	if OS.get_environment("FCA_TEST_MODE")!="1" or root.is_empty() or not OS.get_user_data_dir().begins_with(root+"/") or role not in ["HOST","GUEST"] or sync.is_empty():
		push_error("Use isolated tests/run_phase9_tests.sh")
		get_tree().quit(1)
		return
	await run()

func run() -> void:
	var club:=ClubStore.get_profile()
	club.name="Harbor Host" if role=="HOST" else "Ember Guest"
	club.abbreviation="HBR" if role=="HOST" else "EMB"
	ClubStore.save_club(club)
	SquadStore.activate("4-3-3" if role=="HOST" else "4-4-2")
	SquadStore.auto_fill()
	own_collection=FileAccess.get_file_as_string(CollectionStore.SAVE_PATH)
	own_squad=FileAccess.get_file_as_string(SquadStore.SAVE_PATH)
	own_club=FileAccess.get_file_as_string(ClubStore.SAVE_PATH)
	if role=="HOST":
		check(Protocol.local_ipv4("192.168.43.1") and Protocol.local_ipv4("10.1.2.3") and Protocol.local_ipv4("172.16.1.1") and Protocol.local_ipv4("127.0.0.1"),"Private IPv4/hotspot and test loopback accepted")
		check(not Protocol.local_ipv4("8.8.8.8") and not Protocol.local_ipv4("example.com") and not Protocol.local_ipv4("192.168.1.999"),"Public/non-IP addresses rejected without contacting them")
		var manifest:=LanSession.build_manifest()
		check(not manifest.is_empty() and manifest.players.size()==11 and manifest.club.abbreviation=="HBR","Actual selected XI and profile produce bounded manifest")
		var bad:=manifest.duplicate(true)
		bad.players[0].attributes.pace=999
		check(Protocol.clean_manifest(bad).is_empty(),"Out-of-range rating rejected")
		bad=manifest.duplicate(true)
		bad.players[1].id=bad.players[0].id
		check(Protocol.clean_manifest(bad).is_empty(),"Duplicate player ID rejected")
		bad=manifest.duplicate(true)
		bad.version=99
		check(Protocol.clean_manifest(bad).is_empty(),"Incompatible version rejected")
		check(not Protocol.valid_vector(Vector2(INF,0)) and not Protocol.valid_vector(Vector2(10,0)) and Protocol.valid_vector(Vector2(0.8,0.2)),"Invalid movement vectors rejected")
	menu=Menu.instantiate()
	add_child(menu)
	await get_tree().process_frame
	var lan:=find_button(menu,"LOCAL MULTIPLAYER")
	if not check(lan!=null,"Main menu exposes local multiplayer"):
		finish()
		return
	lan.pressed.emit()
	await get_tree().process_frame
	lobby=menu.lan_lobby
	if not check(lobby!=null and lobby.host_button!=null and lobby.join_button!=null,"Host/join lobby scene opens"):
		finish()
		return
	if role=="HOST":
		if not check(LanSession.host(port),"Real ENet UDP host starts"):
			finish()
			return
		flag("listening")
	else:
		if not check(await until(func(): return seen("listening")),"Independent host process listening"):
			finish()
			return
		if not check(LanSession.join("127.0.0.1",port),"Real ENet client connection initiated"):
			finish()
			return
	if not check(await until(func(): return LanSession.state==LanSession.LOBBY,12),"Two-peer handshake completed"):
		finish()
		return
	check(LanSession.opponent.club.abbreviation==("EMB" if role=="HOST" else "HBR"),"Opponent's distinct saved club exchanged")
	check(LanSession.opponent.formation==("4-4-2" if role=="HOST" else "4-3-3"),"Opponent's chosen formation exchanged")
	if role=="HOST":
		check(not lobby.start_button.disabled,"Only host can start the connected fixture")
		lobby.start_button.pressed.emit()
	else:
		check(lobby.start_button.disabled and not LanSession.start_match(),"Guest cannot start fixture")
	if not check(await until(func(): return LanSession.state==LanSession.PLAYING and is_instance_valid(lobby.match_screen),15),"Both stadiums loaded and ready barrier completed"):
		finish()
		return
	m=lobby.match_screen
	check(m.home_players.size()==11 and m.away_players.size()==11 and m.formation=="4-3-3" and m.away_formation=="4-4-2","Same 22 players and both actual formations built")
	check(m.fixture.home.club.abbreviation=="HBR" and m.fixture.away.club.abbreviation=="EMB","Canonical home/away clubs identical on both peers")
	var encoded:=Protocol.encode_players(m.all_players)
	var decoded:=Protocol.decode_player(encoded,0)
	check(encoded.size()==462 and decoded.position.distance_to(m.all_players[0].global_position)<0.02,"Compact 462-byte player state codec preserves coordinates")
	if role=="HOST":
		await run_host()
	else:
		await run_guest()
	check(FileAccess.get_file_as_string(CollectionStore.SAVE_PATH)==own_collection and FileAccess.get_file_as_string(SquadStore.SAVE_PATH)==own_squad and FileAccess.get_file_as_string(ClubStore.SAVE_PATH)==own_club,"Network match never rewrites local management saves")
	finish()

func stage(name: String) -> void:
	flag(name)

func run_host() -> void:
	check(m.authority_host and not m.ball.collision_layer==0,"Host retains authoritative physical ball")
	if not check(await until(func(): return m.restart_wait>=0.6 and seen("opening_seen")),"Host kickoff readiness after guest confirms unavailable controls"):
		return
	m.queue_action("PASS")
	if not check(await until(func(): return m.state==Laws.LIVE),"Host kickoff through real match input"):
		return
	# Fixture setup only on server: establish clear visitor possession at midfield.
	for p in m.all_players:
		p.reset_pose(Vector3(25 if p.team==Game.HOME else -25,0,21+p.slot))
	var guest:CharacterBody3D=m.away_players[9]
	guest.reset_pose(Vector3.ZERO)
	guest.update_facing(m.attack_axis(Game.AWAY))
	m.offside_players.clear()
	m.restart_kicker=null
	m.direct_restart_kind=""
	m.award_possession(guest)
	m.half_real_seconds=90
	stage("movement")
	if not check(await until(func(): return guest.global_position.z>1.0 and m.remote_input_count>2),"Guest joystick packets move only its authoritative selected player"):
		return
	check(m.remote_controlled==guest and m.controlled.team==Game.HOME,"Home and away control stay separate")
	if not check(await until(func(): return seen("movement_seen")),"Guest confirms replicated movement"):
		return
	# Place guest near opponent goal for a real free-ball shot, keeping GK away.
	for p in m.all_players:
		if p!=guest:
			p.reset_pose(Vector3(25 if p.team==Game.HOME else -25,0,15+p.slot))
	m.home_players[0].reset_pose(Vector3(-3,0,51.1))
	guest.reset_pose(Vector3(2.25,0,49.6))
	guest.update_facing(m.attack_axis(Game.AWAY))
	m.award_possession(guest)
	m.remote_move=Vector2.ZERO
	stage("shoot")
	if not check(await until(func(): return m.shots[Game.AWAY]>0),"Reliable guest Shoot action reaches host simulation"):
		return
	if not check(await until(func(): return m.score_away==1),"Guest goal awarded by actual host-side ball physics"):
		return
	if not check(await until(func(): return seen("goal_seen")),"Guest confirms authoritative goal and kickoff snapshot"):
		return
	# Deliberately prepare a guest set piece via host rules.
	m.begin_restart(Laws.KICKOFF,Game.AWAY,Vector3.ZERO)
	var serial:int=m.kick_serial
	stage("guest_restart")
	if not check(await until(func(): return m.kick_serial>serial and m.state==Laws.LIVE),"Guest can take its own kickoff via reliable RPC"):
		return
	m.half_seconds=m.half_real_seconds-0.01
	if not check(await until(func(): return m.state==Laws.HALF_TIME),"Authoritative clock reaches halftime"):
		return
	if not check(await until(func(): return seen("half_seen")),"Guest sees halftime and score"):
		return
	m.next_period()
	if not check(m.half==2 and m.restart_team==Game.AWAY and m.attack_axis(Game.HOME)==Vector3.BACK,"Host advances second half and swaps ends"):
		return
	stage("second")
	if not check(await until(func(): return seen("second_seen")),"Guest confirms second half and mirrored direction"):
		return
	m.toggle_pause()
	if not check(await until(func(): return seen("pause_seen")),"Host pause synchronized to guest"):
		return
	m.toggle_pause()
	stage("resume")
	if not check(await until(func(): return seen("resume_seen")),"Host resume synchronized"):
		return
	# End-of-match state reached through host clock logic.
	m.state=Laws.LIVE
	m.half_seconds=m.half_real_seconds-0.01
	if not check(await until(func(): return m.state==Laws.FULL_TIME),"Host finishes at 90:00"):
		return
	if not check(await until(func(): return seen("full_seen")),"Guest sees result and cannot rematch independently"):
		return
	m.next_period()
	if not check(await until(func(): return seen("rematch_seen")),"Host rematch reset broadcasts new score, period and kickoff"):
		return
	if not check(await until(func(): return LanSession.state==LanSession.IDLE,10),"Guest disconnect returns host to clean idle lobby"):
		return
	check(not is_instance_valid(lobby.match_screen) or lobby.match_screen==null,"Host frees network match scene on disconnect")

func run_guest() -> void:
	if not check(await until(func(): return m.received_snapshots>=2),"Real ENet snapshots arrive at guest"):
		return
	check(not m.authority_host and m.ball.freeze and m.ball.collision_layer==0,"Guest uses render-only ball, no competing physics")
	check(m.controlled.team==Game.AWAY and m.team_direction(Game.AWAY,Vector2.RIGHT).z>0,"Guest controls away team with mirrored screen-relative direction")
	if not check(await until(func(): return m.hud.controls.disabled and m.restart_team==Game.HOME and m.state==Laws.RESTART),"Guest cannot take host kickoff"):
		return
	flag("opening_seen")
	if not check(await until(func(): return seen("movement") and m.state==Laws.LIVE and m.possessor==m.controlled and absf(m.controlled.global_position.z)<0.7 and not m.hud.controls.disabled and m.hud.controls.attack and m.hud.controls.action_rects.has("SHOOT")),"Guest receives visitor possession setup via snapshots"):
		return
	# Deliberately invalid messages cannot override sequenced valid input.
	LanSession._guest_input.rpc_id(1,2000000000,m.match_epoch,Vector2(INF,0),true,false,false)
	LanSession._guest_action.rpc_id(1,2000000000,m.match_epoch,"SET_SCORE")
	LanSession._guest_action.rpc_id(1,2000000000,m.match_epoch-1,"SHOOT")
	var initial:float=m.controlled.global_position.z
	var touch:Control=m.hud.controls
	if not check(touch.pointer_down(1,touch.pad_center+Vector2(touch.PAD_RADIUS,0)),"Guest active joystick accepts touch"):
		return
	if not check(await until(func(): return m.controlled.global_position.z>initial+1.0),"Guest sees its input-driven movement replicated from host"):
		return
	touch.pointer_up(1)
	flag("movement_seen")
	if not check(await until(func(): return seen("shoot") and m.state==Laws.LIVE and m.possessor==m.controlled and m.controlled.global_position.z>48 and not touch.disabled and touch.action_rects.has("SHOOT")),"Guest receives shooting opportunity and attack circles"):
		return
	touch.pointer_down(2,touch.action_rects.SHOOT.get_center())
	touch.pointer_up(2)
	if not check(await until(func(): return m.score_away==1 and m.state==Laws.RESTART and m.restart_team==Game.HOME),"Guest sees same physical goal score and restart"):
		return
	flag("goal_seen")
	if not check(await until(func(): return seen("guest_restart") and m.state==Laws.RESTART and m.restart_team==Game.AWAY and m.restart_wait>=0.55 and not touch.disabled and touch.action_rects.has("PASS")),"Guest restart action appears only for guest's own kickoff"):
		return
	touch.pointer_down(3,touch.action_rects.PASS.get_center())
	touch.pointer_up(3)
	if not check(await until(func(): return m.state==Laws.HALF_TIME and m.clock_seconds()==2700 and m.hud.interval_panel.visible and m.hud.next_button.disabled),"Halftime clock and state match host"):
		return
	check(m.score_away==1 and m.hud.next_button.disabled,"Guest score retained; host-only halftime button")
	flag("half_seen")
	if not check(await until(func(): return seen("second") and m.half==2 and m.restart_team==Game.AWAY),"Guest sees second-half restart"):
		return
	check(m.team_direction(Game.AWAY,Vector2.RIGHT).z<0,"Guest direction reverses correctly in second half")
	flag("second_seen")
	if not check(await until(func(): return m.match_paused),"Guest sees authoritative pause"):
		return
	flag("pause_seen")
	if not check(await until(func(): return seen("resume") and not m.match_paused),"Guest sees authoritative resume"):
		return
	flag("resume_seen")
	if not check(await until(func(): return m.state==Laws.FULL_TIME and m.clock_seconds()==5400 and m.hud.interval_panel.visible and m.hud.next_button.disabled),"Guest sees 90:00 result"):
		return
	check(m.score_away==1 and m.hud.next_button.disabled,"Result score retained, guest rematch disabled")
	flag("full_seen")
	if not check(await until(func(): return m.state==Laws.RESTART and m.half==1 and m.score_home==0 and m.score_away==0),"Guest observes host rematch reset"):
		return
	flag("rematch_seen")
	await frames(12)
	LanSession.close("Guest test disconnected")
	check(LanSession.state==LanSession.IDLE and lobby.match_screen==null,"Guest disconnect cleans up network match and lobby")
