extends SceneTree
## Prueba de humo en CI: escenario grande, medición de rendimiento y capturas de pantalla.
## Se ejecuta con: godot --rendering-driver opengl3 -s res://tools/smoke.gd (bajo xvfb)

var sim: Sim
var runner: SimRunner
var view: WorldView
var frame: int = 0
var shots: Array = []
var step_i: int = 0

func _initialize() -> void:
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
	runner = SimRunner.new()
	runner.use_thread = false
	root.add_child(runner)
	runner.setup(sim)
	view = WorldView.new()
	root.add_child(view)
	view.setup(sim, runner)
	view.zoom = 1.0
	view.cam = Vector2.ZERO
	view.focus_tile(Vector2i(40, 40))
	print("SMOKE vista creada")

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
	print("SMOKE rendimiento: %.2f ms por tick (presupuesto 100 ms), items dibujados=%d, edificios=%d" % [dt, sim.item_n, sim.bld_list.size()])

func _shot(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("res://shots/%s.png" % name)
	print("SMOKE captura %s %dx%d" % [name, img.get_width(), img.get_height()])

func _process(_delta: float) -> bool:
	frame += 1
	if frame == 20:
		_shot("01_iso_escenario")
	elif frame == 21:
		view.set_iso_mode(false)
	elif frame == 40:
		_shot("02_cenital")
		view.set_iso_mode(true)
		view.zoom = 0.5
		view.focus_tile(Vector2i(50, 60))
	elif frame == 60:
		_shot("03_zoom_alejado")
	elif frame == 61:
		print("SMOKE fps medios en xvfb (software): ver Engine.get_frames_per_second=%d" % Engine.get_frames_per_second())
		quit(0)
	return false
