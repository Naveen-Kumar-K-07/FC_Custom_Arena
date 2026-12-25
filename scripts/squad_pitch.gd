extends Control
## An original, lightweight 2D tactical board. No gameplay physics.
func _ready() -> void:
	resized.connect(queue_redraw)

func _draw() -> void:
	var field := Rect2(Vector2(9, 9), size - Vector2(18, 18))
	if field.size.x <= 0 or field.size.y <= 0:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("0d2830"))
	draw_rect(field, Color("17453f"))
	var stripe_height := field.size.y / 10.0
	for i in range(10):
		if i % 2 == 0:
			draw_rect(Rect2(field.position + Vector2(0, i * stripe_height), Vector2(field.size.x, stripe_height)), Color("1b4b44"))
	var ink := Color("6d9a86")
	var cx := field.get_center().x
	var cy := field.get_center().y
	draw_rect(field, ink, false, 1.3, true)
	draw_line(Vector2(field.position.x, cy), Vector2(field.end.x, cy), ink, 1.3, true)
	draw_arc(Vector2(cx, cy), field.size.y * 0.115, 0, TAU, 48, ink, 1.3, true)
	draw_circle(Vector2(cx, cy), 2.5, ink)
	var penalty_width := field.size.x * 0.39
	var penalty_height := field.size.y * 0.17
	draw_rect(Rect2(Vector2(cx - penalty_width / 2, field.position.y), Vector2(penalty_width, penalty_height)), ink, false, 1.3, true)
	draw_rect(Rect2(Vector2(cx - penalty_width / 2, field.end.y - penalty_height), Vector2(penalty_width, penalty_height)), ink, false, 1.3, true)
	var goal_width := field.size.x * 0.17
	draw_rect(Rect2(Vector2(cx - goal_width / 2, field.position.y), Vector2(goal_width, penalty_height * 0.39)), ink, false, 1.3, true)
	draw_rect(Rect2(Vector2(cx - goal_width / 2, field.end.y - penalty_height * 0.39), Vector2(goal_width, penalty_height * 0.39)), ink, false, 1.3, true)
	draw_circle(Vector2(cx, field.position.y + penalty_height * 0.72), 2, ink)
	draw_circle(Vector2(cx, field.end.y - penalty_height * 0.72), 2, ink)
