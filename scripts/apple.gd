extends Area3D
## Maçã: guarda um super giro (GameState.add_spin_charge). Quando o jogador
## quiser, um toque gasta o giro e a Paçoca dá uma cambalhota rápida para
## frente que destrói o obstáculo à frente. Quem detecta é a hitbox da Paçoca, que chama collect().
## A maçã é montada por código (fruta, cabinho e folha), como o ímã.

const SPIN_SPEED := 2.4 ## radianos por segundo
const BOB_HEIGHT := 0.12
const BOB_SPEED := 3.0
const PIVOT_HEIGHT := 0.9
const TILT := deg_to_rad(12.0)
const FRUIT_RADIUS := 0.3
const FRUIT_SQUASH := Vector3(1.0, 0.88, 1.0) ## maçã um pouco achatada
const DIMPLE_RADIUS := 0.1 ## covinha escura em volta do cabinho
const STEM_HEIGHT := 0.16
const STEM_RADIUS := 0.025
const LEAF_SIZE := Vector3(0.16, 0.03, 0.08)
const COLOR_FRUIT := Color("#E5483B")
const COLOR_DIMPLE := Color("#B8322B")
const COLOR_SHINE := Color("#FF8A70")
const COLOR_STEM := Color("#6B4A2E")
const COLOR_LEAF := Color("#4FA83A")

var _collected := false
var _time := 0.0

@onready var _pivot: Node3D = $Pivot


func _ready() -> void:
	var model := Node3D.new()
	model.rotation.z = TILT
	_pivot.add_child(model)
	var top := FRUIT_RADIUS * FRUIT_SQUASH.y
	AccessoryKit.add_mesh(model, AccessoryKit.sphere(FRUIT_RADIUS), COLOR_FRUIT, Vector3.ZERO, Vector3.ZERO, FRUIT_SQUASH)
	AccessoryKit.add_mesh(model, AccessoryKit.sphere(DIMPLE_RADIUS), COLOR_DIMPLE, Vector3(0.0, top - 0.04, 0.0), Vector3.ZERO, Vector3(1.0, 0.4, 1.0))
	# brilho pintado na bochecha da maçã
	AccessoryKit.add_mesh(model, AccessoryKit.sphere(0.07), COLOR_SHINE, Vector3(-0.13, 0.1, 0.22), Vector3.ZERO, Vector3(1.0, 1.3, 0.4))
	AccessoryKit.add_mesh(model, AccessoryKit.cylinder(STEM_RADIUS * 0.8, STEM_RADIUS, STEM_HEIGHT, 6), COLOR_STEM,
		Vector3(0.02, top + STEM_HEIGHT / 2.0 - 0.03, 0.0), Vector3(0.0, 0.0, -0.25))
	AccessoryKit.add_mesh(model, AccessoryKit.sphere(1.0), COLOR_LEAF,
		Vector3(0.11, top + 0.07, 0.0), Vector3(0.0, 0.3, 0.45), LEAF_SIZE)


func _process(delta: float) -> void:
	_time += delta
	_pivot.rotate_y(SPIN_SPEED * delta)
	_pivot.position.y = PIVOT_HEIGHT + sin(_time * BOB_SPEED) * BOB_HEIGHT


func collect() -> void:
	if _collected:
		return
	_collected = true
	GameState.add_spin_charge()
	queue_free()
