class_name AccessoryKit
extends RefCounted
## Monta por código os objetos com o material toon: os adereços da loja (as
## formas ficam no Headwear; a Paçoca prende o resultado no osso da cabeça), o
## barquinho e a roldana dos trechos especiais e as miniaturas dos itens.

const TOON := preload("res://materials/toon_carrot.tres")
## Onde a cenoura fica na miniatura da largada turbo, ao lado da bandeira.
const START_FLAG_CARROT := Vector3(0.32, 0.25, 0.1)

static var _materials: Dictionary = {}


## Adereço da cabeça: uma malha só, com a cor nos vértices (ver Headwear).
static func build(id: StringName) -> Node3D:
	var root := Node3D.new()
	root.name = "Accessory"
	var mesh := Headwear.mesh(id)
	if mesh != null:
		add_mesh(root, mesh, Color.WHITE, Vector3.ZERO).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return root


static func material(color: Color) -> Material:
	var key := color.to_html()
	if not _materials.has(key):
		var mat := TOON.duplicate() as ShaderMaterial
		mat.set_shader_parameter("albedo", color)
		mat.set_shader_parameter("specular_amount", 0.2)
		_materials[key] = mat
	return _materials[key]


static func add_mesh(parent: Node3D, mesh: Mesh, color: Color, position: Vector3, rotation: Vector3 = Vector3.ZERO, scale: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material(color)
	instance.position = position
	instance.rotation = rotation
	instance.scale = scale
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


static func cylinder(top: float, bottom: float, height: float, sides: int = 16) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	return mesh


static func sphere(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	return mesh


static func box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


## Barquinho do canal: casco vermelho e branco, os pés da Paçoca no convés (y = 0).
static func build_boat() -> Node3D:
	var root := Node3D.new()
	root.name = "Boat"
	var red := Color("#D9483B")
	var white := Color("#F4F1EA")
	add_mesh(root, box(Vector3(1.1, 0.32, 1.9)), red, Vector3(0.0, -0.18, 0.05))
	# proa: prisma deitado apontando para a frente (-Z)
	var bow := PrismMesh.new()
	bow.size = Vector3(1.1, 0.7, 0.32)
	add_mesh(root, bow, red, Vector3(0.0, -0.18, -1.15), Vector3(PI / 2.0, 0.0, 0.0))
	add_mesh(root, box(Vector3(1.16, 0.08, 1.96)), white, Vector3(0.0, -0.02, 0.05))
	add_mesh(root, box(Vector3(0.9, 0.04, 1.6)), Color("#B07A48"), Vector3(0.0, -0.01, 0.1))
	return root


## Roldana da tirolesa: rodinha no cabo e a alça que a Paçoca morde.
static func build_pulley(hang: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Pulley"
	var metal := Color("#9AA3AD")
	add_mesh(root, cylinder(0.12, 0.12, 0.06, 16), metal, Vector3(0.0, hang, 0.0), Vector3(PI / 2.0, 0.0, 0.0))
	add_mesh(root, box(Vector3(0.05, 0.5, 0.05)), Color("#E8C46A"), Vector3(0.0, hang - 0.3, 0.0))
	add_mesh(root, box(Vector3(0.36, 0.06, 0.06)), Color("#FF9F1C"), Vector3(0.0, hang - 0.56, 0.0))
	return root


## Patinete da loja (miniatura do item que aguenta uma batida).
static func build_scooter() -> Node3D:
	var root := Node3D.new()
	root.name = "Scooter"
	var body := Color("#4FB3E8")
	var dark := Color("#2A2230")
	var grip := Color("#FF9F1C")
	add_mesh(root, box(Vector3(0.24, 0.07, 0.7)), body, Vector3(0.0, 0.13, 0.0))
	for z in [-0.33, 0.33]:
		add_mesh(root, cylinder(0.11, 0.11, 0.09, 18), dark, Vector3(0.0, 0.11, z), Vector3(0.0, 0.0, PI / 2.0))
		add_mesh(root, cylinder(0.05, 0.05, 0.095, 12), Color("#E6E9EE"), Vector3(0.0, 0.11, z), Vector3(0.0, 0.0, PI / 2.0))
	# coluna inclinada até o guidão
	add_mesh(root, cylinder(0.045, 0.045, 0.7, 10), body.darkened(0.1), Vector3(0.0, 0.47, -0.38), Vector3(-0.12, 0.0, 0.0))
	add_mesh(root, cylinder(0.035, 0.035, 0.4, 10), dark, Vector3(0.0, 0.82, -0.42), Vector3(0.0, 0.0, PI / 2.0))
	for side in [-1.0, 1.0]:
		add_mesh(root, cylinder(0.05, 0.05, 0.12, 10), grip, Vector3(side * 0.2, 0.82, -0.42), Vector3(0.0, 0.0, PI / 2.0))
	return root


## Bandeira quadriculada de largada (miniatura da largada turbo).
static func build_start_flag() -> Node3D:
	var root := Node3D.new()
	root.name = "StartFlag"
	var cell := 0.09
	add_mesh(root, cylinder(0.02, 0.02, 0.9, 10), Color("#8A5A3C"), Vector3(-0.2, 0.45, 0.0))
	for row in 3:
		for column in 4:
			var color := Color("#2A2230") if (row + column) % 2 == 0 else Color("#FFFFFF")
			add_mesh(root, box(Vector3(cell, cell, 0.02)), color, Vector3(-0.2 + cell * (column + 0.5), 0.86 - cell * (row + 0.5), 0.0))
	return root
