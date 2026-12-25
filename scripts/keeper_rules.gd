extends RefCounted
## Deterministic symmetric keeper rules. No unconditional saves or dice rolls.
const Game = preload("res://scripts/gameplay_rules.gd")
const Field = preload("res://scripts/stadium_rules.gd")
const CATCH = "CATCH"
const PARRY = "PARRY"
const MISS = "MISS"

static func reaction_seconds(record: Dictionary) -> float:
	return lerpf(0.34,0.17,Game.stat(record,"goalkeeping"))

static func reach(record: Dictionary) -> float:
	return lerpf(0.92,1.48,Game.stat(record,"goalkeeping"))

static func vertical_reach(record: Dictionary) -> float:
	return lerpf(1.68,2.13,Game.stat(record,"goalkeeping"))

static func own_box(point: Vector3, axis: Vector3) -> bool:
	return absf(point.x)<=Field.PENALTY_WIDTH/2 and point.dot(-axis)>=Field.HALF_LENGTH-Field.PENALTY_DEPTH and point.dot(-axis)<=Field.HALF_LENGTH+0.03

static func goal_prediction(point: Vector3, velocity: Vector3, axis: Vector3) -> Dictionary:
	var forward:=velocity.dot(-axis)
	if forward<3.5:
		return {}
	var seconds:=(Field.HALF_LENGTH-point.dot(-axis))/forward
	if seconds<=0 or seconds>2.2:
		return {}
	var x:=point.x+velocity.x*seconds
	if absf(x)>Field.GOAL_WIDTH/2+1.1:
		return {}
	# Horizontal prediction only; actual height/range is tested at interception.
	return {"seconds":seconds,"x":x}

static func position_target(point: Vector3, velocity: Vector3, keeper: Vector3, axis: Vector3, reacting: bool, loose: bool) -> Vector3:
	var depth:=Field.HALF_LENGTH-point.dot(-axis)
	var advance:=clampf(1.3+depth*0.05,1.3,3.8)
	var x:=clampf(point.x*0.115,-2.55,2.55)
	var prediction:=goal_prediction(point,velocity,axis)
	if reacting and not prediction.is_empty():
		var t:=clampf((keeper.dot(-axis)-point.dot(-axis))/maxf(0.01,velocity.dot(-axis)),0,1.25)
		x=clampf(point.x+velocity.x*t,-3.15,3.15)
		advance=clampf(Field.HALF_LENGTH-keeper.dot(-axis),0.7,2.4)
	if loose and velocity.length()<4.8 and own_box(point,axis) and depth>0.25 and depth<8.0 and Game.horizontal(point-keeper).length()<5.6:
		x=clampf(point.x,-5.0,5.0)
		advance=clampf(depth,0.65,7.5)
	return Vector3(x,0,-axis.z*(Field.HALF_LENGTH-advance))

static func save_result(record: Dictionary, keeper: Vector3, point: Vector3, velocity: Vector3, axis: Vector3, reaction: float, recovery: float) -> String:
	if recovery>0 or not own_box(point,axis) or not own_box(keeper,axis):
		return MISS
	var lateral:=absf(point.x-keeper.x)
	var depth:=absf(point.z-keeper.z)
	var speed:=velocity.length()
	if point.y<0.05 or point.y>vertical_reach(record) or depth>0.92:
		return MISS
	if speed<4.8 and lateral<=0.77 and point.y<=0.8:
		return CATCH
	# Only a reacted-to ball travelling toward this goal can trigger a diving save.
	if reaction<reaction_seconds(record) or velocity.dot(-axis)<2.0 or lateral>reach(record):
		return MISS
	var catch_speed:=lerpf(10.0,15.8,Game.stat(record,"goalkeeping"))
	if speed<=catch_speed and lateral<=reach(record)*0.61 and point.y<=1.72:
		return CATCH
	# Powerful close-range shots may still beat a keeper. Harder/outer shots parry.
	if speed>31.0 or lateral>reach(record)*(1.0 if speed<24.0 else 0.78):
		return MISS
	return PARRY

static func parry_velocity(keeper: Vector3, point: Vector3, velocity: Vector3, axis: Vector3) -> Vector3:
	var side:=signf(point.x-keeper.x)
	if side==0:
		side=1.0 if velocity.x>=0 else -1.0
	return Vector3(side*clampf(velocity.length()*0.48,5.5,12.5),clampf(velocity.length()*0.10,1.4,3.4),axis.z*clampf(velocity.length()*0.3,3.5,8.0))
