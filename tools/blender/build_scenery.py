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
GORGE_PEAK_X = 22.0  # montanhas dos dois lados da cachoeira
GORGE_HALF = 5.0  # meia largura do vão (a água tem 8 m)
WATERFALL_TOP = 42.0  # altura de onde a água cai (o Backdrop usa a mesma)
# degradês das copas e das pedras (sombra embaixo, sol em cima)
LEAF_SHADE = "#3F7F3D"
LEAF_SUN = "#94C862"
FOREST_SHADE = "#3A7A3C"
FOREST_SUN = "#8CC45A"
ARAUCARIA_SHADE = "#356B3A"
ARAUCARIA_SUN = "#7DB050"


def rgb(h):
    h = h.lstrip("#")
    # Valores sRGB direto: o importador do Godot converte a cor dos vértices
    # para linear, e converter aqui também escureceria tudo duas vezes.
    return [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)] + [1.0]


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


def house(name, width, floors, roof_color, seed):
    """Casa enxaimel: reboco claro, vigas escuras, janelas com floreira, telhado vermelho."""
    rnd = random.Random(seed)
    b = Builder(name)
    depth = 6.0
    floor_h = 2.8
    h = floors * floor_h + 0.4
    b.box((0, 0, h / 2), (width, depth, h), PLASTER)
    front = depth / 2 + 0.02
    beam = 0.18
    # vigas: frechais, montantes e diagonais nas pontas
    for f in range(floors + 1):
        z = 0.3 + f * floor_h
        b.box((0, front, min(z, h - beam / 2)), (width, 0.06, beam), TIMBER)
    bays = max(3, round(width / 1.8))
    for i in range(bays + 1):
        x = -width / 2 + beam / 2 + i * (width - beam) / bays
        b.box((x, front, h / 2), (beam, 0.06, h), TIMBER)
    for f in range(floors):
        z0 = 0.3 + f * floor_h
        for i, sgn in ((0, 1), (bays - 1, -1)):
            x0 = -width / 2 + i * (width - beam) / bays
            w = (width - beam) / bays
            ang = math.degrees(math.atan2(floor_h, w)) * sgn
            length = math.hypot(w, floor_h)
            b.box((x0 + w / 2 + beam / 2, front, z0 + floor_h / 2), (length, 0.06, beam), TIMBER, rot=(0, -ang, 0))
    # janelas e porta
    for f in range(floors):
        z0 = 0.3 + f * floor_h
        for i in range(1, bays - 1):
            x = -width / 2 + (i + 0.5) * (width - beam) / bays + beam / 2
            if f == 0 and i == bays // 2:
                b.box((x, front + 0.02, z0 + 1.0), (0.95, 0.06, 2.0), TIMBER)
                b.box((x, front + 0.04, z0 + 1.0), (0.8, 0.06, 1.85), WOOD)
                continue
            b.box((x, front + 0.02, z0 + 1.45), (0.95, 0.05, 1.15), WHITE)
            b.box((x, front + 0.04, z0 + 1.45), (0.78, 0.05, 0.98), WINDOW)
            b.box((x, front + 0.06, z0 + 1.45), (0.06, 0.05, 0.98), WHITE)
            if f > 0 or rnd.random() < 0.5:
                b.box((x, front + 0.16, z0 + 0.8), (1.0, 0.3, 0.2), WOOD_DARK)
                for k in range(4):
                    b.sphere((x - 0.36 + k * 0.24, front + 0.18, z0 + 0.95), (0.13, 0.13, 0.11),
                             rnd.choice((FLOWER_RED, FLOWER_RED, "#F28AB0", LEAF_LIGHT)), segments=6, rings=4)
    # telhado de duas águas, com a cumeeira paralela à pista
    b.prism((0, 0, h), (width + 0.8, depth + 1.2, 3.6), roof_color)
    b.box((0, 0, h - 0.05), (width + 0.8, depth + 1.2, 0.12), ROOF_DARK)
    b.box((width * 0.25, -0.5, h + 2.6), (0.6, 0.6, 1.6), "#8C5A44")  # chaminé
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


def _rock(b, center, radii, rnd, colors=(ROCK, ROCK_DARK, ROCK_LIGHT), moss=True, detail=3):
    """Pedra arredondada: esfera com calombos largos, base achatada no chão,
    degradê do escuro (embaixo) para o claro (em cima) e musgo no topo."""
    res = bmesh.ops.create_icosphere(b.bm, subdivisions=detail, radius=1.0)
    verts = res["verts"]
    lobes = _lobes(rnd, 7, 0.22)
    cut = rnd.uniform(0.7, 0.85)  # topo levemente aplainado, como pedra de rio
    for v in verts:
        d = v.co.normalized()
        v.co = d * _bulge(d, lobes)
        if v.co.z > cut:
            v.co.z = cut + (v.co.z - cut) * 0.35
        if v.co.z < -0.25:
            v.co.z = -0.25
    m = Matrix.LocRotScale(Vector(center), Euler((0, 0, rnd.uniform(0, 6.28))), Vector(radii))
    bmesh.ops.transform(b.bm, matrix=m, verts=verts)
    bmesh.ops.recalc_face_normals(b.bm, faces=list({f for v in verts for f in v.link_faces}))
    b.bm.normal_update()
    base, dark, light = colors
    z0 = center[2] - radii[2] * 0.25
    z1 = center[2] + radii[2] * cut
    _paint_gradient(b, verts, z0, z1, dark, light, top=MOSS if moss else None, top_from=0.62, rnd=rnd, jitter=0.08)
    # a base apoiada no chão fica chapada, sem degradê
    for f in {f for v in verts for f in v.link_faces}:
        if f.normal.z < -0.9:
            f.smooth = False


def rock_small(seed=41):
    rnd = random.Random(seed)
    b = Builder("RockSmall")
    _rock(b, (0, 0, 0.2), (0.55, 0.45, 0.38), rnd)
    _rock(b, (0.5, 0.25, 0.12), (0.28, 0.25, 0.2), rnd)
    return b.finish()


def boulder(seed=51):
    """Pedra grande da pista (no lugar do caixote): 1,5 m de largura, 1,6 m de altura."""
    rnd = random.Random(seed)
    b = Builder("Boulder")
    _rock(b, (0, 0, 0.78), (0.78, 0.6, 0.85), rnd)
    _rock(b, (0.45, 0.2, 0.3), (0.38, 0.35, 0.32), rnd)
    _rock(b, (-0.5, -0.15, 0.25), (0.3, 0.3, 0.26), rnd)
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


def mountains(seed=71):
    """Serra ao fundo: a cachoeira do Piraí cai de um paredão de pedra no vão
    entre duas montanhas altas. A frente (+Y) fica virada para a pista. A água
    em si é desenhada no jogo (Backdrop), na frente do paredão (y = 1,6), entre
    x = -4 e 4 e de z = 2 até WATERFALL_TOP."""
    rnd = random.Random(seed)
    b = Builder("Mountains")
    # serra de trás: alta, azulada pela distância, com o pico atrás da cachoeira
    back = [(0.0, -52.0, 78.0, 42.0, 1.3)]
    for k in range(7):
        x = -140 + k * 46 + rnd.uniform(-9, 9)
        if abs(x) < 20:
            x += 30
        back.append((x, rnd.uniform(-75, -45), rnd.uniform(66, 92), rnd.uniform(48, 62), rnd.uniform(0, 6.28)))
    _ridge(b, (-175, 175), (-115, -10), (80, 22), back, (MOUNTAIN_FAR_DARK, MOUNTAIN_FAR, MOUNTAIN_FAR_TOP,
                                                         MOUNTAIN_FAR_ROCK, 98.0))
    # serra da frente: duas montanhas altas, uma de cada lado do vão da
    # cachoeira, e morros mais baixos indo para os lados
    front = [(-GORGE_PEAK_X, -6.0, 62.0, 36.0, 0.7), (GORGE_PEAK_X, -7.0, 58.0, 36.0, 2.9)]
    for k in range(4):
        x = (-1 if k % 2 else 1) * (62 + (k // 2) * 40 + rnd.uniform(-6, 6))
        front.append((x, rnd.uniform(-28, -12), rnd.uniform(36, 50), rnd.uniform(30, 38), rnd.uniform(0, 6.28)))

    def gorge(x, y):
        """Vão entre as duas montanhas, cavado até o chão na frente do paredão."""
        s = max(0.0, min(1.0, (abs(x) - GORGE_HALF) / 8.0))
        s = s * s * (3 - 2 * s)
        behind = max(0.0, min(1.0, (-y - 12.0) / 6.0))
        return s + (1.0 - s) * behind

    _ridge(b, (-165, 165), (-60, 18), (110, 26), front, (MOUNTAIN_DARK, MOUNTAIN, MOUNTAIN_TOP, CLIFF, 60.0),
           mask=gorge)
    _hill_trees(b, rnd, front, gorge, 90, (-150, 150), (-25, 16), FOREST_SHADE, FOREST_SUN, 2.6, 34)
    # paredão da cachoeira, no fundo do vão: rocha com mata em cima
    wall = b.box((0, -6, WATERFALL_TOP / 2), (2 * GORGE_HALF + 4, 14, WATERFALL_TOP), CLIFF)
    _paint_gradient(b, wall, 0, WATERFALL_TOP, ROCK_DARK, CLIFF)
    for f in {f for v in wall for f in v.link_faces}:
        f.smooth = False
    # blocos de pedra presos nas beiradas do paredão, dos dois lados da água
    for side in (-1, 1):
        for k in range(6):
            z = 5 + k * (WATERFALL_TOP - 8) / 5 + rnd.uniform(-1.5, 1.5)
            _rock(b, (side * rnd.uniform(5.2, 6.4), 1.0, z), (2.0, 1.4, 3.2), rnd,
                  colors=(CLIFF, ROCK_DARK, ROCK), moss=True, detail=2)
    # mata no alto do paredão, apoiada no topo
    for k in range(5):
        x = -6 + k * 3 + rnd.uniform(-0.5, 0.5)
        _leaf_clump(b, (x, rnd.uniform(-9, -3), WATERFALL_TOP + 1.8), (3.6, 3.4, 2.8), rnd,
                    FOREST_SHADE, FOREST_SUN, segments=8, rings=5)
    # poço embaixo da cachoeira, com pedras em volta
    res = bmesh.ops.create_circle(b.bm, cap_ends=True, segments=20, radius=10)
    b._add(res["verts"], POOL, Matrix.Translation((0, 8, 0.2)))
    for k in range(10):
        a = k * math.pi / 9
        _rock(b, (math.cos(a) * 10, 8 + math.sin(a) * 8, 0.6), (1.8, 1.4, 1.3), rnd, moss=False, detail=2)
    return b.finish()


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    fence()
    hydrangea("Hydrangea", HYDRANGEA, 1)
    hydrangea("HydrangeaPink", HYDRANGEA_PINK, 2)
    lamp_post()
    palm()
    tree()
    house("House", 8.0, 2, ROOF, 7)
    house("HouseSmall", 6.0, 2, "#D46A3E", 8)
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
