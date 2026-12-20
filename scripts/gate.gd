extends Area3D
## Portão de um desafio de ortografia: uma placa com uma opção ("s", "ç",
## "rr"...) numa faixa. Só o portão certo deixa a Paçoca passar.
## Passivo: quem detecta a batida é a hitbox da Paçoca, que chama resolve().
## Os três portões de um desafio são irmãos (filhos do mesmo nó).

const MAT_PANEL := preload("res://materials/toon_gate.tres")
const MAT_WOOD := preload("res://materials/toon_block.tres")
const FONT := preload("res://assets/fonts/baloo2_extrabold.tres")

const PANEL_SIZE := Vector3(1.9, 1.9, 0.12)
const PANEL_BOTTOM := 0.45 ## o vão embaixo é pequeno demais para deslizar
const POST_SIZE := Vector3(0.2, 2.75, 0.2)
const BEAM_SIZE := Vector3(2.3, 0.22, 0.24)
## Colisão da largura da faixa e mais alta que o pulo: não dá para fugir.
const HIT_SIZE := Vector3(2.3, 2.8, 0.4)
## Uma cor clara por faixa, para as opções não se confundirem.
const LANE_COLORS := [Color("#FFD3DF"), Color("#FFF1C1"), Color("#CDEBFF")]
const TEXT_COLOR := Color("#1E3A66")
const TEXT_OUTLINE := Color("#FFFFFF")
const RIGHT_COLOR := Color("#3FAE5A")
const WRONG_COLOR := Color("#E0473C")
const FONT_SIZE := 260
const OUTLINE_SIZE := 28
const LETTER_PIXEL := 0.0042 ## metros por pixel do texto
const OPEN_TIME := 0.45
const OPEN_RISE := 3.2

var lane := 1
var option := ""
var correct := false
var challenge: WordBank.Challenge
var _resolved := false
var _panel_material: ShaderMaterial
var _label: Label3D

@onready var _board: Node3D = $Board
@onready var _shape: CollisionShape3D = $Shape


func setup(new_challenge: WordBank.Challenge, new_lane: int) -> void:
	challenge = new_challenge
	lane = new_lane
	option = challenge.options[lane]
	correct = lane == challenge.correct_lane
	_build()


## A Paçoca chegou aos portões na faixa `player_lane`. Resolve o desafio
## para os três irmãos e diz se ela pode passar.
## force_open: com a cenoura, o portão da faixa dela abre mesmo se for o errado.
func resolve(player_lane: int, force_open: bool = false) -> bool:
	if _resolved:
		return true
	var passed := false
	for sibling in get_parent().get_children():
		if not sibling.has_method("resolve"):
			continue
		sibling._resolved = true
		sibling.set_deferred("monitorable", false)
		if sibling.lane == player_lane:
			passed = sibling.correct
	for sibling in get_parent().get_children():
		if not sibling.has_method("resolve"):
			continue
		if sibling.correct and passed:
			sibling._open()
		elif force_open and sibling.lane == player_lane:
			sibling._open(WRONG_COLOR)
		elif sibling.correct:
			sibling._highlight(RIGHT_COLOR)
		elif sibling.lane == player_lane:
			sibling._highlight(WRONG_COLOR)
	GameState.answer_challenge(challenge, passed)
	return passed


## Depois de errar, o patinete arromba o portão da faixa da Paçoca.
func break_open(player_lane: int) -> void:
	for sibling in get_parent().get_children():
		if sibling.has_method("break_open") and sibling.lane == player_lane:
			sibling._open(WRONG_COLOR)


func _build() -> void:
	var panel_color: Color = LANE_COLORS[lane % LANE_COLORS.size()]
	_panel_material = MAT_PANEL.duplicate()
	_panel_material.set_shader_parameter("albedo", panel_color)
	_add_box(PANEL_SIZE, Vector3(0.0, PANEL_BOTTOM + PANEL_SIZE.y / 2.0, 0.0), _panel_material)
	var post_x := (PANEL_SIZE.x + POST_SIZE.x) / 2.0
	for side in [-1.0, 1.0]:
		_add_box(POST_SIZE, Vector3(side * post_x, POST_SIZE.y / 2.0, 0.0), MAT_WOOD)
	_add_box(BEAM_SIZE, Vector3(0.0, POST_SIZE.y - BEAM_SIZE.y / 2.0, 0.0), MAT_WOOD)

	_label = Label3D.new()
	_label.text = option
	_label.font = FONT
	_label.font_size = FONT_SIZE
	_label.outline_size = OUTLINE_SIZE
	_label.pixel_size = LETTER_PIXEL
	_label.modulate = TEXT_COLOR
	_label.outline_modulate = TEXT_OUTLINE
	_label.position = Vector3(0.0, PANEL_BOTTOM + PANEL_SIZE.y / 2.0 + 0.1, PANEL_SIZE.z / 2.0 + 0.02)
	_board.add_child(_label)

	var shape := BoxShape3D.new()
	shape.size = HIT_SIZE
	_shape.shape = shape
	_shape.position.y = HIT_SIZE.y / 2.0


func _add_box(size: Vector3, center: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var box := MeshInstance3D.new()
	box.mesh = mesh
	box.material_override = material
	box.position = center
	_board.add_child(box)


## Resposta certa: a placa voa para cima girando e libera a passagem.
func _open(color: Color = RIGHT_COLOR) -> void:
	_label.modulate = color
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_property(_board, "position:y", OPEN_RISE, OPEN_TIME)
	tween.tween_property(_board, "rotation:x", -PI / 2.0, OPEN_TIME)
	tween.tween_property(_board, "scale", Vector3.ONE * 0.3, OPEN_TIME)
	tween.chain().tween_callback(_board.hide)


## Mostra qual era o certo (verde) ou onde a Paçoca errou (vermelho).
func _highlight(color: Color) -> void:
	_label.modulate = color
	_panel_material.set_shader_parameter("albedo", _panel_material.get_shader_parameter("albedo").lerp(color, 0.35))
	var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_label, "scale", Vector3.ONE * 1.25, 0.2)
	tween.tween_property(_label, "scale", Vector3.ONE, 0.2)
