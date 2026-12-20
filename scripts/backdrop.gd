extends Node3D
## Fundo do cenário. No calçadão do rio: o rio que corre por baixo de tudo,
## os morros, a igreja e a ponte de treliça. Na floresta: a serra com a
## cachoeira do Piraí e o chão da mata. Acompanha a Paçoca só em X e Z, para
## ficar sempre longe e nunca ser alcançado. Troca de cenário com o sinal
## biome_changed do GameState: um fundo afunda e o outro sobe.

@export var target: Node3D

const MAT_WATER := preload("res://materials/toon_water.tres")
const WATERFALL_SHADER := preload("res://shaders/waterfall.gdshader")
const MAT_FAR := preload("res://materials/toon_far.tres") ## toon com névoa própria, mais leve
const RIVER_LEVEL := -4.5 ## altura da água no mundo, abaixo da pista mais baixa
const RIVER_SIZE := 900.0
const HILLS_DISTANCE := 230.0
const HILLS_SCALE := 1.6
const CHURCH_POSITION := Vector3(-70.0, -4.0, -170.0)
const CHURCH_SCALE := 1.4
const BRIDGE_POSITION := Vector3(95.0, -4.5, -120.0)
const BRIDGE_YAW := deg_to_rad(70.0)
const MOUNTAINS_DISTANCE := 175.0
const MOUNTAINS_SCALE := 1.3
## Água da cachoeira, na frente do paredão entre os dois morros (medidas do
## build_scenery.py: WATERFALL_TOP = 42 e o degrau de pedra em WATERFALL_STEP = 18).
## Duas quedas: a de cima, estreita, até o degrau; a de baixo, mais larga, até o poço.
const WATERFALL_PARTS: Array[Dictionary] = [
	{"size": Vector2(7.0, 25.0), "center": Vector3(0.0, 29.5, -1.6)},
	{"size": Vector2(10.0, 18.0), "center": Vector3(0.0, 10.0, -3.8)},
]
## Chão longe da pista: água no calçadão, mata escura na floresta.
const FLOOR_COLOR_TOWN := Color(0.235, 0.561, 0.722)
const FLOOR_COLOR_FOREST := Color(0.18, 0.36, 0.2)
const SWAP_TIME := 4.0 ## segundos da troca de fundo
const SWAP_DEPTH := 120.0 ## quanto o fundo que sai afunda

var _floor_material: ShaderMaterial
var _town: Node3D
var _forest: Node3D


func _ready() -> void:
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(RIVER_SIZE, RIVER_SIZE)
	water.mesh = plane
	_floor_material = MAT_WATER.duplicate()
	water.material_override = _floor_material
	water.position.y = RIVER_LEVEL
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)

	_town = Node3D.new()
	add_child(_town)
	# morros em volta, um anel em quatro direções
	for i in 4:
		var angle := i * PI / 2.0
		var direction := Vector3(sin(angle), 0.0, -cos(angle))
		var hills_basis := Basis(Vector3.UP, PI - angle).scaled(Vector3.ONE * HILLS_SCALE)
		_add(_town, SceneryKit.HILLS, Transform3D(hills_basis, direction * HILLS_DISTANCE + Vector3(0.0, RIVER_LEVEL, 0.0)))
	_add(_town, SceneryKit.CHURCH, Transform3D(Basis(Vector3.UP, deg_to_rad(-20.0)).scaled(Vector3.ONE * CHURCH_SCALE), CHURCH_POSITION))
	_add(_town, SceneryKit.BRIDGE, Transform3D(Basis(Vector3.UP, BRIDGE_YAW), BRIDGE_POSITION))

	_forest = Node3D.new()
	add_child(_forest)
	# serra em quatro direções, cada uma com a cachoeira virada para a pista
	for i in 4:
		var angle := i * PI / 2.0
		var direction := Vector3(sin(angle), 0.0, -cos(angle))
		var mountains_basis := Basis(Vector3.UP, PI - angle).scaled(Vector3.ONE * MOUNTAINS_SCALE)
		var mountains := _add(_forest, SceneryKit.MOUNTAINS, Transform3D(mountains_basis, direction * MOUNTAINS_DISTANCE + Vector3(0.0, RIVER_LEVEL, 0.0)))
		for part in WATERFALL_PARTS:
			mountains.add_child(_make_waterfall(part.size, part.center))

	_apply_biome(GameState.biome, false)
	GameState.biome_changed.connect(_apply_biome.bind(true))


func _process(_delta: float) -> void:
	if target:
		global_position = Vector3(target.global_position.x, 0.0, target.global_position.z)


func _add(parent: Node3D, prop: StringName, prop_transform: Transform3D) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = SceneryKit.mesh(prop)
	instance.transform = prop_transform
	if prop == SceneryKit.HILLS or prop == SceneryKit.MOUNTAINS:
		instance.material_override = MAT_FAR
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


func _make_waterfall(size: Vector2, center: Vector3) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	var material := ShaderMaterial.new()
	material.shader = WATERFALL_SHADER
	var water := MeshInstance3D.new()
	water.mesh = quad
	water.material_override = material
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# a frente das peças do cenário fica no -Z local; o quad olha para +Z
	water.transform = Transform3D(Basis(Vector3.UP, PI), center)
	return water


func _apply_biome(biome: int, animate: bool) -> void:
	var forest := biome == PatternGenerator.Biome.FOREST
	var showing := _forest if forest else _town
	var hiding := _town if forest else _forest
	var floor_color := FLOOR_COLOR_FOREST if forest else FLOOR_COLOR_TOWN
	if not animate:
		showing.position.y = 0.0
		showing.visible = true
		hiding.position.y = -SWAP_DEPTH
		hiding.visible = false
		_floor_material.set_shader_parameter("albedo", floor_color)
		return
	showing.visible = true
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tween.tween_property(showing, "position:y", 0.0, SWAP_TIME)
	tween.tween_property(hiding, "position:y", -SWAP_DEPTH, SWAP_TIME)
	tween.tween_method(_set_floor_color, _floor_material.get_shader_parameter("albedo"), floor_color, SWAP_TIME)
	tween.chain().tween_callback(hiding.hide)


func _set_floor_color(color: Color) -> void:
	_floor_material.set_shader_parameter("albedo", color)
