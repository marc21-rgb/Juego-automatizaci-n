class_name Bld
extends RefCounted
## Un edificio colocado en el mapa (no incluye las cintas, que viven en matrices del Sim).

var id: int = 0
var type: String = ""
var x: int = 0
var y: int = 0
var size: int = 1
var rot: int = 0
var recipe: String = ""
var in_buf: Dictionary = {}     # objeto -> cantidad (entradas o combustible)
var out_buf: Dictionary = {}    # objeto -> cantidad (salidas pendientes de empujar)
var progress: float = 0.0
var running: bool = false
var active: bool = false        # consume energía este tick
var status: int = 0
var eff: float = 0.0            # media móvil de uso (0-1)
var acc: float = 0.0
var burn_left: float = 0.0
var node: int = -1              # índice de yacimiento (extractores)
var item: String = ""           # objeto que extrae
var rr: int = 0                 # turno rotatorio de salida
var stuck: float = 0.0          # segundos con problema
var made: int = 0               # ciclos completados (para saber si ha funcionado alguna vez)

func center_grid() -> Vector2:
	return Vector2(x + size * 0.5, y + size * 0.5)

func to_dict() -> Dictionary:
	return {"id": id, "type": type, "x": x, "y": y, "rot": rot, "recipe": recipe,
		"in": in_buf.duplicate(), "out": out_buf.duplicate(), "progress": progress,
		"running": running, "burn": burn_left, "acc": acc, "made": made}

func load_dict(d: Dictionary) -> void:
	recipe = str(d.get("recipe", ""))
	in_buf = _ints(d.get("in", {}))
	out_buf = _ints(d.get("out", {}))
	progress = float(d.get("progress", 0.0))
	running = bool(d.get("running", false))
	burn_left = float(d.get("burn", 0.0))
	acc = float(d.get("acc", 0.0))
	made = int(d.get("made", 0))

static func _ints(src) -> Dictionary:
	var r := {}
	if src is Dictionary:
		for k in src:
			r[str(k)] = int(src[k])
	return r
