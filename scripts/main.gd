extends Control
## Marcador mientras se escribe la vista (se reemplaza más adelante).
func _ready() -> void:
	var l := Label.new()
	l.text = "LUMEN"
	add_child(l)
