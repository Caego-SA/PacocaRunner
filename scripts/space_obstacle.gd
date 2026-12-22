extends Area3D
## Obstáculo da fase secreta. Como o obstacle.gd, é passivo (quem detecta a
## batida é a hitbox da Paçoca) e usa os mesmos tipos: BLOCK é o meteoro que
## vem de encontro a ela (desviar), LOW o laser baixo (pular) e HIGH o laser
## alto (deslizar).

const HALO_SHADER := preload("res://shaders/glow_disc.gdshader")

## O meteoro anda METEOR_APPROACH metros por metro que a Paçoca corre, e os dois
## se encontram sempre no ponto sorteado, seja qual for a velocidade dela.
const METEOR_APPROACH := 0.6
const METEOR_SIZE := Vector3(1.4, 1.5, 1.2) ## colisão
const METEOR_CENTER := 0.85 ## altura do meio acima do piso
const METEOR_SCALE := 1.05
const METEOR_LOW_DISTANCE := 35.0 ## já vem rente ao piso quando falta isso
const METEOR_DROP := 0.22 ## metros mais alto por metro de distância além disso
const METEOR_SPIN := Vector3(2.3, 1.1, 0.7) ## radianos por segundo
const HALO_COLOR := Color("#FF5A2E")
const HALO_SIZE := 3.4
const TAIL_COLOR := Color("#FFB52E")
const TAIL_LENGTH := 4.5
const TAIL_TILT := deg_to_rad(28.0) ## o rabo de fogo sobe, para aparecer atrás da pedra
const TARGET_SIZE := 2.3 ## marca no piso, na faixa em que o meteoro vem

const LASER_WIDTH := PatternGenerator.LANE_WIDTH
const LASER_LOW_HEIGHT := 0.42
const LASER_HIGH_HEIGHT := 1.0 ## feixe de baixo do laser alto: deslizando ela passa
const LASER_HIGH_BEAMS := 3
const LASER_BEAM_GAP := 0.38
const LASER_RADIUS := 0.055
const LASER_POST := Vector3(0.22, 0.6, 0.22)
const LASER_LOW_COLOR := Color("#FF3D6E")
const LASER_HIGH_COLOR := Color("#22E6FF")
const LASER_LOW_HIT := Vector3(2.4, 0.4, 0.3) ## altura menor que a do feixe: o pulo é justo
const LASER_HIGH_HIT := Vector3(2.4, 1.1, 0.3)
const LASER_HIGH_BOTTOM := 0.85

const SMASH_DISTANCE := Vector3(4.0, 3.5, 6.0)
const SMASH_TIME := 0.6
const SMASH_PITCH_VARIATION := 0.15

var kind: int = PatternGenerator.Obstacle.BLOCK
var lane := 1

var _path: SpacePath
var _meet_s := 0.0
var _smashed := false
var _rock: MeshInstance3D
var _target: MeshInstance3D

@onready var _model: Node3D = $Model
@onready var _shape: CollisionShape3D = $Shape


func setup(new_kind: int, new_lane: int, path: SpacePath, s: float) -> void:
	kind = new_kind
	lane = new_lane
	_path = path
	_meet_s = s
	transform = path.frame(s, PatternGenerator.lane_x(lane))
	match kind:
		PatternGenerator.Obstacle.LOW:
			_setup_laser(LASER_LOW_COLOR, [LASER_LOW_HEIGHT * 0.5, LASER_LOW_HEIGHT], LASER_LOW_HIT, 0.0)
		PatternGenerator.Obstacle.HIGH:
			var beams: Array[float] = []
			for i in LASER_HIGH_BEAMS:
				beams.append(LASER_HIGH_HEIGHT + i * LASER_BEAM_GAP)
			_setup_laser(LASER_HIGH_COLOR, beams, LASER_HIGH_HIT, LASER_HIGH_BOTTOM)
		_:
			_setup_meteor()


func _physics_process(delta: float) -> void:
	if kind != PatternGenerator.Obstacle.BLOCK or _smashed:
		return
	if GameState.state == GameState.State.RUNNING:
		_rock.rotation += METEOR_SPIN * delta
	_place_meteor()


## Bateu com a cenoura, o escudo ou a cambalhota: voa longe girando e some.
func smash() -> void:
	if _smashed:
		return
	_smashed = true
	set_deferred("monitorable", false)
	AudioManager.play(&"smash", SMASH_PITCH_VARIATION)
	var side := 1.0 if lane >= 1 else -1.0
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "position", position + basis * Vector3(side * SMASH_DISTANCE.x, SMASH_DISTANCE.y, -SMASH_DISTANCE.z), SMASH_TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(_model, "rotation", Vector3(randf_range(-PI, PI), randf_range(-PI, PI), side * TAU), SMASH_TIME)
	tween.tween_property(self, "scale", Vector3.ONE * 0.2, SMASH_TIME).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(queue_free)


# --- Meteoro ---

func _setup_meteor() -> void:
	_set_shape(METEOR_SIZE, METEOR_CENTER - METEOR_SIZE.y / 2.0)
	_model.position.y = METEOR_CENTER
	# brasa em volta e rabo de fogo, atrás da pedra
	var halo := _glow(Vector2.ONE * HALO_SIZE, HALO_COLOR)
	halo.position.z = -0.5
	_model.add_child(halo)
	var tail_pivot := Node3D.new()
	tail_pivot.rotation.x = TAIL_TILT
	_model.add_child(tail_pivot)
	for roll: float in [0.0, PI / 2.0]:
		var tail := _glow(Vector2(1.7, TAIL_LENGTH * 2.0), TAIL_COLOR)
		tail.basis = Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, -PI / 2.0)
		tail.position.z = -TAIL_LENGTH * 0.5
		tail_pivot.add_child(tail)
	_rock = MeshInstance3D.new()
	_rock.mesh = SceneryKit.mesh(SceneryKit.BOULDER)
	_rock.material_override = SpaceTrack.rock_material(true)
	_rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# a pedra tem a base na origem: um eixo no meio dela para girar sem sair do lugar
	var axis := Node3D.new()
	axis.scale = Vector3.ONE * METEOR_SCALE
	_model.add_child(axis)
	axis.add_child(_rock)
	_target = _glow(Vector2.ONE * TARGET_SIZE, HALO_COLOR)
	_target.basis = Basis(Vector3.RIGHT, -PI / 2.0)
	add_child(_target)
	_place_meteor()


## Quanto mais longe a Paçoca, mais longe (e mais alto) o meteoro.
func _place_meteor() -> void:
	var distance := _meet_s - GameState.space_distance
	var height := maxf(distance - METEOR_LOW_DISTANCE, 0.0) * METEOR_DROP
	transform = _path.frame(_meet_s + distance * METEOR_APPROACH, PatternGenerator.lane_x(lane), height)
	_target.position.y = 0.03 - height
	# gira em volta do meio da pedra
	var middle := _rock.mesh.get_aabb().get_center()
	_rock.position = -(_rock.basis * middle)


# --- Lasers ---

func _setup_laser(color: Color, heights: Array[float], hit: Vector3, bottom: float) -> void:
	_set_shape(hit, bottom)
	var beam_material := SpaceTrack.neon_material(color, 2.0)
	for height in heights:
		var beam := MeshInstance3D.new()
		beam.mesh = AccessoryKit.cylinder(LASER_RADIUS, LASER_RADIUS, LASER_WIDTH, 6)
		beam.material_override = beam_material
		beam.rotation.z = PI / 2.0
		beam.position.y = height
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_model.add_child(beam)
	# brilho em volta dos feixes e um poste em cada ponta da pista
	var glow := _glow(Vector2(LASER_WIDTH * 1.35, heights[-1] - heights[0] + 1.1), color)
	glow.position.y = (heights[0] + heights[-1]) / 2.0
	_model.add_child(glow)
	if lane == 1:
		return
	var side := -1.0 if lane == 0 else 1.0
	var post_height := heights[-1] + 0.25
	AccessoryKit.add_mesh(_model, AccessoryKit.box(Vector3(LASER_POST.x, post_height, LASER_POST.z)), Color("#E9E6FF"),
		Vector3(side * (LASER_WIDTH / 2.0 + LASER_POST.x / 2.0), post_height / 2.0, 0.0))


func _set_shape(size: Vector3, bottom: float) -> void:
	var box := BoxShape3D.new()
	box.size = size
	_shape.shape = box
	_shape.position.y = bottom + size.y / 2.0


static func _glow(size: Vector2, color: Color) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	var material := ShaderMaterial.new()
	material.shader = HALO_SHADER
	material.set_shader_parameter("color", color)
	var glow := MeshInstance3D.new()
	glow.mesh = quad
	glow.material_override = material
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return glow
