class_name TH
extends RefCounted
## Utilidades para los tests.

static func rich_sim(seed_value: int = 12345) -> Sim:
	var s := Sim.new(DB.new(), seed_value)
	s.new_game()
	s.phase = 7
	for id in s.db.item_ids:
		s.stock[id] = 9999
	return s

static func run(s: Sim, ticks: int) -> void:
	for _i in range(ticks):
		s.step(K.DT)

static func iron_node(s: Sim, nth: int = 0) -> Dictionary:
	var n := 0
	for node in s.nodes:
		if node["res"] == "iron_ore" and node["miner"] == -1:
			if n == nth:
				return node
			n += 1
	return {}

## Minero + (opcional) almacén pegado a la derecha como sumidero.
static func miner_with_sink(s: Sim, node: Dictionary, sink: bool = true) -> Bld:
	var r := s.place("miner_mk1", int(node["x"]), int(node["y"]))
	assert(r["ok"], "no se pudo colocar el minero: " + str(r["msg"]))
	var m: Bld = s.blds[r["id"]]
	if sink:
		var q := s.place("storage", m.x + 2, m.y)
		assert(q["ok"], "no se pudo colocar el almacén: " + str(q["msg"]))
	return m

static func fueled_burner(s: Sim, x: int, y: int) -> Bld:
	var r := s.place("burner", x, y)
	assert(r["ok"], "burner: " + str(r["msg"]))
	var b: Bld = s.blds[r["id"]]
	b.in_buf["wood"] = 5
	return b

static func storage_count(s: Sim, item: String) -> int:
	var total := 0
	for b in s.blds.values():
		if b.type == "storage":
			total += int(b.out_buf.get(item, 0))
	return total

## Primera zona libre de w x h casillas (sin árboles, yacimientos ni edificios) empezando en (x0, y0).
static func free_area(s: Sim, w: int, h: int, x0: int = 20, y0: int = 20) -> Vector2i:
	for y in range(y0, 180):
		for x in range(x0, 180):
			var ok := true
			for yy in range(y, y + h):
				for xx in range(x, x + w):
					var t := yy * K.N + xx
					if s.occ[t] != 0 or s.node_idx[t] != 0 or s.forest[t] == 1 or s.b_kind[t] != 0:
						ok = false
						break
				if not ok:
					break
			if ok:
				return Vector2i(x, y)
	return Vector2i(-1, -1)

## Camino más corto de casillas libres entre dos casillas (BFS, 4 vecinos). Devuelve [] si no hay.
static func find_path(s: Sim, from: Vector2i, to: Vector2i) -> Array:
	var prev := {}
	var q: Array = [from]
	prev[from] = from
	var qi := 0
	while qi < q.size():
		var c: Vector2i = q[qi]
		qi += 1
		if c == to:
			var path := [c]
			while c != from:
				c = prev[c]
				path.push_front(c)
			return path
		for d in range(4):
			var n := Vector2i(c.x + int(K.DX[d]), c.y + int(K.DY[d]))
			if n.x < 1 or n.y < 1 or n.x >= K.N - 1 or n.y >= K.N - 1 or prev.has(n):
				continue
			var t := n.y * K.N + n.x
			if s.occ[t] != 0 or s.node_idx[t] != 0 or s.forest[t] == 1 or s.b_kind[t] != 0:
				continue
			prev[n] = c
			q.append(n)
	return []
