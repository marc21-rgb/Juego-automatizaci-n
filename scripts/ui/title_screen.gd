class_name TitleScreen
extends Control
## Pantalla de título: el mundo se ve detrás, oscurecido y con la cámara a la deriva.
## «Continuar» (si hay partida), «Nueva partida» y «Créditos». La simulación está en pausa mientras se ve.

signal continue_pressed
signal new_pressed
signal credits_pressed

var view: WorldView
var shade: ColorRect
var box: VBoxContainer
var logo: TextureRect
var title_lbl: Label
var cont_btn: Button
var new_btn: Button
var confirm_new := false
var _cam0 := Vector2.ZERO
var _t := 0.0
var closing := false

func setup(v: WorldView, has_save: bool, save_text: String) -> void:
	view = v
	_cam0 = view.cam
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	shade = ColorRect.new()
	shade.color = Color(0.02, 0.035, 0.08, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	cc.add_child(box)
	logo = TextureRect.new()
	logo.texture = load("res://assets/icon/icon_fg_432.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(150, 150)
	box.add_child(logo)
	title_lbl = UiKit.title("LUMEN", 52, UiKit.NEON)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_color_override("font_shadow_color", Color(0.24, 0.88, 1.0, 0.35))
	title_lbl.add_theme_constant_override("shadow_offset_x", 0)
	title_lbl.add_theme_constant_override("shadow_offset_y", 0)
	title_lbl.add_theme_constant_override("shadow_outline_size", 14)
	box.add_child(title_lbl)
	var sub := UiKit.label("Ilumina el mundo con tu fábrica", 15, UiKit.DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 12)
	box.add_child(gap)
	if has_save:
		cont_btn = UiKit.button("Continuar", 240, UiKit.GOOD)
		cont_btn.pressed.connect(func() -> void: continue_pressed.emit())
		box.add_child(cont_btn)
		if save_text != "":
			var st := UiKit.label(save_text, 12, UiKit.DIM)
			st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			box.add_child(st)
	new_btn = UiKit.button("Nueva partida", 240, Color(0, 0, 0, 0) if has_save else UiKit.GOOD)
	new_btn.pressed.connect(func() -> void:
		if has_save and not confirm_new:
			confirm_new = true
			new_btn.text = "¿Seguro? Toca otra vez"
			return
		new_pressed.emit())
	box.add_child(new_btn)
	var cr := UiKit.button("Créditos", 240)
	cr.pressed.connect(func() -> void: credits_pressed.emit())
	box.add_child(cr)
	var ver := UiKit.label("versión %s" % str(ProjectSettings.get_setting("application/config/version", "")), 12, UiKit.DIM)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(ver)
	_fit()
	# entrada animada
	box.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(box, "modulate:a", 1.0, 0.6).set_delay(0.15)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and logo != null:
		_fit()

## En pantallas bajas (móvil en horizontal) se quita el logo y se encoge el título.
func _fit() -> void:
	var h := get_viewport_rect().size.y
	logo.visible = h >= 600.0
	title_lbl.add_theme_font_size_override("font_size", 52 if h >= 520.0 else 36)
	box.add_theme_constant_override("separation", 10 if h >= 520.0 else 5)

func _process(delta: float) -> void:
	_t += delta
	if view != null and not closing:
		view.cam = _cam0 + Vector2(sin(_t * 0.07) * 160.0, cos(_t * 0.05) * 90.0)
		view.apply_camera()
	if logo != null:
		var p := 1.0 + 0.04 * sin(_t * 2.0)
		logo.pivot_offset = logo.size * 0.5
		logo.scale = Vector2(p, p)

## Se va con un fundido y devuelve la cámara a su sitio.
func dismiss() -> void:
	if closing:
		return
	closing = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cam_now := view.cam
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.45)
	tw.parallel().tween_method(func(f: float) -> void:
		view.cam = cam_now.lerp(_cam0, f)
		view.apply_camera(), 0.0, 1.0, 0.45)
	tw.tween_callback(queue_free)
