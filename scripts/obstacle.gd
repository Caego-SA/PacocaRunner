extends Area3D
## Obstáculo da pista. Passivo: quem detecta a batida é a hitbox da Paçoca.
## O tipo vem de PatternGenerator.Obstacle e define tamanho, altura e modelo
## (caixote, cavalete, faixa azul e carrinho de feira saem do build_scenery.py).
## O buraco (PIT) é uma mancha de contorno orgânico no chão de uma faixa.

const MAT_CART := preload("res://materials/toon_cart.tres")
## Material que usa as cores pintadas nos vértices (o buraco).
const MAT_VERTEX := preload("res://materials/toon_scenery.tres")
const MAT_STRIPE := preload("res://materials/toon_stripe.tres")

## Caixote de madeira (pedra grande, na floresta): desviar.
const SIZE_BLOCK := Vector3(1.4, 1.6, 1.0)
## Cavalete listrado vermelho e branco: pular.
const SIZE_LOW := Vector3(2.0, 0.5, 0.5)
## Faixa azul (toldo): deslizar por baixo.
const SIZE_HIGH := Vector3(2.2, 1.2, 0.4)
const HIGH_BOTTOM := 0.8 ## altura do vão embaixo do obstáculo alto
## Carrinho de feira: anda na direção da Paçoca.
const SIZE_CART := Vector3(1.6, 1.4, 2.0)
const CART_SPEED := 5.0 ## m/s a mais que a pista
const CART_TRAVEL := 6.0 ## metros que ele anda, para nunca sair do trecho dele

## Buraco no chão: pular. Contorno irregular, gerado para cada buraco.
const PIT_RADIUS := Vector2(1.02, 0.85) ## meia largura (X) e meio comprimento (Z)
const PIT_SIDES := 28
const PIT_WOBBLE := 0.16 ## quanto o contorno foge da elipse
const PIT_LIFT := 0.012 ## acima da rua, para não piscar com ela
const PIT_BERM := 1.12 ## topo do montinho de terra em volta, em proporção do raio
const PIT_RIM := 1.4 ## fim da terra em volta, em proporção do raio
## Altura do montinho de terra: mais alto atrás, para o buraco aparecer de longe.
const PIT_BERM_NEAR := 0.1
const PIT_BERM_FAR := 0.3
## Cone de obra atrás do buraco: avisa de longe que ali tem que pular.
const CONE_HEIGHT := 0.7
const CONE_RADIUS := 0.22
const CONE_BAND_HEIGHT := 0.1
const CONE_OFFSET := 0.45 ## para o lado, no máximo
const CONE_BEHIND := 1.5 ## atrás do buraco, em proporção do meio comprimento
const COLOR_PIT_BERM := Color("#B8946C")
const PIT_HIT_SIZE := Vector3(1.4, 0.35, 1.0) ## colisão: só quem pisa no meio cai
const PIT_STONES := 5
const COLOR_PIT_DEEP := Color("#1A120E")
const COLOR_PIT_WALL_FAR := Color("#7A5434") ## parede do fundo, iluminada
const COLOR_PIT_WALL_NEAR := Color("#3A271C") ## parede de perto, na sombra
const COLOR_PIT_EDGE := Color("#2A1C15")
const COLOR_PIT_DIRT := Color("#9C7A58")
const COLOR_PIT_STONE := Color("#B9A58C")

## Quando a Paçoca passa com a cenoura, o obstáculo voa para o lado e para cima.
const SMASH_DISTANCE := Vector3(4.0, 3.5, 6.0)
const SMASH_TIME := 0.6
const SMASH_PITCH_VARIATION := 0.15

## Trecho especial: o caixote boia no canal (afundado um pouco na água) e,
## na tirolesa, vira uma colmeia pendurada num galho por uma corda.
const FLOAT_SINK := 0.45
const BEEHIVE_BOTTOM := 0.25
const BEEHIVE_SIZE := Vector3(1.0, 1.2, 0.9)
const BEEHIVE_ROPE_TOP := 8.0 ## a corda sobe até sumir de vista (o galho fica lá em cima)
const COLOR_HIVE := Color("#F2B33D")
const COLOR_HIVE_DARK := Color("#C98A22")
const COLOR_ROPE := Color("#8A6A45")

## Espiral do portal, no lugar do adesivo de reciclagem da caçamba (discreta).
const PORTAL_SIZE := 0.58
const PORTAL_POSITION := Vector3(0.0, 0.85, 0.56)
const PORTAL_ENERGY := 0.3

## Encolhe a colisão na largura e profundidade para a batida parecer justa.
const HIT_FORGIVENESS := 0.85

var kind: int = PatternGenerator.Obstacle.BLOCK
var lane := 1
## Caçamba com a espiral: acertar nela leva para a fase secreta no espaço.
var is_portal := false
var _smashed := false
var _cart_travel_left := CART_TRAVEL

@onready var _mesh: MeshInstance3D = $Mesh
@onready var _shape: CollisionShape3D = $Shape


func setup(new_kind: int, new_lane: int, biome: int = PatternGenerator.Biome.TOWN, ride: StringName = &"") -> void:
	kind = new_kind
	lane = new_lane
	if ride == &"zipline":
		_setup_beehive()
		return
	if kind == PatternGenerator.Obstacle.PIT:
		_setup_pit()
		return
	if kind == PatternGenerator.Obstacle.BLOCK and biome == PatternGenerator.Biome.FOREST:
		_setup_boulder()
		return
	var size := SIZE_BLOCK
	var bottom := 0.0
	var model := SceneryKit.DUMPSTER if biome == PatternGenerator.Biome.CITY else SceneryKit.CRATE
	match kind:
		PatternGenerator.Obstacle.LOW:
			size = SIZE_LOW
			model = SceneryKit.BARRIER
		PatternGenerator.Obstacle.HIGH:
			size = SIZE_HIGH
			bottom = HIGH_BOTTOM
			model = SceneryKit.AWNING
		PatternGenerator.Obstacle.CART:
			size = SIZE_CART
			model = SceneryKit.FRUIT_CART

	# modelo do build_scenery.py, com a base no chão (a faixa azul já vem com os postes)
	_mesh.mesh = SceneryKit.mesh(model)
	_mesh.position.y = 0.0

	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x * HIT_FORGIVENESS, size.y, size.z * HIT_FORGIVENESS)
	_shape.shape = shape
	_shape.position.y = bottom + size.y / 2.0

	set_physics_process(false) # o carrinho só anda depois de start_cart()
	if ride == &"boat":
		_mesh.position.y -= FLOAT_SINK


## Esta caçamba esconde o portal da fase secreta.
func add_portal() -> void:
	is_portal = true
	var portal := SpaceTrack.make_portal(PORTAL_SIZE, PORTAL_ENERGY)
	portal.position = PORTAL_POSITION
	_mesh.add_child(portal)


## A Paçoca passou com a cenoura: o obstáculo sai voando girando e some.
## O buraco só fica para trás.
func smash() -> void:
	if _smashed:
		return
	_smashed = true
	set_deferred("monitorable", false)
	set_physics_process(false)
	if kind == PatternGenerator.Obstacle.PIT:
		return
	AudioManager.play(&"smash", SMASH_PITCH_VARIATION)
	var side := 1.0 if lane >= 1 else -1.0
	if lane == 1:
		side = 1.0 if randf() < 0.5 else -1.0
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "position", position + basis * Vector3(side * SMASH_DISTANCE.x, SMASH_DISTANCE.y, -SMASH_DISTANCE.z), SMASH_TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(_mesh, "rotation", Vector3(randf_range(-PI, PI), randf_range(-PI, PI), side * TAU), SMASH_TIME)
	tween.tween_property(self, "scale", Vector3.ONE * 0.2, SMASH_TIME).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(queue_free)


func _physics_process(delta: float) -> void:
	if GameState.state != GameState.State.RUNNING:
		return
	var step := minf(CART_SPEED * delta, _cart_travel_left)
	position.z += step
	_cart_travel_left -= step
	if _cart_travel_left <= 0.0:
		set_physics_process(false)


## A Paçoca está chegando: o carrinho começa a vir na direção dela.
func start_cart() -> void:
	if kind == PatternGenerator.Obstacle.CART and not _smashed:
		set_physics_process(true)


## Colmeia pendurada sobre o vale da tirolesa: desviar trocando de faixa.
func _setup_beehive() -> void:
	_mesh.mesh = null
	var center := BEEHIVE_BOTTOM + BEEHIVE_SIZE.y / 2.0
	# três gomos empilhados, do mais largo embaixo ao mais estreito em cima
	var rings := [[0.5, -0.32, COLOR_HIVE], [0.44, 0.02, COLOR_HIVE_DARK], [0.32, 0.32, COLOR_HIVE]]
	for ring in rings:
		var radius: float = ring[0]
		AccessoryKit.add_mesh(_mesh, AccessoryKit.sphere(radius), ring[2], Vector3(0.0, center + ring[1], 0.0), Vector3.ZERO, Vector3(1.0, 0.75, 1.0))
	AccessoryKit.add_mesh(_mesh, AccessoryKit.sphere(0.12), Color("#3A2A1A"), Vector3(0.0, center - 0.2, -0.42), Vector3.ZERO, Vector3(1.0, 1.0, 0.4))
	var rope_bottom := center + 0.5
	AccessoryKit.add_mesh(_mesh, AccessoryKit.cylinder(0.025, 0.025, BEEHIVE_ROPE_TOP - rope_bottom, 6), COLOR_ROPE, Vector3(0.0, (rope_bottom + BEEHIVE_ROPE_TOP) / 2.0, 0.0))
	var shape := BoxShape3D.new()
	shape.size = Vector3(BEEHIVE_SIZE.x * HIT_FORGIVENESS, BEEHIVE_SIZE.y, BEEHIVE_SIZE.z * HIT_FORGIVENESS)
	_shape.shape = shape
	_shape.position.y = center
	set_physics_process(false)


## Na floresta, o caixote vira uma pedra grande (mesma colisão).
func _setup_boulder() -> void:
	_mesh.mesh = SceneryKit.mesh(SceneryKit.BOULDER)
	_mesh.rotation.y = randf() * TAU
	var shape := BoxShape3D.new()
	shape.size = Vector3(SIZE_BLOCK.x * HIT_FORGIVENESS, SIZE_BLOCK.y, SIZE_BLOCK.z * HIT_FORGIVENESS)
	_shape.shape = shape
	_shape.position.y = SIZE_BLOCK.y / 2.0
	set_physics_process(false)


func _setup_pit() -> void:
	_mesh.mesh = _build_pit_mesh()
	_mesh.material_override = MAT_VERTEX
	_mesh.position.y = PIT_LIFT
	var shape := BoxShape3D.new()
	shape.size = PIT_HIT_SIZE
	_shape.shape = shape
	_shape.position.y = PIT_HIT_SIZE.y / 2.0
	_add_cone()
	set_physics_process(false)


## Cone laranja e branco atrás do buraco, visível de longe.
func _add_cone() -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = CONE_RADIUS * 0.15
	cone.bottom_radius = CONE_RADIUS
	cone.height = CONE_HEIGHT
	cone.radial_segments = 12
	var body := MeshInstance3D.new()
	body.mesh = cone
	body.material_override = MAT_CART
	body.position = Vector3(randf_range(-CONE_OFFSET, CONE_OFFSET), CONE_HEIGHT / 2.0, -PIT_RADIUS.y * CONE_BEHIND)
	add_child(body)
	var band := CylinderMesh.new()
	band.top_radius = CONE_RADIUS * 0.5
	band.bottom_radius = CONE_RADIUS * 0.62
	band.height = CONE_BAND_HEIGHT
	band.radial_segments = 12
	var stripe := MeshInstance3D.new()
	stripe.mesh = band
	stripe.material_override = MAT_STRIPE
	stripe.position = Vector3(0.0, 0.03, 0.0)
	body.add_child(stripe)


## Buraco de contorno orgânico: anéis do fundo escuro até a borda de terra.
## A profundidade é pintada: a parede do fundo (à frente) clara, a de perto escura.
func _build_pit_mesh() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var phases: Array[float] = []
	for i in 3:
		phases.append(rng.randf() * TAU)
	# raio do contorno em cada ângulo (1 = elipse base)
	var radius: Array[float] = []
	for i in PIT_SIDES:
		var angle := TAU * i / PIT_SIDES
		var wobble := 0.6 * sin(2.0 * angle + phases[0]) + 0.3 * sin(3.0 * angle + phases[1]) + 0.2 * sin(5.0 * angle + phases[2])
		radius.append(1.0 + PIT_WOBBLE * wobble + rng.randf_range(-0.03, 0.03))
	# anéis: (proporção do raio, altura)
	var rings := [[0.0, 0.0], [0.45, 0.0], [0.78, 0.0], [0.97, 0.0], [1.0, 0.0], [PIT_BERM, 1.0], [PIT_RIM, 0.0]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in rings.size():
		var scale: float = rings[ring][0]
		for i in PIT_SIDES:
			var angle := TAU * i / PIT_SIDES
			var r: float = radius[i] * scale
			if ring == rings.size() - 1:
				r += rng.randf_range(-0.08, 0.12) # borda de terra irregular
			var height: float = rings[ring][1] * _berm_height(angle)
			var point := Vector3(cos(angle) * PIT_RADIUS.x * r, height, sin(angle) * PIT_RADIUS.y * r)
			st.set_color(_pit_color(ring, angle))
			st.add_vertex(point)
	for ring in rings.size() - 1:
		for i in PIT_SIDES:
			var a := ring * PIT_SIDES + i
			var b := ring * PIT_SIDES + (i + 1) % PIT_SIDES
			var c := a + PIT_SIDES
			var d := b + PIT_SIDES
			st.add_index(a)
			st.add_index(c)
			st.add_index(b)
			st.add_index(b)
			st.add_index(c)
			st.add_index(d)
	st.generate_normals()
	_add_pit_stones(st, radius, rng, rings.size() * PIT_SIDES)
	return st.commit()


## Altura do montinho de terra no ângulo dado (atrás é mais alto).
func _berm_height(angle: float) -> float:
	return lerpf(PIT_BERM_NEAR, PIT_BERM_FAR, clampf(-sin(angle) * 0.5 + 0.5, 0.0, 1.0))


## Cor de cada anel. Ângulo com seno negativo = lado de -Z, à frente da Paçoca.
func _pit_color(ring: int, angle: float) -> Color:
	var far := clampf(-sin(angle) * 0.5 + 0.5, 0.0, 1.0)
	match ring:
		0, 1:
			return COLOR_PIT_DEEP
		2:
			return COLOR_PIT_DEEP.lerp(COLOR_PIT_WALL_NEAR.lerp(COLOR_PIT_WALL_FAR, far), 0.7)
		3:
			return COLOR_PIT_WALL_NEAR.lerp(COLOR_PIT_WALL_FAR, far)
		4:
			return COLOR_PIT_EDGE
		5:
			return COLOR_PIT_BERM
		_:
			return COLOR_PIT_DIRT


## Pedrinhas soltas na beirada (losangos baixos).
func _add_pit_stones(st: SurfaceTool, radius: Array[float], rng: RandomNumberGenerator, first_vertex: int) -> void:
	var base := first_vertex
	for k in PIT_STONES:
		var i := rng.randi_range(0, PIT_SIDES - 1)
		var angle := TAU * i / PIT_SIDES
		var r := radius[i] * rng.randf_range(1.05, 1.25)
		var center := Vector3(cos(angle) * PIT_RADIUS.x * r, _berm_height(angle) * 0.8, sin(angle) * PIT_RADIUS.y * r)
		var size := rng.randf_range(0.06, 0.11)
		var top := center + Vector3(0.0, size * 0.6, 0.0)
		var corners: Array[Vector3] = []
		for j in 4:
			var a := TAU * j / 4.0 + rng.randf() * 0.6
			corners.append(center + Vector3(cos(a), 0.0, sin(a)) * size)
		for j in 4:
			var p0 := corners[j]
			var p1 := corners[(j + 1) % 4]
			var normal := (p1 - p0).cross(top - p0).normalized()
			for p in [p0, p1, top]:
				st.set_color(COLOR_PIT_STONE)
				st.set_normal(normal)
				st.add_vertex(p)
			st.add_index(base)
			st.add_index(base + 1)
			st.add_index(base + 2)
			base += 3
