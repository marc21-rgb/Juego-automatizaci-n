class_name DrawNode
extends Node2D
## Nodo que delega su dibujado en una función. Los comandos de dibujado se conservan
## hasta llamar a queue_redraw(), así que lo estático no cuesta nada por fotograma.

var draw_fn: Callable

func _draw() -> void:
	if draw_fn.is_valid():
		draw_fn.call(self)
