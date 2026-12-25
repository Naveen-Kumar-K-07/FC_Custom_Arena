extends Control
## Native vector crest renderer. All geometry is original.
const UI = preload("res://scripts/arena_ui.gd")
const Rules = preload("res://scripts/club_rules.gd")
var badge: Dictionary = Rules.default_profile().badge
var abbreviation := "CAF"

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func set_design(design: Dictionary, short_name: String) -> void:
	badge = design.duplicate(true)
	abbreviation = short_name
	queue_redraw()

static func outline(shape: String) -> PackedVector2Array:
	match shape:
		"Round":
			var points := PackedVector2Array()
			for i in range(48):
				var angle := TAU * i / 48.0 - PI / 2.0
				points.append(Vector2(80,90) + Vector2(cos(angle)*73,sin(angle)*73))
			return points
		"Diamond":
			return PackedVector2Array([Vector2(80,7),Vector2(150,70),Vector2(150,110),Vector2(80,173),Vector2(10,110),Vector2(10,70)])
		"Hexagon":
			return PackedVector2Array([Vector2(80,6),Vector2(151,46),Vector2(151,134),Vector2(80,174),Vector2(9,134),Vector2(9,46)])
	return PackedVector2Array([Vector2(10,11),Vector2(150,11),Vector2(150,96),Vector2(138,133),Vector2(80,174),Vector2(22,133),Vector2(10,96)])

static func nested(poly: PackedVector2Array, amount: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point in poly:
		result.append(point.lerp(Vector2(80,90),amount))
	return result

static func center_text(canvas: CanvasItem, text: String, y: float, font_size: int, color: Color) -> void:
	var width := UI.DISPLAY.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	canvas.draw_string(UI.DISPLAY,Vector2(80-width*0.5,y),text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)

static func paint(canvas: CanvasItem, target: Rect2, design: Dictionary, short_name: String) -> void:
	var scale_factor := minf(target.size.x/160.0,target.size.y/180.0)
	if scale_factor <= 0.0 or not Rules.valid_badge(design):
		return
	var origin := target.position + (target.size - Vector2(160,180)*scale_factor)*0.5
	canvas.draw_set_transform(origin,0,Vector2(scale_factor,scale_factor))
	var primary := Color(design.primary)
	var secondary := Color(design.secondary)
	var trim := Color(design.trim)
	var border := outline(design.shape)
	var inner := nested(border,0.082)
	canvas.draw_colored_polygon(border,trim)
	canvas.draw_colored_polygon(inner,primary)
	# Diagonal secondary-color inset, clipped to the outer crest.
	var slice := PackedVector2Array([Vector2(0,126),Vector2(160,48),Vector2(160,96),Vector2(0,174)])
	for section in Geometry2D.intersect_polygons(inner,slice):
		if section.size() >= 3:
			canvas.draw_colored_polygon(section,secondary)
	var plate := PackedVector2Array([Vector2(42,50),Vector2(118,50),Vector2(118,108),Vector2(80,127),Vector2(42,108)])
	canvas.draw_colored_polygon(plate,primary)
	canvas.draw_polyline(PackedVector2Array([Vector2(42,50),Vector2(118,50),Vector2(118,108),Vector2(80,127),Vector2(42,108),Vector2(42,50)]),trim,2.0,true)
	match design.symbol:
		"Peak":
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(48,99),Vector2(68,67),Vector2(78,81),Vector2(88,60),Vector2(112,99)]),trim)
			canvas.draw_polyline(PackedVector2Array([Vector2(54,99),Vector2(68,80),Vector2(75,90),Vector2(88,73),Vector2(105,99)]),primary,2,true)
		"Bolt":
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(83,57),Vector2(55,91),Vector2(77,91),Vector2(71,116),Vector2(106,77),Vector2(84,77)]),trim)
		"Orbit":
			canvas.draw_arc(Vector2(80,85),25,0,TAU,48,trim,3.0,true)
			canvas.draw_line(Vector2(58,104),Vector2(103,65),trim,3,true)
			canvas.draw_circle(Vector2(80,85),8,trim)
			canvas.draw_circle(Vector2(103,65),4,trim)
		"Crown":
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(51,67),Vector2(66,78),Vector2(80,60),Vector2(94,78),Vector2(109,67),Vector2(103,97),Vector2(57,97)]),trim)
			canvas.draw_rect(Rect2(57,101,46,5),trim)
		"Monogram":
			center_text(canvas,short_name,99,26,trim)
	# Abbreviation remains readable even over arbitrary secondary colors.
	var band := PackedVector2Array([Vector2(46,129),Vector2(114,129),Vector2(106,148),Vector2(54,148)])
	canvas.draw_colored_polygon(band,primary)
	center_text(canvas,short_name,144,20,Rules.readable_on(primary))
	canvas.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func _draw() -> void:
	paint(self,Rect2(Vector2.ZERO,size),badge,abbreviation)
