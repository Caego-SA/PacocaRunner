extends Area3D
## Biscoito colecionável. Quem detecta é a hitbox da Paçoca, que chama collect().
## Com o ímã ligado, o campo do ímã chama attract() e o biscoito voa até ela.

const SPIN_SPEED := 3.0 ## radianos por segundo
const ATTRACT_SPEED := 30.0 ## m/s no começo do voo (mais que a velocidade máxima da corrida)
const ATTRACT_ACCELERATION := 80.0 ## m/s² a mais durante o voo
const COLLECT_DISTANCE := 0.4 ## metros: perto assim, conta como pego

var _collected := false
var _target: Node3D
var _attract_speed := 0.0

@onready var _pivot: Node3D = $Pivot
@onready var _mesh: MeshInstance3D = $Pivot/Mesh


func _ready() -> void:
	# biscoito dourado com patinha em relevo, do build_scenery.py
	_mesh.mesh = SceneryKit.mesh(SceneryKit.COIN)
	_mesh.material_override = SceneryKit.MATERIAL_PROP


func _process(delta: float) -> void:
	_pivot.rotate_y(SPIN_SPEED * delta)
	if _target == null:
		return
	if not is_instance_valid(_target):
		_target = null
		return
	_attract_speed += ATTRACT_ACCELERATION * delta
	var to_target := _target.global_position - global_position
	var step := _attract_speed * delta
	if to_target.length() <= maxf(step, COLLECT_DISTANCE):
		collect()
		return
	global_position += to_target.normalized() * step


## Começa a voar até o alvo (a Paçoca).
func attract(target: Node3D) -> void:
	if _collected or _target != null:
		return
	_target = target
	_attract_speed = ATTRACT_SPEED


func collect() -> void:
	if _collected:
		return
	_collected = true
	GameState.add_coin()
	queue_free()
