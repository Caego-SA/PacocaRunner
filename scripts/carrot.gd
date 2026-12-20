extends Area3D
## Cenoura: power-up de supervelocidade por GameState.boost_duration() segundos.
## Enquanto dura, a Paçoca corre mais rápido e passa por cima de qualquer
## obstáculo. Quem detecta é a hitbox da Paçoca, que chama collect().
## A cenoura (corpo com risquinhos e tufo de folhas) sai do build_scenery.py.

const SPIN_SPEED := 2.4 ## radianos por segundo
const BOB_HEIGHT := 0.12
const BOB_SPEED := 3.0
const PIVOT_HEIGHT := 0.9
const TILT := deg_to_rad(25.0) ## a cenoura gira inclinada, mais simpática

var _collected := false
var _time := 0.0

@onready var _pivot: Node3D = $Pivot


func _ready() -> void:
	var model := MeshInstance3D.new()
	model.mesh = SceneryKit.mesh(SceneryKit.CARROT)
	model.material_override = SceneryKit.MATERIAL_PROP
	model.rotation.z = TILT
	_pivot.add_child(model)


func _process(delta: float) -> void:
	_time += delta
	_pivot.rotate_y(SPIN_SPEED * delta)
	_pivot.position.y = PIVOT_HEIGHT + sin(_time * BOB_SPEED) * BOB_HEIGHT


func collect() -> void:
	if _collected:
		return
	_collected = true
	GameState.activate_boost()
	queue_free()

