class_name TrackSegment
extends Node3D
## Pedaço da pista: reta, rampa, curva fechada de 90° (precisa virar),
## curva suave de 45° (automática, com a pista inclinada para dentro)
## ou reta com buraco.
## A origem fica no começo do segmento, olhando para -Z (X é a direita).
## O próximo segmento começa em exit_transform(). A geometria é montada
## por código com caixas simples e o material toon.

const ROAD_WIDTH := 7.5
const ROAD_THICKNESS := 0.3
const STRAIGHT_LENGTH := 20.0
const RAMP_LENGTH := 20.0
const CORNER_APPROACH := 12.0 ## reta antes do quadrado da curva
const CURVE_RADIUS := 32.0 ## raio da curva suave, no centro da pista
const CURVE_ANGLE := PI / 4.0 ## 45°
const CURVE_BANK := deg_to_rad(14.0) ## inclinação máxima da pista na curva suave
const CURVE_PIECE_ANGLE := deg_to_rad(3.0) ## tamanho de cada pedaço da geometria da curva
const PIECE_OVERLAP := 0.15 ## sobreposição entre pedaços para não abrir frestas
const GAP_START := 9.0 ## onde o buraco começa, em metros
const GAP_LENGTH := 4.0
const WATER_DEPTH := 2.5 ## altura da água abaixo da rua
const CURB_WIDTH := 2.0
const CURB_HEIGHT := 0.25
const WALL_WIDTH := 1.0
const WALL_HEIGHT := 2.5
const STRIPE_LENGTH := 4.0
const STRIPE_WIDTH := 0.12
const POST_HEIGHT := 3.5
const FIRST_ROW_MARGIN := 8.0 ## nada de obstáculo logo no começo do segmento
const LAST_ROW_MARGIN := 3.0
const COINS_PER_LINE := 5
const COIN_SPACING := 1.6
const COIN_LINE_CHANCE := 0.6

const OBSTACLE_SCENE := preload("res://scenes/Obstacle.tscn")
const COIN_SCENE := preload("res://scenes/Coin.tscn")
const MAT_ROAD := preload("res://materials/toon_ground.tres")
const MAT_CURB := preload("res://materials/toon_curb.tres")
const MAT_WALL := preload("res://materials/toon_wall.tres")
## Sem contorno: nas curvas suaves o contorno de cada pedaço marcaria as emendas.
const MAT_CURB_PLAIN := preload("res://materials/toon_curb_plain.tres")
const MAT_WALL_PLAIN := preload("res://materials/toon_wall_plain.tres")
const MAT_POST := preload("res://materials/toon_post.tres")
const MAT_STRIPE := preload("res://materials/toon_stripe.tres")
const MAT_WATER := preload("res://materials/toon_water.tres")
const MAT_SIGN := preload("res://materials/toon_cart.tres")
const SIGN_SIZE := Vector3(3.2, 1.5, 0.15)
const SIGN_HEIGHT := 1.5 ## centro da placa de curva
const EDGE_MARK_DEPTH := 0.4 ## faixa laranja na borda do buraco

var kind: int = PatternGenerator.Segment.STRAIGHT
## Comprimento do caminho até o ponto de saída. Na curva, vai até o centro do quadrado.
var length := STRAIGHT_LENGTH
var rise := 0.0
var turn := 0 ## -1 esquerda, 1 direita, 0 sem curva
## Onde a geometria começa (depois de uma curva, o quadrado da curva já cobre o início).
var geometry_start := 0.0
var next: TrackSegment = null

@onready var _geometry: Node3D = $Geometry
@onready var _items: Node3D = $Items


func setup(new_kind: int, start_offset: float, generator: PatternGenerator, difficulty: float, empty: bool) -> void:
	kind = new_kind
	geometry_start = start_offset
	turn = PatternGenerator.segment_turn(kind)
	rise = PatternGenerator.segment_rise(kind)
	match kind:
		PatternGenerator.Segment.RAMP_UP, PatternGenerator.Segment.RAMP_DOWN:
			length = RAMP_LENGTH
		PatternGenerator.Segment.CORNER_LEFT, PatternGenerator.Segment.CORNER_RIGHT:
			length = CORNER_APPROACH + ROAD_WIDTH / 2.0
		PatternGenerator.Segment.CURVE_LEFT, PatternGenerator.Segment.CURVE_RIGHT:
			length = CURVE_RADIUS * CURVE_ANGLE
		_:
			length = STRAIGHT_LENGTH
	_build_geometry()
	if not empty and (kind == PatternGenerator.Segment.STRAIGHT or is_curve()):
		_build_items(generator, difficulty)


## Curva fechada: a Paçoca precisa virar no tempo certo.
func is_corner() -> bool:
	return PatternGenerator.is_corner(kind)


## Curva suave: a Paçoca acompanha sozinha.
func is_curve() -> bool:
	return PatternGenerator.is_curve(kind)


## Onde a Paçoca bate no muro se não virar.
func wall_distance() -> float:
	return CORNER_APPROACH + ROAD_WIDTH


## Altura do chão no mundo na distância s e posição lateral x, ou NAN se for buraco.
func ground_world_y(s: float, x: float = 0.0) -> float:
	if kind == PatternGenerator.Segment.GAP and s > GAP_START and s < GAP_START + GAP_LENGTH:
		return NAN
	return to_global(path_point_local(s, x)).y


## Direção do caminho (giro em Y, local) na distância s.
func path_yaw(s: float) -> float:
	if is_curve():
		return -turn * clampf(s, 0.0, length) / CURVE_RADIUS
	return 0.0


## Inclinação lateral da pista (giro em Z, local). Na curva suave a pista
## inclina para dentro, começando e terminando plana.
func path_roll(s: float) -> float:
	if is_curve():
		return -turn * CURVE_BANK * sin(PI * clampf(s / length, 0.0, 1.0))
	return 0.0


## Ponto central do caminho (local) na distância s.
func path_center(s: float) -> Vector3:
	if is_curve():
		var angle := clampf(s, 0.0, length) / CURVE_RADIUS
		var center := Vector3(turn * CURVE_RADIUS, 0.0, 0.0)
		return center + Vector3(-turn * CURVE_RADIUS * cos(angle), 0.0, -CURVE_RADIUS * sin(angle))
	var height := 0.0
	if kind == PatternGenerator.Segment.RAMP_UP or kind == PatternGenerator.Segment.RAMP_DOWN:
		height = rise * clampf(s / length, 0.0, 1.0)
	return Vector3(0.0, height, -s)


## Orientação do caminho (local): direção mais inclinação lateral.
func path_basis(s: float) -> Basis:
	return Basis(Vector3.UP, path_yaw(s)) * Basis(Vector3.BACK, path_roll(s))


## Ponto do caminho (local): s metros à frente, x metros à direita.
func path_point_local(s: float, x: float) -> Vector3:
	return path_center(s) + path_basis(s) * Vector3(x, 0.0, 0.0)


## Ponto do caminho no mundo.
func path_point(s: float, x: float) -> Vector3:
	return to_global(path_point_local(s, x))


func exit_transform() -> Transform3D:
	if is_corner():
		var exit_basis := Basis(Vector3.UP, -turn * PI / 2.0)
		return Transform3D(exit_basis, Vector3(0.0, 0.0, -length))
	if is_curve():
		return Transform3D(Basis(Vector3.UP, path_yaw(length)), path_center(length))
	return Transform3D(Basis.IDENTITY, Vector3(0.0, rise, -length))


func global_exit() -> Transform3D:
	return global_transform * exit_transform()


# --- Geometria ---

func _build_geometry() -> void:
	match kind:
		PatternGenerator.Segment.CORNER_LEFT, PatternGenerator.Segment.CORNER_RIGHT:
			_build_corner()
		PatternGenerator.Segment.CURVE_LEFT, PatternGenerator.Segment.CURVE_RIGHT:
			_build_curve()
		PatternGenerator.Segment.GAP:
			_build_sides(geometry_start, length, 0.0, 0.0)
			_build_road(geometry_start, GAP_START, 0.0, 0.0)
			_build_road(GAP_START + GAP_LENGTH, length, 0.0, 0.0)
			_add_box(Vector3(ROAD_WIDTH, 0.2, GAP_LENGTH), Vector3(0.0, -WATER_DEPTH, -(GAP_START + GAP_LENGTH / 2.0)), MAT_WATER)
			# Faixas laranja nas bordas para o buraco ser visto de longe.
			for edge in [GAP_START - EDGE_MARK_DEPTH / 2.0, GAP_START + GAP_LENGTH + EDGE_MARK_DEPTH / 2.0]:
				_add_box(Vector3(ROAD_WIDTH, 0.03, EDGE_MARK_DEPTH), Vector3(0.0, 0.015, -edge), MAT_SIGN)
		_:
			_build_sides(geometry_start, length, 0.0, rise)
			_build_road(geometry_start, length, 0.0, rise)
			if kind == PatternGenerator.Segment.STRAIGHT:
				_build_stripes()


func _build_corner() -> void:
	var far := CORNER_APPROACH + ROAD_WIDTH
	_build_sides(geometry_start, CORNER_APPROACH, 0.0, 0.0)
	_build_road(geometry_start, far, 0.0, 0.0)
	# Muro do fundo: quem não vira, bate aqui.
	var span := ROAD_WIDTH + 2.0 * (CURB_WIDTH + WALL_WIDTH)
	_add_box(Vector3(span, WALL_HEIGHT, WALL_WIDTH), Vector3(0.0, WALL_HEIGHT / 2.0, -far - WALL_WIDTH / 2.0), MAT_WALL)
	# Lado de fora da curva: calçada e muro ao longo do quadrado.
	var outer := -turn
	var center_z := -(CORNER_APPROACH + ROAD_WIDTH / 2.0)
	_add_box(Vector3(CURB_WIDTH, CURB_HEIGHT, ROAD_WIDTH), Vector3(outer * (ROAD_WIDTH + CURB_WIDTH) / 2.0, CURB_HEIGHT / 2.0, center_z), MAT_CURB)
	_add_box(Vector3(WALL_WIDTH, WALL_HEIGHT, ROAD_WIDTH), Vector3(outer * (ROAD_WIDTH / 2.0 + CURB_WIDTH + WALL_WIDTH / 2.0), WALL_HEIGHT / 2.0, center_z), MAT_WALL)
	# Placa com seta no muro do fundo, apontando para onde virar.
	var sign_z := -far + SIGN_SIZE.z / 2.0
	_add_box(SIGN_SIZE, Vector3(0.0, SIGN_HEIGHT, sign_z), MAT_SIGN)
	var arrow_mesh := PrismMesh.new()
	arrow_mesh.size = Vector3(1.0, 0.8, 0.1)
	var arrow := MeshInstance3D.new()
	arrow.mesh = arrow_mesh
	arrow.material_override = MAT_STRIPE
	arrow.position = Vector3(turn * 0.45, SIGN_HEIGHT, sign_z + 0.12)
	arrow.rotation.z = -turn * PI / 2.0
	_geometry.add_child(arrow)
	_add_box(Vector3(1.0, 0.35, 0.1), Vector3(-turn * 0.35, SIGN_HEIGHT, sign_z + 0.12), MAT_STRIPE)
	# Poste no canto de dentro da curva.
	_add_post(Vector3(turn * (ROAD_WIDTH / 2.0 + 0.6), 0.0, -CORNER_APPROACH + 0.6))


## Curva suave: pedaços curtos, cada um girado e inclinado como o caminho.
## Cada peça tem o comprimento do arco no seu raio, para não abrir frestas.
func _build_curve() -> void:
	var pieces := ceili(CURVE_ANGLE / CURVE_PIECE_ANGLE)
	var piece_angle := CURVE_ANGLE / pieces
	var curb_x := (ROAD_WIDTH + CURB_WIDTH) / 2.0
	var wall_x := ROAD_WIDTH / 2.0 + CURB_WIDTH + WALL_WIDTH / 2.0
	for i in pieces:
		var mid_s := (i + 0.5) * piece_angle * CURVE_RADIUS
		var pivot := Node3D.new()
		_geometry.add_child(pivot)
		pivot.transform = Transform3D(path_basis(mid_s), path_center(mid_s))
		_add_box(Vector3(ROAD_WIDTH, ROAD_THICKNESS, _arc_piece(0.0, piece_angle)), Vector3(0.0, -ROAD_THICKNESS / 2.0, 0.0), MAT_ROAD, pivot)
		for side in [-1.0, 1.0]:
			_add_box(Vector3(CURB_WIDTH, CURB_HEIGHT, _arc_piece(side * curb_x, piece_angle)), Vector3(side * curb_x, CURB_HEIGHT / 2.0, 0.0), MAT_CURB_PLAIN, pivot)
			_add_box(Vector3(WALL_WIDTH, WALL_HEIGHT, _arc_piece(side * wall_x, piece_angle)), Vector3(side * wall_x, WALL_HEIGHT / 2.0, 0.0), MAT_WALL_PLAIN, pivot)
	# Um poste no lado de fora, no meio da curva.
	var post_s := length / 2.0
	var outer := -turn
	var post_base := path_point_local(post_s, outer * (ROAD_WIDTH / 2.0 + 1.45))
	_add_post(post_base)


## Comprimento de uma peça da curva na posição lateral x.
func _arc_piece(x: float, piece_angle: float) -> float:
	return (CURVE_RADIUS - turn * x) * piece_angle + PIECE_OVERLAP


## Rua entre s0 e s1, subindo de h0 até h1.
func _build_road(s0: float, s1: float, h0: float, h1: float) -> void:
	if s1 - s0 <= 0.01:
		return
	var pivot := _make_pivot(s0, s1, h0, h1)
	var slope_length := _slope_length(s0, s1, h0, h1)
	_add_box(Vector3(ROAD_WIDTH, ROAD_THICKNESS, slope_length), Vector3(0.0, -ROAD_THICKNESS / 2.0, 0.0), MAT_ROAD, pivot)


## Calçadas, muros e um poste dos dois lados entre s0 e s1.
func _build_sides(s0: float, s1: float, h0: float, h1: float) -> void:
	if s1 - s0 <= 0.01:
		return
	var pivot := _make_pivot(s0, s1, h0, h1)
	var slope_length := _slope_length(s0, s1, h0, h1)
	for side in [-1.0, 1.0]:
		_add_box(Vector3(CURB_WIDTH, CURB_HEIGHT, slope_length), Vector3(side * (ROAD_WIDTH + CURB_WIDTH) / 2.0, CURB_HEIGHT / 2.0, 0.0), MAT_CURB, pivot)
		_add_box(Vector3(WALL_WIDTH, WALL_HEIGHT, slope_length), Vector3(side * (ROAD_WIDTH / 2.0 + CURB_WIDTH + WALL_WIDTH / 2.0), WALL_HEIGHT / 2.0, 0.0), MAT_WALL, pivot)
	var mid_s := (s0 + s1) / 2.0
	var mid_h := (h0 + h1) / 2.0
	_add_post(Vector3(-(ROAD_WIDTH / 2.0 + 1.45), mid_h, -mid_s))


func _build_stripes() -> void:
	for x in [-PatternGenerator.LANE_WIDTH / 2.0, PatternGenerator.LANE_WIDTH / 2.0]:
		for z in [length * 0.25, length * 0.75]:
			if z > geometry_start + STRIPE_LENGTH / 2.0:
				_add_box(Vector3(STRIPE_WIDTH, 0.02, STRIPE_LENGTH), Vector3(x, 0.01, -z), MAT_STRIPE)


func _make_pivot(s0: float, s1: float, h0: float, h1: float) -> Node3D:
	var pivot := Node3D.new()
	_geometry.add_child(pivot)
	pivot.position = Vector3(0.0, (h0 + h1) / 2.0, -(s0 + s1) / 2.0)
	pivot.rotation.x = atan2(h1 - h0, s1 - s0)
	return pivot


func _slope_length(s0: float, s1: float, h0: float, h1: float) -> float:
	return Vector2(s1 - s0, h1 - h0).length()


func _add_box(size: Vector3, center: Vector3, material: Material, parent: Node3D = null) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = center
	(parent if parent else _geometry).add_child(instance)


func _add_post(base: Vector3) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.08
	mesh.bottom_radius = 0.1
	mesh.height = POST_HEIGHT
	mesh.radial_segments = 8
	mesh.rings = 1
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = MAT_POST
	instance.position = base + Vector3(0.0, POST_HEIGHT / 2.0, 0.0)
	_geometry.add_child(instance)


# --- Obstáculos e biscoitos ---

func _build_items(generator: PatternGenerator, difficulty: float) -> void:
	var first := geometry_start + FIRST_ROW_MARGIN
	var last := length - LAST_ROW_MARGIN
	var row_count := generator.rows_for_chunk(difficulty)
	for i in row_count:
		var s := lerpf(first, last, float(i + 1) / float(row_count + 1))
		var row := generator.make_row(difficulty, not is_curve())
		for lane in PatternGenerator.LANES:
			if row[lane] != PatternGenerator.Obstacle.NONE:
				_spawn_obstacle(row[lane], lane, s)
		var coin_lane := generator.free_lane(row)
		if coin_lane >= 0 and generator.rng.randf() < COIN_LINE_CHANCE:
			_spawn_coin_line(coin_lane, s)


func _spawn_obstacle(obstacle_kind: int, lane: int, s: float) -> void:
	var obstacle := OBSTACLE_SCENE.instantiate()
	_items.add_child(obstacle)
	obstacle.transform = _item_transform(s, lane)
	obstacle.setup(obstacle_kind, lane)


func _spawn_coin_line(lane: int, center_s: float) -> void:
	var start_s := center_s - COIN_SPACING * (COINS_PER_LINE - 1) / 2.0
	for i in COINS_PER_LINE:
		var coin := COIN_SCENE.instantiate()
		_items.add_child(coin)
		coin.transform = _item_transform(start_s + i * COIN_SPACING, lane)


## Posição e orientação (locais) de um item na faixa, seguindo curva e inclinação.
func _item_transform(s: float, lane: int) -> Transform3D:
	return Transform3D(path_basis(s), path_point_local(s, PatternGenerator.lane_x(lane)))
