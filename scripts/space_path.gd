class_name SpacePath
extends RefCounted
## Caminho da fase secreta no espaço: uma pista flutuante de LENGTH metros com
## curvas suaves inclinadas para dentro, subidas, descidas e trechos em que ela
## torce uma volta completa em torno do próprio eixo. Também sorteia os vãos e
## os obstáculos. Lógica pura, sem nós: testada em tests/run_tests.gd.
##
## Todo trecho começa e termina plano e reto (curva, subida e torção entram e
## saem devagar), então qualquer ordem emenda sem quina. Antes do começo e
## depois do fim, a pista segue reta.

enum Section { STRAIGHT, CURVE_LEFT, CURVE_RIGHT, CLIMB, DIVE, TWIST_LEFT, TWIST_RIGHT }
## METEOR: meteoros vindo de encontro a ela (trocar de faixa). LASER_LOW: pular.
## LASER_HIGH: deslizar. GAP: a pista inteira some (pular). GAP_LANES: faltam
## uma ou duas faixas (ir para a que sobrou). GATES: três portões com as respostas
## de uma conta de tabuada.
enum RowKind { METEOR, LASER_LOW, LASER_HIGH, GAP, GAP_LANES, GATES }

const LENGTH := 1000.0 ## metros da entrada até o portal de saída
const START_LENGTH := 50.0 ## reta livre na chegada
const END_LENGTH := 50.0 ## reta livre antes do portal de saída
const CURVE_LENGTH := 70.0
const SLOPE_LENGTH := 60.0
const TWIST_LENGTH := 120.0
const CURVE_ANGLE := PI / 4.0 ## quanto cada curva muda a direção
const CURVE_BANK := deg_to_rad(24.0) ## inclinação máxima para dentro da curva
const SLOPE_ANGLE := deg_to_rad(20.0) ## parte mais íngreme da subida ou descida
## O miolo da fase; a ordem é sorteada. Com as retas das pontas soma LENGTH.
const MIDDLE: Array[int] = [
	Section.CURVE_LEFT, Section.CLIMB, Section.CURVE_RIGHT, Section.TWIST_LEFT,
	Section.CURVE_LEFT, Section.DIVE, Section.CURVE_RIGHT, Section.CLIMB,
	Section.CURVE_LEFT, Section.TWIST_RIGHT, Section.CURVE_RIGHT, Section.DIVE,
]
const MAX_NET_TURN := 2 ## curvas a mais para um lado: a pista nunca se cruza
const MAX_NET_CLIMB := 1
const SHUFFLE_TRIES := 400
const SAMPLE_STEP := 1.0

const FIRST_ROW := 60.0 ## nada para desviar antes disso
const LAST_ROW_MARGIN := 45.0
const ROW_SPACING_START := 34.0 ## metros livres entre um desafio e outro, no começo
const ROW_SPACING_END := 25.0 ## e no fim
const GAP_LENGTH := 4.5 ## dá para pular até na velocidade inicial
const GAP_LANES_LENGTH := 12.0
## Passando a esta distância da borda de uma faixa que existe, ela ainda pisa.
const EDGE_GRACE := 0.35
## Desafios de tabuada: um depois de cada uma destas distâncias, fora das torções.
const GATE_DISTANCES: Array[float] = [230.0, 480.0, 730.0]
const GATE_APPROACH := 20.0 ## metros livres a mais antes dos portões, para pensar
## Cada rodada do sorteio usa todos estes, para sempre aparecer um de cada.
const ROW_BAG: Array[int] = [RowKind.METEOR, RowKind.METEOR, RowKind.GAP, RowKind.GAP_LANES, RowKind.LASER_LOW, RowKind.LASER_HIGH]


## Um desafio da pista: onde começa, quanto dura e que faixas ocupa (ou faltam).
class Row extends RefCounted:
	var kind: int = RowKind.METEOR
	var s := 0.0
	var length := 0.0
	var lanes: Array[bool] = [false, false, false]

	func is_gap() -> bool:
		return kind == RowKind.GAP or kind == RowKind.GAP_LANES


var rng := RandomNumberGenerator.new()
var sections: Array[int] = []
var rows: Array[Row] = []

var _starts: PackedFloat32Array = PackedFloat32Array() ## onde cada trecho começa
var _yaws: PackedFloat32Array = PackedFloat32Array() ## direção no começo de cada trecho
var _centers: PackedVector3Array = PackedVector3Array() ## meio da pista a cada SAMPLE_STEP


func _init(seed_value: int = 0) -> void:
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	_pick_sections()
	_sample_centers()
	_pick_rows()


static func section_length(section: int) -> float:
	match section:
		Section.CURVE_LEFT, Section.CURVE_RIGHT:
			return CURVE_LENGTH
		Section.CLIMB, Section.DIVE:
			return SLOPE_LENGTH
		Section.TWIST_LEFT, Section.TWIST_RIGHT:
			return TWIST_LENGTH
	return START_LENGTH


static func is_twist(section: int) -> bool:
	return section == Section.TWIST_LEFT or section == Section.TWIST_RIGHT


func section_at(s: float) -> int:
	return sections[_section_index(s)]


## Giros da pista na distância s: x = subida, y = direção, z = inclinação lateral.
func angles(s: float) -> Vector3:
	var index := _section_index(s)
	var section := sections[index]
	var t := clampf((s - _starts[index]) / section_length(section), 0.0, 1.0)
	var ease := smoothstep(0.0, 1.0, t)
	var result := Vector3(0.0, _yaws[index], 0.0)
	match section:
		Section.CURVE_LEFT, Section.CURVE_RIGHT:
			var turn := _turn_of(section)
			result.y -= turn * CURVE_ANGLE * ease
			# a inclinação acompanha o quanto a curva aperta (derivada do smoothstep)
			result.z = -turn * CURVE_BANK * 4.0 * t * (1.0 - t)
		Section.CLIMB, Section.DIVE:
			var up := 1.0 if section == Section.CLIMB else -1.0
			result.x = up * SLOPE_ANGLE * pow(sin(PI * t), 2.0)
		Section.TWIST_LEFT, Section.TWIST_RIGHT:
			var side := 1.0 if section == Section.TWIST_LEFT else -1.0
			result.z = side * TAU * ease
	return result


## Orientação da pista: -Z para a frente, X para a direita e Y saindo do piso.
func basis(s: float) -> Basis:
	var a := angles(s)
	return Basis(Vector3.UP, a.y) * Basis(Vector3.RIGHT, a.x) * Basis(Vector3.BACK, a.z)


## Meio da pista na distância s.
func center(s: float) -> Vector3:
	if s <= 0.0:
		return basis(0.0) * Vector3(0.0, 0.0, -s)
	var last := _centers.size() - 1
	if s >= last * SAMPLE_STEP:
		return _centers[last] + basis(LENGTH) * Vector3(0.0, 0.0, last * SAMPLE_STEP - s)
	var index := int(s / SAMPLE_STEP)
	return _centers[index].lerp(_centers[index + 1], s / SAMPLE_STEP - index)


## Posição e orientação na distância s, x metros à direita e y acima do piso.
func frame(s: float, x: float = 0.0, y: float = 0.0) -> Transform3D:
	var section_basis := basis(s)
	return Transform3D(section_basis, center(s) + section_basis * Vector3(x, y, 0.0))


## Falta um pedaço da pista nesta faixa, na distância s?
func is_lane_missing(s: float, lane: int) -> bool:
	for row in rows:
		if row.is_gap() and row.lanes[lane] and s > row.s and s < row.s + row.length:
			return true
	return false


## Não há piso embaixo de quem está na distância s e lateral x?
func is_missing(s: float, x: float) -> bool:
	for lane in PatternGenerator.LANES:
		if absf(x - PatternGenerator.lane_x(lane)) < PatternGenerator.LANE_WIDTH / 2.0 + EDGE_GRACE and not is_lane_missing(s, lane):
			return false
	return true


func _section_index(s: float) -> int:
	var index := sections.size() - 1
	while index > 0 and s < _starts[index]:
		index -= 1
	return index


static func _turn_of(section: int) -> int:
	if section == Section.CURVE_LEFT:
		return -1
	return 1 if section == Section.CURVE_RIGHT else 0


# --- Sorteio ---

func _pick_sections() -> void:
	var middle: Array[int] = MIDDLE.duplicate()
	for i in SHUFFLE_TRIES:
		_shuffle(middle)
		if _is_valid_order(middle):
			break
		if i == SHUFFLE_TRIES - 1:
			middle = MIDDLE.duplicate()
	sections = [Section.STRAIGHT]
	sections.append_array(middle)
	sections.append(Section.STRAIGHT)
	var s := 0.0
	var yaw := 0.0
	for section in sections:
		_starts.append(s)
		_yaws.append(yaw)
		s += section_length(section)
		yaw -= _turn_of(section) * CURVE_ANGLE


## Sem trechos iguais seguidos, sem torcer logo na chegada e sem virar ou subir
## demais para um lado só.
static func _is_valid_order(order: Array[int]) -> bool:
	var turn := 0
	var climb := 0
	for i in order.size():
		var section := order[i]
		if i == 0 and is_twist(section):
			return false
		if i > 0 and (order[i - 1] == section or (is_twist(order[i - 1]) and is_twist(section))):
			return false
		turn += _turn_of(section)
		if section == Section.CLIMB:
			climb += 1
		elif section == Section.DIVE:
			climb -= 1
		if absi(turn) > MAX_NET_TURN or absi(climb) > MAX_NET_CLIMB:
			return false
	return true


func _sample_centers() -> void:
	var point := Vector3.ZERO
	_centers.append(point)
	for i in int(LENGTH / SAMPLE_STEP):
		# a direção do meio do passo deixa a curva certinha
		point += basis((i + 0.5) * SAMPLE_STEP) * Vector3(0.0, 0.0, -SAMPLE_STEP)
		_centers.append(point)


func _pick_rows() -> void:
	var bag: Array[int] = []
	var s := FIRST_ROW
	var gates := 0
	while s < LENGTH - LAST_ROW_MARGIN:
		var row := Row.new()
		row.s = s
		var twisting := is_twist(section_at(s)) or is_twist(section_at(s + GAP_LANES_LENGTH))
		if gates < GATE_DISTANCES.size() and s >= GATE_DISTANCES[gates] and not twisting and not is_twist(section_at(s + GATE_APPROACH)):
			row.kind = RowKind.GATES
			row.s += GATE_APPROACH
			gates += 1
		elif twisting:
			# de cabeça para baixo já é desafio bastante: só um meteoro
			row.kind = RowKind.METEOR
		else:
			if bag.is_empty():
				bag = ROW_BAG.duplicate()
				_shuffle(bag)
			row.kind = bag.pop_back()
		match row.kind:
			RowKind.GATES:
				pass # um portão em cada faixa
			RowKind.GAP:
				row.length = GAP_LENGTH
				row.lanes.fill(true)
			RowKind.LASER_LOW, RowKind.LASER_HIGH:
				row.lanes.fill(true)
			_:
				if row.kind == RowKind.GAP_LANES:
					row.length = GAP_LANES_LENGTH
				# sempre sobra pelo menos uma faixa livre
				var count := 1 if twisting or rng.randf() < 0.5 else 2
				var lanes: Array[int] = [0, 1, 2]
				_shuffle(lanes)
				for i in count:
					row.lanes[lanes[i]] = true
		rows.append(row)
		s = row.s + row.length + lerpf(ROW_SPACING_START, ROW_SPACING_END, s / LENGTH)


func _shuffle(values: Array[int]) -> void:
	for i in range(values.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := values[i]
		values[i] = values[j]
		values[j] = tmp
