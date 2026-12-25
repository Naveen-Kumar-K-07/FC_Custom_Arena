extends CharacterBody3D
## Procedural original articulated athlete: shared meshes, jointed limbs,
## acceleration-limited locomotion, gait driven by actual speed.
const Rules = preload("res://scripts/gameplay_rules.gd")
const UI = preload("res://scripts/arena_ui.gd")
const RUN_ACCEL := 10.2
const BRAKE_ACCEL := 14.0
const TURN_RATE := 8.0
const THIGH := 0.405
const SHIN := 0.420
static var mesh_cache: Dictionary = {}
static var material_cache: Dictionary = {}
var record: Dictionary = {}
var team := 0
var slot := 0
var role := ""
var anchor := Vector3.ZERO
var facing := Vector3.FORWARD
var stamina := 1.0
var tackle_cooldown := 0.0
var slide_time := 0.0
var stride_phase := 0.0
var selected := false
var torso_root: Node3D
var left_leg: Node3D
var right_leg: Node3D
var left_knee: Node3D
var right_knee: Node3D
var left_ankle: Node3D
var right_ankle: Node3D
var left_arm: Node3D
var right_arm: Node3D
var left_elbow: Node3D
var right_elbow: Node3D
var marker: MeshInstance3D
var name_label: Label3D
var kit_materials: Dictionary = {}
var gait_speed := 0.0
var kick_time := 0.0
var kick_power := 0.0
var skill_time := 0.0
var skill_cooldown := 0.0
var skill_side := 1.0
var keeper_reaction := 0.0
var keeper_serial := -1
var keeper_recovery := 0.0
var keeper_dive := 0.0
var keeper_holding := false
var keeper_hold_seconds := 0.0
var keeper_side := 0.0
var last_turn := 0.0
var detail_meshes: Array = []

func configure(data: Dictionary, player_team: int, index: int, position_role: String, start: Vector3, materials: Dictionary) -> void:
	record=data.duplicate(true)
	team=player_team
	slot=index
	role=position_role
	anchor=start
	position=start
	facing=Rules.attack_axis(team)
	kit_materials=materials

func _ready() -> void:
	collision_layer=Rules.PLAYER_LAYER
	collision_mask=1|Rules.PLAYER_LAYER
	floor_snap_length=0.28
	var collider:=CollisionShape3D.new()
	var shape:=CapsuleShape3D.new()
	shape.radius=0.265
	shape.height=1.76
	collider.shape=shape
	collider.position.y=0.889
	add_child(collider)
	build_model()
	update_facing(facing)
	animate(0)

func material(color: Color) -> StandardMaterial3D:
	var key:=color.to_html(true)
	if not material_cache.has(key):
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=color
		mat.roughness=0.92
		material_cache[key]=mat
	return material_cache[key]

func sphere_shape() -> SphereMesh:
	if not mesh_cache.has("sphere"):
		var shape:=SphereMesh.new()
		shape.radius=0.5
		shape.height=1
		shape.radial_segments=12
		shape.rings=6
		mesh_cache.sphere=shape
	return mesh_cache.sphere

func tapered_shape(top: float, bottom: float, height: float) -> CylinderMesh:
	var key:="cyl %.3f %.3f %.3f"%[top,bottom,height]
	if not mesh_cache.has(key):
		var shape:=CylinderMesh.new()
		shape.top_radius=top
		shape.bottom_radius=bottom
		shape.height=height
		shape.radial_segments=10
		shape.rings=1
		mesh_cache[key]=shape
	return mesh_cache[key]

func mesh_part(parent: Node3D, shape: Mesh, mat: Material, point: Vector3, scale_value: Vector3=Vector3.ONE) -> MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.mesh=shape
	part.material_override=mat
	part.position=point
	part.scale=scale_value
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	if shape is SphereMesh or shape is CylinderMesh:
		detail_meshes.append([part,shape])
	return part

func oval(parent: Node3D, scale_value: Vector3, mat: Material, point: Vector3) -> MeshInstance3D:
	return mesh_part(parent,sphere_shape(),mat,point,scale_value)

func taper(parent: Node3D, top: float, bottom: float, height: float, depth: float, mat: Material, point: Vector3) -> MeshInstance3D:
	return mesh_part(parent,tapered_shape(top,bottom,height),mat,point,Vector3(1,1,depth))

func limb(parent: Node3D, point: Vector3) -> Node3D:
	var pivot:=Node3D.new()
	pivot.position=point
	parent.add_child(pivot)
	return pivot

func add_ground_shadow() -> void:
	if not mesh_cache.has("shadow_quad"):
		var quad:=QuadMesh.new()
		quad.size=Vector2(0.95,1.08)
		mesh_cache.shadow_quad=quad
		var texture_image:=Image.create(32,32,false,Image.FORMAT_RGBA8)
		for y in range(32):
			for x in range(32):
				var r:=Vector2((x-15.5)/15.5,(y-15.5)/15.5).length()
				texture_image.set_pixel(x,y,Color(0.015,0.025,0.02,0.28*pow(maxf(0,1-r),1.6)))
		var shadow_material:=StandardMaterial3D.new()
		shadow_material.albedo_texture=ImageTexture.create_from_image(texture_image)
		shadow_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		shadow_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		shadow_material.cull_mode=BaseMaterial3D.CULL_DISABLED
		material_cache.shadow=shadow_material
	var shadow:=mesh_part(self,mesh_cache.shadow_quad,material_cache.shadow,Vector3(0,0.009,0))
	shadow.rotation.x=-PI/2

func build_model() -> void:
	var skins:=[Color("b9815b"),Color("e3b18a"),Color("805637"),Color("d49468"),Color("593b2d")]
	var skin:=material(skins[(slot+team*2)%skins.size()])
	var hair:=material(Color("302921") if slot%3==0 else Color("181e25"))
	var boots:=material(Color("172228"))
	var gloves:=material(Color("cfddd2")) if role=="GK" else skin
	add_ground_shadow()
	torso_root=Node3D.new()
	add_child(torso_root)
	# Anatomically rounded torso and hips with kit UVs; no commercial likeness.
	taper(torso_root,0.225,0.173,0.475,0.65,kit_materials.shirt,Vector3(0,1.125,0))
	oval(torso_root,Vector3(0.38,0.21,0.25),kit_materials.shorts,Vector3(0,0.84,0))
	taper(torso_root,0.076,0.082,0.11,0.94,skin,Vector3(0,1.405,0))
	oval(torso_root,Vector3(0.236,0.30,0.235),skin,Vector3(0,1.588,-0.005))
	oval(torso_root,Vector3(0.244,0.132,0.243),hair,Vector3(0,1.686,0.011))
	oval(torso_root,Vector3(0.052,0.078,0.055),skin,Vector3(0,1.568,-0.114))
	left_leg=limb(torso_root,Vector3(-0.105,0.85,0))
	right_leg=limb(torso_root,Vector3(0.105,0.85,0))
	var legs: Array=[left_leg,right_leg]
	var knees: Array=[]
	var ankles: Array=[]
	for hip in legs:
		taper(hip,0.105,0.077,0.275,1.05,kit_materials.shorts,Vector3(0,-0.132,0))
		taper(hip,0.078,0.067,0.135,0.98,skin,Vector3(0,-0.335,0))
		var knee:=limb(hip,Vector3(0,-THIGH,0))
		knees.append(knee)
		oval(knee,Vector3(0.14,0.135,0.14),skin,Vector3.ZERO)
		taper(knee,0.072,0.047,0.31,1.05,kit_materials.socks,Vector3(0,-0.225,0))
		taper(knee,0.072,0.070,0.06,1.04,kit_materials.trim,Vector3(0,-0.075,0))
		var ankle:=limb(knee,Vector3(0,-SHIN,0))
		ankles.append(ankle)
		oval(ankle,Vector3(0.135,0.12,0.27),boots,Vector3(0,0.008,-0.06))
	left_knee=knees[0]
	right_knee=knees[1]
	left_ankle=ankles[0]
	right_ankle=ankles[1]
	left_arm=limb(torso_root,Vector3(-0.243,1.319,0))
	right_arm=limb(torso_root,Vector3(0.243,1.319,0))
	var elbows:Array=[]
	for shoulder in [left_arm,right_arm]:
		oval(shoulder,Vector3(0.18,0.19,0.19),kit_materials.shirt,Vector3(0,-0.03,0))
		taper(shoulder,0.082,0.065,0.185,1.02,kit_materials.accent,Vector3(0,-0.085,0))
		taper(shoulder,0.062,0.052,0.10,1.0,skin,Vector3(0,-0.213,0))
		var elbow:=limb(shoulder,Vector3(0,-0.265,0))
		elbows.append(elbow)
		taper(elbow,0.056,0.042,0.205,1.0,skin,Vector3(0,-0.102,0))
		oval(elbow,Vector3(0.09,0.145,0.085),gloves,Vector3(0,-0.246,-0.012))
	left_elbow=elbows[0]
	right_elbow=elbows[1]
	marker=MeshInstance3D.new()
	if not mesh_cache.has("selection_ring"):
		var ring:=TorusMesh.new()
		ring.inner_radius=0.46
		ring.outer_radius=0.52
		ring.rings=6
		ring.ring_segments=24
		mesh_cache.selection_ring=ring
		var mark:=StandardMaterial3D.new()
		mark.albedo_color=Color("65eacb")
		mark.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		material_cache.selection_ring=mark
	marker.mesh=mesh_cache.selection_ring
	marker.material_override=material_cache.selection_ring
	marker.position.y=0.029
	marker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marker)
	name_label=Label3D.new()
	name_label.text=str(record.name).get_slice(" ",0)
	name_label.font=UI.BODY
	name_label.font_size=42
	name_label.pixel_size=0.0085
	name_label.outline_size=7
	name_label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	name_label.position=Vector3(0,2.05,0)
	add_child(name_label)
	set_selected(false)

func set_selected(value: bool) -> void:
	selected=value
	if marker!=null:
		marker.visible=value
		name_label.visible=value

func update_facing(direction: Vector3) -> void:
	var flat:=Rules.horizontal(direction).normalized()
	if flat.length_squared()>0.01:
		facing=flat
		rotation.y=atan2(-flat.x,-flat.z)

func begin_skill(direction: Vector3) -> bool:
	if skill_cooldown>0 or slide_time>0 or keeper_recovery>0:
		return false
	var side:=Vector3(-facing.z,0,facing.x)
	skill_side=1.0 if direction.dot(side)>=0 else -1.0
	skill_time=0.34
	skill_cooldown=1.1
	return true

func begin_kick(power: float) -> void:
	kick_time=0.24
	kick_power=clampf(power,0,1)

func begin_keeper_save(side: float, is_parry: bool) -> void:
	keeper_side=signf(side)
	keeper_dive=0.42 if is_parry or absf(side)>0.55 else 0.22
	keeper_recovery=0.85 if is_parry else 0.60

func drive(direction: Vector3, sprint: bool, has_ball: bool, delta: float) -> void:
	tackle_cooldown=maxf(0,tackle_cooldown-delta)
	slide_time=maxf(0,slide_time-delta)
	skill_time=maxf(0,skill_time-delta)
	skill_cooldown=maxf(0,skill_cooldown-delta)
	kick_time=maxf(0,kick_time-delta)
	keeper_dive=maxf(0,keeper_dive-delta)
	keeper_recovery=maxf(0,keeper_recovery-delta)
	var flat:=Rules.horizontal(direction).limit_length(1.0)
	var magnitude:=flat.length()
	var sharpness:=0.0
	last_turn=0
	if magnitude>0.045 and slide_time<=0:
		var desired:=atan2(-flat.x,-flat.z)
		var turn:=wrapf(desired-rotation.y,-PI,PI)
		sharpness=absf(turn)/PI
		last_turn=clampf(turn,-TURN_RATE*delta,TURN_RATE*delta)
		rotation.y+=last_turn
		facing=Vector3(-sin(rotation.y),0,-cos(rotation.y))
	var running:=sprint and stamina>0.04 and magnitude>0.12
	stamina=clampf(stamina+(-0.080 if running else 0.052)*delta,0,1)
	var target:=facing*magnitude*Rules.speed(record,running,has_ball,stamina)
	target*=lerpf(1.0,0.40,sharpness)
	if skill_time>0 and has_ball:
		var lateral:=Vector3(-facing.z,0,facing.x)*skill_side
		target=(target+lateral*1.45*sin(skill_time/0.34*PI)).limit_length(7.2)
	if slide_time>0:
		target=facing*lerpf(1.7,5.6,slide_time/0.32)
	if keeper_dive>0 or kick_time>0.17:
		target*=0.27
	var horizontal:=Rules.horizontal(velocity)
	var accel:=BRAKE_ACCEL if magnitude<0.045 or horizontal.dot(target)<0 or target.length()<horizontal.length() else RUN_ACCEL
	horizontal=horizontal.move_toward(target,accel*delta).limit_length(8.3)
	velocity.x=horizontal.x
	velocity.z=horizontal.z
	velocity.y=velocity.y-18*delta if not is_on_floor() else -0.15
	move_and_slide()
	global_position=Rules.clamp_position(global_position)
	animate(delta)

func pose_leg(hip: Node3D, knee: Node3D, ankle: Node3D, phase: float, speed: float, freq: float, blend: float, pelvis: float) -> void:
	# Travel distance during stance follows actual world speed. Swing returns
	# smoothly, with a knee bend and restrained ankle clearance.
	var run:=clampf((speed-2.2)/5.4,0,1)
	var stance:=lerpf(0.60,0.26,run)
	var travel:=minf(1.02,speed*stance/maxf(freq,0.1))
	var fore:=0.0
	var lift:=0.0
	if phase<stance:
		fore=lerpf(travel*0.5,-travel*0.5,phase/stance)
	else:
		var t:=(phase-stance)/(1.0-stance)
		var ease:=t*t*(3.0-2.0*t)
		fore=lerpf(-travel*0.5,travel*0.5,ease)
		lift=sin(t*PI)*lerpf(0.085,0.23,run)
	fore*=blend
	lift*=blend
	var down:=0.85+pelvis-0.068-lift
	var d:=clampf(Vector2(fore,down).length(),0.175,THIGH+SHIN-0.002)
	var hip_angle:=atan2(fore,down)+acos(clampf((THIGH*THIGH+d*d-SHIN*SHIN)/(2*THIGH*d),-1,1))
	var bend:=PI-acos(clampf((THIGH*THIGH+SHIN*SHIN-d*d)/(2*THIGH*SHIN),-1,1))
	hip.rotation.x=clampf(hip_angle,-0.7,1.12)
	knee.rotation.x=-clampf(bend,0,1.65)
	ankle.rotation.x=clampf(-hip.rotation.x-knee.rotation.x,-0.55,0.55)

func animate(delta: float) -> void:
	if torso_root==null:
		return
	var speed:=Rules.horizontal(velocity).length()
	gait_speed=lerpf(gait_speed,speed,1.0-exp(-13.0*delta)) if delta>0 else speed
	var run:=clampf((gait_speed-2.2)/5.4,0,1)
	var blend:=clampf(gait_speed/1.0,0,1)
	var freq:=lerpf(0.80,1.92,clampf(gait_speed/8.0,0,1))
	if gait_speed>0.07:
		stride_phase=fmod(stride_phase+delta*freq,1.0)
	var pelvis:=lerpf(-0.005,-0.074,run)*blend+sin(stride_phase*TAU*2)*0.016*blend
	torso_root.position.y=pelvis
	torso_root.rotation.x=-lerpf(0.015,0.15,run)*blend
	torso_root.rotation.z=clampf(-last_turn*1.4,-0.15,0.15)*blend
	pose_leg(left_leg,left_knee,left_ankle,stride_phase,gait_speed,freq,blend,pelvis)
	pose_leg(right_leg,right_knee,right_ankle,fmod(stride_phase+0.5,1.0),gait_speed,freq,blend,pelvis)
	var swing:=sin(stride_phase*TAU)*lerpf(0.30,0.65,run)*blend
	left_arm.rotation=Vector3(-swing,0,-0.15)
	right_arm.rotation=Vector3(swing,0,0.15)
	left_elbow.rotation.x=lerpf(0.28,1.05,run)*blend
	right_elbow.rotation.x=lerpf(0.28,1.05,run)*blend
	if skill_time>0:
		torso_root.rotation.z=0.18*skill_side*sin(skill_time/0.34*PI)
	if kick_time>0:
		var phase:=1.0-kick_time/0.24
		right_leg.rotation.x=sin(phase*PI)*(0.55+0.45*kick_power)-0.28
		right_knee.rotation.x=-0.58*(1.0-phase)
		right_ankle.rotation.x=0.10
	if slide_time>0:
		torso_root.position.y=-0.44
		torso_root.rotation.x=0.76
		left_leg.rotation.x=1.08
		right_leg.rotation.x=0.73
		left_knee.rotation.x=-0.25
		right_knee.rotation.x=-0.5
	elif keeper_dive>0:
		var progress:=sin((1.0-keeper_dive/0.42)*PI)
		torso_root.rotation.z=clampf(-keeper_side*progress*1.02,-1.02,1.02)
		torso_root.position.y=-0.22*absf(progress)
		left_arm.rotation=Vector3(-1.65,0,-0.55)
		right_arm.rotation=Vector3(-1.65,0,0.55)
	if keeper_holding:
		left_arm.rotation=Vector3(0.92,0,-0.21)
		right_arm.rotation=Vector3(0.92,0,0.21)
		left_elbow.rotation.x=0.95
		right_elbow.rotation.x=0.95

func reset_pose(point: Vector3) -> void:
	global_position=point
	velocity=Vector3.ZERO
	stamina=1.0
	slide_time=0
	tackle_cooldown=0
	gait_speed=0
	skill_time=0
	skill_cooldown=0
	kick_time=0
	keeper_reaction=0
	keeper_serial=-1
	keeper_recovery=0
	keeper_dive=0
	keeper_holding=false
	keeper_hold_seconds=0
	last_turn=0
	stride_phase=0
	update_facing(Rules.attack_axis(team))
	animate(0)
	reset_physics_interpolation()

func set_visual_quality(mode: String) -> void:
	# Shared lower-resolution meshes retain all joint pivots/animations and
	# collider dimensions; only rendered triangles are reduced in Eco.
	for entry in detail_meshes:
		var part: MeshInstance3D = entry[0]
		var original: PrimitiveMesh = entry[1]
		if mode != "Eco":
			part.mesh = original
			continue
		var key := "eco_%d" % original.get_instance_id()
		if not mesh_cache.has(key):
			var simple: PrimitiveMesh = original.duplicate()
			if simple is SphereMesh:
				simple.radial_segments=8
				simple.rings=4
			elif simple is CylinderMesh:
				simple.radial_segments=6
			mesh_cache[key]=simple
		part.mesh=mesh_cache[key]
