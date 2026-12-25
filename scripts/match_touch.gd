extends Control
## Original circular FCA controls. Each touch has independent ownership.
signal action_pressed(action: String)
const Game = preload("res://scripts/gameplay_rules.gd")
const UI = preload("res://scripts/arena_ui.gd")
const PAD_RADIUS := 68.0
const BUTTON_RADIUS := 45.0
const BUTTON_SIZE := Vector2(90,90)
const SKILL_TAP_MS := 230
var movement := Vector2.ZERO
var joystick_id := -999
var active_actions: Dictionary = {}
var down_times: Dictionary = {}
var attack := true
var action_override: Array = []
var disabled := false:
	set(value):
		if disabled!=value:
			disabled=value
			if disabled:
				clear_inputs()
			queue_redraw()
var pad_center := Vector2.ZERO
var action_rects: Dictionary = {}

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	resized.connect(rebuild_layout)
	rebuild_layout()

func rebuild_layout() -> void:
	pad_center=Vector2(110,size.y-110)
	action_rects.clear()
	var keys: Array=action_override if not action_override.is_empty() else (Game.ATTACK_ACTIONS if attack else Game.DEFENCE_ACTIONS)
	# Equal-sized circles in an offset two-column cluster, generous spacing and
	# an original teal/navy treatment. Leave the radar and central pitch clear.
	for i in range(keys.size()):
		var col:=i%2
		var row:=int(i/2.0)
		var center:=Vector2(size.x-174+col*104,size.y-172+row*104-col*20)
		action_rects[keys[i]]=Rect2(center-Vector2.ONE*BUTTON_RADIUS,BUTTON_SIZE)
	queue_redraw()

func set_attack(value: bool) -> void:
	if attack!=value:
		attack=value
		# Mode changes must never reinterpret an already-held shot as a tackle.
		# Preserve joystick and sprint intent only; release cancels the old tap.
		for id in active_actions.keys():
			if active_actions[id] in ["SPRINT & SKILL","SPRINT & TACKLE"]:
				active_actions[id]="SPRINT"
				down_times.erase(id)
			else:
				active_actions.erase(id)
				down_times.erase(id)
		rebuild_layout()

func set_actions(value: Array) -> void:
	if action_override != value:
		clear_inputs()
		action_override=value.duplicate()
		rebuild_layout()

func is_held(action: String) -> bool:
	var actions:=active_actions.values()
	if action=="SPRINT":
		return "SPRINT" in actions or "SPRINT & SKILL" in actions or "SPRINT & TACKLE" in actions
	if action=="PRESS":
		return "2ND DEF" in actions
	return action in actions

func clear_inputs() -> void:
	movement=Vector2.ZERO
	joystick_id=-999
	active_actions.clear()
	down_times.clear()
	queue_redraw()

func hit_action(point: Vector2) -> String:
	for action in action_rects:
		var rect: Rect2=action_rects[action]
		if rect.get_center().distance_squared_to(point)<=BUTTON_RADIUS*BUTTON_RADIUS:
			return action
	return ""

func pointer_down(id: int, point: Vector2) -> bool:
	if disabled or id==joystick_id or active_actions.has(id):
		return false
	if joystick_id==-999 and point.distance_to(pad_center)<=PAD_RADIUS+18:
		joystick_id=id
		move_pointer(id,point)
		return true
	var action:=hit_action(point)
	if action.is_empty():
		return false
	active_actions[id]=action
	down_times[id]=Time.get_ticks_msec()
	if action=="SPRINT & TACKLE":
		action_pressed.emit("TACKLE")
	elif action not in ["SPRINT & SKILL","2ND DEF"]:
		action_pressed.emit(action)
	queue_redraw()
	return true

func move_pointer(id: int, point: Vector2) -> bool:
	if id==joystick_id:
		movement=((point-pad_center)/PAD_RADIUS).limit_length(1.0)
		if movement.length()<0.12:
			movement=Vector2.ZERO
		queue_redraw()
		return true
	return active_actions.has(id)

func pointer_up(id: int, canceled: bool=false) -> bool:
	var consumed:=id==joystick_id or active_actions.has(id)
	if id==joystick_id:
		joystick_id=-999
		movement=Vector2.ZERO
	if not disabled and not canceled and attack and active_actions.get(id,"")=="SPRINT & SKILL" and down_times.has(id):
		if Time.get_ticks_msec()-int(down_times[id])<=SKILL_TAP_MS:
			action_pressed.emit("SKILL")
	active_actions.erase(id)
	down_times.erase(id)
	queue_redraw()
	return consumed

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var handled:=pointer_down(event.index,event.position) if event.pressed and not event.canceled else pointer_up(event.index,event.canceled)
		if handled:
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		if move_pointer(event.index,event.position):
			get_viewport().set_input_as_handled()
	elif not ProjectSettings.get_setting("input_devices/pointing/emulate_touch_from_mouse",true):
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			var handled:=pointer_down(-100,event.position) if event.pressed else pointer_up(-100)
			if handled:
				get_viewport().set_input_as_handled()
		elif event is InputEventMouseMotion and move_pointer(-100,event.position):
			get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		clear_inputs()

func centered_line(value: String, center: Vector2, y: float, font_size: int, color: Color) -> void:
	var width:=UI.BOLD.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	draw_string(UI.BOLD,center+Vector2(-width/2,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)

func _draw() -> void:
	if size.x<=0 or disabled:
		return
	draw_circle(pad_center,PAD_RADIUS,Color("10262fc2"),true,-1,true)
	draw_arc(pad_center,PAD_RADIUS-1,0,TAU,48,Color("8be1d7ce"),2.0,true)
	draw_arc(pad_center,42,0,TAU,32,Color("b9e8e23c"),1.0,true)
	for direction in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		draw_line(pad_center+direction*49,pad_center+direction*58,Color("c5f3e79a"),2,true)
	var knob:=pad_center+movement*43
	draw_circle(knob,27,Color("d4f5e9e8") if joystick_id!=-999 else Color("87aeb2eb"),true,-1,true)
	draw_arc(knob,26,0,TAU,36,Color("ecfff5c0"),2,true)
	for action in action_rects:
		var rect: Rect2=action_rects[action]
		var center:=rect.get_center()
		var sprint_button: bool=action in ["SPRINT & SKILL","SPRINT & TACKLE"]
		var held:=is_held(action) or (sprint_button and is_held("SPRINT"))
		var accent: bool=action in ["SHOOT","SLIDE"]
		var fill:=Color("1f555deb") if held else (Color("343b48e9") if accent else Color("172e3ce2"))
		var border:=Color("ffce86") if accent else Color("83d6cd")
		if held:
			border=Color("e2fff2")
		draw_circle(center,BUTTON_RADIUS,fill,true,-1,true)
		draw_arc(center,BUTTON_RADIUS-1.5,0,TAU,44,border,2.4,true)
		draw_arc(center,BUTTON_RADIUS-6,-PI*0.82,-PI*0.18,18,border.darkened(0.2),1.3,true)
		if sprint_button:
			centered_line("SPRINT",center,-3,13,Color("f5f8ef"))
			centered_line("& "+("SKILL" if action=="SPRINT & SKILL" else "TACKLE"),center,14,12,Color("f5f8ef"))
		elif action=="2ND DEF":
			centered_line("2ND",center,-3,14,Color("f5f8ef"))
			centered_line("DEF",center,14,14,Color("f5f8ef"))
		else:
			centered_line(action,center,5,15,Color("f5f8ef"))
