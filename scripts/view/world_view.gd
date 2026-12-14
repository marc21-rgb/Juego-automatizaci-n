class_name WorldView
extends Node2D
## Dibujado del mundo (isométrico o cenital), cámara y entrada táctil.
## Lo estático se dibuja en trozos (chunks) que solo se redibujan al editar.

signal sim_event(e: Dictionary)
signal message(text: String, kind: String)
signal selection_changed
signal tool_changed
signal view_changed

enum Tool { NONE, BUILD, BELT, DEMOLISH, COPY, PASTE }

const BG := Color(0.02, 0.035, 0.075)
const NEON := Color(0.24, 0.88, 1.0)
const GOOD := Color(0.25, 1.0, 0.6)
const BAD := Color(1.0, 0.3, 0.35)
const TIER_COL := [Color.WHITE, Color(0.24, 0.8, 1.0), Color(0.45, 1.0, 0.55), Color(1.0, 0.45, 0.85), Color(0.7, 0.55, 1.0), Color(0.7, 0.55, 1.0), Color(0.9, 0.9, 0.4)]
const PHASE_COL := ["#3de0ff", "#4dffa0", "#ffe14d", "#ff9a3d", "#ff4d8d", "#b46bff", "#8fd0ff", "#ffffff"]
const SMOKE_TYPES := {"burner": true, "smelter": true, "steel_foundry": true, "coal_generator": true, "refinery": true}
const KIND_COL := {"extractor": "#ffb03d", "processor": "#3de0ff", "generator": "#ffe14d", "logistics": "#9b7bff", "base": "#ffffff"}

var sim: Sim
var runner: SimRunner
var iso: bool = true
var zoom: float = 1.0
var cam: Vector2 = Vector2.ZERO
var t_anim: float = 0.0

# herramientas
var tool: int = Tool.NONE
var tool_type: String = ""
var tool_rot: int = 0
var ghost_tile: Vector2i = Vector2i(100, 100)
var path_tiles: Array = []
var demo_tiles: Array = []
var copy_a: Vector2i = Vector2i.ZERO
var copy_b: Vector2i = Vector2i.ZERO
var blueprint: Dictionary = {}
var bp_turns: int = 0
var selected_tile: Vector2i = Vector2i(-1, -1)
var selected_bld: int = -1
var gather_tile: Vector2i = Vector2i(-1, -1)
var hint_on: bool = true
var ui_blocks: Callable
## Diseño v2 (objetos con volumen, cintas animadas, máquinas con movimiento). Solo la escena de muestra lo activa.
var design_v2: bool = false
var fixed_dt: float = 0.0          # >0: reloj determinista (capturas y animación de muestra)
var alpha_override: float = -1.0   # >=0: fuerza la interpolación (muestra)
var build_anim: Dictionary = {}
var machines_fx: DrawNode
var belt_mat: ShaderMaterial
var glow_mat: ShaderMaterial
var alerts: Array = []

# capas
var terrain: DrawNode
var nodes_layer: DrawNode
var light_node: DrawNode
var overlay: DrawNode
var belt_nodes: Dictionary = {}
var bld_nodes: Dictionary = {}
var items_mm: MultiMeshInstance2D
var glow_mm: MultiMeshInstance2D
var item_mat: ShaderMaterial
var light_tex: ImageTexture
var light_img: Image
var flow_tex: ImageTexture
var _flow_up: float = 0.0
var _belt_cycle: Array = []
var _belt_cycle_i: int = 0
var _flow_timer: float = 0.0
var _alert_timer: float = 0.0
var fx: Array = []
var forest_list: Array = []
var _tex_dirty: bool = false

# entrada
var touches: Dictionary = {}
var touch_mode: bool = false
var press_pos: Vector2 = Vector2.ZERO
var press_moved: bool = false
var multi_used: bool = false
var pinch_dist: float = 0.0
var pinch_start: float = 0.0
var pinch_zooming: bool = false
var pinch_center: Vector2 = Vector2.ZERO
var ignored: Dictionary = {}
var mouse_down: bool = false
var pan_mouse: bool = false

func setup(p_sim: Sim, p_runner: SimRunner) -> void:
	sim = p_sim
	runner = p_runner
	runner.ticked.connect(_on_ticked)
	_build_layers()
	forest_list = []
	for t in range(K.N * K.N):
		if sim.forest[t] == 1:
			forest_list.append(t)
	center_on_base()
	_refresh_all()

func replace_sim(p_sim: Sim) -> void:
	sim = p_sim
	forest_list = []
	for t in range(K.N * K.N):
		if sim.forest[t] == 1:
			forest_list.append(t)
	selected_bld = -1
	cancel_tool()
	sim.set_iso(iso)
	sim.dirty_all = true
	center_on_base()
	_refresh_all()

# =====================================================================
# Proyección
# =====================================================================
func gp(gx: float, gy: float) -> Vector2:
	if iso:
		return Vector2((gx - gy) * 32.0, (gx + gy) * 16.0)
	return Vector2(gx, gy) * K.TOP_TILE

func gpv(g: Vector2) -> Vector2:
	return gp(g.x, g.y)

func to_grid(p: Vector2) -> Vector2:
	if iso:
		return Vector2((p.x / 32.0 + p.y / 16.0) * 0.5, (p.y / 16.0 - p.x / 32.0) * 0.5)
	return p / K.TOP_TILE

func screen_to_tile(sp: Vector2) -> Vector2i:
	var local := (sp - position) / zoom
	var g := to_grid(local)
	return Vector2i(int(floorf(g.x)), int(floorf(g.y)))

func lift(h: float) -> Vector2:
	return Vector2(0, -h) if iso else Vector2.ZERO

func set_iso_mode(v: bool) -> void:
	if v == iso:
		return
	runner.sync()
	var g := to_grid(cam)
	iso = v
	sim.set_iso(v)
	cam = gpv(g)
	sim.dirty_all = true
	_refresh_all()
	view_changed.emit()

func _refresh_all() -> void:
	terrain.queue_redraw()
	nodes_layer.queue_redraw()
	light_node.queue_redraw()
	for k in belt_nodes:
		belt_nodes[k].queue_redraw()
		bld_nodes[k].queue_redraw()
	apply_camera()

# =====================================================================
# Capas
# =====================================================================
func _build_layers() -> void:
	terrain = _dn(-30, _draw_terrain)
	terrain.prof_key = "dibujo_terreno"
	light_node = _dn(-20, _draw_light)
	nodes_layer = _dn(-10, _draw_nodes)
	nodes_layer.prof_key = "dibujo_yacimientos"
	var cn := K.N / K.CHUNK
	var order: Array = []
	for cy in range(cn):
		for cx in range(cn):
			order.append(Vector2i(cx, cy))
	# trozos de cinta por diagonales: el de delante se dibuja después
	order.sort_custom(func(a, b): return (a.x + a.y) < (b.x + b.y))
	for v in order:
		var cx: int = v.x
		var cy: int = v.y
		var key := cx * 100 + cy
		var bn := _dn(0, _draw_belt_chunk.bind(cx, cy))
		bn.prof_key = "dibujo_cintas"
		if design_v2:
			bn.material = _get_belt_mat()
		belt_nodes[key] = bn
		var un := _dn(20 + cx + cy, _draw_bld_chunk.bind(cx, cy))
		un.prof_key = "dibujo_edificios"
		bld_nodes[key] = un
	# objetos de cinta
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(38, 38) if design_v2 else Vector2(15, 15)
	mm.mesh = q
	mm.instance_count = Sim.MAX_RENDER_ITEMS
	mm.visible_instance_count = 0
	items_mm = MultiMeshInstance2D.new()
	items_mm.multimesh = mm
	var sh := Shader.new()
	sh.code = Shaders.items_v2() if design_v2 else Shaders.ITEMS
	item_mat = ShaderMaterial.new()
	item_mat.shader = sh
	items_mm.material = item_mat
	items_mm.z_index = 10
	add_child(items_mm)
	# sin recorte por visibilidad: el rectángulo del MultiMesh se calcularía con datos viejos
	RenderingServer.canvas_item_set_custom_rect(items_mm.get_canvas_item(), true, Rect2(-40000, -40000, 80000, 80000))
	# brillos de máquinas
	var gm := MultiMesh.new()
	gm.transform_format = MultiMesh.TRANSFORM_2D
	gm.use_colors = true
	gm.use_custom_data = true
	var gq := QuadMesh.new()
	gq.size = Vector2(1, 1)
	gm.mesh = gq
	gm.instance_count = 1024
	gm.visible_instance_count = 0
	glow_mm = MultiMeshInstance2D.new()
	glow_mm.multimesh = gm
	var gs := Shader.new()
	gs.code = Shaders.GLOW_V2 if design_v2 else Shaders.GLOW
	var gmat := ShaderMaterial.new()
	gmat.shader = gs
	glow_mm.material = gmat
	glow_mat = gmat
	glow_mm.z_index = 50
	add_child(glow_mm)
	RenderingServer.canvas_item_set_custom_rect(glow_mm.get_canvas_item(), true, Rect2(-40000, -40000, 80000, 80000))
	if design_v2:
		machines_fx = _dn(45, _draw_machines_fx)
		machines_fx.prof_key = "dibujo_maquinas_animadas"
	overlay = _dn(70, _draw_overlay)
	overlay.prof_key = "dibujo_superposicion"
	# luz
	light_img = Image.create(K.N, K.N, false, Image.FORMAT_RGBA8)
	light_img.fill(Color(0.016, 0.03, 0.07, 0.9))
	light_tex = ImageTexture.create_from_image(light_img)

func _get_belt_mat() -> ShaderMaterial:
	if belt_mat == null:
		var bs := Shader.new()
		bs.code = Shaders.BELT_V2
		belt_mat = ShaderMaterial.new()
		belt_mat.shader = bs
		var fi := Image.create(K.N, K.N, false, Image.FORMAT_L8)
		flow_tex = ImageTexture.create_from_image(fi)
		belt_mat.set_shader_parameter("flow_tex", flow_tex)
	return belt_mat

func _dn(z: int, fn: Callable) -> DrawNode:
	var n := DrawNode.new()
	n.z_index = z
	n.draw_fn = fn
	add_child(n)
	return n

# =====================================================================
# Cámara
# =====================================================================
func center_on_base() -> void:
	var b: Bld = sim.blds.get(sim.base_id)
	if b != null:
		cam = gpv(b.center_grid())
	else:
		cam = gp(100, 100)
	apply_camera()

func apply_camera() -> void:
	var vs := get_viewport_rect().size
	var lo := gp(0, 0)
	var hi := gp(K.N, K.N)
	var a := gp(K.N, 0)
	var b := gp(0, K.N)
	var minp := Vector2(minf(minf(lo.x, hi.x), minf(a.x, b.x)), minf(minf(lo.y, hi.y), minf(a.y, b.y)))
	var maxp := Vector2(maxf(maxf(lo.x, hi.x), maxf(a.x, b.x)), maxf(maxf(lo.y, hi.y), maxf(a.y, b.y)))
	cam = cam.clamp(minp, maxp)
	scale = Vector2(zoom, zoom)
	position = vs * 0.5 - cam * zoom

func set_zoom_at(new_zoom: float, screen_pt: Vector2) -> void:
	new_zoom = clampf(new_zoom, 0.3, 2.6)
	var before := (screen_pt - position) / zoom
	zoom = new_zoom
	position = screen_pt - before * zoom
	cam = (get_viewport_rect().size * 0.5 - position) / zoom
	apply_camera()

func focus_tile(t: Vector2i, smooth: bool = false) -> void:
	var target := gp(t.x + 0.5, t.y + 0.5)
	if not smooth:
		cam = target
		apply_camera()
		return
	var from := cam
	var tw := create_tween()
	tw.tween_method(func(f: float) -> void:
		cam = from.lerp(target, f)
		apply_camera(), 0.0, 1.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

# =====================================================================
# Dibujado: terreno y yacimientos
# =====================================================================
func _poly(ci, pts: Array, col: Color) -> void:
	var arr := PackedVector2Array()
	for p in pts:
		arr.append(p)
	ci.draw_colored_polygon(arr, col)

func _loop(ci, pts: Array, col: Color, w: float) -> void:
	var arr := PackedVector2Array()
	for p in pts:
		arr.append(p)
	arr.append(pts[0])
	ci.draw_polyline(arr, col, w, true)

func _tile_pts(x: float, y: float, w: float = 1.0, h: float = 1.0) -> Array:
	return [gp(x, y), gp(x + w, y), gp(x + w, y + h), gp(x, y + h)]

func _draw_terrain(node) -> void:
	var ci := Batch.new()
	_body_terrain(ci)
	ci.flush(node, node.keep)

func _body_terrain(ci) -> void:
	_poly(ci, _tile_pts(0, 0, K.N, K.N), BG)
	if design_v2:
		# variación suave del suelo por bloques de 2x2 y piedrecitas sueltas (siempre igual: semilla fija)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7331
		for by in range(0, K.N, 2):
			for bx in range(0, K.N, 2):
				var r := rng.randf()
				if r < 0.28:
					_poly(ci, _tile_pts(bx, by, 2, 2), Color(0.09, 0.16, 0.26, 0.10 + 0.08 * r))
				elif r > 0.9:
					_poly(ci, _tile_pts(bx, by, 2, 2), Color(0.0, 0.0, 0.0, 0.14))
		for i in range(2600):
			var px := rng.randf() * K.N
			var py := rng.randf() * K.N
			var pc := gp(px, py)
			var rr := 1.0 + rng.randf() * 1.6
			_poly(ci, [pc + Vector2(-rr * 2.0, 0), pc + Vector2(0, -rr), pc + Vector2(rr * 2.0, 0), pc + Vector2(0, rr)], Color(0.35, 0.5, 0.65, 0.07 + rng.randf() * 0.08))
	for i in range(K.N + 1):
		var a := 0.055
		if i % 10 == 0:
			a = 0.13
		var c := Color(0.24, 0.88, 1.0, a)
		ci.draw_line(gp(i, 0), gp(i, K.N), c, 1.0)
		ci.draw_line(gp(0, i), gp(K.N, i), c, 1.0)
	_loop(ci, _tile_pts(0, 0, K.N, K.N), Color(0.24, 0.88, 1.0, 0.45), 3.0)

func _draw_light(ci) -> void:
	if iso:
		ci.draw_set_transform_matrix(Transform2D(Vector2(32, 16), Vector2(-32, 16), Vector2.ZERO))
	else:
		ci.draw_set_transform_matrix(Transform2D(Vector2(K.TOP_TILE, 0), Vector2(0, K.TOP_TILE), Vector2.ZERO))
	ci.draw_texture_rect(light_tex, Rect2(0, 0, K.N, K.N), false)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)

func _glyph(ci, c: Vector2, shape: String, r: float, col: Color) -> void:
	match shape:
		"square":
			_poly(ci, [c + Vector2(-r, -r), c + Vector2(r, -r), c + Vector2(r, r), c + Vector2(-r, r)], col)
		"circle":
			ci.draw_circle(c, r, col)
		"hexagon":
			var pts := []
			for i in range(6):
				pts.append(c + Vector2(cos(i * PI / 3.0), sin(i * PI / 3.0)) * r)
			_poly(ci, pts, col)
		"diamond":
			_poly(ci, [c + Vector2(0, -r * 1.2), c + Vector2(r, 0), c + Vector2(0, r * 1.2), c + Vector2(-r, 0)], col)
		"drop":
			ci.draw_circle(c + Vector2(0, r * 0.3), r * 0.75, col)
			_poly(ci, [c + Vector2(0, -r * 1.2), c + Vector2(r * 0.7, r * 0.2), c + Vector2(-r * 0.7, r * 0.2)], col)
		"triangle":
			_poly(ci, [c + Vector2(0, -r), c + Vector2(r, r * 0.8), c + Vector2(-r, r * 0.8)], col)
		_:
			ci.draw_circle(c, r, col)

func _draw_nodes(node) -> void:
	var ci := Batch.new()
	_body_nodes(ci)
	ci.flush(node, node.keep)

func _body_nodes(ci) -> void:
	for n in sim.nodes:
		var res: String = n["res"]
		var col := sim.db.item_color(res)
		var x: float = float(n["x"]) - 1.0
		var y: float = float(n["y"]) - 1.0
		_poly(ci, _tile_pts(x, y, 3, 3), Color(col.r, col.g, col.b, 0.14))
		_loop(ci, _tile_pts(x + 0.05, y + 0.05, 2.9, 2.9), Color(col.r, col.g, col.b, 0.55), 1.5)
		var c := gp(float(n["x"]) + 0.5, float(n["y"]) + 0.5)
		_glyph(ci, c, str(sim.db.items[res]["shape"]), 9.0 if iso else 12.0, Color(col.r, col.g, col.b, 0.9))
		var dots := 1 if n["purity"] == "low" else (2 if n["purity"] == "normal" else 3)
		for i in range(dots):
			ci.draw_circle(c + Vector2((i - (dots - 1) * 0.5) * 7.0, 15.0 if iso else 20.0), 2.2, Color(1, 1, 1, 0.8))
	var green := Color("#7ddc6a")  # árboles: verde fijo (la madera en cinta es marrón)
	for t in forest_list:
		var x: int = t % K.N
		var y: int = t / K.N
		var c := gp(x + 0.5, y + 0.5)
		var h := 15.0 if iso else 16.0
		_poly(ci, [c + Vector2(0, -h), c + Vector2(8, 3), c + Vector2(-8, 3)], Color(green.r, green.g, green.b, 0.55))
		_poly(ci, [c + Vector2(0, -h * 0.55), c + Vector2(10, 7), c + Vector2(-10, 7)], Color(green.r * 0.7, green.g * 0.8, green.b * 0.7, 0.7))

# =====================================================================
# Dibujado: cintas
# =====================================================================
func _belt_at(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= K.N or y >= K.N:
		return 0
	return sim.b_kind[y * K.N + x]

func _entry_dir(x: int, y: int, d: int) -> int:
	var bx: int = x - int(K.DX[d])
	var by: int = y - int(K.DY[d])
	if _belt_at(bx, by) != 0 and sim.b_dir[by * K.N + bx] == d:
		return d
	for s in [(d + 1) % 4, (d + 3) % 4]:
		var sx: int = x + int(K.DX[s])
		var sy: int = y + int(K.DY[s])
		if _belt_at(sx, sy) != 0 and sim.b_dir[sy * K.N + sx] == (s + 2) % 4:
			return (s + 2) % 4
	return d

func _strip(ci, a: Vector2, b: Vector2, pd: Vector2, hw: float, fill: Color, edge: Color) -> void:
	var p0 := gpv(a + pd * hw)
	var p1 := gpv(b + pd * hw)
	var p2 := gpv(b - pd * hw)
	var p3 := gpv(a - pd * hw)
	ci.draw_colored_polygon(PackedVector2Array([p0, p1, p2, p3]), fill)
	ci.draw_line(p0, p1, edge, 1.3)
	ci.draw_line(p3, p2, edge, 1.3)

## Mitad de cinta en 3D: sombra en el suelo, bancada con altura, raíles a los lados y banda (con UV para el shader).
const BELT_H := 7.0
const RAIL_H := 9.5
func _belt_tile_3d(ci: Batch, c: Vector2, ef: Vector2, ep: Vector2, f: Vector2, p: Vector2, hw: float, tier: Color, flow: float, kind: int) -> void:
	var lb := lift(BELT_H)
	var lr := lift(RAIL_H)
	# laterales: brazos de entrada y salida y los lados cerrados del cuadrado central
	var walls: Array = []   # [punto a, punto b, normal hacia fuera] en casillas
	for sgn in [1.0, -1.0]:
		walls.append([c - ef * 0.5 + ep * hw * sgn, c - ef * hw + ep * hw * sgn, ep * sgn])
		walls.append([c + f * hw + p * hw * sgn, c + f * 0.5 + p * hw * sgn, p * sgn])
	for n in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		if n.is_equal_approx(f) or n.is_equal_approx(-ef):
			continue
		var t := Vector2(-n.y, n.x)
		walls.append([c + n * hw + t * hw, c + n * hw - t * hw, n])
	# sombra suave en el suelo
	var so := gpv(Vector2(0.07, 0.07)) - gpv(Vector2.ZERO)
	for arm in [[c - ef * 0.5, c + ef * hw, ep], [c - f * hw, c + f * 0.5, p]]:
		var aa: Vector2 = arm[0]
		var bb: Vector2 = arm[1]
		var pp: Vector2 = arm[2] * (hw + 0.05)
		ci.draw_colored_polygon(PackedVector2Array([gpv(aa + pp) + so, gpv(bb + pp) + so, gpv(bb - pp) + so, gpv(aa - pp) + so]), Color(0, 0, 0, 0.3))
	var metal := Color(0.13, 0.17, 0.24).lerp(tier, 0.12)
	var back_c := Color(metal.r * 0.7, metal.g * 0.7, metal.b * 0.7, 1.0)
	var front_c := Color(metal.r * 1.35, metal.g * 1.35, metal.b * 1.35, 1.0)
	var front_w: Array = []
	for w in walls:
		var n2: Vector2 = w[2]
		var q0 := gpv(w[0])
		var q1 := gpv(w[1])
		if (gpv(n2) - gpv(Vector2.ZERO)).y > 0.0:
			front_w.append([q0, q1])
		else:
			ci.draw_colored_polygon(PackedVector2Array([q0, q1, q1 + lr, q0 + lr]), back_c)
	# banda: brazo de entrada hasta pasado el centro y brazo de salida desde antes del centro (cubren el cuadrado)
	var cls := float(kind - 1) * 2.0
	var col := Color(tier.r, tier.g, tier.b, flow)
	var e_a := c - ef * 0.5
	var e_b := c + ef * hw
	ci.quad_uv(PackedVector2Array([gpv(e_a + ep * hw) + lb, gpv(e_b + ep * hw) + lb, gpv(e_b - ep * hw) + lb, gpv(e_a - ep * hw) + lb]), PackedVector2Array([Vector2(0.0, cls), Vector2(0.5 + hw, cls), Vector2(0.5 + hw, cls + 1.0), Vector2(0.0, cls + 1.0)]), col)
	var x_a := c - f * hw
	var x_b := c + f * 0.5
	ci.quad_uv(PackedVector2Array([gpv(x_a + p * hw) + lb, gpv(x_b + p * hw) + lb, gpv(x_b - p * hw) + lb, gpv(x_a - p * hw) + lb]), PackedVector2Array([Vector2(0.5 - hw, cls), Vector2(1.0, cls), Vector2(1.0, cls + 1.0), Vector2(0.5 - hw, cls + 1.0)]), col)
	for fw in front_w:
		var r0: Vector2 = fw[0]
		var r1: Vector2 = fw[1]
		ci.draw_colored_polygon(PackedVector2Array([r0, r1, r1 + lr, r0 + lr]), front_c)
		ci.draw_line(r0 + lift(1.0), r1 + lift(1.0), Color(0, 0, 0, 0.45), 2.0)
	# raíles encima de los laterales
	var rail_b := Color(tier.r * 0.7, tier.g * 0.7, tier.b * 0.7, 0.9)
	var rail_f := Color(tier.r, tier.g, tier.b, 0.95)
	for w in walls:
		var n3: Vector2 = w[2]
		var front := (gpv(n3) - gpv(Vector2.ZERO)).y > 0.0
		ci.draw_line(gpv(w[0]) + lr, gpv(w[1]) + lr, rail_f if front else rail_b, 1.8 if front else 1.4)

## Tapa del extremo de una cinta (solo si mira hacia la cámara).
func _belt_cap(ci, e: Vector2, n: Vector2, pd: Vector2, hw: float, tier: Color) -> void:
	if (gpv(n) - gpv(Vector2.ZERO)).y <= 0.0 or not iso:
		return
	var p0 := gpv(e + pd * hw)
	var p1 := gpv(e - pd * hw)
	var metal := Color(0.13, 0.17, 0.24).lerp(tier, 0.12)
	ci.draw_colored_polygon(PackedVector2Array([p0, p1, p1 + lift(BELT_H), p0 + lift(BELT_H)]), Color(metal.r * 1.15, metal.g * 1.15, metal.b * 1.15, 1.0))
	# rodillo
	ci.draw_line(p0 + lift(BELT_H), p1 + lift(BELT_H), Color(0.75, 0.82, 0.9, 0.9), 2.2)

## Flecha de puerto en el borde entre cinta y edificio (e: punto del borde, f: sentido, p: perpendicular).
func _port(ci, e: Vector2, f: Vector2, p: Vector2, col: Color) -> void:
	var l := lift(RAIL_H + 1.0)
	var tip := gpv(e + f * 0.06) + l
	var a := gpv(e - f * 0.22 + p * 0.3) + l
	var b := gpv(e - f * 0.22 - p * 0.3) + l
	var m := gpv(e - f * 0.1) + l
	ci.draw_colored_polygon(PackedVector2Array([tip, a, m, b]), col)

func draw_belt_tile(ci, x: int, y: int, kind: int, d: int, flow: float, alpha: float = 1.0, entry: int = -1) -> void:
	var c := Vector2(x + 0.5, y + 0.5)
	if design_v2 and kind <= 3 and ci is Batch and ci.use_uv:
		var f0 := Vector2(K.DX[d], K.DY[d])
		var p0v := Vector2(-f0.y, f0.x)
		var e0 := entry if entry >= 0 else _entry_dir(x, y, d)
		var ef0 := Vector2(K.DX[e0], K.DY[e0])
		var ep0 := Vector2(-ef0.y, ef0.x)
		var tier: Color = TIER_COL[kind]
		var g0 := clampf(flow / 3.0, 0.0, 1.0)
		_belt_tile_3d(ci, c, ef0, ep0, f0, p0v, 0.32, tier, g0, kind)
		# tapas en los extremos sueltos
		if _belt_at(x + int(K.DX[d]), y + int(K.DY[d])) == 0:
			_belt_cap(ci, c + f0 * 0.5, f0, p0v, 0.32, tier)
		if _belt_at(x - int(K.DX[e0]), y - int(K.DY[e0])) == 0:
			_belt_cap(ci, c - ef0 * 0.5, -ef0, ep0, 0.32, tier)
		# puertos: flecha ámbar donde la cinta entra en un edificio y verde donde sale de él
		var fx_ := x + int(K.DX[d])
		var fy_ := y + int(K.DY[d])
		if fx_ >= 0 and fy_ >= 0 and fx_ < K.N and fy_ < K.N and sim.occ[fy_ * K.N + fx_] != 0:
			_port(ci, c + f0 * 0.5, f0, p0v, Color(1.0, 0.78, 0.25))
		var bx_ := x - int(K.DX[e0])
		var by_ := y - int(K.DY[e0])
		if bx_ >= 0 and by_ >= 0 and bx_ < K.N and by_ < K.N and sim.occ[by_ * K.N + bx_] != 0:
			_port(ci, c - ef0 * 0.5, ef0, ep0, Color(0.35, 1.0, 0.6))
		return
	var edge: Color = TIER_COL[kind]
	var g := clampf(flow / 3.0, 0.0, 1.0)
	var fill := Color(0.06, 0.1, 0.17).lerp(Color(edge.r * 0.55, edge.g * 0.55, edge.b * 0.55), g * 0.7)
	fill.a = alpha
	edge = Color(edge.r, edge.g, edge.b, (0.5 + 0.5 * g) * alpha)
	if kind <= 3:
		var f := Vector2(K.DX[d], K.DY[d])
		var p := Vector2(-f.y, f.x)
		var e := entry if entry >= 0 else _entry_dir(x, y, d)
		var ef := Vector2(K.DX[e], K.DY[e])
		var ep := Vector2(-ef.y, ef.x)
		_strip(ci, c, c + f * 0.5, p, 0.32, fill, edge)
		_strip(ci, c - ef * 0.5, c, ep, 0.32, fill, edge)
		var ar := edge
		ar.a = 0.75 * alpha
		_poly(ci, [gpv(c + f * 0.2), gpv(c - f * 0.1 + p * 0.14), gpv(c - f * 0.1 - p * 0.14)], ar)
		return
	if design_v2 and iso:
		var tcol: Color = TIER_COL[kind]
		var top := _prism(ci, x + 0.12, y + 0.12, 0.76, 0.76, 0.0, BELT_H, tcol, alpha, 0.5)
		var col_l := Color(tcol.r, tcol.g, tcol.b, alpha)
		var lb := lift(BELT_H)
		if kind == K.KIND_SPLIT:
			for dd in range(4):
				var f4 := Vector2(K.DX[dd], K.DY[dd])
				ci.draw_line(top, gpv(c + f4 * 0.32) + lb, col_l, 2.2)
		elif kind == K.KIND_MERGE:
			var f5 := Vector2(K.DX[d], K.DY[d])
			var p5 := Vector2(-f5.y, f5.x)
			ci.draw_line(gpv(c - f5 * 0.3 + p5 * 0.25) + lb, top, col_l, 2.2)
			ci.draw_line(gpv(c - f5 * 0.3 - p5 * 0.25) + lb, top, col_l, 2.2)
			ci.draw_line(top, gpv(c + f5 * 0.34) + lb, col_l, 2.2)
		else:
			ci.draw_line(gpv(c + Vector2(-0.3, 0)) + lb, gpv(c + Vector2(0.3, 0)) + lb, col_l, 2.2)
			ci.draw_line(gpv(c + Vector2(0, -0.3)) + lb, gpv(c + Vector2(0, 0.3)) + lb, col_l, 2.2)
		return
	_poly(ci, _tile_pts(x + 0.12, y + 0.12, 0.76, 0.76), fill)
	_loop(ci, _tile_pts(x + 0.12, y + 0.12, 0.76, 0.76), edge, 1.6)
	var col := Color(edge.r, edge.g, edge.b, alpha)
	if kind == K.KIND_SPLIT:
		for dd in range(4):
			var f2 := Vector2(K.DX[dd], K.DY[dd])
			ci.draw_line(gpv(c), gpv(c + f2 * 0.32), col, 1.8)
	elif kind == K.KIND_MERGE:
		var f3 := Vector2(K.DX[d], K.DY[d])
		var p3 := Vector2(-f3.y, f3.x)
		ci.draw_line(gpv(c - f3 * 0.3 + p3 * 0.25), gpv(c), col, 1.8)
		ci.draw_line(gpv(c - f3 * 0.3 - p3 * 0.25), gpv(c), col, 1.8)
		ci.draw_line(gpv(c), gpv(c + f3 * 0.34), col, 1.8)
	else:
		ci.draw_line(gpv(c + Vector2(-0.3, 0)), gpv(c + Vector2(0.3, 0)), col, 1.8)
		ci.draw_line(gpv(c + Vector2(0, -0.3)), gpv(c + Vector2(0, 0.3)), col, 1.8)

func _draw_belt_chunk(node, cx: int, cy: int) -> void:
	var ci := Batch.new()
	ci.use_uv = design_v2
	_body_belt_chunk(ci, cx, cy)
	ci.flush(node, node.keep)

func _body_belt_chunk(ci, cx: int, cy: int) -> void:
	var x0 := cx * K.CHUNK
	var y0 := cy * K.CHUNK
	# por diagonales (x + y): lo de delante se dibuja después y tapa bien lo de detrás
	for sd in range(0, 2 * K.CHUNK - 1):
		for dx in range(maxi(0, sd - K.CHUNK + 1), mini(sd, K.CHUNK - 1) + 1):
			var x := x0 + dx
			var y := y0 + sd - dx
			var t := y * K.N + x
			var k: int = sim.b_kind[t]
			if k != 0:
				draw_belt_tile(ci, x, y, k, sim.b_dir[t], sim.b_flow[t])

# =====================================================================
# Dibujado: edificios
# =====================================================================
func building_color(type: String) -> Color:
	var bd: Dictionary = sim.db.buildings[type]
	if bd.has("color"):
		return Color.html(str(bd["color"]))
	return Color.html(str(KIND_COL.get(bd["kind"], "#3de0ff")))

func draw_box(ci, x: float, y: float, s: float, h: float, accent: Color, alpha: float = 1.0) -> Vector2:
	var l := lift(h)
	var pa := gp(x, y)
	var pb := gp(x + s, y)
	var pc := gp(x + s, y + s)
	var pd := gp(x, y + s)
	var top := Color(0.05, 0.09, 0.17, 0.97 * alpha).lerp(Color(accent.r * 0.35, accent.g * 0.35, accent.b * 0.35, 0.97 * alpha), 0.35)
	if iso:
		var side1 := Color(0.03, 0.055, 0.11, alpha)
		var side2 := Color(0.025, 0.045, 0.09, alpha)
		ci.draw_colored_polygon(PackedVector2Array([pb, pc, pc + l, pb + l]), side1)
		ci.draw_colored_polygon(PackedVector2Array([pd, pc, pc + l, pd + l]), side2)
	ci.draw_colored_polygon(PackedVector2Array([pa + l, pb + l, pc + l, pd + l]), top)
	var edge := Color(accent.r, accent.g, accent.b, 0.95 * alpha)
	ci.draw_polyline(PackedVector2Array([pa + l, pb + l, pc + l, pd + l, pa + l]), edge, 1.8, true)
	if iso:
		ci.draw_line(pb, pb + l, Color(edge.r, edge.g, edge.b, 0.5 * alpha), 1.2)
		ci.draw_line(pc, pc + l, edge, 1.5)
		ci.draw_line(pd, pd + l, Color(edge.r, edge.g, edge.b, 0.5 * alpha), 1.2)
		ci.draw_line(pb, pc, Color(edge.r, edge.g, edge.b, 0.55 * alpha), 1.2)
		ci.draw_line(pd, pc, Color(edge.r, edge.g, edge.b, 0.55 * alpha), 1.2)
	return gp(x + s * 0.5, y + s * 0.5) + l

func _pl(ci, c: Vector2, pts: Array, col: Color, w: float = 1.8) -> void:
	var arr := PackedVector2Array()
	for p in pts:
		arr.append(c + p)
	ci.draw_polyline(arr, col, w, true)

func draw_icon(ci, c: Vector2, type: String, r: float, col: Color) -> void:
	match type:
		"miner_mk1", "miner_mk2":
			_pl(ci, c, [Vector2(-r, -r * 0.6), Vector2(r, -r * 0.6), Vector2(0, r * 0.9), Vector2(-r, -r * 0.6)], col)
			ci.draw_circle(c + Vector2(0, -r * 0.1), r * 0.25, col)
			if type == "miner_mk2":
				ci.draw_circle(c + Vector2(0, -r * 0.1), r * 0.5, Color(col.r, col.g, col.b, 0.35))
		"woodcutter":
			_pl(ci, c, [Vector2(0, -r), Vector2(r * 0.8, r * 0.3), Vector2(-r * 0.8, r * 0.3), Vector2(0, -r)], col)
			ci.draw_line(c + Vector2(0, r * 0.3), c + Vector2(0, r * 0.9), col, 2.0)
		"burner", "smelter":
			_pl(ci, c, [Vector2(0, -r), Vector2(r * 0.7, r * 0.1), Vector2(r * 0.35, r * 0.9), Vector2(-r * 0.35, r * 0.9), Vector2(-r * 0.7, r * 0.1), Vector2(0, -r)], col)
		"coal_generator":
			_pl(ci, c, [Vector2(r * 0.2, -r), Vector2(-r * 0.5, r * 0.1), Vector2(0, r * 0.1), Vector2(-r * 0.2, r), Vector2(r * 0.5, -r * 0.1), Vector2(0, -r * 0.1)], col)
		"constructor":
			var pts := []
			for i in range(7):
				pts.append(Vector2(cos(i * PI / 3.0), sin(i * PI / 3.0)) * r)
			_pl(ci, c, pts, col)
			ci.draw_circle(c, r * 0.3, col)
		"assembler":
			_pl(ci, c, [Vector2(-r, -r * 0.6), Vector2(r * 0.2, -r * 0.6), Vector2(r * 0.2, r * 0.5), Vector2(-r, r * 0.5), Vector2(-r, -r * 0.6)], col)
			_pl(ci, c, [Vector2(-r * 0.2, -r * 0.2), Vector2(r, -r * 0.2), Vector2(r, r * 0.9), Vector2(-r * 0.2, r * 0.9), Vector2(-r * 0.2, -r * 0.2)], col)
		"steel_foundry":
			_pl(ci, c, [Vector2(-r, -r * 0.7), Vector2(r, -r * 0.7), Vector2(r * 0.6, r * 0.8), Vector2(-r * 0.6, r * 0.8), Vector2(-r, -r * 0.7)], col)
			ci.draw_line(c + Vector2(-r * 0.5, 0), c + Vector2(r * 0.5, 0), col, 1.5)
		"refinery", "oil_extractor":
			_pl(ci, c, [Vector2(0, -r), Vector2(r * 0.7, r * 0.3), Vector2(r * 0.4, r * 0.85), Vector2(-r * 0.4, r * 0.85), Vector2(-r * 0.7, r * 0.3), Vector2(0, -r)], col)
		"fabricator":
			for ix in [-0.45, 0.45]:
				for iy in [-0.45, 0.45]:
					ci.draw_circle(c + Vector2(ix, iy) * r, r * 0.22, col)
			_pl(ci, c, [Vector2(-r, -r), Vector2(r, -r), Vector2(r, r), Vector2(-r, r), Vector2(-r, -r)], col, 1.2)
		"storage":
			_pl(ci, c, [Vector2(-r, -r * 0.6), Vector2(r, -r * 0.6), Vector2(r, r * 0.7), Vector2(-r, r * 0.7), Vector2(-r, -r * 0.6)], col)
			ci.draw_line(c + Vector2(-r, 0), c + Vector2(r, 0), col, 1.4)
		"base":
			for k in range(3):
				var rr := r * (1.0 - 0.28 * k)
				_pl(ci, c, [Vector2(0, -rr), Vector2(rr, 0), Vector2(0, rr), Vector2(-rr, 0), Vector2(0, -rr)], col, 2.0)
			ci.draw_circle(c, r * 0.12, col)
		_:
			ci.draw_circle(c, r * 0.6, col)

func _draw_bld_chunk(node, cx: int, cy: int) -> void:
	var ci := Batch.new()
	_body_bld_chunk(ci, cx, cy)
	ci.flush(node, node.keep)

func _body_bld_chunk(ci, cx: int, cy: int) -> void:
	var list: Array = []
	for b in sim.blds.values():
		if b.x / K.CHUNK == cx and b.y / K.CHUNK == cy:
			list.append(b)
	list.sort_custom(func(a, b): return (a.x + a.y) < (b.x + b.y))
	for b in list:
		if build_anim.has(b.id):
			continue
		if design_v2 and iso:
			# sombra suave en el suelo, hacia abajo a la derecha
			var sz := float(b.size)
			_poly(ci, _tile_pts(b.x + 0.12, b.y + 0.12, sz + 0.25, sz + 0.25), Color(0, 0, 0, 0.16))
			_poly(ci, _tile_pts(b.x + 0.1, b.y + 0.1, sz + 0.1, sz + 0.1), Color(0, 0, 0, 0.22))
		var col := building_color(b.type)
		if b.type == "base":
			col = Color.html(PHASE_COL[clampi(sim.phase, 0, 7)])
		if b.type == "base" or not design_v2:
			var h: float = 8.0 + 5.0 * b.size
			if b.type == "base":
				h = 10.0 + 3.0 * sim.phase
			var c := draw_box(ci, b.x, b.y, b.size, h if iso else 0.0, col)
			draw_icon(ci, c, b.type, 6.0 * b.size + 3.0 if iso else 10.0 * b.size, col)
		else:
			draw_building(ci, b.type, b.x, b.y, b.size, col)

# =====================================================================
# Superposición: selección, fantasmas, efectos
# =====================================================================
func _tile_diamond(ci, x: float, y: float, s: float, fill: Color, edge: Color) -> void:
	_poly(ci, _tile_pts(x, y, s, s), fill)
	_loop(ci, _tile_pts(x, y, s, s), edge, 2.0)

func _ghost_anchor(type: String) -> Vector2i:
	var s := int(sim.db.buildings[type]["size"])
	return ghost_tile - Vector2i(s / 2, s / 2)

func _draw_overlay(ci) -> void:
	var pulse := 0.5 + 0.5 * sin(t_anim * 5.0)
	# selección
	if selected_bld >= 0 and sim.blds.has(selected_bld):
		var b: Bld = sim.blds[selected_bld]
		_tile_diamond(ci, b.x, b.y, b.size, Color(NEON.r, NEON.g, NEON.b, 0.10 + 0.08 * pulse), Color(NEON.r, NEON.g, NEON.b, 0.9))
	elif selected_tile.x >= 0:
		_tile_diamond(ci, selected_tile.x, selected_tile.y, 1, Color(1, 1, 1, 0.08 + 0.08 * pulse), Color(1, 1, 1, 0.9))
	# recolección
	if sim.gather_item != "" and gather_tile.x >= 0:
		var c := gp(gather_tile.x + 0.5, gather_tile.y + 0.5)
		var col := sim.db.item_color(sim.gather_item)
		ci.draw_arc(c, 16.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(sim.gather_acc, 0.0, 1.0), 24, col, 3.0, true)
	# herramientas
	match tool:
		Tool.BUILD:
			if sim.db.buildings.has(tool_type):
				var s := int(sim.db.buildings[tool_type]["size"])
				var a := _ghost_anchor(tool_type)
				var chk := sim.can_place(tool_type, a.x, a.y)
				var ok: bool = chk["ok"] and sim.can_afford(sim.db.buildings[tool_type]["cost"])
				var col2 := GOOD if ok else BAD
				_tile_diamond(ci, a.x, a.y, s, Color(col2.r, col2.g, col2.b, 0.22), col2)
				if K.KIND_OF.has(tool_type):
					draw_belt_tile(ci, a.x, a.y, int(K.KIND_OF[tool_type]), tool_rot, 0.0, 0.7)
				else:
					draw_building(ci, tool_type, a.x, a.y, s, building_color(tool_type), 0.65)
		Tool.BELT:
			var kind := int(K.KIND_OF.get(tool_type, 1))
			if path_tiles.is_empty():
				var chk2 := sim.can_place_belt(ghost_tile.x, ghost_tile.y)
				var col3 := GOOD if chk2["ok"] else BAD
				_tile_diamond(ci, ghost_tile.x, ghost_tile.y, 1, Color(col3.r, col3.g, col3.b, 0.18), col3)
				draw_belt_tile(ci, ghost_tile.x, ghost_tile.y, kind, tool_rot, 0.0, 0.6, tool_rot)
			else:
				for i in range(path_tiles.size()):
					var p: Vector2i = path_tiles[i]
					var d := tool_rot
					if i < path_tiles.size() - 1:
						d = Sim.dir_between(p, path_tiles[i + 1])
					elif i > 0:
						d = Sim.dir_between(path_tiles[i - 1], p)
					if d < 0:
						d = tool_rot
					var ent := d
					if i > 0:
						var pd := Sim.dir_between(path_tiles[i - 1], p)
						if pd >= 0:
							ent = pd
					var ok2 := bool(sim.can_place_belt(p.x, p.y)["ok"])
					if not ok2:
						_tile_diamond(ci, p.x, p.y, 1, Color(BAD.r, BAD.g, BAD.b, 0.3), BAD)
					else:
						draw_belt_tile(ci, p.x, p.y, kind, d, 0.0, 0.7, ent)
		Tool.DEMOLISH:
			for p in demo_tiles:
				_tile_diamond(ci, p.x, p.y, 1, Color(BAD.r, BAD.g, BAD.b, 0.28), BAD)
		Tool.COPY:
			if press_moved or touches.size() > 0 or mouse_down:
				var ax := mini(copy_a.x, copy_b.x)
				var ay := mini(copy_a.y, copy_b.y)
				var bx := maxi(copy_a.x, copy_b.x)
				var by := maxi(copy_a.y, copy_b.y)
				_tile_diamond(ci, ax, ay, 1, Color(0, 0, 0, 0), Color(0, 0, 0, 0))
				_poly(ci, _tile_pts(ax, ay, bx - ax + 1, by - ay + 1), Color(NEON.r, NEON.g, NEON.b, 0.14))
				_loop(ci, _tile_pts(ax, ay, bx - ax + 1, by - ay + 1), NEON, 2.0)
		Tool.PASTE:
			if not blueprint.is_empty():
				var bp := Sim.blueprint_rotated(blueprint, bp_turns)
				var ox := ghost_tile.x - int(bp["w"]) / 2
				var oy := ghost_tile.y - int(bp["h"]) / 2
				for e in sim.paste_preview(bp, ox, oy):
					var cc2 := GOOD if e["ok"] else BAD
					_tile_diamond(ci, e["x"], e["y"], e["s"], Color(cc2.r, cc2.g, cc2.b, 0.2), cc2)
	# alertas de atasco: solo las que se ven (como mucho 40) y sin texto, que es caro de dibujar
	var vrect := Rect2(-position / zoom, get_viewport_rect().size / zoom).grow(60.0)
	var shown := 0
	for a in alerts:
		if shown >= 40:
			break
		var b2: Bld = sim.blds.get(int(a["id"]))
		if b2 == null:
			continue
		var c2 := gp(b2.x + b2.size * 0.5, b2.y + b2.size * 0.5) + lift(8.0 + 5.0 * b2.size + 18.0)
		if not vrect.has_point(c2):
			continue
		shown += 1
		var r := 9.0 + 3.0 * pulse
		ci.draw_circle(c2, r, Color(BAD.r, BAD.g, BAD.b, 0.85))
		ci.draw_line(c2 + Vector2(0, -5.5), c2 + Vector2(0, 1.5), Color.WHITE, 2.4)
		ci.draw_circle(c2 + Vector2(0, 4.6), 1.4, Color.WHITE)
	# pista del tutorial
	if hint_on:
		var h := hint_target()
		if h.x >= 0:
			var hc := gp(h.x + 0.5, h.y + 0.5) + lift(40.0 + 8.0 * sin(t_anim * 4.0))
			_poly(ci, [hc + Vector2(0, 12), hc + Vector2(10, -4), hc + Vector2(-10, -4)], Color(1, 0.9, 0.3, 0.95))
			ci.draw_line(hc + Vector2(0, -4), hc + Vector2(0, -16), Color(1, 0.9, 0.3, 0.95), 3.0)
	# efectos
	for f in fx:
		var u: float = clampf(float(f["t"]) / float(f["dur"]), 0.0, 1.0)
		var col4: Color = f["col"]
		match str(f["kind"]):
			"ring":
				ci.draw_arc(f["pos"], 10.0 + 70.0 * u, 0.0, TAU, 32, Color(col4.r, col4.g, col4.b, 0.8 * (1.0 - u)), 3.0, true)
			"burst":
				for i in range(8):
					var ang := i * TAU / 8.0
					var d1: Vector2 = f["pos"] + Vector2(cos(ang), sin(ang)) * (6.0 + 30.0 * u)
					var d2: Vector2 = f["pos"] + Vector2(cos(ang), sin(ang)) * (14.0 + 42.0 * u)
					ci.draw_line(d1, d2, Color(col4.r, col4.g, col4.b, 1.0 - u), 2.0)
			"spark":
				var seed_ := int(str(f["text"]))
				for i in range(7):
					var ang2 := float((seed_ + i * 97) % 360) * PI / 180.0
					var sp3: Vector2 = f["pos"] + Vector2(cos(ang2) * 38.0, sin(ang2) * 19.0 - 30.0) * u + Vector2(0, 70.0 * u * u)
					ci.draw_circle(sp3, 2.6 * (1.0 - u) + 0.6, Color(minf(col4.r + 0.4, 1.0), minf(col4.g + 0.4, 1.0), minf(col4.b + 0.4, 1.0), 1.0 - u))
			"rise":
				var rp: Vector2 = f["pos"] + Vector2(0, -46.0 * u * (2.0 - u))
				var rc: Color = f["col"]
				_glyph(ci, rp + Vector2(1.5, 2.5), str(f["text"]), 7.0, Color(0, 0, 0, 0.35 * (1.0 - u)))
				_glyph(ci, rp, str(f["text"]), 7.0, Color(rc.r, rc.g, rc.b, 1.0 - u * u))
			"text":
				var tp: Vector2 = f["pos"] + Vector2(0, -30.0 * u - 10.0)
				ci.draw_string(ThemeDB.fallback_font, tp, str(f["text"]), HORIZONTAL_ALIGNMENT_CENTER, -1, 16, Color(col4.r, col4.g, col4.b, 1.0 - u * u))

func add_fx(kind: String, pos: Vector2, col: Color, text: String = "", dur: float = 0.7) -> void:
	if fx.size() > 40:
		return
	fx.append({"kind": kind, "pos": pos, "col": col, "text": text, "t": 0.0, "dur": dur})

func hint_target() -> Vector2i:
	if sim == null or sim.phase != 0:
		return Vector2i(-1, -1)
	var o := sim.current_objective()
	if o.is_empty():
		return Vector2i(-1, -1)
	var base := Vector2i(100, 100)
	match str(o["id"]):
		"p0_wood", "p0_wc":
			return _nearest_forest(base)
		"p0_miner", "p0_smelter", "p0_constructor":
			var best := Vector2i(-1, -1)
			var bd := 1.0e9
			for n in sim.nodes:
				if n["res"] == "iron_ore" and int(n["miner"]) == -1:
					var d := Vector2(int(n["x"]) - base.x, int(n["y"]) - base.y).length()
					if d < bd:
						bd = d
						best = Vector2i(int(n["x"]), int(n["y"]))
			return best
		"p0_deliver", "p0_belts":
			return Vector2i(100, 100)
	return Vector2i(-1, -1)

func _nearest_forest(from: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	var bd := 1.0e9
	for t in forest_list:
		var d := Vector2(t % K.N - from.x, t / K.N - from.y).length()
		if d < bd:
			bd = d
			best = Vector2i(t % K.N, t / K.N)
	return best

# =====================================================================
# Bucle
# =====================================================================
func _on_ticked() -> void:
	if sim == null:
		return
	var _t0 := Time.get_ticks_usec()
	_on_ticked_body()
	Prof.add("vista_tick", _t0)

func _on_ticked_body() -> void:
	# subir buffers de objetos y brillos
	var mm := items_mm.multimesh
	mm.buffer = sim.item_buf
	mm.visible_instance_count = sim.item_n
	var gm := glow_mm.multimesh
	gm.buffer = sim.glow_buf
	gm.visible_instance_count = sim.glow_n
	for e in sim.take_events():
		_handle_event(e)
		sim_event.emit(e)

func _handle_event(e: Dictionary) -> void:
	match str(e["t"]):
		"built":
			var type := str(e["type"])
			var s := int(sim.db.buildings[type]["size"])
			add_fx("burst", gp(float(e["x"]) + s * 0.5, float(e["y"]) + s * 0.5), building_color(type), "", 0.6)
			if design_v2:
				var nb := sim.building_at(int(e["x"]), int(e["y"]))
				if nb != null:
					build_anim[nb.id] = t_anim
		"deliver":
			if fx.size() < 12:
				var b: Bld = sim.blds.get(sim.base_id)
				if b != null:
					var ic := sim.db.item_color(str(e["item"]))
					add_fx("ring", gp(b.x + b.size * 0.5, b.y + b.size * 0.5), ic, "", 0.6)
					if design_v2:
						add_fx("spark", gp(b.x + b.size * 0.5, b.y + b.size * 0.5) + lift(12.0), ic, str(randi() % 1000), 0.7)
					if design_v2:
						add_fx("rise", gp(b.x + b.size * 0.5, b.y + b.size * 0.5) + lift(14.0), ic, str(sim.db.items[str(e["item"])]["shape"]), 0.9)
		"objective":
			var b2: Bld = sim.blds.get(sim.base_id)
			if b2 != null:
				# el texto ya sale en el aviso de arriba; aquí solo un destello (un texto en el mundo se cortaba en los bordes)
				add_fx("burst", gp(b2.x + b2.size * 0.5, b2.y + b2.size * 0.5) + lift(20.0), Color(1, 0.9, 0.3), "", 0.9)
				add_fx("ring", gp(b2.x + b2.size * 0.5, b2.y + b2.size * 0.5), Color(1, 0.9, 0.3), "", 1.0)
		"phase_unlocked":
			var b3: Bld = sim.blds.get(sim.base_id)
			if b3 != null:
				sim.mark_dirty_tile(b3.x, b3.y, b3.size)
				for i in range(3):
					add_fx("ring", gp(b3.x + b3.size * 0.5, b3.y + b3.size * 0.5), Color.html(PHASE_COL[clampi(sim.phase, 0, 7)]), "", 1.2 + i * 0.3)
		"light":
			_tex_dirty = true
		"gather":
			if gather_tile.x >= 0:
				add_fx("text", gp(gather_tile.x + 0.5, gather_tile.y + 0.5), sim.db.item_color(str(e["item"])), "+1", 0.8)

func _process(delta: float) -> void:
	if sim == null:
		return
	var _t0 := Time.get_ticks_usec()
	_process_body(delta)
	Prof.add("vista_process", _t0)

func _process_body(delta: float) -> void:
	if fixed_dt > 0.0:
		delta = fixed_dt
	t_anim += delta
	if design_v2:
		var ia := 1.0 if iso else 0.0
		item_mat.set_shader_parameter("iso_amt", ia)
		# nivel de detalle: de lejos los objetos son pequeños y bastan menos pasos
		item_mat.set_shader_parameter("steps", 12 if zoom >= 0.8 else (8 if zoom >= 0.5 else 5))
		glow_mat.set_shader_parameter("anim", t_anim)
		_get_belt_mat().set_shader_parameter("anim", t_anim)
		machines_fx.queue_redraw()
	item_mat.set_shader_parameter("alpha", alpha_override if alpha_override >= 0.0 else runner.visual_alpha())
	# redibujar lo editado
	if sim.dirty_all:
		sim.dirty_all = false
		_refresh_all()
		_tex_dirty = true
	if not sim.dirty_chunks.is_empty():
		for key in sim.dirty_chunks:
			if belt_nodes.has(key):
				belt_nodes[key].queue_redraw()
				bld_nodes[key].queue_redraw()
		sim.dirty_chunks.clear()
	# brillo de cintas según caudal (v2: textura que lee el shader, sin redibujar)
	_flow_timer += delta
	if design_v2:
		_flow_up += delta
		if _flow_up > 0.5 and not runner.busy() and sim.flow_bytes.size() == K.N * K.N:
			_flow_up = 0.0
			flow_tex.update(Image.create_from_data(K.N, K.N, false, Image.FORMAT_L8, sim.flow_bytes))
			var bm := _get_belt_mat()
			bm.set_shader_parameter("iso_amt", 1.0 if iso else 0.0)
			bm.set_shader_parameter("speed_mult", 1.0 + float(sim.mult.get("belt_speed", 0.0)))
	elif _flow_timer > 0.35:
		_flow_timer = 0.0
		if _belt_cycle.is_empty() or _belt_cycle_i >= _belt_cycle.size():
			_belt_cycle = []
			var seen := {}
			for t in sim.belt_tiles:
				seen[(t % K.N / K.CHUNK) * 100 + (t / K.N / K.CHUNK)] = true
			_belt_cycle = seen.keys()
			_belt_cycle_i = 0
		if _belt_cycle.size() > 0 and _belt_cycle_i < _belt_cycle.size():
			var k: int = _belt_cycle[_belt_cycle_i]
			_belt_cycle_i += 1
			if belt_nodes.has(k):
				belt_nodes[k].queue_redraw()
	# textura de luz
	if _tex_dirty and sim.light_rgba.size() == K.N * K.N * 4 and not runner.busy():
		_tex_dirty = false
		light_img = Image.create_from_data(K.N, K.N, false, Image.FORMAT_RGBA8, sim.light_rgba)
		light_tex.update(light_img)
		light_node.queue_redraw()
	# atascos
	_alert_timer += delta
	if _alert_timer > 1.0:
		_alert_timer = 0.0
		if not runner.busy():
			alerts = sim.jam_list(20.0)
	# efectos
	var i := 0
	while i < fx.size():
		fx[i]["t"] = float(fx[i]["t"]) + delta
		if float(fx[i]["t"]) >= float(fx[i]["dur"]):
			fx.remove_at(i)
		else:
			i += 1
	overlay.queue_redraw()
	if get_viewport_rect().size != _last_vs:
		_last_vs = get_viewport_rect().size
		apply_camera()

var _last_vs: Vector2 = Vector2.ZERO

# =====================================================================
# Herramientas (las usa la interfaz)
# =====================================================================
func set_tool(t: int, type: String = "") -> void:
	tool = t
	tool_type = type
	path_tiles = []
	demo_tiles = []
	if t != Tool.PASTE:
		blueprint = {}
	selected_bld = -1
	tool_changed.emit()
	selection_changed.emit()

func cancel_tool() -> void:
	set_tool(Tool.NONE)

func select_build(type: String) -> void:
	if not sim.db.buildings.has(type):
		return
	var kind: String = sim.db.buildings[type]["kind"]
	if kind == "belt":
		set_tool(Tool.BELT, type)
	else:
		set_tool(Tool.BUILD, type)

func rotate_tool() -> void:
	if tool == Tool.PASTE:
		bp_turns = (bp_turns + 1) % 4
	else:
		tool_rot = (tool_rot + 1) % 4
	tool_changed.emit()

func confirm_tool() -> void:
	runner.sync()
	if tool == Tool.BUILD:
		var a := _ghost_anchor(tool_type)
		var r := sim.place(tool_type, a.x, a.y, tool_rot)
		if r["ok"]:
			message.emit("%s colocado" % sim.db.building_name(tool_type), "ok")
		else:
			message.emit(str(r["msg"]), "error")
	elif tool == Tool.PASTE and not blueprint.is_empty():
		var bp := Sim.blueprint_rotated(blueprint, bp_turns)
		var r2 := sim.paste_apply(bp, ghost_tile.x - int(bp["w"]) / 2, ghost_tile.y - int(bp["h"]) / 2)
		if r2["ok"]:
			var extra := ""
			if int(r2["skipped"]) > 0:
				extra = " (%d no cabían)" % int(r2["skipped"])
			message.emit("Pegadas %d piezas%s" % [int(r2["placed"]), extra], "ok")
		else:
			message.emit("No se pudo pegar aquí" + (": faltan materiales" if r2["lacking"] else ""), "error")

func undo() -> void:
	runner.sync()
	if sim.undo():
		message.emit("Deshecho", "info")
	else:
		message.emit("Nada que deshacer", "info")

# =====================================================================
# Entrada
# =====================================================================
func _blocked(p: Vector2) -> bool:
	return ui_blocks.is_valid() and bool(ui_blocks.call(p))

func _input(event: InputEvent) -> void:
	if sim == null:
		return
	if event is InputEventScreenTouch:
		touch_mode = true
		if event.pressed:
			if _blocked(event.position):
				ignored[event.index] = true
				return
			_down(event.index, event.position)
		else:
			if ignored.has(event.index):
				ignored.erase(event.index)
				return
			_up(event.index, event.position)
	elif event is InputEventScreenDrag:
		if ignored.has(event.index):
			return
		_move(event.index, event.position, event.relative)
	elif not touch_mode:
		if event is InputEventMouseButton:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed and not _blocked(event.position):
				set_zoom_at(zoom * 1.12, event.position)
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed and not _blocked(event.position):
				set_zoom_at(zoom / 1.12, event.position)
			elif event.button_index == MOUSE_BUTTON_LEFT:
				if event.pressed:
					if _blocked(event.position):
						ignored[-1] = true
						return
					mouse_down = true
					_down(0, event.position)
				else:
					if ignored.has(-1):
						ignored.erase(-1)
						return
					mouse_down = false
					_up(0, event.position)
			elif event.button_index == MOUSE_BUTTON_RIGHT or event.button_index == MOUSE_BUTTON_MIDDLE:
				pan_mouse = event.pressed and not _blocked(event.position)
		elif event is InputEventMouseMotion:
			if pan_mouse:
				cam -= event.relative / zoom
				apply_camera()
			elif mouse_down and not ignored.has(-1):
				_move(0, event.position, event.relative)
			elif tool == Tool.BUILD or tool == Tool.PASTE or tool == Tool.BELT:
				ghost_tile = screen_to_tile(event.position)

func _down(idx: int, pos: Vector2) -> void:
	touches[idx] = pos
	if touches.size() == 1:
		multi_used = false
		press_pos = pos
		press_moved = false
		_begin_single(pos)
	elif touches.size() == 2:
		multi_used = true
		_cancel_single()
		var ks := touches.keys()
		var a: Vector2 = touches[ks[0]]
		var b: Vector2 = touches[ks[1]]
		pinch_dist = a.distance_to(b)
		pinch_start = pinch_dist
		pinch_zooming = false
		pinch_center = (a + b) * 0.5

func _up(idx: int, pos: Vector2) -> void:
	if not touches.has(idx):
		return
	var was_single := touches.size() == 1
	touches.erase(idx)
	if was_single and not multi_used:
		_end_single(pos)
	if touches.is_empty():
		multi_used = false
		press_moved = false

func _move(idx: int, pos: Vector2, rel: Vector2) -> void:
	if not touches.has(idx):
		return
	touches[idx] = pos
	if touches.size() >= 2:
		var ks := touches.keys()
		var a: Vector2 = touches[ks[0]]
		var b: Vector2 = touches[ks[1]]
		var d := a.distance_to(b)
		var c := (a + b) * 0.5
		# con dos dedos se desliza; el zoom solo empieza si los dedos se separan o juntan de verdad
		if not pinch_zooming and pinch_start > 1.0 and absf(d / pinch_start - 1.0) > 0.12:
			pinch_zooming = true
			pinch_dist = d
		if pinch_zooming and pinch_dist > 1.0 and d > 1.0:
			set_zoom_at(zoom * d / pinch_dist, c)
		cam -= (c - pinch_center) / zoom
		apply_camera()
		pinch_dist = d
		pinch_center = c
		return
	if multi_used:
		# si se levanta uno de los dos dedos, el otro sigue moviendo la vista (nunca pone cintas)
		cam -= rel / zoom
		apply_camera()
		return
	if not press_moved and pos.distance_to(press_pos) > 14.0:
		press_moved = true
	if press_moved or tool != Tool.NONE:
		_single_drag(pos, rel)

func _begin_single(pos: Vector2) -> void:
	var t := screen_to_tile(pos)
	match tool:
		Tool.BELT:
			ghost_tile = t
			path_tiles = [t]
		Tool.DEMOLISH:
			demo_tiles = [t]
		Tool.COPY:
			copy_a = t
			copy_b = t
		Tool.BUILD, Tool.PASTE:
			ghost_tile = t

func _cancel_single() -> void:
	path_tiles = []
	demo_tiles = []
	press_moved = true

func _step_toward(from: Vector2i, to: Vector2i) -> Array:
	var out := []
	var cur := from
	while cur != to and out.size() < 400:
		var dx := to.x - cur.x
		var dy := to.y - cur.y
		if absi(dx) >= absi(dy) and dx != 0:
			cur.x += signi(dx)
		elif dy != 0:
			cur.y += signi(dy)
		out.append(cur)
	return out

func _single_drag(pos: Vector2, rel: Vector2) -> void:
	var t := screen_to_tile(pos)
	match tool:
		Tool.NONE:
			cam -= rel / zoom
			apply_camera()
		Tool.BELT:
			ghost_tile = t
			if path_tiles.is_empty():
				path_tiles = [t]
			elif t != path_tiles.back():
				if path_tiles.size() >= 2 and t == path_tiles[path_tiles.size() - 2]:
					path_tiles.pop_back()
				else:
					for s in _step_toward(path_tiles.back(), t):
						if not (s in path_tiles):
							path_tiles.append(s)
		Tool.DEMOLISH:
			if demo_tiles.is_empty() or t != demo_tiles.back():
				var from: Vector2i = demo_tiles.back() if not demo_tiles.is_empty() else t
				for s in _step_toward(from, t):
					if not (s in demo_tiles):
						demo_tiles.append(s)
		Tool.COPY:
			copy_b = t
		Tool.BUILD, Tool.PASTE:
			ghost_tile = t

func _end_single(pos: Vector2) -> void:
	var t := screen_to_tile(pos)
	match tool:
		Tool.NONE:
			if not press_moved:
				_tap(t)
		Tool.BELT:
			if path_tiles.is_empty():
				path_tiles = [t]
			_commit_belts()
		Tool.DEMOLISH:
			if demo_tiles.is_empty():
				demo_tiles = [t]
			runner.sync()
			var n := sim.demolish_tiles(demo_tiles)
			demo_tiles = []
			if n > 0:
				message.emit("Demolido (devuelve el 100 %)", "ok")
		Tool.COPY:
			copy_b = t
			runner.sync()
			blueprint = sim.copy_region(copy_a.x, copy_a.y, copy_b.x, copy_b.y)
			if blueprint["bld"].size() + blueprint["belts"].size() == 0:
				message.emit("No hay nada que copiar ahí", "info")
				blueprint = {}
			else:
				tool = Tool.PASTE
				bp_turns = 0
				ghost_tile = t
				message.emit("Copiado: mueve, gira y confirma para pegar", "info")
				tool_changed.emit()
		Tool.BUILD, Tool.PASTE:
			ghost_tile = t

func _commit_belts() -> void:
	runner.sync()
	var kind := int(K.KIND_OF.get(tool_type, 1))
	var r := sim.place_belt_path(path_tiles, kind, tool_rot)
	if path_tiles.size() >= 2:
		var d := Sim.dir_between(path_tiles[path_tiles.size() - 2], path_tiles.back())
		if d >= 0:
			tool_rot = d
	path_tiles = []
	if not r["ok"] and str(r["msg"]) != "":
		message.emit(str(r["msg"]), "error")
	elif str(r["msg"]) != "":
		message.emit("Algunas casillas no se pudieron usar: " + str(r["msg"]), "info")

func _tap(t: Vector2i) -> void:
	if t.x < 0 or t.y < 0 or t.x >= K.N or t.y >= K.N:
		return
	runner.sync()
	var b := sim.building_at(t.x, t.y)
	if b != null:
		selected_bld = b.id
		selected_tile = Vector2i(-1, -1)
		selection_changed.emit()
		return
	selected_bld = -1
	selected_tile = t
	var ti := t.y * K.N + t.x
	var ni: int = sim.node_idx[ti]
	if ni != 0:
		var res: String = sim.nodes[ni - 1]["res"]
		if sim.set_gather(res):
			gather_tile = t
			message.emit("Recolectando %s (10 por minuto)" % sim.db.item_name(res).to_lower(), "info")
	elif sim.forest[ti] == 1:
		sim.set_gather("wood")
		gather_tile = t
		message.emit("Recolectando madera (10 por minuto)", "info")
	selection_changed.emit()


# =====================================================================
# Diseño v2: máquinas con movimiento (se redibuja cada fotograma)
# =====================================================================
func _gear(ci, c: Vector2, r: float, ang: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(12):
		var rr := r if i % 2 == 0 else r * 0.68
		var a := ang + TAU * float(i) / 12.0
		pts.append(c + Vector2(cos(a), sin(a) * (0.55 if iso else 1.0)) * rr)
	ci.draw_colored_polygon(pts, Color(col.r, col.g, col.b, 0.9))
	ci.draw_circle(c, r * 0.28, Color(0.03, 0.05, 0.1, 1.0))

func _ease_back(u: float) -> float:
	var c1 := 1.9
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(u - 1.0, 3.0) + c1 * pow(u - 1.0, 2.0)

func _draw_machines_fx(node) -> void:
	var ci := Batch.new()
	var vs := get_viewport_rect().size
	var view_rect := Rect2(-position / zoom, vs / zoom).grow(120.0)
	# construcción: crecen con rebote
	for id in build_anim.keys():
		var b: Bld = sim.blds.get(id)
		if b == null:
			build_anim.erase(id)
			continue
		var u := (t_anim - float(build_anim[id])) / 0.6
		if u >= 1.0:
			build_anim.erase(id)
			var key := (b.x / K.CHUNK) * 100 + b.y / K.CHUNK
			if bld_nodes.has(key):
				bld_nodes[key].queue_redraw()
			continue
		var col0 := building_color(b.type)
		var k := clampf(_ease_back(clampf(u, 0.0, 1.0)), 0.0, 1.25)
		draw_building(ci, b.type, b.x, b.y, b.size, col0, clampf(u * 3.0, 0.0, 1.0), maxf(k, 0.05))
	# conexiones directas: flecha verde entre dos máquinas pegadas cuando una le pasa material a la otra
	if zoom >= 0.55:
		var nl := 0
		for b in sim.bld_list:
			if nl >= 150:
				break
			var outs := sim._bld_outputs(b)
			if outs.is_empty() or b.type == "base":
				continue
			var cgb: Vector2 = b.center_grid()
			if not view_rect.has_point(gp(cgb.x, cgb.y)):
				continue
			for lk in _links(b, outs):
				nl += 1
				var e: Vector2 = lk[0]
				var fdir: Vector2 = lk[1]
				var pdir := Vector2(-fdir.y, fdir.x)
				var pulse := 0.6 + 0.4 * sin(t_anim * 5.0 + float(b.id))
				var l3 := lift(6.0)
				var tip := gpv(e + fdir * 0.22) + l3
				var aa := gpv(e - fdir * 0.12 + pdir * 0.2) + l3
				var bb := gpv(e - fdir * 0.12 - pdir * 0.2) + l3
				ci.draw_colored_polygon(PackedVector2Array([tip, aa, gpv(e) + l3, bb]), Color(GOOD.r, GOOD.g, GOOD.b, 0.55 + 0.4 * pulse))
	# máquinas trabajando: suben y bajan, engranaje que gira y barra de progreso.
	# Nivel de detalle: de lejos no se animan (no se aprecia y cuesta CPU) y como mucho 120 por fotograma.
	var drawn := 0
	if zoom < 0.55:
		ci.flush(node, node.keep)
		return
	for b in sim.bld_list:
		if drawn >= 120:
			break
		if b.type == "base" or b.type == "storage":
			continue
		if not (b.active or b.running):
			continue
		if build_anim.has(b.id):
			continue
		var cg: Vector2 = b.center_grid()
		var sp := gp(cg.x, cg.y)
		if not view_rect.has_point(sp):
			continue
		var col := building_color(b.type)
		var bob := (1.3 + 1.3 * sin(t_anim * 6.0 + float(b.id) * 1.7)) if iso else 0.0
		drawn += 1
		var top_c := draw_building(ci, b.type, b.x, b.y, b.size, col, 1.0, 1.0, bob, 0.6 + 0.4 * sin(t_anim * 9.0 + float(b.id)))
		var gr := 3.2 * float(b.size) + 2.0
		_gear(ci, top_c + Vector2(-gr * 1.3, gr * 0.5), gr, t_anim * 4.0 * (1.0 if b.id % 2 == 0 else -1.0), col)
		if SMOKE_TYPES.has(b.type):
			# humo: tres bocanadas que suben, crecen y se desvanecen
			for k in range(3):
				var u := fmod(t_anim * 0.55 + float(k) / 3.0 + float(b.id) * 0.13, 1.0)
				var sp2 := top_c + Vector2(gr * 0.9 + 6.0 * u, -10.0 - 34.0 * u)
				ci.draw_circle(sp2, 3.0 + 7.0 * u, Color(0.75, 0.8, 0.9, 0.28 * (1.0 - u)))
		if b.recipe != "" and sim.db.recipes.has(b.recipe):
			var cyc := float(sim.db.recipes[b.recipe]["cycle"])
			var pr := clampf(b.progress / maxf(cyc, 0.1), 0.0, 1.0)
			var bw := 8.0 * float(b.size) + 6.0
			var bp := top_c + Vector2(-bw * 0.5, gr * 1.9)
			ci.draw_line(bp, bp + Vector2(bw, 0), Color(0, 0, 0, 0.55), 3.0)
			ci.draw_line(bp, bp + Vector2(bw * pr, 0), Color(col.r, col.g, col.b, 1.0), 3.0)
	ci.flush(node, node.keep)

# =====================================================================
# Siluetas de máquinas: cada tipo con su forma y altura (iso)
# =====================================================================
## Edificios pegados a b que aceptan alguna de sus salidas: [punto del borde común, dirección].
func _links(b: Bld, outs: Array) -> Array:
	var r: Array = []
	var seen := {}
	for side in range(4):
		var f := Vector2i(K.DX[side], K.DY[side])
		for i in range(b.size):
			var tx: int
			var ty: int
			if f.x != 0:
				tx = b.x + (b.size if f.x > 0 else -1)
				ty = b.y + i
			else:
				tx = b.x + i
				ty = b.y + (b.size if f.y > 0 else -1)
			if tx < 0 or ty < 0 or tx >= K.N or ty >= K.N:
				continue
			var nid: int = sim.occ[ty * K.N + tx]
			if nid == 0 or nid == b.id or seen.has(nid):
				continue
			var n: Bld = sim.blds.get(nid)
			if n == null:
				continue
			for it in outs:
				if _wants(n, str(it)):
					seen[nid] = true
					var inner := Vector2(tx - f.x, ty - f.y)
					r.append([inner + Vector2(0.5, 0.5) + Vector2(f) * 0.5, Vector2(f)])
					break
	return r

func _wants(n: Bld, item: String) -> bool:
	var bd: Dictionary = sim.db.buildings[n.type]
	match str(bd["kind"]):
		"base":
			return true
		"generator":
			return bd["fuel"].has(item)
		"processor":
			return n.recipe != "" and sim.db.recipes[n.recipe]["batch_in"].has(item)
	return n.type == "storage"

## Prisma de (sx x sy) casillas entre las alturas h0 y h1. Devuelve el centro de su cara superior.
func _prism(ci, x: float, y: float, sx: float, sy: float, h0: float, h1: float, accent: Color, alpha: float = 1.0, shade: float = 0.35) -> Vector2:
	var l0 := lift(h0)
	var l1 := lift(h1)
	var pa := gp(x, y)
	var pb := gp(x + sx, y)
	var pc := gp(x + sx, y + sy)
	var pd := gp(x, y + sy)
	var top := Color(0.05, 0.09, 0.17, 0.97 * alpha).lerp(Color(accent.r * shade, accent.g * shade, accent.b * shade, 0.97 * alpha), 0.4)
	ci.draw_colored_polygon(PackedVector2Array([pb + l0, pc + l0, pc + l1, pb + l1]), Color(0.03, 0.055, 0.11, alpha))
	ci.draw_colored_polygon(PackedVector2Array([pd + l0, pc + l0, pc + l1, pd + l1]), Color(0.022, 0.04, 0.085, alpha))
	ci.draw_colored_polygon(PackedVector2Array([pa + l1, pb + l1, pc + l1, pd + l1]), top)
	var edge := Color(accent.r, accent.g, accent.b, 0.95 * alpha)
	ci.draw_polyline(PackedVector2Array([pa + l1, pb + l1, pc + l1, pd + l1, pa + l1]), edge, 1.5, true)
	ci.draw_line(pc + l0, pc + l1, edge, 1.3)
	ci.draw_line(pb + l0, pb + l1, Color(edge.r, edge.g, edge.b, 0.45 * alpha), 1.0)
	ci.draw_line(pd + l0, pd + l1, Color(edge.r, edge.g, edge.b, 0.45 * alpha), 1.0)
	return gp(x + sx * 0.5, y + sy * 0.5) + l1

## Cilindro (depósito, torre) centrado en la casilla (gx, gy) de la rejilla, radio en casillas.
func _cyl(ci, gx: float, gy: float, r: float, h0: float, h1: float, accent: Color, alpha: float = 1.0) -> Vector2:
	var c := gp(gx, gy)
	var rx := r * 45.0
	var ry := r * 22.5
	var side := PackedVector2Array()
	for i in range(13):
		var a := PI * float(i) / 12.0
		side.append(c + lift(h0) + Vector2(cos(a) * rx, sin(a) * ry))
	for i in range(12, -1, -1):
		var a2 := PI * float(i) / 12.0
		side.append(c + lift(h1) + Vector2(cos(a2) * rx, sin(a2) * ry))
	ci.draw_colored_polygon(side, Color(0.028, 0.05, 0.1, alpha))
	var top := PackedVector2Array()
	for i in range(24):
		var a3 := TAU * float(i) / 24.0
		top.append(c + lift(h1) + Vector2(cos(a3) * rx, sin(a3) * ry))
	ci.draw_colored_polygon(top, Color(0.05, 0.09, 0.17, alpha).lerp(Color(accent.r * 0.35, accent.g * 0.35, accent.b * 0.35, alpha), 0.4))
	top.append(top[0])
	ci.draw_polyline(top, Color(accent.r, accent.g, accent.b, 0.95 * alpha), 1.5, true)
	ci.draw_line(c + lift(h0) + Vector2(rx, 0), c + lift(h1) + Vector2(rx, 0), Color(accent.r, accent.g, accent.b, 0.5 * alpha), 1.0)
	ci.draw_line(c + lift(h0) + Vector2(-rx, 0), c + lift(h1) + Vector2(-rx, 0), Color(accent.r, accent.g, accent.b, 0.5 * alpha), 1.0)
	return c + lift(h1)

## Dibuja un edificio con su silueta propia. grow (0-1,25) escala la altura (animación de construir),
## bob sube la máquina al trabajar y hot (0-1) enciende chimeneas y luces. Devuelve dónde va el icono.
func draw_building(ci, type: String, x: float, y: float, s: int, col: Color, alpha: float = 1.0, grow: float = 1.0, bob: float = 0.0, hot: float = 0.0) -> Vector2:
	if not iso:
		var cc := draw_box(ci, x, y, s, 0.0, col, alpha)
		draw_icon(ci, cc, type, 10.0 * s, col)
		return cc
	var h := (8.0 + 5.0 * s) * grow + bob
	var fs := float(s)
	var glow := Color(1.0, 0.62, 0.25, (0.35 + 0.65 * hot) * alpha)
	var top_c := Vector2.ZERO
	match type:
		"miner_mk1", "miner_mk2", "oil_extractor":
			top_c = _prism(ci, x, y, fs, fs, 0.0, h * 0.6, col, alpha)
			if type == "oil_extractor":
				# torre de bombeo: estructura en A
				var b0 := gp(x + 0.45, y + 0.45) + lift(h * 0.6)
				var b1 := gp(x + fs - 0.45, y + fs - 0.45) + lift(h * 0.6)
				var tp := gp(x + fs * 0.5, y + fs * 0.5) + lift(h * 2.1)
				ci.draw_line(b0, tp, Color(col.r, col.g, col.b, alpha), 2.0)
				ci.draw_line(b1, tp, Color(col.r, col.g, col.b, alpha), 2.0)
				ci.draw_circle(tp, 3.0, glow)
			else:
				# torre del taladro
				top_c = _prism(ci, x + fs * 0.3, y + fs * 0.3, fs * 0.4, fs * 0.4, h * 0.6, h * (1.7 if type == "miner_mk2" else 1.45), col, alpha)
				ci.draw_circle(top_c, 2.6, Color(col.r, col.g, col.b, alpha))
		"woodcutter":
			top_c = _prism(ci, x, y, fs, fs, 0.0, h * 0.55, col, alpha)
			ci.draw_polyline(_arc_pts(top_c + Vector2(0, -7), 7.5, 0.0, TAU, 16), Color(col.r, col.g, col.b, alpha), 2.0, true)
		"burner":
			top_c = _prism(ci, x, y, fs, fs, 0.0, h * 0.75, col, alpha)
			var ch := _prism(ci, x + 0.12, y + 0.12, 0.3, 0.3, h * 0.75, h * 1.9, col, alpha)
			ci.draw_circle(ch, 2.6, glow)
		"smelter", "steel_foundry":
			top_c = _prism(ci, x, y, fs, fs, 0.0, h * 0.85, col, alpha)
			var ch1 := _prism(ci, x + 0.15, y + 0.15, 0.4, 0.4, h * 0.85, h * 1.75, col, alpha)
			ci.draw_circle(ch1, 3.2, glow)
			if type == "steel_foundry":
				var ch2 := _prism(ci, x + 0.15, y + 0.85, 0.4, 0.4, h * 0.85, h * 1.55, col, alpha)
				ci.draw_circle(ch2, 3.2, glow)
		"constructor":
			top_c = _prism(ci, x, y, fs, fs, 0.0, h * 0.7, col, alpha)
			_prism(ci, x + 0.3, y + 0.3, fs - 0.6, fs - 0.6, h * 0.7, h * 0.95, col, alpha, 0.55)
			top_c = top_c + lift(h * 0.25)
		"assembler", "fabricator":
			top_c = _prism(ci, x, y, fs, fs, 0.0, h * 0.65, col, alpha)
			if type == "assembler":
				top_c = _prism(ci, x + 0.45, y + 0.45, fs - 0.9, fs - 0.9, h * 0.65, h * 1.15, col, alpha, 0.5)
			else:
				top_c = _cyl(ci, x + fs * 0.5, y + fs * 0.5, fs * 0.33, h * 0.65, h * 0.95, col, alpha)
				ci.draw_polyline(_arc_pts(top_c, fs * 9.0, PI, TAU, 12), Color(col.r, col.g, col.b, 0.8 * alpha), 2.0, true)
		"coal_generator":
			top_c = _prism(ci, x, y, fs, fs, 0.0, h * 0.5, col, alpha)
			var ch3 := _prism(ci, x + 0.15, y + 0.15, 0.45, 0.45, h * 0.5, h * 1.7, col, alpha)
			ci.draw_circle(ch3, 3.2, glow)
			top_c = _cyl(ci, x + fs * 0.58, y + fs * 0.58, fs * 0.3, h * 0.5, h * 1.15, col, alpha)
		"refinery":
			top_c = _prism(ci, x, y, fs, fs, 0.0, h * 0.45, col, alpha)
			_cyl(ci, x + 0.85, y + 0.85, 0.5, h * 0.45, h * 1.6, col, alpha)
			top_c = _cyl(ci, x + fs - 0.85, y + fs - 0.85, 0.55, h * 0.45, h * 1.05, col, alpha)
		"storage":
			top_c = _prism(ci, x, y, fs, fs, 0.0, h * 0.55, col, alpha)
			for k in [0.33, 0.66]:
				ci.draw_line(gp(x + fs * k, y) + lift(h * 0.55), gp(x + fs * k, y + fs) + lift(h * 0.55), Color(col.r, col.g, col.b, 0.5 * alpha), 1.2)
		_:
			top_c = draw_box(ci, x, y, s, h, col, alpha)
	draw_icon(ci, top_c, type, 4.0 * fs + 3.0, col)
	return top_c

func _arc_pts(c: Vector2, r: float, a0: float, a1: float, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(n + 1):
		var a := lerpf(a0, a1, float(i) / float(n))
		pts.append(c + Vector2(cos(a), sin(a) * (0.55 if iso else 1.0)) * r)
	return pts
