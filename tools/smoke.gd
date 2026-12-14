extends SceneTree
## Prueba de humo en CI: escenario grande, medición de rendimiento y capturas de pantalla.
## Se ejecuta con: godot --rendering-driver opengl3 -s res://tools/smoke.gd (bajo xvfb)

var sim: Sim
var main: Control
var frame: int = 0
var shots: Array = []
var step_i: int = 0

var prefix := ""

func _initialize() -> void:
	# "--v1": diseño anterior (para comparar antes/después en el mismo runner)
	if "--v1" in OS.get_cmdline_user_args():
		Engine.set_meta("design_v2", false)
		prefix = "antes_"
	Prof.on = true
	DisplayServer.window_set_size(Vector2i(1280, 720))
	var db := DB.new()
	sim = Sim.new(db, 777)
	sim.new_game()
	sim.phase = 7
	sim.reveal = true
	for id in db.item_ids:
		sim.stock[id] = 99999
	_scenario()
	_measure()
	sim.render_enabled = false
	Engine.set_meta("skip_title", true)
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	root.add_child(main)
	print("SMOKE escena principal creada")

func _scenario() -> void:
	var iron: int = sim.db.item_index["iron_ingot"]
	var belts := 0
	var items := 0
	for r in range(40):
		var tiles := []
		for x in range(20, 80):
			tiles.append(Vector2i(x, 20 + r * 2))
		var res := sim.place_belt_path(tiles, 1, 0)
		belts += tiles.size()
		var st := sim.place("storage", 80, 20 + r * 2, 0)
		for x in range(20, 80):
			var t: int = (20 + r * 2) * K.N + x
			if sim.b_kind[t] != 0 and sim.b_cnt[t] == 0:
				if sim._belt_accept(t, iron, 0, 0.9):
					items += 1
				if sim._belt_accept(t, iron, 0, 0.4):
					items += 1
	var bl := 0
	for gx in range(20, 80, 3):
		for gy in range(110, 190, 3):
			var ty := "smelter" if (gx + gy) % 2 == 0 else "constructor"
			if bl < 520 and sim.place(ty, gx, gy, 0)["ok"]:
				bl += 1
	print("SMOKE escenario: cintas=%d items=%d edificios=%d" % [sim.belt_tiles.size(), items, sim.bld_list.size()])

func _measure() -> void:
	sim.render_enabled = true
	var n := 300
	var t0 := Time.get_ticks_usec()
	for i in range(n):
		sim.step(K.DT)
	var dt := float(Time.get_ticks_usec() - t0) / 1000.0 / n
	print("SMOKE " + prefix + "rendimiento: %.2f ms por tick (presupuesto 100 ms), items dibujados=%d, edificios=%d" % [dt, sim.item_n, sim.bld_list.size()])

func _shot(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("res://shots/%s%s.png" % [prefix, name])
	print("SMOKE captura %s %dx%d" % [name, img.get_width(), img.get_height()])

func _process(_delta: float) -> bool:
	frame += 1
	match frame:
		40: _shot("01_inicio")
		41: main.hud._toggle_build_menu()
		55: _shot("02_menu_construir")
		56:
			main.hud._close_build_menu()
			main.view.select_build("burner")
			main.view.ghost_tile = Vector2i(main.sim.blds[main.sim.base_id].x - 3, main.sim.blds[main.sim.base_id].y + 1)
		70: _shot("03_fantasma")
		71:
			main.view.cancel_tool()
			main.modals.open_stock()
		85: _shot("04_almacen")
		86:
			main.modals.close()
			main.modals.open_book()
		100: _shot("05_recetas")
		101:
			main.modals.close()
			main.modals.open_menu()
		115: _shot("06_menu")
		116:
			main.modals.close()
			main.runner.sync()
			main.sim.deliv_phase = {"plate": 50, "rod": 50}
			main.sim._check_phase()
		135: _shot("07_mejoras")
		136:
			var offer: Array = main.sim.offer
			if offer.size() > 0:
				main.runner.sync()
				main.sim.choose_upgrade(str(offer[0]))
				main.modals.close()
		150: _shot("08_fase_desbloqueada")
		151:
			main.runner.sync()
			main._swap_sim(sim, {})
			main.view.focus_tile(Vector2i(40, 40))
		175:
			var mm: MultiMesh = main.view.items_mm.multimesh
			print("SMOKE diag items: sim.item_n=%d mm.visible=%d mm.count=%d buf=%d ticks=%d paused=%s runner_sim_ok=%s" % [main.sim.item_n, mm.visible_instance_count, mm.instance_count, mm.buffer.size(), main.sim.tick_count, str(main.runner.paused), str(main.runner.sim == main.sim)])
			print("SMOKE diag primer item: ", main.sim.item_buf.slice(0, 16))
			print("SMOKE render: llamadas de dibujo=%d, primitivas=%d, objetos=%d, tiempo de proceso=%.1f ms" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
			print("SMOKE diag vista: iso=%s zoom=%.2f pos=%s scale=%s" % [str(main.view.iso), main.view.zoom, str(main.view.position), str(main.view.scale)])
		180: _shot("09_escenario_iso")
		182: main.hud._celebrate({"phase": 1, "buildings": ["splitter", "merger", "bridge", "storage"], "recipes": ["smelt_copper", "screw", "wire", "cable", "concrete"]})
		196: _shot("09b_cartel_sobre_cintas")
		197: main.view.set_iso_mode(false)
		200: _shot("10_escenario_cenital")
		201:
			main.view.set_iso_mode(true)
			main.view.zoom = 0.5
			main.view.focus_tile(Vector2i(50, 60))
		220:
			_shot("11_escenario_lejos")
			print("SMOKE render lejos: llamadas de dibujo=%d, primitivas=%d, tiempo de proceso=%.1f ms" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
			print("SMOKE fps en xvfb (software, no es un movil): %d" % Engine.get_frames_per_second())
			main.view.zoom = 1.0
			main.view.focus_tile(Vector2i(45, 60))
	# ventanas de medida: tiempo de proceso por fotograma (CPU), en reposo con la fábrica funcionando
	if frame == 240 or frame == 380:
		Prof.take()
	if frame >= 240 and frame < 360:
		samples.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	if frame == 360:
		_report("normal")
		main.view.zoom = 0.4
		main.view.apply_camera()
	if frame >= 380 and frame < 500:
		samples.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	if frame == 500:
		_report("lejos")
		main.view.zoom = 1.0
		main.view.focus_tile(Vector2i(45, 60))
	# atribución: ventanas de 60 fotogramas quitando una parte cada vez
	var parts := [["sin_superposicion", 520], ["sin_interfaz", 600], ["sin_animacion_maquinas", 680], ["base_otra_vez", 760]]
	for pi in parts:
		var f0: int = pi[1]
		if frame == f0:
			_toggle(str(pi[0]), true)
		if frame == f0 + 6:
			Prof.take()
		if frame > f0 + 5 and frame <= f0 + 65:
			samples.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		if frame == f0 + 66:
			_report(str(pi[0]))
			_toggle(str(pi[0]), false)
	if frame == 840:
		print("SMOKE memoria: estatica=%.1f MB, objetos=%d, nodos=%d, recursos=%d" % [Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)])
		print("SMOKE atascos avisados: %d" % main.view.alerts.size())
		quit(0)
	return false

var samples: Array = []

func _toggle(what: String, off: bool) -> void:
	match what:
		"sin_superposicion":
			main.view.overlay.visible = not off
			main.view.overlay.set_process(not off)
		"sin_interfaz":
			main.hud.visible = not off
			main.hud.process_mode = Node.PROCESS_MODE_DISABLED if off else Node.PROCESS_MODE_INHERIT
		"sin_animacion_maquinas":
			if main.view.machines_fx != null:
				main.view.machines_fx.visible = not off

func _report(label: String) -> void:
	samples.sort()
	var tot := 0.0
	for v in samples:
		tot += float(v)
	var n := samples.size()
	print("SMOKE %sfotograma %s: media=%.1f ms p95=%.1f ms max=%.1f ms (%d fotogramas, incluye dibujado por software del runner, no es un movil); llamadas=%d" % [prefix, label, tot / maxf(n, 1), float(samples[int(n * 0.95)]), float(samples[n - 1]), n, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	samples = []
	# tiempo de nuestros scripts por fotograma (sin el dibujado del motor), por partes
	var pr := Prof.take()
	var parts := []
	var total := 0.0
	for k in pr:
		var ms := float(pr[k]) / 1000.0 / maxf(n, 1)
		total += ms
		parts.append("%s=%.2f" % [k, ms])
	parts.sort()
	print("SMOKE %sscripts %s: total=%.2f ms/fotograma; %s" % [prefix, label, total, ", ".join(parts)])
