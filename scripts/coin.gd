extends Area3D
## Biscoito colecionável. Quem detecta é a hitbox da Paçoca, que chama collect().

const SPIN_SPEED := 3.0 ## radianos por segundo

var _collected := false

@onready var _pivot: Node3D = $Pivot


func _process(delta: float) -> void:
	_pivot.rotate_y(SPIN_SPEED * delta)


func collect() -> void:
	if _collected:
		return
	_collected = true
	GameState.add_coin()
	queue_free()
