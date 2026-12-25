extends Node3D
## Original modular stadium; reusable by the future match scene.
const Rules = preload("res://scripts/stadium_rules.gd")
const Ball = preload("res://scripts/stadium_ball.gd")
const UI = preload("res://scripts/arena_ui.gd")
const CLUB_RULES = preload("res://scripts/club_rules.gd")
var ground: StaticBody3D
var ball: RigidBody3D
var goals: Array[Node3D] = []
var goal_areas: Array[Area3D] = []
var stands: Array[Node3D] = []
var seat_batches: Array[MultiMeshInstance3D] = []
var towers: Array[Node3D] = []
var floodlights: Array[SpotLight3D] = []
var spawn_markers: Array[Marker3D] = []
var sunlight: DirectionalLight3D
var environment: Environment
var sky_material: ProceduralSkyMaterial
var lamp_material: StandardMaterial3D
var club_profile: Dictionary
var marking_mesh: MeshInstance3D
var turf_tiles: Array[MeshInstance3D] = []
var day_mode := "Day"
var quality_mode := "Standard"
var geometry_root: Node3D
static var shared_turf: ImageTexture

func _ready() -> void:
	club_profile = ClubStore.get_profile()
	geometry_root = Node3D.new()
	geometry_root.name = "ArenaGeometry"
	add_child(geometry_root)
	build_field()
	for end in [-1,1]:
		build_goal(end)
	for side in ["West","East","North","South"]:
		build_stand(side)
	build_perimeter()
	build_environment()
	build_floodlights()
	ball = Ball.new()
	ball.name = "MatchBall"
	add_child(ball)
	build_spawn_markers(SquadStore.active_formation,"4-3-3")
	set_quality(DeviceSettings.quality)
	set_lighting("Day")

func material(color: Color, roughness: float = 0.9, glow: bool = false) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = roughness
	if glow:
		result.emission_enabled = true
		result.emission = color
		result.emission_energy_multiplier = 0.7
	return result

func box(parent: Node3D, node_name: String, dimensions: Vector3, location: Vector3, mat: Material, shadows: bool = true) -> MeshInstance3D:
	var result := MeshInstance3D.new()
	result.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	result.mesh = mesh
	result.material_override = mat
	result.position = location
	if not shadows:
		result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(result)
	return result

func cylinder(parent: Node3D, node_name: String, radius: float, height: float, location: Vector3, mat: Material, axis: Vector3 = Vector3.UP, shadows: bool = true) -> MeshInstance3D:
	var result := MeshInstance3D.new()
	result.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 1
	result.mesh = mesh
	result.material_override = mat
	result.position = location
	if not axis.is_equal_approx(Vector3.UP):
		result.basis = Basis(Quaternion(Vector3.UP,axis.normalized()))
	if not shadows:
		result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(result)
	return result

func collider(parent: CollisionObject3D, node_name: String, dimensions: Vector3, location: Vector3) -> CollisionShape3D:
	var result := CollisionShape3D.new()
	result.name = node_name
	var shape := BoxShape3D.new()
	shape.size = dimensions
	result.shape = shape
	result.position = location
	parent.add_child(result)
	return result

func build_field() -> void:
	var concrete := material(Color("273947"))
	var apron := material(Color("28533d"))
	var stripe_a := material(Color("327a43"))
	var stripe_b := material(Color("3d894b"))
	var turf_texture:=make_turf_texture()
	for stripe in [stripe_a,stripe_b]:
		stripe.albedo_texture=turf_texture
		stripe.uv1_scale=Vector3(18.0,4.0,1.0)
		stripe.texture_repeat=true
		stripe.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	box(geometry_root,"ArenaBase",Vector3(142,0.3,174),Vector3(0,-0.18,0),concrete,false)
	box(geometry_root,"RunoffGrass",Vector3(81,0.06,118),Vector3(0,-0.04,0),apron,false)
	for i in range(14):
		var stripe_length := Rules.LENGTH/14.0
		var location := Vector3(0,-0.025,-Rules.HALF_LENGTH+(i+0.5)*stripe_length)
		turf_tiles.append(box(geometry_root,"PitchStripe%02d"%i,Vector3(Rules.WIDTH,0.05,stripe_length),location,stripe_a if i%2==0 else stripe_b,false))
	ground = StaticBody3D.new()
	ground.name = "ArenaGround"
	ground.collision_layer = Rules.STATIC_LAYER
	ground.collision_mask = Rules.BALL_LAYER
	var ground_material := PhysicsMaterial.new()
	ground_material.friction = 0.75
	ground_material.bounce = 0.32
	ground.physics_material_override = ground_material
	add_child(ground)
	collider(ground,"GroundShape",Vector3(142,0.4,174),Vector3(0,-0.2,0))
	build_markings()

func build_markings() -> void:
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	for line in Rules.markings():
		var a: Vector2 = line[0]
		var b: Vector2 = line[1]
		var direction := (b-a).normalized()
		var normal := Vector2(-direction.y,direction.x)*Rules.LINE_WIDTH*0.5
		var p1 := a-normal
		var p2 := a+normal
		var p3 := b+normal
		var p4 := b-normal
		for p in [p1,p2,p3,p1,p3,p4]:
			positions.append(Vector3(p.x,0.012,p.y))
			normals.append(Vector3.UP)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var paint := material(Color("f2f3dd"))
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marking_mesh = MeshInstance3D.new()
	marking_mesh.name = "PitchMarkings"
	marking_mesh.mesh = mesh
	marking_mesh.material_override = paint
	marking_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	geometry_root.add_child(marking_mesh)
	for spot in Rules.penalty_spots():
		cylinder(geometry_root,"PitchSpot",0.11,0.008,spot+Vector3(0,0.016,0),paint,Vector3.UP,false)
	for x in [-Rules.HALF_WIDTH,Rules.HALF_WIDTH]:
		for z in [-Rules.HALF_LENGTH,Rules.HALF_LENGTH]:
			cylinder(geometry_root,"CornerFlagPole",0.027,1.5,Vector3(x,0.75,z),material(Color("e5ede2")),Vector3.UP,false)
			box(geometry_root,"CornerFlag",Vector3(0.38,0.27,0.045),Vector3(x+(-0.2 if x>0 else 0.2),1.36,z),material(Color("e8bf47")),false)

func build_goal(end: int) -> void:
	var goal := Node3D.new()
	goal.name = "NorthGoal" if end<0 else "SouthGoal"
	goal.position = Vector3(0,0,end*Rules.HALF_LENGTH)
	add_child(goal)
	goals.append(goal)
	var frame := StaticBody3D.new()
	frame.name = "GoalFrame"
	frame.collision_layer = Rules.STATIC_LAYER
	frame.collision_mask = Rules.BALL_LAYER
	goal.add_child(frame)
	var frame_material := material(Color("e8f0ea"),0.45)
	var half_post := Rules.GOAL_WIDTH/2.0+Rules.POST_DIAMETER/2.0
	var top := Rules.GOAL_HEIGHT+Rules.POST_DIAMETER/2.0
	var post_height := Rules.GOAL_HEIGHT+Rules.POST_DIAMETER
	var diameter := Rules.POST_DIAMETER
	for side in [-1.0,1.0]:
		var location := Vector3(side*half_post,post_height/2.0,0)
		cylinder(frame,"Post",diameter/2.0,post_height,location,frame_material)
		collider(frame,"PostCollision",Vector3(diameter,post_height,diameter),location)
		var back := Vector3(side*half_post,top,end*Rules.NET_DEPTH)
		cylinder(frame,"BackSupport",diameter*0.32,post_height,Vector3(back.x,post_height/2.0,back.z),frame_material)
		cylinder(frame,"RoofSupport",diameter*0.36,Rules.NET_DEPTH,Vector3(back.x,top,end*Rules.NET_DEPTH/2.0),frame_material,Vector3.FORWARD)
	var crossbar_length := Rules.GOAL_WIDTH+diameter*2
	cylinder(frame,"Crossbar",diameter/2.0,crossbar_length,Vector3(0,top,0),frame_material,Vector3.RIGHT)
	collider(frame,"CrossbarCollision",Vector3(crossbar_length,diameter,diameter),Vector3(0,top,0))
	# Net rods are visual mesh lines; lightweight invisible surfaces constrain a ball.
	build_net(goal,end)
	var barriers := StaticBody3D.new()
	barriers.name = "NetCollision"
	barriers.collision_layer = Rules.STATIC_LAYER
	barriers.collision_mask = Rules.BALL_LAYER
	goal.add_child(barriers)
	var net_material := PhysicsMaterial.new()
	net_material.friction = 0.8
	net_material.bounce = 0.12
	barriers.physics_material_override = net_material
	collider(barriers,"BackNet",Vector3(Rules.GOAL_WIDTH+diameter*2,top,0.06),Vector3(0,top/2,end*Rules.NET_DEPTH))
	for side in [-1.0,1.0]:
		collider(barriers,"SideNet",Vector3(0.06,top,Rules.NET_DEPTH),Vector3(side*half_post,top/2,end*Rules.NET_DEPTH/2.0))
	collider(barriers,"TopNet",Vector3(Rules.GOAL_WIDTH+diameter*2,0.06,Rules.NET_DEPTH),Vector3(0,top,end*Rules.NET_DEPTH/2.0))
	var area := Area3D.new()
	area.name = "GoalCandidateZone"
	area.collision_layer = Rules.GOAL_AREA_LAYER
	area.collision_mask = Rules.BALL_LAYER
	area.monitoring = true
	area.monitorable = false
	area.set_meta("end",end)
	goal.add_child(area)
	# Candidate body detection; match scoring must also call whole-ball gate.
	collider(area,"GoalVolume",Vector3(Rules.GOAL_WIDTH,Rules.GOAL_HEIGHT,Rules.NET_DEPTH-0.3),Vector3(0,Rules.GOAL_HEIGHT/2,end*(Rules.NET_DEPTH/2+0.15)))
	goal_areas.append(area)

func build_net(goal: Node3D, end: int) -> void:
	var lines := PackedVector3Array()
	var half := Rules.GOAL_WIDTH/2.0
	var h := Rules.GOAL_HEIGHT
	var depth := Rules.NET_DEPTH*end
	# Back wall: vertical and horizontal wire lines.
	for i in range(25):
		var x := lerpf(-half,half,float(i)/24)
		lines.append(Vector3(x,0,depth))
		lines.append(Vector3(x,h,depth))
		lines.append(Vector3(x,h,0))
		lines.append(Vector3(x,h,depth))
	for i in range(9):
		var y := h*i/8.0
		lines.append(Vector3(-half,y,depth))
		lines.append(Vector3(half,y,depth))
		for side in [-1.0,1.0]:
			lines.append(Vector3(side*half,y,0))
			lines.append(Vector3(side*half,y,depth))
	for i in range(9):
		var z := depth*i/8.0
		lines.append(Vector3(-half,h,z))
		lines.append(Vector3(half,h,z))
		for side in [-1.0,1.0]:
			lines.append(Vector3(side*half,0,z))
			lines.append(Vector3(side*half,h,z))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = lines
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES,arrays)
	var net := MeshInstance3D.new()
	net.name = "GoalNetMesh"
	net.mesh = mesh
	var mat := material(Color("c8dad0"))
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	net.material_override = mat
	net.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	goal.add_child(net)

func build_stand(side: String) -> void:
	var stand := Node3D.new()
	stand.name = side+"Stand"
	geometry_root.add_child(stand)
	stands.append(stand)
	var long_side := side in ["West","East"]
	var sign_value := -1.0 if side in ["West","North"] else 1.0
	var first := 40.5 if long_side else 59.5
	var span := 111.0 if long_side else 76.0
	var tier_depth := 1.55
	var tier_rise := 0.72
	var tier_count := 8
	var concrete := material(Color("405363"))
	var fascia := material(Color(club_profile.badge.primary).lerp(Color("132634"),0.45))
	var accent := material(Color(club_profile.badge.trim))
	var roof := material(Color("314653"),0.65)
	var count := int(span/1.18)
	var transforms: Array[Transform3D] = []
	var tint_list: Array[Color] = []
	var base_tint := Color(club_profile.badge.primary).lerp(Color("385364"),0.60)
	var secondary := Color(club_profile.badge.secondary).lerp(Color("335868"),0.18)
	var trim := Color(club_profile.badge.trim)
	for row in range(tier_count):
		var height := (row+1)*tier_rise
		var outward := sign_value*(first+row*tier_depth)
		var dimensions := Vector3(tier_depth,height,span) if long_side else Vector3(span,height,tier_depth)
		var location := Vector3(outward,height*0.5,0) if long_side else Vector3(0,height*0.5,outward)
		box(stand,"Tier%02d"%row,dimensions,location,concrete,false)
		# Contrasting fascia every fourth row. The geometry remains static in Eco mode.
		if row%4==0:
			var stripe := Vector3(tier_depth,0.10,span) if long_side else Vector3(span,0.10,tier_depth)
			box(stand,"TierFascia",stripe,location+Vector3(0,height*0.5-0.11,0),fascia,false)
		for col in range(count):
			if col%16 in [0,1]:
				continue # regular section aisles
			var along := (col-(count-1)/2.0)*1.18
			var seat_pos := Vector3(outward,height+0.23,along) if long_side else Vector3(along,height+0.23,outward)
			transforms.append(Transform3D(Basis.IDENTITY,seat_pos))
			var color := trim if (col+row*2)%23==0 else (secondary if (col/5+row)%2==0 else base_tint)
			tint_list.append(color)
	var seats := MultiMeshInstance3D.new()
	seats.name = "BatchedSeats"
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	var seat_mesh := BoxMesh.new()
	seat_mesh.size = Vector3(0.72,0.43,0.72)
	batch.mesh = seat_mesh
	batch.instance_count = transforms.size()
	for i in range(transforms.size()):
		batch.set_instance_transform(i,transforms[i])
		batch.set_instance_color(i,tint_list[i])
	seats.multimesh = batch
	var seat_mat := material(Color.WHITE)
	seat_mat.vertex_color_use_as_albedo = true
	seats.material_override = seat_mat
	seats.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stand.add_child(seats)
	seat_batches.append(seats)
	# Distinct four-part cantilevered roof and accent fascia.
	var roof_center := sign_value*(first+tier_depth*4.4)
	var roof_size := Vector3(12.4,0.32,span+2.0) if long_side else Vector3(span+2.0,0.32,12.4)
	var roof_pos := Vector3(roof_center,9.3,0) if long_side else Vector3(0,9.3,roof_center)
	box(stand,"Canopy",roof_size,roof_pos,roof,false)
	var edge := sign_value*(first+tier_depth*0.45)
	box(stand,"CanopyTrim",Vector3(0.38,0.50,span+2) if long_side else Vector3(span+2,0.50,0.38),Vector3(edge,9.15,0) if long_side else Vector3(0,9.15,edge),accent,false)
	var far_side := sign_value*(first+tier_depth*7.3)
	for along in [-span*0.40,-span*0.13,span*0.13,span*0.40]:
		box(stand,"RoofColumn",Vector3(0.48,9.1,0.48),Vector3(far_side,4.55,along) if long_side else Vector3(along,4.55,far_side),fascia,false)
		box(stand,"RoofBeam",Vector3(12,0.25,0.35) if long_side else Vector3(0.35,0.25,12),Vector3(roof_center,8.94,along) if long_side else Vector3(along,8.94,roof_center),fascia,false)
	var front := sign_value*(first-0.92)
	box(stand,"FrontBoard",Vector3(0.32,1.05,span) if long_side else Vector3(span,1.05,0.32),Vector3(front,0.52,0) if long_side else Vector3(0,0.52,front),fascia,false)
	var banner := Label3D.new()
	banner.name = "ClubBanner"
	banner.text = club_profile.abbreviation if long_side else club_profile.name
	banner.font = UI.DISPLAY
	banner.font_size = 96
	banner.pixel_size = 0.014
	banner.modulate = CLUB_RULES.readable_on(fascia.albedo_color)
	banner.outline_size = 4
	banner.position = Vector3(front-sign_value*0.18,0.55,0) if long_side else Vector3(0,0.55,front-sign_value*0.18)
	banner.rotation.y = -sign_value*PI/2 if long_side else (PI if sign_value>0 else 0.0)
	stand.add_child(banner)

func build_perimeter() -> void:
	var track := material(Color("273947"))
	var steel := material(Color("425563"))
	var trim := material(Color(club_profile.badge.secondary))
	# Exterior concourse, entry portals and corner service blocks.
	for x in [-62.0,62.0]:
		box(geometry_root,"SideConcourse",Vector3(9,0.08,152),Vector3(x,-0.045,0),track,false)
	for z in [-79.0,79.0]:
		box(geometry_root,"EndConcourse",Vector3(127,0.08,7),Vector3(0,-0.045,z),track,false)
	for x in [-49.0,49.0]:
		for z in [-67.0,67.0]:
			box(geometry_root,"CornerServiceBlock",Vector3(5.5,3.3,5.5),Vector3(x,1.65,z),steel,false)
			box(geometry_root,"ServiceRoofTrim",Vector3(5.8,0.22,5.8),Vector3(x,3.38,z),trim,false)

func build_environment() -> void:
	var world := WorldEnvironment.new()
	world.name = "StadiumEnvironment"
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_material = ProceduralSkyMaterial.new()
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("c5d8e4")
	environment.ambient_light_energy = 0.66
	world.environment = environment
	add_child(world)
	sunlight = DirectionalLight3D.new()
	sunlight.name = "ArenaSun"
	sunlight.rotation_degrees = Vector3(-54,-32,0)
	sunlight.directional_shadow_max_distance = 110
	sunlight.shadow_enabled = true
	add_child(sunlight)

func build_floodlights() -> void:
	var steel := material(Color("53616a"))
	lamp_material = material(Color("f3f5df"),0.4,true)
	for x in [-54.0,54.0]:
		for z in [-69.0,69.0]:
			var tower := Node3D.new()
			tower.name = "FloodlightTower"
			tower.position = Vector3(x,0,z)
			geometry_root.add_child(tower)
			towers.append(tower)
			cylinder(tower,"LightPole",0.28,17.5,Vector3(0,8.75,0),steel,Vector3.UP,false)
			var top := Node3D.new()
			top.position = Vector3(0,17.5,0)
			tower.add_child(top)
			top.look_at(Vector3(0,0,z*0.20),Vector3.UP)
			box(top,"LampRack",Vector3(4.5,2.4,0.3),Vector3.ZERO,steel,false)
			for row in range(2):
				for col in range(4):
					box(top,"Lamp",Vector3(0.90,0.8,0.20),Vector3((col-1.5)*1.05,(row-0.5)*1.00,-0.23),lamp_material,false)
			var spotlight := SpotLight3D.new()
			spotlight.name = "PitchLight"
			spotlight.position = Vector3(0,17.1,0)
			spotlight.spot_range = 105
			spotlight.spot_angle = 51
			spotlight.light_color = Color("e5edf6")
			spotlight.light_energy = 3.8
			spotlight.shadow_enabled = false
			tower.add_child(spotlight)
			spotlight.look_at(Vector3(0,0,z*0.18),Vector3.UP)
			floodlights.append(spotlight)

func build_spawn_markers(home_formation: String, away_formation: String) -> void:
	for marker in spawn_markers:
		marker.free()
	spawn_markers.clear()
	for home in [true,false]:
		var formation := home_formation if home else away_formation
		var positions := Rules.formation_positions(formation,home)
		for i in range(positions.size()):
			var marker := Marker3D.new()
			marker.name = ("Home" if home else "Away")+"Spawn%02d"%i
			marker.position = positions[i]
			marker.set_meta("home",home)
			marker.set_meta("slot",i)
			add_child(marker)
			spawn_markers.append(marker)

func set_lighting(mode: String) -> bool:
	if not mode in Rules.LIGHT_MODES:
		return false
	day_mode = mode
	var dusk := mode=="Dusk"
	sky_material.sky_top_color = Color("12233e") if dusk else Color("3876b2")
	sky_material.sky_horizon_color = Color("9b7589") if dusk else Color("bcced6")
	sky_material.ground_bottom_color = Color("182731")
	sky_material.ground_horizon_color = Color("425262")
	environment.ambient_light_color = Color("a5b9e0") if dusk else Color("d1e2ed")
	environment.ambient_light_energy = 0.68 if dusk else 0.57
	sunlight.light_color = Color("f3bb8f") if dusk else Color("fff5db")
	sunlight.light_energy = 0.40 if dusk else 1.06
	lamp_material.emission_energy_multiplier = 2.0 if dusk else 0.30
	for light in floodlights:
		light.visible = dusk and (quality_mode=="Standard" or floodlights.find(light)%2==0)
	return true

func make_turf_texture() -> ImageTexture:
	# Cache the deterministic texture across repeated fixtures.
	if is_instance_valid(shared_turf):
		return shared_turf
	var img:=Image.create(128,128,false,Image.FORMAT_RGB8)
	var rng:=RandomNumberGenerator.new()
	rng.seed=43861
	for y in range(128):
		for x in range(128):
			var grain:=rng.randf_range(0.88,1.0)
			var grass:=0.015*sin(float(x)*1.53+float(y)*0.23)
			var value:=clampf(grain+grass,0.85,1.0)
			img.set_pixel(x,y,Color(value,value,minf(1.0,value*0.97)))
	img.generate_mipmaps()
	shared_turf=ImageTexture.create_from_image(img)
	return shared_turf

func set_quality(mode: String) -> bool:
	if not mode in Rules.QUALITY_MODES:
		return false
	quality_mode = mode
	var standard := mode=="Standard"
	sunlight.shadow_enabled = standard
	for batch in seat_batches:
		batch.visible = standard
	for i in range(floodlights.size()):
		floodlights[i].visible = day_mode=="Dusk" and (standard or i%2==0)
	return true
