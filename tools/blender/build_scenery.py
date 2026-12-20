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
    rnd = random.Random(seed)
    b = Builder("Tree")
    b.cylinder((0, 0, 0), 0.25, 0.18, 2.2, TRUNK_DARK, segments=7)
    for _ in range(5):
        c = (rnd.uniform(-0.8, 0.8), rnd.uniform(-0.8, 0.8), rnd.uniform(2.8, 3.8))
        r = rnd.uniform(1.0, 1.4)
        b.sphere(c, (r, r, r * 0.9), rnd.choice((LEAF, LEAF_LIGHT, LEAF)), segments=10, rings=7)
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
    """Morros de fundo: cones baixos e arredondados."""
    rnd = random.Random(11)
    b = Builder("Hills")
    for k in range(7):
        x = -90 + k * 30 + rnd.uniform(-8, 8)
        h = rnd.uniform(16, 28)
        r = rnd.uniform(30, 42)
        res = bmesh.ops.create_cone(b.bm, cap_ends=False, segments=16, radius1=r, radius2=r * 0.45, depth=h)
        m = Matrix.Translation((x, rnd.uniform(-10, 10), h / 2))
        verts = b._add(res["verts"], HILL if k % 2 else HILL_DARK, m)
        for f in {f for v in verts for f in v.link_faces}:
            f.smooth = True
        b.sphere((x, 0, h), (r * 0.45, r * 0.45, h * 0.35), HILL if k % 2 else HILL_DARK, segments=16, rings=6)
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
