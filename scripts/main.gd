extends Control
## Escena principal: crea la simulación, la vista, la interfaz y el audio; gestiona guardado y "puesta al día".

const AUTOSAVE_S := 60.0
const CATCHUP_MAX_S := 120.0
const CATCHUP_MIN_S := 30.0

var db: DB
var sim: Sim
var runner: SimRunner
var view: WorldView
var hud: Hud
var modals: Modals
var audio: Audio
var settings: Dictionary = {}
var slot: int = 1
var debug_menu: bool = false
var autosave_t: float = 0.0
var paused_at: float = 0.0
var catch_left: int = 0
var catch_before: Dictionary = {}
var catch_label: Label
var catch_total: int = 0
var title: TitleScreen
var fader: ColorRect
var pending_away: float = 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_set_scale()
	get_tree().set_auto_accept_quit(false)
	if OS.has_feature("android"):
		DisplayServer.screen_set_keep_on(true)
	db = DB.new()
	debug_menu = bool(db.build_flags.get("debug_menu", false))
	SaveManager.debug_build = debug_menu
	settings = SaveManager.load_settings()
	slot = clampi(int(settings.get("slot", 1)), 1, SaveManager.SLOTS)
	var saved_unix := 0.0
	var view_state := {}
	var loaded := SaveManager.load_sim(slot, db)
	if loaded.is_empty():
		sim = Sim.new(db, randi() % 1000000 + 1)
		sim.new_game()
	else:
		sim = loaded["sim"]
		saved_unix = float(loaded["saved_unix"])
		view_state = loaded["view"]
	runner = SimRunner.new()
	add_child(runner)
	runner.setup(sim)
	audio = Audio.new()
	add_child(audio)
	audio.set_volumes(float(settings.get("music", 0.7)), float(settings.get("sfx", 0.8)))
	view = WorldView.new()
	view.design_v2 = not Engine.has_meta("design_v2") or bool(Engine.get_meta("design_v2"))
	add_child(view)
	view.setup(sim, runner)
	view.hint_on = bool(settings.get("hints", true))
	_apply_view_state(view_state)
	hud = Hud.new()
	hud.z_index = 200   # la interfaz siempre por encima de cintas, objetos y efectos del mundo (que usan z_index hasta 70)
	add_child(hud)
	hud.setup(sim, runner, view, audio, settings)
	modals = Modals.new()
	modals.z_index = 300
	add_child(modals)
	modals.setup(sim, runner, view, audio, hud, settings, debug_menu)
	catch_label = UiKit.label("", 18, UiKit.WARN)
	catch_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	catch_label.position = Vector2(size.x * 0.5 - 160, 150)
	catch_label.visible = false
	catch_label.z_index = 400
	add_child(catch_label)
	hud.request_menu.connect(func() -> void: modals.open_menu())
	hud.request_stock.connect(func() -> void: modals.open_stock())
	hud.request_book.connect(func() -> void: modals.open_book())
	hud.request_jam_focus.connect(func() -> void: hud.focus_next_jam())
	hud.request_upgrade.connect(func() -> void: modals.open_upgrade())
	modals.save_slot.connect(_on_save_slot)
	modals.load_slot.connect(func(s: int) -> void: fade_do(func() -> void: _on_load_slot(s)))
	modals.new_game.connect(func() -> void: fade_do(_on_new_game))
	modals.settings_changed.connect(func() -> void:
		SaveManager.save_settings(settings)
		_apply_settings())
	UiKit.on_press = func() -> void:
		audio.sfx("clic")
		vibrate(12)
	_apply_settings()
	view.sim_event.connect(_on_sim_event)
	audio.start_music()
	fader = ColorRect.new()
	fader.color = Color(0.01, 0.02, 0.05, 1.0)
	fader.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fader.modulate.a = 0.0
	fader.z_index = 500
	add_child(fader)
	if saved_unix > 0.0:
		pending_away = Time.get_unix_time_from_system() - saved_unix
	if Engine.has_meta("skip_title"):
		_leave_title()
	else:
		_show_title(not loaded.is_empty())

# =====================================================================
# Pantalla de título y fundidos
# =====================================================================
func _show_title(has_save: bool) -> void:
	runner.paused = true
	hud.visible = false
	title = TitleScreen.new()
	title.z_index = 350
	add_child(title)
	var txt := ""
	if has_save:
		var m := int(sim.play_time / 60.0)
		txt = "Fase %d · %d h %d min jugados" % [sim.phase + 1, m / 60, m % 60]
	title.setup(view, has_save, txt)
	title.continue_pressed.connect(func() -> void:
		title.dismiss()
		_leave_title())
	title.new_pressed.connect(func() -> void:
		fade_do(func() -> void:
			if title != null:
				view.cam = title._cam0
				title.queue_free()
			_on_new_game()
			_leave_title()))
	title.credits_pressed.connect(func() -> void:
		title.visible = false
		modals.open_credits(false))
	modals.closed.connect(func() -> void:
		if is_instance_valid(title) and not title.closing:
			title.visible = true)

func _leave_title() -> void:
	title = null
	hud.visible = true
	hud.modulate.a = 0.0
	create_tween().tween_property(hud, "modulate:a", 1.0, 0.4)
	runner.paused = false
	if pending_away > CATCHUP_MIN_S:
		_start_catchup(pending_away)
	pending_away = 0.0

## Fundido a oscuro, hace el cambio y vuelve a aclarar.
func fade_do(fn: Callable) -> void:
	fader.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(fader, "modulate:a", 1.0, 0.25)
	tw.tween_callback(fn)
	tw.tween_interval(0.1)
	tw.tween_property(fader, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func() -> void: fader.mouse_filter = Control.MOUSE_FILTER_IGNORE)

func _set_scale() -> void:
	var f := 1.0
	if Engine.has_meta("ui_scale"):
		get_window().content_scale_factor = float(Engine.get_meta("ui_scale"))
		return
	if OS.has_feature("android") or OS.has_feature("ios"):
		f = clampf(float(DisplayServer.screen_get_dpi()) / 160.0, 1.0, 3.5)
	get_window().content_scale_factor = f

func _apply_view_state(vs: Dictionary) -> void:
	if vs.is_empty():
		return
	view.set_iso_mode(bool(vs.get("iso", true)))
	view.zoom = clampf(float(vs.get("zoom", 1.0)), 0.3, 2.6)
	view.cam = Vector2(float(vs.get("cx", 0.0)), float(vs.get("cy", 0.0)))
	view.apply_camera()

func _view_state() -> Dictionary:
	return {"iso": view.iso, "zoom": view.zoom, "cx": view.cam.x, "cy": view.cam.y}

# =====================================================================
# Guardado
# =====================================================================
func save_now(target: int = -1) -> bool:
	runner.sync()
	var s := slot if target < 0 else target
	var ok := SaveManager.save(s, sim, _view_state())
	if not ok:
		view.message.emit("No se pudo guardar la partida", "error")
	return ok

func _on_save_slot(s: int) -> void:
	if save_now(s):
		slot = s
		settings["slot"] = s
		SaveManager.save_settings(settings)
		view.message.emit("Guardado en la ranura %d" % s, "ok")

func _swap_sim(new_sim: Sim, view_state: Dictionary) -> void:
	runner.sync()
	sim = new_sim
	runner.setup(sim)
	view.replace_sim(sim)
	_apply_view_state(view_state)
	hud.rebind(sim)
	modals.rebind(sim)
	catch_left = 0
	catch_label.visible = false

func _on_load_slot(s: int) -> void:
	var loaded := SaveManager.load_sim(s, db)
	if loaded.is_empty():
		view.message.emit("Esa ranura está vacía", "error")
		return
	slot = s
	settings["slot"] = s
	SaveManager.save_settings(settings)
	_swap_sim(loaded["sim"], loaded["view"])
	view.message.emit("Partida cargada (ranura %d)" % s, "ok")

func _on_new_game() -> void:
	var s := Sim.new(db, randi() % 1000000 + 1)
	s.new_game()
	_swap_sim(s, {})
	save_now()
	view.message.emit("Partida nueva. ¡Toca un árbol para empezar!", "info")

func _on_sim_event(e: Dictionary) -> void:
	if str(e["t"]) == "victory":
		vibrate(120)
		modals.open_victory()
	elif str(e["t"]) == "phase_unlocked":
		vibrate(80)
		save_now()
	elif str(e["t"]) == "objective":
		vibrate(40)
	elif str(e["t"]) == "built":
		vibrate(18)

func _apply_settings() -> void:
	Engine.max_fps = 30 if bool(settings.get("battery", false)) else 0

## Vibración corta (solo en el móvil y si está activada en el menú).
func vibrate(ms: int) -> void:
	if OS.has_feature("android") and bool(settings.get("vibrate", true)):
		Input.vibrate_handheld(ms)

# =====================================================================
# Puesta al día tras estar fuera
# =====================================================================
func _snapshot() -> Dictionary:
	return {"prod": sim.produced_total.duplicate(), "deliv": sim.delivered_total.duplicate(), "phase": sim.phase, "stock": sim.stock.duplicate()}

func _start_catchup(away: float) -> void:
	runner.sync()
	var secs := minf(away, CATCHUP_MAX_S)
	catch_before = _snapshot()
	catch_total = int(secs / K.DT)
	catch_left = catch_total
	runner.paused = true
	catch_label.visible = true

func _step_catchup() -> void:
	var t0 := Time.get_ticks_usec()
	sim.render_enabled = false
	while catch_left > 0 and Time.get_ticks_usec() - t0 < 12000:
		sim.step(K.DT)
		catch_left -= 1
	sim.render_enabled = true
	catch_label.text = "Poniéndose al día… %d %%" % int(100.0 * float(catch_total - catch_left) / float(maxi(catch_total, 1)))
	if catch_left <= 0:
		catch_label.visible = false
		runner.paused = false
		sim.dirty_all = true
		_show_summary()

func _show_summary() -> void:
	var lines := ["Mientras no estabas, la fábrica siguió trabajando (como máximo %d minutos)." % int(CATCHUP_MAX_S / 60.0)]
	var prod_lines := []
	for k in sim.produced_total:
		var d := int(sim.produced_total[k]) - int(catch_before["prod"].get(k, 0))
		if d > 0:
			prod_lines.append("%s +%d" % [db.item_name(k), d])
	var del_lines := []
	for k in sim.delivered_total:
		var d2 := int(sim.delivered_total[k]) - int(catch_before["deliv"].get(k, 0))
		if d2 > 0:
			del_lines.append("%s +%d" % [db.item_name(k), d2])
	if prod_lines.size() > 0:
		lines.append("Fabricado: " + ", ".join(prod_lines))
	if del_lines.size() > 0:
		lines.append("Entregado a la Base: " + ", ".join(del_lines))
	if prod_lines.is_empty() and del_lines.is_empty():
		lines.append("No se produjo nada: revisa si hay atascos o falta de energía.")
	modals.open_summary("Resumen de producción", lines)

# =====================================================================
# Ciclo de vida
# =====================================================================
func _process(delta: float) -> void:
	if catch_left > 0:
		_step_catchup()
		return
	autosave_t += delta
	if autosave_t >= AUTOSAVE_S:
		autosave_t = 0.0
		if save_now():
			hud.show_saved()

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST:
			if runner != null:
				save_now()
			get_tree().quit()
		NOTIFICATION_APPLICATION_PAUSED:
			if runner != null:
				paused_at = Time.get_unix_time_from_system()
				save_now()
		NOTIFICATION_APPLICATION_RESUMED:
			if runner != null and paused_at > 0.0:
				var away := Time.get_unix_time_from_system() - paused_at
				paused_at = 0.0
				if is_instance_valid(title):
					pending_away += away
				elif away > CATCHUP_MIN_S:
					_start_catchup(away)
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if is_instance_valid(title) and title.visible and not title.closing:
				save_now()
				get_tree().quit()
				return
			if modals != null:
				if modals.visible and modals.kind != "upgrade":
					modals.close()
				elif view.tool != WorldView.Tool.NONE:
					view.cancel_tool()
				elif not modals.visible:
					modals.open_menu()
