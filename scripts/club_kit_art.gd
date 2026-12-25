extends Control
## Original front-view shirt, shorts and socks artwork, using the same pattern image
## as the optional 3D material API.
const Rules = preload("res://scripts/club_rules.gd")
const UI = preload("res://scripts/arena_ui.gd")
const Badge = preload("res://scripts/club_badge_art.gd")
var kit: Dictionary = Rules.default_profile().kits.home
var badge: Dictionary = Rules.default_profile().badge
var abbreviation := "CAF"
var pattern_texture: ImageTexture

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	rebuild_texture()

func set_design(next_kit: Dictionary, next_badge: Dictionary, short_name: String) -> void:
	var needs_texture := pattern_texture == null or next_kit != kit
	kit = next_kit.duplicate(true)
	badge = next_badge.duplicate(true)
	abbreviation = short_name
	if needs_texture:
		rebuild_texture()
	queue_redraw()

func rebuild_texture() -> void:
	if Rules.valid_kit(kit):
		pattern_texture = ImageTexture.create_from_image(Rules.make_shirt_image(kit,96))

func poly(points: Array, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points),color)

func _draw() -> void:
	if size.x <= 0 or size.y <= 0 or not Rules.valid_kit(kit) or pattern_texture == null:
		return
	var scale_factor := minf(size.x/220.0,size.y/326.0)
	var origin := (size - Vector2(220,326)*scale_factor)*0.5
	draw_set_transform(origin,0,Vector2(scale_factor,scale_factor))
	var shirt := Color(kit.shirt)
	var accent := Color(kit.accent)
	var trim := Color(kit.trim)
	var shorts := Color(kit.shorts)
	var socks := Color(kit.socks)
	var seam := shirt.darkened(0.24)
	# Short sleeves and body. The torso UV coordinates are generated from the
	# same pattern image returned to future UV-mapped 3D materials.
	poly([Vector2(61,24),Vector2(26,44),Vector2(9,91),Vector2(42,105),Vector2(59,79),Vector2(70,54)],shirt)
	poly([Vector2(159,24),Vector2(194,44),Vector2(211,91),Vector2(178,105),Vector2(161,79),Vector2(150,54)],shirt)
	poly([Vector2(9,91),Vector2(42,105),Vector2(46,99),Vector2(12,84)],trim)
	poly([Vector2(211,91),Vector2(178,105),Vector2(174,99),Vector2(208,84)],trim)
	var torso := PackedVector2Array([Vector2(61,24),Vector2(89,13),Vector2(110,29),Vector2(131,13),Vector2(159,24),Vector2(166,83),Vector2(161,178),Vector2(59,178),Vector2(54,83)])
	var uv := PackedVector2Array()
	for point in torso:
		uv.append(Vector2((point.x-54)/112.0,(point.y-13)/165.0))
	draw_polygon(torso,PackedColorArray([Color.WHITE]),uv,pattern_texture)
	draw_polyline(PackedVector2Array([Vector2(61,24),Vector2(54,83),Vector2(59,178),Vector2(161,178),Vector2(166,83),Vector2(159,24)]),seam,1.5,true)
	draw_polyline(PackedVector2Array([Vector2(88,14),Vector2(110,31),Vector2(132,14)]),trim,6.5,true)
	draw_line(Vector2(61,175),Vector2(159,175),trim,2,true)
	# Original mark opposite the customized club badge, no sponsor or brand marks.
	draw_polyline(PackedVector2Array([Vector2(74,45),Vector2(80,38),Vector2(86,45),Vector2(80,52),Vector2(74,45)]),trim,2.4,true)
	var number_color := Rules.readable_on(shirt)
	var number := "10"
	var width := UI.DISPLAY.get_string_size(number,HORIZONTAL_ALIGNMENT_LEFT,-1,40).x
	# Backplate keeps the number visible on mixed-color shirt patterns.
	draw_rect(Rect2(86,92,48,48),Color(shirt,0.92))
	draw_string(UI.DISPLAY,Vector2(110-width/2.0,129),number,HORIZONTAL_ALIGNMENT_LEFT,-1,40,number_color)
	# Shorts with center seam, side accents and a thin waistband.
	poly([Vector2(60,187),Vector2(160,187),Vector2(169,245),Vector2(119,250),Vector2(110,216),Vector2(101,250),Vector2(51,245)],shorts)
	draw_rect(Rect2(60,187,100,5),trim)
	draw_polyline(PackedVector2Array([Vector2(60,195),Vector2(54,242)]),accent,5,true)
	draw_polyline(PackedVector2Array([Vector2(160,195),Vector2(166,242)]),accent,5,true)
	draw_line(Vector2(110,192),Vector2(110,216),shorts.darkened(0.25),1.5)
	# Pair of long football socks with matching cuffs.
	for x in [70.0,126.0]:
		poly([Vector2(x,259),Vector2(x+24,259),Vector2(x+21,308),Vector2(x+34,316),Vector2(x+34,324),Vector2(x,324)],socks)
		draw_rect(Rect2(x,260,24,6),trim)
		draw_rect(Rect2(x,269,23,4),accent)
		draw_line(Vector2(x+3,308),Vector2(x+23,309),socks.darkened(0.22),1.5)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	Badge.paint(self,Rect2(origin+Vector2(128,36)*scale_factor,Vector2(24,27)*scale_factor),badge,abbreviation)
