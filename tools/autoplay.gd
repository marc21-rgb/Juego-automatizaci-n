extends SceneTree
## Partida automática: recorre las 8 fases hasta la victoria con la simulación real.
## Para cada entrega de la fase monta una fila de máquinas de la receta final con cintas reales:
## cintas de entrada (los ingredientes se inyectan al principio de cada una), una cinta de salida
## común trazada hasta la Base y quemadores con combustible para la energía.
## Lo que NO prueba: minas ni cadenas intermedias (las prueban los tests) ni la economía de
## construcción (los materiales para construir se regalan; lo entregado a la Base sí cuenta solo por cinta).
## Uso: godot --headless -s res://tools/autoplay.gd

const TARGET_MIN := 12.0        # minutos de juego buscados por fase (decide cuántas máquinas poner)
const MAX_MACHINES := 14
const MAX_TICKS_PER_PHASE := 60000

var sim: Sim
var cells: Array = []           # [{feeders: [[tile, item_idx, dir]], tiles: [Vector2i]}]
var burners: Array = []
var errors: int = 0

func _initialize() -> void:
	var t_start := Time.get_ticks_msec()
	sim = Sim.new(DB.new(), 4242)
	sim.new_game()
	var total_ticks := 0
	while not sim.won:
		var p := sim.phase
		var m: Dictionary = sim.goal()
		if m.is_empty():
			_err("fase %d sin entrega definida" % p)
			break
		_gift()
		_clear_cells()
		for item in m["delivery"]:
			_build_cell(str(item), int(m["delivery"][item]))
		_power()
		var ticks := 0
		while sim.phase == p and not sim.won and ticks < MAX_TICKS_PER_PHASE:
			if ticks % 5 == 0:
				_feed()
			sim.step(K.DT)
			ticks += 1
			if sim.awaiting_choice:
				var offer: Array = sim.offer
				if offer.is_empty() or not sim.choose_upgrade(str(offer[0])):
					_err("fase %d: no se pudo elegir mejora" % p)
					break
		total_ticks += ticks
		var got := []
		for item in m["delivery"]:
			got.append("%s %d/%d" % [item, int(sim.delivered_total.get(item, 0)), int(m["delivery"][item])])
		if sim.phase == p and not sim.won:
			_err("fase %d BLOQUEADA tras %d min de juego: %s" % [p + 1, ticks / 600, ", ".join(got)])
			break
		print("AUTO fase %d superada en %.1f min de juego (%d máquinas de receta final, %d MW): %s" % [p + 1, ticks / 600.0, _machine_count(), int(sim.power_supply), ", ".join(got)])
	print("AUTO resultado: %s; tiempo de juego simulado %.1f min; %d errores; %.1f s reales" % ["VICTORIA" if sim.won else "SIN VICTORIA", total_ticks / 600.0, errors, (Time.get_ticks_msec() - t_start) / 1000.0])
	quit(0 if sim.won and errors == 0 else 1)

func _err(msg: String) -> void:
	errors += 1
	print("AUTO ERROR: " + msg)

## Materiales para construir (no cuentan como entrega: la fase solo avanza con lo que llega por cinta).
func _gift() -> void:
	for id in sim.db.item_ids:
		sim.stock[id] = 999999

func _belt_kind() -> int:
	var k := 1
	for t in ["belt_mk2", "belt_mk3"]:
		if int(sim.db.buildings[t]["phase"]) <= sim.phase:
			k = int(K.KIND_OF[t])
	return k

func _machine_count() -> int:
	var n := 0
	for c in cells:
		n += int(c["machines"])
	return n

func _free(x: int, y: int) -> bool:
	if x < 1 or y < 1 or x >= K.N - 1 or y >= K.N - 1:
		return false
	var t := y * K.N + x
	return sim.occ[t] == 0 and sim.node_idx[t] == 0 and sim.forest[t] == 0 and sim.b_kind[t] == 0

func _area_free(x0: int, y0: int, w: int, h: int) -> bool:
	for y in range(y0, y0 + h):
		for x in range(x0, x0 + w):
			if not _free(x, y):
				return false
	return true

## Zona libre de w x h lo más cerca posible de la Base (sin pegarse a ella).
func _find_area(w: int, h: int, rmin: int = 6) -> Vector2i:
	var base: Bld = sim.blds[sim.base_id]
	var bc := Vector2i(base.x + 2, base.y + 2)
	for r in range(rmin, 95):
		for dy in range(-r, r + 1):
			for dx in [-r, r]:
				var p := Vector2i(bc.x + dx, bc.y + dy)
				if _area_free(p.x - 1, p.y - 1, w + 2, h + 2):
					return p
		for dx2 in range(-r + 1, r):
			for dy2 in [-r, r]:
				var p2 := Vector2i(bc.x + dx2, bc.y + dy2)
				if _area_free(p2.x - 1, p2.y - 1, w + 2, h + 2):
					return p2
	return Vector2i(-1, -1)

## Camino de casillas libres desde `from` hasta cualquier casilla libre pegada a la Base.
func _path_to_base(from: Vector2i, blocked: Dictionary) -> Array:
	var base: Bld = sim.blds[sim.base_id]
	var goals := {}
	for i in range(base.size):
		for g in [Vector2i(base.x + i, base.y - 1), Vector2i(base.x + i, base.y + base.size), Vector2i(base.x - 1, base.y + i), Vector2i(base.x + base.size, base.y + i)]:
			goals[g] = true
	var prev := {from: from}
	var q: Array = [from]
	var qi := 0
	while qi < q.size():
		var c: Vector2i = q[qi]
		qi += 1
		if goals.has(c) and c != from:
			var path := [c]
			while c != from:
				c = prev[c]
				path.push_front(c)
			return path
		for d in range(4):
			var n := Vector2i(c.x + int(K.DX[d]), c.y + int(K.DY[d]))
			if prev.has(n) or blocked.has(n) or not _free(n.x, n.y):
				continue
			prev[n] = c
			q.append(n)
	return []

## Fila de n máquinas de la receta de `item`, ingredientes por arriba y salida común por abajo hasta la Base.
func _build_cell(item: String, need: int) -> void:
	var rid := sim.db.recipe_of_item(item)
	if rid == "":
		_err("fase %d: %s no tiene receta" % [sim.phase + 1, item])
		return
	var r: Dictionary = sim.db.recipes[rid]
	var mtype: String = r["machine"]
	if not sim.is_unlocked(mtype):
		_err("fase %d: la máquina %s de %s está bloqueada" % [sim.phase + 1, mtype, item])
		return
	if int(r["phase"]) > sim.phase:
		_err("fase %d: la receta de %s está bloqueada" % [sim.phase + 1, item])
		return
	var s := int(sim.db.buildings[mtype]["size"])
	var ins: Array = r["batch_in"].keys()
	if ins.size() > 2 * s:
		_err("fase %d: %s necesita %d entradas; el bot solo sabe meter %d" % [sim.phase + 1, item, ins.size(), 2 * s])
		return
	# con más ingredientes que casillas por arriba, se deja un hueco de 3 a la izquierda de cada máquina
	var pitch := s + (3 if ins.size() > s else 0)
	var per_min := float(r["batch_out"][item]) / float(r["cycle"]) * 60.0 * (1.0 + float(sim.mult["machine_speed"]))
	var n := clampi(int(ceil(need / (per_min * TARGET_MIN))), 1, MAX_MACHINES)
	var w := n * pitch
	var a := _find_area(w + 1, s + 3)
	if a.x < 0:
		_err("fase %d: no hay sitio para la fila de %s" % [sim.phase + 1, item])
		return
	var cell := {"feeders": [], "tiles": [], "machines": 0}
	var mx := a.x
	var my := a.y + 2
	for i in range(n):
		var ox := mx + i * pitch + (pitch - s)
		var res := sim.place(mtype, ox, my)
		if not res["ok"]:
			_err("fase %d: no se pudo colocar %s: %s" % [sim.phase + 1, mtype, str(res["msg"])])
			continue
		cell["machines"] = int(cell["machines"]) + 1
		cell["tiles"].append(Vector2i(ox, my))
		if not sim.set_recipe(res["id"], rid):
			_err("fase %d: no se pudo elegir la receta de %s" % [sim.phase + 1, item])
		# una cinta de entrada de 2 casillas por ingrediente, bajando hacia la máquina
		for j in range(ins.size()):
			var tiles := []
			var dir := 1
			if j < s:
				# por arriba, bajando hacia la máquina
				tiles = [Vector2i(ox + j, my - 2), Vector2i(ox + j, my - 1)]
			else:
				# por la izquierda, hacia el este (la casilla de más a la izquierda del hueco queda libre)
				var fy := my + (j - s)
				tiles = [Vector2i(ox - 2, fy), Vector2i(ox - 1, fy)]
				dir = 0
			var rb := sim.place_belt_path(tiles, _belt_kind(), dir)
			if not rb["ok"]:
				_err("fase %d: cinta de entrada de %s: %s" % [sim.phase + 1, item, str(rb["msg"])])
			cell["tiles"].append_array(tiles)
			var t0: Vector2i = tiles[0]
			cell["feeders"].append([t0.y * K.N + t0.x, int(sim.db.item_index[str(ins[j])]), dir])
	# salida común por debajo de la fila y camino hasta la Base
	var row := []
	for x in range(mx, mx + w):
		row.append(Vector2i(x, my + s))
	var blocked := {}
	for t in row:
		blocked[t] = true
	var tail := _path_to_base(row.back() + Vector2i(1, 0), blocked)
	if tail.is_empty():
		_err("fase %d: no hay camino de cinta de %s a la Base" % [sim.phase + 1, item])
	else:
		row.append_array(tail)
	var ro := sim.place_belt_path(row, _belt_kind(), 0)
	if not ro["ok"] or str(ro["msg"]) != "":
		_err("fase %d: cinta de salida de %s: %s" % [sim.phase + 1, item, str(ro["msg"])])
	cell["tiles"].append_array(row)
	cells.append(cell)

func _clear_cells() -> void:
	for c in cells:
		sim.demolish_tiles(c["tiles"])
	cells = []

## Quemadores con combustible hasta cubrir la demanda de las máquinas puestas.
func _power() -> void:
	var demand := 0.0
	for b in sim.bld_list:
		var bd: Dictionary = sim.db.buildings[b.type]
		demand += float(bd.get("power_use", 0.0))
	var supply := 20.0 * burners.size()
	while supply < demand * 1.2 + 20.0:
		var a := _find_area(1, 1, 45)
		if a.x < 0:
			_err("no hay sitio para más quemadores")
			return
		var r := sim.place("burner", a.x, a.y)
		if not r["ok"]:
			_err("quemador: " + str(r["msg"]))
			return
		burners.append(r["id"])
		supply += 20.0

func _feed() -> void:
	for id in burners:
		var b: Bld = sim.blds.get(id)
		if b != null:
			b.in_buf["wood"] = 10
	for c in cells:
		for f in c["feeders"]:
			var t: int = f[0]
			if sim.b_cnt[t] == 0:
				sim._cpx = Sim.NO_PREV
				sim._cpy = Sim.NO_PREV
				sim._belt_accept(t, int(f[1]), int(f[2]), 0.0)
