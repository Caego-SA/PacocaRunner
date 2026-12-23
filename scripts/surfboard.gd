class_name Surfboard
extends Node3D
## Prancha em que a Paçoca atravessa os trechos alagados: tábuas de madeira com
## borda creme, casco vermelho, bico levantado e um tapete rosa com pata atrás.
## O corpo é uma malha só (MeshSculptor); a espuma e a esteira ficam num nó à
## parte, sempre rentes à água, mesmo quando a prancha inclina.
## Os pés da Paçoca ficam no convés (y = 0) e a frente é -Z.

const WAKE_SHADER := preload("res://shaders/wake.gdshader")
const NOSE_Z := -1.3
const TAIL_Z := 1.05
const HALF_WIDTH := 0.52
const THICKNESS := 0.26 ## do convés até o fundo do casco
const WIDEST := 0.52 ## parte do comprimento (do bico) em que ela é mais larga
const NOSE_LIFT := 0.24 ## quanto o bico sobe
const NOSE_LIFT_PART := 0.42
const TAIL_LIFT := 0.04
const ROWS := 40

const COLOR_WOOD := Color("#D9A05F")
const COLOR_WOOD_DARK := Color("#C78A4B")
const COLOR_SEAM := Color("#8A5A3C")
const COLOR_CREAM := Color("#FFF3DC")
const COLOR_HULL := Color("#D9483B")
const COLOR_HULL_DARK := Color("#A93A3A")
const COLOR_PAD := Color("#D93F7E")
## Metade do contorno do corte, do meio do convés ao meio do fundo:
## x em partes da largura, y em partes da grossura.
const SECTION: Array[Vector2] = [
	Vector2(0.0, 0.0), Vector2(0.24, 0.0), Vector2(0.27, 0.0), Vector2(0.52, 0.0), Vector2(0.55, 0.0),
	Vector2(0.8, 0.0), Vector2(0.92, -0.03), Vector2(0.98, -0.14), Vector2(1.0, -0.32),
	Vector2(0.97, -0.55), Vector2(0.84, -0.82), Vector2(0.5, -1.0), Vector2(0.0, -1.0),
]
## Tapete antiderrapante com a pata, na parte de trás (a que a câmera mais vê).
const PAD_Z := 0.74
const PAD_HALF := Vector2(0.3, 0.2)
const PAD_HEIGHT := 0.018

## Espuma: faixa dos dois lados, do bico até o fim da esteira.
const WAKE_LIFT := 0.012 ## acima da água, para não piscar com ela
const WAKE_WIDTH := 0.16
const WAKE_INNER := 0.06 ## começa um pouco embaixo do casco
const WAKE_TRAIL := 2.4 ## metros de esteira atrás da prancha
const WAKE_SPREAD := 0.24 ## quanto a esteira abre por metro
const WAKE_ROWS := 48

var _wake: MeshInstance3D
var _wake_material: ShaderMaterial
var _phase := 0.0


func _init() -> void:
	name = "Surfboard"
	var body := AccessoryKit.add_mesh(self, _body_mesh(), Color.WHITE, Vector3.ZERO)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_wake_material = ShaderMaterial.new()
	_wake_material.shader = WAKE_SHADER
	_wake_material.set_shader_parameter("trail_length", TAIL_Z - NOSE_Z + WAKE_TRAIL)
	_wake_material.set_shader_parameter("fade_start", (TAIL_Z - NOSE_Z) * 0.8)
	_wake = MeshInstance3D.new()
	_wake.name = "Wake"
	_wake.mesh = _wake_mesh()
	_wake.material_override = _wake_material
	_wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wake.top_level = true # não inclina junto com a prancha
	_wake.hide()
	add_child(_wake)


## Põe a espuma na altura da água (no mundo), virada para onde a prancha vai.
## `moved` são os metros navegados desde a última chamada.
func update_wake(on_water: bool, water_y: float, moved: float) -> void:
	_wake.visible = on_water and is_visible_in_tree()
	if not _wake.visible:
		return
	_phase += moved
	_wake_material.set_shader_parameter("phase", _phase)
	var here := global_position
	_wake.global_transform = Transform3D(Basis(Vector3.UP, global_rotation.y), Vector3(here.x, water_y + WAKE_LIFT, here.z))


## Meia largura a `t` do comprimento (0 no bico, 1 na rabeta).
static func half_width(t: float) -> float:
	if t < WIDEST:
		return HALF_WIDTH * pow(1.0 - pow(1.0 - t / WIDEST, 2.3), 0.62)
	var back := (t - WIDEST) / (1.0 - WIDEST)
	return HALF_WIDTH * (1.0 - 0.2 * back * back) * sqrt(maxf(0.0, 1.0 - pow(back, 12.0)))


## Quanto o convés sobe no bico e na rabeta.
static func deck_height(t: float) -> float:
	var nose := maxf(0.0, 1.0 - t / NOSE_LIFT_PART)
	var tail := maxf(0.0, (t - 0.8) / 0.2)
	return NOSE_LIFT * nose * nose + TAIL_LIFT * tail * tail


static func _body_mesh() -> ArrayMesh:
	var sculptor := MeshSculptor.new()
	var half := SECTION.size() - 1
	var cols := half * 2
	sculptor.surface(ROWS, cols, func(u: float, v: float) -> Vector3:
		# fileiras mais juntas nas pontas, onde o contorno fecha rápido
		var t := (1.0 - cos(PI * u)) / 2.0
		var index := roundi(v * cols)
		var side := 1.0 if index <= half else -1.0
		var corner := SECTION[index if index <= half else cols - index]
		# o bico também afina, para não ficar cortado reto
		var thick := THICKNESS * (lerpf(0.35, 1.0, sqrt(half_width(t) / HALF_WIDTH)) if t < WIDEST else 1.0)
		return Vector3(side * corner.x * half_width(t), deck_height(t) + corner.y * thick, lerpf(NOSE_Z, TAIL_Z, t))
	, func(_u: float, v: float) -> Color:
		var column := mini(floori(v * cols), cols - 1)
		return _section_color(column if column < half else cols - 1 - column))
	_add_pad(sculptor)
	return sculptor.commit()


## Cor de cada faixa do corte, na ordem de SECTION.
static func _section_color(band: int) -> Color:
	match band:
		0, 4:
			return COLOR_WOOD
		1, 3:
			return COLOR_SEAM
		2:
			return COLOR_WOOD_DARK
		5, 6, 7:
			return COLOR_CREAM
		8, 9:
			return COLOR_HULL
	return COLOR_HULL_DARK


static func _add_pad(sculptor: MeshSculptor) -> void:
	# retângulo de cantos redondos, levemente abaulado, com a borda até o convés
	sculptor.surface(3, 32, func(u: float, v: float) -> Vector3:
		var ring := minf(u * 1.5, 1.0)
		var angle := TAU * v
		var round_corner := Vector2(signf(cos(angle)) * sqrt(absf(cos(angle))), signf(sin(angle)) * sqrt(absf(sin(angle))))
		var spot := round_corner * PAD_HALF * ring
		var z := PAD_Z + spot.y
		var height := PAD_HEIGHT if u < 0.9 else -0.01
		return Vector3(spot.x, deck_height(inverse_lerp(NOSE_Z, TAIL_Z, z)) + height, z)
	, MeshSculptor.flat(COLOR_PAD))
	# pata creme: almofada e quatro dedos, com os dedos para a frente
	var top := deck_height(inverse_lerp(NOSE_Z, TAIL_Z, PAD_Z)) + PAD_HEIGHT
	sculptor.blob(Vector3(0.0, top, PAD_Z + 0.05), Vector3(0.085, 0.012, 0.065), COLOR_CREAM, 6, 16)
	for toe: Vector2 in [Vector2(-0.105, -0.03), Vector2(-0.04, -0.085), Vector2(0.04, -0.085), Vector2(0.105, -0.03)]:
		sculptor.blob(Vector3(toe.x, top, PAD_Z + toe.y), Vector3(0.03, 0.012, 0.038), COLOR_CREAM, 6, 10)


## Duas faixas (esquerda e direita) que contornam o casco e se abrem atrás.
static func _wake_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length := TAIL_Z - NOSE_Z
	for side: float in [-1.0, 1.0]:
		var base := WAKE_ROWS + 1 if side > 0.0 else 0
		for row in WAKE_ROWS + 1:
			var along := (length + WAKE_TRAIL) * pow(float(row) / WAKE_ROWS, 1.5)
			var behind := maxf(0.0, along - length)
			# o contorno na linha d'água, sem fechar na rabeta: a esteira segue dali
			var edge := half_width(minf(along / length, 0.9))
			var inner := maxf(0.0, edge - WAKE_INNER + behind * WAKE_SPREAD)
			var outer := edge + (WAKE_WIDTH + behind * WAKE_SPREAD * 0.6) * minf(1.0, 0.3 + along) + behind * WAKE_SPREAD
			for step: Vector2 in [Vector2(inner, 0.0), Vector2(outer, 1.0)]:
				tool.set_normal(Vector3.UP)
				tool.set_uv(Vector2(step.y, along))
				tool.add_vertex(Vector3(side * step.x, 0.0, NOSE_Z + along))
		for row in WAKE_ROWS:
			var i := (base + row) * 2
			for index: int in [i, i + 1, i + 3, i, i + 3, i + 2]:
				tool.add_index(index)
	return tool.commit()
