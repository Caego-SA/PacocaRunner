class_name MeshSculptor
extends RefCounted
## Junta várias formas arredondadas numa malha só, com a cor pintada nos
## vértices: cada adereço da loja vira uma única chamada de desenho.
## Toda forma é uma grade de pontos (`surface`); tubo, bola e torneado são
## atalhos. As normais saem lisas dentro de cada forma e vivas entre elas.

## Quanto a cor de cada quadradinho é lida para dentro dele: listras ficam com
## a borda nítida e degradês continuam lisos.
const COLOR_INSET := 0.02
const MIN_AREA := 0.0000000001 ## descarta triângulos sem área (polos das bolas)

## Posição, giro e escala aplicados às próximas formas.
var transform := Transform3D.IDENTITY

var _tool := SurfaceTool.new()
var _group := 0


func _init() -> void:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


func commit() -> ArrayMesh:
	_tool.generate_normals()
	_tool.index()
	return _tool.commit()


## Grade de `rows` x `cols`: `point(u, v) -> Vector3` e `color(u, v) -> Color`,
## com u e v de 0 a 1. A frente das faces é sempre o lado de fora da forma.
func surface(rows: int, cols: int, point: Callable, color: Callable) -> void:
	var points := PackedVector3Array()
	var center := Vector3.ZERO
	for r in rows + 1:
		for c in cols + 1:
			# a última coluna repete a primeira conta quando a forma é fechada
			var spot: Vector3 = transform * (point.call(float(r) / rows, float(c) / cols) as Vector3)
			points.append(spot)
			center += spot
	center /= points.size()
	var corners := PackedVector3Array()
	var colors := PackedColorArray()
	var volume := 0.0
	for r in rows:
		for c in cols:
			for step: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0)]:
				corners.append(points[(r + step.x) * (cols + 1) + c + step.y])
				var u := (r + lerpf(COLOR_INSET, 1.0 - COLOR_INSET, step.x)) / rows
				var v := (c + lerpf(COLOR_INSET, 1.0 - COLOR_INSET, step.y)) / cols
				colors.append(_vertex_color(color.call(u, v)))
			var first := corners.size() - 6
			for i: int in [first, first + 3]:
				volume += (corners[i] - center).dot(_normal(corners, i))
	_tool.set_smooth_group(_group)
	_group += 1
	for i in range(0, corners.size(), 3):
		if _normal(corners, i).length_squared() < MIN_AREA * MIN_AREA:
			continue
		for corner: int in ([0, 1, 2] if volume > 0.0 else [0, 2, 1]):
			_tool.set_color(colors[i + corner])
			_tool.add_vertex(corners[i + corner])


## Torneado em volta do eixo Y: `profile` traz (raio, altura) de baixo para cima.
func lathe(profile: PackedVector2Array, cols: int, color: Callable) -> void:
	var rows := profile.size() - 1
	surface(rows, cols, func(u: float, v: float) -> Vector3:
		var ring := profile[roundi(u * rows)]
		var angle := TAU * v
		return Vector3(cos(angle) * ring.x, ring.y, sin(angle) * ring.x), color)


## Bola ou elipsoide.
func blob(center: Vector3, radii: Vector3, color: Color, rows: int = 6, cols: int = 10) -> void:
	surface(rows, cols, func(u: float, v: float) -> Vector3:
		var ring := sin(PI * u)
		return center + Vector3(cos(TAU * v) * ring, -cos(PI * u), sin(TAU * v) * ring) * radii, flat(color))


## Tubo que passa pelos pontos de `path`. Aberto, as pontas são arredondadas.
func tube(path: PackedVector3Array, radius: float, color: Callable, closed: bool = false, sides: int = 6) -> void:
	var count := path.size()
	var rows := count if closed else count + 1
	var frames: Array[Basis] = []
	var side := Vector3.ZERO
	for i in count:
		var before := path[(i - 1 + count) % count] if closed else path[maxi(i - 1, 0)]
		var after := path[(i + 1) % count] if closed else path[mini(i + 1, count - 1)]
		var forward := (after - before).normalized()
		if i == 0:
			side = forward.cross(Vector3.UP if absf(forward.y) < 0.9 else Vector3.RIGHT)
		side = (side - forward * side.dot(forward)).normalized()
		frames.append(Basis(side, forward.cross(side), forward))
	surface(rows, sides, func(u: float, v: float) -> Vector3:
		var row := roundi(u * rows)
		var index := row % count if closed else clampi(row - 1, 0, count - 1)
		var ring := radius if closed or (row > 0 and row < rows) else 0.0
		var cap := 0.0
		if not closed and row == 0:
			cap = -radius * 0.6
		elif not closed and row == rows:
			cap = radius * 0.6
		var frame := frames[index]
		return path[index] + (frame.x * cos(TAU * v) + frame.y * sin(TAU * v)) * ring + frame.z * cap, color)


## Cor lisa para usar em `surface`, `lathe` e `tube`.
static func flat(color: Color) -> Callable:
	return func(_u: float, _v: float) -> Color: return color


## O toon lê a cor dos vértices sem converter: o renderizador mobile espera cor
## linear e o gl_compatibility (Web) espera sRGB. Assim o adereço sai igual nos dois.
static func _vertex_color(color: Color) -> Color:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		return color
	return color.srgb_to_linear()


static func _normal(corners: PackedVector3Array, i: int) -> Vector3:
	return (corners[i] - corners[i + 2]).cross(corners[i] - corners[i + 1])
