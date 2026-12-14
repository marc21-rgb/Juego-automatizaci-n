class_name Prof
extends RefCounted
## Medida del tiempo de CPU de nuestros scripts por partes (µs acumulados). Solo la usan las pruebas.

static var on: bool = false
static var acc: Dictionary = {}

static func add(key: String, t0: int) -> void:
	if on:
		acc[key] = int(acc.get(key, 0)) + Time.get_ticks_usec() - t0

static func take() -> Dictionary:
	var r := acc
	acc = {}
	return r
