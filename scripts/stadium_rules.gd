extends RefCounted
## All dimensions in metres; Y is vertical, attacking ends are ±Z.
const SquadRules = preload("res://scripts/squad_rules.gd")
const LENGTH := 105.0
const WIDTH := 68.0
const HALF_LENGTH := LENGTH/2.0
const HALF_WIDTH := WIDTH/2.0
const LINE_WIDTH := 0.12
const CENTER_RADIUS := 9.15
const PENALTY_DEPTH := 16.5
const PENALTY_WIDTH := 40.32
const GOAL_AREA_DEPTH := 5.5
const GOAL_AREA_WIDTH := 18.32
const PENALTY_DISTANCE := 11.0
const GOAL_WIDTH := 7.32
const GOAL_HEIGHT := 2.44
const POST_DIAMETER := 0.12
const NET_DEPTH := 2.2
const BALL_RADIUS := 0.11
const BALL_MASS := 0.43
const STATIC_LAYER := 1
const BALL_LAYER := 2
const GOAL_AREA_LAYER := 4
const CAMERA_MODES := ["Broadcast", "Aerial", "Goal view", "Ball view"]
const LIGHT_MODES := ["Day", "Dusk"]
const QUALITY_MODES := ["Eco", "Standard"]

## The first/second Vector2 components represent X/Z on the pitch.
static func segment(lines: Array, a: Vector2, b: Vector2) -> void:
	lines.append([a,b])

static func arc(lines: Array, center: Vector2, radius: float, start: float, end: float, steps: int) -> void:
	var prior := center + Vector2(cos(start),sin(start))*radius
	for i in range(1,steps+1):
		var angle := lerpf(start,end,float(i)/steps)
		var next := center + Vector2(cos(angle),sin(angle))*radius
		segment(lines,prior,next)
		prior = next

static func rectangle(lines: Array, x1: float, z1: float, x2: float, z2: float) -> void:
	segment(lines,Vector2(x1,z1),Vector2(x2,z1))
	segment(lines,Vector2(x2,z1),Vector2(x2,z2))
	segment(lines,Vector2(x2,z2),Vector2(x1,z2))
	segment(lines,Vector2(x1,z2),Vector2(x1,z1))

static func box_at_end(lines: Array, end: float, depth: float, box_width: float) -> void:
	var goal_z := end * HALF_LENGTH
	var edge_z := end * (HALF_LENGTH-depth)
	var half := box_width/2.0
	segment(lines,Vector2(-half,goal_z),Vector2(-half,edge_z))
	segment(lines,Vector2(-half,edge_z),Vector2(half,edge_z))
	segment(lines,Vector2(half,edge_z),Vector2(half,goal_z))

static func markings() -> Array:
	var lines: Array = []
	rectangle(lines,-HALF_WIDTH,-HALF_LENGTH,HALF_WIDTH,HALF_LENGTH)
	segment(lines,Vector2(-HALF_WIDTH,0),Vector2(HALF_WIDTH,0))
	arc(lines,Vector2.ZERO,CENTER_RADIUS,0,TAU,80)
	for end in [-1.0,1.0]:
		box_at_end(lines,end,PENALTY_DEPTH,PENALTY_WIDTH)
		box_at_end(lines,end,GOAL_AREA_DEPTH,GOAL_AREA_WIDTH)
		# Penalty arc is the part of the 9.15 m circle outside the penalty box.
		var center := Vector2(0,end*(HALF_LENGTH-PENALTY_DISTANCE))
		var limit := acos((PENALTY_DEPTH-PENALTY_DISTANCE)/CENTER_RADIUS)
		var previous := center + Vector2(sin(-limit),-end*cos(-limit))*CENTER_RADIUS
		for i in range(1,33):
			var t := lerpf(-limit,limit,float(i)/32.0)
			var point := center + Vector2(sin(t),-end*cos(t))*CENTER_RADIUS
			segment(lines,previous,point)
			previous = point
	# Quarter circles face inwards at all four corners.
	arc(lines,Vector2(-HALF_WIDTH,-HALF_LENGTH),1,0,PI/2,14)
	arc(lines,Vector2(HALF_WIDTH,-HALF_LENGTH),1,PI/2,PI,14)
	arc(lines,Vector2(HALF_WIDTH,HALF_LENGTH),1,PI,PI*1.5,14)
	arc(lines,Vector2(-HALF_WIDTH,HALF_LENGTH),1,PI*1.5,TAU,14)
	return lines

static func penalty_spots() -> PackedVector3Array:
	return PackedVector3Array([Vector3.ZERO,Vector3(0,0,-(HALF_LENGTH-PENALTY_DISTANCE)),Vector3(0,0,HALF_LENGTH-PENALTY_DISTANCE)])

static func in_pitch(position: Vector3, margin: float = 0.0) -> bool:
	return absf(position.x) <= HALF_WIDTH+margin and absf(position.z) <= HALF_LENGTH+margin

static func ball_crossed_goal_line(position: Vector3, end: int) -> bool:
	# Future scoring gate: WHOLE ball beyond goal line, between inner post faces
	# and below the crossbar. Area3D alone is not sufficient to award a goal.
	if end != -1 and end != 1:
		return false
	return (end*position.z-BALL_RADIUS >= HALF_LENGTH
		and absf(position.x)+BALL_RADIUS <= GOAL_WIDTH/2.0
		and position.y+BALL_RADIUS <= GOAL_HEIGHT
		and position.y-BALL_RADIUS >= -0.03)

static func formation_positions(formation: String, home: bool) -> PackedVector3Array:
	var result := PackedVector3Array()
	if not SquadRules.LAYOUTS.has(formation):
		return result
	var direction := 1.0 if home else -1.0
	for slot in SquadRules.LAYOUTS[formation]:
		var x := (float(slot[2])-0.5)*WIDTH*0.90
		# Both teams are within their own half before kickoff.
		var z := lerpf(1.5,51.0,float(slot[3]))
		result.append(Vector3(direction*x,0,direction*z))
	return result
