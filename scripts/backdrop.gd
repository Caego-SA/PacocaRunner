extends Node3D
## Fundo do cenário. No calçadão do rio: o rio que corre por baixo de tudo,
## os morros, a igreja e a ponte de treliça. Na floresta: a serra com a
## cachoeira do Piraí e o chão da mata. No centro da cidade: a silhueta dos
## prédios com janelas acesas, estrelas e a noite (céu, neblina e luz da lua).
## Acompanha a Paçoca só em X e Z, para ficar sempre longe e nunca ser
## alcançado. Troca de cenário com o sinal biome_changed do GameState: um
## fundo afunda e o outro sobe, e o céu escurece ou clareia junto.

@export var target: Node3D
## Céu e neblina que viram noite no centro da cidade.
@export var world_environment: WorldEnvironment
## Sol que vira luar no centro da cidade.
@export var sun: DirectionalLight3D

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
const FLOOR_COLOR_CITY := Color(0.11, 0.13, 0.24)
## Silhueta do centro em volta (peça Skyline, 300 m de largura).
const MAT_FAR_NIGHT := preload("res://materials/toon_far_night.tres")
const SKYLINE_DISTANCE := 210.0
const SKYLINE_SCALE := 1.15
## Estrelas: pontinhos sem luz nem neblina numa cúpula longe da câmera.
const STAR_COUNT := 260
const STAR_RADIUS := 380.0
const STAR_SIZE := Vector2(0.7, 1.6)
const STAR_MIN_ELEVATION := deg_to_rad(14.0)
const STAR_SEED := 7
## Noite: céu, neblina e luz (o dia vem do que está na Game.tscn).
const NIGHT_SKY_TOP := Color(0.035, 0.05, 0.15)
const NIGHT_SKY_HORIZON := Color(0.2, 0.2, 0.4)
const NIGHT_GROUND_BOTTOM := Color(0.06, 0.07, 0.15)
const NIGHT_FOG := Color(0.13, 0.15, 0.3)
const NIGHT_LIGHT_COLOR := Color(0.72, 0.8, 1.0)
const NIGHT_LIGHT_ENERGY := 0.6
const SWAP_TIME := 4.0 ## segundos da troca de fundo
const SWAP_DEPTH := 120.0 ## quanto o fundo que sai afunda

var _floor_material: ShaderMaterial
var _town: Node3D
var _forest: Node3D
var _city: Node3D
## Fundo de cada cenário (PatternGenerator.Biome -> Node3D).
var _backdrops: Dictionary = {}
var _sky: ProceduralSkyMaterial
## Valores de dia, lidos da cena, para voltar da noite.
var _day: Dictionary = {}
var _night: Dictionary = {}
## Quanto de noite está agora (0 dia, 1 noite).
var _night_now := 0.0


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

	_city = Node3D.new()
	add_child(_city)
	# silhueta do centro em quatro direções e o céu estrelado
	for i in 4:
		var angle := i * PI / 2.0
		var direction := Vector3(sin(angle), 0.0, -cos(angle))
		var skyline_basis := Basis(Vector3.UP, PI - angle).scaled(Vector3.ONE * SKYLINE_SCALE)
		_add(_city, SceneryKit.SKYLINE, Transform3D(skyline_basis, direction * SKYLINE_DISTANCE + Vector3(0.0, RIVER_LEVEL, 0.0)))
	_city.add_child(_make_stars())

	_backdrops = {
		PatternGenerator.Biome.TOWN: _town,
		PatternGenerator.Biome.FOREST: _forest,
		PatternGenerator.Biome.CITY: _city,
	}
	_read_day_and_night()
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
	elif prop == SceneryKit.SKYLINE:
		instance.material_override = MAT_FAR_NIGHT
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


## Estrelas espalhadas numa cúpula acima do horizonte (uma MultiMesh só).
func _make_stars() -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = STAR_SEED
	var quad := QuadMesh.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.disable_fog = true
	material.albedo_color = Color(1.0, 0.97, 0.85)
	quad.material = material
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = quad
	multi.instance_count = STAR_COUNT
	for i in STAR_COUNT:
		var yaw := rng.randf() * TAU
		var elevation := asin(lerpf(sin(STAR_MIN_ELEVATION), 1.0, rng.randf()))
		var direction := Vector3(cos(elevation) * sin(yaw), sin(elevation), -cos(elevation) * cos(yaw))
		var size := rng.randf_range(STAR_SIZE.x, STAR_SIZE.y)
		multi.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), direction * STAR_RADIUS))
	var stars := MultiMeshInstance3D.new()
	stars.multimesh = multi
	stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# a cúpula acompanha a Paçoca com o resto do fundo; sem corte por distância
	stars.custom_aabb = AABB(Vector3.ONE * -STAR_RADIUS, Vector3.ONE * STAR_RADIUS * 2.0)
	return stars


## Guarda as cores e a luz do dia (da Game.tscn) e as da noite do centro.
func _read_day_and_night() -> void:
	if world_environment:
		# cópia própria: o ambiente da Game.tscn é compartilhado entre as
		# corridas e voltaria escuro depois de recomeçar no centro
		var environment: Environment = world_environment.environment.duplicate(true)
		world_environment.environment = environment
		_sky = environment.sky.sky_material as ProceduralSkyMaterial
		_day["fog"] = environment.fog_light_color
		_night["fog"] = NIGHT_FOG
	if _sky:
		_day["top"] = _sky.sky_top_color
		_day["horizon"] = _sky.sky_horizon_color
		_day["ground_bottom"] = _sky.ground_bottom_color
		_night["top"] = NIGHT_SKY_TOP
		_night["horizon"] = NIGHT_SKY_HORIZON
		_night["ground_bottom"] = NIGHT_GROUND_BOTTOM
	if sun:
		_day["light_color"] = sun.light_color
		_day["light_energy"] = sun.light_energy
		_night["light_color"] = NIGHT_LIGHT_COLOR
		_night["light_energy"] = NIGHT_LIGHT_ENERGY


## Mistura o dia e a noite (0 dia, 1 noite): céu, neblina, luz e o toon.
func _set_night(amount: float) -> void:
	_night_now = amount
	RenderingServer.global_shader_parameter_set(&"night_amount", amount)
	if _sky:
		_sky.sky_top_color = _day.top.lerp(_night.top, amount)
		_sky.sky_horizon_color = _day.horizon.lerp(_night.horizon, amount)
		_sky.ground_horizon_color = _sky.sky_horizon_color
		_sky.ground_bottom_color = _day.ground_bottom.lerp(_night.ground_bottom, amount)
	if world_environment:
		world_environment.environment.fog_light_color = _day.fog.lerp(_night.fog, amount)
	if sun:
		sun.light_color = _day.light_color.lerp(_night.light_color, amount)
		sun.light_energy = lerpf(_day.light_energy, _night.light_energy, amount)


func _apply_biome(biome: int, animate: bool) -> void:
	var showing: Node3D = _backdrops.get(biome, _town)
	var night := 1.0 if biome == PatternGenerator.Biome.CITY else 0.0
	var floor_color := FLOOR_COLOR_TOWN
	match biome:
		PatternGenerator.Biome.FOREST:
			floor_color = FLOOR_COLOR_FOREST
		PatternGenerator.Biome.CITY:
			floor_color = FLOOR_COLOR_CITY
	if not animate:
		for backdrop: Node3D in _backdrops.values():
			backdrop.visible = backdrop == showing
			backdrop.position.y = 0.0 if backdrop == showing else -SWAP_DEPTH
		_floor_material.set_shader_parameter("albedo", floor_color)
		_set_night(night)
		return
	showing.visible = true
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tween.tween_property(showing, "position:y", 0.0, SWAP_TIME)
	for backdrop: Node3D in _backdrops.values():
		if backdrop != showing and backdrop.visible:
			tween.tween_property(backdrop, "position:y", -SWAP_DEPTH, SWAP_TIME)
	tween.tween_method(_set_floor_color, _floor_material.get_shader_parameter("albedo"), floor_color, SWAP_TIME)
	tween.tween_method(_set_night, _night_now, night, SWAP_TIME)
	tween.chain().tween_callback(_hide_others.bind(showing))


func _hide_others(showing: Node3D) -> void:
	for backdrop: Node3D in _backdrops.values():
		if backdrop != showing:
			backdrop.hide()


func _set_floor_color(color: Color) -> void:
	_floor_material.set_shader_parameter("albedo", color)
