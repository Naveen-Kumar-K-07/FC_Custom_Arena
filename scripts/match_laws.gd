extends RefCounted
## Pure rules for a simplified arcade association-football match.
const Field = preload("res://scripts/stadium_rules.gd")
const Game = preload("res://scripts/gameplay_rules.gd")
const LIVE = "LIVE"
const RESTART = "RESTART"
const HALF_TIME = "HALF_TIME"
const FULL_TIME = "FULL_TIME"
const KICKOFF = "Kickoff"
const THROW_IN = "Throw-in"
const CORNER = "Corner"
const GOAL_KICK = "Goal kick"
const FREE_KICK = "Free kick"
const INDIRECT = "Indirect free kick"
const PENALTY = "Penalty"
const DROP = "Dropped ball"
const GOAL = "Goal"

static func axis(team: int, half: int) -> Vector3:
	return Game.attack_axis(team)*(1 if half==1 else -1)

static func defending_team(end_sign: int, half: int) -> int:
	return Game.HOME if int(axis(Game.HOME,half).z)==-end_sign else Game.AWAY

static func other(team: int) -> int:
	return Game.AWAY if team==Game.HOME else Game.HOME

static func in_penalty(point: Vector3, defending: int, half: int) -> bool:
	var end := -axis(defending,half).z
	return absf(point.x)<=Field.PENALTY_WIDTH/2.0 and end*point.z>=Field.HALF_LENGTH-Field.PENALTY_DEPTH and end*point.z<=Field.HALF_LENGTH+0.1

static func penalty_spot(team: int, half: int) -> Vector3:
	return axis(team,half)*(Field.HALF_LENGTH-Field.PENALTY_DISTANCE)

static func goal_kick_spot(end_sign: int, x: float) -> Vector3:
	return Vector3(4.0 if x>=0 else -4.0,0,end_sign*(Field.HALF_LENGTH-Field.GOAL_AREA_DEPTH))

static func classify_boundary(point: Vector3, last_team: int, half: int, previous: Vector3) -> Dictionary:
	var x_limit := Field.HALF_WIDTH+Field.BALL_RADIUS
	var z_limit := Field.HALF_LENGTH+Field.BALL_RADIUS
	var side_cross := absf(point.x)>=x_limit
	var end_cross := absf(point.z)>=z_limit
	if not side_cross and not end_cross:
		return {"kind":DROP,"team":last_team,"spot":Game.clamp_position(Game.horizontal(point),-1.0)} if point.y < -1 else {}
	var x_sign := 1 if point.x>=0 else -1
	var z_sign := 1 if point.z>=0 else -1
	var t_x := 2.0
	var t_z := 2.0
	if side_cross:
		t_x=clampf((x_sign*x_limit-previous.x)/(point.x-previous.x),0,1) if absf(point.x-previous.x)>0.001 else 0.0
	if end_cross:
		t_z=clampf((z_sign*z_limit-previous.z)/(point.z-previous.z),0,1) if absf(point.z-previous.z)>0.001 else 0.0
	if side_cross and t_x<=t_z:
		var cross_x := previous.lerp(point,t_x)
		return {"kind":THROW_IN,"team":other(last_team),"spot":Vector3(x_sign*Field.HALF_WIDTH,0,clampf(cross_x.z,-Field.HALF_LENGTH+0.3,Field.HALF_LENGTH-0.3))}
	var cross_z := previous.lerp(point,t_z)
	var defender := defending_team(z_sign,half)
	# Test the crossing plane, not the later position behind the net.
	if absf(cross_z.x)+Field.BALL_RADIUS<=Field.GOAL_WIDTH/2.0 and cross_z.y+Field.BALL_RADIUS<=Field.GOAL_HEIGHT and cross_z.y>=Field.BALL_RADIUS-0.03:
		return {"kind":GOAL,"team":other(defender),"spot":Vector3.ZERO,"end":z_sign}
	if last_team==defender:
		return {"kind":CORNER,"team":other(defender),"spot":Vector3((1 if cross_z.x>=0 else -1)*(Field.HALF_WIDTH-0.30),0,z_sign*(Field.HALF_LENGTH-0.30))}
	return {"kind":GOAL_KICK,"team":defender,"spot":goal_kick_spot(z_sign,cross_z.x)}

static func offside_position(attacker: Vector3, ball: Vector3, defenders: Array, attack: Vector3) -> bool:
	if defenders.size()<2:
		return false
	var progress := attacker.dot(attack)
	if progress<=0.015 or progress<=ball.dot(attack)+0.015:
		return false
	var ranks: Array[float] = []
	for point in defenders:
		ranks.append(Vector3(point).dot(attack))
	ranks.sort()
	return progress>ranks[ranks.size()-2]+0.015

static func rear_slide(offender: Vector3, victim: Vector3, facing: Vector3) -> bool:
	var approach := Game.horizontal(offender-victim)
	var forward := Game.horizontal(facing).normalized()
	return approach.length()>0.05 and approach.normalized().dot(forward)<-0.40

static func offside_exempt(kind: String) -> bool:
	return kind in [THROW_IN,CORNER,GOAL_KICK]

static func allowed_actions(kind: String) -> Array:
	match kind:
		THROW_IN: return ["PASS","CHIP"]
		CORNER: return ["PASS","CHIP","SHOOT"]
		GOAL_KICK: return ["PASS","CHIP"]
		FREE_KICK: return ["PASS","CHIP","SHOOT"]
		INDIRECT: return ["PASS","CHIP"]
		PENALTY: return ["SHOOT"]
		_: return ["PASS","CHIP"]
