extends Control
## Pantalla de arranque del paso 0: demuestra que el APK se instala y arranca.

const CELL := 48.0
const GRID_COLOR := Color(0.24, 0.88, 1.0, 0.06)
const NEON := Color(0.24, 0.88, 1.0, 1.0)

func _ready() -> void:
	resized.connect(queue_redraw)
	var label := Label.new()
	label.text = "LUMEN\nPaso 0 · el APK funciona\nv%s" % ProjectSettings.get_setting("application/config/version")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.add_theme_font_size_override("font_size", 40)
	label.add_theme_color_override("font_color", NEON)
	add_child(label)

func _draw() -> void:
	var s := size
	var x := 0.0
	while x <= s.x:
		draw_line(Vector2(x, 0), Vector2(x, s.y), GRID_COLOR)
		x += CELL
	var y := 0.0
	while y <= s.y:
		draw_line(Vector2(0, y), Vector2(s.x, y), GRID_COLOR)
		y += CELL
