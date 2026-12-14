extends SceneTree
## Escena de muestra del diseño v2 (objetos con volumen, cintas animadas, máquinas con movimiento,
## animaciones de construir/entregar/desbloquear) en pantalla vertical de 1080x2400.
## Reloj determinista: cada fotograma avanza 0,05 s; la simulación avanza un tick cada 2 fotogramas.
## Uso: xvfb-run -s "-screen 0 1080x2400x24" godot --rendering-driver opengl3 -s res://tools/design_sample.gd

const OUT := "res://shots/dis"
const ITEMS := ["plate", "rod", "screw", "cable", "copper_ingot", "iron_ingot", "concrete", "reinforced_plate", "rotor", "wire", "motor", "iron_ore"]
const STILLS := {30: "01_cintas_vertical", 31: "zoom_items", 50: "03_maquinas", 51: "zoom_maquinas"}

var main: Control
var sim: Sim
var f: int = 0
var lanes: Array = []
var machines: Array = []
var burners: Array = []
var ANIM_START := 100
var ANIM_FRAMES := 80
var last_shot: String = ""
var seq: int = 0

func _initialize() -> void:
	Engine.set_meta("design_v2", true)
	Engine.set_meta("ui_scale", 2.6)
	DisplayServer.window_set_size(Vector2i(1080, 2400))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	Engine.set_meta("skip_title", true)
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	root.add_child(main)

## Se llama en el primer fotograma: hasta entonces la escena principal no ha ejecutado _ready.
func _setup() -> void:
	var db: DB = main.db
	sim = Sim.new(db, 4242)
	sim.new_game()
	sim.phase = 3
	sim.reveal = true
	for id in db.item_ids:
		sim.stock[id] = 99999
	_clear_area(sim, 70, 76, 114, 114)
	_build_scene()
	main.runner.use_thread = false
	main._swap_sim(sim, {})
	main.runner.paused = true
	# calentamiento: que las cintas ya vayan llenas y las máquinas trabajando al empezar
	for i in range(500):
		_feed()
		sim.step(K.DT)
	main.view.fixed_dt = 0.05
	main.view.hint_on = false
	main.settings["hints"] = false
	print("DISENO escena creada: edificios=%d cintas=%d" % [sim.blds.size(), sim.belt_tiles.size()])

func _clear_area(s: Sim, x0: int, y0: int, x1: int, y1: int) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var t := y * K.N + x
			s.forest[t] = 0
			s.node_idx[t] = 0
	for n in s.nodes:
		if int(n["x"]) >= x0 - 2 and int(n["x"]) <= x1 + 2 and int(n["y"]) >= y0 - 2 and int(n["y"]) <= y1 + 2:
			n["x"] = -50
			n["y"] = -50

func _build_scene() -> void:
	var base: Bld = sim.blds[sim.base_id]
	# cuatro carriles hacia la Base (Mk2), cada uno con sus piezas
	var types := [["plate"], ["rod"], ["screw", "cable", "copper_ingot"], ["concrete", "reinforced_plate", "rotor", "iron_ingot"]]
	for i in range(4):
		var y := base.y + i
		var tiles := []
		for x in range(84, base.x):
			tiles.append(Vector2i(x, y))
		tiles.append(Vector2i(base.x, y))
		var r := sim.place_belt_path(tiles, 2, 0)
		lanes.append({"y": y, "types": types[i], "n": 0})
	# máquinas al norte
	var plan := [["smelter", 86, 88], ["constructor", 89, 88], ["assembler", 92, 87], ["coal_generator", 96, 87], ["steel_foundry", 88, 91]]
	for m in plan:
		var r2 := sim.place(str(m[0]), int(m[1]), int(m[2]))
		if r2["ok"]:
			machines.append(r2["id"])
		else:
			print("DISENO no se pudo colocar %s: %s" % [str(m[0]), str(r2["msg"])])
	for pos in [Vector2i(84, 88), Vector2i(84, 90), Vector2i(100, 90)]:
		var rb := sim.place("burner", pos.x, pos.y)
		if rb["ok"]:
			burners.append(rb["id"])

## Mantiene a las máquinas trabajando y las cintas llenas (como en una fábrica en marcha).
func _feed() -> void:
	for id in burners:
		var b: Bld = sim.blds.get(id)
		if b != null:
			b.in_buf["wood"] = 30
	var gen: Bld = null
	for id in machines:
		var b2: Bld = sim.blds.get(id)
		if b2 == null:
			continue
		b2.out_buf.clear()
		if b2.type == "coal_generator":
			b2.in_buf["coal"] = 20
		elif b2.recipe != "":
			var rd: Dictionary = sim.db.recipes[b2.recipe]
			for k in rd["batch_in"]:
				b2.in_buf[k] = int(rd["batch_in"][k]) * 3
	if sim.tick_count % 5 == 0:
		for lane in lanes:
			var lt: Array = lane["types"]
			var item_id: String = lt[int(lane["n"]) % lt.size()]
			lane["n"] = int(lane["n"]) + 1
			if sim.db.item_index.has(item_id):
				var tt: int = int(lane["y"]) * K.N + 84
				sim._cpx = Sim.NO_PREV
				sim._belt_accept(tt, int(sim.db.item_index[item_id]), 0, 0.0)

func _focus(tile: Vector2i, zoom: float) -> void:
	main.view.zoom = zoom
	main.view.focus_tile(tile)

func _shot(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [OUT, name])
	print("DISENO captura %s %dx%d" % [name, img.get_width(), img.get_height()])

func _process(_delta: float) -> bool:
	if main == null:
		return false
	if sim == null:
		_setup()
		return false
	# captura del fotograma anterior (ya dibujado)
	if last_shot != "":
		_shot(last_shot)
		last_shot = ""
	f += 1
	# un tick cada 2 fotogramas; entre ticks la interpolación avanza 0 -> 0,5
	if f % 2 == 0:
		_feed()
		sim.step(K.DT)
		main.view._on_ticked()
	main.view.alpha_override = float(f % 2) * 0.5 + 0.0
	match f:
		2: _focus(Vector2i(92, 96), 0.95)
		30: last_shot = "01_cintas_vertical"
		32: _focus(Vector2i(88, 100), 2.4)
		40: last_shot = "02_zoom_objetos"
		42: _focus(Vector2i(90, 90), 1.7)
		54: last_shot = "03_maquinas"
		56: _focus(Vector2i(94, 98), 1.1)
		58:
			var r := sim.place("assembler", 80, 90)
			print("DISENO construir ensambladora: %s" % str(r["ok"]))
			main.view._on_ticked()
		61: last_shot = "04a_construccion_inicio"
		65: last_shot = "04b_construccion_mitad"
		72: last_shot = "04c_construccion_fin"
		76: last_shot = "05_entrega"
		78:
			main.hud._celebrate({"phase": 3, "buildings": ["steel_foundry", "coal_generator"], "recipes": [sim.db.recipe_of_item("steel_ingot"), sim.db.recipe_of_item("steel_beam")]})
		88: last_shot = "06_cartel_fase"
		89:
			main.hud.banner.visible = false
			main._show_title(true)
		93: main.title.box.modulate.a = 1.0
		95: last_shot = "07_titulo"
		96:
			main.title.queue_free()
			main._leave_title()
			main.runner.paused = true
		97: _focus(Vector2i(92, 96), 1.1)
	if f >= ANIM_START and f < ANIM_START + ANIM_FRAMES:
		last_shot = "anim/f%03d" % seq
		seq += 1
	if f == ANIM_START - 1:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + "/anim"))
	if f >= ANIM_START + ANIM_FRAMES + 2:
		print("DISENO fin: %d fotogramas de animacion, ticks=%d" % [seq, sim.tick_count])
		quit(0)
	return false
