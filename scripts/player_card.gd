extends Button
## Original, vector-rendered trading-card artwork. No external player likenesses.
const UI = preload("res://scripts/arena_ui.gd")
const ART := {
	"Legendary": [Color("d9ad56"), Color("49331c"), Color("ffe5a7")],
	"Icon": [Color("c3d4e7"), Color("303f54"), Color("f4f8ff")],
	"Hero": [Color("bd92ff"), Color("392452"), Color("efd9ff")],
	"Modern": [Color("47d7c6"), Color("143f48"), Color("c9fff2")]
}
var player_data: Dictionary
var owned := false
var selected := false

func configure(p: Dictionary, is_owned: bool, is_selected: bool) -> void:
	player_data = p
	owned = is_owned
	selected = is_selected
	custom_minimum_size = Vector2(185, 220)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "%s • %d OVR • %s • %s" % [p.name, p.ovr, p.position, p.category]
	for state in ["normal", "pressed", "hover", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	resized.connect(queue_redraw)
	queue_redraw()

func set_state(is_owned: bool, is_selected: bool) -> void:
	owned = is_owned
	selected = is_selected
	queue_redraw()

func poly(points: Array, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), tint)

func fit(value: String, font: Font, px: int, width_px: float) -> String:
	if font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= width_px:
		return value
	var shortened := value
	while shortened.length() > 0 and font.get_string_size(shortened + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width_px:
		shortened = shortened.left(shortened.length() - 1)
	return shortened + "…"

func word(value: String, x: float, y: float, px: int, tint: Color, font: Font = UI.BOLD) -> void:
	draw_string(font, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)

func _draw() -> void:
	if player_data.is_empty() or size.x <= 0 or size.y <= 0:
		return
	# Use an invariant logical artboard and position canvas drawings inside the button.
	draw_set_transform(Vector2.ZERO, 0.0, size / Vector2(190, 220))
	var colors: Array = ART[player_data.category]
	var accent: Color = colors[0]
	var base: Color = colors[1]
	var pale: Color = colors[2]
	var edge := accent if selected or is_hovered() or has_focus() else accent.darkened(0.38)
	var frame := PackedVector2Array([Vector2(9, 0), Vector2(171, 0), Vector2(189, 18), Vector2(189, 207), Vector2(176, 219), Vector2(0, 219), Vector2(0, 10)])
	draw_colored_polygon(frame, Color("102032"))
	poly([Vector2(10, 4), Vector2(169, 4), Vector2(185, 20), Vector2(185, 153), Vector2(4, 153), Vector2(4, 12)], base)
	# Layered foil shapes, distinct motif for each rarity.
	match player_data.category:
		"Legendary":
			for x in [45, 80, 115, 150]:
				poly([Vector2(x, 4), Vector2(x+16, 4), Vector2(10, 153), Vector2(4, 153)], Color(accent, 0.09))
			draw_arc(Vector2(124, 82), 56, 0, TAU, 44, Color(accent, 0.25), 1.5, true)
		"Icon":
			for i in range(5):
				draw_arc(Vector2(124, 81), 22+i*10, PI*0.7, PI*2.15, 28, Color(accent, 0.22), 1.2, true)
		"Hero":
			for i in range(4):
				var x := 36 + i*29
				draw_polyline(PackedVector2Array([Vector2(x, 5), Vector2(x+30, 75), Vector2(x+8, 153)]), Color(accent, 0.35), 4, true)
		"Modern":
			for i in range(6):
				draw_line(Vector2(57+i*18, 4), Vector2(11+i*25, 153), Color(accent, 0.16), 2, true)
			draw_rect(Rect2(91, 12, 83, 115), Color(accent, 0.1), false, 1)
	portrait(accent, base)
	poly([Vector2(4, 4), Vector2(72, 4), Vector2(58, 84), Vector2(4, 84)], Color("0b1523"))
	word(str(int(player_data.ovr)), 11, 50, 48, pale, UI.DISPLAY)
	word(player_data.position, 13, 73, 22, accent, UI.DISPLAY)
	draw_rect(Rect2(0, 153, 189, 65), Color("0c1928"))
	draw_line(Vector2(0, 153), Vector2(188, 153), accent, 2)
	word(fit(player_data.name, UI.BOLD, 16, 168), 10, 178, 16, UI.INK)
	word(player_data.category.to_upper(), 10, 201, 13, accent)
	if owned:
		draw_circle(Vector2(170, 196), 9, Color("153b3c"))
		draw_polyline(PackedVector2Array([Vector2(165,196), Vector2(169,200), Vector2(175,191)]), UI.CYAN, 2, true)
	else:
		draw_circle(Vector2(170, 196), 8, Color("45556a"), false, 1.5, true)
	var closed := frame.duplicate()
	closed.append(frame[0])
	draw_polyline(closed, edge, 3 if selected else 1.4, true)
	if selected:
		draw_rect(Rect2(5, 211, 180, 4), accent)
	draw_set_transform(Vector2.ZERO)

func portrait(accent: Color, base: Color) -> void:
	# Stable ID-derived features, original geometric sports illustration.
	var rng := RandomNumberGenerator.new()
	rng.seed = player_data.id.hash()
	var skin: Color = [Color("f1bb91"), Color("cf916b"), Color("ab7052"), Color("87553e"), Color("e6ad80"), Color("68422e")][rng.randi_range(0, 5)]
	var hair: Color = [Color("1c2430"), Color("342521"), Color("795438"), Color("382e2c"), Color("18232a")][rng.randi_range(0, 4)]
	var kit: Color = [Color("2b506c"), Color("1f645f"), Color("7f3b48"), Color("565185"), Color("9c7140")][rng.randi_range(0,4)]
	var cx := 119.0 + rng.randf_range(-5.0, 5.0)
	var head_w := rng.randf_range(20.0, 25.0)
	var top := rng.randf_range(24.0, 31.0)
	draw_circle(Vector2(cx, 85), 61, Color(accent, 0.12))
	# Neck and jersey.
	poly([Vector2(cx-10, 91),Vector2(cx+10,91),Vector2(cx+12,111),Vector2(cx-12,111)], skin.darkened(.14))
	poly([Vector2(cx-17,103),Vector2(cx-44,116),Vector2(cx-56,151),Vector2(cx+58,151),Vector2(cx+43,116),Vector2(cx+17,103),Vector2(cx,112)], kit)
	poly([Vector2(cx-17,104),Vector2(cx,115),Vector2(cx+17,104),Vector2(cx+10,119),Vector2(cx,124),Vector2(cx-10,119)], accent)
	poly([Vector2(cx-43,117),Vector2(cx-35,113),Vector2(cx-21,151),Vector2(cx-33,151)], kit.lightened(.17))
	poly([Vector2(cx+35,113),Vector2(cx+43,117),Vector2(cx+33,151),Vector2(cx+21,151)], kit.darkened(.16))
	draw_line(Vector2(cx-14,140),Vector2(cx+15,140),Color(accent,.7),2,true)
	# Face as layered polygon, ear silhouettes, variable hairstyle and jaw.
	draw_circle(Vector2(cx-head_w, 67), 6, skin.darkened(.12), true, -1, true)
	draw_circle(Vector2(cx+head_w, 67), 6, skin.darkened(.12), true, -1, true)
	poly([Vector2(cx-head_w,top+16),Vector2(cx-14,top+2),Vector2(cx+14,top+2),Vector2(cx+head_w,top+17),Vector2(cx+head_w-2,80),Vector2(cx+13,94),Vector2(cx,99),Vector2(cx-13,94),Vector2(cx-head_w+2,80)],skin)
	poly([Vector2(cx,top+4),Vector2(cx+head_w,top+17),Vector2(cx+head_w-2,80),Vector2(cx+13,94),Vector2(cx,99),Vector2(cx+5,77)],skin.darkened(.12))
	match rng.randi_range(0,3):
		0:
			poly([Vector2(cx-head_w-2,57),Vector2(cx-head_w-3,top+12),Vector2(cx-13,top-3),Vector2(cx+11,top-7),Vector2(cx+head_w+3,top+12),Vector2(cx+head_w,56),Vector2(cx+10,top+14),Vector2(cx-8,top+20)],hair)
		1:
			draw_circle(Vector2(cx,top+17),head_w+1,hair,true,-1,true)
			poly([Vector2(cx-head_w,top+23),Vector2(cx-6,top+15),Vector2(cx+head_w,top+23),Vector2(cx+head_w-2,60),Vector2(cx-head_w+2,60)],skin)
		2:
			poly([Vector2(cx-head_w,52),Vector2(cx-head_w,top+8),Vector2(cx-12,top),Vector2(cx+16,top+3),Vector2(cx+head_w,top+16),Vector2(cx+head_w,49),Vector2(cx+6,top+14),Vector2(cx-6,top+10)],hair)
		3:
			draw_arc(Vector2(cx,top+21),head_w-1,PI,TAU,24,hair,6,true)
	draw_line(Vector2(cx-15,61),Vector2(cx-6,60),hair,2.4,true)
	draw_line(Vector2(cx+6,60),Vector2(cx+15,61),hair,2.4,true)
	draw_circle(Vector2(cx-10,65),1.8,Color("202632"))
	draw_circle(Vector2(cx+10,65),1.8,Color("202632"))
	draw_polyline(PackedVector2Array([Vector2(cx,65),Vector2(cx-3,76),Vector2(cx+3,76)]),skin.darkened(.22),1.5,true)
	draw_line(Vector2(cx-7,84),Vector2(cx+7,84),skin.darkened(.38),1.6,true)
	if rng.randi_range(0,2) == 0:
		poly([Vector2(cx-19,81),Vector2(cx-10,88),Vector2(cx+10,88),Vector2(cx+19,81),Vector2(cx+13,95),Vector2(cx,99),Vector2(cx-13,95)],Color(hair,.8))
	draw_circle(Vector2(cx+25,132),6,Color(accent,.9))
	draw_line(Vector2(cx+22,132),Vector2(cx+28,132),base,1.5,true)
