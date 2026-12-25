extends RigidBody3D
## Physically scaled football with a procedural truncated-icosahedron panel mesh.
const Rules = preload("res://scripts/stadium_rules.gd")
# Conventional icosahedron topology, used to produce original two-tone geometry.
const FACES = [
	[0,11,5],[0,5,1],[0,1,7],[0,7,10],[0,10,11],
	[1,5,9],[5,11,4],[11,10,2],[10,7,6],[7,1,8],
	[3,9,4],[3,4,2],[3,2,6],[3,6,8],[3,8,9],
	[4,9,5],[2,4,11],[6,2,10],[8,6,7],[9,8,1]
]
var panel_count := 0
var shape: CollisionShape3D

func _ready() -> void:
	mass = Rules.BALL_MASS
	collision_layer = Rules.BALL_LAYER
	collision_mask = Rules.STATIC_LAYER
	linear_damp = 0.18
	angular_damp = 0.25
	continuous_cd = true
	var material := PhysicsMaterial.new()
	material.friction = 0.65
	material.bounce = 0.48
	physics_material_override = material
	contact_monitor = true
	max_contacts_reported = 8
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	var sphere := SphereShape3D.new()
	sphere.radius = Rules.BALL_RADIUS
	shape = CollisionShape3D.new()
	shape.name = "FootballCollision"
	shape.shape = sphere
	add_child(shape)
	build_ball()
	reset_ball()

func build_ball() -> void:
	var golden := (1.0+sqrt(5.0))/2.0
	var vertices := [
		Vector3(-1,golden,0),Vector3(1,golden,0),Vector3(-1,-golden,0),Vector3(1,-golden,0),
		Vector3(0,-1,golden),Vector3(0,1,golden),Vector3(0,-1,-golden),Vector3(0,1,-golden),
		Vector3(golden,0,-1),Vector3(golden,0,1),Vector3(-golden,0,-1),Vector3(-golden,0,1)
	]
	var neighbors: Array = []
	for i in range(vertices.size()):
		neighbors.append([])
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for face in FACES:
		var a: int = face[0]
		var b: int = face[1]
		var c: int = face[2]
		for pair in [[a,b],[b,c],[c,a]]:
			if not pair[1] in neighbors[pair[0]]:
				neighbors[pair[0]].append(pair[1])
			if not pair[0] in neighbors[pair[1]]:
				neighbors[pair[1]].append(pair[0])
		var polygon := [
			edge(vertices[a],vertices[b]),edge(vertices[b],vertices[a]),
			edge(vertices[b],vertices[c]),edge(vertices[c],vertices[b]),
			edge(vertices[c],vertices[a]),edge(vertices[a],vertices[c])
		]
		add_panel(polygon,Color("eef3ec"),positions,normals,colors)
	for i in range(vertices.size()):
		var axis: Vector3 = vertices[i].normalized()
		var reference := Vector3.UP if absf(axis.dot(Vector3.UP))<0.9 else Vector3.RIGHT
		var u := axis.cross(reference).normalized()
		var v := axis.cross(u).normalized()
		var ordered: Array = neighbors[i].duplicate()
		ordered.sort_custom(func(a: int,b: int) -> bool:
			var va: Vector3 = edge(vertices[i],vertices[a])
			var vb: Vector3 = edge(vertices[i],vertices[b])
			return atan2(va.dot(v),va.dot(u)) < atan2(vb.dot(v),vb.dot(u))
		)
		var polygon: Array = []
		for index in ordered:
			polygon.append(edge(vertices[i],vertices[index]))
		add_panel(polygon,Color("142a35"),positions,normals,colors)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var panel_material := StandardMaterial3D.new()
	panel_material.vertex_color_use_as_albedo = true
	panel_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	panel_material.roughness = 0.64
	var panels := MeshInstance3D.new()
	panels.name = "FootballPanels"
	panels.mesh = mesh
	panels.material_override = panel_material
	add_child(panels)
	var seam := MeshInstance3D.new()
	seam.name = "SeamCore"
	var core := SphereMesh.new()
	core.radius = Rules.BALL_RADIUS*0.90
	core.height = core.radius*2
	core.radial_segments = 24
	core.rings = 12
	seam.mesh = core
	var seam_material := StandardMaterial3D.new()
	seam_material.albedo_color = Color("152832")
	seam_material.roughness = 0.82
	seam.material_override = seam_material
	add_child(seam)

func edge(a: Vector3,b: Vector3) -> Vector3:
	return (a*2.0+b).normalized()

func add_panel(points: Array, tint: Color, positions: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray) -> void:
	var center := Vector3.ZERO
	for point in points:
		center += point
	center = center.normalized()
	for i in range(points.size()):
		var a: Vector3 = points[i].lerp(center,0.035).normalized()
		var b: Vector3 = points[(i+1)%points.size()].lerp(center,0.035).normalized()
		for vertex in [center,a,b]:
			positions.append(vertex*Rules.BALL_RADIUS)
			normals.append(vertex)
			colors.append(tint)
	panel_count += 1

func reset_ball(at: Vector3 = Vector3(0,Rules.BALL_RADIUS+0.01,0)) -> void:
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_position = at
	rotation = Vector3.ZERO
	reset_physics_interpolation()
	sleeping = false

func enable_physics() -> void:
	freeze = false
	sleeping = false
