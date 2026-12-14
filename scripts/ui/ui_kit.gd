class_name UiKit
extends RefCounted
## Estilo común de la interfaz (neón oscuro). Todo se construye en código; los botones miden al menos 48 dp.

const BG := Color(0.03, 0.055, 0.11, 0.985)
const BG_SOLID := Color(0.03, 0.055, 0.11, 1.0)
const NEON := Color(0.24, 0.88, 1.0)
const GOOD := Color(0.35, 1.0, 0.62)
const BAD := Color(1.0, 0.34, 0.4)
const WARN := Color(1.0, 0.82, 0.3)
const TEXT := Color(0.9, 0.96, 1.0)
const DIM := Color(0.6, 0.72, 0.82)
const MIN_BTN := 48.0

static func box(bg: Color, border: Color, radius: int = 8, bw: int = 1, pad: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad * 0.6
	sb.content_margin_bottom = pad * 0.6
	return sb

static func make_theme() -> Theme:
	var th := Theme.new()
	th.default_font_size = 15
	th.set_stylebox("normal", "Button", box(Color(0.06, 0.12, 0.2, 0.95), Color(NEON.r, NEON.g, NEON.b, 0.55), 8, 1, 10))
	th.set_stylebox("hover", "Button", box(Color(0.08, 0.17, 0.27, 0.95), NEON, 8, 1, 10))
	th.set_stylebox("pressed", "Button", box(Color(0.1, 0.3, 0.4, 1.0), NEON, 8, 2, 10))
	th.set_stylebox("disabled", "Button", box(Color(0.05, 0.07, 0.1, 0.97), Color(0.3, 0.35, 0.4, 0.5), 8, 1, 10))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_color("font_color", "Button", TEXT)
	th.set_color("font_hover_color", "Button", Color.WHITE)
	th.set_color("font_pressed_color", "Button", Color.WHITE)
	th.set_color("font_disabled_color", "Button", Color(0.5, 0.55, 0.6))
	th.set_stylebox("panel", "PanelContainer", box(BG, Color(NEON.r, NEON.g, NEON.b, 0.4), 10, 1, 8))
	th.set_color("font_color", "Label", TEXT)
	var sl := box(Color(0.1, 0.18, 0.28), Color(0, 0, 0, 0), 4, 0, 2)
	th.set_stylebox("slider", "HSlider", sl)
	th.set_stylebox("grabber_area", "HSlider", box(NEON, Color(0, 0, 0, 0), 4, 0, 2))
	th.set_stylebox("grabber_area_highlight", "HSlider", box(NEON, Color(0, 0, 0, 0), 4, 0, 2))
	th.set_stylebox("background", "ProgressBar", box(Color(0.08, 0.13, 0.2), Color(0, 0, 0, 0), 4, 0, 0))
	th.set_stylebox("fill", "ProgressBar", box(NEON, Color(0, 0, 0, 0), 4, 0, 0))
	return th

static func label(text: String, size: int = 15, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## Letra de títulos (Kenney Future, CC0). Se carga una vez.
static var _title_font: Font = null

static func title_font() -> Font:
	if _title_font == null:
		_title_font = load("res://assets/fonts/kenney_future.ttf")
	return _title_font

## Etiqueta con la letra de títulos.
static func title(text: String, size: int = 20, color: Color = NEON) -> Label:
	var l := label(text, size, color)
	l.add_theme_font_override("font", title_font())
	return l

static func wrap_label(text: String, size: int = 14, color: Color = DIM, width: float = 0.0) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if width > 0.0:
		l.custom_minimum_size.x = width
	return l

## Se llama al pulsar cualquier botón (sonido y vibración; lo pone main.gd).
static var on_press := Callable()

static func button(text: String, min_w: float = 0.0, accent: Color = Color(0, 0, 0, 0)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(maxf(min_w, MIN_BTN), MIN_BTN)
	b.focus_mode = Control.FOCUS_NONE
	b.button_down.connect(func() -> void:
		if b.disabled:
			return
		b.pivot_offset = b.size * 0.5
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2(0.94, 0.94), 0.05)
		tw.tween_property(b, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if on_press.is_valid():
			on_press.call())
	if accent.a > 0.0:
		b.add_theme_stylebox_override("normal", box(Color(accent.r * 0.25, accent.g * 0.25, accent.b * 0.25, 0.95), accent, 8, 2, 10))
		b.add_theme_stylebox_override("hover", box(Color(accent.r * 0.35, accent.g * 0.35, accent.b * 0.35, 0.95), accent, 8, 2, 10))
		b.add_theme_stylebox_override("pressed", box(Color(accent.r * 0.5, accent.g * 0.5, accent.b * 0.5, 1.0), accent, 8, 2, 10))
	return b

static func ignore(c: Control) -> Control:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

static func spacer(expand_h: bool = true, expand_v: bool = false) -> Control:
	var s := Control.new()
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if expand_h:
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if expand_v:
		s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return s

static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()

static func swatch(color: Color, size: float = 14.0) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = Vector2(size, size)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
