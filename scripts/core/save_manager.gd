class_name SaveManager
extends RefCounted
## Guardado en JSON dentro de user://. Tres ranuras y una ranura aparte para las compilaciones de prueba.
## El campo "version" permite migrar partidas antiguas: from_dict usa valores por defecto para lo que falte.

const VERSION := 1
const SLOTS := 3
## En la compilación de prueba se usan archivos distintos, para no mezclar partidas con la versión final.
static var debug_build: bool = false

static func path_of(slot: int) -> String:
	return "user://%s_%d.json" % ["prueba" if debug_build else "partida", slot]

static func exists(slot: int) -> bool:
	return FileAccess.file_exists(path_of(slot))

static func save(slot: int, sim: Sim, view_state: Dictionary = {}) -> bool:
	var data := {"version": VERSION, "saved_unix": Time.get_unix_time_from_system(),
		"sim": sim.to_dict(), "view": view_state}
	var tmp := path_of(slot) + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	var da := DirAccess.open("user://")
	if da == null:
		return false
	if FileAccess.file_exists(path_of(slot)):
		da.remove(path_of(slot).get_file())
	return da.rename(tmp.get_file(), path_of(slot).get_file()) == OK

static func read(slot: int) -> Dictionary:
	if not exists(slot):
		return {}
	var f := FileAccess.open(path_of(slot), FileAccess.READ)
	if f == null:
		return {}
	return _parse(f.get_as_text())

static func _parse(text: String) -> Dictionary:
	var j := JSON.new()
	if j.parse(text) != OK or typeof(j.data) != TYPE_DICTIONARY:
		return {}
	return j.data

## Resumen de una ranura para mostrar en el menú.
static func describe(slot: int) -> String:
	var d := read(slot)
	if d.is_empty():
		return "Vacía"
	var s: Dictionary = d.get("sim", {})
	var mins := int(float(s.get("play_time", 0.0)) / 60.0)
	return "Fase %d · %d min jugados" % [int(s.get("phase", 0)) + 1, mins]

static func load_sim(slot: int, db: DB) -> Dictionary:
	var d := read(slot)
	if d.is_empty() or not d.has("sim"):
		return {}
	var s: Sim = Sim.from_dict(d["sim"], db)
	return {"sim": s, "view": d.get("view", {}), "saved_unix": float(d.get("saved_unix", 0.0))}

static func delete(slot: int) -> void:
	if exists(slot):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path_of(slot)))


static func settings_path() -> String:
	return "user://ajustes_prueba.json" if debug_build else "user://ajustes.json"

static func load_settings() -> Dictionary:
	var d := {"music": 0.7, "sfx": 0.8, "slot": 1, "hints": true}
	if FileAccess.file_exists(settings_path()):
		var f := FileAccess.open(settings_path(), FileAccess.READ)
		if f != null:
			var p := _parse(f.get_as_text())
			for k in p:
				d[k] = p[k]
	return d

static func save_settings(d: Dictionary) -> void:
	var f := FileAccess.open(settings_path(), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d))
