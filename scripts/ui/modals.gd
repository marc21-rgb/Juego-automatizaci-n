class_name Modals
extends Control
## Ventanas a pantalla completa: almacén y fabricación manual, libro de recetas, mejoras, menú, resumen y depuración.

signal save_slot(slot: int)
signal load_slot(slot: int)
signal new_game
signal settings_changed
signal closed

var sim: Sim
var runner: SimRunner
var view: WorldView
var audio: Audio
var hud: Hud
var settings: Dictionary = {}
var debug_enabled: bool = false

var dim: ColorRect
var win: PanelContainer
var title_label: Label
var content: VBoxContainer
var foot: HBoxContainer
var scroll: ScrollContainer
var kind: String = ""
var book_item: String = ""
var book_rate: float = 30.0
var _refresh_t: float = 0.0
var _was_paused: bool = false

func setup(p_sim: Sim, p_runner: SimRunner, p_view: WorldView, p_audio: Audio, p_hud: Hud, p_settings: Dictionary, p_debug: bool) -> void:
	sim = p_sim
	runner = p_runner
	view = p_view
	audio = p_audio
	hud = p_hud
	settings = p_settings
	debug_enabled = p_debug
	theme = UiKit.make_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	dim = ColorRect.new()
	dim.color = Color(0, 0.02, 0.05, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	win = PanelContainer.new()
	cc.add_child(win)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	win.add_child(v)
	title_label = UiKit.title("", 18, UiKit.NEON)
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(title_label)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 6)
	scroll.add_child(content)
	foot = HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	v.add_child(foot)

func rebind(p_sim: Sim) -> void:
	sim = p_sim

func _open(title: String, k: String, pause: bool = false) -> void:
	kind = k
	title_label.text = title
	UiKit.clear(content)
	UiKit.clear(foot)
	var vs := get_viewport_rect().size
	var w := minf(vs.x - 24.0, 640.0)
	var h := vs.y - 24.0
	scroll.custom_minimum_size = Vector2(w - 24.0, maxf(h - 120.0, 120.0))
	win.custom_minimum_size = Vector2(w, 0)
	if not visible:
		_was_paused = runner.paused
	if pause:
		runner.paused = true
	visible = true
	hud.modal_open = true
	win.modulate.a = 0.0
	win.scale = Vector2(0.96, 0.96)
	var tw := create_tween()
	tw.tween_property(win, "modulate:a", 1.0, 0.15)
	tw.parallel().tween_property(win, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_center_pivot.call_deferred()

func _center_pivot() -> void:
	win.pivot_offset = win.size * 0.5

func close() -> void:
	visible = false
	hud.modal_open = false
	kind = ""
	runner.paused = _was_paused
	closed.emit()

func _close_btn(text: String = "Cerrar") -> void:
	var b := UiKit.button(text, 120)
	b.pressed.connect(func() -> void:
		close())
	foot.add_child(b)

func _section(text: String) -> void:
	var l := UiKit.wrap_label(text, 14, UiKit.NEON, 120.0)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(l)

# =====================================================================
# Almacén y fabricación manual
# =====================================================================
func open_stock() -> void:
	_open("Almacén de la Base", "stock")
	_fill_stock()
	_close_btn()

func _fill_stock() -> void:
	UiKit.clear(content)
	_section("Existencias (se usan para construir)")
	var grid := GridContainer.new()
	grid.columns = clampi(int((minf(get_viewport_rect().size.x - 24.0, 640.0) - 40.0) / 130.0), 1, 3)
	grid.add_theme_constant_override("h_separation", 14)
	content.add_child(grid)
	var any := false
	for id in sim.db.item_ids:
		var n := int(sim.stock.get(id, 0))
		if n <= 0:
			continue
		any = true
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 5)
		row.add_child(UiKit.swatch(sim.db.item_color(id)))
		row.add_child(UiKit.label("%s: %d" % [sim.db.item_name(id), n], 13))
		grid.add_child(row)
	if not any:
		content.add_child(UiKit.label("Vacío. Recoge a mano o entrega material por cinta.", 13, UiKit.DIM))
	_section("Recoger a mano (10 por minuto, sin máquinas)")
	var gcol := GridContainer.new()
	gcol.columns = clampi(int((minf(get_viewport_rect().size.x - 24.0, 640.0) - 40.0) / 110.0), 1, 3)
	content.add_child(gcol)
	for res in sim.db.start["manual"]["gatherable"]:
		var btn := UiKit.button(sim.db.item_name(str(res)), 0, UiKit.GOOD if sim.gather_item == res else Color(0, 0, 0, 0))
		var r: String = str(res)
		btn.pressed.connect(func() -> void:
			runner.sync()
			sim.set_gather("" if sim.gather_item == r else r)
			_fill_stock())
		gcol.add_child(btn)
	content.add_child(UiKit.wrap_label("Toca un árbol o un yacimiento en el mapa para recoger de ahí; aquí lo eliges sin moverte.", 12))
	_section("Fabricar a mano (muy lento: mejor construye máquinas)")
	if sim.craft_recipe != "" and sim.craft_left > 0:
		content.add_child(UiKit.label("Fabricando: %s (quedan %d)" % [_recipe_name(sim.craft_recipe), sim.craft_left], 13, UiKit.WARN))
		var cb := UiKit.button("Cancelar fabricación", 0, UiKit.BAD)
		cb.pressed.connect(func() -> void:
			runner.sync()
			sim.cancel_craft()
			_fill_stock())
		content.add_child(cb)
	for m in sim.db.start["manual"]["craft_machines"]:
		for rid in sim.db.recipes_for_machine(str(m), sim.phase):
			var rd: Dictionary = sim.db.recipes[rid]
			var row2 := HBoxContainer.new()
			row2.add_theme_constant_override("separation", 6)
			var info := UiKit.wrap_label("%s\n%s → %s" % [_recipe_name(rid), sim.db.cost_text(rd["batch_in"]), sim.db.cost_text(rd["batch_out"])], 12, UiKit.TEXT, 120)
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row2.add_child(info)
			var can := sim.can_afford(rd["batch_in"])
			var b1 := UiKit.button("Fabricar", 90)
			b1.disabled = not can
			var rr: String = str(rid)
			b1.pressed.connect(func() -> void:
				runner.sync()
				var res2 := sim.start_craft(rr, 1)
				if not res2["ok"]:
					hud._on_message(str(res2["msg"]), "error")
				_fill_stock())
			row2.add_child(b1)
			content.add_child(row2)

func _recipe_name(rid: String) -> String:
	var outs: Dictionary = sim.db.recipes[rid]["outputs"]
	return sim.db.item_name(str(outs.keys()[0]))

func _process(delta: float) -> void:
	if not visible:
		return
	_refresh_t += delta
	if _refresh_t > 3.0 and kind == "stock" and not runner.busy():
		_refresh_t = 0.0
		var keep := scroll.scroll_vertical
		_fill_stock()
		scroll.set_deferred("scroll_vertical", keep)

# =====================================================================
# Libro de recetas con calculadora de proporciones
# =====================================================================
func open_book() -> void:
	_open("Libro de recetas", "book")
	if book_item == "":
		book_item = "plate"
	_fill_book()
	_close_btn()

func _book_items() -> Array:
	var r := []
	for id in sim.db.item_ids:
		if sim.db.recipe_of_item(id) != "" and int(sim.db.recipes[sim.db.recipe_of_item(id)]["phase"]) <= sim.phase:
			r.append(id)
	return r

func _fill_book() -> void:
	UiKit.clear(content)
	_section("Elige un objeto")
	var fl := HFlowContainer.new()
	fl.add_theme_constant_override("h_separation", 4)
	fl.add_theme_constant_override("v_separation", 4)
	content.add_child(fl)
	for id in _book_items():
		var b := UiKit.button(sim.db.item_name(id), 0, UiKit.NEON if id == book_item else Color(0, 0, 0, 0))
		b.custom_minimum_size.y = 40
		var iid: String = id
		b.pressed.connect(func() -> void:
			book_item = iid
			_fill_book())
		fl.add_child(b)
	if book_item == "" or not sim.db.items.has(book_item):
		return
	var rid := sim.db.recipe_of_item(book_item)
	if rid == "":
		return
	var rd: Dictionary = sim.db.recipes[rid]
	_section("Receta de %s" % sim.db.item_name(book_item))
	content.add_child(UiKit.wrap_label("Se hace en: %s\n%s" % [sim.db.building_name(str(rd["machine"])), _line(rd)], 14, UiKit.TEXT))
	var rate_row := HBoxContainer.new()
	rate_row.add_theme_constant_override("separation", 6)
	content.add_child(rate_row)
	rate_row.add_child(UiKit.label("Quiero producir:", 14))
	var minus := UiKit.button("-", 48)
	minus.pressed.connect(func() -> void:
		book_rate = maxf(5.0, book_rate - (15.0 if book_rate > 30.0 else 5.0))
		_fill_book())
	rate_row.add_child(minus)
	rate_row.add_child(UiKit.label("%s por min" % K.fmt_num(book_rate), 15, UiKit.GOOD))
	var plus := UiKit.button("+", 48)
	plus.pressed.connect(func() -> void:
		book_rate += 15.0 if book_rate >= 30.0 else 5.0
		_fill_book())
	rate_row.add_child(plus)
	var lines := []
	var machines := {}
	var raw := {}
	_expand(book_item, book_rate, 0, lines, machines, raw)
	_section("Cadena completa a máquina al 100 %")
	for l in lines:
		content.add_child(UiKit.label(str(l), 13, UiKit.TEXT))
	var sum := []
	for m in machines:
		sum.append("%s x%d" % [sim.db.building_name(str(m)), int(ceilf(float(machines[m]) - 0.001))])
	_section("Necesitas (redondeando hacia arriba)")
	content.add_child(UiKit.wrap_label(", ".join(sum) if sum.size() > 0 else "Nada", 14, UiKit.GOOD))
	var rw := []
	for k in raw:
		rw.append("%s %s/min" % [K.fmt_num(float(raw[k])), sim.db.item_name(str(k)).to_lower()])
	content.add_child(UiKit.wrap_label("Recursos en bruto: " + ", ".join(rw), 13, UiKit.DIM))
	content.add_child(UiKit.wrap_label("Una cinta Mk1 mueve 60 por min, Mk2 120 y Mk3 270.", 12, UiKit.DIM))

func _line(rd: Dictionary) -> String:
	var ins := []
	for k in rd["inputs"]:
		ins.append("%s %s" % [K.fmt_num(float(rd["inputs"][k])), sim.db.item_name(k).to_lower()])
	var outs := []
	for k in rd["outputs"]:
		outs.append("%s %s" % [K.fmt_num(float(rd["outputs"][k])), sim.db.item_name(k).to_lower()])
	return "%s  →  %s por min" % [" + ".join(ins), " + ".join(outs)]

func _expand(item: String, rate: float, depth: int, lines: Array, machines: Dictionary, raw: Dictionary) -> void:
	var pad := "    ".repeat(depth)
	var rid := sim.db.recipe_of_item(item)
	if rid == "" or depth > 9:
		raw[item] = float(raw.get(item, 0.0)) + rate
		lines.append("%s%s: %s/min (recurso)" % [pad, sim.db.item_name(item), K.fmt_num(snappedf(rate, 0.1))])
		return
	var rd: Dictionary = sim.db.recipes[rid]
	var out_rate := float(rd["outputs"][item])
	var n := rate / out_rate
	var m := str(rd["machine"])
	machines[m] = float(machines.get(m, 0.0)) + n
	lines.append("%s%s: %s/min en %s x%s" % [pad, sim.db.item_name(item), K.fmt_num(snappedf(rate, 0.1)), sim.db.building_name(m), K.fmt_num(snappedf(n, 0.1))])
	for k in rd["inputs"]:
		_expand(str(k), n * float(rd["inputs"][k]), depth + 1, lines, machines, raw)

# =====================================================================
# Mejoras (1 de 3)
# =====================================================================
func open_upgrade() -> void:
	if kind == "upgrade":
		return
	_open("¡Fase completada! Elige una mejora", "upgrade")
	content.add_child(UiKit.wrap_label("Cada mejora es pequeña y ninguna es obligatoria. Elige la que encaje con tu fábrica.", 13))
	for id in sim.offer:
		var u: Dictionary = sim.db.upgrades[id]
		var b := UiKit.button("", 0, UiKit.GOOD)
		b.custom_minimum_size = Vector2(0, 70)
		b.text = "%s\n%s" % [str(u["name"]), str(u["desc"])]
		b.add_theme_font_size_override("font_size", 15)
		var uid: String = str(id)
		b.pressed.connect(func() -> void:
			runner.sync()
			if sim.choose_upgrade(uid):
				close())
		content.add_child(b)

# =====================================================================
# Menú principal
# =====================================================================
func open_menu() -> void:
	_open("Menú", "menu", true)
	_fill_menu()
	_close_btn("Seguir jugando")

func _fill_menu() -> void:
	UiKit.clear(content)
	_section("Partidas (se guarda sola cada minuto y al salir)")
	for s in range(1, SaveManager.SLOTS + 1):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var cur := int(settings.get("slot", 1)) == s
		var lab := UiKit.label("Ranura %d%s\n%s" % [s, " (actual)" if cur else "", SaveManager.describe(s)], 13, UiKit.GOOD if cur else UiKit.TEXT)
		lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lab)
		var sv := UiKit.button("Guardar", 90)
		var slot := s
		sv.pressed.connect(func() -> void:
			save_slot.emit(slot)
			_fill_menu())
		row.add_child(sv)
		var ld := UiKit.button("Cargar", 90)
		ld.disabled = not SaveManager.exists(s)
		ld.pressed.connect(func() -> void:
			load_slot.emit(slot)
			close())
		row.add_child(ld)
		content.add_child(row)
	_section("Sonido")
	content.add_child(_slider("Música", "music"))
	content.add_child(_slider("Efectos", "sfx"))
	var hb := UiKit.button("Pistas del tutorial: %s" % ("sí" if bool(settings.get("hints", true)) else "no"))
	hb.pressed.connect(func() -> void:
		settings["hints"] = not bool(settings.get("hints", true))
		view.hint_on = bool(settings["hints"])
		settings_changed.emit()
		_fill_menu())
	content.add_child(hb)
	content.add_child(_toggle("Vibración al tocar", "vibrate", true))
	content.add_child(_toggle("Ahorro de batería (30 FPS)", "battery", false))
	var cb := UiKit.button("Créditos")
	cb.pressed.connect(func() -> void: open_credits())
	content.add_child(cb)
	var nb := UiKit.button("Nueva partida", 0, UiKit.BAD)
	nb.pressed.connect(func() -> void:
		_confirm_new())
	content.add_child(nb)
	if debug_enabled:
		var dbtn := UiKit.button("Depuración (solo versión de prueba)", 0, UiKit.WARN)
		dbtn.pressed.connect(func() -> void: open_debug())
		content.add_child(dbtn)
	var ver := str(ProjectSettings.get_setting("application/config/version", ""))
	content.add_child(UiKit.wrap_label("Lumen %s%s" % [ver, " · versión de prueba" if debug_enabled else ""], 12, UiKit.DIM))

func _toggle(text: String, key: String, def: bool) -> Button:
	var b := UiKit.button("%s: %s" % [text, "sí" if bool(settings.get(key, def)) else "no"])
	b.pressed.connect(func() -> void:
		settings[key] = not bool(settings.get(key, def))
		settings_changed.emit()
		_fill_menu())
	return b

func open_credits(to_menu: bool = true) -> void:
	_open("Créditos", "credits", true)
	content.add_child(UiKit.title("LUMEN", 30, UiKit.NEON))
	content.add_child(UiKit.wrap_label("Un juego de automatización de fábricas.", 15, UiKit.TEXT, 120.0))
	_section("Diseño, programación, gráficos y sonido")
	content.add_child(UiKit.wrap_label("Hecho con Claude Code. Gráficos dibujados por código; música y efectos generados por el propio proyecto.", 14, UiKit.TEXT, 120.0))
	_section("Herramientas y licencias")
	content.add_child(UiKit.wrap_label("Godot Engine 4.8 (licencia MIT), © Godot Engine contributors.\nTipografía Open Sans, incluida en Godot (licencia OFL).\nLetra de títulos: Kenney Future, de Kenney (www.kenney.nl), dominio público CC0.", 14, UiKit.TEXT, 120.0))
	_section("Gracias por jugar")
	content.add_child(UiKit.wrap_label("Ilumina el mundo, una fábrica cada vez.", 14, UiKit.DIM, 120.0))
	var back := UiKit.button("Volver al menú" if to_menu else "Volver", 140)
	back.pressed.connect(func() -> void:
		if to_menu:
			open_menu()
		else:
			close())
	foot.add_child(back)

func _slider(text: String, key: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var l := UiKit.label(text, 14)
	l.custom_minimum_size.x = 80
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = float(settings.get(key, 0.7))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(160, 40)
	s.value_changed.connect(func(v: float) -> void:
		settings[key] = v
		audio.set_volumes(float(settings.get("music", 0.7)), float(settings.get("sfx", 0.8)))
		settings_changed.emit())
	s.drag_ended.connect(func(_c: bool) -> void:
		if key == "sfx":
			audio.sfx("colocar"))
	row.add_child(s)
	return row

func _confirm_new() -> void:
	_open("¿Empezar una partida nueva?", "confirm")
	content.add_child(UiKit.wrap_label("Se borra la partida de la ranura actual. Las demás ranuras no se tocan.", 14, UiKit.WARN))
	var yes := UiKit.button("Sí, empezar de nuevo", 0, UiKit.BAD)
	yes.pressed.connect(func() -> void:
		new_game.emit()
		close())
	foot.add_child(yes)
	var no := UiKit.button("No, volver", 120)
	no.pressed.connect(func() -> void: open_menu())
	foot.add_child(no)

# =====================================================================
# Resumen, victoria y depuración
# =====================================================================
func open_summary(title: String, lines: Array) -> void:
	_open(title, "summary")
	for l in lines:
		content.add_child(UiKit.wrap_label(str(l), 14, UiKit.TEXT))
	_close_btn("Continuar")

func open_victory() -> void:
	_open("¡Has completado el Portal!", "victory")
	content.add_child(UiKit.wrap_label("Has llegado al final de la cadena de producción. Puedes seguir optimizando tu fábrica todo lo que quieras.", 15, UiKit.TEXT))
	var m := int(sim.play_time / 60.0)
	content.add_child(UiKit.wrap_label("Tiempo de juego: %d h %d min" % [m / 60, m % 60], 15, UiKit.GOOD))
	var nb := 0
	for b in sim.bld_list:
		if b.type != "base":
			nb += 1
	var made := 0
	for k in sim.produced_total:
		made += int(sim.produced_total[k])
	var sent := 0
	for k in sim.delivered_total:
		sent += int(sim.delivered_total[k])
	_section("Tu fábrica")
	content.add_child(UiKit.wrap_label("Edificios: %s\nCintas: %s casillas\nPiezas fabricadas: %s\nPiezas entregadas a la Base: %s" % [K.fmt_num(nb), K.fmt_num(sim.belt_tiles.size()), K.fmt_num(made), K.fmt_num(sent)], 15, UiKit.TEXT, 120.0))
	var cb := UiKit.button("Créditos", 120)
	cb.pressed.connect(func() -> void: open_credits())
	foot.add_child(cb)
	_close_btn("Seguir jugando")

func open_debug() -> void:
	_open("Depuración (no existe en la versión final)", "debug")
	var add := func(text: String, fn: Callable) -> void:
		var b := UiKit.button(text, 0, UiKit.WARN)
		b.pressed.connect(func() -> void:
			runner.sync()
			fn.call()
			hud.refresh(true))
		content.add_child(b)
	add.call("+500 de cada objeto desbloqueado", func() -> void:
		for id in sim.db.item_ids:
			sim.stock[id] = int(sim.stock.get(id, 0)) + 500)
	add.call("Completar el objetivo actual", func() -> void:
		sim.obj_idx += 1
		sim._set_obj_baseline())
	add.call("Saltar a la siguiente fase", func() -> void:
		var g := sim.goal()
		if not g.is_empty():
			for it in g["delivery"]:
				sim.deliv_phase[it] = int(g["delivery"][it])
			sim._check_phase())
	add.call("Revelar todo el mapa", func() -> void:
		sim.reveal = true
		sim.light_dirty = true)
	for sp in [1, 5, 20]:
		var spd: int = sp
		add.call("Velocidad x%d" % spd, func() -> void: runner.speed = float(spd))
	var bk := UiKit.button("Volver al menú", 120)
	bk.pressed.connect(func() -> void: open_menu())
	foot.add_child(bk)
	_close_btn()
