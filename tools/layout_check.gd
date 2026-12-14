extends SceneTree
## Comprueba que la interfaz se adapta a distintos tamaños y orientaciones de móvil:
## ningún control visible puede salirse de la pantalla y los paneles principales no deben solaparse.
## Uso: xvfb-run -s "-screen 0 2600x2600x24" godot --rendering-driver opengl3 -s res://tools/layout_check.gd

const OUT := "res://shots/lay"
# [ancho px, alto px, factor de escala de interfaz (dpi/160 en Android)]
const SIZES := [[1080, 2400, 2.6], [2400, 1080, 2.6], [720, 1280, 2.0], [1280, 720, 2.0], [800, 1280, 1.6], [1600, 2560, 2.0], [540, 960, 1.5]]
const STATES := ["normal", "construir", "almacen", "recetas", "menu", "cartel", "creditos", "victoria", "titulo"]

var main: Control
var sim: Sim
var f: int = 0
var si: int = 0
var st: int = 0
var wait: int = 0
var problems: int = 0
var pending_shot: String = ""

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	Engine.set_meta("skip_title", true)
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	root.add_child(main)

func _apply_size() -> void:
	var sz: Array = SIZES[si]
	DisplayServer.window_set_size(Vector2i(int(sz[0]), int(sz[1])))
	root.size = Vector2i(int(sz[0]), int(sz[1]))
	root.content_scale_factor = float(sz[2])

func _set_state(name: String) -> void:
	var hud = main.hud
	var modals = main.modals
	if is_instance_valid(main.title):
		main.title.queue_free()
		main._leave_title()
		main.runner.paused = true
	modals.close()
	hud.banner.visible = false
	if hud.build_menu.visible:
		hud._toggle_build_menu()
	match name:
		"construir": hud._toggle_build_menu()
		"almacen": modals.open_stock()
		"recetas": modals.open_book()
		"menu": modals.open_menu()
		"creditos": modals.open_credits()
		"victoria": modals.open_victory()
		"titulo": main._show_title(true)
		"cartel": hud._celebrate({"phase": 3, "buildings": ["steel_foundry", "coal_generator"], "recipes": [main.db.recipe_of_item("steel_ingot")]})

func _check(label: String) -> void:
	var vr := Rect2(Vector2.ZERO, main.size)
	var bad := 0
	var stack: Array = [main.hud, main.modals]
	if is_instance_valid(main.title):
		stack.append(main.title)
	var rects: Dictionary = {}
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is Control and n.is_visible_in_tree():
			var c2: Control = n
			if c2 is Button or c2 is Label or c2 is PanelContainer or c2 is ProgressBar:
				if c2.size.x < 2.0 or c2.size.y < 2.0:
					continue
				if c2 is Label and (c2 as Label).text == "":
					continue
				var r := c2.get_global_rect()
				if r.position.x < vr.position.x - 1.5 or r.position.y < vr.position.y - 1.5 or r.end.x > vr.end.x + 1.5 or r.end.y > vr.end.y + 1.5:
					# los controles dentro de ScrollContainer pueden salirse a propósito
					if not _inside_scroll(c2):
						bad += 1
						if bad <= 6:
							print("LAYOUT fuera %s: %s %s en pantalla %s" % [label, c2.get_path(), str(r), str(vr.size)])
	# solapamiento entre el panel de objetivo y la barra inferior
	var op: Control = main.hud.obj_panel
	var bl: Control = main.hud.bottom_left
	if op.is_visible_in_tree() and bl.is_visible_in_tree() and op.get_global_rect().intersects(bl.get_global_rect()):
		bad += 1
		print("LAYOUT solape objetivo/barra inferior %s: %s vs %s" % [label, str(op.get_global_rect()), str(bl.get_global_rect())])
	problems += bad
	print("LAYOUT %s -> %s (%d problemas) ventana=%s logica=%s" % [label, "OK" if bad == 0 else "FALLO", bad, str(root.size), str(main.size)])

func _inside_scroll(c: Control) -> bool:
	var p: Node = c.get_parent()
	while p != null and p != main:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false

func _process(_delta: float) -> bool:
	if main == null:
		return false
	if sim == null:
		sim = Sim.new(main.db, 99)
		sim.new_game()
		sim.reveal = true
		main.runner.use_thread = false
		main._swap_sim(sim, {})
		main.runner.paused = true
		main.settings["hints"] = true
		_apply_size()
		wait = 4
		return false
	if pending_shot != "":
		var img := root.get_texture().get_image()
		img.save_png("%s/%s.png" % [OUT, pending_shot])
		pending_shot = ""
	if wait > 0:
		wait -= 1
		return false
	var sz: Array = SIZES[si]
	var label := "%dx%d_%s" % [int(sz[0]), int(sz[1]), STATES[st]]
	_check(label)
	pending_shot = label
	st += 1
	if st >= STATES.size():
		st = 0
		si += 1
		if si >= SIZES.size():
			print("LAYOUT total de problemas: %d" % problems)
			wait = 2
			quit(0)
			return false
		_apply_size()
		_set_state("normal")
		wait = 4
		return false
	_set_state(STATES[st])
	wait = 4
	return false
