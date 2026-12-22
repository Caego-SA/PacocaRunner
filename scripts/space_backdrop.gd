class_name SpaceBackdrop
extends Node3D
## Fundo da fase secreta: nebulosas, estrelas por todos os lados e planetas
## coloridos. O Backdrop liga, desliga e leva junto com a Paçoca.

const NEBULA_SHADER := preload("res://shaders/nebula.gdshader")
const PLANET_SHADER := preload("res://shaders/planet.gdshader")
const NEBULA_RADIUS := 460.0
const NEBULA_SEGMENTS := 96
const PLANET_DISTANCE := 330.0
## Direção (a pista começa para -Z), raio, cores e anel de cada planeta.
const PLANETS: Array[Dictionary] = [
	{"direction": Vector3(-0.42, 0.42, -1.0), "radius": 48.0, "a": Color("#FF9A4D"), "b": Color("#F2407F"), "ring": Color("#FFD27A")},
	{"direction": Vector3(0.75, 0.2, -1.0), "radius": 24.0, "a": Color("#35E0D0"), "b": Color("#2F6BE8"), "ring": Color.TRANSPARENT},
	{"direction": Vector3(1.0, 0.65, 0.1), "radius": 38.0, "a": Color("#B77CFF"), "b": Color("#5B3BE0"), "ring": Color("#7CF5FF")},
	{"direction": Vector3(-1.0, -0.25, -0.2), "radius": 30.0, "a": Color("#C8F560"), "b": Color("#2FB36B"), "ring": Color.TRANSPARENT},
	{"direction": Vector3(0.15, -0.75, -0.8), "radius": 34.0, "a": Color("#FF6FB1"), "b": Color("#8C3BD9"), "ring": Color.TRANSPARENT},
]
const RING_TILT := Vector3(0.45, 0.0, 0.35)


func _init() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = NEBULA_RADIUS
	sphere.height = NEBULA_RADIUS * 2.0
	sphere.radial_segments = NEBULA_SEGMENTS
	sphere.rings = NEBULA_SEGMENTS / 2
	var nebula := ShaderMaterial.new()
	nebula.shader = NEBULA_SHADER
	_add(sphere, nebula, Transform3D.IDENTITY)
	for planet in PLANETS:
		_add_planet(planet)


func _add_planet(planet: Dictionary) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = planet.radius
	sphere.height = planet.radius * 2.0
	sphere.radial_segments = 40
	sphere.rings = 20
	var material := ShaderMaterial.new()
	material.shader = PLANET_SHADER
	material.set_shader_parameter("color_a", planet.a)
	material.set_shader_parameter("color_b", planet.b)
	var direction: Vector3 = planet.direction
	var place := Transform3D(Basis.from_euler(RING_TILT), direction.normalized() * PLANET_DISTANCE)
	_add(sphere, material, place)
	var ring_color: Color = planet.ring
	if ring_color.a <= 0.0:
		return
	var torus := TorusMesh.new()
	torus.inner_radius = planet.radius * 1.35
	torus.outer_radius = planet.radius * 1.9
	torus.rings = 56
	torus.ring_segments = 8
	var ring_material := SpaceTrack.neon_material(ring_color, 1.0)
	ring_material.disable_fog = true
	# anel achatado como um disco
	_add(torus, ring_material, place * Transform3D(Basis.from_scale(Vector3(1.0, 0.06, 1.0)), Vector3.ZERO))


func _add(mesh: Mesh, material: Material, place: Transform3D) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.transform = place
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
