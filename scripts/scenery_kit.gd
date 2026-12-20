class_name SceneryKit
extends RefCounted
## Peças do cenário (calçadão do rio, floresta e centro da cidade), geradas por tools/blender/build_scenery.py.
## O .glb é aberto uma vez só; as pistas e o fundo pedem as malhas pelo nome.

const SCENE := preload("res://assets/models/scenery.glb")
## Material toon que lê a cor pintada nos vértices de cada peça.
const MATERIAL := preload("res://materials/toon_scenery.tres")

const FENCE := &"Fence"
const HYDRANGEA := &"Hydrangea"
const HYDRANGEA_PINK := &"HydrangeaPink"
const LAMP_POST := &"LampPost"
const PALM := &"Palm"
const TREE := &"Tree"
const HOUSE := &"House"
const HOUSE_SMALL := &"HouseSmall"
const CHURCH := &"Church"
const BRIDGE := &"Bridge"
const HILLS := &"Hills"
# Floresta (cenário 2)
const FOREST_TREE := &"ForestTree"
const FOREST_TREE_TALL := &"ForestTreeTall"
const ARAUCARIA := &"Araucaria"
const FERN := &"Fern"
const ROCK_SMALL := &"RockSmall"
const BOULDER := &"Boulder"
const TREE_WALL := &"TreeWall" ## mata fechada no fundo da curva fechada
const WOOD_ARROW := &"WoodArrow" ## seta de madeira apontando para +X
const FOREST_GATE := &"ForestGate"
const MOUNTAINS := &"Mountains"
# Centro da cidade à noite (cenário 3). Janelas, postes e letreiros acendem
# pelo alfa da cor dos vértices (glow_strength do toon).
const CITY_SHOP := &"CityShop"
const CITY_BLOCK := &"CityBlock" ## também fecha o fundo da curva fechada
const CITY_TOWER_SLIM := &"CityTowerSlim"
const CITY_OFFICE := &"CityOffice"
const CITY_TOWER := &"CityTower"
const CITY_LAMP := &"CityLamp"
const CITY_PLANTER := &"CityPlanter"
const BUS_STOP := &"BusStop"
const CITY_GATE := &"CityGate"
const SKYLINE := &"Skyline"
## Largura (ao longo da rua) e fundo de cada prédio, do build_scenery.py.
const CITY_BUILDING_SIZE := {
	CITY_SHOP: Vector2(9.0, 8.0),
	CITY_BLOCK: Vector2(12.0, 10.0),
	CITY_TOWER_SLIM: Vector2(8.0, 8.0),
	CITY_OFFICE: Vector2(11.0, 9.0),
	CITY_TOWER: Vector2(10.0, 10.0),
}
## Objetos da corrida (base no chão, do tamanho da colisão do obstacle.gd)
const CRATE := &"Crate"
const DUMPSTER := &"Dumpster" ## o caixote do centro da cidade (mesma colisão)
const BARRIER := &"Barrier"
const AWNING := &"Awning"
const FRUIT_CART := &"FruitCart"
## Moldura de madeira do portão do desafio (a placa e a letra são do gate.gd)
const GATE_FRAME := &"GateFrame"
## Coletáveis (centro na origem); usam o material brilhante MATERIAL_PROP
const COIN := &"Coin"
const CARROT := &"Carrot"
const MATERIAL_PROP := preload("res://materials/toon_prop.tres")

const FENCE_LENGTH := 2.5 ## comprimento de um lance de cerca
const HOUSE_WIDTH := 8.0
const HOUSE_DEPTH := 6.0

static var _meshes: Dictionary = {}


static func mesh(mesh_name: StringName) -> Mesh:
	if _meshes.is_empty():
		var root := SCENE.instantiate()
		for child in root.find_children("*", "MeshInstance3D", true, false):
			var found := (child as MeshInstance3D).mesh
			for surface in found.get_surface_count():
				found.surface_set_material(surface, MATERIAL)
			_meshes[StringName(child.name)] = found
		root.free()
	return _meshes.get(mesh_name)


## Uma MultiMeshInstance3D com todas as cópias de uma peça (uma chamada de desenho).
static func multimesh(mesh_name: StringName, transforms: Array[Transform3D]) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh(mesh_name)
	multi.instance_count = transforms.size()
	for i in transforms.size():
		multi.set_instance_transform(i, transforms[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multi
	return instance
