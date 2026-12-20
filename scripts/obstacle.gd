extends Area3D
## Obstáculo da pista. Passivo: quem detecta a batida é a hitbox da Paçoca.
## O tipo vem de PatternGenerator.Obstacle e define tamanho, altura e cor.

const MAT_BLOCK := preload("res://materials/toon_block.tres")
const MAT_LOW := preload("res://materials/toon_low.tres")
const MAT_HIGH := preload("res://materials/toon_high.tres")
const MAT_CART := preload("res://materials/toon_cart.tres")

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

## Encolhe a colisão na largura e profundidade para a batida parecer justa.
const HIT_FORGIVENESS := 0.85

var kind: int = PatternGenerator.Obstacle.BLOCK
var lane := 1

@onready var _mesh: MeshInstance3D = $Mesh
@onready var _shape: CollisionShape3D = $Shape


func setup(new_kind: int, new_lane: int) -> void:
	kind = new_kind
	lane = new_lane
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
