"""Los ocho sitios de la casa donde se guarda agua, para la ronda semanal.

    python art/patio.py salida/ [tamaño] [nombre ...]
"""

import math
import os
import random
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import llanta  # noqa: E402
import taller as t  # noqa: E402


def stage(size, target=(0, 0, 0.35), distance=4.6, height=3.3, lens=62, samples=72):
    t.reset(size, size, samples=samples)
    t.sky(strength=0.75, top=(0.45, 0.60, 0.74))
    t.sun(angle=(0.72, 0.12, 0.75), energy=4.2, softness=0.09)
    # El vidrio deja ver el fondo de la página en vez de un hueco negro.
    bpy.context.scene.cycles.film_transparent_glass = True
    t.shadow_floor()
    t.camera((0.55, -distance, height), target, lens=lens * 1.34)


def pond(radius, height, **more):
    settings = dict(ripple=0.02, scale=6.0, tint=(0.36, 0.40, 0.24), depth_color=(0.035, 0.040, 0.018))
    settings.update(more)
    return t.disc("agua", radius, height, t.water(**settings))


def tube(points, thickness, made, closed=False):
    curve = bpy.data.curves.new("alambre", "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = thickness
    curve.bevel_resolution = 5
    spline = curve.splines.new("BEZIER")
    spline.bezier_points.add(len(points) - 1)
    for point, where in zip(spline.bezier_points, points):
        point.co = where
        point.handle_left_type = point.handle_right_type = "AUTO"
    spline.use_cyclic_u = closed
    curve.materials.append(made)
    thing = bpy.data.objects.new("alambre", curve)
    bpy.context.collection.objects.link(thing)
    return thing


def leaf(where, heading, length, made, seed=0, lift=0.0, curl=0.12):
    rng = random.Random(seed)
    vertices, faces = [], []
    steps = 9
    for k in range(steps + 1):
        s = k / steps
        wide = length * 0.24 * math.sin(math.pi * min(1, s * 0.92 + 0.05)) ** 0.8
        bow = lift * s + curl * length * math.sin(math.pi * s)
        for side in (-1, 0, 1):
            x, y = s * length, side * wide
            z = bow + abs(side) * wide * 0.35 + rng.uniform(-0.004, 0.004)
            vertices.append((where[0] + x * math.cos(heading) - y * math.sin(heading),
                             where[1] + x * math.sin(heading) + y * math.cos(heading), where[2] + z))
    for k in range(steps):
        for side in range(2):
            a = k * 3 + side
            faces.append((a, a + 1, a + 4, a + 3))
    return t.mesh("hoja", vertices, faces, made)


def tanque(size):
    """El tanque azul de plástico de 55 galones, sin tapa y lleno."""
    stage(size, target=(0, 0, 0.72), distance=5.4, height=3.9, lens=64)
    blue = t.material("plastico", (0.012, 0.085, 0.26), roughness=0.36, bump=0.12, bump_scale=30,
                      spots=(0.030, 0.10, 0.22), spot_scale=3.2)
    outer = [(0.0, 0.0), (0.50, 0.0), (0.535, 0.05), (0.54, 0.42), (0.565, 0.45), (0.565, 0.50), (0.54, 0.53),
             (0.54, 0.95), (0.565, 0.98), (0.565, 1.03), (0.54, 1.06), (0.535, 1.40), (0.555, 1.43), (0.555, 1.49),
             (0.505, 1.49), (0.50, 1.40), (0.50, 0.6)]
    t.lathe("tanque", t.round_profile(outer, 0.022), blue, steps=220)
    pond(0.502, 1.30)
    dry = t.material("hoja seca", (0.20, 0.105, 0.035), roughness=0.7)
    for k, (x, y, a) in enumerate(((0.12, -0.10, 0.4), (-0.22, 0.16, 2.0), (0.26, 0.20, 4.1))):
        leaf((x, y, 1.302), a, 0.15, dry, seed=k, curl=0.04)


def bucket_profile(bottom, top, height):
    return [(0.0, 0.0), (bottom, 0.0), (bottom + (top - bottom) * 0.9, height * 0.9), (top + 0.022, height * 0.9),
            (top + 0.028, height), (top - 0.012, height), (bottom - 0.02, 0.05)]


def balde(size):
    stage(size, target=(0, 0, 0.44), distance=4.5, height=3.3)
    red = t.material("plastico", (0.50, 0.018, 0.016), roughness=0.34, bump=0.06, bump_scale=45,
                     spots=(0.36, 0.028, 0.022), spot_scale=4)
    wire = t.material("alambre", (0.55, 0.55, 0.54), roughness=0.32, metallic=1.0)
    t.lathe("balde", t.round_profile(bucket_profile(0.40, 0.54, 0.90), 0.018), red, steps=200)
    for z in (0.60, 0.66):
        radius = 0.40 + 0.14 * z / 0.90
        t.lathe("nervio", [(radius, z - 0.014), (radius + 0.018, z), (radius, z + 0.014)], red, steps=200)
    pond(0.505, 0.74)
    points = [(0.575 * math.cos(a), -0.575 * abs(math.sin(a)) * 0.93, 0.80 - 0.26 * abs(math.sin(a)))
              for a in (k * math.pi / 14 for k in range(15))]
    tube(points, 0.012, wire)


def florero(size):
    """Un florero de vidrio con agua de varios días y cartuchos."""
    stage(size, target=(0, 0, 0.92), distance=6.4, height=2.3, lens=60, samples=110)
    glass = t.material("vidrio", (0.93, 0.97, 0.95), roughness=0.01, transmission=1.0, ior=1.45)
    outer = [(0.0, 0.0), (0.24, 0.0), (0.27, 0.04), (0.29, 0.32), (0.235, 0.66), (0.275, 0.90)]
    inner = [(0.258, 0.90), (0.216, 0.66), (0.268, 0.32), (0.245, 0.09), (0.0, 0.075)]
    t.lathe("vidrio", t.round_profile(outer + inner, 0.012), glass, steps=160)
    liquid = t.material("agua turbia", (0.66, 0.70, 0.46), roughness=0.0, transmission=1.0, ior=1.33)
    t.lathe("agua", [(0.0, 0.08), (0.243, 0.093), (0.266, 0.32), (0.245, 0.47), (0.0, 0.47)], liquid, steps=160)
    stem = t.material("tallo", (0.085, 0.17, 0.030), roughness=0.45)
    white = t.material("petalo", (0.86, 0.85, 0.76), roughness=0.42)
    spadix = t.material("espiga", (0.80, 0.46, 0.03), roughness=0.7, bump=0.8, bump_scale=60)
    green = t.material("hoja", (0.045, 0.12, 0.025), roughness=0.38)
    for k, (x, y, tall, turn) in enumerate(((-0.34, -0.05, 1.62, 3.7), (0.05, -0.18, 1.86, 4.9), (0.40, 0.02, 1.55, 5.9))):
        tube([(-x * 0.42, -y * 0.4, 0.12), (x * 0.15, y * 0.3, 0.80), (x * 0.75, y, tall)], 0.020, stem)
        calla((x * 0.75, y, tall), turn, 0.36, white, spadix)
    for k, (a, tall) in enumerate(((2.6, 0.42), (0.35, 0.40), (4.4, 0.30))):
        leaf((0.10 * math.cos(a), 0.10 * math.sin(a), 0.86), a, 0.62, green, seed=k, lift=tall, curl=0.18)


def calla(where, turn, length, white, spadix):
    """Un cartucho: una sola hoja blanca enrollada en embudo, con la punta hacia un lado."""
    vertices, faces = [], []
    rings, steps = 14, 40
    for i in range(rings + 1):
        s = i / rings
        for j in range(steps + 1):
            a = -math.pi * 1.04 + 2.08 * math.pi * j / steps
            front = (1 + math.cos(a)) / 2
            tall = s * length * (0.72 + 0.62 * front ** 2)
            wide = length * (0.055 + 0.36 * s ** 2.1) * (1 + 0.35 * s * front)
            flare = length * 0.16 * s ** 4 * front
            x, y = (wide + flare) * math.cos(a), wide * math.sin(a)
            vertices.append((where[0] + x * math.cos(turn) - y * math.sin(turn),
                             where[1] + x * math.sin(turn) + y * math.cos(turn),
                             where[2] + tall - length * 0.26 * s ** 5 * front))
    row = steps + 1
    for i in range(rings):
        for j in range(steps):
            faces.append((i * row + j, i * row + j + 1, (i + 1) * row + j + 1, (i + 1) * row + j))
    petal = t.mesh("petalo", vertices, faces, white)
    thick = petal.modifiers.new("grosor", "SOLIDIFY")
    thick.thickness = 0.006
    tube([(where[0], where[1], where[2] + 0.04), (where[0], where[1], where[2] + length * 0.66)], 0.020, spadix)


def maceta(size):
    """La maceta con su plato lleno: el agua que queda abajo es la que cuenta."""
    stage(size, target=(0, 0, 0.62), distance=5.5, height=3.4, lens=62)
    clay = t.material("barro", (0.42, 0.135, 0.055), roughness=0.82, bump=0.35, bump_scale=70,
                      spots=(0.56, 0.30, 0.19), spot_scale=3.4)
    soil = t.material("tierra", (0.032, 0.020, 0.012), roughness=0.95, bump=1.0, bump_scale=34)
    green = t.material("hoja", (0.050, 0.145, 0.028), roughness=0.33, spots=(0.11, 0.20, 0.055), spot_scale=7)
    saucer = [(0.0, 0.0), (0.60, 0.0), (0.70, 0.16), (0.665, 0.16), (0.58, 0.045), (0.0, 0.045)]
    t.lathe("plato", t.round_profile(saucer, 0.016), clay, steps=200)
    pond(0.645, 0.118, scale=4.0)
    pot = [(0.0, 0.05), (0.335, 0.05), (0.455, 0.60), (0.515, 0.60), (0.53, 0.78), (0.475, 0.78), (0.45, 0.66), (0.40, 0.50)]
    t.lathe("maceta", t.round_profile(pot, 0.018), clay, steps=200)
    t.disc("tierra", 0.462, 0.70, soil)
    rng = random.Random(4)
    for k in range(17):
        a = k * 2.399
        length = rng.uniform(0.55, 0.80)
        leaf((0.05 * math.cos(a), 0.05 * math.sin(a), 0.70), a, length, green, seed=k, lift=rng.uniform(0.25, 0.75), curl=0.30)


def botellas(size):
    """Botellas y tarrinas que quedaron en el patio después de la lluvia."""
    stage(size, target=(0.02, 0, 0.26), distance=4.1, height=2.7, lens=62, samples=110)
    green = t.material("vidrio verde", (0.10, 0.36, 0.10), roughness=0.03, transmission=1.0, ior=1.45)
    clear = t.material("plastico claro", (0.90, 0.95, 0.97), roughness=0.05, transmission=1.0, ior=1.30)
    cup = t.material("tarrina", (0.80, 0.80, 0.76), roughness=0.4, spots=(0.60, 0.58, 0.50), spot_scale=5)
    bottle = [(0.0, 0.0), (0.150, 0.0), (0.158, 0.03), (0.158, 0.44), (0.055, 0.66), (0.050, 0.84), (0.062, 0.85), (0.062, 0.89)]
    shell = bottle + [(radius - 0.012 if radius > 0.02 else 0.0, z + (0.012 if z < 0.01 else 0)) for radius, z in reversed(bottle[1:])]
    t.lathe("botella", t.round_profile(shell, 0.010), green, steps=120).location = (-0.42, 0.28, 0)
    liquid = t.material("agua", (0.75, 0.80, 0.62), roughness=0.0, transmission=1.0, ior=1.33)
    t.lathe("agua", [(0.0, 0.016), (0.140, 0.016), (0.143, 0.22), (0.0, 0.22)], liquid, steps=120).location = (-0.42, 0.28, 0)
    # La botella plástica cortada, llena hasta el filo.
    cut = [(0.0, 0.03), (0.13, 0.0), (0.19, 0.03), (0.182, 0.10), (0.19, 0.17), (0.182, 0.24), (0.19, 0.31), (0.19, 0.44)]
    thin = cut + [(radius - 0.006 if radius > 0.02 else 0.0, z + 0.004) for radius, z in reversed(cut)]
    t.lathe("botella cortada", thin, clear, steps=140).location = (0.36, 0.10, 0)
    t.lathe("agua", [(0.0, 0.036), (0.120, 0.010), (0.180, 0.034), (0.173, 0.10), (0.181, 0.17), (0.173, 0.24), (0.181, 0.31),
                     (0.181, 0.35), (0.0, 0.35)], liquid, steps=140).location = (0.36, 0.10, 0)
    tub = [(0.0, 0.0), (0.20, 0.0), (0.255, 0.26), (0.275, 0.262), (0.275, 0.275), (0.245, 0.275), (0.19, 0.012)]
    t.lathe("tarrina", t.round_profile(tub, 0.008), cup, steps=140).location = (-0.06, -0.36, 0)
    pond(0.232, 0.19).location = (-0.06, -0.36, 0)
    cap = t.material("tapa", (0.55, 0.03, 0.02), roughness=0.4)
    t.lathe("tapa", t.round_profile([(0.0, 0.05), (0.068, 0.05), (0.072, 0.0), (0.062, 0.0), (0.058, 0.04), (0.0, 0.04)], 0.006),
            cap, steps=80).location = (0.50, -0.40, 0)


def bebedero(size):
    """El plato de agua del perro, de acero."""
    stage(size, target=(0, 0, 0.12), distance=3.9, height=3.0, lens=66)
    steel = t.material("acero", (0.62, 0.62, 0.61), roughness=0.20, metallic=1.0, bump=0.03, bump_scale=90)
    rubber = t.material("goma", (0.015, 0.015, 0.015), roughness=0.6)
    bowl = [(0.0, 0.05), (0.40, 0.05), (0.58, 0.02), (0.66, 0.02), (0.565, 0.30), (0.535, 0.31), (0.43, 0.10), (0.38, 0.075), (0.0, 0.075)]
    t.lathe("plato", t.round_profile(bowl, 0.022, 7), steel, steps=220)
    t.lathe("goma", [(0.62, 0.0), (0.675, 0.0), (0.675, 0.028), (0.62, 0.028)], rubber, steps=220, closed=True)
    pond(0.515, 0.245, tint=(0.52, 0.55, 0.44), depth_color=(0.13, 0.135, 0.10))
    hair = t.material("pelo", (0.10, 0.06, 0.03), roughness=0.6)
    rng = random.Random(8)
    for _ in range(9):
        x, y, a = rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), rng.uniform(0, 6.28)
        tube([(x, y, 0.2465), (x + 0.03 * math.cos(a), y + 0.03 * math.sin(a), 0.2465),
              (x + 0.06 * math.cos(a + 0.4), y + 0.06 * math.sin(a + 0.4), 0.2465)], 0.0012, hair)


def canaleta(size):
    """Un tramo de canaleta tapado con hojas: el agua no baja y se queda."""
    stage(size, target=(0, 0.02, 0.10), distance=3.7, height=3.1, lens=60)
    zinc = t.material("zinc", (0.50, 0.52, 0.53), roughness=0.42, metallic=0.9, bump=0.12, bump_scale=26,
                      spots=(0.32, 0.27, 0.22), spot_scale=5)
    half, reach = 0.24, 1.05
    ring = [(half * math.cos(a), half + 0.0 - half * math.sin(a)) for a in (math.pi * k / 24 for k in range(25))]
    lip = [(half + 0.030, half + 0.035), (half + 0.034, half + 0.012), (half + 0.012, half + 0.004)]
    section = lip + ring + [(-x, z) for x, z in reversed(lip)]
    inner = [(x * 0.95, z + 0.010) for x, z in reversed(ring)]
    outline = section + inner
    turn = 0.42
    vertices, faces = [], []
    for along in (-reach, reach):
        for across, z in outline:
            vertices.append((along * math.cos(turn) - across * math.sin(turn), along * math.sin(turn) + across * math.cos(turn), z))
    count = len(outline)
    for k in range(count):
        following = (k + 1) % count
        faces.append((k, following, count + following, count + k))
    made = t.mesh("canaleta", vertices, faces, zinc)
    made.modifiers.new("canto", "EDGE_SPLIT")
    # Las tapas de los extremos.
    for along in (-reach, reach):
        end = [(along * math.cos(turn) - x * math.sin(turn), along * math.sin(turn) + x * math.cos(turn), z)
               for x, z in ring]
        t.mesh("tapa", end, [tuple(range(len(end)))], zinc, smooth=False)
    level, wide = 0.185, 0.232
    corners = [(along * math.cos(turn) - across * math.sin(turn), along * math.sin(turn) + across * math.cos(turn), level)
               for along, across in ((-reach, -wide), (reach, -wide), (reach, wide), (-reach, wide))]
    t.mesh("agua", corners, [(0, 1, 2, 3)], t.water(ripple=0.02, scale=6, tint=(0.36, 0.36, 0.20), depth_color=(0.035, 0.032, 0.014)), smooth=False)
    browns = [t.material("seca", color, roughness=0.75) for color in ((0.23, 0.115, 0.035), (0.33, 0.19, 0.06), (0.13, 0.066, 0.025), (0.13, 0.17, 0.04))]
    rng = random.Random(21)
    for k in range(44):
        along = -0.85 + abs(rng.gauss(0, 0.42)) if k < 34 else rng.uniform(-0.2, 0.95)
        across = rng.uniform(-0.17, 0.17)
        pile = 0.10 * math.exp(-((along + 0.62) / 0.28) ** 2) * rng.random()
        leaf((along * math.cos(turn) - across * math.sin(turn), along * math.sin(turn) + across * math.cos(turn), level + 0.004 + pile),
             rng.uniform(0, 6.28), rng.uniform(0.13, 0.22), rng.choice(browns), seed=k, lift=rng.uniform(-0.01, 0.04), curl=0.16)


def tire(size):
    """La misma llanta de la portada, tirada en el patio."""
    stage(size, target=(0, 0, 0.12), distance=4.6, height=3.6, lens=60)
    made = llanta.rubber()
    raised = t.material("relieve", (0.030, 0.028, 0.026), roughness=0.38, bump=0.2, bump_scale=200)
    llanta.carcass(made)
    llanta.lettering("BROTE", 0.735, 0.176, 0.118, math.radians(-68), raised)
    t.lathe("pared", [(llanta.RIM + 0.012, -0.2), (llanta.RIM + 0.004, 0.0), (llanta.RIM + 0.012, 0.10)], made, steps=240)
    pond(llanta.RIM + 0.03, 0.0, mirrored=0.4, tint=(0.24, 0.27, 0.13), depth_color=(0.020, 0.024, 0.011))
    for thing in bpy.context.collection.objects:
        if thing.type in ("MESH", "FONT") and thing.name != "piso":
            thing.location.z += 0.24


OBJECTS = {"tanque": tanque, "llanta": tire, "balde": balde, "maceta": maceta, "florero": florero, "botellas": botellas,
           "bebedero": bebedero, "canaleta": canaleta}

if __name__ == "__main__":
    target = sys.argv[1]
    size = int(sys.argv[2]) if len(sys.argv) > 2 else 900
    os.makedirs(target, exist_ok=True)
    for name in sys.argv[3:] or OBJECTS:
        OBJECTS[name](size)
        t.render(os.path.join(target, f"{name}.png"))
