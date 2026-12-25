extends Node
const Rules = preload("res://scripts/stadium_rules.gd")
const Squads = preload("res://scripts/squad_rules.gd")
const Menu = preload("res://scenes/main_menu.tscn")
const StadiumScene = preload("res://scenes/arena_stadium.tscn")
var failures := 0

func check(condition: bool, caption: String) -> void:
	if condition:
		print("PASS: ",caption)
	else:
		failures += 1
		push_error("FAIL: "+caption)

func finish() -> void:
	print("Phase 5: ", "PASS" if failures==0 else "FAIL", " (",failures," failures)")
	get_tree().quit(0 if failures==0 else 1)

func _ready() -> void:
	var root := OS.get_environment("XDG_DATA_HOME")
	if OS.get_environment("FCA_TEST_MODE")!="1" or root.is_empty() or not OS.get_user_data_dir().begins_with(root+"/"):
		push_error("Run tests/run_phase5_tests.sh with isolated user data.")
		get_tree().quit(1)
		return
	await run_tests()

func frames(amount: int) -> void:
	for i in range(amount):
		await get_tree().physics_frame

func run_tests() -> void:
	check(Rules.LENGTH==105 and Rules.WIDTH==68 and Rules.HALF_LENGTH==52.5 and Rules.HALF_WIDTH==34,"Pitch uses 105 × 68 metre coordinates")
	check(Rules.GOAL_WIDTH==7.32 and Rules.GOAL_HEIGHT==2.44,"Goal interior dimensions")
	check(Rules.PENALTY_DEPTH==16.5 and Rules.PENALTY_DISTANCE==11.0 and Rules.CENTER_RADIUS==9.15,"Penalty depth, spot and center circle dimensions")
	check(Rules.in_pitch(Vector3(34,0,52.5)) and not Rules.in_pitch(Vector3(34.1,0,52.5)),"Pitch boundary gate")
	var lines := Rules.markings()
	var all_inside := true
	var nonzero := true
	for line in lines:
		for point in line:
			if not Rules.in_pitch(Vector3(point.x,0,point.y),0.001):
				all_inside = false
		if line[0].distance_to(line[1])<=0.0001:
			nonzero = false
	check(lines.size()>150 and all_inside and nonzero,"All boundary, box and curved marking segments lie within field and have nonzero length")
	var spots := Rules.penalty_spots()
	check(spots.size()==3 and spots[0]==Vector3.ZERO and is_equal_approx(spots[1].z,-41.5) and is_equal_approx(spots[2].z,41.5),"Center and both penalty spots positioned")
	for end in [-1,1]:
		check(Rules.ball_crossed_goal_line(Vector3(0,0.15,end*53),end),"Whole ball gate recognizes in-goal position for end %d"%end)
		check(not Rules.ball_crossed_goal_line(Vector3(0,0.15,end*52.55),end),"Whole ball gate rejects partially crossed line for end %d"%end)
		check(not Rules.ball_crossed_goal_line(Vector3(3.65,0.15,end*53),end),"Whole ball gate rejects overlap beyond inner post for end %d"%end)
		check(not Rules.ball_crossed_goal_line(Vector3(0,2.4,end*53),end),"Whole ball gate rejects overlap above crossbar for end %d"%end)
	check(not Rules.ball_crossed_goal_line(Vector3(0,0.15,53),0),"Invalid goal end rejected")
	for formation in Squads.FORMATIONS:
		var home := Rules.formation_positions(formation,true)
		var away := Rules.formation_positions(formation,false)
		var mirrored := true
		var inside := true
		var seen: Dictionary = {}
		for i in range(home.size()):
			if not home[i].is_equal_approx(-away[i]):
				mirrored = false
			if not Rules.in_pitch(home[i]) or home[i].z<=0 or not Rules.in_pitch(away[i]) or away[i].z>=0 or seen.has(home[i]):
				inside = false
			seen[home[i]] = true
		check(home.size()==11 and away.size()==11 and mirrored and inside,formation+" yields mirrored unique 11-player kickoff locations in correct halves")
	check(Rules.formation_positions("unknown",true).is_empty(),"Invalid formation produces no spawn positions")

	var own_bytes := FileAccess.get_file_as_string(CollectionStore.SAVE_PATH)
	var squad_bytes := FileAccess.get_file_as_string(SquadStore.SAVE_PATH)
	var club_bytes := FileAccess.get_file_as_string(ClubStore.SAVE_PATH)
	var menu := Menu.instantiate()
	add_child(menu)
	await get_tree().process_frame
	var nav := find_button(menu,"STADIUM PREVIEW")
	check(nav!=null,"Home contains Stadium Preview entry")
	if nav==null:
		finish()
		return
	check(nav.get_global_rect().end.y <= 721 and find_button(menu,"SETTINGS / DATABASE").get_global_rect().end.y<=721,"Expanded home navigation remains inside logical viewport")
	nav.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	var preview: Node3D = menu.stadium_screen
	var arena: Node3D = preview.stadium
	check(is_instance_valid(arena) and arena.is_inside_tree(),"Reusable 3D arena instantiates through actual menu")
	check(arena.club_profile.name==ClubStore.get_profile().name and preview.club_label.text==ClubStore.get_profile().name,"Saved club identity appears in stadium preview")
	check(arena.turf_tiles.size()==14 and is_equal_approx(arena.turf_tiles[0].mesh.size.z*14,Rules.LENGTH),"Fourteen 3D grass stripes span full pitch length")
	check(arena.marking_mesh.mesh is ArrayMesh and arena.marking_mesh.mesh.get_surface_count()==1,"Pitch markings use a single batched triangle mesh")
	check(arena.marking_mesh.mesh.surface_get_array_len(0)==lines.size()*6,"Marking vertex count matches generated segments")
	check(arena.goals.size()==2 and arena.goal_areas.size()==2 and arena.goals[0].position.z==-52.5 and arena.goals[1].position.z==52.5,"Both goals and candidate areas positioned on goal lines")
	for goal in arena.goals:
		var frame: StaticBody3D = goal.get_node("GoalFrame")
		var net: MeshInstance3D = goal.get_node("GoalNetMesh")
		var barriers: StaticBody3D = goal.get_node("NetCollision")
		var shapes := 0
		for child in frame.get_children():
			if child is CollisionShape3D:
				shapes += 1
		check(shapes==3 and frame.collision_layer==Rules.STATIC_LAYER,goal.name+" has two post colliders and crossbar collider")
		check(net.mesh is ArrayMesh and net.mesh.surface_get_primitive_type(0)==Mesh.PRIMITIVE_LINES and net.mesh.surface_get_array_len(0)>100,goal.name+" has procedural net lines")
		check(barriers.get_child_count()==4,goal.name+" has rear, side and roof net boundaries")
		var area: Area3D = goal.get_node("GoalCandidateZone")
		check(area.collision_mask==Rules.BALL_LAYER and area.monitoring,goal.name+" goal candidate zone monitors only football layer")
	check(arena.stands.size()==4 and arena.seat_batches.size()==4,"Four modular stands and four multimesh seat batches")
	var seats := 0
	for batch in arena.seat_batches:
		seats += batch.multimesh.instance_count
	check(seats>1800 and seats<4000,"Seat geometry batched into mobile-conscious instance budget (%d seats)"%seats)
	check(arena.towers.size()==4 and arena.floodlights.size()==4,"Four floodlight towers and four real SpotLight3D resources")
	check(arena.sunlight is DirectionalLight3D and arena.environment.sky!=null,"Directional sun and procedural-sky environment")
	check(arena.spawn_markers.size()==22 and arena.get_node("HomeSpawn00") is Marker3D and arena.get_node("AwaySpawn10") is Marker3D,"Reusable 22-player marker nodes exist")
	arena.build_spawn_markers("3-5-2","4-2-3-1")
	check(arena.spawn_markers.size()==22 and arena.get_node("HomeSpawn00").position.is_equal_approx(Rules.formation_positions("3-5-2",true)[0]),"Formation markers rebuild without duplication")
	var ball: RigidBody3D = arena.ball
	check(ball.freeze and ball.position.is_equal_approx(Vector3(0,0.12,0)),"Football is frozen at kickoff center in preview")
	check(is_equal_approx(ball.mass,Rules.BALL_MASS) and is_equal_approx(ball.shape.shape.radius,Rules.BALL_RADIUS) and ball.collision_layer==Rules.BALL_LAYER,"Football mass, sphere collision and layer")
	check(ball.panel_count==32 and ball.get_node("FootballPanels").mesh.surface_get_array_len(0)==540,"Original football mesh contains 20 hexagonal and 12 pentagonal panels")
	check(preview.rig.camera is Camera3D and preview.rig.camera.current,"Preview camera is active")
	check(preview.header.get_global_rect().end.x<=1281 and preview.footer.get_global_rect().end.y<=721,"HUD fits logical viewport")
	var camera_transforms := {}
	for i in range(Rules.CAMERA_MODES.size()):
		preview.cam_picker.select(i)
		preview.cam_picker.item_selected.emit(i)
		check(preview.rig.mode==Rules.CAMERA_MODES[i] and preview.rig.camera.current,Rules.CAMERA_MODES[i]+" camera selector updates active preset")
		camera_transforms[preview.rig.camera.global_transform] = true
		if Rules.CAMERA_MODES[i]=="Aerial":
			check(preview.rig.camera.projection==Camera3D.PROJECTION_ORTHOGONAL,"Aerial preset uses orthographic projection")
		else:
			check(preview.rig.camera.projection==Camera3D.PROJECTION_PERSPECTIVE,Rules.CAMERA_MODES[i]+" uses perspective")
	check(camera_transforms.size()==4,"Four distinct camera transforms")
	preview.cam_picker.select(0)
	preview.cam_picker.item_selected.emit(0)
	var all_corners := true
	for x in [-Rules.HALF_WIDTH,Rules.HALF_WIDTH]:
		for z in [-Rules.HALF_LENGTH,Rules.HALF_LENGTH]:
			if not preview.rig.camera.is_position_in_frustum(Vector3(x,0,z)):
				all_corners = false
	check(all_corners,"Broadcast camera frustum contains all four pitch corners")
	check(preview.status.text.contains("Preview only"),"HUD truthfully identifies preview rather than a playable match")
	check(not preview.rig.set_mode("not-a-camera"),"Unsupported camera rejected")
	preview.lighting_picker.select(1)
	preview.lighting_picker.item_selected.emit(1)
	check(arena.day_mode=="Dusk" and arena.floodlights.all(func(light):return light.visible),"Dusk activates four floodlights in Standard quality")
	check(arena.sunlight.light_energy<0.5 and arena.lamp_material.emission_energy_multiplier>1,"Dusk reduces sun and increases emissive floodlights")
	preview.quality_picker.select(0)
	preview.quality_picker.item_selected.emit(0)
	check(arena.quality_mode=="Eco" and not arena.sunlight.shadow_enabled and arena.seat_batches.all(func(batch):return not batch.visible),"Eco disables directional shadows and decorative seat batches")
	check(arena.floodlights.filter(func(light):return light.visible).size()==2,"Eco dusk limits actual light count to two")
	preview.lighting_picker.select(0)
	preview.lighting_picker.item_selected.emit(0)
	check(arena.day_mode=="Day" and arena.floodlights.all(func(light):return not light.visible) and arena.sunlight.light_energy>1,"Day restores brighter sun and disables floodlights")
	preview.quality_picker.select(1)
	preview.quality_picker.item_selected.emit(1)
	check(arena.quality_mode=="Standard" and arena.sunlight.shadow_enabled and arena.seat_batches.all(func(batch):return batch.visible),"Standard restores seat detail and sun shadows")
	check(not arena.set_lighting("no") and not arena.set_quality("no"),"Unsupported lighting/quality rejected")

	# Physics queries and real simulation under isolated headless Godot.
	await frames(3)
	var space := arena.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(Vector3(12,2,12),Vector3(12,-2,12),Rules.STATIC_LAYER)
	var hit := space.intersect_ray(ray)
	check(not hit.is_empty() and hit.collider == arena.ground and absf(hit.position.y)<0.01,"Physics ray hits ground at pitch height")
	ray = PhysicsRayQueryParameters3D.create(Vector3(0,2.50,51),Vector3(0,2.50,54),Rules.STATIC_LAYER)
	hit = space.intersect_ray(ray)
	check(not hit.is_empty() and hit.collider.name=="GoalFrame" and absf(hit.position.z-52.44)<0.15,"Physics ray hits south crossbar")
	ray = PhysicsRayQueryParameters3D.create(Vector3(3.72,1,51),Vector3(3.72,1,54),Rules.STATIC_LAYER)
	hit = space.intersect_ray(ray)
	check(not hit.is_empty() and hit.collider.name=="GoalFrame","Physics ray hits south goal post")
	ball.reset_ball(Vector3(0,2,0))
	ball.enable_physics()
	await frames(120)
	check(not ball.freeze and ball.global_position.y>=0.08 and ball.global_position.y<=0.30,"Unfrozen ball falls and rests or bounces near pitch under real physics")
	var before_x: float = ball.global_position.x
	ball.apply_central_impulse(Vector3(1.2,0,0))
	await frames(12)
	check(ball.global_position.x>before_x+0.07,"RigidBody football responds to a physics impulse")
	ball.reset_ball()
	await frames(4)
	check(ball.freeze and ball.global_position.length()<0.13 and ball.linear_velocity.is_zero_approx(),"Ball reset restores frozen center state")
	for i in range(arena.goal_areas.size()):
		var area: Area3D = arena.goal_areas[i]
		var end: int = area.get_meta("end")
		ball.reset_ball(Vector3(0,0.15,end*53.4))
		await frames(5)
		check(area.get_overlapping_bodies().has(ball),"Actual physics area detects football inside goal candidate volume %d"%end)
		check(Rules.ball_crossed_goal_line(ball.global_position,end),"Whole-ball gate confirms detected position %d"%end)
	ball.reset_ball()
	await frames(5)
	check(arena.goal_areas.all(func(area):return not area.get_overlapping_bodies().has(ball)),"Goal areas clear after center reset")
	check(FileAccess.get_file_as_string(CollectionStore.SAVE_PATH)==own_bytes and FileAccess.get_file_as_string(SquadStore.SAVE_PATH)==squad_bytes and FileAccess.get_file_as_string(ClubStore.SAVE_PATH)==club_bytes,"Preview and physics tests do not mutate previous-phase saves")
	preview.home_button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	check(find_button(menu,"STADIUM PREVIEW")!=null and not is_instance_valid(preview),"Home navigation removes 3D world and HUD")
	var play := find_button(menu,"PLAY MATCH")
	check(play!=null,"Play Match navigation remains available")
	# Validate that the standalone environment scene works separately from menu.
	var standalone := StadiumScene.instantiate()
	add_child(standalone)
	await get_tree().process_frame
	check(standalone.ball!=null and standalone.goals.size()==2 and standalone.stands.size()==4,"Reusable standalone environment scene builds without preview UI")
	standalone.queue_free()
	await get_tree().process_frame
	finish()

func find_button(node: Node, caption: String) -> Button:
	if node is Button and node.text==caption:
		return node
	for child in node.get_children():
		var found := find_button(child,caption)
		if found!=null:
			return found
	return null
