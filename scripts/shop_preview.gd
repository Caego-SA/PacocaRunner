class_name ShopPreview
extends RefCounted
## Miniaturas 3D da loja: cada item (ímã, cenoura, biscoito, patinete,
## largada turbo e adereços) desenhado num SubViewport próprio, com o mesmo
## material toon do jogo. Renderiza uma vez só (não gasta quadro a quadro).

const MAGNET_SCENE := preload("res://scenes/Magnet.tscn")
const LIGHT_ROTATION := Vector3(-50.0, -35.0, 0.0) ## graus, sol de cima e da esquerda
const CAMERA_PITCH := -18.0 ## graus, câmera olhando um pouco de cima
const CAMERA_YAW := 25.0 ## graus, de três quartos
const CAMERA_FOV := 30.0
const FIT_MARGIN := 1.15 ## folga em volta do objeto
## Os adereços são largos e baixos: a esfera em volta sobra, então chegam mais perto.
const ACCESSORY_FIT_MARGIN := 0.86
## Giro extra (graus) para cada adereço aparecer do melhor lado; o resto fica de pé.
const ACCESSORY_PITCH := {
	ShopCatalog.SUNGLASSES: -6.0,
	ShopCatalog.STRAW_HAT: 6.0,
	ShopCatalog.WITCH_HAT: 10.0,
	ShopCatalog.FLOWER_CROWN: -16.0,
}
const RENDER_SCALE := 2 ## pixels a mais para a miniatura ficar lisa


## Quadro com a miniatura do item `id`, de `size` pixels de lado.
static func build(id: StringName, size: float) -> SubViewportContainer:
	var container := SubViewportContainer.new()
	container.custom_minimum_size = Vector2(size, size)
	container.stretch = true
	container.stretch_shrink = 1
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	viewport.size = Vector2i(int(size) * RENDER_SCALE, int(size) * RENDER_SCALE)
	container.add_child(viewport)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = LIGHT_ROTATION
	viewport.add_child(light)
	var camera := Camera3D.new()
	camera.fov = CAMERA_FOV
	viewport.add_child(camera)
	var model := _model(id)
	var margin := ACCESSORY_FIT_MARGIN if ShopCatalog.kind_of(id) == ShopCatalog.Kind.ACCESSORY else FIT_MARGIN
	model.ready.connect(_fit.bind(model, camera, viewport, margin))
	viewport.add_child(model)
	return container


## Monta o objeto de cada item.
static func _model(id: StringName) -> Node3D:
	match id:
		ShopCatalog.MAGNET_UPGRADE:
			var magnet := MAGNET_SCENE.instantiate() as Node3D
			magnet.process_mode = Node.PROCESS_MODE_DISABLED
			(magnet as Area3D).monitorable = false
			return magnet
		ShopCatalog.CARROT_UPGRADE:
			return _prop(SceneryKit.CARROT, Vector3(0.0, 0.0, deg_to_rad(-30.0)))
		ShopCatalog.COIN_UPGRADE:
			return _prop(SceneryKit.COIN, Vector3(0.0, deg_to_rad(-20.0), 0.0))
		ShopCatalog.SHIELD_ITEM:
			return AccessoryKit.build_scooter()
		ShopCatalog.TURBO_START_ITEM:
			var root := AccessoryKit.build_start_flag()
			var carrot := _prop(SceneryKit.CARROT, Vector3(0.0, 0.0, deg_to_rad(-35.0)))
			carrot.position = AccessoryKit.START_FLAG_CARROT
			root.add_child(carrot)
			return root
	# adereços olham para -Z como a Paçoca: vira para a câmera
	var accessory := AccessoryKit.build(id)
	accessory.rotation = Vector3(deg_to_rad(ACCESSORY_PITCH.get(id, 0.0)), PI, 0.0)
	return accessory


static func _prop(mesh_name: StringName, rotation: Vector3) -> Node3D:
	var root := Node3D.new()
	var mesh := MeshInstance3D.new()
	mesh.mesh = SceneryKit.mesh(mesh_name)
	mesh.material_override = SceneryKit.MATERIAL_PROP
	mesh.rotation = rotation
	root.add_child(mesh)
	return root


## Aponta a câmera para o meio do objeto, longe o bastante para ele caber.
static func _fit(model: Node3D, camera: Camera3D, viewport: SubViewport, margin: float) -> void:
	var bounds := _bounds(model)
	var radius := bounds.size.length() / 2.0 * margin
	var distance := radius / sin(deg_to_rad(CAMERA_FOV) / 2.0)
	var direction := Basis.from_euler(Vector3(deg_to_rad(CAMERA_PITCH), deg_to_rad(CAMERA_YAW), 0.0)) * Vector3.BACK
	var center := bounds.get_center()
	camera.look_at_from_position(center + direction * distance, center)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


static func _bounds(model: Node3D) -> AABB:
	var bounds := AABB()
	var first := true
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh == null:
			continue
		var box := mesh_node.global_transform * mesh_node.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	return bounds
