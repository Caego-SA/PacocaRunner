"""Gera o modelo da Paçoca (malha, textura pintada, esqueleto e animações).

Rodar com o Blender 5.0 (ou o módulo bpy 5.0 do PyPI):
    blender -b -P tools/blender/build_pacoca.py
    python tools/blender/build_pacoca.py        # com bpy instalado

Saídas:
    assets/models/pacoca.glb             malha + esqueleto + animações
    assets/textures/pacoca_albedo.png    textura pintada (512 px)

Tudo é procedural para o modelo poder ser ajustado mexendo nos números
abaixo e rodando de novo. Eixos do Blender: X para a direita da Paçoca,
Y para a frente (vira -Z no Godot) e Z para cima. Medidas em metros.
"""
import math
import os

import bpy  # precisa vir antes do bmesh
import bmesh
import numpy as np
from mathutils import Euler, Matrix, Quaternion, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
GLB_PATH = os.path.join(ROOT, "assets", "models", "pacoca.glb")
TEXTURE_PATH = os.path.join(ROOT, "assets", "textures", "pacoca_albedo.png")
TEXTURE_SIZE = 512
BODY_TRIANGLES = 5200  # meta para o corpo; o resto vem das orelhas, olhos e bandana
FPS = 30

# Paleta aprovada na direção de arte
FAWN = "#E3A464"
FAWN_BACK = "#C27C40"
BELLY = "#F4D2A2"
MUZZLE = "#4A3328"
NOSE = "#2A1A14"
EAR_OUT = "#5A3B2C"
EAR_IN = "#F2A9A3"
IRIS = "#7A4520"
PUPIL = "#1E120C"
PAD = "#3E2B24"
BANDANA = "#D93F7E"
BANDANA_DOT = "#FFF1F6"
TONGUE = "#F07A8A"
WRINKLE = "#B9773F"

# Partes (índice de material provisório, usado para pintar e para os pesos)
PART_BODY, PART_EAR_L, PART_EAR_R, PART_EYE_L, PART_EYE_R, PART_NOSE, PART_BANDANA, PART_TONGUE = range(8)


def hex_rgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS
    return scene


# ---------------------------------------------------------------- corpo
def add_ball(mb, co, radius, size=None, rot=None, stiffness=2.0, kind="ELLIPSOID", negative=False):
    el = mb.elements.new(type=kind)
    el.co = co
    el.radius = radius
    el.stiffness = stiffness
    el.use_negative = negative
    if size is not None:
        el.size_x, el.size_y, el.size_z = size
    if rot is not None:
        el.rotation = Euler([math.radians(a) for a in rot]).to_quaternion()
    return el


def build_body():
    mb = bpy.data.metaballs.new("PacocaBody")
    mb.resolution = 0.02
    mb.threshold = 0.6
    obj = bpy.data.objects.new("PacocaBody", mb)
    bpy.context.collection.objects.link(obj)

    # tronco de barril: peito largo, quadril arredondado
    add_ball(mb, (0, -0.03, 0.46), 0.34, (1.0, 1.3, 0.92), stiffness=1.6)
    add_ball(mb, (0, 0.17, 0.49), 0.34, (1.08, 0.95, 1.0), stiffness=1.6)
    add_ball(mb, (0, -0.26, 0.48), 0.32, (1.0, 0.85, 0.95), stiffness=1.6)
    # pescoço curto e grosso
    add_ball(mb, (0, 0.3, 0.68), 0.26, stiffness=1.6)
    # cabeça grande e larga, testa, bochechas e focinho achatado
    add_ball(mb, (0, 0.43, 0.9), 0.34, (1.15, 0.92, 1.0), stiffness=2.0)
    add_ball(mb, (0, 0.41, 1.03), 0.22, (1.25, 0.9, 0.7), stiffness=2.0)
    for side in (-1, 1):
        add_ball(mb, (0.17 * side, 0.54, 0.8), 0.16, stiffness=2.0)
    add_ball(mb, (0, 0.6, 0.82), 0.13, (1.35, 0.6, 0.85), stiffness=2.0)
    add_ball(mb, (0, 0.56, 0.72), 0.11, (1.3, 0.8, 0.6), stiffness=2.0)
    for side in (-1, 1):
        add_ball(mb, (0.075 * side, 0.64, 0.77), 0.075, (1.0, 0.8, 0.9), stiffness=2.4)  # bochechas do focinho
    # pernas curtas e grossas, coxas traseiras e patas
    for side in (-1, 1):
        for y, x in ((0.22, 0.16), (-0.3, 0.17)):
            add_ball(mb, (x * side, y, 0.24), 0.1, (0.14, 1.0, 1.0), rot=(0, 90, 0), kind="CAPSULE", stiffness=2.0)
            add_ball(mb, (x * side, y + 0.035, 0.055), 0.095, (1.0, 1.3, 0.7), stiffness=2.2)
        add_ball(mb, (0.16 * side, -0.27, 0.36), 0.19, (0.8, 1.1, 1.1), stiffness=1.8)
    # rabinho curto


    depsgraph = bpy.context.evaluated_depsgraph_get()
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(depsgraph))
    bpy.data.objects.remove(obj)
    body = bpy.data.objects.new("Pacoca", mesh)
    bpy.context.collection.objects.link(body)

    # reduz para o orçamento de triângulos
    tris = sum(len(p.vertices) - 2 for p in mesh.polygons)
    mod = body.modifiers.new("Decimate", "DECIMATE")
    mod.ratio = min(1.0, BODY_TRIANGLES / max(tris, 1))
    mod.use_collapse_triangulate = True
    apply_modifiers(body)
    set_part(body, PART_BODY)
    bpy.context.view_layer.update()
    return body


# Pontos do rosto achados na superfície da cabeça (preenchidos em find_features)
FEATURES = {}


def surface_hit(body, origin, direction):
    ok, loc, normal, _ = body.ray_cast(Vector(origin), Vector(direction).normalized())
    if not ok:
        raise RuntimeError("raio não achou a cabeça: %s" % (origin,))
    return loc, normal


def find_features(body):
    for side, key in ((-1, "eye.L"), (1, "eye.R")):
        loc, normal = surface_hit(body, (0.15 * side, 1.5, 0.925), (0, -1, 0))
        FEATURES[key] = (loc - normal * 0.022, normal)
    loc, normal = surface_hit(body, (0, 1.5, 0.855), (0, -1, 0))
    FEATURES["nose"] = (loc, normal)
    for side, key in ((-1, "ear.L"), (1, "ear.R")):
        loc, normal = surface_hit(body, (0.17 * side, 0.37, 2.0), (0, 0, -1))
        FEATURES[key] = (loc, normal)
    loc, normal = surface_hit(body, (0, -1.5, 0.6), (0, 1, 0))
    FEATURES["tail"] = (loc + Vector((0, -0.035, 0.0)), normal)


def apply_modifiers(obj):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    new_mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(depsgraph))
    old = obj.data
    obj.modifiers.clear()
    obj.data = new_mesh
    bpy.data.meshes.remove(old)


PART_MATERIALS = []


def set_part(obj, part):
    # um material provisório por parte, na mesma ordem em todo objeto, para o
    # índice sobreviver ao join
    if not PART_MATERIALS:
        for i in range(PART_TONGUE + 1):
            PART_MATERIALS.append(bpy.data.materials.new("part_%d" % i))
    obj.data.materials.clear()
    for m in PART_MATERIALS:
        obj.data.materials.append(m)
    for p in obj.data.polygons:
        p.material_index = part
        p.use_smooth = True


def mesh_object(name, bm, part, matrix):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.matrix_world = matrix
    set_part(obj, part)
    return obj


def sphere(name, part, loc, scale, rot=(0, 0, 0), segments=16, rings=10):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=rings, radius=1.0)
    m = Matrix.LocRotScale(Vector(loc), Euler([math.radians(a) for a in rot]), Vector(scale))
    return mesh_object(name, bm, part, m)


EAR_SIZE = Vector((0.115, 0.075, 0.185))  # meia largura, meia espessura e meia altura
EAR_SINK = 0.07  # quanto a base entra na cabeça


def build_ear(side):
    """Orelha de morcego: alta, em pé, ponta arredondada e frente em concha."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=14, radius=1.0)
    for v in bm.verts:
        x, y, z = v.co
        y = y * 0.45
        # concha: a frente afunda no meio, deixando uma borda grossa
        if y > 0:
            y -= 0.55 * max(0.0, 1.0 - (x / 0.85) ** 2 - ((z - 0.1) / 0.95) ** 2)
        # base larga e ponta arredondada mais estreita
        width = 1.0 - 0.38 * max(0.0, z) ** 1.5
        v.co = Vector((x * width, y, z + 1.0))  # base da orelha na origem
    base, _ = FEATURES["ear.L" if side < 0 else "ear.R"]
    m = Matrix.Translation(base + Vector((0.0, 0.0, -EAR_SINK)))
    m = m @ Matrix.Rotation(math.radians(-16 * side), 4, "Y")  # abre para fora
    m = m @ Matrix.Rotation(math.radians(-22 * side), 4, "Z")  # vira a concha para a frente e o lado
    m = m @ Matrix.Rotation(math.radians(-6), 4, "X")
    m = m @ Matrix.Diagonal(EAR_SIZE.to_4d())
    m[3][3] = 1.0
    FEATURES["ear_matrix.L" if side < 0 else "ear_matrix.R"] = m.copy()
    return mesh_object("Ear", bm, PART_EAR_L if side < 0 else PART_EAR_R, m)


def shrinkwrap(obj, target, offset, project_y=False):
    mod = obj.modifiers.new("Shrinkwrap", "SHRINKWRAP")
    mod.target = target
    mod.wrap_mode = "OUTSIDE_SURFACE"
    mod.offset = offset
    if project_y:
        # projeta para trás (eixo Y), para a ponta do lenço deitar no peito
        mod.wrap_method = "PROJECT"
        mod.use_project_y = True
        mod.use_negative_direction = True
        mod.use_positive_direction = False
    else:
        mod.wrap_method = "NEAREST_SURFACEPOINT"
    apply_modifiers(obj)


def thicken(obj, thickness):
    solid = obj.modifiers.new("Solidify", "SOLIDIFY")
    solid.thickness = thickness
    solid.offset = 1.0
    apply_modifiers(obj)
    set_part(obj, PART_BANDANA)


def build_bandana(body):
    """Lenço no pescoço: faixa larga colada ao corpo e ponta triangular no peito."""
    bm = bmesh.new()
    ring = 32
    width = 0.1
    center = Vector((0, 0.31, 0.64))
    axis = Vector((0, 0.5, 0.86)).normalized()
    u = Vector((1, 0, 0))
    w = axis.cross(u).normalized()
    rows = []
    for i in range(ring):
        a = 2 * math.pi * i / ring
        radial = u * math.cos(a) + w * math.sin(a)
        rows.append([bm.verts.new(center + radial * 0.34 + axis * h) for h in (-width / 2, 0.0, width / 2)])
    for i in range(ring):
        a = rows[i]
        b = rows[(i + 1) % ring]
        bm.faces.new((a[0], b[0], b[1], a[1]))
        bm.faces.new((a[1], b[1], b[2], a[2]))
    band = mesh_object("Band", bm, PART_BANDANA, Matrix.Identity(4))
    shrinkwrap(band, body, 0.018)
    set_part(band, PART_BANDANA)
    thicken(band, 0.016)

    # ponta triangular: cada ponto é lançado para trás até encostar no peito
    bm = bmesh.new()
    tip_rows, cols = 8, 9
    grid = []
    for r in range(tip_rows + 1):
        t = r / tip_rows
        half = 0.2 * (1.0 - t) ** 1.1 + 0.012
        row = []
        for c in range(cols):
            x = (c / (cols - 1) * 2 - 1) * half
            z = 0.62 - t * 0.27
            ok, loc, normal, _ = body.ray_cast(Vector((x, 1.5, z)), Vector((0, -1, 0)))
            if not ok:  # beirada fora do peito: usa o ponto mais próximo
                _, loc, normal, _ = body.closest_point_on_mesh(Vector((x, 0.55, z)))
            # a ponta descola um pouco do peito, como pano caindo
            row.append(bm.verts.new(loc + Vector((0, 0.022 + 0.03 * t, 0))))
        grid.append(row)
    for r in range(tip_rows):
        for c in range(cols - 1):
            bm.faces.new((grid[r][c], grid[r + 1][c], grid[r + 1][c + 1], grid[r][c + 1]))
    flap = mesh_object("Flap", bm, PART_BANDANA, Matrix.Identity(4))
    thicken(flap, 0.012)
    return [band, flap]


def build_details(body):
    find_features(body)
    parts = [build_ear(-1), build_ear(1)]
    for key, part, side in (("eye.L", PART_EYE_L, -1), ("eye.R", PART_EYE_R, 1)):
        center, _ = FEATURES[key]
        parts.append(sphere("Eye", part, center, (0.068, 0.05, 0.072), rot=(0, 0, 22 * side)))
    nose, _ = FEATURES["nose"]
    parts.append(sphere("Nose", PART_NOSE, nose + Vector((0, -0.004, 0.0)), (0.07, 0.04, 0.042), segments=14, rings=8))
    # linguinha para fora, caindo do lado esquerdo da boca
    mouth = nose + Vector((0.02, -0.04, -0.11))
    parts.append(sphere("Tongue", PART_TONGUE, mouth, (0.04, 0.025, 0.055), rot=(18, 0, -8), segments=12, rings=8))
    # rabinho curto: um toquinho escuro no alto do quadril
    tail, _ = FEATURES["tail"]
    parts.append(sphere("Tail", PART_BODY, tail, (0.07, 0.065, 0.07), segments=12, rings=8))
    parts += build_bandana(body)
    return parts


def join(objects):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return obj




# ---------------------------------------------------------------- UV e textura
def unwrap(obj):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(85), island_margin=0.006, area_weight=0.0, scale_to_bounds=True)
    bpy.ops.uv.pack_islands(margin=0.006, rotate=True)
    bpy.ops.object.mode_set(mode="OBJECT")


def hash3(p):
    """Ruído de valor 3D barato (para a pintura)."""
    p = np.asarray(p, dtype=np.float64)
    i = np.floor(p)
    f = p - i
    u = f * f * (3 - 2 * f)

    def h(ix, iy, iz):
        n = np.sin(ix * 127.1 + iy * 311.7 + iz * 74.7) * 43758.5453
        return n - np.floor(n)

    ix, iy, iz = i[:, 0], i[:, 1], i[:, 2]
    res = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (u[:, 0] if dx else 1 - u[:, 0]) * (u[:, 1] if dy else 1 - u[:, 1]) * (u[:, 2] if dz else 1 - u[:, 2])
                res = res + w * h(ix + dx, iy + dy, iz + dz)
    return res


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = np.asarray(t)[:, None]
    return a * (1 - t) + b * t


def ellipsoid_dist(pos, center, radii):
    d = (pos - np.array(center)) / np.array(radii)
    return np.sqrt((d * d).sum(1))


def paint(pos, nrm, part):
    """Cor pintada de cada ponto da superfície, por parte do modelo."""
    n = len(pos)
    col = np.tile(hex_rgb(FAWN), (n, 1))
    x, y, z = pos[:, 0], pos[:, 1], pos[:, 2]
    nx, ny, nz = nrm[:, 0], nrm[:, 1], nrm[:, 2]

    body = part == PART_BODY
    # costas mais escuras, em degradê
    back = smoothstep(0.05, 0.75, nz) * smoothstep(0.52, 0.7, z) * (y < 0.42)
    col = mix(col, hex_rgb(FAWN_BACK), back * 0.75)
    # peito e barriga claros
    chest = smoothstep(0.2, 0.0, ellipsoid_dist(pos, (0, 0.32, 0.45), (0.18, 0.2, 0.2)) - 1.0)
    belly = smoothstep(-0.05, -0.45, nz) * (y > -0.5) * (z > 0.2)
    col = mix(col, hex_rgb(BELLY), np.clip(chest * 0.9 + belly * 0.85, 0, 1))
    # focinho escuro, subindo um pouco entre os olhos
    nose = np.array(FEATURES["nose"][0][:])
    muzzle = smoothstep(1.05, 0.8, ellipsoid_dist(pos, nose + (0, -0.04, -0.04), (0.19, 0.13, 0.12)))
    brow = smoothstep(1.0, 0.7, ellipsoid_dist(pos, nose + (0, -0.05, 0.07), (0.05, 0.1, 0.08)))
    col = mix(col, hex_rgb(MUZZLE), np.clip(muzzle + brow * 0.7, 0, 1))
    # bochechas levemente claras
    for side in (-1, 1):
        cheek = smoothstep(1.0, 0.5, ellipsoid_dist(pos, (0.17 * side, 0.58, 0.76), (0.09, 0.08, 0.07)))
        col = mix(col, hex_rgb(BELLY), cheek * 0.45 * (muzzle < 0.5))
    # rabinho escuro e almofadas das patas
    tail = smoothstep(1.3, 1.0, ellipsoid_dist(pos, np.array(FEATURES["tail"][0][:]), (0.075, 0.07, 0.075)))
    col = mix(col, hex_rgb(MUZZLE) * 1.1, tail * 0.9)
    # rugas da testa: três arcos finos acima do focinho
    for k, zz in enumerate((0.985, 1.02, 1.055)):
        arc = zz - 0.9 * x * x
        wr = smoothstep(0.009, 0.002, np.abs(z - arc)) * smoothstep(0.11 - 0.015 * k, 0.04, np.abs(x)) * (ny > 0.45) * (y > 0.4)
        col = mix(col, hex_rgb(WRINKLE), wr * 0.7)
    col = mix(col, hex_rgb(PAD), smoothstep(0.05, 0.02, z) * smoothstep(-0.2, -0.6, nz))
    # dedinhos: linhas escuras na ponta das patas
    toes = (np.abs(np.sin((x - 0.0) * 95.0)) < 0.18) * smoothstep(0.08, 0.05, z) * (ny > 0.3)
    col = mix(col, hex_rgb(FAWN_BACK) * 0.8, toes * 0.6)
    col = np.where(body[:, None], col, np.tile(hex_rgb(FAWN), (n, 1)))

    # orelhas: escuras por fora, rosa por dentro com borda escura
    ear = (part == PART_EAR_L) | (part == PART_EAR_R)
    inner = np.zeros(n)
    for part_id, key in ((PART_EAR_L, "ear_matrix.L"), (PART_EAR_R, "ear_matrix.R")):
        m_inv = np.array(FEATURES[key].inverted())
        local = (np.c_[pos, np.ones(n)] @ m_inv.T)[:, :3]
        lx, ly, lz = local[:, 0], local[:, 1], local[:, 2] - 1.0
        width = 1.0 - 0.38 * np.maximum(0.0, lz) ** 1.5
        rim = (lx / (0.72 * width)) ** 2 + ((lz - 0.05) / 0.82) ** 2
        cup = smoothstep(1.0, 0.75, rim) * smoothstep(-0.05, 0.05, ly + 0.2) * smoothstep(-0.7, -0.5, lz)
        inner = np.where(part == part_id, cup, inner)
    ear_col = mix(np.tile(hex_rgb(EAR_OUT), (n, 1)), hex_rgb(EAR_IN), inner)
    ear_col = mix(ear_col, hex_rgb(EAR_IN) * 0.82, inner * smoothstep(0.4, 0.0, np.abs(nrm @ np.array((0, 0, 1.0)))) * 0.3)
    col = np.where(ear[:, None], ear_col, col)
    col = np.where((part == PART_TONGUE)[:, None], mix(np.tile(hex_rgb(TONGUE), (n, 1)), hex_rgb(TONGUE) * 0.8, smoothstep(0.2, 0.9, np.abs(nx))), col)

    # olhos: íris castanha, pupila e brilho
    for part_id, s in ((PART_EYE_L, -1), (PART_EYE_R, 1)):
        center = np.array(FEATURES["eye.L" if s < 0 else "eye.R"][0][:])
        d = pos - center
        d = d / np.maximum(np.linalg.norm(d, axis=1)[:, None], 1e-6)
        fwd = np.array((0.3 * s, 0.94, 0.12))
        fwd = fwd / np.linalg.norm(fwd)
        c = d @ fwd
        eye = np.tile(hex_rgb(PUPIL), (n, 1))
        eye = mix(eye, hex_rgb(IRIS), smoothstep(0.55, 0.65, c))
        eye = mix(eye, hex_rgb(IRIS) * 1.35, smoothstep(0.75, 0.85, c) * 0.5)
        eye = mix(eye, hex_rgb(PUPIL), smoothstep(0.88, 0.91, c))
        hl = np.array((-0.25 * s, 0.75, 0.6))
        hl = hl / np.linalg.norm(hl)
        eye = mix(eye, np.ones(3), smoothstep(0.955, 0.97, d @ hl))
        hl2 = np.array((0.2 * s, 0.85, -0.35))
        hl2 = hl2 / np.linalg.norm(hl2)
        eye = mix(eye, np.ones(3), smoothstep(0.985, 0.99, d @ hl2) * 0.8)
        col = np.where((part == part_id)[:, None], eye, col)

    nose = np.tile(hex_rgb(NOSE), (n, 1))
    nose = mix(nose, np.array((0.55, 0.45, 0.42)), smoothstep(0.6, 0.9, nz) * 0.5)
    col = np.where((part == PART_NOSE)[:, None], nose, col)

    # bandana rosa com bolinhas brancas
    cell = 0.075
    q = pos / cell
    f = q - np.floor(q) - 0.5
    dots = smoothstep(0.24, 0.2, np.sqrt((f * f).sum(1)))
    band = mix(np.tile(hex_rgb(BANDANA), (n, 1)), hex_rgb(BANDANA_DOT), dots)
    band = mix(band, hex_rgb(BANDANA) * 0.8, smoothstep(0.0, -0.6, nz) * 0.4)
    col = np.where((part == PART_BANDANA)[:, None], band, col)

    # pinceladas: ruído alongado no sentido do pelo e luz pintada de cima
    stroke = hash3(pos * np.array((38.0, 12.0, 38.0))) * 0.6 + hash3(pos * 90.0) * 0.4
    col = col * (1.0 + (stroke[:, None] - 0.5) * np.where(body | ear, 0.16, 0.05)[:, None])
    col = col * (1.0 + 0.06 * nz[:, None] * (body | ear)[:, None])
    return np.clip(col, 0.0, 1.0)


def rasterize(obj, size):
    """Gera mapas de posição, normal e parte no espaço da textura."""
    mesh = obj.data
    mesh.calc_loop_triangles()
    uv = mesh.uv_layers.active.data
    pos_img = np.zeros((size, size, 3))
    nrm_img = np.zeros((size, size, 3))
    part_img = np.full((size, size), -1, dtype=np.int32)
    verts = np.array([v.co[:] for v in mesh.vertices])
    vnorm = np.array([v.normal[:] for v in mesh.vertices])
    for tri in mesh.loop_triangles:
        uvs = np.array([uv[l].uv[:] for l in tri.loops]) * size - 0.5
        p = verts[list(tri.vertices)]
        nn = vnorm[list(tri.vertices)]
        x0, y0 = np.floor(uvs.min(0)).astype(int) - 1
        x1, y1 = np.ceil(uvs.max(0)).astype(int) + 1
        x0, y0 = max(x0, 0), max(y0, 0)
        x1, y1 = min(x1, size - 1), min(y1, size - 1)
        if x1 < x0 or y1 < y0:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        a, b, c = uvs
        den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(den) < 1e-12:
            continue
        w0 = ((b[1] - c[1]) * (gx - c[0]) + (c[0] - b[0]) * (gy - c[1])) / den
        w1 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / den
        w2 = 1 - w0 - w1
        eps = -0.02
        inside = (w0 >= eps) & (w1 >= eps) & (w2 >= eps)
        if not inside.any():
            continue
        W = np.stack([w0[inside], w1[inside], w2[inside]], 1)
        py, px = gy[inside], gx[inside]
        pos_img[py, px] = W @ p
        nr = W @ nn
        nrm_img[py, px] = nr / np.maximum(np.linalg.norm(nr, axis=1)[:, None], 1e-6)
        part_img[py, px] = mesh.polygons[tri.polygon_index].material_index
    return pos_img, nrm_img, part_img


def dilate(img, mask, steps=6):
    """Espalha a cor das ilhas para as margens, evitando costuras."""
    img = img.copy()
    mask = mask.copy()
    for _ in range(steps):
        acc = np.zeros_like(img)
        cnt = np.zeros(mask.shape)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                m = np.roll(np.roll(mask, dy, 0), dx, 1)
                acc += np.roll(np.roll(img, dy, 0), dx, 1) * m[..., None]
                cnt += m
        grow = (~mask) & (cnt > 0)
        img[grow] = acc[grow] / cnt[grow][:, None]
        mask = mask | grow
    return img


def bake_ao(obj, size):
    """Oclusão de ambiente assada com o Cycles (fica gravada na textura)."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 48
    scene.render.bake.margin = 4
    img = bpy.data.images.new("ao", size, size, float_buffer=True)
    mat = bpy.data.materials.new("bake")
    mat.use_nodes = True
    node = mat.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = img
    mat.node_tree.nodes.active = node
    saved = [p.material_index for p in obj.data.polygons]
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.material_index = 0
    world = bpy.data.worlds.new("w")
    scene.world = world
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    scene.cycles.ao_bounces = 0
    scene.world.light_settings.distance = 0.25
    bpy.ops.object.bake(type="AO")
    ao = np.array(img.pixels[:]).reshape(size, size, 4)[..., 0]
    obj.data.materials.clear()
    bpy.data.materials.remove(mat)
    for m in PART_MATERIALS:
        obj.data.materials.append(m)
    for p, idx in zip(obj.data.polygons, saved):
        p.material_index = idx
    return ao


def make_texture(obj):
    parts = np.array([p.material_index for p in obj.data.polygons])
    pos_img, nrm_img, part_img = rasterize(obj, TEXTURE_SIZE)
    mask = part_img >= 0
    col = np.zeros((TEXTURE_SIZE, TEXTURE_SIZE, 3))
    col[mask] = paint(pos_img[mask], nrm_img[mask], part_img[mask])
    try:
        ao = bake_ao(obj, TEXTURE_SIZE)
        ao = np.clip(ao, 0.0, 1.0)
        col[mask] *= (0.72 + 0.28 * ao[mask])[:, None]
    except RuntimeError as err:
        print("AO não assado:", err)
    col = dilate(col, mask)
    rgba = np.concatenate([col, np.ones((TEXTURE_SIZE, TEXTURE_SIZE, 1))], 2)
    os.makedirs(os.path.dirname(TEXTURE_PATH), exist_ok=True)
    img = bpy.data.images.new("pacoca_albedo", TEXTURE_SIZE, TEXTURE_SIZE)
    img.pixels[:] = rgba.ravel()
    img.filepath_raw = TEXTURE_PATH
    img.file_format = "PNG"
    img.save()
    return img, parts


def final_material(obj, img):
    mat = bpy.data.materials.new("pacoca")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = img
    mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.9
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.material_index = 0


# ---------------------------------------------------------------- esqueleto
# nome: (cabeça, cauda, pai)
BONES = {
    "root": ((0, 0, 0), (0, 0, 0.2), None),
    "hips": ((0, -0.34, 0.5), (0, -0.02, 0.5), "root"),
    "chest": ((0, -0.02, 0.5), (0, 0.28, 0.62), "hips"),
    "neck": ((0, 0.28, 0.62), (0, 0.4, 0.8), "chest"),
    "head": ((0, 0.4, 0.8), (0, 0.48, 1.08), "neck"),
    "ear.L": ((-0.17, 0.38, 1.08), (-0.23, 0.38, 1.3), "head"),
    "ear.R": ((0.17, 0.38, 1.08), (0.23, 0.38, 1.3), "head"),
    "tail": ((0, -0.47, 0.56), (0, -0.6, 0.6), "hips"),
    "leg_front_upper.L": ((-0.16, 0.22, 0.42), (-0.16, 0.22, 0.2), "chest"),
    "leg_front_lower.L": ((-0.16, 0.22, 0.2), (-0.16, 0.25, 0.02), "leg_front_upper.L"),
    "leg_front_upper.R": ((0.16, 0.22, 0.42), (0.16, 0.22, 0.2), "chest"),
    "leg_front_lower.R": ((0.16, 0.22, 0.2), (0.16, 0.25, 0.02), "leg_front_upper.R"),
    "leg_back_upper.L": ((-0.17, -0.3, 0.42), (-0.17, -0.32, 0.2), "hips"),
    "leg_back_lower.L": ((-0.17, -0.32, 0.2), (-0.17, -0.29, 0.02), "leg_back_upper.L"),
    "leg_back_upper.R": ((0.17, -0.3, 0.42), (0.17, -0.32, 0.2), "hips"),
    "leg_back_lower.R": ((0.17, -0.32, 0.2), (0.17, -0.29, 0.02), "leg_back_upper.R"),
}
BONE_REACH = {  # alcance da influência de cada osso (m)
    "hips": 0.2, "chest": 0.2, "neck": 0.12, "head": 0.18, "tail": 0.06,
    "ear.L": 0.1, "ear.R": 0.1,
}
LEG_REACH = 0.07


def build_armature():
    arm_data = bpy.data.armatures.new("PacocaRig")
    arm = bpy.data.objects.new("PacocaRig", arm_data)
    bpy.context.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (head, tail, parent) in BONES.items():
        eb = arm_data.edit_bones.new(name)
        eb.head = head
        eb.tail = tail
        eb.roll = 0.0
        if parent:
            eb.parent = arm_data.edit_bones[parent]
            eb.use_connect = tuple(arm_data.edit_bones[parent].tail) == tuple(head)
    bpy.ops.object.mode_set(mode="OBJECT")
    arm_data.bones["root"].use_deform = False
    return arm


def segment_distance(p, a, b):
    a = np.array(a)
    b = np.array(b)
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0.0, 1.0)
    return np.linalg.norm(p - (a + t[:, None] * ab), axis=1)


def skin(obj, arm, parts):
    """Pesos pela distância aos ossos, com regras por parte."""
    mesh = obj.data
    verts = np.array([v.co[:] for v in mesh.vertices])
    # parte de cada vértice (a primeira face que o usa)
    vpart = np.zeros(len(verts), dtype=int)
    for poly in mesh.polygons:
        for vi in poly.vertices:
            vpart[vi] = parts[poly.index]
    names = [n for n in BONES if n != "root"]
    weights = np.zeros((len(verts), len(names)))
    x, y, z = verts[:, 0], verts[:, 1], verts[:, 2]
    for j, name in enumerate(names):
        head, tail, _ = BONES[name]
        d = segment_distance(verts, head, tail)
        reach = LEG_REACH if name.startswith("leg") else BONE_REACH[name]
        w = np.exp(-(d / reach) ** 2)
        if name.startswith("leg"):
            side = -1 if name.endswith(".L") else 1
            front = "front" in name
            region = (x * side > 0.06) & (z < 0.45) & ((y > 0.0) if front else (y < -0.1))
            w = w * region
            if "lower" in name:
                w = w * smoothstep(0.26, 0.18, z)
            else:
                w = w * smoothstep(0.1, 0.2, z)
        elif name.startswith("ear"):
            w = w * 0.0
        elif name == "tail":
            w = w * (y < -0.45)
        weights[:, j] = w
    # partes rígidas
    def only(mask, bone):
        weights[mask] = 0.0
        weights[mask, names.index(bone)] = 1.0
    only(vpart == PART_EAR_L, "ear.L")
    only(vpart == PART_EAR_R, "ear.R")
    for p in (PART_EYE_L, PART_EYE_R, PART_NOSE, PART_TONGUE):
        only(vpart == p, "head")
    band = vpart == PART_BANDANA
    weights[band] = 0.0
    weights[band, names.index("neck")] = 0.6
    weights[band, names.index("chest")] = 0.4
    # cabeça inteira presa ao osso da cabeça (sem esticar o focinho)
    head_zone = (vpart == PART_BODY) & (z > 0.7) & (y > 0.25)
    weights[head_zone] = 0.0
    weights[head_zone, names.index("head")] = 1.0
    # no máximo 4 ossos por vértice
    order = np.argsort(-weights, axis=1)
    keep = np.zeros_like(weights, dtype=bool)
    np.put_along_axis(keep, order[:, :4], True, axis=1)
    weights = weights * keep
    total = weights.sum(1)
    weights[total < 1e-6, names.index("hips")] = 1.0
    weights = weights / weights.sum(1)[:, None]
    for j, name in enumerate(names):
        vg = obj.vertex_groups.new(name=name)
        for vi in np.nonzero(weights[:, j] > 0.002)[0]:
            vg.add([int(vi)], float(weights[vi, j]), "REPLACE")
    obj.parent = arm
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm


# ---------------------------------------------------------------- animações
def rest_matrix(arm, name):
    return arm.data.bones[name].matrix_local.to_3x3()


def pose(arm, name, frame, rot=(0, 0, 0), loc=(0, 0, 0)):
    """Rotação em graus (eixos do esqueleto: X lateral, Y frente, Z cima) e deslocamento em metros."""
    pb = arm.pose.bones[name]
    rest = rest_matrix(arm, name)
    r_world = Euler([math.radians(a) for a in rot], "XYZ").to_matrix()
    r_local = rest.inverted() @ r_world @ rest
    pb.rotation_mode = "QUATERNION"
    pb.rotation_quaternion = r_local.to_quaternion()
    pb.location = rest.inverted() @ Vector(loc)
    pb.keyframe_insert("rotation_quaternion", frame=frame)
    pb.keyframe_insert("location", frame=frame)


def new_action(arm, name):
    action = bpy.data.actions.new(name)
    action.use_fake_user = True
    arm.animation_data.action = action
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = Quaternion()
        pb.location = Vector()
    return action


def finish_action(arm, action, track_index):
    track = arm.animation_data.nla_tracks.new()
    track.name = action.name
    strip = track.strips.new(action.name, int(action.frame_range[0]), action)
    track.mute = True
    arm.animation_data.action = None


def legs(arm, frame, fl, fr, bl, br, knee_f=(0, 0), knee_b=(0, 0)):
    pose(arm, "leg_front_upper.L", frame, (fl, 0, 0))
    pose(arm, "leg_front_upper.R", frame, (fr, 0, 0))
    pose(arm, "leg_back_upper.L", frame, (bl, 0, 0))
    pose(arm, "leg_back_upper.R", frame, (br, 0, 0))
    pose(arm, "leg_front_lower.L", frame, (knee_f[0], 0, 0))
    pose(arm, "leg_front_lower.R", frame, (knee_f[1], 0, 0))
    pose(arm, "leg_back_lower.L", frame, (knee_b[0], 0, 0))
    pose(arm, "leg_back_lower.R", frame, (knee_b[1], 0, 0))


def anim_run(arm):
    """Galope curtinho: 12 quadros (0,4 s) por passada."""
    act = new_action(arm, "run")
    frames = 12
    for f in range(frames + 1):
        t = 2 * math.pi * f / frames
        s = math.sin(t)
        c = math.cos(t)
        legs(arm, f,
             40 * s, 40 * math.sin(t - 0.5),
             -40 * s, -40 * math.sin(t - 0.5),
             knee_f=(-45 * max(0.0, -c), -45 * max(0.0, -math.cos(t - 0.5))),
             knee_b=(40 * max(0.0, c), 40 * max(0.0, math.cos(t - 0.5))))
        pose(arm, "hips", f, (6 * s, 0, 0), (0, 0, 0.05 * abs(math.sin(t))))
        pose(arm, "chest", f, (-5 * s, 0, 0))
        pose(arm, "neck", f, (4 * s, 0, 0))
        pose(arm, "head", f, (3 * math.sin(t + 0.6), 0, 0))
        pose(arm, "ear.L", f, (-12 + 10 * math.sin(t - 1.2), 0, 6 * math.sin(t - 1.2)))
        pose(arm, "ear.R", f, (-12 + 10 * math.sin(t - 1.2), 0, -6 * math.sin(t - 1.2)))
        pose(arm, "tail", f, (10, 0, 30 * math.sin(2 * t)))
    finish_action(arm, act, 0)


def anim_idle(arm):
    """Respirando, abanando o rabinho e mexendo uma orelha: 60 quadros."""
    act = new_action(arm, "idle")
    frames = 60
    for f in range(0, frames + 1, 3):
        t = 2 * math.pi * f / frames
        legs(arm, f, 0, 0, 0, 0)
        pose(arm, "hips", f, (0, 0, 0), (0, 0, 0.008 * math.sin(2 * t)))
        pose(arm, "chest", f, (1.5 * math.sin(2 * t), 0, 0))
        pose(arm, "neck", f, (0, 0, 0))
        pose(arm, "head", f, (2 * math.sin(t), 6 * math.sin(t), 4 * math.sin(t + 1)))
        twitch = 18 * max(0.0, math.sin(t * 3)) ** 8
        pose(arm, "ear.L", f, (-twitch, 0, 0))
        pose(arm, "ear.R", f, (0, 0, 0))
        pose(arm, "tail", f, (10, 0, 35 * math.sin(4 * t)))
    finish_action(arm, act, 1)


def anim_jump(arm):
    """Pulo de 0,56 s: agacha, estica, encolhe as patas e se prepara para pousar."""
    act = new_action(arm, "jump")
    keys = [
        # quadro, quadril(rot, desloc), patas (fl, fr, bl, br, joelhos f, joelhos t), cabeça, orelhas
        (0, (-8, 0, -0.06), (20, 20, -30, -30, (-30, -30), (40, 40)), -6, 0),
        (3, (12, 0, 0.0), (-35, -35, -55, -55, (-10, -10), (10, 10)), 6, -25),
        (8, (6, 0, 0.02), (60, 60, -60, -60, (-90, -90), (90, 90)), 4, -35),
        (13, (-6, 0, 0.0), (35, 35, -20, -20, (-40, -40), (40, 40)), -4, -10),
        (17, (0, 0, 0.0), (10, 10, -10, -10, (-10, -10), (10, 10)), 0, 0),
    ]
    for f, (hr, _, hz), (fl, fr, bl, br, kf, kb), head, ear in keys:
        legs(arm, f, fl, fr, bl, br, kf, kb)
        pose(arm, "hips", f, (hr, 0, 0), (0, 0, hz))
        pose(arm, "chest", f, (0, 0, 0))
        pose(arm, "neck", f, (0, 0, 0))
        pose(arm, "head", f, (head, 0, 0))
        pose(arm, "ear.L", f, (ear, 0, 8))
        pose(arm, "ear.R", f, (ear, 0, -8))
        pose(arm, "tail", f, (25, 0, 0))
    finish_action(arm, act, 2)


def anim_slide(arm):
    """Barriga no chão, patas esticadas para a frente e para trás: 18 quadros."""
    act = new_action(arm, "slide")
    frames = 18
    for f in range(0, frames + 1, 3):
        t = 2 * math.pi * f / frames
        w = math.sin(t)
        legs(arm, f, 78 + 4 * w, 78 - 4 * w, -80 - 4 * w, -80 + 4 * w, (8, 8), (-8, -8))
        pose(arm, "hips", f, (0, 0, 0), (0, 0, -0.27))
        pose(arm, "chest", f, (-4, 0, 0))
        pose(arm, "neck", f, (-28, 0, 0))
        pose(arm, "head", f, (12, 0, 2 * w))
        pose(arm, "ear.L", f, (-70, 0, 10))
        pose(arm, "ear.R", f, (-70, 0, -10))
        pose(arm, "tail", f, (-10, 0, 15 * w))
    finish_action(arm, act, 3)


def anim_crash(arm):
    """Batida: patinhas para cima e orelhas caídas (o jogo tomba a Paçoca de lado)."""
    act = new_action(arm, "crash")
    keys = [(0, 0.0), (6, 1.0), (15, 0.85)]
    for f, k in keys:
        legs(arm, f, 35 * k, 25 * k, -35 * k, -25 * k, (-20 * k, -10 * k), (20 * k, 10 * k))
        pose(arm, "hips", f, (0, 0, 0))
        pose(arm, "chest", f, (0, 0, 0))
        pose(arm, "neck", f, (-10 * k, 0, 0))
        pose(arm, "head", f, (0, 14 * k, 0))
        pose(arm, "ear.L", f, (-30 * k, 0, 35 * k))
        pose(arm, "ear.R", f, (-30 * k, 0, -35 * k))
        pose(arm, "tail", f, (-20 * k, 0, 0))
    finish_action(arm, act, 4)


# ---------------------------------------------------------------- principal
def export(arm):
    os.makedirs(os.path.dirname(GLB_PATH), exist_ok=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=GLB_PATH,
        export_format="GLB",
        use_selection=False,
        export_yup=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="NONE",  # a textura fica em assets/textures
        export_skins=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_force_sampling=True,
        export_frame_step=1,
        export_def_bones=True,
        export_optimize_animation_size=True,
        export_apply=False,
    )


def main():
    reset_scene()
    body = build_body()
    pacoca = join([body] + build_details(body))
    pacoca.name = "Pacoca"
    tris = sum(len(p.vertices) - 2 for p in pacoca.data.polygons)
    print("triângulos:", tris)
    unwrap(pacoca)
    img, parts = make_texture(pacoca)
    arm = build_armature()
    skin(pacoca, arm, parts)
    final_material(pacoca, img)
    arm.animation_data_create()
    anim_idle(arm)
    anim_run(arm)
    anim_jump(arm)
    anim_slide(arm)
    anim_crash(arm)
    export(arm)
    print("ok:", GLB_PATH)


if __name__ == "__main__":
    main()
