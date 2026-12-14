class_name DB
extends RefCounted
## Carga y normaliza los datos de data/*.json. Nunca hay recetas ni cifras en el código.

var items: Dictionary = {}
var item_ids: Array = []
var item_index: Dictionary = {}
var buildings: Dictionary = {}
var building_ids: Array = []
var recipes: Dictionary = {}
var recipe_ids: Array = []
var milestones: Array = []
var objectives: Array = []
var upgrades: Dictionary = {}
var upgrade_ids: Array = []
var map: Dictionary = {}
var start: Dictionary = {}
var build_flags: Dictionary = {}
var last_phase: int = 0

func _init(dir: String = "res://data") -> void:
	load_all(dir)

static func read_json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("No se puede leer " + path)
		return null
	return JSON.parse_string(f.get_as_text())

static func ints(src) -> Dictionary:
	var r := {}
	if src is Dictionary:
		for k in src:
			r[str(k)] = int(src[k])
	return r

func load_all(dir: String) -> void:
	var it = read_json(dir + "/items.json")
	for d in it["items"]:
		items[d["id"]] = d
		item_index[d["id"]] = item_ids.size()
		item_ids.append(d["id"])
	var bl = read_json(dir + "/buildings.json")
	for d in bl["buildings"]:
		d["phase"] = int(d["phase"])
		d["size"] = int(d.get("size", 1))
		d["cost"] = ints(d.get("cost", {}))
		d["power_use"] = float(d.get("power_use", 0.0))
		d["power_gen"] = float(d.get("power_gen", 0.0))
		d["rate"] = float(d.get("rate", 0.0))
		d["fuel"] = d.get("fuel", {})
		d["light"] = float(d.get("light", 2.0))
		buildings[d["id"]] = d
		building_ids.append(d["id"])
	var rc = read_json(dir + "/recipes.json")
	for d in rc["recipes"]:
		d["phase"] = int(d["phase"])
		_compute_batch(d)
		recipes[d["id"]] = d
		recipe_ids.append(d["id"])
	var ms = read_json(dir + "/milestones.json")
	milestones = ms["milestones"]
	milestones.sort_custom(func(a, b): return int(a["phase"]) < int(b["phase"]))
	for m in milestones:
		m["phase"] = int(m["phase"])
		m["delivery"] = ints(m["delivery"])
		last_phase = maxi(last_phase, m["phase"])
	var ob = read_json(dir + "/objectives.json")
	for d in ob["objectives"]:
		d["phase"] = int(d["phase"])
		d["reward"] = ints(d.get("reward", {}))
		var p: Dictionary = d["params"]
		if p.has("n"):
			p["n"] = int(p["n"])
		if p.has("mw"):
			p["mw"] = float(p["mw"])
		objectives.append(d)
	var up = read_json(dir + "/upgrades.json")
	for d in up["upgrades"]:
		upgrades[d["id"]] = d
		upgrade_ids.append(d["id"])
	map = read_json(dir + "/map.json")
	start = read_json(dir + "/start.json")
	start["inventory"] = ints(start["inventory"])
	var bf = read_json(dir + "/build.json")
	build_flags = bf if bf is Dictionary else {}

## Calcula el lote entero de una receta: cantidades por minuto -> lote y duración del ciclo.
func _compute_batch(r: Dictionary) -> void:
	var all := {}
	for k in r["inputs"]:
		all["i:" + k] = float(r["inputs"][k])
	for k in r["outputs"]:
		all["o:" + k] = float(r["outputs"][k])
	var mult := 1
	for m in [1, 2, 4, 5, 10]:
		var ok := true
		for k in all:
			var v: float = all[k] * m
			if absf(v - roundf(v)) > 0.001:
				ok = false
				break
		if ok:
			mult = m
			break
	var g := 0
	for k in all:
		g = _gcd(g, int(roundf(all[k] * mult)))
	if g <= 0:
		g = 1
	var bi := {}
	var bo := {}
	for k in r["inputs"]:
		bi[k] = int(roundf(float(r["inputs"][k]) * mult / g))
	for k in r["outputs"]:
		bo[k] = int(roundf(float(r["outputs"][k]) * mult / g))
	r["batch_in"] = bi
	r["batch_out"] = bo
	r["cycle"] = 60.0 * mult / g

static func _gcd(a: int, b: int) -> int:
	while b != 0:
		var t := b
		b = a % b
		a = t
	return a

func item_name(id: String) -> String:
	return str(items[id]["name"]) if items.has(id) else id

func item_color(id: String) -> Color:
	if items.has(id):
		return Color.html(str(items[id]["color"]))
	return Color.WHITE

func building_name(id: String) -> String:
	return str(buildings[id]["name"]) if buildings.has(id) else id

func recipes_for_machine(machine: String, phase: int) -> Array:
	var r := []
	for id in recipe_ids:
		var d: Dictionary = recipes[id]
		if d["machine"] == machine and d["phase"] <= phase:
			r.append(id)
	return r

func recipe_of_item(item: String) -> String:
	for id in recipe_ids:
		if recipes[id]["outputs"].has(item):
			return id
	return ""

func milestone(phase: int) -> Dictionary:
	for m in milestones:
		if m["phase"] == phase:
			return m
	return {}

func objectives_of(phase: int) -> Array:
	var r := []
	for o in objectives:
		if o["phase"] == phase:
			r.append(o)
	return r

func cost_text(cost: Dictionary) -> String:
	var parts := []
	for k in cost:
		parts.append("%d %s" % [cost[k], item_name(k).to_lower()])
	return ", ".join(parts)
