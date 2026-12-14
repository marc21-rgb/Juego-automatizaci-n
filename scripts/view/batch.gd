class_name Batch
extends RefCounted
## Acumula polígonos, líneas y círculos en una sola malla de triángulos con color por vértice.
## Imita la parte de la API de CanvasItem que usa el dibujado estático, para que un trozo entero
## cueste una sola llamada de dibujo. Con uv=true guarda coordenadas UV (cintas animadas).

var verts := PackedVector2Array()
var cols := PackedColorArray()
var uvs := PackedVector2Array()
var idx := PackedInt32Array()
var use_uv: bool = false

func _tri_fan(pts: PackedVector2Array, col: Color) -> void:
	var n := pts.size()
	if n < 3:
		return
	var base := verts.size()
	for p in pts:
		verts.append(p)
		cols.append(col)
		if use_uv:
			uvs.append(Vector2(0.0, -1.0))
	for i in range(1, n - 1):
		idx.append(base)
		idx.append(base + i)
		idx.append(base + i + 1)

func draw_colored_polygon(points: PackedVector2Array, color: Color) -> void:
	_tri_fan(points, color)

func draw_line(a: Vector2, b: Vector2, color: Color, width: float = 1.0) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.001:
		return
	var nrm := Vector2(-d.y, d.x) / l * (width * 0.5)
	_tri_fan(PackedVector2Array([a + nrm, b + nrm, b - nrm, a - nrm]), color)

func draw_polyline(points: PackedVector2Array, color: Color, width: float = 1.0, _aa: bool = false) -> void:
	for i in range(points.size() - 1):
		draw_line(points[i], points[i + 1], color, width)

func draw_circle(pos: Vector2, radius: float, color: Color) -> void:
	var n := 8 if radius < 5.0 else 14
	var pts := PackedVector2Array()
	for i in range(n):
		var a := TAU * float(i) / float(n)
		pts.append(pos + Vector2(cos(a), sin(a)) * radius)
	_tri_fan(pts, color)

## Cuadrilátero con UV: u crece a lo largo de la cinta, v a lo ancho (con 2*clase sumado para el shader).
func quad_uv(p: PackedVector2Array, u: PackedVector2Array, color: Color) -> void:
	var base := verts.size()
	for i in range(4):
		verts.append(p[i])
		cols.append(color)
		uvs.append(u[i])
	idx.append(base)
	idx.append(base + 1)
	idx.append(base + 2)
	idx.append(base)
	idx.append(base + 2)
	idx.append(base + 3)

func is_empty() -> bool:
	return idx.is_empty()

## Dibuja todo en una llamada. La malla se guarda en `keep` del nodo para que no se libere.
func flush(ci: Node2D, keep: Array) -> void:
	if idx.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	if use_uv:
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	keep.append(m)
	ci.draw_mesh(m, null)
