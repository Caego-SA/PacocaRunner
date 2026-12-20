extends Area3D
## Cenoura: power-up de supervelocidade por GameState.boost_duration() segundos.
## Enquanto dura, a Paçoca corre mais rápido e passa por cima de qualquer
## obstáculo. Quem detecta é a hitbox da Paçoca, que chama collect().
## A cenoura é montada por código: um cone laranja com riscos e três folhas.

const MAT_BODY := preload("res://materials/toon_carrot.tres")
const MAT_LEAF := preload("res://materials/toon_carrot_leaf.tres")
const SPIN_SPEED := 2.4 ## radianos por segundo
const BOB_HEIGHT := 0.12
const BOB_SPEED := 3.0
const PIVOT_HEIGHT := 0.9
const TILT := deg_to_rad(25.0) ## a cenoura gira inclinada, mais simpática
const BODY_LENGTH := 0.75
const BODY_RADIUS := 0.17
const LEAF_COUNT := 3
const LEAF_SIZE := Vector3(0.09, 0.34, 0.04)
const LEAF_SPREAD := deg_to_rad(28.0)
const RIDGE_COUNT := 3 ## risquinhos na casca

var _collected := false
var _time := 0.0

@onready var _pivot: Node3D = $Pivot


func _ready() -> void:
	var holder := Node3D.new()
	holder.rotation.z = TILT
	_pivot.add_child(holder)
	var body := CylinderMesh.new()
	body.top_radius = BODY_RADIUS
	body.bottom_radius = 0.02
	body.height = BODY_LENGTH
	body.radial_segments = 10
	_add_mesh(holder, body, MAT_BODY, Transform3D(Basis(), Vector3.ZERO))
	for i in RIDGE_COUNT:
		var t := float(i + 1) / (RIDGE_COUNT + 1)
		var ridge := CylinderMesh.new()
		ridge.top_radius = lerpf(BODY_RADIUS, 0.02, t) * 1.06
		ridge.bottom_radius = ridge.top_radius * 0.95
		ridge.height = 0.025
		ridge.radial_segments = 10
		_add_mesh(holder, ridge, MAT_BODY, Transform3D(Basis(), Vector3(0.0, BODY_LENGTH / 2.0 - t * BODY_LENGTH, 0.0)))
	for i in LEAF_COUNT:
		var leaf := PrismMesh.new()
		leaf.size = LEAF_SIZE
		var yaw := TAU * i / LEAF_COUNT
		var leaf_basis := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, LEAF_SPREAD)
		var base := Vector3(0.0, BODY_LENGTH / 2.0, 0.0)
		_add_mesh(holder, leaf, MAT_LEAF, Transform3D(leaf_basis, base + leaf_basis * Vector3(0.0, LEAF_SIZE.y / 2.0, 0.0)))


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


func _add_mesh(parent: Node3D, mesh: Mesh, material: Material, mesh_transform: Transform3D) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.transform = mesh_transform
	parent.add_child(instance)
