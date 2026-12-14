class_name K
extends RefCounted
## Constantes y utilidades compartidas.

const N := 200                      # lado del mapa en casillas
const TW := 64.0                    # ancho de casilla isométrica
const TH := 32.0                    # alto de casilla isométrica
const TOP_TILE := 48.0              # tamaño de casilla en vista cenital
const CHUNK := 20                   # casillas por lado de cada trozo de dibujado
const MAXI := 3                     # objetos por casilla de cinta
const SPACING := 1.0                # separación mínima entre objetos de cinta (casillas): objetos grandes sin solaparse
const DT := 0.1                     # 10 ticks por segundo

const DX := [1, 0, -1, 0]
const DY := [0, 1, 0, -1]

# estados de máquina
const ST_IDLE := 0
const ST_OK := 1
const ST_NO_POWER := 2
const ST_NO_INPUT := 3
const ST_OUT_BLOCKED := 4
const ST_NO_FUEL := 5
const ST_NO_RECIPE := 6

# tipos de casilla de cinta
const KIND_BELT1 := 1
const KIND_BELT2 := 2
const KIND_BELT3 := 3
const KIND_SPLIT := 4
const KIND_MERGE := 5
const KIND_CROSS := 6

const KIND_OF := {"belt_mk1": 1, "belt_mk2": 2, "belt_mk3": 3, "splitter": 4, "merger": 5, "bridge": 6}
const TYPE_OF_KIND := ["", "belt_mk1", "belt_mk2", "belt_mk3", "splitter", "merger", "bridge"]
const BELT_SPEED := [0.0, 1.0, 2.0, 4.5]    # casillas/s (60, 120 y 270 por minuto con separación 1)

const SHAPE_IDS := {
	"circle": 0, "square": 1, "hexagon": 2, "triangle": 3, "diamond": 4, "drop": 5, "bar": 6,
	"pentagon": 7, "ring": 8, "plate": 9, "line": 10, "cross": 11, "zigzag": 12, "cable": 13,
	"block": 14, "ibeam": 15, "tube": 16, "plate_x": 17, "gear": 18, "frame": 19, "coil": 20,
	"chip": 21, "motor": 22, "monitor": 23, "heavy_frame": 24, "portal": 25}

static func opp(d: int) -> int:
	return (d + 2) % 4

static func status_text(code: int) -> String:
	match code:
		ST_OK: return "Funcionando"
		ST_NO_POWER: return "Sin energía suficiente"
		ST_NO_INPUT: return "Faltan materiales de entrada"
		ST_OUT_BLOCKED: return "Salida bloqueada: no cabe lo fabricado"
		ST_NO_FUEL: return "Sin combustible"
		ST_NO_RECIPE: return "Sin receta elegida"
	return "En espera"

static func fmt_num(v: float) -> String:
	if absf(v - roundf(v)) < 0.05:
		return str(int(roundf(v)))
	return "%.1f" % v
