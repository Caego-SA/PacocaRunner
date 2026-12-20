extends Area3D
## Obstáculo da pista. Passivo: quem detecta a batida é a hitbox da Paçoca.
## O tipo vem de PatternGenerator.Obstacle e define tamanho, altura e cor.
## O buraco (PIT) é uma mancha de contorno orgânico no chão de uma faixa.

const MAT_BLOCK := preload("res://materials/toon_block.tres")
const MAT_LOW := preload("res://materials/toon_low.tres")
const MAT_HIGH := preload("res://materials/toon_high.tres")
const MAT_CART := preload("res://materials/toon_cart.tres")
## Material que usa as cores pintadas nos vértices (o buraco).
const MAT_VERTEX := preload("res://materials/toon_scenery.tres")

## Caixote de madeira: desviar.
const SIZE_BLOCK := Vector3(1.4, 1.6, 1.0)
## Cavalete listrado vermelho e branco: pular.
const SIZE_LOW := Vector3(2.0, 0.5, 0.5)
## Faixa azul (toldo): deslizar por baixo.
const SIZE_HIGH := Vector3(2.2, 1.2, 0.4)
const HIGH_BOTTOM := 0.8 ## altura do vão embaixo do obstáculo alto
## Carrinho de feira: anda na direção da Paçoca.
const SIZE_CART := Vector3(1.6, 1.4, 2.0)
const CART_SPEED := 5.0 ## m/s a mais que a pista

## Buraco no chão: pular. Contorno irregular, gerado para cada buraco.
const PIT_RADIUS := Vector2(1.02, 0.85) ## meia largura (X) e meio comprimento (Z)
const PIT_SIDES := 28
const PIT_WOBBLE := 0.16 ## quanto o contorno foge da elipse
const PIT_LIFT := 0.012 ## acima da rua, para não piscar com ela
const PIT_RIM := 1.22 ## borda de terra em volta, em proporção do raio
const PIT_HIT_SIZE := Vector3(1.4, 0.35, 1.0) ## colisão: só quem pisa no meio cai
const PIT_STONES := 5
const COLOR_PIT_DEEP := Color("#1A120E")
const COLOR_PIT_WALL_FAR := Color("#7A5434") ## parede do fundo, iluminada
const COLOR_PIT_WALL_NEAR := Color("#3A271C") ## parede de perto, na sombra
const COLOR_PIT_EDGE := Color("#2A1C15")
const COLOR_PIT_DIRT := Color("#9C7A58")
const COLOR_PIT_STONE := Color("#B9A58C")

## Encolhe a colisão na largura e profundidade para a batida parecer justa.
const HIT_FORGIVENESS := 0.85

var kind: int = PatternGenerator.Obstacle.BLOCK
var lane := 1

@onready var _mesh: MeshInstance3D = $Mesh
@onready var _shape: CollisionShape3D = $Shape


func setup(new_kind: int, new_lane: int) -> void:
	kind = new_kind
	lane = new_lane
	if kind == PatternGenerator.Obstacle.PIT:
		_setup_pit()
		return
	var size := SIZE_BLOCK
	var bottom := 0.0
	var material: Material = MAT_BLOCK
	match kind:
		PatternGenerator.Obstacle.LOW:
			size = SIZE_LOW
			material = MAT_LOW
		PatternGenerator.Obstacle.HIGH:
			size = SIZE_HIGH
			bottom = HIGH_BOTTOM
			material = MAT_HIGH
		PatternGenerator.Obstacle.CART:
			size = SIZE_CART
			material = MAT_CART

	var box := BoxMesh.new()
	box.size = size
	_mesh.mesh = box
	_mesh.material_override = material
	_mesh.position.y = bottom + size.y / 2.0

	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x * HIT_FORGIVENESS, size.y, size.z * HIT_FORGIVENESS)
	_shape.shape = shape
	_shape.position.y = bottom + size.y / 2.0

	set_physics_process(kind == PatternGenerator.Obstacle.CART)


func _physics_process(delta: float) -> void:
	if GameState.state == GameState.State.RUNNING:
		position.z += CART_SPEED * delta


func _setup_pit() -> void:
	_mesh.mesh = _build_pit_mesh()
	_mesh.material_override = MAT_VERTEX
	_mesh.position.y = PIT_LIFT
	var shape := BoxShape3D.new()
	shape.size = PIT_HIT_SIZE
	_shape.shape = shape
	_shape.position.y = PIT_HIT_SIZE.y / 2.0
	set_physics_process(false)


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
	var rings := [[0.0, 0.0], [0.45, 0.0], [0.78, 0.0], [0.97, 0.0], [1.0, 0.0], [PIT_RIM, 0.0]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in rings.size():
		var scale: float = rings[ring][0]
		for i in PIT_SIDES:
			var angle := TAU * i / PIT_SIDES
			var r: float = radius[i] * scale
			if ring == rings.size() - 1:
				r += rng.randf_range(-0.08, 0.12) # borda de terra irregular
			var point := Vector3(cos(angle) * PIT_RADIUS.x * r, 0.0, sin(angle) * PIT_RADIUS.y * r)
			st.set_color(_pit_color(ring, angle))
			st.set_normal(Vector3.UP)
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
	_add_pit_stones(st, radius, rng)
	return st.commit()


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
		_:
			return COLOR_PIT_DIRT


## Pedrinhas soltas na beirada (losangos baixos).
func _add_pit_stones(st: SurfaceTool, radius: Array[float], rng: RandomNumberGenerator) -> void:
	var base := PIT_SIDES * 6
	for k in PIT_STONES:
		var i := rng.randi_range(0, PIT_SIDES - 1)
		var angle := TAU * i / PIT_SIDES
		var r := radius[i] * rng.randf_range(1.05, 1.25)
		var center := Vector3(cos(angle) * PIT_RADIUS.x * r, 0.0, sin(angle) * PIT_RADIUS.y * r)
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
