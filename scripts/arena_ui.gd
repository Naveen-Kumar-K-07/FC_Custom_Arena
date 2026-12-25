extends RefCounted
const BG = Color("091321")
const PANEL = Color("142438")
const BORDER = Color("2a4156")
const INK = Color("eef4f9")
const MUTED = Color("a8bacb")
const CYAN = Color("54e1d4")
const GOLD = Color("f3c66c")
const BODY = preload("res://assets/fonts/Inter_400Regular.ttf")
const BOLD = preload("res://assets/fonts/Inter_700Bold.ttf")
const DISPLAY = preload("res://assets/fonts/BarlowCondensed_700Bold.ttf")

static func box(fill: Color, stroke: Color = Color.TRANSPARENT, radius: int = 9) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = stroke
	s.set_border_width_all(1 if stroke.a > 0 else 0)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s

static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = BODY
	t.default_font_size = 18
	t.set_font("font", "Button", BOLD)
	t.set_font("font", "OptionButton", BODY)
	t.set_color("font_color", "Label", INK)
	for kind in ["Button", "OptionButton"]:
		t.set_stylebox("normal", kind, box(PANEL, BORDER))
		t.set_stylebox("hover", kind, box(Color("233b50"), CYAN))
		t.set_stylebox("pressed", kind, box(Color("254b50"), CYAN))
		t.set_stylebox("disabled", kind, box(Color("102031"), BORDER))
		t.set_stylebox("focus", kind, box(Color.TRANSPARENT, CYAN))
		t.set_color("font_color", kind, INK)
		t.set_color("font_hover_color", kind, CYAN)
		t.set_color("font_pressed_color", kind, CYAN)
		t.set_color("font_disabled_color", kind, MUTED)
	t.set_stylebox("normal", "LineEdit", box(Color("0d1c2b"), BORDER))
	t.set_stylebox("focus", "LineEdit", box(Color("0d1c2b"), CYAN))
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("font_placeholder_color", "LineEdit", MUTED)
	t.set_stylebox("panel", "PopupMenu", box(PANEL, BORDER))
	t.set_stylebox("hover", "PopupMenu", box(Color("254b50")))
	t.set_color("font_color", "PopupMenu", INK)
	t.set_constant("v_separation", "PopupMenu", 8)
	t.set_constant("separation", "HBoxContainer", 10)
	t.set_constant("separation", "VBoxContainer", 8)
	return t

static func text(parent: Node, value: String, size_px: int = 18, tint: Color = INK, heavy: bool = false) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", tint)
	if heavy:
		l.add_theme_font_override("font", BOLD)
	parent.add_child(l)
	return l

static func title(parent: Node, value: String, size_px: int = 34, tint: Color = INK) -> Label:
	var l := text(parent, value, size_px, tint)
	l.add_theme_font_override("font", DISPLAY)
	return l

static func button(parent: Node, value: String, action: Callable, width_px: int = 0) -> Button:
	var b := Button.new()
	b.text = value
	b.custom_minimum_size = Vector2(width_px, 48)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

static func spacer(parent: Node) -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(c)
	return c
