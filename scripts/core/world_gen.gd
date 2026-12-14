class_name WorldGen
extends RefCounted
## Generación determinista del mapa a partir de la semilla.

static func generate(sim) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sim.seed_value
	var db: DB = sim.db
	var mp: Dictionary = db.map
	var cx := int(mp["base"][0])
	var cy := int(mp["base"][1])
	var pu: Dictionary = mp["purity"]
	var centers: Array = []
	sim.nodes = []
	for spec in mp["nodes"]:
		var res: String = spec["resource"]
		var count := int(spec["count"])
		var dmin := int(spec["min_dist"])
		var dmax := int(spec["max_dist"])
		var guar: Dictionary = spec.get("guaranteed", {})
		var purities: Array = []
		for _i in range(int(guar.get("high", 0))):
			purities.append("high")
		for _i in range(int(guar.get("normal", 0))):
			purities.append("normal")
		while purities.size() < count:
			purities.append(_pick_purity(rng, pu))
		for i in range(purities.size() - 1, 0, -1):   # barajado con la semilla (shuffle() usaría el azar global)
			var j := rng.randi_range(0, i)
			var tmp: String = purities[i]
			purities[i] = purities[j]
			purities[j] = tmp
		# los primeros nodos de hierro y madera quedan muy cerca de la Base (tutorial)
		for i in range(count):
			var lo := dmin
			var hi := dmax
			if i == 0 and (res == "iron_ore" or res == "wood"):
				lo = 7
				hi = 11
			var pos := _find_spot(rng, centers, cx, cy, lo, hi, 8.0)
			centers.append(pos)
			if res == "wood":
				_grow_forest(sim, rng, pos)
			else:
				var p: String = purities[i]
				if i == 0 and res == "iron_ore":
					p = "normal"
				var node := {"res": res, "x": pos.x, "y": pos.y, "purity": p, "mult": float(pu[p]["mult"]), "miner": -1}
				sim.nodes.append(node)
				var idx: int = sim.nodes.size()
				for yy in range(pos.y - 1, pos.y + 2):
					for xx in range(pos.x - 1, pos.x + 2):
						sim.node_idx[yy * K.N + xx] = idx

static func _pick_purity(rng: RandomNumberGenerator, pu: Dictionary) -> String:
	var r := rng.randf()
	var acc := 0.0
	for k in ["low", "normal", "high"]:
		acc += float(pu[k]["weight"])
		if r <= acc:
			return k
	return "normal"

static func _find_spot(rng: RandomNumberGenerator, centers: Array, cx: int, cy: int, dmin: int, dmax: int, sep: float) -> Vector2i:
	var best := Vector2i(cx + dmin, cy)
	for _try in range(400):
		var x := rng.randi_range(cx - dmax, cx + dmax)
		var y := rng.randi_range(cy - dmax, cy + dmax)
		if x < 6 or y < 6 or x > K.N - 7 or y > K.N - 7:
			continue
		var d := maxi(absi(x - cx), absi(y - cy))
		if d < dmin or d > dmax:
			continue
		var ok := true
		for c in centers:
			if Vector2(c).distance_to(Vector2(x, y)) < sep:
				ok = false
				break
		if ok:
			return Vector2i(x, y)
	return best

static func _grow_forest(sim, rng: RandomNumberGenerator, c: Vector2i) -> void:
	var cur := c
	for _i in range(34):
		if cur.x > 2 and cur.y > 2 and cur.x < K.N - 3 and cur.y < K.N - 3:
			var t: int = cur.y * K.N + cur.x
			if sim.node_idx[t] == 0:
				sim.forest[t] = 1
		cur += Vector2i(rng.randi_range(-1, 1), rng.randi_range(-1, 1))
		if cur.distance_to(c) > 4.5:
			cur = c
