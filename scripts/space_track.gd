class_name SpaceTrack
extends Node3D
## Pista flutuante da fase secreta: segue um SpacePath e monta os pedaços
## (piso neon, meteoros, lasers, portões de tabuada, biscoitos, arcos) à frente da Paçoca,
## apagando os que ficaram para trás. Quem entra e sai dela é a Game.tscn.

const OBSTACLE_SCENE := preload("res://scenes/SpaceObstacle.tscn")
const GATE_SCENE := preload("res://scenes/Gate.tscn")
const COIN_SCENE := preload("res://scenes/Coin.tscn")
const MAT_TRACK := preload("res://materials/neon_track.tres")
const ROCK_SHADER := preload("res://shaders/space_rock.gdshader")
const PORTAL_SHADER := preload("res://shaders/portal.gdshader")

const CHUNK_LENGTH := 20.0
const FIRST_CHUNK := -1 ## um pedaço atrás da chegada, para a câmera
const LOOKAHEAD := 260.0
const KEEP_BEHIND := 30.0
const TAIL := 80.0 ## a pista segue um pouco depois do portal de saída
const STEP := 1.0 ## metros entre os cortes da malha
const THICKNESS := 0.22
const RAIL_WIDTH := 0.22
const RAIL_HEIGHT := 0.16
const WARNING_LENGTH := 0.6 ## faixa acesa na beira de cada vão
## Tipo de face, lido pelo neon_track.gdshader (UV2.x).
const FACE_TOP := 0.0
const FACE_BOTTOM := 1.0
const FACE_SIDE := 2.0

## A conta aparece quando faltam estes segundos até os portões.
const QUESTION_TIME := 6.0

const COINS_PER_LINE := 5
const COIN_SPACING := 1.8
const COIN_CHANCE := 0.75
const RING_SPACING := 20.0 ## arcos de neon em volta da pista que torce
const RING_RADIUS := 7.0
const RING_TUBE := 0.12
const PORTAL_SIZE := 9.0
const ROCKS_PER_CHUNK := 3 ## pedras soltas em volta, só enfeite
const ROCK_DISTANCE := Vector2(13.0, 30.0)
const ROCK_SIZE := Vector2(0.8, 2.6)
const NEON: Array[Color] = [Color("#22E6FF"), Color("#FF3DCB"), Color("#9DFF3D"), Color("#FFB52E")]

var path := SpacePath.new()

static var _rock_materials: Dictionary = {}

var _chunks: Dictionary = {} ## número do pedaço -> Node3D
var _next_chunk := FIRST_CHUNK
var _questions: Dictionary = {} ## SpacePath.Row dos portões -> TimesTable.Question
var _unasked: Array[SpacePath.Row] = [] ## portões cuja conta ainda não apareceu


func _ready() -> void:
	var table := TimesTable.new(path.rng)
	for row in path.rows:
		if row.kind == SpacePath.RowKind.GATES:
			_questions[row] = table.pick(_unasked.size())
			_unasked.append(row)
	_build_exit_portal()
	_update_chunks()


func _physics_process(_delta: float) -> void:
	_update_chunks()
	_ask_next_question()


## Mostra a conta dos próximos portões, uma de cada vez.
func _ask_next_question() -> void:
	if _unasked.is_empty() or GameState.challenge != null or GameState.state != GameState.State.RUNNING or not GameState.in_space:
		return
	var row := _unasked[0]
	if row.s - GameState.space_distance < GameState.move_speed() * QUESTION_TIME:
		_unasked.pop_front()
		GameState.show_challenge(_questions[row])


## Material aceso, sem luz nem sombra: arcos, lasers e bordas.
static func neon_material(color: Color, energy: float = 1.6) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(color.r * energy, color.g * energy, color.b * energy)
	return material


## Rocha das pedras soltas ou, com `hot`, dos meteoros em brasa.
static func rock_material(hot: bool) -> ShaderMaterial:
	if not _rock_materials.has(hot):
		var material := ShaderMaterial.new()
		material.shader = ROCK_SHADER
		if hot:
			material.set_shader_parameter("heat", 1.0)
			material.set_shader_parameter("light_color", Color("#C9543F"))
			material.set_shader_parameter("dark_color", Color("#5A1F3D"))
			material.set_shader_parameter("rim_color", Color("#FF8A3D"))
		_rock_materials[hot] = material
	return _rock_materials[hot]


func _update_chunks() -> void:
	var s := GameState.space_distance
	while _next_chunk * CHUNK_LENGTH < minf(s + LOOKAHEAD, SpacePath.LENGTH + TAIL):
		_chunks[_next_chunk] = _build_chunk(_next_chunk * CHUNK_LENGTH)
		_next_chunk += 1
	for index: int in _chunks.keys():
		if (index + 1) * CHUNK_LENGTH < s - KEEP_BEHIND:
			_chunks[index].queue_free()
			_chunks.erase(index)


func _build_chunk(s0: float) -> Node3D:
	var chunk := Node3D.new()
	add_child(chunk)
	var s1 := s0 + CHUNK_LENGTH
	var deck := MeshInstance3D.new()
	deck.mesh = _build_deck(s0, s1)
	deck.material_override = MAT_TRACK
	deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chunk.add_child(deck)
	for i in path.rows.size():
		var row := path.rows[i]
		if row.s >= s0 and row.s < s1:
			var next_s := path.rows[i + 1].s if i + 1 < path.rows.size() else SpacePath.LENGTH
			_build_row(chunk, row, next_s)
	_build_rings(chunk, s0, s1)
	_build_rocks(chunk, s0)
	return chunk


# --- Piso ---

## Piso, laterais e trilhos entre s0 e s1, com as faixas que faltam em aberto.
func _build_deck(s0: float, s1: float) -> ArrayMesh:
	var cuts := _cuts(s0, s1)
	var frames: Array[Transform3D] = []
	for s in cuts:
		frames.append(path.frame(s))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := PatternGenerator.LANE_WIDTH / 2.0
	for i in cuts.size() - 1:
		var a := frames[i]
		var b := frames[i + 1]
		var from := cuts[i]
		var to := cuts[i + 1]
		var middle := (from + to) / 2.0
		var present: Array[bool] = []
		for lane in PatternGenerator.LANES:
			present.append(not path.is_lane_missing(middle, lane))
		for lane in PatternGenerator.LANES:
			if not present[lane]:
				continue
			var x0 := PatternGenerator.lane_x(lane) - half
			var x1 := x0 + PatternGenerator.LANE_WIDTH
			var warning := 1.0 if path.is_lane_missing(middle - WARNING_LENGTH, lane) or path.is_lane_missing(middle + WARNING_LENGTH, lane) else 0.0
			_strip(st, a, b, from, to, Vector2(x0, 0.0), Vector2(x1, 0.0), FACE_TOP, warning)
			_strip(st, a, b, from, to, Vector2(x0, -THICKNESS), Vector2(x1, -THICKNESS), FACE_BOTTOM, 0.0)
			# laterais viradas para uma faixa que falta
			if lane > 0 and not present[lane - 1]:
				_strip(st, a, b, from, to, Vector2(x0, 0.0), Vector2(x0, -THICKNESS), FACE_SIDE, 1.0)
			if lane < PatternGenerator.LANES - 1 and not present[lane + 1]:
				_strip(st, a, b, from, to, Vector2(x1, 0.0), Vector2(x1, -THICKNESS), FACE_SIDE, 1.0)
			# topos nas pontas de cada vão
			if path.is_lane_missing(from - 0.01, lane):
				_cap(st, a, from, x0, x1)
			if path.is_lane_missing(to + 0.01, lane):
				_cap(st, b, to, x0, x1)
		if present.has(true):
			for side: float in [-1.0, 1.0]:
				var inner := side * TrackSegment.ROAD_WIDTH / 2.0
				var outer := inner + side * RAIL_WIDTH
				var corners := [Vector2(inner, RAIL_HEIGHT), Vector2(outer, RAIL_HEIGHT), Vector2(outer, -THICKNESS), Vector2(inner, -THICKNESS)]
				for k in 4:
					_strip(st, a, b, from, to, corners[k], corners[(k + 1) % 4], FACE_SIDE, 0.0)
	return st.commit()


## Onde cortar a malha: a cada STEP metros e nas beiras dos vãos.
func _cuts(s0: float, s1: float) -> Array[float]:
	var cuts: Array[float] = []
	for i in int((s1 - s0) / STEP) + 1:
		cuts.append(s0 + i * STEP)
	for row in path.rows:
		if not row.is_gap():
			continue
		for s: float in [row.s - WARNING_LENGTH, row.s, row.s + row.length, row.s + row.length + WARNING_LENGTH]:
			if s > s0 and s < s1 and not cuts.has(s):
				cuts.append(s)
	cuts.sort()
	return cuts


## Tira entre dois cortes, de um ponto a outro da seção (x à direita, y para cima).
func _strip(st: SurfaceTool, a: Transform3D, b: Transform3D, from: float, to: float, p: Vector2, q: Vector2, face: float, warning: float) -> void:
	var left := Vector3(p.x, p.y, 0.0)
	var right := Vector3(q.x, q.y, 0.0)
	_quad(st, [a * left, a * right, b * right, b * left],
		[Vector2(p.x, from), Vector2(q.x, from), Vector2(q.x, to), Vector2(p.x, to)], Vector2(face, warning))


func _cap(st: SurfaceTool, at: Transform3D, s: float, x0: float, x1: float) -> void:
	_quad(st, [at * Vector3(x0, 0.0, 0.0), at * Vector3(x1, 0.0, 0.0), at * Vector3(x1, -THICKNESS, 0.0), at * Vector3(x0, -THICKNESS, 0.0)],
		[Vector2(x0, s), Vector2(x1, s), Vector2(x1, s), Vector2(x0, s)], Vector2(FACE_SIDE, 1.0))


## O shader do piso desenha os dois lados, então a ordem dos cantos não importa.
func _quad(st: SurfaceTool, points: Array[Vector3], uvs: Array[Vector2], data: Vector2) -> void:
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.set_uv(uvs[i])
		st.set_uv2(data)
		st.add_vertex(points[i])


# --- Obstáculos e biscoitos ---

func _build_row(chunk: Node3D, row: SpacePath.Row, next_s: float) -> void:
	var kind: int = PatternGenerator.Obstacle.BLOCK
	match row.kind:
		SpacePath.RowKind.LASER_LOW:
			kind = PatternGenerator.Obstacle.LOW
		SpacePath.RowKind.LASER_HIGH:
			kind = PatternGenerator.Obstacle.HIGH
	if row.kind == SpacePath.RowKind.GATES:
		_build_gates(chunk, row)
	elif not row.is_gap():
		for lane in PatternGenerator.LANES:
			if row.lanes[lane]:
				var obstacle := OBSTACLE_SCENE.instantiate()
				chunk.add_child(obstacle)
				obstacle.setup(kind, lane, path, row.s)
	# biscoitos na faixa que sobrou do vão, ou no respiro até o próximo desafio
	if row.kind == SpacePath.RowKind.GAP_LANES:
		_build_coins(chunk, row.lanes.find(false), row.s + row.length / 2.0)
	elif path.rng.randf() < COIN_CHANCE:
		var lane := path.rng.randi_range(0, PatternGenerator.LANES - 1)
		_build_coins(chunk, lane, (row.s + row.length + next_s) / 2.0)


## Três portões de neon, um por faixa, cada um com uma resposta.
func _build_gates(chunk: Node3D, row: SpacePath.Row) -> void:
	var group := Node3D.new()
	chunk.add_child(group)
	for lane in PatternGenerator.LANES:
		var gate := GATE_SCENE.instantiate()
		group.add_child(gate)
		gate.transform = path.frame(row.s, PatternGenerator.lane_x(lane))
		gate.setup(_questions[row], lane, true)


func _build_coins(chunk: Node3D, lane: int, middle: float) -> void:
	for i in COINS_PER_LINE:
		var coin := COIN_SCENE.instantiate()
		chunk.add_child(coin)
		coin.transform = path.frame(middle + (i - (COINS_PER_LINE - 1) / 2.0) * COIN_SPACING, PatternGenerator.lane_x(lane))


# --- Enfeites ---

## Arcos de neon em volta da pista onde ela torce: ajudam a sentir o giro.
func _build_rings(chunk: Node3D, s0: float, s1: float) -> void:
	var s := s0
	while s < s1:
		if SpacePath.is_twist(path.section_at(s)):
			_add_ring(chunk, s, RING_RADIUS, NEON[posmod(int(s / RING_SPACING), NEON.size())])
		s += RING_SPACING


func _add_ring(parent: Node3D, s: float, radius: float, color: Color) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = radius - RING_TUBE
	torus.outer_radius = radius + RING_TUBE
	torus.rings = 40
	torus.ring_segments = 6
	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.material_override = neon_material(color)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# o anel nasce deitado: em pé, atravessado na pista
	ring.transform = path.frame(s) * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO)
	parent.add_child(ring)


## Pedras flutuando longe da pista, para dar velocidade e profundidade.
func _build_rocks(chunk: Node3D, s0: float) -> void:
	for i in ROCKS_PER_CHUNK:
		var angle := path.rng.randf() * TAU
		var distance := path.rng.randf_range(ROCK_DISTANCE.x, ROCK_DISTANCE.y)
		var spot := path.frame(s0 + path.rng.randf() * CHUNK_LENGTH, cos(angle) * distance, sin(angle) * distance)
		var turn := Basis.from_euler(Vector3(path.rng.randf(), path.rng.randf(), path.rng.randf()) * TAU)
		var rock := MeshInstance3D.new()
		rock.mesh = SceneryKit.mesh(SceneryKit.BOULDER)
		rock.material_override = rock_material(false)
		rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rock.transform = Transform3D(turn.scaled(Vector3.ONE * path.rng.randf_range(ROCK_SIZE.x, ROCK_SIZE.y)), spot.origin)
		chunk.add_child(rock)


## Portal de saída: a espiral da caçamba, agora gigante, no fim da pista.
func _build_exit_portal() -> void:
	var portal := make_portal(PORTAL_SIZE, 1.5)
	portal.transform = path.frame(SpacePath.LENGTH, 0.0, PORTAL_SIZE * 0.32)
	add_child(portal)


## Espiral do portal num quadrado de `size` metros, de frente para +Z.
static func make_portal(size: float, energy: float) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var material := ShaderMaterial.new()
	material.shader = PORTAL_SHADER
	material.set_shader_parameter("energy", energy)
	var portal := MeshInstance3D.new()
	portal.mesh = quad
	portal.material_override = material
	portal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return portal
