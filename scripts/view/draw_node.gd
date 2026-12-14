class_name DrawNode
extends Node2D
## Nodo que delega su dibujado en una función. Los comandos de dibujado se conservan
## hasta llamar a queue_redraw(), así que lo estático no cuesta nada por fotograma.
## `keep` guarda las mallas del Batch mientras sigan dibujándose.

var draw_fn: Callable
var keep: Array = []
var prof_key: String = "dibujo"

func _draw() -> void:
	var t0 := Time.get_ticks_usec()
	keep = []
	if draw_fn.is_valid():
		draw_fn.call(self)
	Prof.add(prof_key, t0)
