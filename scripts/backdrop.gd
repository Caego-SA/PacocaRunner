extends Node3D
## Fundo do cenário. No calçadão do rio: o rio que corre por baixo de tudo,
## os morros, a igreja e a ponte de treliça. Na floresta: a serra com a
## cachoeira do Piraí e o chão da mata. No centro da cidade: a silhueta dos
## prédios com janelas acesas, estrelas e a noite (céu, neblina e luz da lua).
## No calçadão com chuva: o fundo do calçadão com céu nublado, neblina mais
## perto, sol fraco e a rua molhada (rain_amount no toon).
## Na fase secreta: o fundo do espaço (SpaceBackdrop), que acompanha a Paçoca
## também na altura e troca na hora, sem afundar.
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
const SPACE_STAR_COUNT := 700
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
## Chuva: céu cinza, neblina cinza mais perto e sol fraco e frio.
const RAIN_SKY_TOP := Color(0.42, 0.47, 0.55)
const RAIN_SKY_HORIZON := Color(0.66, 0.7, 0.75)
const RAIN_GROUND_BOTTOM := Color(0.5, 0.54, 0.6)
const RAIN_FOG := Color(0.62, 0.66, 0.72)
const RAIN_FOG_END := 170.0
const RAIN_LIGHT_COLOR := Color(0.86, 0.9, 0.96)
const RAIN_LIGHT_ENERGY := 0.5
const FLOOR_COLOR_RAIN := Color(0.27, 0.4, 0.47)
## Espaço: neblina roxa e luz clara, para a Paçoca não sumir no escuro.
const SPACE_FOG := Color(0.13, 0.05, 0.3)
const SPACE_FOG_END := 420.0
const SPACE_LIGHT_COLOR := Color(1.0, 0.93, 1.0)
const SPACE_LIGHT_ENERGY := 0.95
const SPACE_NIGHT := 0.25
const SWAP_TIME := 4.0 ## segundos da troca de fundo
const SWAP_DEPTH := 120.0 ## quanto o fundo que sai afunda

var _floor_material: ShaderMaterial
var _town: Node3D
var _forest: Node3D
var _city: Node3D
var _space: SpaceBackdrop
var _floor: MeshInstance3D
var _biome: int = PatternGenerator.Biome.TOWN
## Fundo de cada cenário (PatternGenerator.Biome -> Node3D).
var _backdrops: Dictionary = {}
var _sky: ProceduralSkyMaterial
## Clima de cada cenário: céu, neblina, luz, chão e os parâmetros globais
## night_amount e rain_amount. O dia vem da Game.tscn.
var _moods: Dictionary = {}
## Clima de agora (para a troca partir de onde está, mesmo no meio de outra).
var _mood_now: Dictionary = {}
var _mood_tween: Tween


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
	_floor = water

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

	_space = SpaceBackdrop.new()
	add_child(_space)
	_space.add_child(_make_stars(SPACE_STAR_COUNT, -PI / 2.0))

	_backdrops = {
		PatternGenerator.Biome.TOWN: _town,
		PatternGenerator.Biome.FOREST: _forest,
		PatternGenerator.Biome.CITY: _city,
		PatternGenerator.Biome.SPACE: _space,
	}
	_read_moods()
	_apply_biome(GameState.biome, false)
	GameState.biome_changed.connect(_on_biome_changed)


func _process(_delta: float) -> void:
	if target:
		var height := target.global_position.y if _biome == PatternGenerator.Biome.SPACE else 0.0
		global_position = Vector3(target.global_position.x, height, target.global_position.z)


## Para o espaço e de volta, a troca é de uma vez (o clarão do Hud cobre).
func _on_biome_changed(biome: int) -> void:
	var teleport := biome == PatternGenerator.Biome.SPACE or _biome == PatternGenerator.Biome.SPACE
	_apply_biome(biome, not teleport)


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


## Estrelas espalhadas numa cúpula acima do horizonte (uma MultiMesh só). No
## espaço, em volta toda.
func _make_stars(count: int = STAR_COUNT, min_elevation: float = STAR_MIN_ELEVATION) -> MultiMeshInstance3D:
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
	multi.instance_count = count
	for i in count:
		var yaw := rng.randf() * TAU
		var elevation := asin(lerpf(sin(min_elevation), 1.0, rng.randf()))
		var direction := Vector3(cos(elevation) * sin(yaw), sin(elevation), -cos(elevation) * cos(yaw))
		var size := rng.randf_range(STAR_SIZE.x, STAR_SIZE.y)
		multi.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), direction * STAR_RADIUS))
	var stars := MultiMeshInstance3D.new()
	stars.multimesh = multi
	stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# a cúpula acompanha a Paçoca com o resto do fundo; sem corte por distância
	stars.custom_aabb = AABB(Vector3.ONE * -STAR_RADIUS, Vector3.ONE * STAR_RADIUS * 2.0)
	return stars


## Monta o clima de cada cenário. O dia (céu, neblina e sol) vem da Game.tscn.
func _read_moods() -> void:
	var day := {
		"top": Color(), "horizon": Color(), "ground_bottom": Color(), "fog": Color(), "fog_end": 0.0,
		"light_color": Color.WHITE, "light_energy": 1.0, "night": 0.0, "rain": 0.0, "floor": FLOOR_COLOR_TOWN,
	}
	if world_environment:
		# cópia própria: o ambiente da Game.tscn é compartilhado entre as
		# corridas e voltaria escuro depois de recomeçar no centro
		var environment: Environment = world_environment.environment.duplicate(true)
		world_environment.environment = environment
		_sky = environment.sky.sky_material as ProceduralSkyMaterial
		day.fog = environment.fog_light_color
		day.fog_end = environment.fog_depth_end
	if _sky:
		day.top = _sky.sky_top_color
		day.horizon = _sky.sky_horizon_color
		day.ground_bottom = _sky.ground_bottom_color
	if sun:
		day.light_color = sun.light_color
		day.light_energy = sun.light_energy
	var forest := day.duplicate()
	forest.floor = FLOOR_COLOR_FOREST
	var night := day.duplicate()
	night.merge({
		"top": NIGHT_SKY_TOP, "horizon": NIGHT_SKY_HORIZON, "ground_bottom": NIGHT_GROUND_BOTTOM,
		"fog": NIGHT_FOG, "light_color": NIGHT_LIGHT_COLOR, "light_energy": NIGHT_LIGHT_ENERGY,
		"night": 1.0, "floor": FLOOR_COLOR_CITY,
	}, true)
	var rain := day.duplicate()
	rain.merge({
		"top": RAIN_SKY_TOP, "horizon": RAIN_SKY_HORIZON, "ground_bottom": RAIN_GROUND_BOTTOM,
		"fog": RAIN_FOG, "fog_end": RAIN_FOG_END, "light_color": RAIN_LIGHT_COLOR,
		"light_energy": RAIN_LIGHT_ENERGY, "rain": 1.0, "floor": FLOOR_COLOR_RAIN,
	}, true)
	var space := day.duplicate()
	space.merge({
		"top": NIGHT_SKY_TOP, "horizon": SPACE_FOG, "ground_bottom": NIGHT_SKY_TOP,
		"fog": SPACE_FOG, "fog_end": SPACE_FOG_END, "light_color": SPACE_LIGHT_COLOR,
		"light_energy": SPACE_LIGHT_ENERGY, "night": SPACE_NIGHT,
	}, true)
	_moods = {
		PatternGenerator.Biome.SPACE: space,
		PatternGenerator.Biome.TOWN: day,
		PatternGenerator.Biome.FOREST: forest,
		PatternGenerator.Biome.CITY: night,
		PatternGenerator.Biome.TOWN_RAIN: rain,
	}
	_mood_now = day.duplicate()


## Aplica um clima: céu, neblina, luz, chão longe da pista e o toon.
func _set_mood(mood: Dictionary) -> void:
	_mood_now = mood
	RenderingServer.global_shader_parameter_set(&"night_amount", mood.night)
	RenderingServer.global_shader_parameter_set(&"rain_amount", mood.rain)
	_floor_material.set_shader_parameter("albedo", mood.floor)
	if _sky:
		_sky.sky_top_color = mood.top
		_sky.sky_horizon_color = mood.horizon
		_sky.ground_horizon_color = mood.horizon
		_sky.ground_bottom_color = mood.ground_bottom
	if world_environment:
		world_environment.environment.fog_light_color = mood.fog
		world_environment.environment.fog_depth_end = mood.fog_end
	if sun:
		sun.light_color = mood.light_color
		sun.light_energy = mood.light_energy


## Mistura dois climas (t de 0 a 1), valor a valor.
func _blend_mood(t: float, from: Dictionary, to: Dictionary) -> void:
	var mixed := {}
	for key: String in to:
		mixed[key] = lerp(from[key], to[key], t)
	_set_mood(mixed)


func _apply_biome(biome: int, animate: bool) -> void:
	_biome = biome
	_floor.visible = biome != PatternGenerator.Biome.SPACE
	var showing: Node3D = _backdrops.get(PatternGenerator.scenery_of(biome), _town)
	var mood: Dictionary = _moods.get(biome, _moods[PatternGenerator.Biome.TOWN])
	if _mood_tween:
		_mood_tween.kill()
	if not animate:
		for backdrop: Node3D in _backdrops.values():
			backdrop.visible = backdrop == showing
			backdrop.position.y = 0.0 if backdrop == showing else -SWAP_DEPTH
		_set_mood(mood)
		return
	showing.visible = true
	_mood_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	_mood_tween.tween_property(showing, "position:y", 0.0, SWAP_TIME)
	for backdrop: Node3D in _backdrops.values():
		if backdrop != showing and backdrop.visible:
			_mood_tween.tween_property(backdrop, "position:y", -SWAP_DEPTH, SWAP_TIME)
	_mood_tween.tween_method(_blend_mood.bind(_mood_now.duplicate(), mood), 0.0, 1.0, SWAP_TIME)
	_mood_tween.chain().tween_callback(_hide_others.bind(showing))


func _hide_others(showing: Node3D) -> void:
	for backdrop: Node3D in _backdrops.values():
		if backdrop != showing:
			backdrop.hide()

