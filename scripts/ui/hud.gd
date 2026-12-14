class_name Hud
extends Control
## Interfaz principal táctil: objetivo, energía, menú de construcción, herramientas y panel de máquina.
## Solo lee la simulación justo después de un tick (señal ticked), cuando el hilo de cálculo está parado.

signal request_menu
signal request_stock
signal request_book
signal request_jam_focus
signal request_upgrade

const CATS := [["extractor", "Extracción"], ["processor", "Máquinas"], ["generator", "Energía"], ["logistics", "Logística"], ["belt", "Cintas"]]
const TOOL_HELP := {
	WorldView.Tool.BUILD: "Toca el mapa para mover el fantasma. Gira y pulsa Colocar. Dos dedos: moverte y zoom.",
	WorldView.Tool.BELT: "Un dedo: traza la cinta (al soltar se coloca). Dos dedos: moverte y zoom.",
	WorldView.Tool.DEMOLISH: "Toca o arrastra sobre lo que quieras demoler (devuelve el 100 %). Dos dedos: moverte.",
	WorldView.Tool.COPY: "Arrastra para marcar la zona que quieres copiar. Dos dedos: moverte.",
	WorldView.Tool.PASTE: "Mueve el fantasma, gira y pulsa Colocar para pegar la copia.",
}

var sim: Sim
var runner: SimRunner
var view: WorldView
var audio: Audio
var settings: Dictionary = {}

var obj_panel: PanelContainer
var phase_label: Label
var goal_box: HBoxContainer
var obj_label: Label
var obj_bar: ProgressBar
var hint_label: Label
var power_label: Label
var top_right: HFlowContainer
var jam_btn: Button
var _last_jam_toast: int = -60000
var bottom_left: HFlowContainer
var build_btn: Button
var demo_btn: Button
var copy_btn: Button
var undo_btn: Button
var toolbar: PanelContainer
var tool_label: Label
var rot_btn: Button
var ok_btn: Button
var cancel_btn: Button
var build_menu: PanelContainer
var cat_row: HFlowContainer
var cards_box: HBoxContainer
var cur_cat: int = 0
var card_buttons: Dictionary = {}
var mach_panel: PanelContainer
var mach_box: VBoxContainer
var toast: Label
var saved_label: Label
var toast_t: float = 0.0
var banner: PanelContainer
var banner_title: Label
var banner_body: Label
var confetti: CPUParticles2D
var mid_row: HBoxContainer
var _since: float = 0.0
var _mach_sig: String = ""
var _last_jams: int = 0
var modal_open: bool = false
var speed_label: Label

func setup(p_sim: Sim, p_runner: SimRunner, p_view: WorldView, p_audio: Audio, p_settings: Dictionary) -> void:
	sim = p_sim
	runner = p_runner
	view = p_view
	audio = p_audio
	settings = p_settings
	theme = UiKit.make_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	view.ui_blocks = Callable(self, "blocks")
	view.message.connect(_on_message)
	view.selection_changed.connect(_on_selection)
	view.tool_changed.connect(_on_tool)
	view.sim_event.connect(_on_event)
	runner.ticked.connect(_on_ticked)
	refresh(true)

func rebind(p_sim: Sim) -> void:
	sim = p_sim
	_close_build_menu()
	_mach_sig = ""
	refresh(true)

# =====================================================================
# Construcción de la interfaz
# =====================================================================
func _build() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ins := _safe_insets()
	margin.add_theme_constant_override("margin_left", 6 + int(ins.x))
	margin.add_theme_constant_override("margin_top", 6 + int(ins.y))
	margin.add_theme_constant_override("margin_right", 6 + int(ins.z))
	margin.add_theme_constant_override("margin_bottom", 6 + int(ins.w))
	add_child(margin)
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 6)
	margin.add_child(vb)

	# --- fila superior
	var top := HFlowContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("h_separation", 6)
	top.add_theme_constant_override("v_separation", 6)
	vb.add_child(top)
	obj_panel = PanelContainer.new()
	obj_panel.custom_minimum_size.x = 330
	obj_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(obj_panel)
	var ov := VBoxContainer.new()
	ov.add_theme_constant_override("separation", 2)
	obj_panel.add_child(ov)
	var head := HBoxContainer.new()
	ov.add_child(head)
	phase_label = UiKit.title("", 13, UiKit.NEON)
	phase_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(phase_label)
	power_label = UiKit.label("", 13)
	head.add_child(power_label)
	goal_box = HBoxContainer.new()
	goal_box.add_theme_constant_override("separation", 10)
	ov.add_child(goal_box)
	obj_label = UiKit.wrap_label("", 15, UiKit.TEXT, 310)
	ov.add_child(obj_label)
	obj_bar = ProgressBar.new()
	obj_bar.custom_minimum_size = Vector2(0, 8)
	obj_bar.show_percentage = false
	ov.add_child(obj_bar)
	hint_label = UiKit.wrap_label("", 12, UiKit.WARN, 310)
	ov.add_child(hint_label)
	top_right = HFlowContainer.new()
	top_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_right.add_theme_constant_override("h_separation", 6)
	top_right.add_theme_constant_override("v_separation", 6)
	top_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_right.alignment = FlowContainer.ALIGNMENT_END
	top_right.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(top_right)
	var vista := UiKit.button("Vista")
	vista.pressed.connect(func() -> void:
		view.set_iso_mode(not view.iso)
		_click())
	top_right.add_child(vista)
	jam_btn = UiKit.button("Atascos")
	jam_btn.pressed.connect(func() -> void:
		_click()
		request_jam_focus.emit())
	top_right.add_child(jam_btn)
	var stock_btn := UiKit.button("Almacén")
	stock_btn.pressed.connect(func() -> void:
		_click()
		request_stock.emit())
	top_right.add_child(stock_btn)
	var book_btn := UiKit.button("Recetas")
	book_btn.pressed.connect(func() -> void:
		_click()
		request_book.emit())
	top_right.add_child(book_btn)
	var menu_btn := UiKit.button("Menú")
	menu_btn.pressed.connect(func() -> void:
		_click()
		request_menu.emit())
	top_right.add_child(menu_btn)

	# --- zona central (panel de máquina a la derecha)
	mid_row = HBoxContainer.new()
	mid_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(mid_row)
	mid_row.add_child(UiKit.spacer())
	mach_panel = PanelContainer.new()
	mach_panel.custom_minimum_size.x = 270
	mach_panel.visible = false
	mid_row.add_child(mach_panel)
	var msc := ScrollContainer.new()
	msc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	msc.custom_minimum_size = Vector2(250, 200)
	mach_panel.add_child(msc)
	mach_box = VBoxContainer.new()
	mach_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mach_box.add_theme_constant_override("separation", 4)
	msc.add_child(mach_box)

	# --- menú de construcción
	build_menu = PanelContainer.new()
	build_menu.visible = false
	vb.add_child(build_menu)
	var bmv := VBoxContainer.new()
	bmv.add_theme_constant_override("separation", 4)
	build_menu.add_child(bmv)
	cat_row = HFlowContainer.new()
	cat_row.add_theme_constant_override("h_separation", 4)
	cat_row.add_theme_constant_override("v_separation", 4)
	cat_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bmv.add_child(cat_row)
	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, 92)
	bmv.add_child(sc)
	cards_box = HBoxContainer.new()
	cards_box.add_theme_constant_override("separation", 6)
	sc.add_child(cards_box)

	# --- fila inferior
	var bottom := HFlowContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_theme_constant_override("h_separation", 6)
	bottom.add_theme_constant_override("v_separation", 6)
	vb.add_child(bottom)
	bottom_left = HFlowContainer.new()
	bottom_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_left.add_theme_constant_override("h_separation", 6)
	bottom_left.add_theme_constant_override("v_separation", 6)
	bottom_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(bottom_left)
	build_btn = UiKit.button("Construir", 110, UiKit.NEON)
	build_btn.pressed.connect(_toggle_build_menu)
	bottom_left.add_child(build_btn)
	demo_btn = UiKit.button("Demoler")
	demo_btn.pressed.connect(func() -> void:
		_click()
		_close_build_menu()
		view.set_tool(WorldView.Tool.DEMOLISH if view.tool != WorldView.Tool.DEMOLISH else WorldView.Tool.NONE))
	bottom_left.add_child(demo_btn)
	copy_btn = UiKit.button("Copiar")
	copy_btn.pressed.connect(func() -> void:
		_click()
		_close_build_menu()
		view.set_tool(WorldView.Tool.COPY if view.tool != WorldView.Tool.COPY else WorldView.Tool.NONE))
	bottom_left.add_child(copy_btn)
	undo_btn = UiKit.button("Deshacer")
	undo_btn.pressed.connect(func() -> void:
		audio.sfx("deshacer")
		view.undo()
		refresh(true))
	bottom_left.add_child(undo_btn)
	toolbar = PanelContainer.new()
	toolbar.visible = false
	bottom.add_child(toolbar)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 4)
	toolbar.add_child(tv)
	tool_label = UiKit.wrap_label("", 13, UiKit.TEXT, 330)
	tv.add_child(tool_label)
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 6)
	tv.add_child(th)
	rot_btn = UiKit.button("Girar")
	rot_btn.pressed.connect(func() -> void:
		_click()
		view.rotate_tool())
	th.add_child(rot_btn)
	ok_btn = UiKit.button("Colocar", 90, UiKit.GOOD)
	ok_btn.pressed.connect(func() -> void:
		view.confirm_tool()
		refresh(true))
	th.add_child(ok_btn)
	cancel_btn = UiKit.button("Cancelar", 90, UiKit.BAD)
	cancel_btn.pressed.connect(func() -> void:
		_click()
		view.cancel_tool())
	th.add_child(cancel_btn)

	# --- indicador de guardado automático
	saved_label = UiKit.label("Partida guardada", 13, UiKit.GOOD)
	saved_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	saved_label.add_theme_constant_override("outline_size", 5)
	saved_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	saved_label.visible = false
	add_child(saved_label)

	# --- aviso flotante, banner de fase y confeti
	toast = UiKit.label("", 16, Color.WHITE)
	toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast.position = Vector2(0, 118)
	toast.z_index = 5
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	toast.add_theme_constant_override("outline_size", 6)
	toast.modulate.a = 0.0
	add_child(toast)
	banner = PanelContainer.new()
	banner.visible = false
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 4)
	banner.add_child(bv)
	banner_title = UiKit.title("", 20, Color(1, 0.9, 0.4))
	banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bv.add_child(banner_title)
	banner_body = UiKit.wrap_label("", 15, UiKit.TEXT, 380)
	banner_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bv.add_child(banner_body)
	add_child(banner)
	confetti = CPUParticles2D.new()
	confetti.emitting = false
	confetti.one_shot = true
	confetti.amount = 140
	confetti.lifetime = 2.2
	confetti.explosiveness = 0.95
	confetti.direction = Vector2(0, 1)
	confetti.spread = 80.0
	confetti.initial_velocity_min = 120.0
	confetti.initial_velocity_max = 380.0
	confetti.gravity = Vector2(0, 260)
	confetti.scale_amount_min = 3.0
	confetti.scale_amount_max = 7.0
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.24, 0.88, 1.0), Color(1.0, 0.9, 0.3), Color(1.0, 0.4, 0.8), Color(0.4, 1.0, 0.6)])
	g.offsets = PackedFloat32Array([0.0, 0.33, 0.66, 1.0])
	confetti.color_initial_ramp = g
	add_child(confetti)
	move_child(confetti, 1)
	speed_label = UiKit.label("", 13, UiKit.WARN)
	speed_label.position = Vector2(8, 300)
	add_child(speed_label)

## Márgenes (izquierda, arriba, derecha, abajo) en unidades de interfaz para esquivar muescas y bordes redondeados.
func _safe_insets() -> Vector4:
	var f := maxf(get_window().content_scale_factor, 0.5)
	var sa := DisplayServer.get_display_safe_area()
	var ws := DisplayServer.window_get_size()
	if sa.size.x <= 0 or ws.x <= 0:
		return Vector4.ZERO
	var l := maxf(float(sa.position.x), 0.0) / f
	var t := maxf(float(sa.position.y), 0.0) / f
	var r := maxf(float(ws.x - (sa.position.x + sa.size.x)), 0.0) / f
	var b := maxf(float(ws.y - (sa.position.y + sa.size.y)), 0.0) / f
	return Vector4(minf(l, 80.0), minf(t, 40.0), minf(r, 80.0), minf(b, 40.0))

## Ajusta el ancho del cartel de objetivo: toda la fila en vertical, 330 en horizontal.
func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and obj_panel != null:
		var narrow := size.x < 520.0
		obj_panel.custom_minimum_size.x = size.x - 12.0 if narrow else 330.0
		obj_label.custom_minimum_size.x = obj_panel.custom_minimum_size.x - 20.0
		hint_label.custom_minimum_size.x = obj_panel.custom_minimum_size.x - 20.0
		tool_label.custom_minimum_size.x = clampf(size.x - 40.0, 120.0, 330.0)
		_apply_compact()

func _top_bottom_y() -> float:
	var y := 0.0
	for c in [obj_panel, top_right]:
		var ctl: Control = c
		y = maxf(y, ctl.global_position.y + ctl.size.y)
	return y + 8.0

func _click() -> void:
	pass  # el clic suena para todos los botones desde UiKit.on_press

# =====================================================================
# Bloqueo de entrada del mapa
# =====================================================================
func blocks(p: Vector2) -> bool:
	if modal_open:
		return true
	for c in [obj_panel, top_right, bottom_left, toolbar, build_menu, mach_panel]:
		var ctl: Control = c
		if ctl.visible and ctl.get_global_rect().has_point(p):
			return true
	return false

# =====================================================================
# Menú de construcción
# =====================================================================
func _toggle_build_menu() -> void:
	_click()
	if build_menu.visible:
		_close_build_menu()
		return
	view.cancel_tool()
	build_menu.visible = true
	_apply_compact()
	_fill_categories()
	_fill_cards()

func _close_build_menu() -> void:
	build_menu.visible = false
	_apply_compact()

## En pantallas bajas (móvil en horizontal) el cartel de objetivo se oculta mientras
## está abierto el menú de construcción para que todo quepa.
func _apply_compact() -> void:
	if obj_panel == null:
		return
	obj_panel.visible = not (build_menu.visible and size.y < 560.0)

func _fill_categories() -> void:
	UiKit.clear(cat_row)
	for i in range(CATS.size()):
		var b := UiKit.button(str(CATS[i][1]), 90, UiKit.NEON if i == cur_cat else Color(0, 0, 0, 0))
		var idx := i
		b.pressed.connect(func() -> void:
			cur_cat = idx
			_click()
			_fill_categories()
			_fill_cards())
		cat_row.add_child(b)
	cat_row.add_child(UiKit.spacer())
	var x := UiKit.button("Cerrar", 80)
	x.pressed.connect(func() -> void:
		_click()
		_close_build_menu())
	cat_row.add_child(x)

func _fill_cards() -> void:
	UiKit.clear(cards_box)
	card_buttons = {}
	var kind: String = str(CATS[cur_cat][0])
	for id in sim.db.building_ids:
		var bd: Dictionary = sim.db.buildings[id]
		if bd["kind"] != kind:
			continue
		var unlocked := sim.is_unlocked(id)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(150, 84)
		b.clip_text = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 13)
		card_buttons[id] = b
		_card_text(b, id, bd, unlocked)
		var bid: String = id
		b.pressed.connect(func() -> void:
			if not sim.is_unlocked(bid):
				_on_message("%s se desbloquea en la fase %d" % [sim.db.building_name(bid), int(sim.db.buildings[bid]["phase"]) + 1], "info")
				audio.sfx("error")
				return
			_click()
			_close_build_menu()
			view.select_build(bid))
		cards_box.add_child(b)

func _card_text(b: Button, id: String, bd: Dictionary, unlocked: bool) -> void:
	var cost := sim.db.cost_text(bd["cost"]) if not bd["cost"].is_empty() else "gratis"
	if id.begins_with("belt_"):
		cost = "%s por cada 2 casillas" % cost
	if unlocked:
		var can := sim.can_afford(bd["cost"])
		b.text = "%s\n%s" % [str(bd["name"]), cost]
		b.add_theme_color_override("font_color", UiKit.TEXT if can else UiKit.WARN)
		b.modulate = Color.WHITE
	else:
		b.text = "%s\nFase %d" % [str(bd["name"]), int(bd["phase"]) + 1]
		b.modulate = Color(0.55, 0.6, 0.7, 0.8)

func _refresh_cards() -> void:
	for id in card_buttons:
		var bd: Dictionary = sim.db.buildings[id]
		_card_text(card_buttons[id], id, bd, sim.is_unlocked(id))

# =====================================================================
# Herramientas
# =====================================================================
func _on_tool() -> void:
	var t: int = view.tool
	toolbar.visible = t != WorldView.Tool.NONE
	demo_btn.modulate = Color(1, 0.5, 0.5) if t == WorldView.Tool.DEMOLISH else Color.WHITE
	copy_btn.modulate = Color(0.6, 1, 0.7) if t == WorldView.Tool.COPY else Color.WHITE
	if t == WorldView.Tool.NONE:
		return
	var nm := ""
	if t == WorldView.Tool.BUILD or t == WorldView.Tool.BELT:
		nm = sim.db.building_name(view.tool_type) + ". "
	tool_label.text = nm + str(TOOL_HELP.get(t, ""))
	rot_btn.visible = t == WorldView.Tool.BUILD or t == WorldView.Tool.BELT or t == WorldView.Tool.PASTE
	ok_btn.visible = t == WorldView.Tool.BUILD or t == WorldView.Tool.PASTE
	cancel_btn.text = "Cancelar" if t != WorldView.Tool.BELT else "Terminar"

# =====================================================================
# Panel de máquina
# =====================================================================
func _on_selection() -> void:
	_mach_sig = ""
	_refresh_machine(true)

func _recipe_line(rid: String) -> String:
	var r: Dictionary = sim.db.recipes[rid]
	var ins := []
	for k in r["inputs"]:
		ins.append("%s %s" % [K.fmt_num(float(r["inputs"][k])), sim.db.item_name(k).to_lower()])
	var outs := []
	for k in r["outputs"]:
		outs.append("%s %s" % [K.fmt_num(float(r["outputs"][k])), sim.db.item_name(k).to_lower()])
	return "%s  →  %s por min" % [" + ".join(ins), " + ".join(outs)]

func _refresh_machine(force: bool = false) -> void:
	var b: Bld = sim.blds.get(view.selected_bld) if view.selected_bld >= 0 else null
	if b == null:
		mach_panel.visible = false
		return
	mach_panel.visible = true
	var bd: Dictionary = sim.db.buildings[b.type]
	var sig := "%d|%s|%d" % [b.id, b.recipe, sim.phase]
	if sig != _mach_sig or force:
		_mach_sig = sig
		UiKit.clear(mach_box)
		var head := HBoxContainer.new()
		mach_box.add_child(head)
		head.add_child(UiKit.label(str(bd["name"]), 17, UiKit.NEON))
		head.add_child(UiKit.spacer())
		var close := UiKit.button("X", 48)
		close.pressed.connect(func() -> void:
			view.selected_bld = -1
			view.selection_changed.emit())
		head.add_child(close)
		var st := UiKit.label("", 14)
		st.name = "st"
		mach_box.add_child(st)
		var eff := ProgressBar.new()
		eff.name = "eff"
		eff.custom_minimum_size = Vector2(0, 10)
		eff.show_percentage = false
		mach_box.add_child(eff)
		var info := UiKit.wrap_label("", 13, UiKit.DIM, 240)
		info.name = "info"
		mach_box.add_child(info)
		if str(bd["kind"]) == "processor" and b.type != "storage":
			mach_box.add_child(UiKit.label("Receta:", 13, UiKit.DIM))
			for rid in sim.db.recipes_for_machine(b.type, sim.phase):
				var rb := Button.new()
				rb.focus_mode = Control.FOCUS_NONE
				rb.custom_minimum_size = Vector2(0, 48)
				rb.add_theme_font_size_override("font_size", 12)
				rb.text = "%s\n%s" % [sim.db.item_name(str(sim.db.recipes[rid]["outputs"].keys()[0])), _recipe_line(rid)]
				if rid == b.recipe:
					rb.add_theme_stylebox_override("normal", UiKit.box(Color(0.1, 0.3, 0.4), UiKit.GOOD, 8, 2, 8))
				var rrid: String = rid
				rb.pressed.connect(func() -> void:
					runner.sync()
					if sim.set_recipe(b.id, rrid):
						audio.sfx("colocar")
					_mach_sig = ""
					_refresh_machine(true))
				mach_box.add_child(rb)
		if str(bd["kind"]) == "generator":
			var fb := UiKit.button("Añadir combustible", 0, UiKit.WARN)
			fb.pressed.connect(func() -> void:
				runner.sync()
				var n := sim.add_fuel(b.id)
				if n > 0:
					audio.sfx("colocar")
					_on_message("Añadidas %d unidades de combustible" % n, "ok")
				else:
					audio.sfx("error")
					_on_message("No hay combustible en el almacén o ya está lleno", "error"))
			mach_box.add_child(fb)
		if b.type != "base":
			var db_btn := UiKit.button("Demoler", 0, UiKit.BAD)
			db_btn.pressed.connect(func() -> void:
				runner.sync()
				sim.demolish_at(b.x, b.y)
				audio.sfx("demoler")
				view.selected_bld = -1
				view.selection_changed.emit()
				_on_message("Demolido (devuelve el 100 %)", "ok"))
			mach_box.add_child(db_btn)
	# partes vivas
	var stl: Label = mach_box.get_node_or_null("st")
	var effb: ProgressBar = mach_box.get_node_or_null("eff")
	var infl: Label = mach_box.get_node_or_null("info")
	if stl == null:
		return
	stl.text = K.status_text(b.status)
	stl.add_theme_color_override("font_color", UiKit.GOOD if b.status == K.ST_OK else (UiKit.TEXT if b.status == K.ST_IDLE else UiKit.WARN))
	effb.value = b.eff * 100.0
	var lines := []
	var kind := str(bd["kind"])
	if int(bd.get("power_use", 0)) > 0:
		lines.append("Consume %d MW" % int(bd["power_use"]))
	if kind == "generator":
		lines.append("Genera %d MW" % int(bd["power_gen"]))
		lines.append("Combustible: %s" % _buf_text(b.in_buf))
	elif kind == "extractor":
		lines.append("Extrae: %s a %d por min (según pureza y mejoras)" % [sim.db.item_name(b.item).to_lower() if b.item != "" else "nada", int(bd["rate"])])
		lines.append("En salida: %s" % _buf_text(b.out_buf))
	elif kind == "processor" and b.type == "storage":
		lines.append("Guardado: %s" % _buf_text(b.out_buf))
	elif kind == "processor":
		if b.recipe != "":
			var cyc := float(sim.db.recipes[b.recipe]["cycle"])
			lines.append("Ciclo %.1f s · avance %d %%" % [cyc, int(clampf(b.progress / cyc, 0.0, 1.0) * 100.0)])
		lines.append("Entrada: %s" % _buf_text(b.in_buf))
		lines.append("Salida: %s" % _buf_text(b.out_buf))
	elif b.type == "storage":
		lines.append("Guardado: %s" % _buf_text(b.out_buf))
	infl.text = "\n".join(lines)

func _buf_text(buf: Dictionary) -> String:
	var parts := []
	for k in buf:
		if int(buf[k]) > 0:
			parts.append("%d %s" % [int(buf[k]), sim.db.item_name(k).to_lower()])
	return ", ".join(parts) if parts.size() > 0 else "vacío"

# =====================================================================
# Refresco periódico
# =====================================================================
func _on_ticked() -> void:
	var _t0 := Time.get_ticks_usec()
	_since += 0.1
	if _since >= 0.25:
		_since = 0.0
		refresh(false)
	Prof.add("interfaz", _t0)

func refresh(_force: bool) -> void:
	if sim == null:
		return
	# fase y metas
	var g := sim.goal()
	var pname := "Fase %d" % (sim.phase + 1)
	if not g.is_empty():
		pname = "%s · entrega a la Base" % str(g.get("nombre", pname))
	phase_label.text = pname.to_upper() if sim.won == false else "¡COMPLETADO!"
	if goal_box.get_child_count() != sim.goal_progress().size():
		UiKit.clear(goal_box)
		for i in range(sim.goal_progress().size()):
			var l := UiKit.label("", 12)
			goal_box.add_child(l)
	var gp := sim.goal_progress()
	for i in range(gp.size()):
		var l: Label = goal_box.get_child(i)
		var done: bool = int(gp[i]["have"]) >= int(gp[i]["need"])
		l.text = "%s %d/%d" % [sim.db.item_name(str(gp[i]["item"])), int(gp[i]["have"]), int(gp[i]["need"])]
		l.add_theme_color_override("font_color", UiKit.GOOD if done else UiKit.TEXT)
	# objetivo corto
	var o := sim.current_objective()
	if o.is_empty():
		obj_label.text = "Entrega lo que pide la Base para pasar de fase."
		obj_bar.value = 0
		hint_label.text = ""
	else:
		var v := sim.objective_value(o)
		var tgt := sim.objective_target(o)
		obj_label.text = "%s  (%s/%s)" % [str(o["text"]), K.fmt_num(minf(v, tgt)), K.fmt_num(tgt)]
		obj_bar.max_value = maxf(tgt, 1.0)
		obj_bar.value = clampf(v, 0.0, tgt)
		var prob := sim.objective_problem()
		if prob != "":
			hint_label.text = "¡Ojo! " + prob
			hint_label.add_theme_color_override("font_color", UiKit.BAD)
		else:
			hint_label.text = str(o.get("hint", "")) if bool(settings.get("hints", true)) else ""
			hint_label.add_theme_color_override("font_color", UiKit.WARN)
	hint_label.visible = hint_label.text != ""
	# energía
	var ratio := sim.power_ratio
	power_label.text = "Energía %s/%s MW" % [K.fmt_num(minf(sim.power_supply, sim.power_demand)), K.fmt_num(sim.power_demand)] if sim.power_demand > 0.0 else "Energía %s MW" % K.fmt_num(sim.power_supply)
	power_label.add_theme_color_override("font_color", UiKit.GOOD if (ratio >= 0.999 or sim.power_demand <= 0.0) else UiKit.BAD)
	# atascos
	var jams := view.alerts.size()
	jam_btn.text = "Atascos (%d)" % jams if jams > 0 else "Atascos"
	jam_btn.modulate = Color(1, 0.45, 0.45) if jams > 0 else Color.WHITE
	if jams > _last_jams:
		audio.sfx("alerta")
		var now := Time.get_ticks_msec()
		if now - _last_jam_toast > 30000:
			_last_jam_toast = now
			var a: Dictionary = view.alerts[view.alerts.size() - 1]
			_on_message("Tu %s se ha parado: %s. Toca «Atascos» para ir a verla." % [sim.db.building_name(str(a["type"])), K.status_text(int(a["status"])).to_lower()], "warn")
	_last_jams = jams
	undo_btn.disabled = not sim.can_undo()
	if build_menu.visible:
		_refresh_cards()
	_refresh_machine(false)
	if sim.awaiting_choice and not modal_open:
		request_upgrade.emit()
	speed_label.text = "Velocidad x%d" % int(runner.speed) if runner.speed > 1.01 else ""
	audio.set_phase(sim.phase)

# =====================================================================
# Avisos y eventos
# =====================================================================
## Aviso discreto tras el guardado automático (no sale si hay otro aviso).
func show_saved() -> void:
	if toast_t > 0.0 or saved_label == null:
		return
	saved_label.reset_size()
	saved_label.position = Vector2(12.0, _top_bottom_y())
	saved_label.visible = true
	saved_label.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.5)
	tw.tween_property(saved_label, "modulate:a", 0.0, 0.6)
	tw.tween_callback(func() -> void: saved_label.visible = false)

func _on_message(text: String, kind: String) -> void:
	toast.text = text
	var col := Color.WHITE
	match kind:
		"error": col = Color(1.0, 0.55, 0.55)
		"warn": col = Color(1.0, 0.75, 0.4)
		"ok": col = Color(0.6, 1.0, 0.75)
		"info": col = Color(0.8, 0.95, 1.0)
	toast.add_theme_color_override("font_color", col)
	var tw_ := minf(size.x - 24.0, 440.0)
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast.custom_minimum_size.x = tw_
	toast.size = Vector2(tw_, 0)
	toast.position = Vector2((size.x - tw_) * 0.5, _top_bottom_y())
	toast.modulate.a = 1.0
	toast_t = 3.0
	if kind == "error":
		audio.sfx("error")

func _on_event(e: Dictionary) -> void:
	match str(e["t"]):
		"built":
			audio.sfx("colocar")
		"belts":
			audio.sfx("cinta", 1.0, 0.7)
		"demolished":
			audio.sfx("demoler", 1.0, 0.6)
		"gather":
			audio.sfx("recoger", 1.0, 0.5)
		"deliver":
			audio.sfx("entrega", 1.0 + randf() * 0.2, 0.35)
		"crafted":
			audio.sfx("recoger", 1.4, 0.6)
			_on_message("Fabricado: %s" % sim.db.item_name(str(sim.db.recipes[str(e["recipe"])]["outputs"].keys()[0])), "ok")
		"objective":
			audio.sfx("objetivo")
			var rewards := []
			for k in e["reward"]:
				rewards.append("%d %s" % [int(e["reward"][k]), sim.db.item_name(k).to_lower()])
			_on_message("Objetivo cumplido: %s. Premio: %s" % [str(e["text"]), ", ".join(rewards)], "ok")
		"phase_unlocked":
			_celebrate(e)
		"victory":
			audio.sfx("victoria")
	refresh(true)

func _celebrate(e: Dictionary) -> void:
	audio.sfx("fase")
	var body := []
	if e["buildings"].size() > 0:
		var names := []
		for id in e["buildings"]:
			names.append(sim.db.building_name(str(id)))
		body.append("Nuevos edificios: " + ", ".join(names))
	if e["recipes"].size() > 0:
		var rn := []
		for rid in e["recipes"]:
			var rr: Dictionary = sim.db.recipes.get(str(rid), {})
			if rr.is_empty() or rr.get("outputs", {}).is_empty():
				continue
			rn.append(sim.db.item_name(str(rr["outputs"].keys()[0])))
		body.append("Nuevas recetas: " + ", ".join(rn))
	banner_body.custom_minimum_size.x = clampf(size.x - 70.0, 120.0, 380.0)
	# el título en una línea: se reduce la letra si no cabe
	var tw_max := banner_body.custom_minimum_size.x
	var tfs := 20
	var ttxt := "¡Fase %d desbloqueada!" % (int(e["phase"]) + 1)
	while tfs > 11 and UiKit.title_font().get_string_size(ttxt, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x > tw_max:
		tfs -= 1
	banner_title.add_theme_font_size_override("font_size", tfs)
	banner_title.text = "¡Fase %d desbloqueada!" % (int(e["phase"]) + 1)
	banner_body.text = "\n".join(body) if body.size() > 0 else "Sigue ampliando la fábrica."
	banner.visible = true
	banner.modulate.a = 0.0
	banner.reset_size()
	await get_tree().process_frame
	banner.reset_size()
	banner.position = Vector2((size.x - banner.size.x) * 0.5, size.y * 0.25)
	banner.scale = Vector2(0.7, 0.7)
	banner.pivot_offset = banner.size * 0.5
	var tw := create_tween()
	tw.tween_property(banner, "modulate:a", 1.0, 0.25)
	tw.parallel().tween_property(banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(3.5)
	tw.tween_property(banner, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func() -> void: banner.visible = false)
	confetti.position = Vector2(size.x * 0.5, size.y * 0.12)
	confetti.restart()
	confetti.emitting = true

func _process(delta: float) -> void:
	if toast_t > 0.0:
		toast_t -= delta
		if toast_t < 0.6:
			toast.modulate.a = maxf(toast_t / 0.6, 0.0)
	# fase del botón de atascos
	if view != null and view.alerts.size() > 0:
		jam_btn.modulate = Color(1, 0.4 + 0.3 * sin(Time.get_ticks_msec() * 0.008), 0.4)

## Siguiente atasco: centra la cámara y selecciona la máquina.
func focus_next_jam() -> void:
	if view.alerts.is_empty():
		_on_message("No hay atascos ahora mismo", "info")
		return
	var i := int(Time.get_ticks_msec() / 1000) % view.alerts.size()
	var a: Dictionary = view.alerts[i]
	view.focus_tile(Vector2i(int(a["x"]), int(a["y"])), true)
	view.selected_bld = int(a["id"])
	view.selection_changed.emit()
	_on_message("%s: %s" % [sim.db.building_name(str(a["type"])), K.status_text(int(a["status"]))], "info")
