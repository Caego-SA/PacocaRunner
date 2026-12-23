extends Area3D
## Escudo na pista: entra no estoque de escudos da loja (SaveManager) e aguenta
## uma batida. Quem detecta é a hitbox da Paçoca, que chama collect().
## O modelo é o mesmo da miniatura da loja (AccessoryKit.build_shield()).

## O escudo só tem desenho na frente: em vez de girar, balança virado para a câmera.
const SWING_ANGLE := deg_to_rad(35.0)
const SWING_SPEED := 2.2
const BOB_HEIGHT := 0.12
const BOB_SPEED := 3.0
const PIVOT_HEIGHT := 0.95
const MODEL_SCALE := 1.15

var _collected := false
var _time := 0.0

@onready var _pivot: Node3D = $Pivot


func _ready() -> void:
	var model := AccessoryKit.build_shield()
	model.scale = Vector3.ONE * MODEL_SCALE
	_pivot.add_child(model)


func _process(delta: float) -> void:
	_time += delta
	_pivot.rotation.y = sin(_time * SWING_SPEED) * SWING_ANGLE
	_pivot.position.y = PIVOT_HEIGHT + sin(_time * BOB_SPEED) * BOB_HEIGHT


func collect() -> void:
	if _collected:
		return
	_collected = true
	GameState.collect_shield()
	queue_free()
