extends Area3D
## Ímã de petiscos: power-up que puxa os biscoitos por GameState.magnet_duration()
## segundos. Quem detecta é a hitbox da Paçoca, que chama collect().
## A ferradura é montada por código (um tubo varrido em U).

const SPIN_SPEED := 2.0 ## radianos por segundo
const BOB_HEIGHT := 0.12 ## metros que ele sobe e desce flutuando
const BOB_SPEED := 3.0
const PIVOT_HEIGHT := 0.9 ## altura do centro do ímã acima da pista
const ARC_RADIUS := 0.22 ## raio da curva da ferradura (no centro do tubo)
const LEG_LENGTH := 0.2 ## pernas retas abaixo da curva
const TUBE_RADIUS := 0.075
const ARC_STEPS := 12
const LEG_STEPS := 2
const RING_SIDES := 10

static var _body_mesh: ArrayMesh

var _collected := false
var _time := 0.0

@onready var _pivot: Node3D = $Pivot
@onready var _body: MeshInstance3D = $Pivot/Body


func _ready() -> void:
	if _body_mesh == null:
		_body_mesh = _build_horseshoe()
	_body.mesh = _body_mesh


func _process(delta: float) -> void:
	_time += delta
	_pivot.rotate_y(SPIN_SPEED * delta)
	_pivot.position.y = PIVOT_HEIGHT + sin(_time * BOB_SPEED) * BOB_HEIGHT


func collect() -> void:
	if _collected:
		return
	_collected = true
	GameState.activate_magnet()
	queue_free()


## Tubo varrido ao longo de um U: perna esquerda, curva de cima e perna direita.
static func _build_horseshoe() -> ArrayMesh:
	var path := PackedVector3Array()
	for i in LEG_STEPS + 1:
		path.append(Vector3(-ARC_RADIUS, -LEG_LENGTH * (1.0 - float(i) / LEG_STEPS), 0.0))
	for i in range(1, ARC_STEPS):
		var angle := PI - PI * float(i) / ARC_STEPS
		path.append(Vector3(cos(angle), sin(angle), 0.0) * ARC_RADIUS)
	for i in LEG_STEPS + 1:
		path.append(Vector3(ARC_RADIUS, -LEG_LENGTH * float(i) / LEG_STEPS, 0.0))

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := path.size()
	for i in count:
		var prev := path[maxi(i - 1, 0)]
		var next := path[mini(i + 1, count - 1)]
		var tangent := (next - prev).normalized()
		var side := tangent.cross(Vector3.BACK).normalized()
		for j in RING_SIDES:
			var angle := TAU * float(j) / RING_SIDES
			var normal := side * cos(angle) + Vector3.BACK * sin(angle)
			st.set_normal(normal)
			st.add_vertex(path[i] + normal * TUBE_RADIUS)
	for i in count - 1:
		for j in RING_SIDES:
			var a := i * RING_SIDES + j
			var b := i * RING_SIDES + (j + 1) % RING_SIDES
			var c := a + RING_SIDES
			var d := b + RING_SIDES
			st.add_index(a)
			st.add_index(c)
			st.add_index(b)
			st.add_index(b)
			st.add_index(c)
			st.add_index(d)
	return st.commit()
