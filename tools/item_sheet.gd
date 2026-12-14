extends SceneTree
## Hoja de todos los objetos de cinta con el shader del juego (vista isométrica y cenital).
## Uso: godot --rendering-driver opengl3 -s res://tools/item_sheet.gd  -> shots/dis/objetos.png

const OUT := "res://shots/dis"
var frames := 0

func _initialize() -> void:
	root.size = Vector2i(1080, 1500)
	DisplayServer.window_set_size(Vector2i(1080, 1500))
	var db := DB.new()
	var bg := ColorRect.new()
	bg.color = Color(0.045, 0.075, 0.13)
	bg.size = Vector2(1080, 1500)
	root.add_child(bg)
	var ids: Array = db.item_ids
	var cols := 5
	var cell := Vector2(216, 210)
	for mode in range(2):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_2D
		mm.use_colors = true
		mm.use_custom_data = true
		var q := QuadMesh.new()
		q.size = Vector2(38, 38) * (3.4 if mode == 0 else 1.0)
		mm.mesh = q
		mm.instance_count = ids.size()
		var mi := MultiMeshInstance2D.new()
		mi.multimesh = mm
		var sh := Shader.new()
		sh.code = Shaders.items_v2()
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("iso_amt", 1.0)
		mi.material = mat
		root.add_child(mi)
		for i in range(ids.size()):
			var id: String = ids[i]
			var it: Dictionary = db.items[id]
			var c := Vector2((i % cols) * cell.x + cell.x * 0.5, int(i / cols) * cell.y + cell.y * 0.42)
			if mode == 1:
				# tamaño real del juego, abajo a la derecha de cada celda
				c += Vector2(78, 56)
			mm.set_instance_transform_2d(i, Transform2D(0.0, c))
			mm.set_instance_color(i, Color.html(str(it["color"])))
			mm.set_instance_custom_data(i, Color(0, 0, float(K.SHAPE_IDS.get(str(it["shape"]), 0)), 0))
			if mode == 0:
				var l := Label.new()
				l.text = str(it["name"])
				l.add_theme_font_size_override("font_size", 20)
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				l.size = Vector2(cell.x, 30)
				l.position = Vector2((i % cols) * cell.x, int(i / cols) * cell.y + cell.y * 0.80)
				root.add_child(l)

func _process(_d: float) -> bool:
	frames += 1
	if frames == 8:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
		var img := root.get_texture().get_image()
		img.save_png(OUT + "/objetos.png")
		print("DISENO hoja de objetos %dx%d" % [img.get_width(), img.get_height()])
		return true
	return false
