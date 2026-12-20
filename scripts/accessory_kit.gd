class_name AccessoryKit
extends RefCounted
## Monta os adereços da loja (óculos, laço, chapéus, coroa) com peças simples
## e o material toon. As medidas estão no espaço do modelo da Paçoca (em pé,
## olhando para -Z); a Paçoca prende o resultado no osso da cabeça.
## Também monta o barquinho e a roldana da tirolesa dos trechos especiais.

const TOON := preload("res://materials/toon_carrot.tres")
const HEAD_TOP := Vector3(0.0, 1.1, -0.42) ## alto da cabeça, entre as orelhas
const EYE_HEIGHT := 0.965
const EYE_X := 0.15
const FACE_FRONT := -0.63 ## frente dos olhos
## Onde a cenoura fica na miniatura da largada turbo, ao lado da bandeira.
const START_FLAG_CARROT := Vector3(0.32, 0.25, 0.1)

static var _materials: Dictionary = {}


static func build(id: StringName) -> Node3D:
	var root := Node3D.new()
	root.name = "Accessory"
	match id:
		ShopCatalog.SUNGLASSES:
			_sunglasses(root)
		ShopCatalog.BOW:
			_bow(root)
		ShopCatalog.PARTY_HAT:
			_party_hat(root)
		ShopCatalog.STRAW_HAT:
			_straw_hat(root)
		ShopCatalog.FLOWER_CROWN:
			_flower_crown(root)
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


static func _sunglasses(root: Node3D) -> void:
	var frame := Color("#2A2230")
	var lens := Color("#3B3F7A")
	for side in [-1.0, 1.0]:
		var center := Vector3(side * EYE_X, EYE_HEIGHT, FACE_FRONT)
		add_mesh(root, cylinder(0.085, 0.085, 0.03, 20), frame, center, Vector3(PI / 2.0, 0.0, 0.0))
		add_mesh(root, cylinder(0.07, 0.07, 0.035, 20), lens, center + Vector3(0, 0, -0.004), Vector3(PI / 2.0, 0.0, 0.0))
		# haste indo para trás da orelha
		add_mesh(root, box(Vector3(0.02, 0.02, 0.2)), frame, Vector3(side * 0.24, EYE_HEIGHT + 0.01, FACE_FRONT + 0.1), Vector3(0.0, side * 0.5, 0.0))
	add_mesh(root, box(Vector3(0.1, 0.022, 0.022)), frame, Vector3(0.0, EYE_HEIGHT + 0.03, FACE_FRONT + 0.01))


static func _bow(root: Node3D) -> void:
	var pink := Color("#F25C9A")
	var center := HEAD_TOP + Vector3(-0.07, 0.03, -0.06)
	for side in [-1.0, 1.0]:
		# duas alças achatadas, abrindo para cima, e as pontinhas caindo
		add_mesh(root, sphere(0.06), pink, center + Vector3(side * 0.075, 0.012, 0.0), Vector3(0.0, 0.0, side * 0.35), Vector3(1.4, 1.0, 0.55))
		add_mesh(root, sphere(0.03), pink.darkened(0.08), center + Vector3(side * 0.04, -0.05, 0.0), Vector3(0.0, 0.0, -side * 0.5), Vector3(0.8, 1.6, 0.5))
	add_mesh(root, sphere(0.035), pink.darkened(0.15), center)


static func _party_hat(root: Node3D) -> void:
	var base := HEAD_TOP + Vector3(0.0, 0.02, 0.0)
	var colors := [Color("#4FB3E8"), Color("#FFD24A"), Color("#F25C9A")]
	var height := 0.36
	var bands := 3
	for i in bands:
		var t0 := float(i) / bands
		var t1 := float(i + 1) / bands
		var radius := 0.13
		add_mesh(root, cylinder(radius * (1.0 - t1), radius * (1.0 - t0), height / bands), colors[i % colors.size()],
			base + Vector3(0.0, height * (t0 + t1) / 2.0, 0.0))
	add_mesh(root, sphere(0.05), Color("#FFFFFF"), base + Vector3(0.0, height + 0.03, 0.0))


static func _straw_hat(root: Node3D) -> void:
	var straw := Color("#E8C46A")
	var base := HEAD_TOP + Vector3(0.0, 0.03, 0.02)
	var tilt := Vector3(-0.15, 0.0, 0.0)
	add_mesh(root, cylinder(0.34, 0.34, 0.025, 24), straw, base, tilt)
	add_mesh(root, cylinder(0.14, 0.17, 0.16, 20), straw.darkened(0.05), base + Vector3(0.0, 0.08, 0.012), tilt)
	add_mesh(root, cylinder(0.172, 0.172, 0.04, 20), Color("#D93F3F"), base + Vector3(0.0, 0.03, 0.004), tilt)


static func _flower_crown(root: Node3D) -> void:
	var colors := [Color("#B48CE0"), Color("#E58CC0"), Color("#FFFFFF"), Color("#9C7AD6"), Color("#F2A6CF")]
	var center := HEAD_TOP + Vector3(0.0, -0.02, -0.02)
	var count := 11
	for i in count:
		var angle := TAU * i / count
		var spot := center + Vector3(cos(angle) * 0.2, 0.0, sin(angle) * 0.17)
		add_mesh(root, sphere(0.05), colors[i % colors.size()], spot)
		add_mesh(root, sphere(0.022), Color("#FFE27A"), spot + Vector3(0.0, 0.04, 0.0))
	for i in 6:
		var angle := TAU * (i + 0.5) / 6.0
		add_mesh(root, sphere(0.035), Color("#5C9A45"), center + Vector3(cos(angle) * 0.21, -0.02, sin(angle) * 0.18), Vector3.ZERO, Vector3(1.0, 0.5, 1.6))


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
