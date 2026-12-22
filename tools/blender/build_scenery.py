"""Gera as peças do cenário do calçadão do rio (bioma do MVP).

Rodar com o Blender 5.0 (ou o módulo bpy 5.0 do PyPI):
    blender -b -P tools/blender/build_scenery.py
    python tools/blender/build_scenery.py

Saída: assets/models/scenery.glb, com um objeto por peça. A cor vem pintada
nos vértices (cores chapadas da paleta); o jogo aplica o material toon.
Eixos do Blender: X para o lado, Y para a frente (vira -Z no Godot), Z para
cima. A frente de cada peça (+Y) é o lado que fica virado para a pista.
"""
import math
import os
import random

import bpy  # precisa vir antes do bmesh
import bmesh
from mathutils import Euler, Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
GLB_PATH = os.path.join(ROOT, "assets", "models", "scenery.glb")

# Paleta (direção de arte aprovada)
WOOD = "#A86B3C"
WOOD_DARK = "#7A4A2A"
LEAF = "#3E7A3A"
LEAF_LIGHT = "#5C9A45"
HYDRANGEA = ("#B48CE0", "#9C7AD6", "#C9A2EC")
HYDRANGEA_PINK = ("#E58CC0", "#F2A6CF", "#D9779F")
LAMP_GREEN = "#2F4A3A"
LAMP_GLASS = "#FFE6A0"
BANNER = "#22406E"
WHITE = "#F4F1EA"
PLASTER = "#F5E8CF"
TIMBER = "#6B4430"
ROOF = "#C8553A"
ROOF_DARK = "#A8432E"
WINDOW = "#3C4A5E"
FLOWER_RED = "#E0483E"
TRUNK = "#9B7A55"
TRUNK_DARK = "#7E6244"
PALM = "#4E9A3C"
LEAF_TIP = "#86B84F"
STALK = "#8C9A4A"
COCONUT = "#6B4A2B"
CHURCH_WALL = "#EFE4D0"
CHURCH_ROOF = "#5C6A80"
BRIDGE = "#3C6B5A"
STONE = "#9C948A"
HILL = "#3F8A4A"
HILL_DARK = "#2F7440"
HILL_TOP = "#86BD5C"
HILL_ROCK = "#9A9488"
# Floresta (cenário 2: estrada de terra até a cachoeira do Piraí)
FOREST_LEAF = "#3A7D3A"
FOREST_LEAF_DARK = "#2E6A33"
FOREST_LEAF_LIGHT = "#5A9A44"
BARK = "#8E6C4C"
BARK_DARK = "#765838"
FERN = "#4A9A42"
FERN_DARK = "#367A36"
ROCK = "#A8A39B"
ROCK_DARK = "#8C877F"
ROCK_LIGHT = "#C4BFB5"
MOSS = "#5E8A3E"
MOUNTAIN = "#3F7A4C"
MOUNTAIN_DARK = "#336A40"
MOUNTAIN_FAR = "#4C7E66"
MOUNTAIN_FAR_DARK = "#3B6A52"
MOUNTAIN_FAR_TOP = "#7FA888"
MOUNTAIN_FAR_ROCK = "#8F98A6"
MOUNTAIN_TOP = "#6FA453"
CLIFF = "#8A8076"
POOL = "#4F9CB8"
FOAM = "#EAF6FA"
SIGN_WOOD = "#8A5A32"
ARROW_WOOD = "#D9A066"  # seta de madeira clara, para aparecer na sombra da mata
ARROW_WOOD_LIGHT = "#EDC48A"
TREE_MAX_SLOPE = 1.2  # tufos de árvore só em encostas mais suaves que isso
GORGE_PEAK_X = 26.0  # montanhas dos dois lados da cachoeira
GORGE_HALF = 5.0  # meia largura do vão (a água tem 8 m)
WATERFALL_TOP = 42.0  # altura de onde a água cai (o Backdrop usa a mesma)
WATERFALL_STEP = 18.0  # degrau de pedra no meio da queda (o Backdrop usa o mesmo)
CANOPY_MAX_SLOPE = 8.0  # mata em quase toda encosta (os paredões são peças à parte)
RIVER_WIDTH = 6.0
RIVER_END = 44.0  # até onde o rio desce na frente do vale
MEADOW = (-22.0, 30.0, 11.0)  # prainha de grama do quiosque: x, y, raio
CLIFF_FACE = "#ABA295"  # rocha clara dos paredões da serra
CLIFF_FACE_DARK = "#857868"
CLIFF_FACE_LIGHT = "#CDC4B4"
CANOPY_DEEP = "#2F6A34"
CANOPY_MID = "#4F9440"
CANOPY_LIME = "#9CCB54"
FOREST_FLOOR_FAR = "#2A5A30"
MEADOW_GRASS = "#7DBA4A"
MIST = "#CFE6EE"
# degradês das copas e das pedras (sombra embaixo, sol em cima)
LEAF_SHADE = "#3F7F3D"
LEAF_SUN = "#94C862"
FOREST_SHADE = "#3A7A3C"
FOREST_SUN = "#8CC45A"
ARAUCARIA_SHADE = "#356B3A"
ARAUCARIA_SUN = "#7DB050"

# objetos da corrida (obstáculos e coletáveis)
CRATE = "#E2AA6A"
CRATE_LIGHT = "#F2C688"
CRATE_FRAME = "#B07840"
CRATE_GAP = "#6A4428"
NAIL = "#3A3A40"
STRIPE_RED = "#D8403A"
STRIPE_WHITE = "#F4F1EA"
LEG_GRAY = "#C9CCD2"
LAMP_AMBER = "#FFB52E"
BANNER_BLUE = "#4F8EF5"
BANNER_TRIM = "#6FA2FF"
POST_YELLOW = "#FFC83A"
POST_DARK = "#2E3440"
CART_GREEN = "#4FA05A"
WHEEL = "#3A2A22"
FRUIT_ORANGE = "#FF9A2A"
FRUIT_RED = "#E0443A"
FRUIT_GREEN = "#8CC63F"
GOLD = "#FFF0A0"
GOLD_DARK = "#FFD866"
GOLD_LIGHT = "#FFFBE6"
CARROT = "#FFA84A"
CARROT_DARK = "#F08A2E"
CARROT_LEAF = "#4FA83A"
CARROT_LEAF_LIGHT = "#8FD05A"
DUMPSTER = "#3F8F6A"
DUMPSTER_DARK = "#2C6B4E"
DUMPSTER_LID = "#2E3A44"

# Centro da cidade à noite (cenário 3)
ASPHALT_TRIM = "#4A4F5E"
CONCRETE = "#B9B4AE"
CONCRETE_DARK = "#8D8A88"
STEEL = "#5E6675"
STEEL_DARK = "#3E4452"
WINDOW_DARK = "#2C3550"
WINDOW_DIM = "#46557A"
WARM_LIGHTS = ("#FFD87A", "#FFC860", "#FFE6A8", "#FFB85A")
COOL_LIGHTS = ("#BFE4FF", "#9FD2FF")
SHOP_GLASS = "#FFE2A0"
NEON_PINK = "#FF5FA2"
NEON_CYAN = "#5FE3FF"
NEON_LIME = "#B8FF6A"
RED_LIGHT = "#FF4A3A"
ROAD_SIGN = "#2E7D4F"
SIGN_WHITE = "#F4F1EA"
SKYLINE_BODIES = ("#2B3352", "#343C5E", "#3B3555", "#2F3A58", "#41456A")


def rgb(h):
    """Cor "#rrggbb" (ou ("#rrggbb", brilho), de lit()) para a camada de cor.
    O brilho vai no alfa, invertido: alfa 1 é sem brilho (o padrão de tudo)."""
    glow = 0.0
    if isinstance(h, tuple):
        h, glow = h
    h = h.lstrip("#")
    # Valores sRGB direto: o importador do Godot converte a cor dos vértices
    # para linear, e converter aqui também escureceria tudo duas vezes.
    return [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)] + [1.0 - glow]


def lit(h, glow=1.0):
    """Cor que acende (janela, poste, letreiro): o toon soma a cor como
    emissão, na força glow_strength do material, e o glow do ambiente espalha."""
    return (h, glow)


class Builder:
    """Junta primitivas numa malha só, cada uma com a sua cor nos vértices."""

    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.color = self.bm.loops.layers.color.new("Color")

    def _paint(self, faces, color):
        c = rgb(color)
        for f in faces:
            f.smooth = False
            for loop in f.loops:
                loop[self.color] = c

    def _add(self, geom, color, matrix):
        verts = [g for g in geom if isinstance(g, bmesh.types.BMVert)]
        bmesh.ops.transform(self.bm, matrix=matrix, verts=verts)
        faces = {f for v in verts for f in v.link_faces}
        self._paint(faces, color)
        return verts

    def box(self, center, size, color, rot=(0, 0, 0)):
        res = bmesh.ops.create_cube(self.bm, size=1.0)
        m = Matrix.LocRotScale(Vector(center), Euler([math.radians(a) for a in rot]), Vector(size))
        return self._add(res["verts"], color, m)

    def cylinder(self, base, radius_bottom, radius_top, height, color, segments=8, rot=(0, 0, 0), smooth=False):
        res = bmesh.ops.create_cone(self.bm, cap_ends=True, segments=segments, radius1=radius_bottom,
                                    radius2=radius_top, depth=height)
        m = Matrix.Translation(Vector(base)) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4() \
            @ Matrix.Translation((0, 0, height / 2))
        verts = self._add(res["verts"], color, m)
        if smooth:
            for f in {f for v in verts for f in v.link_faces}:
                f.smooth = True
        return verts

    def sphere(self, center, radii, color, segments=10, rings=6, rot=(0, 0, 0)):
        res = bmesh.ops.create_uvsphere(self.bm, u_segments=segments, v_segments=rings, radius=1.0)
        m = Matrix.LocRotScale(Vector(center), Euler([math.radians(a) for a in rot]), Vector(radii))
        verts = self._add(res["verts"], color, m)
        for f in {f for v in verts for f in v.link_faces}:
            f.smooth = True
        return verts

    def prism(self, center, size, color, rot=(0, 0, 0)):
        """Prisma triangular (telhado): base em baixo, cumeeira ao longo de X."""
        sx, sy, sz = size
        pts = [(-0.5, -0.5, 0), (-0.5, 0.5, 0), (-0.5, 0, 1), (0.5, -0.5, 0), (0.5, 0.5, 0), (0.5, 0, 1)]
        vs = [self.bm.verts.new((x * sx, y * sy, z * sz)) for x, y, z in pts]
        for idx in ((0, 2, 1), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)):
            self.bm.faces.new([vs[i] for i in idx])
        m = Matrix.Translation(Vector(center)) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
        return self._add(vs, color, m)

    def finish(self):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        attr = mesh.color_attributes["Color"]
        mesh.color_attributes.active_color = attr
        mesh.color_attributes.render_color_index = mesh.color_attributes.find("Color")
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)
        tris = sum(len(p.vertices) - 2 for p in mesh.polygons)
        print("%-12s %5d triângulos" % (self.name, tris))
        return obj


def _mix(a, b, t):
    ca, cb = rgb(a), rgb(b)
    t = max(0.0, min(1.0, t))
    return [ca[i] + (cb[i] - ca[i]) * t for i in range(3)] + [1.0]


def _lobes(rnd, count, strength):
    """Direções e pesos de calombos ao acaso, para deformar esferas sem ruído fino."""
    out = []
    for _ in range(count):
        d = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-0.6, 1))).normalized()
        out.append((d, rnd.uniform(-strength, strength)))
    return out


def _bulge(direction, lobes):
    return 1.0 + sum(w * max(0.0, direction.dot(d)) ** 3 for d, w in lobes)


def _paint_gradient(b, verts, z0, z1, low, high, top=None, top_from=0.7, rnd=None, jitter=0.0):
    """Pinta cada vértice com um degradê de baixo (escuro) para cima (claro).
    Com `top`, as faces viradas para o céu puxam para essa cor (musgo, luz)."""
    vset = set(verts)
    for f in {f for v in verts for f in v.link_faces}:
        f.smooth = True
        for loop in f.loops:
            v = loop.vert
            if v not in vset:
                continue
            t = (v.co.z - z0) / max(z1 - z0, 0.001)
            if rnd is not None and jitter:
                t += rnd.uniform(-jitter, jitter)
            c = _mix(low, high, t)
            if top is not None:
                n = v.normal.z
                if n > top_from:
                    k = min(1.0, (n - top_from) / (1.0 - top_from) * 1.6)
                    ct = rgb(top)
                    c = [c[i] + (ct[i] - c[i]) * k for i in range(3)] + [1.0]
            loop[b.color] = c


def _leaf_clump(b, center, radii, rnd, low, high, segments=10, rings=7):
    """Tufo de folhas: esfera com calombos, mais clara em cima e escura embaixo."""
    res = bmesh.ops.create_uvsphere(b.bm, u_segments=segments, v_segments=rings, radius=1.0)
    verts = res["verts"]
    lobes = _lobes(rnd, 6, 0.28)
    for v in verts:
        d = v.co.normalized()
        v.co = d * _bulge(d, lobes)
        if v.co.z < -0.55:
            v.co.z = -0.55 + (v.co.z + 0.55) * 0.4
    m = Matrix.LocRotScale(Vector(center), Euler((0, 0, rnd.uniform(0, 6.28))), Vector(radii))
    bmesh.ops.transform(b.bm, matrix=m, verts=verts)
    bmesh.ops.recalc_face_normals(b.bm, faces=list({f for v in verts for f in v.link_faces}))
    b.bm.normal_update()
    _paint_gradient(b, verts, center[2] - radii[2] * 0.8, center[2] + radii[2] * 0.9, low, high, rnd=rnd, jitter=0.06)
    return verts


def _branch(b, start, end, r0, r1, color, segments=6):
    """Galho reto de `start` até `end`."""
    s, e = Vector(start), Vector(end)
    d = e - s
    res = bmesh.ops.create_cone(b.bm, cap_ends=True, segments=segments, radius1=r0, radius2=r1, depth=d.length)
    rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    m = Matrix.Translation(s) @ rot @ Matrix.Translation((0, 0, d.length / 2))
    verts = b._add(res["verts"], color, m)
    for f in {f for v in verts for f in v.link_faces}:
        f.smooth = True
    return verts


def _peak_height(x, y, peaks):
    """Altura do relevo num ponto: picos em sino com contorno irregular,
    juntos por um máximo suave (vales entre eles, sem degraus)."""
    total = 0.0
    for px, py, ph, pr, phase in peaks:
        dx, dy = x - px, y - py
        d = math.hypot(dx, dy)
        a = math.atan2(dy, dx)
        d *= 1.0 + 0.16 * math.sin(a * 5 + phase) + 0.08 * math.sin(a * 9 + phase * 2.3)
        s = max(0.0, 1.0 - d / pr)
        h = ph * s * s * (3 - 2 * s)
        # ruga das encostas: sulcos descendo do cume
        h *= 1.0 - 0.07 * (1 - abs(math.sin(a * 7 + phase))) * s
        total += h ** 4
    return total ** 0.25


def _ridge(b, x_range, y_range, cells, peaks, palette, mask=None):
    """Serra feita de uma grade de alturas (frente em +Y), pintada por altura e
    inclinação: mata embaixo, verde-claro nas partes altas e rocha nas encostas
    íngremes. `palette` = (base, meio, topo, rocha, altura do topo)."""
    (x0, x1), (y0, y1), (nx, ny) = x_range, y_range, cells
    grid = []
    for j in range(ny + 1):
        row = []
        for i in range(nx + 1):
            x = x0 + (x1 - x0) * i / nx
            y = y0 + (y1 - y0) * j / ny
            z = _peak_height(x, y, peaks)
            if mask:
                z *= mask(x, y)
            row.append(b.bm.verts.new((x, y, max(z, 0.0) - 1.0)))
        grid.append(row)
    faces = []
    for j in range(ny):
        for i in range(nx):
            faces.append(b.bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i])))
    verts = [v for row in grid for v in row]
    bmesh.ops.recalc_face_normals(b.bm, faces=faces)
    for f in faces:
        if f.normal.z < 0:
            f.normal_flip()
    b.bm.normal_update()
    base, mid, top, rock, top_height = palette
    for f in faces:
        f.smooth = True
        for loop in f.loops:
            v = loop.vert
            t = (v.co.z + 1.0) / top_height
            c = _mix(base, mid, t * 1.6) if t < 0.62 else _mix(mid, top, (t - 0.62) / 0.38)
            steep = 1.0 - v.normal.z
            if steep > 0.32:
                k = min(1.0, (steep - 0.32) * 3.0) * min(1.0, t * 2.5)
                cr = rgb(rock)
                c = [c[i] + (cr[i] - c[i]) * k for i in range(3)] + [1.0]
            loop[b.color] = c

    heights = [[v.co.z for v in row] for row in grid]  # cópia: o bmesh pode mudar depois

    def height(x, y):
        """Altura da grade já montada (interpolada), para apoiar peças nela."""
        fi = min(max((x - x0) / (x1 - x0) * nx, 0.0), nx - 1e-6)
        fj = min(max((y - y0) / (y1 - y0) * ny, 0.0), ny - 1e-6)
        i, j = int(fi), int(fj)
        u, v = fi - i, fj - j
        z00, z10 = heights[j][i], heights[j][i + 1]
        z01, z11 = heights[j + 1][i], heights[j + 1][i + 1]
        return (z00 * (1 - u) + z10 * u) * (1 - v) + (z01 * (1 - u) + z11 * u) * v

    b.ridge_height = height
    return verts


def _hill_trees(b, rnd, peaks, mask, count, x_range, y_range, low, high, size, max_height):
    """Tufos de árvores espalhados pelas encostas baixas, vistos de longe."""
    placed = 0
    tries = 0
    while placed < count and tries < count * 30:
        tries += 1
        x = rnd.uniform(*x_range)
        y = rnd.uniform(*y_range)
        def height(px, py):
            return _peak_height(px, py, peaks) * (mask(px, py) if mask else 1.0) - 1.0

        z = height(x, y)
        if z < 1.0 or z > max_height:
            continue
        # só nas encostas suaves: nas íngremes a grade da serra foge da conta
        # exata e o tufo ficaria boiando na frente da montanha
        slope = max(abs(height(x + 2, y) - height(x - 2, y)), abs(height(x, y + 2) - height(x, y - 2))) / 4.0
        if slope > TREE_MAX_SLOPE:
            continue
        r = size * rnd.uniform(0.8, 1.3)
        _leaf_clump(b, (x, y, z + r * 0.1), (r, r, r * 0.9), rnd, low, high, segments=7, rings=5)
        placed += 1


# ---------------------------------------------------------------- peças
def fence():
    """Um lance de cerca de 2,5 m, centrado na origem e correndo em X."""
    b = Builder("Fence")
    for x in (-1.25, 1.25):
        b.box((x, 0, 0.5), (0.16, 0.16, 1.0), WOOD_DARK)
        b.prism((x, 0, 1.0), (0.16, 0.16, 0.08), WOOD_DARK)
    b.box((0, 0, 0.85), (2.5, 0.09, 0.14), WOOD)
    b.box((0, 0, 0.45), (2.5, 0.09, 0.12), WOOD)
    return b.finish()


def hydrangea(name, flowers, seed):
    rnd = random.Random(seed)
    b = Builder(name)
    for x, y, r in ((-0.35, 0.0, 0.42), (0.3, 0.05, 0.45), (0.0, -0.15, 0.5)):
        b.sphere((x, y, r * 0.8), (r, r, r * 0.85), LEAF if rnd.random() < 0.6 else LEAF_LIGHT, segments=8, rings=5)
    for _ in range(6):
        a = rnd.uniform(0, 2 * math.pi)
        d = rnd.uniform(0.1, 0.55)
        z = rnd.uniform(0.6, 0.85)
        r = rnd.uniform(0.15, 0.21)
        b.sphere((math.cos(a) * d * 1.1, math.sin(a) * d * 0.6 + 0.1, z), (r * 1.15, r * 1.15, r),
                 rnd.choice(flowers), segments=7, rings=4)
    return b.finish()


def lamp_post():
    """Poste vitoriano com braço e faixa azul de Joinville voltada para a pista."""
    b = Builder("LampPost")
    b.cylinder((0, 0, 0), 0.2, 0.16, 0.5, LAMP_GREEN, segments=8)
    b.cylinder((0, 0, 0.5), 0.07, 0.06, 3.6, LAMP_GREEN, segments=8)
    b.cylinder((0, 0, 4.1), 0.12, 0.08, 0.12, LAMP_GREEN, segments=8)
    # lanterna no topo
    b.box((0, 0, 4.42), (0.3, 0.3, 0.45), LAMP_GLASS)
    b.cylinder((0, 0, 4.64), 0.24, 0.02, 0.28, LAMP_GREEN, segments=4, rot=(0, 0, 45))
    b.box((0, 0, 4.2), (0.36, 0.36, 0.06), LAMP_GREEN)
    # braço e faixa (a faixa fica na frente, virada para quem vem pela pista)
    b.box((0, 0.42, 3.4), (0.05, 0.84, 0.05), LAMP_GREEN)
    b.box((0, 0.42, 2.25), (0.05, 0.84, 0.05), LAMP_GREEN)
    b.box((0.0, 0.46, 2.82), (0.03, 0.72, 1.1), BANNER)
    # flor branca estilizada na faixa (dos dois lados)
    for side in (-1, 1):
        for a in range(5):
            ang = a * 2 * math.pi / 5
            b.sphere((side * 0.025, 0.46 + math.cos(ang) * 0.1, 2.95 + math.sin(ang) * 0.1), (0.015, 0.07, 0.07), WHITE,
                     segments=6, rings=4)
        b.box((side * 0.02, 0.46, 2.6), (0.01, 0.5, 0.05), WHITE)
    return b.finish()


def palm(seed=3):
    """Palmeira: tronco curvo com anéis, coquinhos e folhas de verdade
    (talo curvo que cai para fora, com folíolos dos dois lados)."""
    rnd = random.Random(seed)
    b = Builder("Palm")
    # tronco: gomos que afinam e se curvam, cada um com um anel saliente no topo
    z = 0.0
    x = 0.0
    seg = 0.55
    rings = 12
    for i in range(rings):
        r = 0.21 - i * 0.007 + (0.05 if i == 0 else 0.0)
        tilt = 2 + i * 1.3
        x += 0.02 + i * 0.011
        b.cylinder((x, 0, z), r, r * 0.9, seg + 0.03, TRUNK if i % 2 else TRUNK_DARK, segments=9, rot=(0, tilt, 0), smooth=True)
        # anel: um disquinho mais largo e escuro no topo do gomo
        ring_base = Vector((x, 0, z)) + Euler((0, math.radians(tilt), 0)).to_matrix() @ Vector((0, 0, seg * 0.88))
        b.cylinder(tuple(ring_base), r * 1.12, r * 0.95, 0.08, TRUNK_DARK, segments=9, rot=(0, tilt, 0))
        z += seg * 0.99
    top = Vector((x + 0.12, 0, z + 0.05))
    b.sphere(top, (0.28, 0.28, 0.24), TRUNK_DARK, segments=9, rings=5)
    # coquinhos embaixo da copa
    for k in range(4):
        a = k * math.pi / 2 + 0.4
        c = top + Vector((math.cos(a) * 0.24, math.sin(a) * 0.24, -0.22 - (k % 2) * 0.08))
        b.sphere(tuple(c), (0.15, 0.15, 0.17), COCONUT, segments=8, rings=5)
    # folhas em duas camadas: as de baixo caem mais, as de cima ficam mais em pé
    fronds = [(k * 2 * math.pi / 8 + rnd.uniform(-0.18, 0.18), rnd.uniform(2.5, 3.0), rnd.uniform(0.9, 1.3), 0.0)
              for k in range(8)]
    fronds += [((k + 0.5) * 2 * math.pi / 5 + rnd.uniform(-0.2, 0.2), rnd.uniform(1.8, 2.2), rnd.uniform(0.3, 0.55), 0.55)
               for k in range(5)]
    for n, (a, length, droop, lift) in enumerate(fronds):
        _palm_frond(b, rnd, top, a, length, droop, lift, n)
    return b.finish()


def _palm_frond(b, rnd, top, angle, length, droop, lift, index):
    """Uma folha de palmeira: talo em arco e folíolos finos dos dois lados,
    com verso (cada folíolo é visto de cima e de baixo)."""
    d = Vector((math.cos(angle), math.sin(angle), 0))
    side = Vector((-d.y, d.x, 0))
    steps = 12

    def spine(t):
        # sobe um pouco e cai em arco até a ponta
        return top + d * (length * t) + Vector((0, 0, lift * t + 0.35 * t - (droop + 0.35) * t * t))

    points = [spine(i / steps) for i in range(steps + 1)]
    light = index % 2 == 0
    for i in range(1, steps):
        t = i / steps
        p0, p1 = points[i], points[i + 1]
        forward = (p1 - p0).normalized()
        width = 0.66 * math.sin(math.pi * min(1.0, t * 1.15)) + 0.12
        for sgn in (-1, 1):
            tip = p0 + side * (sgn * width) + forward * 0.32 + Vector((0, 0, -0.22 * width - rnd.uniform(0, 0.06)))
            base_a = p0 + Vector((0, 0, 0.02))
            base_b = p0 + forward * 0.24 + Vector((0, 0, 0.02))
            color = LEAF_LIGHT if (light ^ (i % 2 == 0)) else PALM
            if t > 0.78:
                color = LEAF_TIP
            vs = [b.bm.verts.new(p) for p in (base_a, base_b, tip)]
            front = b.bm.faces.new(vs if sgn > 0 else (vs[0], vs[2], vs[1]))
            down = Vector((0, 0, -0.025))
            bs = [b.bm.verts.new(v.co + down) for v in vs]
            back = b.bm.faces.new((bs[0], bs[2], bs[1]) if sgn > 0 else bs)
            b._paint([front], color)
            b._paint([back], LEAF)
    # talo: fita fina ao longo do arco
    for i in range(steps):
        p0, p1 = points[i], points[i + 1]
        w = side * (0.05 * (1 - i / steps) + 0.015)
        vs = [b.bm.verts.new(p) for p in (p0 - w, p1 - w, p1 + w, p0 + w)]
        b._paint([b.bm.faces.new(vs)], STALK)
        bs = [b.bm.verts.new(v.co + Vector((0, 0, -0.03))) for v in vs]
        b._paint([b.bm.faces.new(list(reversed(bs)))], STALK)


def tree(seed=5):
    """Árvore do calçadão: tronco com dois galhos e copa de tufos com degradê."""
    rnd = random.Random(seed)
    b = Builder("Tree")
    trunk = b.cylinder((0, 0, 0), 0.26, 0.17, 2.4, TRUNK_DARK, segments=8, smooth=True)
    _paint_gradient(b, trunk, 0, 2.4, TRUNK_DARK, TRUNK)
    for a in (0.6, 3.4):
        _branch(b, (0, 0, 1.9), (math.cos(a) * 0.9, math.sin(a) * 0.9, 3.0), 0.11, 0.06, TRUNK_DARK)
    clumps = [((0, 0, 3.7), 1.45), ((0.85, 0.3, 3.2), 1.1), ((-0.8, -0.2, 3.25), 1.1),
              ((0.2, -0.8, 3.0), 1.0), ((-0.2, 0.8, 3.1), 1.0), ((0.1, 0.1, 4.5), 0.95)]
    for c, r in clumps:
        c = (c[0] + rnd.uniform(-0.1, 0.1), c[1] + rnd.uniform(-0.1, 0.1), c[2])
        _leaf_clump(b, c, (r, r, r * 0.85), rnd, LEAF_SHADE, LEAF_SUN)
    return b.finish()


def _timber_wall(b, rnd, axis, plane, span, z0, floor_h, beam, window_bays, door_bay=None):
    """Vigas de um andar numa parede: frechal embaixo, montantes, mãos-francesas
    nas pontas e cruz de santo andré embaixo das janelas. `axis` = "x" para a
    parede da frente (corre em X, em y = plane) ou "y" para as laterais (corre em
    Y, em x = plane)."""
    sign = 1 if plane > 0 else -1

    def put(u, z, size_u, size_z, rot=0.0):
        if axis == "x":
            b.box((u, plane, z), (size_u, 0.07, size_z), TIMBER, rot=(0, -rot, 0))
        else:
            b.box((plane, u, z), (0.07, size_u, size_z), TIMBER, rot=(rot * sign, 0, 0))

    put(0, z0 + beam / 2, span, beam)
    put(0, z0 + floor_h - beam / 2, span, beam)
    bays = len(window_bays)
    w = (span - beam) / bays
    for i in range(bays + 1):
        put(-span / 2 + beam / 2 + i * w, z0 + floor_h / 2, beam, floor_h)
    for i in range(bays):
        u0 = -span / 2 + beam / 2 + i * w
        uc = u0 + w / 2
        if i in (0, bays - 1) and not window_bays[i]:
            # mão-francesa: diagonal de canto a canto do vão da ponta
            sgn = 1 if i == 0 else -1
            ang = math.degrees(math.atan2(floor_h - beam, w)) * sgn
            put(uc, z0 + floor_h / 2, math.hypot(w, floor_h - beam) * 0.98, beam * 0.9, ang)
        elif window_bays[i] and i != door_bay:
            # cruz embaixo da janela, entre o frechal e o peitoril
            sill = z0 + 0.95
            hh = sill - z0 - beam
            ang = math.degrees(math.atan2(hh, w - beam))
            for sg in (1, -1):
                put(uc, z0 + beam + hh / 2, math.hypot(w - beam, hh) * 0.95, beam * 0.7, ang * sg)
            put(uc, sill, w - beam, beam * 0.8)


def _window(b, rnd, axis, plane, u, z, shutter, flowers=True):
    """Janela de 4 vidros com moldura branca, venezianas abertas, peitoril e
    floreira. Desenhada na parede (axis "x" frente, "y" lateral)."""
    out = 1 if plane > 0 else -1

    def put(du, dz, size_u, size_z, depth, color, push=0.0):
        if axis == "x":
            b.box((u + du, plane + out * push, z + dz), (size_u, depth, size_z), color)
        else:
            b.box((plane + out * push, u + du, z + dz), (depth, size_u, size_z), color)

    put(0, 0, 0.95, 1.2, 0.06, WHITE, 0.02)
    put(0, 0, 0.78, 1.02, 0.06, WINDOW, 0.04)
    put(0, 0, 0.06, 1.02, 0.05, WHITE, 0.07)
    put(0, 0.05, 0.78, 0.06, 0.05, WHITE, 0.07)
    for side in (-1, 1):  # venezianas abertas, com ripas
        put(side * 0.72, 0, 0.42, 1.12, 0.05, shutter, 0.05)
        for k in range(4):
            put(side * 0.72, -0.4 + k * 0.27, 0.36, 0.04, 0.03, _hex(_mix(shutter, "#000000", 0.25)), 0.08)
    put(0, -0.66, 1.1, 0.08, 0.2, WHITE, 0.1)  # peitoril
    if flowers:
        put(0, -0.82, 1.0, 0.2, 0.28, WOOD_DARK, 0.18)
        for k in range(5):
            du = -0.4 + k * 0.2
            color = rnd.choice((FLOWER_RED, FLOWER_RED, "#F28AB0", "#FFD24A", LEAF_LIGHT))
            if axis == "x":
                b.sphere((u + du, plane + out * 0.24, z - 0.68), (0.12, 0.12, 0.1), color, segments=6, rings=4)
            else:
                b.sphere((plane + out * 0.24, u + du, z - 0.68), (0.12, 0.12, 0.1), color, segments=6, rings=4)


def house(name, width, floors, roof_color, seed, plaster=PLASTER, shutter="#3F8A5A"):
    """Casa enxaimel de Joinville: base de pedra, reboco claro entre vigas
    escuras (frente e laterais), andar de cima um pouco saliente, janelas com
    venezianas e floreiras, porta com degrau e lampião, oitão de reboco com
    vigas nas laterais e telhado de telhas com água-furtada e chaminé.
    Frente em +Y (vira para a rua); a parede da frente fica em y = depth / 2."""
    rnd = random.Random(seed)
    b = Builder(name)
    depth = 6.0
    floor_h = 2.7
    plinth = 0.5
    beam = 0.16
    jetty = 0.18  # andar de cima avança sobre a rua
    h = plinth + floors * floor_h
    front = depth / 2
    # base de pedra, com pedras desencontradas na frente
    b.box((0, 0, plinth / 2), (width + 0.12, depth + 0.12, plinth), STONE)
    for k in range(int(width / 0.55)):
        x = -width / 2 + 0.3 + k * 0.55 + rnd.uniform(-0.05, 0.05)
        b.box((x, front + 0.07, plinth / 2 + rnd.uniform(-0.08, 0.08)), (0.46, 0.04, 0.2),
              _hex(_mix(STONE, "#7A746C", rnd.uniform(0.2, 0.6))))
    bays = max(3, round(width / 1.9))
    door_bay = bays // 2
    for f in range(floors):
        z0 = plinth + f * floor_h
        grow = jetty if f > 0 else 0.0
        wall_front = front + grow
        b.box((0, grow / 2, z0 + floor_h / 2), (width, depth + grow, floor_h), plaster)
        if f > 0:  # cachorros de madeira segurando o andar saliente
            for i in range(bays + 1):
                x = -width / 2 + beam / 2 + i * (width - beam) / bays
                b.box((x, front + jetty / 2, z0 - 0.06), (beam, jetty + 0.1, 0.14), TIMBER)
        windows = [0 < i < bays - 1 for i in range(bays)]
        _timber_wall(b, rnd, "x", wall_front + 0.035, width, z0, floor_h, beam, windows,
                     door_bay if f == 0 else None)
        for side in (-1, 1):
            side_bays = [False, True, False]
            _timber_wall(b, rnd, "y", side * (width / 2 + 0.035), depth + grow, z0, floor_h, beam, side_bays)
            _window(b, rnd, "y", side * (width / 2 + 0.035), grow / 2, z0 + 1.6, shutter, flowers=f > 0)
        for i in range(bays):
            if not windows[i]:
                continue
            x = -width / 2 + beam / 2 + (i + 0.5) * (width - beam) / bays
            if f == 0 and i == door_bay:
                # porta de tábuas com moldura, degrau, cobertura e lampião
                b.box((x, wall_front + 0.04, z0 + 1.05), (1.05, 0.08, 2.1), TIMBER)
                b.box((x, wall_front + 0.07, z0 + 1.0), (0.88, 0.06, 1.95), WOOD)
                for k in range(3):
                    b.box((x - 0.3 + k * 0.3, wall_front + 0.1, z0 + 1.0), (0.05, 0.03, 1.85), WOOD_DARK)
                b.sphere((x + 0.3, wall_front + 0.13, z0 + 1.0), (0.04, 0.04, 0.04), GOLD, segments=6, rings=4)
                b.box((x, wall_front + 0.3, plinth - 0.1), (1.3, 0.6, 0.2), STONE)
                b.prism((x, wall_front + 0.3, z0 + 2.25), (1.4, 0.7, 0.35), roof_color)
                b.box((x + 0.75, wall_front + 0.12, z0 + 1.9), (0.08, 0.2, 0.08), LAMP_GREEN)
                b.box((x + 0.75, wall_front + 0.22, z0 + 1.75), (0.16, 0.16, 0.24), LAMP_GLASS)
                continue
            _window(b, rnd, "x", wall_front + 0.035, x, z0 + 1.55, shutter, flowers=f > 0 or rnd.random() < 0.6)
    # oitões (triângulos de reboco nas laterais) com vigas
    roof_h = 3.2
    full_depth = depth + jetty
    yc = jetty / 2
    b.prism((0, yc, h), (width, full_depth, roof_h), plaster)
    for side in (-1, 1):
        x = side * (width / 2 + 0.04)
        b.box((x, yc, h + beam / 2), (0.07, full_depth, beam), TIMBER)
        b.box((x, yc, h + roof_h * 0.45), (0.07, full_depth * 0.55, beam), TIMBER)
        b.box((x, yc, h + roof_h / 2), (0.07, beam, roof_h), TIMBER)
        ang = math.degrees(math.atan2(roof_h, full_depth / 2))
        for sy in (-1, 1):
            b.box((x, yc + sy * full_depth / 4, h + roof_h / 2), (0.07, math.hypot(full_depth / 2, roof_h), beam),
                  TIMBER, rot=(-ang * sy, 0, 0))
        # janelinha redonda do sótão
        b.cylinder((x, yc, h + roof_h * 0.68), 0.32, 0.32, 0.06, WHITE, segments=12, rot=(0, 90 * side, 0))
        b.cylinder((x + side * 0.02, yc, h + roof_h * 0.68), 0.24, 0.24, 0.06, WINDOW, segments=12,
                   rot=(0, 90 * side, 0))
    # telhado: duas águas de telha com beiral, fileiras de telhas e cumeeira
    over_x, over_y, thick = 0.45, 0.55, 0.16
    run = full_depth / 2 + over_y
    ang = math.atan2(roof_h, full_depth / 2)
    slope = run / math.cos(ang)
    dark = _hex(_mix(roof_color, "#000000", 0.38))
    for sy in (-1, 1):
        cy = yc + sy * (full_depth / 2 + over_y) / 2
        cz = h + roof_h - ((full_depth / 2 + over_y) / 2) * math.tan(ang) + thick * 0.6
        rot = (-math.degrees(ang) * sy, 0, 0)
        b.box((0, cy, cz), (width + 2 * over_x, slope, thick), roof_color, rot=rot)
        for k in range(1, 7):  # fileiras de telhas
            t = k / 7.0
            ry = yc + sy * (full_depth / 2 + over_y) * t
            rz = h + roof_h - (full_depth / 2 + over_y) * t * math.tan(ang) + thick * 2.1
            b.box((0, ry, rz), (width + 2 * over_x, 0.12, 0.1), dark, rot=rot)
    b.cylinder((-width / 2 - over_x, yc, h + roof_h + 0.1), 0.13, 0.13, width + 2 * over_x, dark, segments=8,
               rot=(0, 90, 0))
    # água-furtada na água da frente (só na casa larga)
    if width >= 7.5:
        dz = h + roof_h * 0.35
        dy = yc + (roof_h - (dz - h)) / math.tan(ang) * 0.95
        b.box((0, dy - 0.4, dz + 0.55), (1.5, 1.6, 1.3), plaster)
        b.prism((0, dy - 0.4, dz + 1.2), (1.8, 1.9, 0.75), roof_color)
        _window(b, rnd, "x", dy + 0.41, 0, dz + 0.6, shutter, flowers=False)
    # chaminé de tijolo com chapéu
    cx = width * 0.28
    b.box((cx, yc - 0.9, h + roof_h * 0.6), (0.6, 0.6, roof_h * 0.9), "#9C5A44")
    b.box((cx, yc - 0.9, h + roof_h * 1.05 + 0.05), (0.78, 0.78, 0.12), STONE)
    return b.finish()


def church():
    b = Builder("Church")
    b.box((0, -6, 4), (8, 14, 8), CHURCH_WALL)
    b.prism((0, -6, 8), (14.2, 8.4, 5), CHURCH_ROOF, rot=(0, 0, 90))
    b.box((0, 2.5, 9), (4, 4, 18), CHURCH_WALL)
    for x in (-1.0, 1.0):
        b.box((x, 4.52, 13.5), (0.6, 0.06, 2.2), WINDOW)
    b.cylinder((0, 2.5, 18), 2.9, 0.1, 12, CHURCH_ROOF, segments=8, rot=(0, 0, 22.5))
    for x, y in ((-2, 0.5), (2, 0.5), (-2, 4.5), (2, 4.5)):
        b.cylinder((x, y, 18), 0.45, 0.02, 3, CHURCH_ROOF, segments=6)
    b.cylinder((0, 2.5, 30), 0.05, 0.05, 1.2, WOOD_DARK, segments=4)
    return b.finish()


def bridge():
    """Ponte de treliça em arco, com 60 m de vão, para o fundo."""
    b = Builder("Bridge")
    span = 60.0
    rise = 11.0
    n = 16
    for side in (-1, 1):
        y = side * 4.0
        pts = []
        for i in range(n + 1):
            t = i / n
            x = -span / 2 + t * span
            pts.append((x, 2.0 + rise * 4 * t * (1 - t)))
        for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
            ang = math.degrees(math.atan2(z1 - z0, x1 - x0))
            b.box(((x0 + x1) / 2, y, (z0 + z1) / 2), (math.hypot(x1 - x0, z1 - z0) + 0.2, 0.5, 0.6), BRIDGE, rot=(0, -ang, 0))
        for i, (x, z) in enumerate(pts[1:-1], 1):
            b.box((x, y, (z + 2.0) / 2), (0.3, 0.3, z - 2.0), BRIDGE)
            if i < n:
                x1, z1 = pts[i + 1]
                if i % 2:
                    ang = math.degrees(math.atan2(z1 - 2.0, x1 - x))
                    b.box(((x + x1) / 2, y, (2.0 + z1) / 2), (math.hypot(x1 - x, z1 - 2.0), 0.22, 0.22), BRIDGE, rot=(0, -ang, 0))
    b.box((0, 0, 1.6), (span + 4, 8.6, 0.8), BRIDGE)
    for x in (-span / 2 - 1, span / 2 + 1):
        b.box((x, 0, -3), (4, 10, 9), STONE)
    for i in range(1, 8):
        x = -span / 2 + i * span / 8
        b.box((x, 0, 2.0 + rise * 0.9), (0.25, 8.0, 0.25), BRIDGE)
    return b.finish()


def hills():
    """Morros de fundo do calçadão: serra verde de encostas suaves, com tufos de
    árvores nas partes baixas e pedra aparecendo nos trechos íngremes.
    Frente (+Y) virada para a pista."""
    rnd = random.Random(11)
    b = Builder("Hills")
    peaks = []
    for k in range(9):
        x = -110 + k * 27 + rnd.uniform(-7, 7)
        peaks.append((x, rnd.uniform(-34, -14), rnd.uniform(34, 56), rnd.uniform(34, 46), rnd.uniform(0, 6.28)))
    for k in range(4):  # morrinhos na frente, mais baixos
        peaks.append((-90 + k * 60 + rnd.uniform(-10, 10), rnd.uniform(0, 8), rnd.uniform(14, 22),
                      rnd.uniform(22, 30), rnd.uniform(0, 6.28)))
    palette = (HILL_DARK, HILL, HILL_TOP, HILL_ROCK, 56.0)
    _ridge(b, (-135, 135), (-70, 26), (72, 22), peaks, palette)
    _hill_trees(b, rnd, peaks, None, 80, (-120, 120), (-30, 22), HILL_DARK, HILL_TOP, 2.2, 30)
    return b.finish()


# ---------------------------------------------------------------- floresta
def forest_tree(name, seed, height, crown):
    """Árvore da mata atlântica: tronco alto com sapopemas, galhos abertos
    e copa larga de tufos (escuros por baixo, iluminados em cima)."""
    b = Builder(name)
    _forest_tree_into(b, random.Random(seed), Vector((0, 0, 0)), height, crown)
    return b.finish()


def _forest_tree_into(b, rnd, at, height, crown):
    """Monta uma árvore da mata em `at` dentro de um Builder já aberto."""
    trunk = b.cylinder(tuple(at), 0.36, 0.2, height, BARK_DARK, segments=9, smooth=True)
    _paint_gradient(b, trunk, at.z, at.z + height, BARK_DARK, BARK)
    # sapopemas (raízes em aba) na base
    for k in range(5):
        a = k * 2 * math.pi / 5 + rnd.uniform(-0.2, 0.2)
        d = Vector((math.cos(a), math.sin(a), 0))
        _branch(b, at + d * 0.15 + Vector((0, 0, 1.0)), at + d * 0.75 + Vector((0, 0, -0.05)), 0.12, 0.07,
                BARK_DARK, segments=5)
    # galhos abrindo para a copa
    tips = []
    for k in range(4):
        a = k * math.pi / 2 + rnd.uniform(-0.3, 0.3)
        d = Vector((math.cos(a), math.sin(a), 0))
        z = height * rnd.uniform(0.72, 0.85)
        tip = at + d * rnd.uniform(1.3, 1.8) + Vector((0, 0, height + rnd.uniform(-0.2, 0.4)))
        _branch(b, tuple(at + Vector((0, 0, z))), tuple(tip), 0.13, 0.06, BARK_DARK)
        tips.append(tip)
    # copa: um tufo por galho, um no topo e o resto em volta
    spots = [t + Vector((0, 0, 0.35)) for t in tips] + [at + Vector((0, 0, height + 0.9))]
    while len(spots) < crown:
        a = rnd.uniform(0, 2 * math.pi)
        d = rnd.uniform(0.6, 1.9)
        spots.append(at + Vector((math.cos(a) * d, math.sin(a) * d, height + rnd.uniform(-0.4, 1.0))))
    for s in spots:
        r = rnd.uniform(1.05, 1.5)
        _leaf_clump(b, tuple(s), (r, r, r * 0.72), rnd, FOREST_SHADE, FOREST_SUN, segments=9, rings=6)


def araucaria(seed=21):
    """Araucária: tronco reto e copa em taça, com galhos que sobem nas pontas
    e tufos achatados de agulhas (escuros por baixo, claros em cima)."""
    rnd = random.Random(seed)
    b = Builder("Araucaria")
    height = 8.5
    trunk = b.cylinder((0, 0, 0), 0.3, 0.15, height + 0.3, BARK, segments=9, smooth=True)
    _paint_gradient(b, trunk, 0, height, BARK_DARK, BARK)
    layers = ((height - 1.9, 2.5, 7), (height - 1.0, 2.9, 7), (height - 0.2, 2.4, 6), (height + 0.4, 1.3, 4))
    for layer, (z, reach, count) in enumerate(layers):
        for k in range(count):
            a = k * 2 * math.pi / count + layer * 0.45 + rnd.uniform(-0.15, 0.15)
            d = Vector((math.cos(a), math.sin(a), 0))
            elbow = Vector((0, 0, z)) + d * reach * 0.75 + Vector((0, 0, 0.15))
            tip = Vector((0, 0, z)) + d * reach + Vector((0, 0, 0.75))
            _branch(b, (0, 0, z), tuple(elbow), 0.08, 0.06, BARK_DARK, segments=5)
            _branch(b, tuple(elbow), tuple(tip), 0.06, 0.04, BARK_DARK, segments=5)
            r = rnd.uniform(0.72, 0.85)
            _leaf_clump(b, tuple(tip + Vector((0, 0, 0.05))), (r, r, 0.32), rnd, ARAUCARIA_SHADE, ARAUCARIA_SUN,
                        segments=9, rings=5)
    return b.finish()


def fern(seed=31):
    """Samambaia: folhas compridas e arqueadas saindo do centro."""
    rnd = random.Random(seed)
    b = Builder("Fern")
    for k in range(9):
        a = k * 2 * math.pi / 9 + rnd.uniform(-0.2, 0.2)
        length = rnd.uniform(0.8, 1.15)
        d = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-d.y, d.x, 0))
        steps = 5
        pts = [d * (length * t / steps) + Vector((0, 0, 0.55 * (t / steps) - 0.6 * (t / steps) ** 2 + 0.05))
               for t in range(steps + 1)]
        for i in range(steps):
            w = 0.16 * math.sin(math.pi * (i + 0.5) / steps) + 0.03
            vs = [b.bm.verts.new(p) for p in (pts[i] - side * w, pts[i + 1] - side * w * 0.6,
                                              pts[i + 1] + side * w * 0.6, pts[i] + side * w)]
            color = FERN if (i + k) % 2 else FERN_DARK
            b._paint([b.bm.faces.new(vs)], color)
            bs = [b.bm.verts.new(v.co + Vector((0, 0, -0.02))) for v in vs]
            b._paint([b.bm.faces.new(list(reversed(bs)))], FERN_DARK)
    return b.finish()


ROCK_WAIST = -0.25  # altura (na esfera de raio 1) onde a pedra começa a afinar para a base
ROCK_BASE_STRETCH = 1.4  # estica a parte de baixo, para os calombos não deixarem a base acima do chão
ROCK_BURIED = -0.12  # as pedras soltas entram um pouco na terra, para não abrir fresta na ladeira


def _rock(b, center, radii, rnd, colors=(ROCK, ROCK_DARK, ROCK_LIGHT), moss=True, detail=3, ground=None):
    """Pedra arredondada: esfera com calombos largos, base achatada, degradê do
    escuro (embaixo) para o claro (em cima) e musgo no topo. `ground` é a
    altura do chão onde ela se apoia; sem ele, a base fica logo abaixo do
    meio (só para pedras encaixadas em outra peça, senão elas flutuam)."""
    res = bmesh.ops.create_icosphere(b.bm, subdivisions=detail, radius=1.0)
    verts = res["verts"]
    lobes = _lobes(rnd, 7, 0.22)
    cut = rnd.uniform(0.7, 0.85)  # topo levemente aplainado, como pedra de rio
    base_z = ROCK_WAIST if ground is None else min(ROCK_WAIST, (ground - center[2]) / radii[2])
    waist = math.sqrt(1.0 - ROCK_WAIST ** 2)  # raio da esfera na altura da cintura
    for v in verts:
        d = v.co.normalized()
        v.co = d * _bulge(d, lobes)
        if v.co.z > cut:
            v.co.z = cut + (v.co.z - cut) * 0.35
        # abaixo da cintura a pedra afina pouco, para assentar com a base larga
        r = math.hypot(d.x, d.y)
        if d.z < ROCK_WAIST and r > 0.0:
            widen = math.sqrt(waist / r)
            v.co.x *= widen
            v.co.y *= widen
        if ground is not None and v.co.z < ROCK_WAIST:
            v.co.z = ROCK_WAIST + (v.co.z - ROCK_WAIST) * ROCK_BASE_STRETCH
        v.co.z = max(v.co.z, base_z)
    m = Matrix.LocRotScale(Vector(center), Euler((0, 0, rnd.uniform(0, 6.28))), Vector(radii))
    bmesh.ops.transform(b.bm, matrix=m, verts=verts)
    bmesh.ops.recalc_face_normals(b.bm, faces=list({f for v in verts for f in v.link_faces}))
    b.bm.normal_update()
    base, dark, light = colors
    z0 = center[2] + radii[2] * base_z
    z1 = center[2] + radii[2] * cut
    _paint_gradient(b, verts, z0, z1, dark, light, top=MOSS if moss else None, top_from=0.62, rnd=rnd, jitter=0.08)
    # a base apoiada no chão fica chapada, sem degradê
    for f in {f for v in verts for f in v.link_faces}:
        if f.normal.z < -0.9:
            f.smooth = False


def rock_small(seed=41):
    rnd = random.Random(seed)
    b = Builder("RockSmall")
    _rock(b, (0, 0, 0.2), (0.55, 0.45, 0.38), rnd, ground=ROCK_BURIED)
    _rock(b, (0.5, 0.25, 0.12), (0.28, 0.25, 0.2), rnd, ground=ROCK_BURIED)
    return b.finish()


def boulder(seed=51):
    """Pedra grande da pista (no lugar do caixote): 1,5 m de largura, 1,6 m de altura."""
    rnd = random.Random(seed)
    b = Builder("Boulder")
    _rock(b, (0, 0, 0.78), (0.78, 0.6, 0.85), rnd, ground=0.0)
    _rock(b, (0.45, 0.2, 0.3), (0.38, 0.35, 0.32), rnd, ground=0.0)
    _rock(b, (-0.5, -0.15, 0.25), (0.3, 0.3, 0.26), rnd, ground=0.0)
    return b.finish()


def tree_wall(seed=61):
    """Mata fechada no fundo da curva fechada da floresta (11,5 m de largura,
    frente em +Y): duas fileiras de árvores coladas e moitas na base."""
    rnd = random.Random(seed)
    b = Builder("TreeWall")
    for k in range(4):  # fileira de trás, mais alta
        x = -4.5 + k * 3.0 + rnd.uniform(-0.3, 0.3)
        _forest_tree_into(b, rnd, Vector((x, -2.6 + rnd.uniform(-0.3, 0.3), 0)), rnd.uniform(7.2, 8.2), 9)
    for k in range(5):  # fileira da frente, mais baixa e desencontrada
        x = -5.2 + k * 2.6 + rnd.uniform(-0.25, 0.25)
        _forest_tree_into(b, rnd, Vector((x, -0.9 + rnd.uniform(-0.2, 0.2), 0)), rnd.uniform(4.6, 5.8), 8)
    for k in range(9):  # moitas tapando os troncos embaixo
        x = -5.4 + k * 1.35 + rnd.uniform(-0.2, 0.2)
        r = rnd.uniform(0.95, 1.25)
        _leaf_clump(b, (x, rnd.uniform(-0.4, 0.1), r * 0.6), (r * 1.2, r, r * 1.05), rnd,
                    FERN_DARK, FOREST_SUN, segments=8, rings=5)
    return b.finish()


def _plank(b, outline, thickness, color, y=0.0):
    """Tábua com o contorno `outline` (pontos x, z) e espessura em Y."""
    front = [b.bm.verts.new((x, y + thickness / 2, z)) for x, z in outline]
    back = [b.bm.verts.new((x, y - thickness / 2, z)) for x, z in outline]
    faces = [b.bm.faces.new(front), b.bm.faces.new(list(reversed(back)))]
    n = len(outline)
    for i in range(n):
        j = (i + 1) % n
        faces.append(b.bm.faces.new((back[i], back[j], front[j], front[i])))
    b._paint(faces, color)
    return front + back


def wood_arrow():
    """Seta de madeira em dois mourões, apontando para +X (dos dois lados
    igual, para virar 180° quando a curva é para o outro lado)."""
    b = Builder("WoodArrow")
    for x in (-0.8, 0.6):
        post = b.cylinder((x, 0, 0), 0.1, 0.09, 2.15, BARK, segments=7)
        _paint_gradient(b, post, 0, 2.15, BARK_DARK, BARK)
    shape = [(-1.5, -0.24), (0.45, -0.24), (0.45, -0.6), (1.55, 0.0), (0.45, 0.6), (0.45, 0.24),
             (-1.5, 0.24), (-1.2, 0.0)]
    rim = [(x * 1.07, z * 1.2) for x, z in shape]
    _plank(b, [(x, z + 1.75) for x, z in rim], 0.12, WOOD_DARK)
    plank = _plank(b, [(x, z + 1.75) for x, z in shape], 0.2, WOOD)
    _paint_gradient(b, plank, 1.15, 2.35, ARROW_WOOD, ARROW_WOOD_LIGHT)
    for f in {f for v in plank for f in v.link_faces}:
        f.smooth = False
    # veios da madeira: riscos escuros ao longo da seta, dos dois lados
    for z in (1.66, 1.84):
        for side in (-1, 1):
            b.box((-0.45, side * 0.105, z), (1.5, 0.02, 0.03), WOOD)
    return b.finish()


def forest_gate():
    """Pórtico de madeira na entrada da trilha (a placa é escrita no jogo)."""
    b = Builder("ForestGate")
    for x in (-5.4, 5.4):
        b.cylinder((x, 0, 0), 0.28, 0.24, 5.2, BARK, segments=8)
    b.box((0, 0, 5.0), (11.6, 0.45, 0.45), BARK_DARK)
    b.box((0, 0.05, 4.15), (6.4, 0.18, 1.2), SIGN_WOOD)
    for x in (-2.4, 2.4):
        b.box((x, 0, 4.6), (0.12, 0.1, 0.5), BARK_DARK)
    return b.finish()


def _canopy(b, rnd, height, x_range, y_range, spacing, max_height, keep_out, palettes):
    """Mata fechada cobrindo a serra: tufos baixos e largos apoiados na grade,
    em vários tons de verde (como copas vistas de longe). `keep_out(x, y)`
    diz onde não pôr árvore (água, pedra, prainha)."""
    x0, x1 = x_range
    y0, y1 = y_range
    y = y0
    while y < y1:
        x = x0 + rnd.uniform(0, spacing)
        while x < x1:
            px = x + rnd.uniform(-0.35, 0.35) * spacing
            py = y + rnd.uniform(-0.35, 0.35) * spacing
            x += spacing
            if keep_out(px, py):
                continue
            z = height(px, py)
            if z < -0.5 or z > max_height:
                continue
            slope = max(abs(height(px + 2, py) - height(px - 2, py)), abs(height(px, py + 2) - height(px, py - 2))) / 4.0
            if slope > CANOPY_MAX_SLOPE:
                continue
            r = spacing * rnd.uniform(0.62, 0.8)
            low, high = rnd.choice(palettes)
            # o centro fica um pouco enterrado: na encosta o tufo nunca boia
            _leaf_clump(b, (px, py, z - r * 0.2 * min(slope, 1.5)), (r, r, r * 0.75), rnd, low, high, segments=6, rings=4)
        y += spacing * 0.8


def _cliff_face(b, rnd, height, x, z, size):
    """Paredão de rocha clara aparecendo no meio da mata (frente em +Y), na
    encosta do morro na altura `z`: anda de frente para trás até achar o chão."""
    w, d, h = size
    y = 40.0
    while y > -40.0 and height(x, y) < z:
        y -= 0.5
    y -= d * 0.4  # um pouco para dentro do morro
    # colunas de rocha em pé, lado a lado, de alturas diferentes
    count = max(3, int(w / 2.6))
    for k in range(count):
        cx = x - w / 2 + (k + 0.5) * w / count + rnd.uniform(-0.4, 0.4)
        ch = h * rnd.uniform(0.7, 1.0)
        # coluna de pedra chapada (faces retas, como a rocha da serra)
        verts = b.box((cx, y + rnd.uniform(-0.5, 0.5), z + ch * 0.15), (w / count * 1.15, d, ch), CLIFF_FACE,
                      rot=(rnd.uniform(-6, 6), rnd.uniform(-4, 4), rnd.uniform(-12, 12)))
        _paint_gradient(b, verts, z - ch * 0.35, z + ch * 0.65, CLIFF_FACE_DARK, CLIFF_FACE_LIGHT, top=MOSS,
                        top_from=0.6, rnd=rnd, jitter=0.05)
        for f in {f for v in verts for f in v.link_faces}:
            f.smooth = False
    return y


def _gazebo(b, center):
    """Quiosque de madeira de telhado octogonal, na prainha ao lado do rio."""
    cx, cy, cz = center
    b.cylinder((cx, cy, cz), 3.0, 3.0, 0.4, STONE, segments=8)
    for k in range(8):
        a = k * math.pi / 4 + math.pi / 8
        b.cylinder((cx + math.cos(a) * 2.6, cy + math.sin(a) * 2.6, cz + 0.4), 0.14, 0.14, 2.6, WOOD_DARK, segments=5)
    b.cylinder((cx, cy, cz + 3.0), 3.6, 0.2, 1.8, ROOF, segments=8)


def _cottage(b, center):
    """Casinha branca de telhado de barro."""
    cx, cy, cz = center
    b.box((cx, cy, cz + 1.6), (6.0, 4.5, 3.2), WHITE)
    b.prism((cx, cy, cz + 3.2), (6.6, 5.2, 1.8), ROOF)
    b.box((cx + 1.2, cy + 2.26, cz + 1.1), (1.0, 0.05, 2.0), WOOD_DARK)
    b.box((cx - 1.4, cy + 2.26, cz + 1.8), (1.0, 0.05, 0.9), WINDOW)


def _footbridge(b, y, x0, x1):
    """Pontezinha de madeira com corrimão, atravessando o rio."""
    b.box(((x0 + x1) / 2, y, 1.2), (x1 - x0, 2.4, 0.3), WOOD)
    for side in (-1, 1):
        b.box(((x0 + x1) / 2, y + side * 1.15, 2.1), (x1 - x0, 0.15, 0.15), WOOD_DARK)
        for k in range(5):
            x = x0 + (x1 - x0) * k / 4
            b.box((x, y + side * 1.15, 1.7), (0.18, 0.18, 1.0), WOOD_DARK)


def mountains(seed=71):
    """Vale da Cascata Piraí ao fundo: dois morros cobertos de mata fechada,
    com paredões de rocha clara aparecendo, e a cachoeira caindo de um paredão
    no vão entre eles. Embaixo, o poço com espuma vira um rio com pedras que
    desce para a frente (+Y, virada para a pista), com pontezinha, quiosque e
    uma casinha branca. A água que cai é desenhada no jogo (Backdrop), na
    frente do paredão (y = 1,6), de z = 2 até WATERFALL_TOP."""
    rnd = random.Random(seed)
    b = Builder("Mountains")
    # serra de trás: alta, azulada pela distância
    back = [(0.0, -58.0, 82.0, 46.0, 1.3)]
    for k in range(7):
        x = -140 + k * 46 + rnd.uniform(-9, 9)
        if abs(x) < 20:
            x += 30
        back.append((x, rnd.uniform(-80, -50), rnd.uniform(66, 92), rnd.uniform(48, 62), rnd.uniform(0, 6.28)))
    _ridge(b, (-175, 175), (-115, -10), (80, 22), back, (MOUNTAIN_FAR_DARK, MOUNTAIN_FAR, MOUNTAIN_FAR_TOP,
                                                         MOUNTAIN_FAR_ROCK, 98.0))
    # morros da frente: largos e arredondados, um de cada lado do vão
    front = [(-GORGE_PEAK_X, -10.0, 60.0, 46.0, 0.7), (GORGE_PEAK_X, -12.0, 54.0, 44.0, 2.9)]
    for k in range(4):
        x = (-1 if k % 2 else 1) * (70 + (k // 2) * 42 + rnd.uniform(-6, 6))
        front.append((x, rnd.uniform(-30, -14), rnd.uniform(34, 46), rnd.uniform(34, 40), rnd.uniform(0, 6.28)))

    def gorge(x, y):
        """Vão entre os dois morros, cavado até o chão na frente do paredão."""
        s = max(0.0, min(1.0, (abs(x) - GORGE_HALF) / 10.0))
        s = s * s * (3 - 2 * s)
        behind = max(0.0, min(1.0, (-y - 14.0) / 6.0))
        # na frente os morros descem até o chão do vale, onde corre o rio
        fade = max(0.0, min(1.0, (36.0 - y) / 26.0))
        # e nas pontas, para a beirada da grade não virar um paredão visto de lado
        fade *= max(0.0, min(1.0, (163.0 - abs(x)) / 25.0))
        return (s + (1.0 - s) * behind) * fade * fade * (3 - 2 * fade)

    _ridge(b, (-165, 165), (-60, 42), (110, 34), front, (FOREST_FLOOR_FAR, MOUNTAIN_DARK, MOUNTAIN, CANOPY_DEEP, 60.0),
           mask=gorge)
    height = b.ridge_height
    # paredões de rocha clara no alto dos morros, como na serra de verdade
    # (x, altura na encosta, tamanho)
    cliffs = [(-32, 36, (14, 2.2, 11)), (-15, 24, (8, 2.2, 12)), (17, 26, (9, 2.2, 11)), (34, 32, (12, 2.2, 9)),
              (-68, 22, (10, 2.2, 7)), (72, 20, (10, 2.2, 6))]
    cliff_spots = []
    for x, z, size in cliffs:
        y = _cliff_face(b, rnd, height, x, z, size)
        cliff_spots.append((x, y, z, size))
    # paredão da cachoeira, no fundo do vão
    wall = b.box((0, -7, WATERFALL_TOP / 2), (2 * GORGE_HALF + 6, 14, WATERFALL_TOP), CLIFF_FACE)
    _paint_gradient(b, wall, 0, WATERFALL_TOP, CLIFF_FACE_DARK, CLIFF_FACE)
    for f in {f for v in wall for f in v.link_faces}:
        f.smooth = False
    for side in (-1, 1):
        for k in range(6):
            z = 4 + k * (WATERFALL_TOP - 6) / 5 + rnd.uniform(-1.5, 1.5)
            _rock(b, (side * rnd.uniform(5.6, 7.2), 0.8, z), (2.4, 1.6, 3.4), rnd,
                  colors=(CLIFF_FACE, CLIFF_FACE_DARK, CLIFF_FACE_LIGHT), moss=True, detail=2)
    # degrau no meio da queda: a água bate e abre em espuma
    _rock(b, (0, 1.6, WATERFALL_STEP), (5.5, 2.0, 1.6), rnd, colors=(CLIFF_FACE, CLIFF_FACE_DARK, CLIFF_FACE_LIGHT),
          moss=False, detail=2)

    def keep_out(x, y):
        if abs(x) < GORGE_HALF + 2.5 and y > -14:  # água e paredão
            return True
        if y > 2 and abs(x - _river_x(y)) < 8:  # rio
            return True
        if math.hypot(x - MEADOW[0], y - MEADOW[1]) < MEADOW[2] + 2:  # prainha
            return True
        return any(abs(x - cx) < s[0] * 0.6 and abs(height(x, y) - cz) < s[2] * 0.6 and abs(y - cy) < 10
                   for cx, cy, cz, s in cliff_spots)

    palettes = [(FOREST_SHADE, FOREST_SUN), (CANOPY_DEEP, CANOPY_MID), (CANOPY_MID, CANOPY_LIME)]
    _canopy(b, rnd, height, (-165, 165), (-50, 40), 5.5, 70.0, keep_out, palettes)
    # mata no alto do paredão
    for k in range(5):
        x = -7 + k * 3.5 + rnd.uniform(-0.5, 0.5)
        _leaf_clump(b, (x, rnd.uniform(-10, -3), WATERFALL_TOP + 1.6), (3.8, 3.6, 2.8), rnd,
                    *rnd.choice(palettes), segments=6, rings=4)
    # poço com espuma embaixo da cachoeira
    res = bmesh.ops.create_circle(b.bm, cap_ends=True, segments=20, radius=10)
    b._add(res["verts"], POOL, Matrix.Translation((0, 8, 0.2)))
    for k in range(7):
        a = k * math.pi / 6
        _leaf_clump(b, (math.cos(a) * 4.5, 3.5 + math.sin(a) * 2.5, 1.4), (2.6, 2.2, 1.6), rnd, MIST, FOAM,
                    segments=6, rings=4)
    for k in range(10):
        a = k * math.pi / 9
        _rock(b, (math.cos(a) * 10, 8 + math.sin(a) * 8, 0.6), (1.8, 1.4, 1.3), rnd, moss=False, detail=2, ground=0.0)
    # rio descendo para a frente, entre pedras, com corredeiras de espuma
    y = 14.0
    while y < RIVER_END:
        x = _river_x(y)
        b.box((x, y + 1.5, 0.15), (RIVER_WIDTH, 3.4, 0.3), POOL, rot=(0, 0, math.degrees(_river_x(y + 3) - x) * 0.3))
        for side in (-1, 1):
            if rnd.random() < 0.8:
                _rock(b, (x + side * (RIVER_WIDTH / 2 + rnd.uniform(-0.3, 0.8)), y + rnd.uniform(0, 3), 0.4),
                      (rnd.uniform(1.0, 1.7), 1.2, rnd.uniform(0.8, 1.2)), rnd, moss=True, detail=2, ground=0.0)
        if rnd.random() < 0.45:
            _rock(b, (x + rnd.uniform(-2, 2), y + 1.5, 0.3), (0.9, 0.8, 0.6), rnd, moss=False, detail=1, ground=0.0)
            _leaf_clump(b, (x + rnd.uniform(-2, 2), y + 2.2, 0.35), (1.6, 0.6, 0.3), rnd, MIST, FOAM,
                        segments=6, rings=4)
        y += 3.0
    # margens de grama, prainha com quiosque e casinha, e a pontezinha
    for side in (-1, 1):
        b.box((side * (RIVER_WIDTH / 2 + 7), (14 + RIVER_END) / 2, 0.08), (14, RIVER_END - 14, 0.16), MEADOW_GRASS)
    res = bmesh.ops.create_circle(b.bm, cap_ends=True, segments=16, radius=MEADOW[2])
    b._add(res["verts"], MEADOW_GRASS, Matrix.Translation((MEADOW[0], MEADOW[1], 0.2)))
    _gazebo(b, (MEADOW[0] - 4, MEADOW[1] + 2, 0.2))
    _cottage(b, (MEADOW[0] + 6, MEADOW[1] - 3, 0.2))
    by = RIVER_END - 10
    _footbridge(b, by, _river_x(by) - RIVER_WIDTH / 2 - 1.5, _river_x(by) + RIVER_WIDTH / 2 + 1.5)
    return b.finish()


def _river_x(y):
    """O rio serpenteia um pouco enquanto desce para a frente."""
    return 3.0 * math.sin((y - 8.0) * 0.12)


# ---------------------------------------------------------------- cidade
# Centro da cidade à noite: prédios com janelas acesas, postes de luz,
# floreiras, ponto de ônibus, pórtico de entrada e a silhueta do fundo.
# Prédios: frente (+Y) virada para a rua, parede da frente em y = depth / 2.
CITY_GROUND_FLOOR = 3.6  # térreo com vitrines (o resto dos andares tem FLOOR_H)
CITY_FLOOR_H = 3.0


def _city_window(b, rnd, axis, plane, u, z, size_u, size_z, lit_chance, lights=WARM_LIGHTS, frame=None):
    """Janela numa face: acesa (cor quente que brilha) ou apagada. axis "x" corre
    em X numa face y = plane; axis "y" corre em Y numa face x = plane."""
    on = rnd.random() < lit_chance
    color = lit(rnd.choice(lights), rnd.uniform(0.75, 1.0)) if on else rnd.choice((WINDOW_DARK, WINDOW_DIM))
    out = 0.04 if plane > 0 else -0.04
    if axis == "x":
        b.box((u, plane + out, z), (size_u, 0.08, size_z), color)
        if frame:
            b.box((u, plane + out * 1.5, z - size_z / 2 - 0.06), (size_u + 0.2, 0.14, 0.1), frame)
    else:
        b.box((plane + out, u, z), (0.08, size_u, size_z), color)
        if frame:
            b.box((plane + out * 1.5, u, z - size_z / 2 - 0.06), (0.14, size_u + 0.2, 0.1), frame)


def city_building(name, width, depth, floors, facade, trim, seed, style="grid", lit_chance=0.55,
                  roof="tank", neon=None, awning=None):
    """Prédio do centro: térreo com vitrines acesas e marquise, andares com
    janelas (style "grid": janelas soltas com peitoril; "bands": faixas de
    vidro de escritório), cornija, e telhado com caixa-d'água, ar-condicionado
    ou antena com luz vermelha. neon: letreiro vertical na quina da frente."""
    rnd = random.Random(seed)
    b = Builder(name)
    hw, hd = width / 2, depth / 2
    g = CITY_GROUND_FLOOR
    height = g + floors * CITY_FLOOR_H
    trim_light = _hex(_mix(trim, "#FFFFFF", 0.25))
    b.box((0, 0, height / 2), (width, depth, height), facade)
    # térreo: base mais escura, vitrines acesas e porta
    b.box((0, 0, g / 2), (width + 0.12, depth + 0.12, g), trim)
    shops = max(1, int(width // 3.2))
    bay = width / shops
    door = rnd.randrange(shops)
    for i in range(shops):
        x = -hw + (i + 0.5) * bay
        if i == door:
            b.box((x, hd + 0.08, 1.2), (1.3, 0.1, 2.4), lit(SHOP_GLASS, 0.6))
            b.box((x, hd + 0.1, 2.5), (1.6, 0.12, 0.14), STEEL_DARK)
        else:
            b.box((x, hd + 0.08, 1.6), (bay - 0.7, 0.1, 2.2), lit(rnd.choice(WARM_LIGHTS), 0.85))
            b.box((x, hd + 0.11, 0.42), (bay - 0.5, 0.12, 0.16), STEEL_DARK)  # peitoril da vitrine
    # marquise (ou toldo colorido) sobre a calçada
    if awning:
        for i in range(shops):
            x = -hw + (i + 0.5) * bay
            b.prism((x, hd + 0.55, 2.95), (bay - 0.3, 1.1, 0.35), awning, rot=(0, 0, 0))
    else:
        b.box((0, hd + 0.6, 3.05), (width - 0.4, 1.2, 0.14), STEEL)
    b.box((0, 0, g), (width + 0.35, depth + 0.35, 0.28), trim_light)
    # andares
    for f in range(floors):
        z0 = g + f * CITY_FLOOR_H
        zc = z0 + CITY_FLOOR_H * 0.55
        for axis, plane, span in (("x", hd, width), ("y", hw, depth), ("y", -hw, depth)):
            if style == "bands":
                # faixa de vidro escuro com trechos acesos
                n = max(2, int(span // 1.6))
                cell = (span - 0.6) / n
                for k in range(n):
                    u = -(span - 0.6) / 2 + (k + 0.5) * cell
                    _city_window(b, rnd, axis, plane, u, zc, cell - 0.12, 1.7, lit_chance, COOL_LIGHTS + WARM_LIGHTS[:2])
            else:
                n = max(1, int(span // 2.3))
                cell = span / n
                for k in range(n):
                    u = -span / 2 + (k + 0.5) * cell
                    _city_window(b, rnd, axis, plane, u, zc, 1.05, 1.45, lit_chance, frame=trim_light)
        if style == "bands":
            b.box((0, 0, z0 + 0.15), (width + 0.1, depth + 0.1, 0.3), trim)
        elif f % 3 == 2:
            b.box((0, 0, z0 + CITY_FLOOR_H), (width + 0.16, depth + 0.16, 0.16), trim_light)
    # pilares nas quinas da frente
    for sx in (-1, 1):
        b.box((sx * (hw - 0.15), hd + 0.05, g + floors * CITY_FLOOR_H / 2), (0.4, 0.2, floors * CITY_FLOOR_H), trim)
    # cornija e telhado
    b.box((0, 0, height + 0.25), (width + 0.4, depth + 0.4, 0.5), trim)
    b.box((0, 0, height + 0.6), (width - 0.4, depth - 0.4, 0.2), _hex(_mix(facade, "#000000", 0.3)))
    if roof == "tank":
        b.box((rnd.uniform(-hw + 2, hw - 2), rnd.uniform(-hd + 2, hd - 2), height + 1.6), (2.2, 2.2, 1.8), CONCRETE_DARK)
        b.box((rnd.uniform(-hw + 1.5, hw - 1.5), -hd + 1.5, height + 1.0), (1.4, 1.0, 0.8), STEEL)
    elif roof == "antenna":
        b.box((0, 0, height + 1.2), (width * 0.5, depth * 0.5, 1.6), _hex(_mix(facade, "#000000", 0.2)))
        b.cylinder((0, 0, height + 2.0), 0.12, 0.05, 7.0, STEEL, segments=6)
        b.sphere((0, 0, height + 9.1), (0.28, 0.28, 0.28), lit(RED_LIGHT, 1.0), segments=8, rings=5)
    elif roof == "sign":
        for sx in (-1, 1):
            b.box((sx * width * 0.3, hd - 1.0, height + 1.4), (0.12, 0.12, 2.0), STEEL_DARK)
        b.box((0, hd - 0.9, height + 2.2), (width * 0.75, 0.2, 1.4), lit(NEON_CYAN, 0.9))
        b.box((0, hd - 0.78, height + 2.2), (width * 0.62, 0.08, 0.5), WINDOW_DARK)
    for _ in range(3):  # aparelhos de ar-condicionado nas laterais
        side = rnd.choice((-1, 1))
        z = g + rnd.randrange(floors) * CITY_FLOOR_H + 0.6
        b.box((side * (hw + 0.3), rnd.uniform(-hd + 1, hd - 1), z), (0.6, 0.8, 0.5), CONCRETE)
    if neon:
        # letreiro vertical na quina da frente, virado para a rua
        x = hw - 0.9
        b.box((x, hd + 0.75, g + 3.0), (0.3, 1.2, 4.0), STEEL_DARK)
        b.box((x, hd + 0.75, g + 3.0), (0.36, 1.0, 3.7), lit(neon, 1.0))
        for k in range(3):
            b.box((x, hd + 0.75, g + 1.8 + k * 1.2), (0.42, 0.6, 0.12), WINDOW_DARK)
    return b.finish()


def city_lamp():
    """Poste de rua moderno (6 m) com braço sobre a pista e luminária acesa."""
    b = Builder("CityLamp")
    b.cylinder((0, 0, 0), 0.22, 0.18, 0.5, STEEL_DARK, segments=8)
    b.cylinder((0, 0, 0.5), 0.09, 0.07, 5.6, STEEL, segments=8)
    b.box((0, 0.8, 5.95), (0.08, 1.7, 0.08), STEEL)
    b.box((0, 1.55, 5.86), (0.4, 0.75, 0.16), STEEL_DARK)
    b.box((0, 1.55, 5.76), (0.32, 0.62, 0.06), lit("#FFF0C0", 1.0))
    # faixinha refletiva no meio do poste
    b.cylinder((0, 0, 2.6), 0.095, 0.095, 0.3, lit("#FFD87A", 0.35), segments=8)
    return b.finish()


def city_planter(seed=101):
    """Floreira de concreto com uma árvore de copa redonda."""
    rnd = random.Random(seed)
    b = Builder("CityPlanter")
    b.box((0, 0, 0.3), (1.6, 1.6, 0.6), CONCRETE)
    b.box((0, 0, 0.62), (1.4, 1.4, 0.06), "#4A3A2E")
    b.cylinder((0, 0, 0.6), 0.13, 0.1, 2.0, TRUNK_DARK, segments=7)
    _leaf_clump(b, (0, 0, 3.0), (1.3, 1.3, 1.1), rnd, LEAF_SHADE, LEAF_SUN)
    _leaf_clump(b, (0.5, 0.3, 3.6), (0.8, 0.8, 0.7), rnd, LEAF_SHADE, LEAF_SUN)
    return b.finish()


def bus_stop():
    """Ponto de ônibus: cobertura, vidro no fundo, banco e um painel aceso."""
    b = Builder("BusStop")
    for x in (-1.5, 1.5):
        b.box((x, -0.5, 1.3), (0.1, 0.1, 2.6), STEEL)
    b.box((0, -0.55, 1.4), (3.0, 0.06, 2.0), WINDOW_DIM)
    b.box((0, 0.0, 2.65), (3.4, 1.6, 0.12), STEEL_DARK)
    b.box((0, -0.2, 0.5), (2.2, 0.45, 0.08), WOOD)
    b.box((0, -0.2, 0.25), (0.1, 0.3, 0.5), STEEL)
    # painel de propaganda aceso na ponta
    b.box((1.62, 0.0, 1.35), (0.12, 1.2, 2.0), STEEL_DARK)
    b.box((1.62, 0.0, 1.4), (0.16, 1.0, 1.7), lit("#FFD6E8", 0.8))
    b.box((1.62, 0.0, 1.6), (0.18, 0.7, 0.5), lit(NEON_PINK, 0.6))
    return b.finish()


def city_gate():
    """Pórtico de entrada do centro: dois postes de aço, viga treliçada e a
    placa verde de rua (o texto é escrito no jogo), com luzinhas em cima."""
    b = Builder("CityGate")
    for x in (-5.4, 5.4):
        b.cylinder((x, 0, 0), 0.26, 0.2, 5.6, STEEL, segments=8)
        b.box((x, 0, 0.2), (0.7, 0.7, 0.4), CONCRETE_DARK)
    for z in (5.0, 5.6):
        b.box((0, 0, z), (11.2, 0.22, 0.18), STEEL)
    for k in range(10):
        x = -5.0 + k * (10.0 / 9)
        b.box((x, 0, 5.3), (0.08, 0.16, 0.7), STEEL_DARK, rot=(0, 35 if k % 2 else -35, 0))
    b.box((0, 0.05, 4.15), (6.6, 0.18, 1.45), ROAD_SIGN)
    b.box((0, 0.03, 4.15), (6.3, 0.18, 1.2), _hex(_mix(ROAD_SIGN, "#FFFFFF", 0.08)))
    for x in (-2.6, 2.6):
        b.box((x, 0.05, 4.95), (0.1, 0.1, 0.25), STEEL_DARK)
    for k in range(7):
        b.sphere((-3.0 + k, -0.15, 4.98), (0.09, 0.09, 0.09), lit("#FFE6A8", 1.0), segments=6, rings=4)
    return b.finish()


def skyline(seed=111):
    """Silhueta do centro no fundo (300 m de largura): prédios escuros com
    janelas acesas espalhadas, antenas com luz vermelha e alguns letreiros.
    Frente (+Y) virada para a pista."""
    rnd = random.Random(seed)
    b = Builder("Skyline")
    for row, (y0, h0, h1) in enumerate(((-40.0, 40.0, 90.0), (-12.0, 18.0, 52.0), (10.0, 10.0, 28.0))):
        x = -150.0 + rnd.uniform(0, 8)
        while x < 150.0:
            w = rnd.uniform(9, 20)
            h = rnd.uniform(h0, h1) * (1.0 - 0.35 * (abs(x) / 150.0) ** 2)
            d = rnd.uniform(10, 18)
            y = y0 + rnd.uniform(-4, 4)
            cx = x + w / 2
            body = rnd.choice(SKYLINE_BODIES)
            b.box((cx, y, h / 2), (w, d, h), body)
            if rnd.random() < 0.35:  # degrau no topo
                b.box((cx, y, h + 3), (w * 0.6, d * 0.6, 6), body)
            # janelas acesas na frente (só algumas, para a noite parecer viva)
            floors = int(h // 3.2)
            cols = max(2, int(w // 2.4))
            for f in range(1, floors):
                if rnd.random() < 0.35:
                    continue
                for c in range(cols):
                    if rnd.random() < 0.3:
                        u = cx - w / 2 + (c + 0.5) * w / cols
                        b.box((u, y + d / 2 + 0.1, f * 3.2 + 1.2), (w / cols * 0.6, 0.2, 1.3),
                              lit(rnd.choice(WARM_LIGHTS + COOL_LIGHTS[:1]), rnd.uniform(0.6, 1.0)))
            if h > 45 and rnd.random() < 0.5:
                b.box((cx, y, h + 6), (0.4, 0.4, 12), STEEL_DARK)
                b.sphere((cx, y, h + 12.5), (0.8, 0.8, 0.8), lit(RED_LIGHT, 1.0), segments=6, rings=4)
            elif rnd.random() < 0.2:
                b.box((cx, y + d / 2 + 0.3, h - 3), (w * 0.7, 0.3, 2.2), lit(rnd.choice((NEON_PINK, NEON_CYAN, NEON_LIME)), 0.9))
            x += w + rnd.uniform(0.5, 4) + row
    return b.finish()


# ---------------------------------------------------------------- objetos da corrida
# Todos com a base no chão (z = 0) e do tamanho da colisão do obstacle.gd.
# A frente (-Y no Blender) fica virada para a Paçoca, que vem de +Z no Godot.
def crate():
    """Caixote de madeira (1,4 x 1,0 x 1,6 m): tábuas com frestas, quinas
    reforçadas e uma travessa em diagonal na frente e atrás."""
    rnd = random.Random(91)
    b = Builder("Crate")
    w, d, h = 1.4, 1.0, 1.6
    b.box((0, 0, h / 2), (w - 0.08, d - 0.08, h - 0.08), CRATE_GAP)
    planks = 4
    ph = (h - 0.1) / planks
    for k in range(planks):
        z = 0.05 + ph * (k + 0.5)
        for side in (-1, 1):
            tone = _mix(CRATE, CRATE_LIGHT, rnd.uniform(0.0, 0.6))
            b.box((0, side * (d / 2 - 0.03), z), (w - 0.06, 0.06, ph - 0.035), _hex(tone))
            tone = _mix(CRATE, CRATE_LIGHT, rnd.uniform(0.0, 0.6))
            b.box((side * (w / 2 - 0.03), 0, z), (0.06, d - 0.06, ph - 0.035), _hex(tone))
    for k in range(3):  # tampa
        y = -d / 2 + 0.05 + (d - 0.1) * (k + 0.5) / 3
        b.box((0, y, h - 0.03), (w - 0.06, (d - 0.1) / 3 - 0.03, 0.06), _hex(_mix(CRATE, CRATE_LIGHT, rnd.uniform(0.2, 0.8))))
    for sx in (-1, 1):  # quinas
        for sy in (-1, 1):
            b.box((sx * (w / 2 - 0.05), sy * (d / 2 - 0.05), h / 2), (0.14, 0.14, h + 0.02), CRATE_FRAME)
    for z in (0.06, h - 0.06):  # cintas de cima e de baixo
        for side in (-1, 1):
            b.box((0, side * (d / 2 - 0.01), z), (w, 0.08, 0.12), CRATE_FRAME)
            b.box((side * (w / 2 - 0.01), 0, z), (0.08, d, 0.12), CRATE_FRAME)
    angle = math.degrees(math.atan2(h - 0.24, w - 0.24))
    length = math.hypot(w - 0.24, h - 0.24)
    for side in (-1, 1):  # travessa em diagonal, com pregos nas pontas
        b.box((0, side * (d / 2 + 0.02), h / 2), (length, 0.06, 0.14), CRATE_FRAME, rot=(0, -angle * side, 0))
        for sx, sz in ((-1, -1), (1, 1)):
            x = sx * (w / 2 - 0.2) * side
            b.box((x, side * (d / 2 + 0.055), h / 2 + sz * (h / 2 - 0.2)), (0.04, 0.02, 0.04), NAIL)
    return b.finish()


def dumpster():
    """Caçamba de lixo verde (1,4 x 1,0 x 1,6 m), o caixote do centro:
    corpo um pouco mais largo em cima, tampa escura, alças e rodinhas."""
    b = Builder("Dumpster")
    w, d, h = 1.4, 1.0, 1.6
    b.box((0, 0, 0.95), (w - 0.06, d - 0.06, 1.3), DUMPSTER)
    b.box((0, 0, 1.55), (w, d, 0.1), DUMPSTER_DARK)
    b.box((0, 0.06, 1.64), (w - 0.04, d - 0.1, 0.08), DUMPSTER_LID, rot=(-4, 0, 0))
    for z in (0.55, 1.15):  # frisos
        b.box((0, 0, z), (w + 0.02, d + 0.02, 0.08), DUMPSTER_DARK)
    for sx in (-1, 1):
        b.box((sx * (w / 2 + 0.06), 0, 1.25), (0.06, 0.5, 0.06), STEEL)
        for sy in (-1, 1):
            b.box((sx * 0.5, sy * 0.32, 0.22), (0.1, 0.1, 0.16), STEEL_DARK)
            b.cylinder((sx * 0.5, sy * 0.32, 0.0), 0.12, 0.12, 0.14, WHEEL, segments=10, rot=(0, 90, 0))
    # adesivo de reciclagem na frente
    b.box((0, -d / 2 - 0.01, 0.85), (0.4, 0.03, 0.4), STRIPE_WHITE)
    b.box((0, -d / 2 - 0.02, 0.85), (0.22, 0.03, 0.22), DUMPSTER_DARK, rot=(0, 45, 0))
    return b.finish()


def barrier():
    """Cavalete de obra (2,0 x 0,5 x 0,5 m): tábua listrada de vermelho e
    branco nos dois lados, pernas em A e uma lanterninha âmbar."""
    b = Builder("Barrier")
    top = 0.38
    stripes = 8
    width = 2.0 / stripes
    z0, z1 = top - 0.12, top + 0.12
    skew = 0.12  # listras inclinadas: cada pedaço é um paralelogramo
    for k in range(stripes):
        x0 = -1.0 + width * k
        x1 = x0 + width
        shape = [(max(x0 - skew, -1.0), z0), (x1 - skew if k < stripes - 1 else 1.0, z0),
                 (x1 + skew if k < stripes - 1 else 1.0, z1), (x0 + skew if k > 0 else -1.0, z1)]
        if k == 0:
            shape = [(-1.0, z0), (x1 - skew, z0), (x1 + skew, z1), (-1.0, z1)]
        _plank(b, shape, 0.06, STRIPE_RED if k % 2 == 0 else STRIPE_WHITE)
    b.box((0, 0, top + 0.13), (2.02, 0.08, 0.025), LEG_GRAY)
    b.box((0, 0, top - 0.13), (2.02, 0.08, 0.025), LEG_GRAY)
    for x in (-0.82, 0.82):
        for sy in (-1, 1):
            _branch(b, (x, sy * 0.26, 0.0), (x, sy * 0.02, top - 0.1), 0.035, 0.03, LEG_GRAY, segments=6)
            b.box((x, sy * 0.27, 0.02), (0.12, 0.1, 0.04), POST_DARK)
    b.box((-0.7, 0, top + 0.17), (0.1, 0.08, 0.06), POST_DARK)
    b.sphere((-0.7, 0, top + 0.25), (0.07, 0.07, 0.07), LAMP_AMBER, segments=10, rings=6)
    return b.finish()


def awning():
    """Faixa azul de deslizar (2,2 m de largura, vão até 0,8 m): faixa de pano
    com franja em ondas e setas brancas apontando para baixo, em dois postes."""
    b = Builder("Awning")
    bottom, top = 0.86, 1.95
    for x in (-1.06, 1.06):
        for k in range(6):  # poste listrado amarelo e preto
            z0 = k * (top + 0.1) / 6
            b.cylinder((x, 0, z0), 0.06, 0.06, (top + 0.1) / 6, POST_YELLOW if k % 2 == 0 else POST_DARK, segments=8)
        b.sphere((x, 0, top + 0.14), (0.09, 0.09, 0.09), POST_YELLOW, segments=10, rings=6)
        b.box((x, 0, 0.03), (0.3, 0.3, 0.06), POST_DARK)
    b.box((0, 0, (bottom + top) / 2), (2.0, 0.08, top - bottom), BANNER_BLUE)
    b.box((0, 0, top - 0.04), (2.06, 0.1, 0.1), BANNER_TRIM)
    for k in range(8):  # franja em ondas
        x = -0.875 + k * 0.25
        b.cylinder((x, -0.05, bottom), 0.125, 0.125, 0.1, BANNER_TRIM, segments=12, rot=(-90, 0, 0))
    for side in (-1, 1):  # setas para baixo nos dois lados
        y = side * 0.045
        for cx in (-0.55, 0.0, 0.55):
            for sx in (-1, 1):
                b.box((cx + sx * 0.1, y, 1.42), (0.28, 0.02, 0.08), STRIPE_WHITE, rot=(0, -sx * 40, 0))
            b.box((cx, y, 1.62), (0.07, 0.02, 0.28), STRIPE_WHITE)
    return b.finish()


def fruit_cart():
    """Carrinho de feira (1,6 x 2,0 x 1,4 m): caixa de madeira verde com rodas,
    frutas por cima e toldo listrado."""
    rnd = random.Random(93)
    b = Builder("FruitCart")
    b.box((0, 0, 0.6), (1.5, 1.9, 0.5), CART_GREEN)
    b.box((0, 0, 0.86), (1.56, 1.96, 0.06), CRATE_FRAME)
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.cylinder((sx * 0.8, sy * 0.6, 0.32), 0.3, 0.3, 0.1, WHEEL, segments=14, rot=(0, 90 * sx, 0))
            b.cylinder((sx * 0.86, sy * 0.6, 0.32), 0.1, 0.1, 0.06, GOLD, segments=10, rot=(0, 90 * sx, 0))
    for k, color in enumerate((FRUIT_ORANGE, FRUIT_RED, FRUIT_GREEN)):
        y = -0.6 + k * 0.6
        b.box((0, y, 0.95), (1.3, 0.5, 0.14), CRATE)
        for i in range(6):
            r = rnd.uniform(0.09, 0.11)
            b.sphere((-0.5 + (i % 3) * 0.5 + rnd.uniform(-0.05, 0.05), y + (i // 3 - 0.5) * 0.22, 1.08), (r, r, r),
                     color, segments=8, rings=5)
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.cylinder((sx * 0.68, sy * 0.88, 0.86), 0.03, 0.03, 0.54, CRATE_FRAME, segments=6)
    for k in range(6):  # toldo listrado
        y = -0.95 + k * (1.9 / 6) + 1.9 / 12
        b.box((0, y, 1.42), (1.62, 1.9 / 6, 0.05), STRIPE_RED if k % 2 == 0 else STRIPE_WHITE)
    _branch(b, (-0.5, 0.95, 0.8), (-0.5, 1.25, 0.95), 0.03, 0.03, CRATE_FRAME)
    _branch(b, (0.5, 0.95, 0.8), (0.5, 1.25, 0.95), 0.03, 0.03, CRATE_FRAME)
    b.cylinder((-0.55, 1.25, 0.95), 0.04, 0.04, 1.1, CRATE_FRAME, segments=6, rot=(0, 90, 0))
    return b.finish()


def coin():
    """Biscoito dourado em pé (raio 0,3 m, de frente para a pista): borda alta
    mais escura e uma patinha em relevo dos dois lados. Centro na origem."""
    b = Builder("Coin")
    b.cylinder((0, -0.065, 0), 0.3, 0.3, 0.13, GOLD_DARK, segments=24, rot=(-90, 0, 0))
    b.cylinder((0, -0.075, 0), 0.24, 0.24, 0.15, GOLD, segments=24, rot=(-90, 0, 0))
    for side in (-1, 1):
        y = side * 0.075
        b.sphere((0, y, -0.045), (0.085, 0.025, 0.07), GOLD_LIGHT, segments=12, rings=6)
        for k, (tx, tz) in enumerate(((-0.1, 0.035), (-0.04, 0.095), (0.04, 0.095), (0.1, 0.035))):
            b.sphere((tx, y, tz), (0.035, 0.022, 0.038), GOLD_LIGHT, segments=10, rings=5)
    return b.finish()


def carrot():
    """Cenoura do turbo (0,75 m), centro na origem: corpo torneado afinando,
    anéis mais escuros na casca e um tufo de folhas compridas."""
    rnd = random.Random(95)
    b = Builder("Carrot")
    length = 0.75
    # corpo torneado: gordinho em cima, afinando numa ponta arredondada
    rings, sides = 9, 12
    grid = []
    for i in range(rings + 1):
        t = i / rings
        r = 0.19 * (1.0 - t) ** 0.75 + 0.015
        z = length / 2 - t * length
        grid.append([b.bm.verts.new((math.cos(a) * r, math.sin(a) * r, z))
                     for a in (k * 2 * math.pi / sides for k in range(sides))])
    faces = []
    for i in range(rings):
        for k in range(sides):
            k2 = (k + 1) % sides
            faces.append(b.bm.faces.new((grid[i][k], grid[i + 1][k], grid[i + 1][k2], grid[i][k2])))
    faces.append(b.bm.faces.new(list(reversed(grid[0]))))
    faces.append(b.bm.faces.new(grid[-1]))
    verts = [v for ring in grid for v in ring]
    b._paint(faces, CARROT)
    _paint_gradient(b, verts, -length / 2, length / 2, CARROT_DARK, CARROT)
    b.sphere((0, 0, length / 2), (0.2, 0.2, 0.07), CARROT, segments=12, rings=6)
    # risquinhos na casca: anéis pintados mais escuros em algumas alturas
    for i in (2, 4, 6):
        for f in {f for v in grid[i] for f in v.link_faces}:
            for loop in f.loops:
                if loop.vert in grid[i]:
                    loop[b.color] = rgb(CARROT_DARK)
    for k in range(4):  # folhas
        a = k * math.pi / 2 + rnd.uniform(-0.3, 0.3)
        tip = Vector((math.cos(a) * 0.16, math.sin(a) * 0.16, length / 2 + 0.36 + rnd.uniform(-0.05, 0.05)))
        _branch(b, (0, 0, length / 2 + 0.03), tuple(tip), 0.025, 0.015, CARROT_LEAF, segments=5)
        _leaf_clump(b, tuple(tip), (0.065, 0.065, 0.15), rnd, CARROT_LEAF, CARROT_LEAF_LIGHT, segments=7, rings=5)
    return b.finish()


def gate_frame():
    """Moldura de madeira do portão do desafio (a placa colorida e a letra são
    do jogo): postes redondos com bolinha no topo, borda em volta da placa,
    telhadinho de telha em cima e pedrinhas e capim no pé dos postes.
    Medidas do gate.gd: placa de 1,9 m de 0,45 a 2,35 m de altura."""
    rnd = random.Random(97)
    b = Builder("GateFrame")
    panel_w, bottom, top = 1.9, 0.45, 2.35
    post_x = 1.05
    for side in (-1, 1):
        x = side * post_x
        post = b.cylinder((x, 0, 0), 0.11, 0.1, 2.75, WOOD, segments=10, smooth=True)
        _paint_gradient(b, post, 0, 2.75, WOOD_DARK, WOOD)
        b.cylinder((x, 0, 0.0), 0.15, 0.13, 0.12, WOOD_DARK, segments=10)
        for k in range(3):  # pedrinhas e capim no pé do poste
            a = rnd.uniform(0, 2 * math.pi)
            _rock(b, (x + math.cos(a) * 0.22, math.sin(a) * 0.22, 0.04), (0.09, 0.08, 0.07), rnd, moss=False, detail=1, ground=0.0)
        _leaf_clump(b, (x - side * 0.05, 0.18, 0.05), (0.18, 0.12, 0.12), rnd, FERN_DARK, FOREST_SUN, segments=7, rings=4)
    # borda de madeira em volta da placa (dos dois lados)
    for y in (-0.075, 0.075):
        b.box((0, y, top + 0.04), (panel_w + 0.12, 0.05, 0.1), WOOD_DARK)
        b.box((0, y, bottom - 0.04), (panel_w + 0.12, 0.05, 0.1), WOOD_DARK)
        for side in (-1, 1):
            b.box((side * (panel_w / 2 + 0.02), y, (bottom + top) / 2), (0.1, 0.05, top - bottom + 0.16), WOOD_DARK)
        for side in (-1, 1):  # pregos nos cantos
            for z in (bottom + 0.02, top - 0.02):
                b.box((side * (panel_w / 2 + 0.02), y * 1.4, z), (0.035, 0.02, 0.035), NAIL)
    # viga e telhadinho de telha
    b.box((0, 0, 2.66), (2.5, 0.22, 0.2), WOOD_DARK)
    b.prism((0, 0, 2.76), (2.7, 0.62, 0.3), ROOF)
    for k in range(9):  # fileira de telhas na beirada
        x = -1.28 + k * 0.32
        for sy in (-1, 1):
            b.cylinder((x, sy * 0.31, 2.76), 0.07, 0.07, 0.3, ROOF_DARK, segments=6, rot=(0, 90, 0))
    for side in (-1, 1):
        b.sphere((side * post_x, 0, 2.98), (0.12, 0.12, 0.12), WOOD_DARK, segments=10, rings=6)
    return b.finish()


def _hex(color):
    """Cor misturada (lista rgb) de volta para "#rrggbb"."""
    return "#%02X%02X%02X" % tuple(int(round(c * 255)) for c in color[:3])



def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    fence()
    hydrangea("Hydrangea", HYDRANGEA, 1)
    hydrangea("HydrangeaPink", HYDRANGEA_PINK, 2)
    lamp_post()
    palm()
    tree()
    house("House", 8.0, 2, ROOF, 7)
    house("HouseSmall", 6.0, 2, "#D46A3E", 8, plaster="#F6E2B4", shutter="#3E6FA8")
    church()
    bridge()
    hills()
    forest_tree("ForestTree", 81, 6.5, 9)
    forest_tree("ForestTreeTall", 82, 8.0, 11)
    araucaria()
    fern()
    rock_small()
    boulder()
    tree_wall()
    wood_arrow()
    forest_gate()
    mountains()
    city_building("CityShop", 9.0, 8.0, 2, "#C98F6B", "#6A4A3E", 121, roof="tank", neon=NEON_PINK,
                  awning=STRIPE_RED, lit_chance=0.7)
    city_building("CityBlock", 12.0, 10.0, 5, "#D9CDB8", "#7A6E66", 122, roof="tank", lit_chance=0.6)
    city_building("CityTowerSlim", 8.0, 8.0, 8, "#9A5A4E", "#5A3A36", 123, roof="antenna", lit_chance=0.5)
    city_building("CityOffice", 11.0, 9.0, 7, "#6F8C84", "#3E4E52", 124, style="bands", roof="sign", lit_chance=0.45)
    city_building("CityTower", 10.0, 10.0, 11, "#5C6F94", "#34405A", 125, style="bands", roof="antenna", lit_chance=0.4)
    city_lamp()
    city_planter()
    bus_stop()
    city_gate()
    skyline()
    crate()
    dumpster()
    barrier()
    awning()
    fruit_cart()
    coin()
    carrot()
    gate_frame()
    mat = bpy.data.materials.new("scenery")
    for obj in bpy.data.objects:
        obj.data.materials.append(mat)
    os.makedirs(os.path.dirname(GLB_PATH), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=GLB_PATH, export_format="GLB", export_yup=True, export_normals=True,
        export_materials="PLACEHOLDER", export_vertex_color="ACTIVE", export_all_vertex_colors=False,
        export_animations=False, export_skins=False,
    )
    print("ok:", GLB_PATH)


if __name__ == "__main__":
    main()
