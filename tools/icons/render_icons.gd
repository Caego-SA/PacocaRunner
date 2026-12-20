extends SceneTree
## Desenha o ícone do jogo com o rosto da Paçoca sobre o laranja dos botões.
## Rodar (precisa de tela; num servidor use xvfb-run):
##     godot --rendering-driver opengl3 --resolution 720x720 -s tools/icons/render_icons.gd
## Saídas em assets/icons/: icon.png (512 px, ícone do projeto),
## android_192.png e android_foreground_432.png / android_background_432.png
## (ícone adaptativo do Android: o rosto fica na área segura do meio).

const OUT_DIR := "res://assets/icons/"
const BACKGROUND := Color("#FF9F1C")
const CAMERA_FROM := Vector3(0.35, 1.0, -2.6)
const CAMERA_TO := Vector3(0.0, 0.85, -0.4)
const CAMERA_FOV := 30.0
const POSE := &"idle"
const POSE_TIME := 0.3
const ADAPTIVE_SCALE := 0.7 ## o Android corta as bordas do ícone adaptativo
const SETTLE_FRAMES := 8

var _frame := 0


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 2:
		_build_scene()
	if _frame == 2 + SETTLE_FRAMES:
		_save_icons(root.get_texture().get_image())
		return true
	return false


func _build_scene() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = BACKGROUND
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = 0.4
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	world.add_child(world_environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
	world.add_child(light)
	var model: Node3D = load("res://assets/models/pacoca.glb").instantiate()
	world.add_child(model)
	var animation: AnimationPlayer = model.get_node("AnimationPlayer")
	animation.play(POSE)
	animation.seek(POSE_TIME, true)
	animation.pause()
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.fov = CAMERA_FOV
	camera.look_at_from_position(CAMERA_FROM, CAMERA_TO)
	camera.current = true


func _save_icons(shot: Image) -> void:
	var size := mini(shot.get_width(), shot.get_height())
	var square := shot.get_region(Rect2i((shot.get_width() - size) / 2, (shot.get_height() - size) / 2, size, size))
	square.convert(Image.FORMAT_RGBA8)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_save_resized(square, 512, "icon.png")
	_save_resized(square, 192, "android_192.png")
	var adaptive := Image.create(432, 432, false, Image.FORMAT_RGBA8)
	adaptive.fill(BACKGROUND)
	var inner := square.duplicate() as Image
	var inner_size := roundi(432 * ADAPTIVE_SCALE)
	inner.resize(inner_size, inner_size, Image.INTERPOLATE_LANCZOS)
	adaptive.blit_rect(inner, Rect2i(0, 0, inner_size, inner_size), Vector2i((432 - inner_size) / 2, (432 - inner_size) / 2))
	adaptive.save_png(OUT_DIR + "android_foreground_432.png")
	var background := Image.create(432, 432, false, Image.FORMAT_RGBA8)
	background.fill(BACKGROUND)
	background.save_png(OUT_DIR + "android_background_432.png")
	print("ícones gravados em ", OUT_DIR)


func _save_resized(image: Image, size: int, file: String) -> void:
	var copy := image.duplicate() as Image
	copy.resize(size, size, Image.INTERPOLATE_LANCZOS)
	copy.save_png(OUT_DIR + file)
