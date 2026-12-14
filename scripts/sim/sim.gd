class_name Sim
extends RefCounted
## Simulación del juego a 10 ticks/s. Sin nodos: todo vive en matrices y objetos ligeros.
## Los eventos se acumulan en `events` y la interfaz los consume en el hilo principal.

const N := K.N
const MAXI := K.MAXI
const SPACING := K.SPACING
const DT := K.DT
const MAX_RENDER_ITEMS := 6000
const NO_PREV := 1.0e9

var db: DB
var seed_value: int = 1
var tick_count: int = 0
var time_s: float = 0.0

# --- mundo
var occ := PackedInt32Array()
var node_idx := PackedInt32Array()
var forest := PackedByteArray()
var nodes: Array = []
var blds: Dictionary = {}
var bld_list: Array = []
var next_id: int = 1
var base_id: int = 0
var type_count: Dictionary = {}

# --- cintas (matrices por casilla)
var b_kind := PackedByteArray()
var b_dir := PackedByteArray()
var b_in := PackedByteArray()
var b_cnt := PackedByteArray()
var b_rr := PackedByteArray()
var b_item := PackedInt32Array()
var b_pos := PackedFloat32Array()
var b_px := PackedFloat32Array()
var b_py := PackedFloat32Array()
var b_flow := PackedFloat32Array()
var belt_tiles: Dictionary = {}
var belt_order := PackedInt32Array()
var topo_dirty: bool = true
var belt_credit: Array = [0, 0, 0, 0]
var _cpx: float = NO_PREV
var _cpy: float = NO_PREV

# --- economía y progreso
var stock: Dictionary = {}
var delivered_total: Dictionary = {}
var produced_total: Dictionary = {}
var deliv_phase: Dictionary = {}
var gathered: Dictionary = {}
var phase: int = 0
var won: bool = false
var awaiting_choice: bool = false
var offer: Array = []
var upgrades_taken: Array = []
var mult: Dictionary = {"belt_speed": 0.0, "power_use": 0.0, "extraction": 0.0, "machine_speed": 0.0,
	"power_gen": 0.0, "light": 0.0, "manual": 0.0, "reward": 0.0}
var obj_idx: int = 0
var obj_base: float = 0.0
var obj_last_v: float = -1.0       # último valor visto del objetivo
var obj_still: float = 0.0         # segundos sin avanzar
var obj_done: Array = []
var events: Array = []
var play_time: float = 0.0

# --- energía
var power_supply: float = 0.0
var power_demand: float = 0.0
var power_ratio: float = 1.0

# --- manual
var gather_item: String = ""
var gather_acc: float = 0.0
var craft_recipe: String = ""
var craft_left: int = 0
var craft_progress: float = 0.0
var craft_active: bool = false

# --- edición
var undo_stack: Array = []
var dirty_chunks: Dictionary = {}
var dirty_all: bool = true

# --- luz y dibujado
var light := PackedByteArray()
var light_rgba := PackedByteArray()
## Caudal de cada casilla de cinta (0-255) para el brillo en el shader: sin redibujar.
var flow_bytes := PackedByteArray()
var reveal: bool = false
var light_dirty: bool = true
var iso: bool = true
var iso_changed: bool = false
var item_buf := PackedFloat32Array()
var item_n: int = 0
var glow_buf := PackedFloat32Array()
var glow_n: int = 0
var item_rgb := PackedFloat32Array()
var item_shape := PackedInt32Array()
var render_enabled: bool = false

func _init(p_db: DB = null, p_seed: int = 1) -> void:
	db = p_db if p_db != null else DB.new()
	seed_value = p_seed
	_alloc()

func _alloc() -> void:
	var n := N * N
	occ.resize(n)
	node_idx.resize(n)
	forest.resize(n)
	b_kind.resize(n)
	b_dir.resize(n)
	b_in.resize(n)
	b_cnt.resize(n)
	b_rr.resize(n)
	b_flow.resize(n)
	flow_bytes.resize(n)
	light.resize(n)
	b_item.resize(n * MAXI)
	b_item.fill(-1)
	b_pos.resize(n * MAXI)
	b_px.resize(n * MAXI)
	b_py.resize(n * MAXI)
	item_rgb.resize(db.item_ids.size() * 3)
	item_shape.resize(db.item_ids.size())
	for i in range(db.item_ids.size()):
		var it: Dictionary = db.items[db.item_ids[i]]
		var c := Color.html(str(it["color"]))
		item_rgb[i * 3] = c.r
		item_rgb[i * 3 + 1] = c.g
		item_rgb[i * 3 + 2] = c.b
		item_shape[i] = int(K.SHAPE_IDS.get(str(it["shape"]), 0))
	item_buf.resize(MAX_RENDER_ITEMS * 16)
	glow_buf.resize(1024 * 16)

func new_game() -> void:
	WorldGen.generate(self)
	stock = db.start["inventory"].duplicate()
	var cx := int(db.map["base"][0]) - 2
	var cy := int(db.map["base"][1]) - 2
	var b := _create_building("base", cx, cy, 0, "")
	base_id = b.id
	_begin_phase()
	topo_dirty = true
	dirty_all = true
	light_dirty = true

func _event(d: Dictionary) -> void:
	events.append(d)

func take_events() -> Array:
	var e := events
	events = []
	return e

# =====================================================================
# Construcción
# =====================================================================
func fail(msg: String) -> Dictionary:
	return {"ok": false, "msg": msg}

func okr() -> Dictionary:
	return {"ok": true, "msg": ""}

func is_unlocked(type: String) -> bool:
	return db.buildings.has(type) and int(db.buildings[type]["phase"]) <= phase

func can_afford(cost: Dictionary) -> bool:
	for k in cost:
		if int(stock.get(k, 0)) < int(cost[k]):
			return false
	return true

func missing_text(cost: Dictionary) -> String:
	var parts := []
	for k in cost:
		var have := int(stock.get(k, 0))
		if have < int(cost[k]):
			parts.append("%d %s" % [int(cost[k]) - have, db.item_name(k).to_lower()])
	return ", ".join(parts)

func spend(cost: Dictionary) -> void:
	for k in cost:
		stock[k] = int(stock.get(k, 0)) - int(cost[k])

func refund(cost: Dictionary) -> void:
	for k in cost:
		stock[k] = int(stock.get(k, 0)) + int(cost[k])

func mark_dirty_tile(x: int, y: int, s: int = 1) -> void:
	var c0x := maxi(0, (x - 1) / K.CHUNK)
	var c0y := maxi(0, (y - 1) / K.CHUNK)
	var c1x := mini(N / K.CHUNK - 1, (x + s + 1) / K.CHUNK)
	var c1y := mini(N / K.CHUNK - 1, (y + s + 1) / K.CHUNK)
	for cy in range(c0y, c1y + 1):
		for cx in range(c0x, c1x + 1):
			dirty_chunks[cx * 100 + cy] = true

func can_place(type: String, x: int, y: int) -> Dictionary:
	if not db.buildings.has(type):
		return fail("Edificio desconocido")
	var bd: Dictionary = db.buildings[type]
	if int(bd["phase"]) > phase:
		return fail("Aún bloqueado")
	var kind: String = bd["kind"]
	if kind == "belt" or K.KIND_OF.has(type):
		return can_place_belt(x, y)
	if kind == "base":
		return fail("Solo hay una Base")
	var s := int(bd["size"])
	if x < 0 or y < 0 or x + s > N or y + s > N:
		return fail("Fuera del mapa")
	var hits := {}
	for yy in range(y, y + s):
		for xx in range(x, x + s):
			var t := yy * N + xx
			if occ[t] != 0:
				return fail("Casilla ocupada")
			if b_kind[t] != 0:
				return fail("Hay una cinta")
			if forest[t] == 1:
				return fail("Hay árboles")
			if node_idx[t] != 0:
				hits[node_idx[t]] = true
	if kind == "extractor":
		if type == "woodcutter":
			if not hits.is_empty():
				return fail("No sobre un yacimiento")
			if not _trees_adjacent(x, y, s):
				return fail("Debe estar junto a árboles")
		else:
			if hits.is_empty():
				return fail("Colócalo sobre un yacimiento")
			if hits.size() > 1:
				return fail("Toca dos yacimientos")
			var nid: int = hits.keys()[0] - 1
			var node: Dictionary = nodes[nid]
			if not (node["res"] in bd["extracts"]):
				return fail("Este minero no extrae eso")
			if int(node["miner"]) != -1:
				return fail("El yacimiento ya está en uso")
	elif not hits.is_empty():
		return fail("No sobre un yacimiento")
	return okr()

func _trees_adjacent(x: int, y: int, s: int) -> bool:
	for yy in range(y - 1, y + s + 1):
		for xx in range(x - 1, x + s + 1):
			if xx >= 0 and yy >= 0 and xx < N and yy < N and forest[yy * N + xx] == 1:
				return true
	return false

func can_place_belt(x: int, y: int) -> Dictionary:
	if x < 0 or y < 0 or x >= N or y >= N:
		return fail("Fuera del mapa")
	var t := y * N + x
	if occ[t] != 0:
		return fail("Casilla ocupada")
	if forest[t] == 1:
		return fail("Hay árboles")
	if node_idx[t] != 0:
		return fail("No sobre un yacimiento")
	return okr()

func default_recipe(machine: String) -> String:
	var l := db.recipes_for_machine(machine, phase)
	return str(l[0]) if l.size() > 0 else ""

func _create_building(type: String, x: int, y: int, rot: int, recipe: String, forced_id: int = 0) -> Bld:
	var bd: Dictionary = db.buildings[type]
	var b := Bld.new()
	if forced_id > 0 and not blds.has(forced_id):
		b.id = forced_id
		next_id = maxi(next_id, forced_id + 1)
	else:
		b.id = next_id
		next_id += 1
	b.type = type
	b.x = x
	b.y = y
	b.size = int(bd["size"])
	b.rot = rot
	for yy in range(y, y + b.size):
		for xx in range(x, x + b.size):
			occ[yy * N + xx] = b.id
	var kind: String = bd["kind"]
	if kind == "extractor":
		if type == "woodcutter":
			b.item = "wood"
		else:
			for yy in range(y, y + b.size):
				for xx in range(x, x + b.size):
					var ni: int = node_idx[yy * N + xx]
					if ni != 0 and b.node == -1:
						b.node = ni - 1
			if b.node >= 0:
				nodes[b.node]["miner"] = b.id
				b.item = str(nodes[b.node]["res"])
	elif kind == "processor":
		b.recipe = recipe if recipe != "" else default_recipe(type)
	blds[b.id] = b
	type_count[type] = int(type_count.get(type, 0)) + 1
	topo_dirty = true
	light_dirty = true
	mark_dirty_tile(x, y, b.size)
	return b

func _destroy_building(b: Bld) -> void:
	for yy in range(b.y, b.y + b.size):
		for xx in range(b.x, b.x + b.size):
			occ[yy * N + xx] = 0
	for k in b.in_buf:
		stock[k] = int(stock.get(k, 0)) + int(b.in_buf[k])
	for k in b.out_buf:
		stock[k] = int(stock.get(k, 0)) + int(b.out_buf[k])
	if b.node >= 0 and b.node < nodes.size():
		nodes[b.node]["miner"] = -1
	blds.erase(b.id)
	type_count[b.type] = maxi(0, int(type_count.get(b.type, 0)) - 1)
	topo_dirty = true
	light_dirty = true
	mark_dirty_tile(b.x, b.y, b.size)

func place(type: String, x: int, y: int, rot: int = 0, record: bool = true, recipe: String = "") -> Dictionary:
	var bd: Dictionary = db.buildings.get(type, {})
	if bd.is_empty():
		return fail("Edificio desconocido")
	if K.KIND_OF.has(type):
		var ops := []
		var r := _place_belt_tile(x, y, int(K.KIND_OF[type]), rot, ops)
		if record and ops.size() > 0:
			_push_undo(ops)
		return r
	var chk := can_place(type, x, y)
	if not chk["ok"]:
		return chk
	var cost: Dictionary = bd["cost"]
	if not can_afford(cost):
		return fail("Faltan: " + missing_text(cost))
	spend(cost)
	var b := _create_building(type, x, y, rot, recipe)
	if record:
		_push_undo([{"op": "add", "id": b.id}])
	_event({"t": "built", "type": type, "x": x, "y": y})
	var res := okr()
	res["id"] = b.id
	return res

func building_at(x: int, y: int) -> Bld:
	if x < 0 or y < 0 or x >= N or y >= N:
		return null
	var id: int = occ[y * N + x]
	return blds.get(id) if id != 0 else null

func demolish_at(x: int, y: int, ops: Array = [], record: bool = true) -> Dictionary:
	if x < 0 or y < 0 or x >= N or y >= N:
		return fail("Fuera del mapa")
	var t := y * N + x
	var own := ops.is_empty() and record
	var local := ops
	if b_kind[t] != 0:
		var k0: int = b_kind[t]
		var d0: int = b_dir[t]
		_belt_sell(k0)
		_set_belt_raw(t, 0, 0)
		local.append({"op": "belt", "t": t, "k0": k0, "d0": d0, "k1": 0, "d1": 0})
		if own:
			_push_undo(local)
		return okr()
	var b := building_at(x, y)
	if b == null:
		return fail("No hay nada")
	if b.type == "base":
		return fail("La Base no se puede demoler")
	refund(db.buildings[b.type]["cost"])
	local.append({"op": "del", "data": b.to_dict()})
	_destroy_building(b)
	if own:
		_push_undo(local)
	_event({"t": "demolished", "x": x, "y": y})
	return okr()

func demolish_tiles(tiles: Array) -> int:
	var ops := []
	var n := 0
	var seen := {}
	for p in tiles:
		var v: Vector2i = p
		var key := v.y * N + v.x
		if seen.has(key):
			continue
		seen[key] = true
		var b := building_at(v.x, v.y)
		if b != null:
			for yy in range(b.y, b.y + b.size):
				for xx in range(b.x, b.x + b.size):
					seen[yy * N + xx] = true
		var tmp := []
		var r := demolish_at(v.x, v.y, tmp, false)
		if r["ok"]:
			ops.append_array(tmp)
			n += 1
	if ops.size() > 0:
		_push_undo(ops)
	return n

# --- cintas: coste, colocación y trazado
func _tier_cost(kind: int) -> Dictionary:
	return db.buildings[K.TYPE_OF_KIND[kind]]["cost"]

func _belt_buy(kind: int) -> bool:
	if kind >= 1 and kind <= 3:
		if int(belt_credit[kind]) == 1:
			var c := _tier_cost(kind)
			if not can_afford(c):
				return false
			spend(c)
			belt_credit[kind] = 0
		else:
			belt_credit[kind] = 1
		return true
	var cost := _tier_cost(kind)
	if not can_afford(cost):
		return false
	spend(cost)
	return true

func _belt_sell(kind: int) -> void:
	if kind >= 1 and kind <= 3:
		if int(belt_credit[kind]) == 1:
			belt_credit[kind] = 0
		else:
			refund(_tier_cost(kind))
			belt_credit[kind] = 1
	elif kind >= 4:
		refund(_tier_cost(kind))

func _clear_slots(t: int) -> void:
	for i in range(MAXI):
		b_item[t * MAXI + i] = -1
	b_cnt[t] = 0

func _dump_items(t: int) -> void:
	for i in range(MAXI):
		var it: int = b_item[t * MAXI + i]
		if it >= 0:
			var id: String = db.item_ids[it]
			stock[id] = int(stock.get(id, 0)) + 1
	_clear_slots(t)

func _set_belt_raw(t: int, kind: int, d: int) -> void:
	var oldk: int = b_kind[t]
	var x := t % N
	var y := t / N
	if kind == 0:
		if oldk != 0:
			_dump_items(t)
			belt_tiles.erase(t)
		b_kind[t] = 0
	else:
		var keep := oldk >= 1 and oldk <= 3 and kind >= 1 and kind <= 3
		if oldk == 0:
			belt_tiles[t] = true
			_clear_slots(t)
			b_in[t] = d
		elif not keep:
			_dump_items(t)
		b_kind[t] = kind
		b_dir[t] = d
		b_flow[t] = 0.0
	topo_dirty = true
	light_dirty = true
	mark_dirty_tile(x, y, 1)

func _place_belt_tile(x: int, y: int, kind: int, d: int, ops: Array) -> Dictionary:
	var type: String = K.TYPE_OF_KIND[kind]
	if int(db.buildings[type]["phase"]) > phase:
		return fail("Aún bloqueado")
	var chk := can_place_belt(x, y)
	if not chk["ok"]:
		return chk
	var t := y * N + x
	var k0: int = b_kind[t]
	var d0: int = b_dir[t]
	if k0 == kind and d0 == d:
		return okr()
	if k0 != kind:
		if not _belt_buy(kind):
			return fail("Faltan: " + missing_text(_tier_cost(kind)))
		if k0 > 0:
			_belt_sell(k0)
	_set_belt_raw(t, kind, d)
	ops.append({"op": "belt", "t": t, "k0": k0, "d0": d0, "k1": kind, "d1": d})
	return okr()

static func dir_between(a: Vector2i, b: Vector2i) -> int:
	var dx := b.x - a.x
	var dy := b.y - a.y
	if dx == 1 and dy == 0:
		return 0
	if dx == 0 and dy == 1:
		return 1
	if dx == -1 and dy == 0:
		return 2
	if dx == 0 and dy == -1:
		return 3
	return -1

## Traza una cinta por una lista de casillas contiguas; los giros salen solos.
func place_belt_path(tiles: Array, kind: int, default_dir: int = 0) -> Dictionary:
	var ops := []
	var msg := ""
	var last := default_dir
	for i in range(tiles.size()):
		var p: Vector2i = tiles[i]
		var d := -1
		if i < tiles.size() - 1:
			d = dir_between(p, tiles[i + 1])
		if d < 0:
			d = last
			if i > 0 and i == tiles.size() - 1:
				d = _end_dir_toward_building(tiles, d)
		last = d
		var r := _place_belt_tile(p.x, p.y, kind, d, ops)
		if not r["ok"]:
			msg = r["msg"]
			if str(msg).begins_with("Faltan"):
				break
	if ops.size() > 0:
		_push_undo(ops)
		_event({"t": "belts", "n": ops.size()})
	return {"ok": ops.size() > 0, "msg": msg, "placed": ops.size()}

## El último tramo de una cinta se gira solo hacia el edificio que tiene al lado
## (si delante no hay nada), para que entregue sin tener que arrastrar hasta dentro.
## Nunca hacia el edificio del que sale la cinta (el que toca su primera casilla).
func _end_dir_toward_building(tiles: Array, d: int) -> int:
	var p: Vector2i = tiles.back()
	var fx := p.x + int(K.DX[d])
	var fy := p.y + int(K.DY[d])
	if fx >= 0 and fy >= 0 and fx < N and fy < N:
		var ft := fy * N + fx
		if occ[ft] != 0 or b_kind[ft] != 0:
			return d
	var src := {}
	var p0: Vector2i = tiles[0]
	for dd in range(4):
		var sx := p0.x + int(K.DX[dd])
		var sy := p0.y + int(K.DY[dd])
		if sx >= 0 and sy >= 0 and sx < N and sy < N and occ[sy * N + sx] != 0:
			src[occ[sy * N + sx]] = true
	var back := (d + 2) % 4
	var best := -1
	for dd in [(d + 1) % 4, (d + 3) % 4]:
		if dd == back:
			continue
		var nx := p.x + int(K.DX[dd])
		var ny := p.y + int(K.DY[dd])
		if nx < 0 or ny < 0 or nx >= N or ny >= N:
			continue
		var bid: int = occ[ny * N + nx]
		if bid == 0 or src.has(bid):
			continue
		if bid == base_id:
			return dd
		if best < 0:
			best = dd
	return best if best >= 0 else d

func set_recipe(bid: int, recipe: String) -> bool:
	var b: Bld = blds.get(bid)
	if b == null or not db.recipes.has(recipe):
		return false
	var r: Dictionary = db.recipes[recipe]
	if r["machine"] != b.type or int(r["phase"]) > phase:
		return false
	if b.recipe == recipe:
		return true
	for k in b.in_buf:
		stock[k] = int(stock.get(k, 0)) + int(b.in_buf[k])
	for k in b.out_buf:
		stock[k] = int(stock.get(k, 0)) + int(b.out_buf[k])
	b.in_buf = {}
	b.out_buf = {}
	b.recipe = recipe
	b.progress = 0.0
	b.running = false
	mark_dirty_tile(b.x, b.y, b.size)
	return true

func add_fuel(bid: int) -> int:
	var b: Bld = blds.get(bid)
	if b == null:
		return 0
	var bd: Dictionary = db.buildings[b.type]
	if bd["kind"] != "generator":
		return 0
	var moved := 0
	for fuel in bd["fuel"]:
		var have := int(stock.get(fuel, 0))
		var room := _fuel_cap(bd, fuel) - int(b.in_buf.get(fuel, 0))
		var n := mini(have, maxi(room, 0))
		if n > 0:
			stock[fuel] = have - n
			b.in_buf[fuel] = int(b.in_buf.get(fuel, 0)) + n
			moved += n
	return moved

func _fuel_cap(bd: Dictionary, fuel: String) -> int:
	return maxi(5, int(float(bd["fuel"][fuel]) / 3.0))

# =====================================================================
# Deshacer
# =====================================================================
func _push_undo(ops: Array) -> void:
	if ops.is_empty():
		return
	undo_stack.append(ops)
	if undo_stack.size() > 40:
		undo_stack.pop_front()

func can_undo() -> bool:
	return undo_stack.size() > 0

func undo() -> bool:
	if undo_stack.is_empty():
		return false
	var ops: Array = undo_stack.pop_back()
	for i in range(ops.size() - 1, -1, -1):
		var o: Dictionary = ops[i]
		match o["op"]:
			"add":
				var b: Bld = blds.get(int(o["id"]))
				if b != null:
					refund(db.buildings[b.type]["cost"])
					_destroy_building(b)
			"del":
				var d: Dictionary = o["data"]
				var type := str(d["type"])
				var cost: Dictionary = db.buildings[type]["cost"]
				if can_afford(cost):
					spend(cost)
				var nb := _create_building(type, int(d["x"]), int(d["y"]), int(d["rot"]), str(d.get("recipe", "")), int(d.get("id", 0)))
				nb.progress = 0.0
			"belt":
				var t := int(o["t"])
				var cur: int = b_kind[t]
				var k0 := int(o["k0"])
				if cur != k0:
					if k0 > 0:
						_belt_buy(k0)
					if cur > 0:
						_belt_sell(cur)
				_set_belt_raw(t, k0, int(o["d0"]))
	_event({"t": "undo"})
	return true

# =====================================================================
# Copiar y pegar
# =====================================================================
func copy_region(x0: int, y0: int, x1: int, y1: int) -> Dictionary:
	var ax := mini(x0, x1)
	var ay := mini(y0, y1)
	var bx := maxi(x0, x1)
	var by := maxi(y0, y1)
	var bp := {"w": bx - ax + 1, "h": by - ay + 1, "bld": [], "belts": []}
	for b in blds.values():
		if b.type == "base":
			continue
		if b.x >= ax and b.y >= ay and b.x + b.size - 1 <= bx and b.y + b.size - 1 <= by:
			bp["bld"].append({"type": b.type, "dx": b.x - ax, "dy": b.y - ay, "rot": b.rot, "recipe": b.recipe, "size": b.size})
	for yy in range(ay, by + 1):
		for xx in range(ax, bx + 1):
			var t := yy * N + xx
			if b_kind[t] != 0:
				bp["belts"].append({"kind": int(b_kind[t]), "dx": xx - ax, "dy": yy - ay, "dir": int(b_dir[t])})
	return bp

static func blueprint_rotated(bp: Dictionary, turns: int) -> Dictionary:
	var cur := bp
	for _i in range(turns % 4):
		var w := int(cur["w"])
		var h := int(cur["h"])
		var nb := {"w": h, "h": w, "bld": [], "belts": []}
		for e in cur["bld"]:
			var s := int(e["size"])
			nb["bld"].append({"type": e["type"], "dx": h - (int(e["dy"]) + s), "dy": int(e["dx"]),
				"rot": (int(e["rot"]) + 1) % 4, "recipe": e["recipe"], "size": s})
		for e in cur["belts"]:
			nb["belts"].append({"kind": e["kind"], "dx": h - (int(e["dy"]) + 1), "dy": int(e["dx"]), "dir": (int(e["dir"]) + 1) % 4})
		cur = nb
	return cur

func paste_preview(bp: Dictionary, ox: int, oy: int) -> Array:
	var r := []
	for e in bp["bld"]:
		var c := can_place(str(e["type"]), ox + int(e["dx"]), oy + int(e["dy"]))
		r.append({"x": ox + int(e["dx"]), "y": oy + int(e["dy"]), "s": int(e["size"]), "ok": c["ok"]})
	for e in bp["belts"]:
		var c := can_place_belt(ox + int(e["dx"]), oy + int(e["dy"]))
		r.append({"x": ox + int(e["dx"]), "y": oy + int(e["dy"]), "s": 1, "ok": c["ok"]})
	return r

func paste_apply(bp: Dictionary, ox: int, oy: int) -> Dictionary:
	var ops := []
	var placed := 0
	var skipped := 0
	var lacking := false
	for e in bp["bld"]:
		var type := str(e["type"])
		var x := ox + int(e["dx"])
		var y := oy + int(e["dy"])
		if K.KIND_OF.has(type):
			continue
		var chk := can_place(type, x, y)
		var cost: Dictionary = db.buildings[type]["cost"]
		if not chk["ok"]:
			skipped += 1
		elif not can_afford(cost):
			lacking = true
			skipped += 1
		else:
			spend(cost)
			var b := _create_building(type, x, y, int(e["rot"]), str(e["recipe"]))
			ops.append({"op": "add", "id": b.id})
			placed += 1
	for e in bp["belts"]:
		var r := _place_belt_tile(ox + int(e["dx"]), oy + int(e["dy"]), int(e["kind"]), int(e["dir"]), ops)
		if r["ok"]:
			placed += 1
		else:
			skipped += 1
			if str(r["msg"]).begins_with("Faltan"):
				lacking = true
	_push_undo(ops)
	if placed > 0:
		_event({"t": "pasted", "n": placed})
	return {"ok": placed > 0, "placed": placed, "skipped": skipped, "lacking": lacking}

# =====================================================================
# Topología
# =====================================================================
func _next_tile(t: int) -> int:
	var d: int = b_dir[t]
	var x: int = t % N + int(K.DX[d])
	var y: int = t / N + int(K.DY[d])
	if x < 0 or y < 0 or x >= N or y >= N:
		return -1
	return y * N + x

func _rebuild_topology() -> void:
	topo_dirty = false
	bld_list = blds.values()
	var rev := {}
	var queue: Array = []
	for t in belt_tiles:
		var n := _next_tile(t)
		if n >= 0 and b_kind[n] != 0 and b_kind[n] != K.KIND_CROSS:
			if not rev.has(n):
				rev[n] = []
			rev[n].append(t)
		else:
			queue.append(t)
	var order := PackedInt32Array()
	var seen := {}
	var qi := 0
	for t in queue:
		seen[t] = true
	while qi < queue.size():
		var t: int = queue[qi]
		qi += 1
		order.append(t)
		if rev.has(t):
			for p in rev[t]:
				if not seen.has(p):
					seen[p] = true
					queue.append(p)
	for t in belt_tiles:
		if not seen.has(t):
			order.append(t)
	belt_order = order

# =====================================================================
# Paso de simulación
# =====================================================================
func step(dt: float = DT) -> void:
	if topo_dirty:
		_rebuild_topology()
	tick_count += 1
	time_s += dt
	play_time += dt
	_step_machines(dt)
	_step_belts(dt)
	_step_manual(dt)
	if tick_count % 10 == 0:
		_slow_step()
	if render_enabled:
		fill_render()

func fast_forward(seconds: float) -> void:
	var was := render_enabled
	render_enabled = false
	var n := int(seconds / DT)
	for _i in range(n):
		step(DT)
	render_enabled = was

# --- máquinas
func _step_machines(dt: float) -> void:
	var supply := 0.0
	var demand := 0.0
	var pr := power_ratio
	var mspeed := 1.0 + float(mult["machine_speed"])
	var pmul := maxf(0.1, 1.0 + float(mult["power_use"]))
	for b in bld_list:
		var bd: Dictionary = db.buildings[b.type]
		var kind: String = bd["kind"]
		b.active = false
		if kind == "processor":
			_step_processor(b, bd, dt, pr, mspeed)
		elif kind == "extractor":
			_step_extractor(b, bd, dt, pr)
		elif kind == "generator":
			supply += _step_generator(b, bd, dt)
		if b.active:
			demand += float(bd["power_use"]) * pmul
		if b.out_buf.size() > 0:
			_push_out(b)
		var up := 1.0 if (b.running or b.active) else 0.0
		b.eff = b.eff * 0.995 + up * 0.005
	power_supply = supply
	power_demand = demand
	power_ratio = 1.0 if demand <= 0.0001 else clampf(supply / demand, 0.0, 1.0)

func _step_processor(b: Bld, bd: Dictionary, dt: float, pr: float, mspeed: float) -> void:
	if b.type == "storage" or b.recipe == "":
		b.status = K.ST_IDLE if b.type == "storage" else K.ST_NO_RECIPE
		return
	var r: Dictionary = db.recipes[b.recipe]
	if b.running:
		b.active = true
		if pr <= 0.0001:
			b.status = K.ST_NO_POWER
			return
		b.status = K.ST_OK
		b.progress += dt * pr * mspeed
		if b.progress >= float(r["cycle"]):
			b.progress = 0.0
			b.running = false
			b.made += 1
			for it in r["batch_out"]:
				b.out_buf[it] = int(b.out_buf.get(it, 0)) + int(r["batch_out"][it])
				produced_total[it] = int(produced_total.get(it, 0)) + int(r["batch_out"][it])
		return
	# ¿hay entradas y sitio para la salida?
	for it in r["batch_in"]:
		if int(b.in_buf.get(it, 0)) < int(r["batch_in"][it]):
			b.status = K.ST_NO_INPUT
			return
	for it in r["batch_out"]:
		if int(b.out_buf.get(it, 0)) + int(r["batch_out"][it]) > int(r["batch_out"][it]) * 3:
			b.status = K.ST_OUT_BLOCKED
			return
	for it in r["batch_in"]:
		b.in_buf[it] = int(b.in_buf[it]) - int(r["batch_in"][it])
	b.running = true
	b.progress = 0.0
	b.active = true
	b.status = K.ST_OK

func _step_extractor(b: Bld, bd: Dictionary, dt: float, pr: float) -> void:
	var item := b.item
	if item == "":
		b.status = K.ST_IDLE
		return
	if int(b.out_buf.get(item, 0)) >= 4:
		b.status = K.ST_OUT_BLOCKED
		b.running = false
		return
	var needs_power := float(bd["power_use"]) > 0.0
	b.active = true
	b.running = true
	if needs_power and pr <= 0.0001:
		b.status = K.ST_NO_POWER
		return
	var rate := float(bd["rate"]) * (1.0 + float(mult["extraction"]))
	if b.type != "woodcutter" and b.node >= 0:
		rate *= float(nodes[b.node]["mult"])
	var eff := pr if needs_power else 1.0
	b.acc += rate / 60.0 * dt * eff
	b.status = K.ST_OK
	if b.acc >= 1.0:
		b.acc -= 1.0
		b.made += 1
		b.out_buf[item] = int(b.out_buf.get(item, 0)) + 1
		produced_total[item] = int(produced_total.get(item, 0)) + 1

func _step_generator(b: Bld, bd: Dictionary, dt: float) -> float:
	var fuel: String = str(bd["fuel"].keys()[0])
	var per_min: float = float(bd["fuel"][fuel])
	if b.burn_left > 0.0:
		b.burn_left -= dt
	if b.burn_left <= 0.0:
		if int(b.in_buf.get(fuel, 0)) > 0:
			b.in_buf[fuel] = int(b.in_buf[fuel]) - 1
			b.burn_left = 60.0 / per_min
		else:
			b.burn_left = 0.0
	if b.burn_left > 0.0:
		b.status = K.ST_OK
		b.running = true
		b.made = maxi(b.made, 1)
		return float(bd["power_gen"]) * (1.0 + float(mult["power_gen"]))
	b.status = K.ST_NO_FUEL
	b.running = false
	return 0.0

func _bld_accept(b: Bld, item_id: String) -> bool:
	var bd: Dictionary = db.buildings[b.type]
	var kind: String = bd["kind"]
	if kind == "base":
		stock[item_id] = int(stock.get(item_id, 0)) + 1
		delivered_total[item_id] = int(delivered_total.get(item_id, 0)) + 1
		deliv_phase[item_id] = int(deliv_phase.get(item_id, 0)) + 1
		_event({"t": "deliver", "item": item_id})
		return true
	if kind == "generator":
		if bd["fuel"].has(item_id) and int(b.in_buf.get(item_id, 0)) < _fuel_cap(bd, item_id):
			b.in_buf[item_id] = int(b.in_buf.get(item_id, 0)) + 1
			return true
		return false
	if b.type == "storage":
		var total := 0
		for k in b.out_buf:
			total += int(b.out_buf[k])
		if total < 300:
			b.out_buf[item_id] = int(b.out_buf.get(item_id, 0)) + 1
			return true
		return false
	if kind == "processor" and b.recipe != "":
		var r: Dictionary = db.recipes[b.recipe]
		if r["batch_in"].has(item_id):
			var cap := maxi(2, int(r["batch_in"][item_id]) * 2)
			if int(b.in_buf.get(item_id, 0)) < cap:
				b.in_buf[item_id] = int(b.in_buf.get(item_id, 0)) + 1
				return true
	return false

func _push_out(b: Bld) -> void:
	var pushes := 0
	for item_id in b.out_buf.keys():
		while int(b.out_buf[item_id]) > 0 and pushes < 2:
			if not _try_push(b, item_id):
				break
			b.out_buf[item_id] = int(b.out_buf[item_id]) - 1
			pushes += 1
		if int(b.out_buf[item_id]) <= 0:
			b.out_buf.erase(item_id)

func _try_push(b: Bld, item_id: String) -> bool:
	var idx: int = db.item_index[item_id]
	var s := b.size
	var perim := 4 * s
	for j in range(perim):
		var q := (b.rr + j) % perim
		var tx := 0
		var ty := 0
		var od := 0
		if q < s:
			tx = b.x + q
			ty = b.y - 1
			od = 3
		elif q < 2 * s:
			tx = b.x + s
			ty = b.y + (q - s)
			od = 0
		elif q < 3 * s:
			tx = b.x + (q - 2 * s)
			ty = b.y + s
			od = 1
		else:
			tx = b.x - 1
			ty = b.y + (q - 3 * s)
			od = 2
		if tx < 0 or ty < 0 or tx >= N or ty >= N:
			continue
		var t := ty * N + tx
		var ok := false
		_cpx = NO_PREV
		_cpy = NO_PREV
		if b_kind[t] != 0:
			ok = _belt_accept(t, idx, od, 0.0)
		elif occ[t] != 0 and occ[t] != b.id:
			var other: Bld = blds.get(occ[t])
			if other != null:
				ok = _bld_accept(other, item_id)
		if ok:
			b.rr = (q + 1) % perim
			return true
	return false

# --- cintas
func _belt_accept(n: int, item: int, d: int, e: float) -> bool:
	var k: int = b_kind[n]
	var nd: int = b_dir[n]
	if k <= 3:
		if nd == (d + 2) % 4:
			return false
		var c: int = b_cnt[n]
		if c >= MAXI:
			return false
		if c > 0 and b_pos[n * MAXI + c - 1] - e < SPACING - 0.0001:
			return false
		var s := n * MAXI + c
		b_item[s] = item
		b_pos[s] = e
		b_px[s] = _cpx
		b_py[s] = _cpy
		b_cnt[n] = c + 1
		b_in[n] = d
		return true
	if k == K.KIND_SPLIT or k == K.KIND_MERGE:
		if k == K.KIND_MERGE and nd == (d + 2) % 4:
			return false
		if b_cnt[n] > 0:
			return false
		var s2 := n * MAXI
		b_item[s2] = item
		b_pos[s2] = float(d)
		b_px[s2] = _cpx
		b_py[s2] = _cpy
		b_cnt[n] = 1
		return true
	# cruce (puente): dos carriles independientes
	var lane := d % 2
	var s3 := n * MAXI + lane
	if b_item[s3] >= 0:
		return false
	b_item[s3] = item
	b_pos[s3] = float(d)
	b_px[s3] = _cpx
	b_py[s3] = _cpy
	b_cnt[n] = b_cnt[n] + 1
	return true

func _accept_at(n: int, item: int, d: int, e: float) -> bool:
	if b_kind[n] != 0:
		return _belt_accept(n, item, d, e)
	var bid: int = occ[n]
	if bid != 0:
		var b: Bld = blds.get(bid)
		if b != null:
			return _bld_accept(b, db.item_ids[item])
	return false

func _step_belts(dt: float) -> void:
	var sm := 1.0 + float(mult["belt_speed"])
	for t in belt_order:
		var k: int = b_kind[t]
		if b_cnt[t] == 0:
			continue
		if k <= 3:
			_step_belt(t, float(K.BELT_SPEED[k]) * sm * dt)
		elif k == K.KIND_CROSS:
			_step_cross(t)
		else:
			_step_router(t, k)

func _step_belt(t: int, adv: float) -> void:
	var base := t * MAXI
	var i := 0
	while i < b_cnt[t]:
		var s := base + i
		var p: float = b_pos[s] + adv
		if i == 0:
			if p >= 1.0:
				var n := _next_tile(t)
				if n >= 0:
					_cpx = b_px[s]
					_cpy = b_py[s]
					if _accept_at(n, b_item[s], b_dir[t], p - 1.0):
						_pop_front(t)
						b_flow[t] += 1.0
						continue
				p = 0.9999
		else:
			var lim: float = b_pos[s - 1] - SPACING
			if p > lim:
				p = lim
			if p < b_pos[s]:
				p = b_pos[s]
		b_pos[s] = p
		i += 1

func _pop_front(t: int) -> void:
	var base := t * MAXI
	var c: int = b_cnt[t]
	for j in range(c - 1):
		b_item[base + j] = b_item[base + j + 1]
		b_pos[base + j] = b_pos[base + j + 1]
		b_px[base + j] = b_px[base + j + 1]
		b_py[base + j] = b_py[base + j + 1]
	b_item[base + c - 1] = -1
	b_cnt[t] = c - 1

func _try_out(t: int, dd: int, item: int) -> bool:
	var x: int = t % N + int(K.DX[dd])
	var y: int = t / N + int(K.DY[dd])
	if x < 0 or y < 0 or x >= N or y >= N:
		return false
	return _accept_at(y * N + x, item, dd, 0.0)

func _step_router(t: int, k: int) -> void:
	var s := t * MAXI
	var item: int = b_item[s]
	if item < 0:
		b_cnt[t] = 0
		return
	var din := int(b_pos[s])
	_cpx = b_px[s]
	_cpy = b_py[s]
	if k == K.KIND_MERGE:
		if _try_out(t, b_dir[t], item):
			b_item[s] = -1
			b_cnt[t] = 0
			b_flow[t] += 1.0
		return
	var r: int = b_rr[t]
	for j in range(3):
		var c := (j + r) % 3
		var dd := din
		if c == 1:
			dd = (din + 1) % 4
		elif c == 2:
			dd = (din + 3) % 4
		if _try_out(t, dd, item):
			b_item[s] = -1
			b_cnt[t] = 0
			b_rr[t] = (c + 1) % 3
			b_flow[t] += 1.0
			return

func _step_cross(t: int) -> void:
	for lane in range(2):
		var s := t * MAXI + lane
		var item: int = b_item[s]
		if item >= 0:
			_cpx = b_px[s]
			_cpy = b_py[s]
			if _try_out(t, int(b_pos[s]), item):
				b_item[s] = -1
				b_cnt[t] = maxi(0, b_cnt[t] - 1)
				b_flow[t] += 1.0

# --- recolección y fabricación manual
func set_gather(res: String) -> bool:
	if res == "":
		gather_item = ""
		return true
	if not (res in db.start["manual"]["gatherable"]):
		return false
	gather_item = res
	gather_acc = 0.0
	return true

func start_craft(recipe_id: String, count: int = 1) -> Dictionary:
	if not db.recipes.has(recipe_id):
		return fail("Receta desconocida")
	var r: Dictionary = db.recipes[recipe_id]
	if not (r["machine"] in db.start["manual"]["craft_machines"]):
		return fail("Solo se fabrica a mano con fundidora o constructor")
	if int(r["phase"]) > phase:
		return fail("Aún bloqueada")
	if not can_afford(r["batch_in"]):
		return fail("Faltan: " + missing_text(r["batch_in"]))
	craft_recipe = recipe_id
	craft_left = maxi(1, count)
	craft_progress = 0.0
	craft_active = false
	return okr()

func cancel_craft() -> void:
	if craft_active and craft_recipe != "":
		refund(db.recipes[craft_recipe]["batch_in"])
	craft_recipe = ""
	craft_left = 0
	craft_active = false
	craft_progress = 0.0

func _step_manual(dt: float) -> void:
	var speed := 1.0 + float(mult["manual"])
	if gather_item != "":
		gather_acc += float(db.start["manual"]["gather_per_min"]) / 60.0 * dt * speed
		if gather_acc >= 1.0:
			gather_acc -= 1.0
			stock[gather_item] = int(stock.get(gather_item, 0)) + 1
			gathered[gather_item] = int(gathered.get(gather_item, 0)) + 1
			_event({"t": "gather", "item": gather_item})
	if craft_left > 0 and craft_recipe != "":
		var r: Dictionary = db.recipes[craft_recipe]
		if not craft_active:
			if can_afford(r["batch_in"]):
				spend(r["batch_in"])
				craft_active = true
				craft_progress = 0.0
			else:
				_event({"t": "craft_stopped"})
				craft_left = 0
				craft_recipe = ""
				return
		craft_progress += dt * speed * float(db.start["manual"]["craft_speed_factor"])
		if craft_progress >= float(r["cycle"]):
			craft_active = false
			craft_progress = 0.0
			craft_left -= 1
			for it in r["batch_out"]:
				stock[it] = int(stock.get(it, 0)) + int(r["batch_out"][it])
				produced_total[it] = int(produced_total.get(it, 0)) + int(r["batch_out"][it])
			_event({"t": "crafted", "recipe": craft_recipe})
			if craft_left <= 0:
				craft_recipe = ""

# --- cada segundo
func _slow_step() -> void:
	for t in belt_tiles:
		b_flow[t] *= 0.85
		flow_bytes[t] = int(clampf(b_flow[t] / 3.0, 0.0, 1.0) * 255.0)
	for b in bld_list:
		var bad: bool = b.status == K.ST_OUT_BLOCKED or b.status == K.ST_NO_FUEL or b.status == K.ST_NO_POWER
		if b.status == K.ST_NO_INPUT and b.type != "storage":
			bad = true
		if b.status == K.ST_NO_RECIPE:
			bad = true
		if b.status == K.ST_IDLE and str(db.buildings[b.type].get("kind", "")) == "extractor":
			bad = true
		if bad:
			b.stuck += 1.0
		else:
			b.stuck = 0.0
	_check_objective()
	_check_phase()
	if light_dirty or tick_count % 20 == 0:
		update_light()
		_event({"t": "light"})

func jam_list(min_seconds: float = 20.0) -> Array:
	var r := []
	for b in bld_list:
		if b.type == "base" or b.type == "storage":
			continue
		if b.stuck >= min_seconds:
			r.append({"id": b.id, "type": b.type, "x": b.x, "y": b.y, "status": b.status})
	return r

# =====================================================================
# Fases, objetivos y mejoras
# =====================================================================
func goal() -> Dictionary:
	return db.milestone(phase)

func goal_progress() -> Array:
	var r := []
	var m := goal()
	if m.is_empty():
		return r
	for it in m["delivery"]:
		r.append({"item": it, "have": mini(int(deliv_phase.get(it, 0)), int(m["delivery"][it])), "need": int(m["delivery"][it])})
	return r

func _check_phase() -> void:
	if awaiting_choice or won:
		return
	var m := goal()
	if m.is_empty():
		return
	for it in m["delivery"]:
		if int(deliv_phase.get(it, 0)) < int(m["delivery"][it]):
			return
	if phase >= db.last_phase:
		won = true
		_event({"t": "victory"})
		return
	awaiting_choice = true
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + phase * 977
	var pool: Array = db.upgrade_ids.duplicate()
	var out := []
	while out.size() < 3 and pool.size() > 0:
		var i := rng.randi_range(0, pool.size() - 1)
		out.append(pool[i])
		pool.remove_at(i)
	offer = out
	_event({"t": "phase_complete", "phase": phase})

func choose_upgrade(id: String) -> bool:
	if not awaiting_choice or not (id in offer):
		return false
	upgrades_taken.append(id)
	_recompute_mult()
	awaiting_choice = false
	offer = []
	var old := phase
	phase += 1
	var nb := []
	for bid in db.building_ids:
		if int(db.buildings[bid]["phase"]) == phase:
			nb.append(bid)
	var nr := []
	for rid in db.recipe_ids:
		if int(db.recipes[rid]["phase"]) == phase:
			nr.append(rid)
	_begin_phase()
	light_dirty = true
	_event({"t": "phase_unlocked", "phase": phase, "from": old, "buildings": nb, "recipes": nr, "upgrade": id})
	return true

func _recompute_mult() -> void:
	for k in mult:
		mult[k] = 0.0
	for id in upgrades_taken:
		var eff: Dictionary = db.upgrades[id]["effects"]
		for k in eff:
			mult[k] = float(mult.get(k, 0.0)) + float(eff[k])

func _begin_phase() -> void:
	deliv_phase = {}
	obj_idx = 0
	_set_obj_baseline()

func current_objective() -> Dictionary:
	var l := db.objectives_of(phase)
	if obj_idx >= l.size():
		return {}
	return l[obj_idx]

func objective_value(o: Dictionary) -> float:
	var p: Dictionary = o["params"]
	match str(o["type"]):
		"gather": return float(gathered.get(p["res"], 0)) - obj_base
		"build": return float(working_count(str(p["type"])))
		"power": return power_supply
		"belts": return float(belt_tiles.size())
		"deliver": return float(delivered_total.get(p["item"], 0)) - obj_base
		"produce": return float(produced_total.get(p["item"], 0)) - obj_base
		"stock": return float(stock.get(p["item"], 0))
	return 0.0

func objective_target(o: Dictionary) -> float:
	var p: Dictionary = o["params"]
	if str(o["type"]) == "power":
		return float(p["mw"])
	return float(p["n"])

## Máquinas de un tipo que ya han funcionado. Las de producir solo cuentan
## cuando han fabricado algo; generadores y logística cuentan al colocarlos.
func working_count(type: String) -> int:
	var kind := str(db.buildings.get(type, {}).get("kind", ""))
	if kind != "processor" and kind != "extractor":
		return int(type_count.get(type, 0))
	var n := 0
	for b in bld_list:
		if b.type == type and b.made > 0:
			n += 1
	return n

## Qué sale de una máquina (receta o recurso que extrae).
func _bld_outputs(b: Bld) -> Array:
	if b.recipe != "" and db.recipes.has(b.recipe):
		return db.recipes[b.recipe]["outputs"].keys()
	if b.item != "":
		return [b.item]
	return []

## Explica por qué el objetivo actual no avanza ("" si va bien o es pronto).
func objective_problem() -> String:
	var o := current_objective()
	if o.is_empty():
		return ""
	var p: Dictionary = o["params"]
	match str(o["type"]):
		"build":
			var t := str(p["type"])
			for b in bld_list:
				if b.type == t and b.made == 0 and b.status != K.ST_OK:
					return "Tu %s aún no funciona: %s." % [db.building_name(t), _status_hint(b)]
		"power":
			if power_supply < float(p["mw"]):
				for b in bld_list:
					if b.status == K.ST_NO_FUEL:
						return "Tu %s está sin combustible: tócalo y pulsa «Añadir combustible»." % db.building_name(b.type)
		"deliver", "produce":
			if obj_still < 25.0:
				return ""
			var item := str(p["item"])
			var makers := []
			for b in bld_list:
				if _bld_outputs(b).has(item):
					makers.append(b)
			if makers.is_empty():
				return "Ninguna máquina fabrica %s todavía. Pon una y elige esa receta." % db.item_name(item).to_lower()
			for b in makers:
				if b.status != K.ST_OK:
					return "Tu %s (%s) está parada: %s." % [db.building_name(b.type), db.item_name(item).to_lower(), _status_hint(b)]
			if str(o["type"]) == "deliver":
				return "Se fabrica %s pero no llega a la Base: revisa que la cinta acabe tocando la Base." % db.item_name(item).to_lower()
	return ""

func _status_hint(b: Bld) -> String:
	match b.status:
		K.ST_NO_RECIPE: return "no tiene receta, tócala y elige una"
		K.ST_NO_INPUT: return "no le llega material, pégala a la máquina anterior o únelas con cinta"
		K.ST_OUT_BLOCKED: return "lo que fabrica no tiene salida, sácalo con una cinta"
		K.ST_NO_POWER: return "falta energía, añade combustible o más generadores"
		K.ST_NO_FUEL: return "sin combustible"
		K.ST_IDLE:
			if str(db.buildings[b.type].get("kind", "")) == "extractor":
				return "no está sobre un yacimiento"
	return K.status_text(b.status).to_lower()

func _set_obj_baseline() -> void:
	var o := current_objective()
	obj_base = 0.0
	obj_last_v = -1.0
	obj_still = 0.0
	if o.is_empty():
		return
	var p: Dictionary = o["params"]
	match str(o["type"]):
		"gather": obj_base = float(gathered.get(p["res"], 0))
		"deliver": obj_base = float(delivered_total.get(p["item"], 0))
		"produce": obj_base = float(produced_total.get(p["item"], 0))

func _check_objective() -> void:
	var o := current_objective()
	if o.is_empty():
		return
	var v := objective_value(o)
	if v > obj_last_v + 0.001:
		obj_last_v = v
		obj_still = 0.0
	else:
		obj_still += 1.0
	if v >= objective_target(o):
		var rew := {}
		for k in o["reward"]:
			rew[k] = int(roundf(float(o["reward"][k]) * (1.0 + float(mult["reward"]))))
		refund(rew)
		obj_done.append(o["id"])
		_event({"t": "objective", "id": o["id"], "text": o["text"], "reward": rew})
		obj_idx += 1
		_set_obj_baseline()

# =====================================================================
# Luz
# =====================================================================
func _stamp_light(cx: float, cy: float, r: float, strength: float) -> void:
	var ri := int(ceilf(r))
	var r2 := r * r
	var x0 := maxi(0, int(cx) - ri)
	var x1 := mini(N - 1, int(cx) + ri)
	var y0 := maxi(0, int(cy) - ri)
	var y1 := mini(N - 1, int(cy) + ri)
	for yy in range(y0, y1 + 1):
		var dy := float(yy) + 0.5 - cy
		for xx in range(x0, x1 + 1):
			var dx := float(xx) + 0.5 - cx
			var d2 := dx * dx + dy * dy
			if d2 < r2:
				var f := 1.0 - d2 / r2
				var v := int(255.0 * f * strength)
				var t := yy * N + xx
				if v > light[t]:
					light[t] = v

func update_light() -> void:
	light.fill(0)
	var lm := 1.0 + float(mult["light"])
	for b in bld_list:
		var bd: Dictionary = db.buildings[b.type]
		var c: Vector2 = b.center_grid()
		if b.type == "base":
			_stamp_light(c.x, c.y, float(bd["light"]) * lm * (1.0 + 0.1 * phase), 1.0)
		elif bd["kind"] == "generator":
			if b.burn_left > 0.0:
				_stamp_light(c.x, c.y, float(bd["light"]) * lm, 1.0)
		elif power_supply > 0.01 or b.type == "woodcutter":
			var s := 1.0 if (b.running or b.active) else 0.6
			_stamp_light(c.x, c.y, float(bd["light"]) * lm * (0.6 if b.type == "woodcutter" else 1.0), s)
	if power_supply > 0.01:
		for t in belt_tiles:
			if b_flow[t] > 0.3:
				_stamp_light(float(t % N) + 0.5, float(t / N) + 0.5, 2.0 * lm, 0.7)
	if reveal:
		light.fill(255)
	if light_rgba.size() != N * N * 4:
		light_rgba.resize(N * N * 4)
	for t in range(N * N):
		var a := 232 - int(float(light[t]) * 0.86)
		var o := t * 4
		light_rgba[o] = 4
		light_rgba[o + 1] = 8
		light_rgba[o + 2] = 18
		light_rgba[o + 3] = a
	light_dirty = false

# =====================================================================
# Buffers de dibujado (se llenan en el hilo de simulación)
# =====================================================================
func set_iso(v: bool) -> void:
	if v != iso:
		iso = v
		iso_changed = true

func fill_render() -> void:
	var n := 0
	var buf := item_buf
	var isoflag := iso
	var reset := iso_changed
	iso_changed = false
	for t in belt_order:
		var k: int = b_kind[t]
		var c: int = b_cnt[t]
		if c == 0:
			continue
		var x := float(t % N) + 0.5
		var y := float(t / N) + 0.5
		var d: int = b_dir[t]
		var din: int = b_in[t]
		for i in range(MAXI):
			var s := t * MAXI + i
			var it: int = b_item[s]
			if it < 0 or (k <= 3 and i >= c):
				continue
			if n >= MAX_RENDER_ITEMS:
				break
			var gx := x
			var gy := y
			if k <= 3:
				var p: float = b_pos[s] - 0.5
				var dd := d if p >= 0.0 else din
				gx = x + float(K.DX[dd]) * p
				gy = y + float(K.DY[dd]) * p
			var sx := 0.0
			var sy := 0.0
			if isoflag:
				sx = (gx - gy) * 32.0
				sy = (gx + gy) * 16.0 - 3.0
			else:
				sx = gx * K.TOP_TILE
				sy = gy * K.TOP_TILE
			var ppx: float = b_px[s]
			var ppy: float = b_py[s]
			if ppx > 1.0e8 or reset:
				ppx = sx
				ppy = sy
			b_px[s] = sx
			b_py[s] = sy
			var o := n * 16
			buf[o] = 1.0
			buf[o + 1] = 0.0
			buf[o + 2] = 0.0
			buf[o + 3] = sx
			buf[o + 4] = 0.0
			buf[o + 5] = 1.0
			buf[o + 6] = 0.0
			buf[o + 7] = sy
			buf[o + 8] = item_rgb[it * 3]
			buf[o + 9] = item_rgb[it * 3 + 1]
			buf[o + 10] = item_rgb[it * 3 + 2]
			buf[o + 11] = 1.0
			buf[o + 12] = ppx - sx
			buf[o + 13] = ppy - sy
			buf[o + 14] = float(item_shape[it])
			buf[o + 15] = 1.0
			n += 1
	item_n = n
	# brillos de máquinas activas
	var g := 0
	for b in bld_list:
		if g >= 1024:
			break
		if not (b.active or (b.running and b.type != "storage")):
			continue
		var cg: Vector2 = b.center_grid()
		var gx2 := 0.0
		var gy2 := 0.0
		var sc := float(b.size)
		if isoflag:
			gx2 = (cg.x - cg.y) * 32.0
			gy2 = (cg.x + cg.y) * 16.0 - 4.0
		else:
			gx2 = cg.x * K.TOP_TILE
			gy2 = cg.y * K.TOP_TILE
		var col := Color.html(str(db.buildings[b.type].get("color", "#3de0ff")))
		var o2 := g * 16
		var w := sc * (70.0 if isoflag else K.TOP_TILE * 1.4)
		var h := sc * (40.0 if isoflag else K.TOP_TILE * 1.4)
		glow_buf[o2] = w
		glow_buf[o2 + 1] = 0.0
		glow_buf[o2 + 2] = 0.0
		glow_buf[o2 + 3] = gx2
		glow_buf[o2 + 4] = 0.0
		glow_buf[o2 + 5] = h
		glow_buf[o2 + 6] = 0.0
		glow_buf[o2 + 7] = gy2
		glow_buf[o2 + 8] = col.r
		glow_buf[o2 + 9] = col.g
		glow_buf[o2 + 10] = col.b
		glow_buf[o2 + 11] = 0.55
		glow_buf[o2 + 12] = float(b.id % 17) * 0.37
		glow_buf[o2 + 13] = 1.0
		glow_buf[o2 + 14] = 0.0
		glow_buf[o2 + 15] = 0.0
		g += 1
	glow_n = g

# =====================================================================
# Guardado
# =====================================================================
func to_dict() -> Dictionary:
	var bl := []
	var all_b: Array = blds.values()
	for b in all_b:
		bl.append(b.to_dict())
	var belts := []
	for t in belt_tiles:
		var slots := []
		for i in range(MAXI):
			var s: int = t * MAXI + i
			if b_item[s] >= 0:
				slots.append([i, int(b_item[s]), snappedf(b_pos[s], 0.001)])
		belts.append([int(t), int(b_kind[t]), int(b_dir[t]), int(b_in[t]), slots])
	return {
		"version": 1, "seed": seed_value, "phase": phase, "won": won, "awaiting": awaiting_choice, "offer": offer,
		"stock": stock, "delivered": delivered_total, "produced": produced_total, "deliv_phase": deliv_phase,
		"gathered": gathered, "upgrades": upgrades_taken, "obj_idx": obj_idx, "obj_base": obj_base, "obj_done": obj_done,
		"play_time": play_time, "tick": tick_count, "next_id": next_id, "base_id": base_id,
		"blds": bl, "belts": belts, "credit": belt_credit, "gather": gather_item,
		"craft": [craft_recipe, craft_left, craft_progress, craft_active]}

static func from_dict(d: Dictionary, p_db: DB = null) -> Sim:
	var s := Sim.new(p_db, int(d.get("seed", 1)))
	WorldGen.generate(s)
	s.phase = int(d.get("phase", 0))
	s.won = bool(d.get("won", false))
	s.awaiting_choice = bool(d.get("awaiting", false))
	s.offer = d.get("offer", [])
	s.stock = DB.ints(d.get("stock", {}))
	s.delivered_total = DB.ints(d.get("delivered", {}))
	s.produced_total = DB.ints(d.get("produced", {}))
	s.deliv_phase = DB.ints(d.get("deliv_phase", {}))
	s.gathered = DB.ints(d.get("gathered", {}))
	s.upgrades_taken = d.get("upgrades", [])
	s._recompute_mult()
	s.obj_idx = int(d.get("obj_idx", 0))
	s.obj_base = float(d.get("obj_base", 0.0))
	s.obj_done = d.get("obj_done", [])
	s.play_time = float(d.get("play_time", 0.0))
	s.tick_count = int(d.get("tick", 0))
	s.gather_item = str(d.get("gather", ""))
	var cr: Array = d.get("craft", ["", 0, 0.0, false])
	s.craft_recipe = str(cr[0])
	s.craft_left = int(cr[1])
	s.craft_progress = float(cr[2])
	s.craft_active = bool(cr[3])
	var cred: Array = d.get("credit", [0, 0, 0, 0])
	for i in range(4):
		s.belt_credit[i] = int(cred[i])
	for e in d.get("blds", []):
		var b := s._create_building(str(e["type"]), int(e["x"]), int(e["y"]), int(e["rot"]), str(e.get("recipe", "")), int(e.get("id", 0)))
		b.load_dict(e)
		if str(e["type"]) == "base":
			s.base_id = b.id
	s.next_id = maxi(s.next_id, int(d.get("next_id", s.next_id)))
	for e in d.get("belts", []):
		var t := int(e[0])
		s.belt_tiles[t] = true
		s.b_kind[t] = int(e[1])
		s.b_dir[t] = int(e[2])
		s.b_in[t] = int(e[3])
		for sl in e[4]:
			var si := t * MAXI + int(sl[0])
			s.b_item[si] = int(sl[1])
			s.b_pos[si] = float(sl[2])
			s.b_px[si] = NO_PREV
			s.b_py[si] = NO_PREV
			s.b_cnt[t] = s.b_cnt[t] + 1
	s.topo_dirty = true
	s.dirty_all = true
	s.light_dirty = true
	return s
