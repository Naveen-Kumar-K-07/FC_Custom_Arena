extends Control
const UI = preload("res://scripts/arena_ui.gd")
const Field = preload("res://scripts/stadium_rules.gd")
const Game = preload("res://scripts/gameplay_rules.gd")
var match_host: Node3D
var redraw_timer:=0.0

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE

func to_map(point: Vector3, field: Rect2) -> Vector2:
	# Home attack goes right on radar and on the default broadcast camera.
	var perspective: int=match_host.viewer_team() if is_instance_valid(match_host) and match_host.has_method("viewer_team") else Game.HOME
	var flip: float=-match_host.attack_axis(perspective).z if is_instance_valid(match_host) else 1.0
	return field.position+Vector2(clampf((Field.HALF_LENGTH-point.z*flip)/Field.LENGTH,0,1)*field.size.x,clampf((point.x*flip+Field.HALF_WIDTH)/Field.WIDTH,0,1)*field.size.y)

func _process(delta: float) -> void:
	redraw_timer+=delta
	if redraw_timer>=0.05:
		redraw_timer=fmod(redraw_timer,0.05)
		queue_redraw()

func _draw() -> void:
	if match_host==null or not is_instance_valid(match_host):
		return
	draw_style_box(UI.box(Color("102a32c7"),Color("7dada4a3"),8),Rect2(Vector2.ZERO,size))
	var field:=Rect2(8,7,size.x-16,size.y-14)
	var ink:=Color("9ed0b48a")
	draw_rect(field,ink,false,1.0)
	draw_line(Vector2(field.get_center().x,field.position.y),Vector2(field.get_center().x,field.end.y),ink,1)
	draw_arc(field.get_center(),field.size.y*0.134,0,TAU,24,ink,1,true)
	var depth:=field.size.x*Field.PENALTY_DEPTH/Field.LENGTH
	var height:=field.size.y*Field.PENALTY_WIDTH/Field.WIDTH
	draw_rect(Rect2(field.position.x,field.get_center().y-height/2,depth,height),ink,false,1)
	draw_rect(Rect2(field.end.x-depth,field.get_center().y-height/2,depth,height),ink,false,1)
	for p in match_host.all_players:
		var point:=to_map(p.global_position,field)
		if p.team==(match_host.viewer_team() if match_host.has_method("viewer_team") else Game.HOME):
			draw_circle(point,3.4,Color("6ee6d0"))
		else:
			draw_rect(Rect2(point-Vector2(2.6,2.6),Vector2(5.2,5.2)),Color("f3c278"))
		if p==match_host.controlled:
			draw_arc(point,6.2,0,TAU,18,Color.WHITE,1.8,true)
	if is_instance_valid(match_host.ball):
		draw_circle(to_map(match_host.ball.global_position,field),3.4,Color("ffffff"))
