extends RefCounted
const Field = preload("res://scripts/stadium_rules.gd")
const Squad = preload("res://scripts/squad_rules.gd")
const HOME = 0
const AWAY = 1
const PLAYER_LAYER = 8
const STAT_NAMES = ["pace","shooting","passing","dribbling","defending","physical","goalkeeping"]
const ATTACK_ACTIONS = ["THROUGH","SHOOT","PASS","SPRINT & SKILL"]
const DEFENCE_ACTIONS = ["2ND DEF","SLIDE","SWITCH","SPRINT & TACKLE"]

static func stat(record: Dictionary, name: String) -> float:
	return clampf(float(record.get("attributes",{}).get(name,80))/150.0,0,1)

static func speed(record: Dictionary, sprint: bool, has_ball: bool, stamina: float) -> float:
	var pace := stat(record,"pace")
	var result := lerpf(3.8,5.3,pace)
	if sprint and stamina>0.04:
		result = lerpf(6.0,8.3,pace)
	if has_ball:
		result *= lerpf(0.79,0.93,stat(record,"dribbling"))
	return result

static func pass_speed(record: Dictionary, through: bool) -> float:
	return lerpf(10.5,15.5,stat(record,"passing")) + (3.5 if through else 0.0)

static func shot_speed(record: Dictionary) -> float:
	return lerpf(18,30,stat(record,"shooting"))

static func tackle_range(record: Dictionary, slide: bool) -> float:
	return lerpf(1.35,2.0,stat(record,"defending"))+(0.85 if slide else 0.0)

static func guest(index: int, position: String, home: bool) -> Dictionary:
	var labels := ["Aron","Milo","Neri","Sami","Dario","Ivo","Rian","Toma","Elio","Nico","Jari"]
	var attributes: Dictionary = {}
	for i in range(STAT_NAMES.size()):
		attributes[STAT_NAMES[i]]=75+(index*7+i*13)%38
	if position=="GK":
		attributes.goalkeeping=119
	return {"id":("GUEST_" if home else "RIVAL_")+str(index+1),
		"name":("Guest " if home else "Rival ")+labels[index%labels.size()],
		"position":position,"ovr":120,"attributes":attributes,"guest":home}

static func home_roster(formation: String, ids: Array, available: Dictionary) -> Array:
	var result: Array = []
	if not Squad.LAYOUTS.has(formation):
		return result
	for i in range(11):
		var record: Dictionary = available.get(ids[i],{}) if i<ids.size() else {}
		if record.is_empty():
			record = guest(i,Squad.role_for(formation,i),true)
		result.append(record.duplicate(true))
	return result

static func away_roster(formation: String) -> Array:
	var result: Array = []
	for i in range(11):
		result.append(guest(i,Squad.role_for(formation,i),false))
	return result

static func attack_axis(team: int) -> Vector3:
	return Vector3.FORWARD if team==HOME else Vector3.BACK

static func horizontal(value: Vector3) -> Vector3:
	return Vector3(value.x,0,value.z)

static func clamp_position(value: Vector3, margin: float = 0.2) -> Vector3:
	return Vector3(clampf(value.x,-Field.HALF_WIDTH-margin,Field.HALF_WIDTH+margin),value.y,clampf(value.z,-Field.HALF_LENGTH-margin,Field.HALF_LENGTH+margin))

static func choose_pass(origin: Vector3, desired: Vector3, options: Array, team: int, through: bool = false, axis_override: Vector3 = Vector3.ZERO) -> int:
	var axis := attack_axis(team) if axis_override == Vector3.ZERO else axis_override.normalized()
	var aim := horizontal(desired).normalized()
	if aim.length_squared()<0.01:
		aim = axis
	var best := -1
	var best_value := -INF
	for i in range(options.size()):
		var offset := horizontal(options[i]-origin)
		var distance := offset.length()
		if distance<1.2 or distance>38:
			continue
		var alignment := offset.normalized().dot(aim)
		var forward := offset.normalized().dot(axis)
		var score := alignment*6.0+(forward*1.2 if through else 0.0)-absf(distance-(17.0 if through else 11.0))*0.075
		if score>best_value:
			best_value=score
			best=i
	return best
