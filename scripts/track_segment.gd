class_name TrackSegment
extends Node3D
## Pedaço da pista: reta, rampa, curva fechada de 90° (precisa virar),
## curva suave de 45° (automática, com a pista inclinada para dentro)
## ou reta com buraco.
## A origem fica no começo do segmento, olhando para -Z (X é a direita).
## O próximo segmento começa em exit_transform(). A rua e o chão são
## caixas com o material toon; o cenário do calçadão do rio (cerca,
## hortênsias, postes, casas, palmeiras) vem do SceneryKit, uma
## MultiMesh por peça.

const ROAD_WIDTH := 7.5
const ROAD_THICKNESS := 0.3
const STRAIGHT_LENGTH := 20.0
const RAMP_LENGTH := 20.0
const CORNER_APPROACH := 12.0 ## reta antes do quadrado da curva
const CURVE_RADIUS := 32.0 ## raio da curva suave, no centro da pista
const CURVE_ANGLE := PI / 4.0 ## 45°
const CURVE_BANK := deg_to_rad(14.0) ## inclinação máxima da pista na curva suave
## Na curva suave e na rampa, rua, calçada e chão são uma malha só que segue o
## caminho (sem pedaços em degrau), com um corte a cada SWEEP_STEP metros.
const SWEEP_STEP := 1.0
const GAP_START := 9.0 ## onde o buraco começa, em metros
const GAP_LENGTH := 4.0
const WATER_DEPTH := 1.1 ## meio da água abaixo da rua: rasa, para ser vista por cima da beirada
const WATER_THICKNESS := 0.2
const GAP_WALL := 0.2 ## espessura das paredes do buraco
const CURB_WIDTH := 2.0
const CURB_HEIGHT := 0.25
const STRIPE_LENGTH := 4.0
const STRIPE_WIDTH := 0.12
const FIRST_ROW_MARGIN := 8.0 ## nada de obstáculo logo no começo do segmento
const LAST_ROW_MARGIN := 3.0
const ROW_SPACING := 8.0 ## distância entre as duas fileiras de um trecho, para dar tempo de reagir
const COINS_PER_LINE := 5
const COIN_SPACING := 1.6
const COIN_LINE_CHANCE := 0.6

# Cenário: casas de um lado, margem do rio do outro
const TOWN_SIDE := -1.0 ## lado das casas (esquerda); o outro é o rio
const TOWN_GROUND_WIDTH := 22.0 ## gramado do lado das casas
const RIVER_GROUND_WIDTH := 3.0 ## faixa de grama antes do barranco do rio
const GROUND_DEPTH := 16.0 ## o barranco desce até cobrir as rampas mais altas
const GRASS_TOP := 0.1 ## altura do gramado em relação à rua
const GRASS_THICKNESS := 0.15
const FENCE_INSET := 0.15 ## cerca um pouco para dentro da borda da calçada
const LAMP_OFFSET := 1.45 ## poste a partir da borda da rua
const BUSH_OFFSET := 0.9 ## distâncias a partir da borda da calçada
const TREE_OFFSET := 5.0
const HOUSE_OFFSET := 13.0
const PALM_OFFSET := 1.6
const BUSH_SPACING := 2.4
const BUSH_CHANCE := 0.8
const PINK_BUSH_CHANCE := 0.3
const RIVER_BUSH_CHANCE := 0.3
const TREE_SPACING := 7.0
const TREE_CHANCE := 0.5
const HOUSE_SPACING := 10.0
const PALM_SPACING := 8.0
const PALM_CHANCE := 0.6
const PROP_SCALE_MIN := 0.85
const PROP_SCALE_MAX := 1.2
## Raio de cada peça para não invadir a rua de outro segmento (casas depois
## de uma curva fechada, por exemplo). Cerca e poste ficam de fora: acompanham a rua.
const PROP_CLEARANCE := {
	SceneryKit.HOUSE: 5.0,
	SceneryKit.HOUSE_SMALL: 4.5,
	SceneryKit.TREE: 2.5,
	SceneryKit.PALM: 1.5,
	SceneryKit.HYDRANGEA: 1.0,
	SceneryKit.HYDRANGEA_PINK: 1.0,
	SceneryKit.FOREST_TREE: 2.5,
	SceneryKit.FOREST_TREE_TALL: 2.8,
	SceneryKit.ARAUCARIA: 3.0,
	SceneryKit.FERN: 0.6,
	SceneryKit.ROCK_SMALL: 0.8,
	SceneryKit.CITY_SHOP: 5.0,
	SceneryKit.CITY_BLOCK: 6.5,
	SceneryKit.CITY_TOWER_SLIM: 5.0,
	SceneryKit.CITY_OFFICE: 6.0,
	SceneryKit.CITY_TOWER: 6.5,
	SceneryKit.CITY_PLANTER: 1.0,
	SceneryKit.BUS_STOP: 1.8,
}
const CLEARANCE_SAMPLE_STEP := 1.0 ## metros entre os pontos da rua conferidos
const CLEARANCE_HEIGHT := 4.0 ## rua mais alta ou mais baixa que isso não conta
## Depois de uma curva fechada, o trecho da próxima rua que também fica livre.
const CORNER_EXIT_CLEARANCE := 30.0

const OBSTACLE_SCENE := preload("res://scenes/Obstacle.tscn")
const COIN_SCENE := preload("res://scenes/Coin.tscn")
const MAGNET_SCENE := preload("res://scenes/Magnet.tscn")
const CARROT_SCENE := preload("res://scenes/Carrot.tscn")
const APPLE_SCENE := preload("res://scenes/Apple.tscn")
const SHIELD_SCENE := preload("res://scenes/Shield.tscn")
const GATE_SCENE := preload("res://scenes/Gate.tscn")
## Onde ficam os portões do desafio de ortografia (o resto da reta fica livre).
const GATE_DISTANCE := 14.0
const MAT_ROAD := preload("res://materials/toon_ground.tres")
const MAT_CURB := preload("res://materials/toon_curb.tres")
## Sem padrão de pedra: usada nas emendas das curvas e no barranco.
const MAT_CURB_PLAIN := preload("res://materials/toon_curb_plain.tres")
const MAT_GRASS := preload("res://materials/toon_grass.tres")
const MAT_STRIPE := preload("res://materials/toon_stripe.tres")
# Floresta: estrada de terra, beirada de capim e chão da mata dos dois lados.
const MAT_DIRT := preload("res://materials/toon_dirt.tres")
const MAT_VERGE := preload("res://materials/toon_verge.tres")
const MAT_FOREST_FLOOR := preload("res://materials/toon_forest_floor.tres")
# Centro da cidade à noite: asfalto, calçada de concreto e prédios dos dois lados.
const MAT_ASPHALT := preload("res://materials/toon_asphalt.tres")
const MAT_SIDEWALK := preload("res://materials/toon_sidewalk.tres")
const MAT_CITY_FLOOR := preload("res://materials/toon_city_floor.tres")
const CITY_FRONT_GAP := 2.6 ## calçada larga entre a borda e a fachada dos prédios da frente
const CITY_BACK_ROW := 15.0 ## onde começa a fileira de torres de trás (a partir da borda)
const CITY_BUILDING_GAP := Vector2(0.3, 1.6) ## vão entre um prédio e o outro (mínimo, máximo)
const CITY_BACK_CHANCE := 0.8
const CITY_FRONT_BUILDINGS: Array[StringName] = [
	SceneryKit.CITY_SHOP, SceneryKit.CITY_SHOP, SceneryKit.CITY_BLOCK, SceneryKit.CITY_TOWER_SLIM, SceneryKit.CITY_OFFICE,
]
const CITY_BACK_BUILDINGS: Array[StringName] = [
	SceneryKit.CITY_TOWER, SceneryKit.CITY_TOWER, SceneryKit.CITY_OFFICE, SceneryKit.CITY_TOWER_SLIM,
]
const CITY_PLANTER_OFFSET := 0.9 ## floreiras a partir da borda da calçada
const CITY_PLANTER_SPACING := 8.0
const CITY_PLANTER_CHANCE := 0.6
const BUS_STOP_OFFSET := 1.3
const BUS_STOP_CHANCE := 0.18
const BUS_STOP_ROOM := 3.0 ## sem floreira a menos disso do ponto de ônibus
const CITY_SIGN_TEXT := "Centro\nda Cidade"
const GATE_SIGN_TEXT := "Trilha da\nCachoeira do Piraí"
const GATE_SIGN_FONT := preload("res://assets/fonts/baloo2_extrabold.tres")
const GATE_SIGN_HEIGHT := 4.15
const GATE_DISTANCE_ON_ENTRY := 4.0 ## onde fica o pórtico da trilha
# Floresta: espaçamento das peças (a mata é bem mais fechada que o calçadão)
const FERN_SPACING := 1.8
const FERN_CHANCE := 0.75
const ROCK_SPACING := 5.0
const ROCK_CHANCE := 0.4
const FOREST_TREE_SPACING := 3.2
const FOREST_TREE_ROWS := [3.5, 8.0, 13.5, 19.0] ## distâncias das fileiras de árvores
const ARAUCARIA_CHANCE := 0.18
const FOREST_PALM_CHANCE := 0.12
const TREE_WALL_WIDTH := 11.5 ## largura da mata fechada do fundo da curva (build_scenery.py)
const WOOD_ARROW_GAP := 0.9 ## distância da seta de madeira até a mata
const WOOD_ARROW_SCALE := 1.5 ## a seta vem com 3 m de largura do build_scenery.py
const MAT_WATER := preload("res://materials/toon_water.tres")
const MAT_SIGN := preload("res://materials/toon_cart.tres")
const SIGN_SIZE := Vector3(3.2, 1.5, 0.15)
const SIGN_HEIGHT := 1.5 ## centro da placa de curva
const EDGE_MARK_DEPTH := 0.4 ## faixa laranja na borda do buraco
# Trecho especial: prancha no canal (calçadão) ou tirolesa sobre o vale (floresta).
const SPECIAL_LENGTH := 60.0
const BOAT_RAMP := 8.0 ## rampa da prancha na entrada e na saída do canal
const BOAT_DROP := 1.4 ## a água do canal fica abaixo da rua
const BOAT_WATER_BELOW := 0.2 ## água um pouco abaixo do convés (os pés da Paçoca)
const CANAL_WATER_TOP := -BOAT_DROP - BOAT_WATER_BELOW ## topo da água, a partir da rua
const BOARD_REACH := 1.3 ## metros da prancha à frente e atrás da Paçoca
const SLOPE_STEP := 0.1 ## metros para medir a inclinação do caminho
const BOARD_SETTLE := 2.0 ## metros para ela descer da rampa para a água
const CANAL_WALL := 0.2
const ZIPLINE_PLATFORM := 6.0 ## plataforma de madeira antes e depois do vale
const ZIPLINE_SAG := 3.2 ## quanto o cabo desce no meio
const ZIPLINE_HANG := 1.75 ## cabo acima dos pés da Paçoca
const ZIPLINE_CABLE := 0.025 ## meia espessura do cabo
const ZIPLINE_BEAM := 4.6 ## trave das torres, acima da câmera
const GORGE_RIVER_DEPTH := 4.2 ## o rio passa logo abaixo das patas no meio do vale
const GORGE_WALL := 0.4
const SPECIAL_ROW_SPACING := 9.0
const SPECIAL_ROW_MARGIN := 6.0 ## nada logo depois de embarcar
const MAT_CABLE := preload("res://materials/toon_cable.tres")
const MAT_WOOD := preload("res://materials/toon_block.tres")
const MAT_ROCK := preload("res://materials/toon_rock.tres")

var kind: int = PatternGenerator.Segment.STRAIGHT
## Comprimento do caminho até o ponto de saída. Na curva, vai até o centro do quadrado.
var length := STRAIGHT_LENGTH
var rise := 0.0
var turn := 0 ## -1 esquerda, 1 direita, 0 sem curva
## Desafio de ortografia deste segmento (null se não tiver).
var challenge: WordBank.Challenge
## Cenário do segmento (PatternGenerator.Biome): calçadão do rio, floresta, centro ou calçadão com chuva.
var biome: int = PatternGenerator.Biome.TOWN
## Primeiro segmento do cenário: ganha o pórtico da trilha (floresta) ou o do centro.
var biome_entry := false
var _mat_road: Material = MAT_ROAD
var _mat_curb: Material = MAT_CURB
var _mat_curb_plain: Material = MAT_CURB_PLAIN
var _mat_grass: Material = MAT_GRASS
## Onde a geometria começa (depois de uma curva, o quadrado da curva já cobre o início).
var geometry_start := 0.0
var next: TrackSegment = null

## Cópias de cada peça do cenário, juntadas numa MultiMesh no fim da montagem.
var _props: Dictionary = {}
## Sem obstáculos, só biscoitos (a reta logo depois de uma curva fechada).
var obstacle_free := false
## Uma das caçambas deste trecho leva o portal da fase secreta.
var has_portal := false
## Segmentos anteriores próximos: o cenário deste não pode cair na rua deles.
var neighbors: Array[TrackSegment] = []
## Pontos do meio das ruas vizinhas (locais), onde não pode ter cenário.
var _road_points: PackedVector3Array = PackedVector3Array()
var _rng := RandomNumberGenerator.new()

@onready var _geometry: Node3D = $Geometry
@onready var _items: Node3D = $Items


## challenge: se vier, a reta recebe os três portões do desafio de ortografia
## no lugar dos obstáculos.
func setup(new_kind: int, start_offset: float, generator: PatternGenerator, difficulty: float, empty: bool,
		new_challenge: WordBank.Challenge = null) -> void:
	kind = new_kind
	challenge = new_challenge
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
		PatternGenerator.Segment.SPECIAL:
			length = SPECIAL_LENGTH
		_:
			length = STRAIGHT_LENGTH
	_build_geometry()
	if challenge:
		_build_gates()
	elif is_special():
		if not empty:
			_build_special_items(generator, difficulty)
	elif not empty and (kind == PatternGenerator.Segment.STRAIGHT or is_curve()):
		_build_items(generator, difficulty)


## Curva fechada: a Paçoca precisa virar no tempo certo.
func is_corner() -> bool:
	return PatternGenerator.is_corner(kind)


func is_forest() -> bool:
	return PatternGenerator.scenery_of(biome) == PatternGenerator.Biome.FOREST


func is_city() -> bool:
	return PatternGenerator.scenery_of(biome) == PatternGenerator.Biome.CITY


## Calçadão do rio (com ou sem chuva).
func is_town() -> bool:
	return PatternGenerator.scenery_of(biome) == PatternGenerator.Biome.TOWN


func is_special() -> bool:
	return kind == PatternGenerator.Segment.SPECIAL


## O que a Paçoca usa neste trecho especial: &"boat", &"zipline" ou &"".
func ride() -> StringName:
	if not is_special():
		return &""
	return &"zipline" if is_forest() else &"boat"


## A Paçoca está na prancha ou pendurada no cabo na distância s?
func is_riding(s: float) -> bool:
	match ride():
		&"boat":
			return s > BOAT_RAMP * 0.5 and s < length - BOAT_RAMP * 0.5
		&"zipline":
			return s > ZIPLINE_PLATFORM and s < length - ZIPLINE_PLATFORM
	return false


## Altura do caminho no trecho especial: desce até a água do canal ou
## acompanha a barriga do cabo da tirolesa, sem degraus nas pontas.
func special_height(s: float) -> float:
	match ride():
		&"boat":
			return -BOAT_DROP * smoothstep(0.0, BOAT_RAMP, s) * (1.0 - smoothstep(length - BOAT_RAMP, length, s))
		&"zipline":
			var span := length - 2.0 * ZIPLINE_PLATFORM
			var t := clampf((s - ZIPLINE_PLATFORM) / span, 0.0, 1.0)
			return -ZIPLINE_SAG * (1.0 - cos(TAU * t)) / 2.0
	return 0.0


## Inclinação do caminho no trecho especial, em radianos (positiva subindo).
func special_slope(s: float) -> float:
	return atan((special_height(s + SLOPE_STEP) - special_height(s - SLOPE_STEP)) / (2.0 * SLOPE_STEP))


## Quanto a prancha ainda está sobre a rampa: 1 na rampa, 0 solta na água.
func board_ramp(s: float) -> float:
	var from_ramp := minf(s, length - s) - BOAT_RAMP - BOARD_REACH
	return 1.0 - smoothstep(0.0, BOARD_SETTLE, from_ramp)


## A prancha inteira já saiu da rampa e está na água?
func is_on_water(s: float) -> bool:
	return ride() == &"boat" and minf(s, length - s) > BOAT_RAMP + BOARD_REACH


## Curva suave: a Paçoca acompanha sozinha.
func is_curve() -> bool:
	return PatternGenerator.is_curve(kind)


## Onde a Paçoca bate na casa do fundo se não virar.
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
	elif is_special():
		height = special_height(s)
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
	_rng.randomize()
	_props.clear()
	if is_forest():
		_mat_road = MAT_DIRT
		_mat_curb = MAT_VERGE
		_mat_curb_plain = MAT_VERGE
		_mat_grass = MAT_FOREST_FLOOR
	elif is_city():
		_mat_road = MAT_ASPHALT
		_mat_curb = MAT_SIDEWALK
		_mat_curb_plain = MAT_SIDEWALK
		_mat_grass = MAT_CITY_FLOOR
	_collect_road_points()
	match kind:
		PatternGenerator.Segment.CORNER_LEFT, PatternGenerator.Segment.CORNER_RIGHT:
			_build_corner()
		PatternGenerator.Segment.CURVE_LEFT, PatternGenerator.Segment.CURVE_RIGHT:
			_build_curve()
		PatternGenerator.Segment.SPECIAL:
			if is_forest():
				_build_zipline()
			else:
				_build_canal()
		PatternGenerator.Segment.GAP:
			_build_sides(geometry_start, length, 0.0, 0.0)
			_build_road(geometry_start, GAP_START, 0.0, 0.0)
			_build_road(GAP_START + GAP_LENGTH, length, 0.0, 0.0)
			_add_box(Vector3(ROAD_WIDTH, WATER_THICKNESS, GAP_LENGTH), Vector3(0.0, -WATER_DEPTH, -(GAP_START + GAP_LENGTH / 2.0)), MAT_WATER)
			_build_gap_walls()
			# Faixas laranja nas bordas para o buraco ser visto de longe.
			for edge in [GAP_START - EDGE_MARK_DEPTH / 2.0, GAP_START + GAP_LENGTH + EDGE_MARK_DEPTH / 2.0]:
				_add_box(Vector3(ROAD_WIDTH, 0.03, EDGE_MARK_DEPTH), Vector3(0.0, 0.015, -edge), MAT_SIGN)
		_:
			if kind == PatternGenerator.Segment.STRAIGHT:
				_build_sides(geometry_start, length, 0.0, rise)
				_build_road(geometry_start, length, 0.0, rise)
			else:
				# rampa: malha contínua, emendando liso com as retas
				_build_swept(geometry_start, length, _mat_curb)
				for side in [-1.0, 1.0]:
					_scatter_side(side, geometry_start, length)
				_add_lamp((geometry_start + length) / 2.0, TOWN_SIDE)
			if kind == PatternGenerator.Segment.STRAIGHT and not is_forest():
				_build_stripes()
	if biome_entry and is_forest():
		_build_forest_gate()
	elif biome_entry and is_city():
		_build_city_gate()
	_flush_props()


## Paredes de pedra dos quatro lados do buraco, da rua até o fundo da água: sem elas dá
## para ver por baixo da rua e da calçada, que são placas finas.
func _build_gap_walls() -> void:
	var bottom := -WATER_DEPTH - WATER_THICKNESS / 2.0
	var middle := -(GAP_START + GAP_LENGTH / 2.0)
	# nas pontas, embaixo da rua e rente à beirada dela
	var end_height := -ROAD_THICKNESS - bottom
	for s: float in [GAP_START - GAP_WALL / 2.0, GAP_START + GAP_LENGTH + GAP_WALL / 2.0]:
		_add_box(Vector3(ROAD_WIDTH, end_height, GAP_WALL), Vector3(0.0, bottom + end_height / 2.0, -s), MAT_ROCK)
	# nos lados, embaixo da calçada e rente ao meio-fio
	for side: float in [-1.0, 1.0]:
		_add_box(Vector3(GAP_WALL, -bottom, GAP_LENGTH + 2.0 * GAP_WALL), Vector3(side * (ROAD_WIDTH + GAP_WALL) / 2.0, bottom / 2.0, middle), MAT_ROCK)


func _build_corner() -> void:
	var far := CORNER_APPROACH + ROAD_WIDTH
	_build_sides(geometry_start, CORNER_APPROACH, 0.0, 0.0)
	_build_road(geometry_start, far, 0.0, 0.0)
	# Casa enxaimel (mata fechada, na floresta; prédio, no centro) no fundo:
	# quem não vira, bate nela.
	var span := ROAD_WIDTH + 2.0 * CURB_WIDTH
	if is_forest():
		var wall_basis := Basis(Vector3.UP, PI).scaled(Vector3(span / TREE_WALL_WIDTH, 1.0, 1.0))
		_add_prop(SceneryKit.TREE_WALL, Transform3D(wall_basis, Vector3(0.0, 0.0, -far)))
	elif is_city():
		var size: Vector2 = SceneryKit.CITY_BUILDING_SIZE[SceneryKit.CITY_BLOCK]
		var block_basis := Basis(Vector3.UP, PI).scaled(Vector3(span / size.x, 1.0, 1.0))
		_add_prop(SceneryKit.CITY_BLOCK, Transform3D(block_basis, Vector3(0.0, 0.0, -far - size.y / 2.0)))
	else:
		var house_basis := Basis(Vector3.UP, PI).scaled(Vector3(span / SceneryKit.HOUSE_WIDTH, 1.0, 1.0))
		_add_prop(SceneryKit.HOUSE, Transform3D(house_basis, Vector3(0.0, 0.0, -far - SceneryKit.HOUSE_DEPTH / 2.0)))
	var lot := SceneryKit.HOUSE_DEPTH + 2.0
	_add_box(Vector3(span, GROUND_DEPTH, lot), Vector3(0.0, -GROUND_DEPTH / 2.0, -far - lot / 2.0), _mat_grass)
	# Lado de fora da curva: calçada, chão e cerca ao longo do quadrado.
	var outer := float(-turn)
	var center_z := -(CORNER_APPROACH + ROAD_WIDTH / 2.0)
	_add_box(Vector3(CURB_WIDTH, CURB_HEIGHT, ROAD_WIDTH), Vector3(outer * (ROAD_WIDTH + CURB_WIDTH) / 2.0, CURB_HEIGHT / 2.0, center_z), _mat_curb)
	var square := _make_pivot(CORNER_APPROACH, far, 0.0, 0.0)
	_add_ground(outer, ROAD_WIDTH, square)
	_scatter_side(outer, CORNER_APPROACH, far)
	# Seta apontando para onde virar: de madeira na frente da mata, ou placa na casa.
	if is_forest():
		# a seta nasce apontando para +X; meia volta aponta para -X
		var arrow_basis := (Basis.IDENTITY if turn > 0 else Basis(Vector3.UP, PI)).scaled(Vector3.ONE * WOOD_ARROW_SCALE)
		_add_prop(SceneryKit.WOOD_ARROW, Transform3D(arrow_basis, Vector3(0.0, 0.0, -far + WOOD_ARROW_GAP)))
		return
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
	_add_lamp(CORNER_APPROACH - 0.6, float(turn))


## Canal da prancha: a rua desce por uma rampa até a água, a Paçoca
## navega entre as muretas e sobe pela rampa do outro lado.
func _build_canal() -> void:
	_build_sides(0.0, length, 0.0, 0.0)
	_add_sweep(0.0, BOAT_RAMP, -ROAD_WIDTH / 2.0, ROAD_WIDTH / 2.0, -ROAD_THICKNESS, 0.0, _mat_road, false)
	_add_sweep(length - BOAT_RAMP, length, -ROAD_WIDTH / 2.0, ROAD_WIDTH / 2.0, -ROAD_THICKNESS, 0.0, _mat_road, false)
	var depth := 1.0
	_add_box(Vector3(ROAD_WIDTH, depth, length - BOAT_RAMP), Vector3(0.0, CANAL_WATER_TOP - depth / 2.0, -length / 2.0), MAT_WATER)
	# muretas de pedra dos dois lados do canal, da água até a calçada
	var wall_height := BOAT_DROP + BOAT_WATER_BELOW + depth
	for side in [-1.0, 1.0]:
		_add_box(Vector3(CANAL_WALL, wall_height, length), Vector3(side * (ROAD_WIDTH - CANAL_WALL) / 2.0, -wall_height / 2.0, -length / 2.0), MAT_CURB_PLAIN)


## Tirolesa: plataforma de madeira, vale com um rio lá embaixo, três cabos
## (um por faixa) entre duas torres e a plataforma de chegada.
func _build_zipline() -> void:
	var far := length - ZIPLINE_PLATFORM
	_build_sides(0.0, ZIPLINE_PLATFORM, 0.0, 0.0)
	_build_sides(far, length, 0.0, 0.0)
	for range_ in [[0.0, ZIPLINE_PLATFORM], [far, length]]:
		var pivot := _make_pivot(range_[0], range_[1], 0.0, 0.0)
		_add_box(Vector3(ROAD_WIDTH, ROAD_THICKNESS, range_[1] - range_[0]), Vector3(0.0, -ROAD_THICKNESS / 2.0, 0.0), MAT_WOOD, pivot)
	# barrancos do vale (o chão da mata dos dois lados) e o rio no fundo
	var middle := _make_pivot(ZIPLINE_PLATFORM, far, 0.0, 0.0)
	for side in [-1.0, 1.0]:
		_add_ground(side, far - ZIPLINE_PLATFORM, middle)
		_scatter_side(side, ZIPLINE_PLATFORM, far)
	var gorge := ROAD_WIDTH + 2.0 * CURB_WIDTH
	_add_box(Vector3(gorge, 0.2, far - ZIPLINE_PLATFORM), Vector3(0.0, -GORGE_RIVER_DEPTH, -length / 2.0), MAT_WATER)
	# paredes de pedra do vale, na frente da terra da mata
	for side in [-1.0, 1.0]:
		_add_box(Vector3(GORGE_WALL, GORGE_RIVER_DEPTH, far - ZIPLINE_PLATFORM), Vector3(side * (gorge - GORGE_WALL) / 2.0, -GORGE_RIVER_DEPTH / 2.0, -length / 2.0), MAT_ROCK)
	# cabos: seguem a barriga do caminho, ZIPLINE_HANG acima dos pés
	for lane in PatternGenerator.LANES:
		var x := PatternGenerator.lane_x(lane)
		_add_sweep(ZIPLINE_PLATFORM, far, x - ZIPLINE_CABLE, x + ZIPLINE_CABLE, ZIPLINE_HANG - ZIPLINE_CABLE, ZIPLINE_HANG + ZIPLINE_CABLE, MAT_CABLE, false)
	# torres de madeira nas duas pontas: trave alta e um tirante até cada cabo
	for s in [ZIPLINE_PLATFORM, far]:
		for side in [-1.0, 1.0]:
			_add_box(Vector3(0.35, ZIPLINE_BEAM, 0.35), Vector3(side * (ROAD_WIDTH / 2.0 + 0.3), ZIPLINE_BEAM / 2.0, -s), MAT_WOOD)
		_add_box(Vector3(ROAD_WIDTH + 1.0, 0.35, 0.35), Vector3(0.0, ZIPLINE_BEAM, -s), MAT_WOOD)
		for lane in PatternGenerator.LANES:
			var drop := ZIPLINE_BEAM - ZIPLINE_HANG
			_add_box(Vector3(0.04, drop, 0.04), Vector3(PatternGenerator.lane_x(lane), ZIPLINE_HANG + drop / 2.0, -s), MAT_CABLE)


## Curva suave: pedaços curtos, cada um girado e inclinado como o caminho.
## Cada peça tem o comprimento do arco no seu raio, para não abrir frestas.
func _build_curve() -> void:
	_build_swept(0.0, length, _mat_curb_plain)
	for side in [-1.0, 1.0]:
		_scatter_side(side, 0.0, length)
	_add_lamp(length / 2.0, TOWN_SIDE)


## Rua, calçadas e chão como malhas contínuas que seguem o caminho
## (curva, inclinação lateral e rampa), sem degraus entre pedaços.
## O lado de fora do chão fica sempre na horizontal.
func _build_swept(s0: float, s1: float, curb_material: Material) -> void:
	_add_sweep(s0, s1, -ROAD_WIDTH / 2.0, ROAD_WIDTH / 2.0, -ROAD_THICKNESS, 0.0, _mat_road, false)
	var edge := ROAD_WIDTH / 2.0 + CURB_WIDTH
	for side in [-1.0, 1.0]:
		_add_sweep(s0, s1, side * ROAD_WIDTH / 2.0, side * edge, -ROAD_THICKNESS, CURB_HEIGHT, curb_material, false)
		var far: float = side * (edge + _ground_width(side))
		if _wide_ground(side):
			_add_sweep(s0, s1, side * edge, far, GRASS_TOP - GROUND_DEPTH, GRASS_TOP, _mat_grass, true)
		else:
			_add_sweep(s0, s1, side * edge, far, GRASS_TOP - GRASS_THICKNESS, GRASS_TOP, _mat_grass, false)
			_add_sweep(s0, s1, side * edge, far, GRASS_TOP - GRASS_THICKNESS - GROUND_DEPTH, GRASS_TOP - GRASS_THICKNESS, _mat_curb_plain, false)


## Ponto da seção da pista: x à direita e y para cima. Com level, ignora a
## inclinação lateral (só segue direção e altura do caminho).
func _section_point(s: float, x: float, y: float, level: bool) -> Vector3:
	var section_basis := Basis(Vector3.UP, path_yaw(s)) if level else path_basis(s)
	return path_center(s) + section_basis * Vector3(x, y, 0.0)


## Caixa varrida ao longo do caminho, de s0 a s1, entre x0 e x1 e de bottom a
## top. outer_level deixa o lado x1 na horizontal (o gramado longe da rua).
func _add_sweep(s0: float, s1: float, x0: float, x1: float, bottom: float, top: float, material: Material, outer_level: bool) -> void:
	var steps := maxi(1, ceili((s1 - s0) / SWEEP_STEP))
	# cantos da seção: em cima perto, em cima longe, embaixo longe, embaixo perto
	var sections: Array[PackedVector3Array] = []
	for i in steps + 1:
		var s := lerpf(s0, s1, float(i) / steps)
		sections.append(PackedVector3Array([
			_section_point(s, x0, top, false),
			_section_point(s, x1, top, outer_level),
			_section_point(s, x1, bottom, outer_level),
			_section_point(s, x0, bottom, false),
		]))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in steps:
		var a := sections[i]
		var b := sections[i + 1]
		for face in 4:
			var j := (face + 1) % 4
			_add_quad(st, a[face], a[j], b[j], b[face], _section_center(a, b))
	_add_cap(st, sections[0], sections[1])
	_add_cap(st, sections[steps], sections[steps - 1])
	var instance := MeshInstance3D.new()
	instance.mesh = st.commit()
	instance.material_override = material
	_geometry.add_child(instance)


func _section_center(a: PackedVector3Array, b: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for p in a:
		sum += p
	for p in b:
		sum += p
	return sum / 8.0


## Tampa da ponta da caixa varrida, virada para longe da seção vizinha.
func _add_cap(st: SurfaceTool, section: PackedVector3Array, neighbor: PackedVector3Array) -> void:
	_add_quad(st, section[0], section[1], section[2], section[3], _section_center(neighbor, neighbor))


## Quadrilátero com a frente virada para longe de inside (normal plana).
func _add_quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, inside: Vector3) -> void:
	var normal := (p2 - p0).cross(p1 - p3).normalized()
	if normal.dot((p0 + p1 + p2 + p3) / 4.0 - inside) < 0.0:
		normal = -normal
	for tri in [[p0, p1, p2], [p0, p2, p3]]:
		var a: Vector3 = tri[0]
		var b: Vector3 = tri[1]
		var c: Vector3 = tri[2]
		# o Godot desenha a frente no sentido horário: normal da frente = (c - a) x (b - a)
		if (c - a).cross(b - a).dot(normal) < 0.0:
			var swap := b
			b = c
			c = swap
		for p in [a, b, c]:
			st.set_normal(normal)
			st.add_vertex(p)


## Rua entre s0 e s1, subindo de h0 até h1.
func _build_road(s0: float, s1: float, h0: float, h1: float) -> void:
	if s1 - s0 <= 0.01:
		return
	var pivot := _make_pivot(s0, s1, h0, h1)
	var slope_length := _slope_length(s0, s1, h0, h1)
	_add_box(Vector3(ROAD_WIDTH, ROAD_THICKNESS, slope_length), Vector3(0.0, -ROAD_THICKNESS / 2.0, 0.0), _mat_road, pivot)


## Calçadas, chão, cerca e cenário dos dois lados entre s0 e s1.
func _build_sides(s0: float, s1: float, h0: float, h1: float) -> void:
	if s1 - s0 <= 0.01:
		return
	var pivot := _make_pivot(s0, s1, h0, h1)
	var slope_length := _slope_length(s0, s1, h0, h1)
	for side in [-1.0, 1.0]:
		_add_box(Vector3(CURB_WIDTH, CURB_HEIGHT, slope_length), Vector3(side * (ROAD_WIDTH + CURB_WIDTH) / 2.0, CURB_HEIGHT / 2.0, 0.0), _mat_curb, pivot)
		_add_ground(side, slope_length, pivot)
		_scatter_side(side, s0, s1)
	_add_lamp((s0 + s1) / 2.0, TOWN_SIDE)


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


# --- Cenário ---

## Chão largo dos dois lados na floresta e no centro; no calçadão, só do lado das casas.
func _wide_ground(side: float) -> bool:
	return side == TOWN_SIDE or not is_town()


func _ground_width(side: float) -> float:
	return TOWN_GROUND_WIDTH if _wide_ground(side) else RIVER_GROUND_WIDTH


## Chão ao lado da calçada: gramado largo do lado das casas; do lado do rio,
## uma faixa de grama em cima de um barranco de pedra.
func _add_ground(side: float, piece_length: float, parent: Node3D) -> void:
	var width := _ground_width(side)
	var x := side * (ROAD_WIDTH / 2.0 + CURB_WIDTH + width / 2.0)
	if _wide_ground(side):
		_add_box(Vector3(width, GROUND_DEPTH, piece_length), Vector3(x, GRASS_TOP - GROUND_DEPTH / 2.0, 0.0), _mat_grass, parent)
		return
	_add_box(Vector3(width, GRASS_THICKNESS, piece_length), Vector3(x, GRASS_TOP - GRASS_THICKNESS / 2.0, 0.0), _mat_grass, parent)
	_add_box(Vector3(width, GROUND_DEPTH, piece_length), Vector3(x, GRASS_TOP - GRASS_THICKNESS - GROUND_DEPTH / 2.0, 0.0), _mat_curb_plain, parent)


## Espalha cerca, flores, árvores, casas e palmeiras num lado, entre s0 e s1.
func _scatter_side(side: float, s0: float, s1: float) -> void:
	var span := s1 - s0
	if span <= 0.5:
		return
	if is_forest():
		_scatter_forest(side, s0, s1)
		return
	if is_city():
		_scatter_city(side, s0, s1)
		return
	var edge := ROAD_WIDTH / 2.0 + CURB_WIDTH
	var facing := side * PI / 2.0 # frente da peça virada para a rua
	# cerca contínua, com lances esticados para fechar o trecho certinho
	var count := maxi(1, ceili(span / SceneryKit.FENCE_LENGTH))
	var step := span / count
	for i in count:
		_place(SceneryKit.FENCE, s0 + (i + 0.5) * step, side * (edge - FENCE_INSET), CURB_HEIGHT, PI / 2.0, Vector3(step / SceneryKit.FENCE_LENGTH, 1.0, 1.0))
	if side == TOWN_SIDE:
		for s in _stops(s0, s1, BUSH_SPACING, BUSH_CHANCE):
			var bush := SceneryKit.HYDRANGEA_PINK if _rng.randf() < PINK_BUSH_CHANCE else SceneryKit.HYDRANGEA
			_place(bush, s, side * (edge + BUSH_OFFSET), GRASS_TOP, _rng.randf() * TAU, _random_scale())
		for s in _stops(s0, s1, TREE_SPACING, TREE_CHANCE):
			_place(SceneryKit.TREE, s, side * (edge + TREE_OFFSET), GRASS_TOP, _rng.randf() * TAU, _random_scale())
		var houses := _stops(s0, s1, HOUSE_SPACING, 1.0)
		for i in houses.size():
			var house := SceneryKit.HOUSE if (i + _rng.randi()) % 2 == 0 else SceneryKit.HOUSE_SMALL
			_place(house, houses[i], side * (edge + HOUSE_OFFSET), GRASS_TOP, facing)
	else:
		for s in _stops(s0, s1, PALM_SPACING, PALM_CHANCE):
			_place(SceneryKit.PALM, s, side * (edge + PALM_OFFSET), GRASS_TOP, _rng.randf() * TAU, _random_scale())
		for s in _stops(s0, s1, BUSH_SPACING * 2.0, RIVER_BUSH_CHANCE):
			_place(SceneryKit.HYDRANGEA_PINK, s, side * (edge + BUSH_OFFSET), GRASS_TOP, _rng.randf() * TAU, _random_scale())


## Mata dos dois lados: samambaias na beirada, pedras, e fileiras de árvores
## (de vez em quando uma araucária ou uma palmeira juçara).
func _scatter_forest(side: float, s0: float, s1: float) -> void:
	var edge := ROAD_WIDTH / 2.0 + CURB_WIDTH
	for s in _stops(s0, s1, FERN_SPACING, FERN_CHANCE):
		_place(SceneryKit.FERN, s, side * (edge + _rng.randf_range(0.3, 1.6)), GRASS_TOP, _rng.randf() * TAU, _random_scale())
	for s in _stops(s0, s1, ROCK_SPACING, ROCK_CHANCE):
		_place(SceneryKit.ROCK_SMALL, s, side * (edge + _rng.randf_range(0.5, 2.5)), GRASS_TOP, _rng.randf() * TAU, _random_scale())
	for row in FOREST_TREE_ROWS:
		for s in _stops(s0, s1, FOREST_TREE_SPACING * (1.0 + row * 0.04), 0.85):
			var x: float = side * (edge + row + _rng.randf_range(-0.8, 0.8))
			var roll := _rng.randf()
			var tree := SceneryKit.FOREST_TREE if roll < 0.5 else SceneryKit.FOREST_TREE_TALL
			if roll > 1.0 - ARAUCARIA_CHANCE and row > FOREST_TREE_ROWS[0]:
				tree = SceneryKit.ARAUCARIA
			elif roll < FOREST_PALM_CHANCE and row == FOREST_TREE_ROWS[0]:
				tree = SceneryKit.PALM
			_place(tree, s, x, GRASS_TOP, _rng.randf() * TAU, _random_scale())


## Centro da cidade: floreiras e ponto de ônibus na calçada, poste de luz,
## uma fileira de prédios baixos colados na calçada e torres atrás.
func _scatter_city(side: float, s0: float, s1: float) -> void:
	var edge := ROAD_WIDTH / 2.0 + CURB_WIDTH
	var facing := side * PI / 2.0 # frente da peça virada para a rua
	var bus_s := NAN
	if s1 - s0 > 2.0 * BUS_STOP_ROOM and _rng.randf() < BUS_STOP_CHANCE:
		bus_s = (s0 + s1) / 2.0
		_place(SceneryKit.BUS_STOP, bus_s, side * (edge + BUS_STOP_OFFSET), GRASS_TOP, facing)
	for s in _stops(s0, s1, CITY_PLANTER_SPACING, CITY_PLANTER_CHANCE):
		if is_nan(bus_s) or absf(s - bus_s) > BUS_STOP_ROOM:
			_place(SceneryKit.CITY_PLANTER, s, side * (edge + CITY_PLANTER_OFFSET), GRASS_TOP, _rng.randf() * TAU)
	if side != TOWN_SIDE:
		_add_lamp((s0 + s1) / 2.0, side) # o do outro lado vem do _build_sides
	_city_row(side, s0, s1, edge + CITY_FRONT_GAP, CITY_FRONT_BUILDINGS, 1.0)
	_city_row(side, s0, s1, edge + CITY_BACK_ROW, CITY_BACK_BUILDINGS, CITY_BACK_CHANCE)


## Prédios lado a lado entre s0 e s1, com a fachada a `front` metros do meio
## da rua. Nenhum passa do fim do trecho (o próximo segmento começa os dele).
func _city_row(side: float, s0: float, s1: float, front: float, choices: Array[StringName], chance: float) -> void:
	var s := s0 + _rng.randf_range(0.0, CITY_BUILDING_GAP.y)
	while s < s1:
		var building: StringName = choices[_rng.randi() % choices.size()]
		var size: Vector2 = SceneryKit.CITY_BUILDING_SIZE[building]
		var x := side * (front + size.y / 2.0)
		# na curva suave, a fileira de dentro é mais curta que o meio da rua
		var stretch := _arc_factor(x)
		var width := size.x * stretch
		if s + width > s1:
			break
		if _rng.randf() < chance:
			_place(building, s + width / 2.0, x, GRASS_TOP, side * PI / 2.0)
		s += width + _rng.randf_range(CITY_BUILDING_GAP.x, CITY_BUILDING_GAP.y) * stretch


## Quantos metros do meio da rua cabem em um metro na lateral x (curva suave).
func _arc_factor(x: float) -> float:
	if not is_curve():
		return 1.0
	return CURVE_RADIUS / maxf(CURVE_RADIUS - turn * x, 1.0)


## Pórtico de madeira com a placa da trilha, na entrada da floresta.
func _build_forest_gate() -> void:
	_build_entry_gate(SceneryKit.FOREST_GATE, GATE_SIGN_TEXT, Color("#FFF3D6"), Color("#5A3A20"))


## Pórtico de aço com a placa verde de rua, na entrada do centro da cidade.
func _build_city_gate() -> void:
	_build_entry_gate(SceneryKit.CITY_GATE, CITY_SIGN_TEXT, Color("#F4F1EA"), Color("#1E4A30"))


func _build_entry_gate(prop: StringName, text: String, color: Color, outline: Color) -> void:
	var s := geometry_start + GATE_DISTANCE_ON_ENTRY
	_add_prop(prop, Transform3D(path_basis(s), path_point_local(s, 0.0)))
	var label := Label3D.new()
	label.text = text
	label.font = GATE_SIGN_FONT
	label.font_size = 80
	label.outline_size = 16
	label.pixel_size = 0.005
	label.modulate = color
	label.outline_modulate = outline
	label.transform = Transform3D(path_basis(s), path_point_local(s, 0.0) + path_basis(s) * Vector3(0.0, GATE_SIGN_HEIGHT, 0.15))
	_geometry.add_child(label)


## Poste com a faixa de Joinville (ou poste de luz, no centro), em cima da
## calçada, com o braço sobre a rua.
func _add_lamp(s: float, side: float) -> void:
	if is_forest():
		return
	var lamp := SceneryKit.CITY_LAMP if is_city() else SceneryKit.LAMP_POST
	_place(lamp, s, side * (ROAD_WIDTH / 2.0 + LAMP_OFFSET), CURB_HEIGHT, side * PI / 2.0)


## Posições ao longo do trecho, com espaçamento e chance de cada uma aparecer.
func _stops(s0: float, s1: float, spacing: float, chance: float) -> Array[float]:
	var result: Array[float] = []
	var s := s0 + spacing * _rng.randf_range(0.3, 0.7)
	while s < s1 - spacing * 0.3:
		if _rng.randf() < chance:
			result.append(s + _rng.randf_range(-0.2, 0.2) * spacing)
		s += spacing
	return result


func _random_scale() -> Vector3:
	return Vector3.ONE * _rng.randf_range(PROP_SCALE_MIN, PROP_SCALE_MAX)


## Coloca uma peça em pé no caminho (distância s, lateral x), acima do chão.
func _place(prop: StringName, s: float, x: float, height: float, yaw: float, scale: Vector3 = Vector3.ONE) -> void:
	var point := _ground_point(s, x) + Vector3(0.0, height, 0.0)
	if PROP_CLEARANCE.has(prop) and _blocks_road(point, PROP_CLEARANCE[prop] * maxf(scale.x, scale.z)):
		return
	var prop_basis := Basis(Vector3.UP, path_yaw(s) + yaw).scaled(scale)
	_add_prop(prop, Transform3D(prop_basis, point))


## Ponto do chão (local) na distância s e lateral x. Na curva inclinada, o
## gramado largo sai da beirada inclinada e chega na horizontal lá longe
## (veja _build_swept); as peças acompanham essa rampa, sem flutuar nem afundar.
func _ground_point(s: float, x: float) -> Vector3:
	var edge := ROAD_WIDTH / 2.0 + CURB_WIDTH
	var side := signf(x)
	var wide := _wide_ground(side)
	if absf(x) <= edge or not wide or is_zero_approx(path_roll(s)):
		return path_point_local(s, x)
	var width := _ground_width(side)
	var t := clampf((absf(x) - edge) / width, 0.0, 1.0)
	var near := _section_point(s, side * edge, 0.0, false)
	var far := _section_point(s, side * (edge + width), 0.0, true)
	return near.lerp(far, t)


## Junta os pontos das ruas que o cenário deste segmento não pode cobrir:
## a dos segmentos anteriores e, na curva fechada, a da rua que sai dela.
func _collect_road_points() -> void:
	_road_points.clear()
	for neighbor in neighbors:
		if not is_instance_valid(neighbor):
			continue
		var s := neighbor.geometry_start
		while s <= neighbor.length:
			_road_points.append(to_local(neighbor.path_point(s, 0.0)))
			s += CLEARANCE_SAMPLE_STEP
	if is_corner():
		var exit := exit_transform()
		var d := 0.0
		while d <= CORNER_EXIT_CLEARANCE:
			_road_points.append(exit * Vector3(0.0, 0.0, -d))
			d += CLEARANCE_SAMPLE_STEP


## A peça (centro em point, raio radius) cairia em cima de alguma rua vizinha?
func _blocks_road(point: Vector3, radius: float) -> bool:
	var limit := ROAD_WIDTH / 2.0 + CURB_WIDTH + radius
	for road in _road_points:
		if absf(road.y - point.y) < CLEARANCE_HEIGHT and Vector2(road.x - point.x, road.z - point.z).length() < limit:
			return true
	return false


func _add_prop(prop: StringName, prop_transform: Transform3D) -> void:
	if not _props.has(prop):
		var list: Array[Transform3D] = []
		_props[prop] = list
	_props[prop].append(prop_transform)


func _flush_props() -> void:
	for prop: StringName in _props:
		_geometry.add_child(SceneryKit.multimesh(prop, _props[prop]))
	_props.clear()


# --- Obstáculos e biscoitos ---

func _build_items(generator: PatternGenerator, difficulty: float) -> void:
	var first := geometry_start + FIRST_ROW_MARGIN
	var last := length - LAST_ROW_MARGIN
	var row_count := generator.rows_for_chunk(difficulty)
	var place_magnet := generator.roll_magnet()
	var place_carrot := generator.roll_carrot()
	var place_apple := generator.roll_apple()
	var place_shield := generator.roll_shield()
	if obstacle_free:
		var lane := generator.rng.randi_range(0, PatternGenerator.LANES - 1)
		if place_carrot:
			_spawn_item(CARROT_SCENE, lane, (first + last) / 2.0)
		elif place_apple:
			_spawn_item(APPLE_SCENE, lane, (first + last) / 2.0)
		elif place_magnet:
			_spawn_magnet(lane, (first + last) / 2.0)
		elif place_shield:
			_spawn_item(SHIELD_SCENE, lane, (first + last) / 2.0)
		else:
			_spawn_coin_line(lane, (first + last) / 2.0)
		return
	for i in row_count:
		var s := (first + last) / 2.0 if row_count == 1 else first + i * minf(ROW_SPACING, last - first)
		var row := generator.make_row(difficulty, not is_curve())
		var portal_lane := generator.place_portal(row) if has_portal and i == 0 else -1
		for lane in PatternGenerator.LANES:
			if row[lane] != PatternGenerator.Obstacle.NONE:
				var obstacle := _spawn_obstacle(row[lane], lane, s)
				if lane == portal_lane:
					obstacle.add_portal()
		var coin_lane := generator.free_lane(row)
		if place_magnet and coin_lane >= 0:
			# o ímã fica na faixa livre da primeira fileira, no lugar dos biscoitos
			_spawn_magnet(coin_lane, s)
			place_magnet = false
		elif place_carrot and coin_lane >= 0:
			# a cenoura fica na faixa livre da fileira seguinte
			_spawn_item(CARROT_SCENE, coin_lane, s)
			place_carrot = false
		elif place_apple and coin_lane >= 0:
			# a maçã também fica numa faixa livre, numa fileira sem outro item
			_spawn_item(APPLE_SCENE, coin_lane, s)
			place_apple = false
		elif place_shield and coin_lane >= 0:
			# o escudo segue a mesma regra
			_spawn_item(SHIELD_SCENE, coin_lane, s)
			place_shield = false
		elif coin_lane >= 0 and generator.rng.randf() < COIN_LINE_CHANCE:
			_spawn_coin_line(coin_lane, s)


## A Paçoca está chegando: os carrinhos deste trecho começam a andar.
func start_carts() -> void:
	for item in _items.get_children():
		if item.is_in_group("obstacles"):
			item.start_cart()


## Tira os obstáculos a menos de `radius` metros de `point` (a Paçoca voltando
## do espaço não pode cair em cima de um).
func clear_obstacles(point: Vector3, radius: float) -> void:
	for item in _items.get_children():
		if item.is_in_group("obstacles") and item.global_position.distance_to(point) < radius:
			item.queue_free()


## Fileiras do trecho especial: caixotes boiando no canal ou colmeias
## penduradas sobre o vale, sempre com faixa livre e biscoitos nela.
func _build_special_items(generator: PatternGenerator, difficulty: float) -> void:
	var start := (BOAT_RAMP if ride() == &"boat" else ZIPLINE_PLATFORM) + SPECIAL_ROW_MARGIN
	var stop := length - start
	var s := start
	while s <= stop:
		var row := generator.make_special_row(difficulty)
		for lane in PatternGenerator.LANES:
			if row[lane] != PatternGenerator.Obstacle.NONE:
				_spawn_obstacle(row[lane], lane, s)
		var coin_lane := generator.free_lane(row)
		if coin_lane >= 0:
			_spawn_coin_line(coin_lane, s + SPECIAL_ROW_SPACING / 2.0)
		s += SPECIAL_ROW_SPACING


## Três portões lado a lado, um por faixa, cada um com uma opção.
func _build_gates() -> void:
	var row := Node3D.new()
	row.name = "Gates"
	_items.add_child(row)
	for lane in PatternGenerator.LANES:
		var gate := GATE_SCENE.instantiate()
		row.add_child(gate)
		gate.transform = _item_transform(GATE_DISTANCE, lane)
		gate.setup(challenge, lane)


func _spawn_obstacle(obstacle_kind: int, lane: int, s: float) -> Area3D:
	var obstacle := OBSTACLE_SCENE.instantiate()
	_items.add_child(obstacle)
	obstacle.transform = _item_transform(s, lane)
	obstacle.setup(obstacle_kind, lane, biome, ride())
	return obstacle


func _spawn_coin_line(lane: int, center_s: float) -> void:
	var start_s := center_s - COIN_SPACING * (COINS_PER_LINE - 1) / 2.0
	for i in COINS_PER_LINE:
		var coin := COIN_SCENE.instantiate()
		_items.add_child(coin)
		coin.transform = _item_transform(start_s + i * COIN_SPACING, lane)


func _spawn_item(scene: PackedScene, lane: int, s: float) -> void:
	var item := scene.instantiate()
	_items.add_child(item)
	item.transform = _item_transform(s, lane)


func _spawn_magnet(lane: int, s: float) -> void:
	var magnet := MAGNET_SCENE.instantiate()
	_items.add_child(magnet)
	magnet.transform = _item_transform(s, lane)


## Posição e orientação (locais) de um item na faixa, seguindo curva e inclinação.
func _item_transform(s: float, lane: int) -> Transform3D:
	return Transform3D(path_basis(s), path_point_local(s, PatternGenerator.lane_x(lane)))
