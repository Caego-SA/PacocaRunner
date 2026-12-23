class_name Headwear
extends RefCounted
## Adereços da cabeça da Paçoca (óculos, laço, chapéus, coroa), cada um numa
## malha só. As medidas estão no espaço do modelo em repouso (olhando para -Z)
## e seguem a superfície da cabeça do pacoca.glb: se o modelo mudar, confira
## de novo o encaixe em volta das orelhas e dos olhos.

## Chapéus: assentam no alto da cabeça, que entra na copa, inclinados para trás.
const HAT_SEAT := Vector3(0.0, 1.085, -0.43)
const HAT_TILT := 0.08
const CROWN_LEAN := 0.08 ## o cone da bruxa inclina mais um pouco que a aba
const CROWN_DEPTH := 1.14 ## a copa é mais comprida que larga, como a cabeça
## Entre as orelhas a copa estreita até esta meia largura, para não atravessá-las:
## começa a apertar em EAR_PINCH.x e termina em EAR_PINCH.y (Z a partir do meio).
const EAR_GAP := 0.078
const EAR_PINCH := Vector2(-0.085, -0.02)
const EAR_TOP := Vector2(0.2, 0.27) ## daqui para cima a copa passa por cima das orelhas
const BRIM_NAPE := 0.03 ## quanto a aba sobe até a copa, atrás, para cobrir o alto da cabeça
## Orelhas na altura da aba (lado direito, no espaço do chapéu): a aba tem um
## furo com debrum para cada uma.
const EAR_HOLE := Vector2(0.158, 0.05)
const EAR_HOLE_SIZE := Vector2(0.1, 0.05)
const EAR_HOLE_YAW := 0.48
const EAR_TRIM := 0.011

## Óculos: um pouco à frente dos olhos, virados para fora como eles.
const LENS_CENTER := Vector3(0.143, 0.925, -0.648)
const LENS_SIZE := Vector2(0.104, 0.086)
const LENS_YAW := 0.2
const LENS_SQUARE := 2.7 ## 2 = oval, maior = mais quadrada

## Capacete de astronauta: bolha de vidro em volta da cabeça inteira, com as orelhas.
const HELMET_CENTER := Vector3(0.0, 1.06, -0.47)
const HELMET_RADIUS := 0.37
const HELMET_COLLAR := 0.72 ## a gola fica a esta fração do raio abaixo do meio
const HELMET_WHITE := Color("#F4F1FA")
const HELMET_GRAY := Color("#B9B4D6")

const STRAW := Color("#EBC76C")
const STRAW_DARK := Color("#CF9F47")
const RIBBON_RED := Color("#D93F3F")
const WITCH := Color("#6B45B8")
const WITCH_DARK := Color("#4A2D8A")
const WITCH_BAND := Color("#FF9F1C")
const GOLD := Color("#FFD24A")
const PINK := Color("#F25C9A")
const PINK_DARK := Color("#C93A78")
const LEAF := Color("#5C9A45")
const LEAF_DARK := Color("#41783A")
const FRAME := Color("#2A2230")

static var _meshes: Dictionary = {}


## Malha do adereço `id` (montada uma vez e guardada), ou null se não existir.
static func mesh(id: StringName) -> ArrayMesh:
	if not _meshes.has(id):
		var sculptor := MeshSculptor.new()
		match id:
			ShopCatalog.SUNGLASSES:
				_sunglasses(sculptor)
			ShopCatalog.BOW:
				_bow(sculptor)
			ShopCatalog.PARTY_HAT:
				_party_hat(sculptor)
			ShopCatalog.STRAW_HAT:
				_straw_hat(sculptor)
			ShopCatalog.WITCH_HAT:
				_witch_hat(sculptor)
			ShopCatalog.FLOWER_CROWN:
				_flower_crown(sculptor)
			ShopCatalog.ASTRONAUT_HELMET:
				_astronaut_helmet(sculptor)
			_:
				return null
		_meshes[id] = sculptor.commit()
	return _meshes[id]


# --- Óculos escuros ---

static func _sunglasses(s: MeshSculptor) -> void:
	var lens_top := Color("#33285E")
	var lens_bottom := Color("#F2784B")
	for side: float in [-1.0, 1.0]:
		var pose := Transform3D(Basis(Vector3.UP, -side * LENS_YAW), Vector3(side * LENS_CENTER.x, LENS_CENTER.y, LENS_CENTER.z))
		s.transform = pose
		# lente abaulada com degradê de pôr do sol
		s.surface(5, 28, func(u: float, v: float) -> Vector3:
			var edge := _lens_edge(v, side) * u
			return Vector3(edge.x, edge.y, -0.016 * (1.0 - u * u)),
			func(u: float, v: float) -> Color:
				var height := _lens_edge(v, side).y * u / LENS_SIZE.y
				return lens_top.lerp(lens_bottom, smoothstep(0.35, -1.0, height)))
		var rim := PackedVector3Array()
		for i in 28:
			var edge := _lens_edge(i / 28.0, side)
			rim.append(Vector3(edge.x, edge.y, 0.0))
		s.tube(rim, 0.0125, MeshSculptor.flat(FRAME), true, 8)
		# dois risquinhos de brilho
		for glint: Array in [[-0.04, 0.034, 0.0055], [-0.018, 0.022, 0.0035]]:
			var x: float = glint[0]
			var reach: float = glint[1]
			s.tube(PackedVector3Array([Vector3(x - reach * 0.5, 0.022 - reach * 0.6, -0.013), Vector3(x + reach * 0.5, 0.022 + reach * 0.6, -0.013)]),
				glint[2], MeshSculptor.flat(Color("#FFF6E6")))
		# haste rente à cabeça, com a ponta caindo atrás da orelha
		s.transform = Transform3D.IDENTITY
		var hinge := pose * Vector3(side * LENS_SIZE.x, 0.035, 0.0)
		s.blob(hinge, Vector3(0.016, 0.018, 0.016), GOLD, 5, 8)
		s.tube(PackedVector3Array([hinge, Vector3(side * 0.247, 0.965, -0.58), Vector3(side * 0.236, 0.975, -0.48),
			Vector3(side * 0.232, 0.985, -0.38), Vector3(side * 0.212, 0.975, -0.31), Vector3(side * 0.19, 0.94, -0.275)]),
			0.0105, MeshSculptor.flat(FRAME))
	# ponte arqueada por cima do focinho
	s.tube(PackedVector3Array([Vector3(-0.05, 0.945, -0.665), Vector3(-0.025, 0.96, -0.672), Vector3(0.0, 0.964, -0.674),
		Vector3(0.025, 0.96, -0.672), Vector3(0.05, 0.945, -0.665)]), 0.0115, MeshSculptor.flat(FRAME))


## Contorno da lente: oval meio quadrado, com o canto de fora puxado para cima.
static func _lens_edge(v: float, side: float) -> Vector2:
	var c := cos(TAU * v)
	var n := sin(TAU * v)
	var power := 2.0 / LENS_SQUARE
	var edge := Vector2(signf(c) * pow(absf(c), power), signf(n) * pow(absf(n), power))
	var outward := edge.x * side
	edge.y += 0.14 * maxf(outward, 0.0) * maxf(edge.y, 0.0)
	edge.x *= 1.0 + 0.06 * edge.y
	return edge * LENS_SIZE


# --- Laço ---

static func _bow(s: MeshSculptor) -> void:
	var seat := Transform3D(Basis(Vector3.RIGHT, 0.14), Vector3(0.0, 1.165, -0.475))
	for side: float in [-1.0, 1.0]:
		s.transform = seat * Transform3D(Basis(Vector3.BACK, side * 0.28) * Basis(Vector3.UP, side * 0.12), Vector3.ZERO)
		# alça cheia: estreita no nó, larga na ponta, com pregas saindo do nó
		s.surface(12, 20, func(u: float, v: float) -> Vector3:
			var angle := TAU * v
			var open := pow(sin(PI * pow(u, 1.45) * 0.93 + 0.07 * PI * (1.0 - u)), 0.75) if u < 1.0 else 0.0
			var pleat := 1.0 + 0.1 * cos(angle * 5.0) * (1.0 - u)
			return Vector3(side * u * 0.185, sin(angle) * 0.088 * open * pleat, cos(angle) * 0.046 * open * pleat),
			func(u: float, _v: float) -> Color: return PINK_DARK.lerp(PINK, smoothstep(0.0, 0.45, u)))
		# bolinhas brancas da bandana, na frente e atrás
		for dot: Vector2 in [Vector2(0.085, 0.034), Vector2(0.135, -0.004), Vector2(0.083, -0.032)]:
			for face: float in [-1.0, 1.0]:
				s.blob(Vector3(side * dot.x, dot.y, face * 0.039), Vector3(0.0115, 0.0115, 0.008), Color.WHITE, 4, 8)
		# ponta da fita caindo para trás, entre as orelhas, visível na corrida
		s.transform = Transform3D.IDENTITY
		var ribbon := PackedVector3Array([Vector3(side * 0.012, 1.155, -0.45), Vector3(side * 0.03, 1.168, -0.38),
			Vector3(side * 0.046, 1.118, -0.31), Vector3(side * 0.066, 1.03, -0.262), Vector3(side * 0.088, 0.935, -0.232)])
		_ribbon(s, ribbon, 0.02, 0.042, PINK_DARK, PINK)
	s.transform = seat
	s.blob(Vector3.ZERO, Vector3(0.034, 0.042, 0.05), PINK_DARK, 8, 12)


## Fita chata que alarga até a ponta, cortada em V.
static func _ribbon(s: MeshSculptor, path: PackedVector3Array, start: float, end: float, from: Color, to: Color) -> void:
	var rows := path.size() - 1
	s.surface(rows, 8, func(u: float, v: float) -> Vector3:
		var index := roundi(u * rows)
		var along := (path[mini(index + 1, rows)] - path[maxi(index - 1, 0)]).normalized()
		var across := (Vector3.RIGHT - along * along.x).normalized()
		var x := cos(TAU * v)
		var spot := path[index] + across * x * lerpf(start, end, u) + across.cross(along) * sin(TAU * v) * 0.007
		if index == rows:
			spot += along * (absf(x) - 0.5) * 0.045
		return spot,
		func(u: float, _v: float) -> Color: return from.lerp(to, u))


# --- Chapéu de festa ---

static func _party_hat(s: MeshSculptor) -> void:
	var height := 0.36
	var radius := 0.118
	var stripes := [Color("#4FB3E8"), Color("#FFFFFF"), Color("#FFD24A"), Color("#F25C9A")]
	s.transform = Transform3D(Basis(Vector3.BACK, -0.1) * Basis(Vector3.RIGHT, 0.12), Vector3(0.0, 1.075, -0.43))
	# listras em espiral: a cor sobe junto com o giro
	s.surface(16, 32, func(u: float, v: float) -> Vector3:
		var angle := TAU * (v + u * 0.5)
		var ring := radius * (1.0 - u * 0.97)
		return _between_ears(Vector3(cos(angle) * ring, u * height, sin(angle) * ring * CROWN_DEPTH)),
		func(_u: float, v: float) -> Color: return stripes[int(v * 8.0) % stripes.size()])
	# babado na barra
	s.surface(10, 48, func(u: float, v: float) -> Vector3:
		var angle := TAU * v
		var wave := sin(angle * 12.0)
		var ring := radius + 0.008 + cos(TAU * u) * 0.021
		return _between_ears(Vector3(cos(angle) * ring, 0.012 + sin(TAU * u) * 0.014 + wave * 0.011 * (0.5 + 0.5 * cos(TAU * u)), sin(angle) * ring * CROWN_DEPTH)),
		func(_u: float, _v: float) -> Color: return PINK)
	# pompom felpudo
	_pompom(s, Vector3(0.0, height + 0.02, 0.0), 0.05, Color("#FFF3D6"), GOLD)


static func _pompom(s: MeshSculptor, center: Vector3, radius: float, light: Color, dark: Color) -> void:
	s.blob(center, Vector3.ONE * radius * 0.85, dark, 6, 10)
	var tufts := 22
	for i in tufts:
		# pontos espalhados por igual na bola (espiral de Fibonacci)
		var y := 1.0 - 2.0 * (i + 0.5) / tufts
		var angle := i * PI * (3.0 - sqrt(5.0))
		var ring := sqrt(1.0 - y * y)
		var direction := Vector3(cos(angle) * ring, y, sin(angle) * ring)
		s.blob(center + direction * radius * 0.72, Vector3.ONE * radius * 0.42, light, 4, 6)


# --- Chapéus de aba ---

static func _hat_seat() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, HAT_TILT), HAT_SEAT)


## Aperta para EAR_GAP o que passaria por dentro das orelhas (espaço da copa).
static func _between_ears(spot: Vector3) -> Vector3:
	var free := maxf(1.0 - smoothstep(EAR_PINCH.x, EAR_PINCH.y, spot.z), smoothstep(EAR_TOP.x, EAR_TOP.y, spot.y))
	var limit := lerpf(EAR_GAP, 0.3, free)
	spot.x = clampf(spot.x, -limit, limit)
	return spot


## Torneado oval da copa, apertado entre as orelhas.
static func _crown(s: MeshSculptor, profile: PackedVector2Array, cols: int, color: Callable) -> void:
	var rows := profile.size() - 1
	s.surface(rows, cols, func(u: float, v: float) -> Vector3:
		var ring := profile[roundi(u * rows)]
		var angle := TAU * v
		return _between_ears(Vector3(cos(angle) * ring.x, ring.y, sin(angle) * ring.x * CROWN_DEPTH)), color)


## Subida da aba junto da copa, só atrás.
static func _nape(angle: float, t: float) -> float:
	return BRIM_NAPE * (0.5 + 0.5 * sin(angle)) * (1.0 - smoothstep(0.38, 0.75, t))


## Aba com espessura: `lift(angle, t)` dá a altura do meio (t = 0) à beira (t = 1).
static func _brim(s: MeshSculptor, size: Vector2, lift: Callable, color: Callable) -> void:
	var rows := 14
	var half := rows / 2
	s.surface(rows, 48, func(u: float, v: float) -> Vector3:
		var row := roundi(u * rows)
		var t := 1.0 - absf(row - half) / float(half)
		var angle := TAU * v
		var thickness := 0.009 * (1.0 if row > half else -1.0) * (0.0 if row == half else 1.0)
		return Vector3(cos(angle) * size.x * t, (lift.call(angle, t) as float) + thickness, sin(angle) * size.y * t), color)


## Furos das orelhas: fundo escuro e debrum acompanhando a altura da aba.
static func _ear_holes(s: MeshSculptor, size: Vector2, lift: Callable, trim: Color, inside: Color) -> void:
	for side: float in [-1.0, 1.0]:
		var rim := PackedVector3Array()
		for i in 24:
			var local := Vector2.from_angle(TAU * i / 24.0) * EAR_HOLE_SIZE
			local = local.rotated(EAR_HOLE_YAW)
			var spot := Vector3(side * (EAR_HOLE.x + local.x), 0.0, EAR_HOLE.y + local.y)
			var flat_spot := Vector2(spot.x, spot.z) / size
			spot.y = (lift.call(flat_spot.angle(), minf(flat_spot.length(), 1.0)) as float) + 0.011
			rim.append(spot)
		var middle := Vector3.ZERO
		for spot in rim:
			middle += spot / rim.size()
		s.surface(3, 24, func(u: float, v: float) -> Vector3:
			return middle.lerp(rim[roundi(v * 24.0) % 24], u) + Vector3(0.0, 0.004 * (1.0 - u), 0.0), MeshSculptor.flat(inside))
		s.tube(rim, EAR_TRIM, MeshSculptor.flat(trim), true)


static func _straw_hat(s: MeshSculptor) -> void:
	var size := Vector2(0.335, 0.31)
	s.transform = _hat_seat()
	# aba levemente ondulada, dobrada para cima na beira
	var lift := func(angle: float, t: float) -> float:
		return -0.05 * t * t * absf(cos(angle)) + 0.05 * pow(t, 5.0) + 0.008 * sin(angle * 5.0) * t * t + _nape(angle, t)
	var weave := func(u: float, v: float) -> Color:
		var ring := int(absf(u - 0.5) * 14.0)
		var strand := int(v * 48.0)
		return STRAW.lerp(STRAW_DARK, 0.32 if (ring + strand) % 2 == 0 else 0.08)
	_brim(s, size, lift, weave)
	var edge := PackedVector3Array()
	for i in 48:
		var angle := TAU * i / 48.0
		edge.append(Vector3(cos(angle) * size.x, lift.call(angle, 1.0), sin(angle) * size.y))
	s.tube(edge, 0.013, MeshSculptor.flat(STRAW_DARK), true)
	_ear_holes(s, size, lift, RIBBON_RED, STRAW_DARK.darkened(0.45))
	# copa com um vinco no alto
	var profile := PackedVector2Array([Vector2(0.128, -0.035), Vector2(0.126, 0.03), Vector2(0.122, 0.06), Vector2(0.118, 0.09), Vector2(0.113, 0.12),
		Vector2(0.106, 0.145), Vector2(0.092, 0.163), Vector2(0.068, 0.17), Vector2(0.036, 0.164), Vector2(0.0, 0.158)])
	var rows := profile.size() - 1
	_crown(s, profile, 32, func(u: float, v: float) -> Color:
		if u * rows < 1.0:
			return STRAW_DARK.darkened(0.25) # carneira, por baixo da aba
		return STRAW.lerp(STRAW_DARK, 0.32 if (int(u * rows) + int(v * 32.0)) % 2 == 0 else 0.08))
	# fita vermelha com friso claro e uma florzinha
	_crown(s, PackedVector2Array([Vector2(0.126, 0.004), Vector2(0.134, 0.01), Vector2(0.131, 0.062), Vector2(0.122, 0.066)]), 32, MeshSculptor.flat(RIBBON_RED))
	_crown(s, PackedVector2Array([Vector2(0.131, 0.036), Vector2(0.1355, 0.038), Vector2(0.1345, 0.046), Vector2(0.13, 0.048)]), 32, MeshSculptor.flat(Color("#FFE9C4")))
	s.transform = s.transform * Transform3D(Basis(Vector3.UP, 0.75) * Basis(Vector3.RIGHT, -PI / 2.0), Basis(Vector3.UP, 0.75) * Vector3(0.0, 0.035, -0.146))
	_daisy(s, 0.05, Color.WHITE, GOLD)


static func _witch_hat(s: MeshSculptor) -> void:
	var size := Vector2(0.36, 0.315)
	s.transform = _hat_seat()
	# aba larga e mole, com ondas
	var lift := func(angle: float, t: float) -> float:
		return -0.045 * t * t * absf(cos(angle)) + t * t * 0.02 * sin(angle * 3.0 + 0.6) + 0.02 * pow(t, 4.0) + _nape(angle, t)
	_brim(s, size, lift, func(u: float, _v: float) -> Color:
		return WITCH_DARK if u < 0.5 else WITCH.lerp(WITCH_DARK, 0.35 * (1.0 - absf(u - 0.5) * 2.0)))
	var edge := PackedVector3Array()
	for i in 48:
		var angle := TAU * i / 48.0
		edge.append(Vector3(cos(angle) * size.x, lift.call(angle, 1.0), sin(angle) * size.y))
	s.tube(edge, 0.012, MeshSculptor.flat(WITCH_BAND), true)
	_ear_holes(s, size, lift, WITCH_BAND, WITCH_DARK.darkened(0.5))
	# cone amassado: sobe, dobra e a ponta cai para o lado
	s.transform = _hat_seat() * Transform3D(Basis(Vector3.RIGHT, CROWN_LEAN), Vector3.ZERO)
	var spine := func(u: float) -> Vector3:
		var bend := smoothstep(0.45, 1.0, u)
		return Vector3(0.17 * bend * bend, 0.43 * u - 0.12 * bend * bend, 0.05 * u + 0.05 * bend)
	s.surface(22, 28, func(u: float, v: float) -> Vector3:
		var center: Vector3 = spine.call(u)
		var along := ((spine.call(minf(u + 0.02, 1.0)) as Vector3) - (spine.call(maxf(u - 0.02, 0.0)) as Vector3)).normalized()
		var side := (Vector3.RIGHT - along * along.x).normalized()
		# dobras: o raio aperta em dois lugares, como pano amassado
		var fold := 1.0 - 0.13 * exp(-pow((u - 0.42) / 0.05, 2.0)) - 0.16 * exp(-pow((u - 0.68) / 0.05, 2.0))
		var ring := (0.127 * pow(1.0 - u, 0.85) + 0.006) * fold if u < 1.0 else 0.0
		return _between_ears(center + (side * cos(TAU * v) + side.cross(along) * sin(TAU * v) * CROWN_DEPTH) * ring + Vector3(0.0, -0.045 * (1.0 - u), 0.0)),
		func(u: float, _v: float) -> Color: return WITCH_DARK.lerp(WITCH, smoothstep(0.0, 0.5, u)))
	# faixa laranja com fivela dourada
	_crown(s, PackedVector2Array([Vector2(0.12, 0.002), Vector2(0.132, 0.008), Vector2(0.119, 0.066), Vector2(0.106, 0.07)]), 28, MeshSculptor.flat(WITCH_BAND))
	var buckle := PackedVector3Array()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 0), Vector2(-1, 1), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(1, -1), Vector2(0, -1)]:
		buckle.append(Vector3(corner.x * 0.034, 0.037 + corner.y * 0.031, -0.133 * CROWN_DEPTH + corner.y * 0.007 + absf(corner.x) * 0.004))
	s.tube(buckle, 0.0085, MeshSculptor.flat(GOLD), true)
	# estrela pendurada na ponta e estrelinhas costuradas no cone
	var tip: Vector3 = spine.call(1.0)
	var pose := s.transform
	s.tube(PackedVector3Array([tip, tip + Vector3(0.008, -0.03, 0.0)]), 0.004, MeshSculptor.flat(GOLD))
	s.transform = pose * Transform3D(Basis.IDENTITY, tip + Vector3(0.01, -0.062, 0.0))
	_star(s, 0.04, 0.014)
	for spot: Vector3 in [Vector3(0.45, 0.2, 0.026), Vector3(-0.55, 0.12, 0.022), Vector3(PI - 0.35, 0.13, 0.026), Vector3(PI + 0.4, 0.22, 0.022)]:
		# x: ângulo a partir da frente, y: altura no cone, z: tamanho
		var turn := Basis(Vector3.UP, spot.x)
		var u := spot.y / 0.43
		var ring := 0.127 * pow(1.0 - u, 0.85) + 0.006
		s.transform = pose * Transform3D(turn * Basis(Vector3.RIGHT, 0.28), (spine.call(u) as Vector3) + turn * Vector3(0.0, -0.02 * (1.0 - u), -ring) * Vector3(1.0, 1.0, CROWN_DEPTH))
		_star(s, spot.z, 0.008)


## Estrela gordinha de cinco pontas, de frente para -Z.
static func _star(s: MeshSculptor, radius: float, depth: float) -> void:
	s.surface(4, 10, func(u: float, v: float) -> Vector3:
		var row := roundi(u * 4.0)
		var out := 1.0 - absf(row - 2) / 2.0
		var point := roundi(v * 10.0)
		var reach := radius * out * (1.0 if point % 2 == 0 else 0.52)
		return Vector3(sin(TAU * v) * reach, cos(TAU * v) * reach, (row - 2) / 2.0 * depth), MeshSculptor.flat(GOLD))


# --- Coroa de flores ---

static func _flower_crown(s: MeshSculptor) -> void:
	var purples := [Color("#A67FE0"), Color("#EE8FC4"), Color("#7FA0EA"), Color("#C79AF0")]
	# dois ramos trançados, por fora das orelhas
	for strand in 2:
		var vine := PackedVector3Array()
		for i in 48:
			var t := i / 48.0
			var twist := TAU * t * 9.0 + PI * strand
			vine.append(_crown_point(t) + Vector3(sin(TAU * t), 0.0, -cos(TAU * t)) * cos(twist) * 0.011 + Vector3.UP * sin(twist) * 0.011)
		s.tube(vine, 0.009, MeshSculptor.flat(LEAF_DARK if strand == 0 else LEAF), true, 4)
	# hortênsias e margaridas alternadas, com folhas no meio
	var count := 14
	for i in count:
		var t := float(i) / count
		s.transform = _crown_pose(t)
		if i % 2 == 0:
			_hydrangea(s, 0.047, purples[(i / 2) % purples.size()])
		else:
			s.transform = s.transform.translated_local(Vector3(0.0, 0.018, 0.0))
			_daisy(s, 0.038, Color.WHITE, GOLD)
		for side: float in [-1.0, 1.0]:
			s.transform = _crown_pose(t + 0.5 / count) * Transform3D(Basis(Vector3.UP, side * 0.9), Vector3(0.0, 0.006, 0.0))
			_leaf(s, 0.062, LEAF if side > 0.0 else LEAF_DARK)


## Volta da coroa: t = 0 na testa, passa por fora das orelhas e atrás da cabeça.
static func _crown_point(t: float) -> Vector3:
	var front := cos(TAU * t)
	return Vector3(0.236 * sin(TAU * t), 1.022 + 0.04 * front, -0.412 - 0.162 * front)


## Posição na coroa com o Y apontando para fora e para cima da cabeça.
static func _crown_pose(t: float) -> Transform3D:
	var out := Vector3(sin(TAU * t), 0.75, -cos(TAU * t)).normalized()
	var along := (_crown_point(t + 0.01) - _crown_point(t - 0.01)).normalized()
	along = (along - out * along.dot(out)).normalized()
	return Transform3D(Basis(along, out, along.cross(out)), _crown_point(t))


## Bola de florzinhas de quatro pétalas.
static func _hydrangea(s: MeshSculptor, radius: float, color: Color) -> void:
	var pose := s.transform
	s.blob(Vector3(0.0, radius * 0.4, 0.0), Vector3.ONE * radius * 0.8, color.darkened(0.3), 5, 8)
	var florets := 9
	for i in florets:
		var y := 1.0 - 1.35 * (i + 0.3) / florets
		var angle := i * PI * (3.0 - sqrt(5.0))
		var ring := sqrt(maxf(1.0 - y * y, 0.0))
		var up := Vector3(cos(angle) * ring, y, sin(angle) * ring).normalized()
		var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
		s.transform = pose * Transform3D(Basis(side, up, side.cross(up)), Vector3(0.0, radius * 0.4, 0.0) + up * radius * 0.86)
		_petals(s, 4, 4, radius * 0.52, 0.3, color.lightened(0.18 * (i % 3)), color.lightened(0.6))


static func _daisy(s: MeshSculptor, radius: float, petals: Color, middle: Color) -> void:
	_petals(s, 8, 4, radius, 0.28, petals, petals.darkened(0.12))
	s.blob(Vector3(0.0, radius * 0.14, 0.0), Vector3(0.34, 0.2, 0.34) * radius, middle, 5, 8)


## Flor aberta para +Y: disco com a beira recortada em `count` pétalas, cada
## uma com `detail` lados.
static func _petals(s: MeshSculptor, count: int, detail: int, radius: float, notch: float, edge: Color, middle: Color) -> void:
	const RINGS: Array[Vector2] = [Vector2(0.0, -0.1), Vector2(1.0, 0.16), Vector2(0.55, 0.14), Vector2(0.0, 0.04)] # raio, altura
	var rows := RINGS.size() - 1
	s.surface(rows, count * detail, func(u: float, v: float) -> Vector3:
		var ring := RINGS[roundi(u * rows)]
		var out := ring.x * (1.0 - notch * (1.0 - absf(sin(PI * v * count))))
		return Vector3(cos(TAU * v) * out, ring.y, sin(TAU * v) * out) * radius,
		func(u: float, _v: float) -> Color: return edge.lerp(middle, smoothstep(0.7, 1.0, u)))


## Folha pontuda saindo do ramo para +Z, com a nervura marcada.
static func _leaf(s: MeshSculptor, length: float, color: Color) -> void:
	s.surface(4, 6, func(u: float, v: float) -> Vector3:
		var wide := pow(sin(PI * pow(u, 0.8)), 0.9) * length * 0.3
		var x := cos(TAU * v)
		return Vector3(x * wide, sin(TAU * v) * 0.004 + absf(x) * wide * 0.4 - u * u * 0.012, u * length),
		func(_u: float, v: float) -> Color: return color.lightened(0.15 * absf(cos(TAU * v))))


# --- Capacete de astronauta ---

## Partes sólidas do capacete: gola, fones, arco e antena. A bolha de vidro é
## transparente e vem do AccessoryKit.
static func _astronaut_helmet(s: MeshSculptor) -> void:
	s.transform = Transform3D(Basis.IDENTITY, HELMET_CENTER)
	# gola branca com friso rosa da bandana
	var drop := -HELMET_RADIUS * HELMET_COLLAR
	var ring := HELMET_RADIUS * sqrt(1.0 - HELMET_COLLAR * HELMET_COLLAR)
	_hoop(s, Vector3(0.0, drop, 0.0), Vector3.RIGHT, Vector3.BACK, ring + 0.008, 0.034, HELMET_WHITE)
	_hoop(s, Vector3(0.0, drop + 0.036, 0.0), Vector3.RIGHT, Vector3.BACK, ring + 0.03, 0.013, PINK)
	# arco por cima da cabeça, de um fone ao outro
	var arch := PackedVector3Array()
	for i in 25:
		var angle := PI * i / 24.0
		arch.append(Vector3(cos(angle), sin(angle), 0.0) * (HELMET_RADIUS + 0.006))
	s.tube(arch, 0.018, MeshSculptor.flat(HELMET_WHITE), false, 8)
	for side: float in [-1.0, 1.0]:
		# fone branco com miolo laranja
		s.blob(Vector3(side * (HELMET_RADIUS + 0.008), 0.0, 0.0), Vector3(0.036, 0.085, 0.085), HELMET_WHITE, 8, 16)
		s.blob(Vector3(side * (HELMET_RADIUS + 0.034), 0.0, 0.0), Vector3(0.02, 0.05, 0.05), WITCH_BAND, 6, 14)
	# antena com bolinha dourada
	var top := HELMET_RADIUS + 0.01
	s.tube(PackedVector3Array([Vector3(0.0, top, 0.0), Vector3(0.0, top + 0.13, 0.03)]), 0.008, MeshSculptor.flat(HELMET_GRAY))
	s.blob(Vector3(0.0, top, 0.0), Vector3(0.045, 0.022, 0.045), HELMET_GRAY, 6, 12)
	s.blob(Vector3(0.0, top + 0.145, 0.034), Vector3.ONE * 0.032, GOLD, 8, 12)


## Argola de raio `radius` no plano dos eixos `x` e `y`.
static func _hoop(s: MeshSculptor, center: Vector3, x: Vector3, y: Vector3, radius: float, thickness: float, color: Color) -> void:
	var path := PackedVector3Array()
	for i in 40:
		var angle := TAU * i / 40.0
		path.append(center + (x * cos(angle) + y * sin(angle)) * radius)
	s.tube(path, thickness, MeshSculptor.flat(color), true, 8)
