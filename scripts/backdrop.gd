extends Node3D
## Fundo do calçadão do rio: o rio que corre por baixo de tudo, os morros,
## a igreja e a ponte de treliça. Acompanha a Paçoca só em X e Z, para ficar
## sempre longe e nunca ser alcançado.

@export var target: Node3D

const MAT_WATER := preload("res://materials/toon_water.tres")
const RIVER_LEVEL := -4.5 ## altura da água no mundo, abaixo da pista mais baixa
const RIVER_SIZE := 900.0
const HILLS_DISTANCE := 230.0
const HILLS_SCALE := 1.6
const CHURCH_POSITION := Vector3(-70.0, -4.0, -170.0)
const CHURCH_SCALE := 1.4
const BRIDGE_POSITION := Vector3(95.0, -4.5, -120.0)
const BRIDGE_YAW := deg_to_rad(70.0)


func _ready() -> void:
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(RIVER_SIZE, RIVER_SIZE)
	water.mesh = plane
	water.material_override = MAT_WATER
	water.position.y = RIVER_LEVEL
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)

	# morros em volta, um anel em quatro direções
	for i in 4:
		var angle := i * PI / 2.0
		var direction := Vector3(sin(angle), 0.0, -cos(angle))
		var hills_basis := Basis(Vector3.UP, -angle).scaled(Vector3.ONE * HILLS_SCALE)
		_add(SceneryKit.HILLS, Transform3D(hills_basis, direction * HILLS_DISTANCE + Vector3(0.0, RIVER_LEVEL, 0.0)))
	_add(SceneryKit.CHURCH, Transform3D(Basis(Vector3.UP, deg_to_rad(-20.0)).scaled(Vector3.ONE * CHURCH_SCALE), CHURCH_POSITION))
	_add(SceneryKit.BRIDGE, Transform3D(Basis(Vector3.UP, BRIDGE_YAW), BRIDGE_POSITION))


func _process(_delta: float) -> void:
	if target:
		global_position = Vector3(target.global_position.x, 0.0, target.global_position.z)


func _add(prop: StringName, prop_transform: Transform3D) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = SceneryKit.mesh(prop)
	instance.transform = prop_transform
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
