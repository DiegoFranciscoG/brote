"""La llanta de la portada, vista desde arriba, en dos capas: el caucho y el agua que guarda.

Alrededor, la página dibuja un taco por cada semana del año con los casos reales. Van separadas porque
el caucho gira con el dedo y el agua, que refleja el cielo, no.

    python art/llanta.py salida/ [tamaño]
"""

import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import taller as t  # noqa: E402

# Radios, con el borde de la banda de rodadura en 1.
RIM, SHOULDER, TREAD = 0.56, 0.93, 1.0


def rubber():
    return t.material("caucho", (0.012, 0.0115, 0.011), roughness=0.50, bump=0.3, bump_scale=170,
                      spots=(0.030, 0.027, 0.023), spot_scale=5.0)


def carcass(made):
    profile = t.round_profile([
        (RIM + 0.015, -0.24), (RIM, -0.02), (RIM + 0.005, 0.10), (RIM + 0.045, 0.135), (RIM + 0.075, 0.105),
        (0.70, 0.165), (0.80, 0.185), (0.875, 0.165), (SHOULDER, 0.10), (TREAD, 0.0), (TREAD, -0.24),
    ], radius=0.028)
    t.lathe("carcasa", profile, made, steps=360)
    # Nervios finos del costado, los que deja el molde.
    for radius, height, wide in ((0.665, 0.139, 0.0035), (0.678, 0.1455, 0.0035), (0.862, 0.176, 0.005), (0.905, 0.140, 0.004)):
        t.lathe("nervio", [(radius - wide, height - 0.01), (radius - wide * 0.4, height + 0.007),
                           (radius + wide * 0.4, height + 0.007), (radius + wide, height - 0.01)], made, steps=360)
    for k in range(156):
        angle = 2 * math.pi * k / 156
        block(made, 0.905, 0.972, angle, 0.010, 0.118, 0.018)


def block(made, inner, outer, angle, half_width, height, thick):
    ux, uy = math.cos(angle), math.sin(angle)
    corners = []
    for radius, z in ((inner, height + 0.022), (outer, height - 0.062)):
        for side in (-half_width, half_width):
            for dz in (-thick, thick):
                corners.append((radius * ux - side * uy, radius * uy + side * ux, z + dz))
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (1, 5, 7, 3), (0, 2, 6, 4)]
    thing = t.mesh("nervio", corners, faces, made, smooth=False)
    bevel = thing.modifiers.new("canto", "BEVEL")
    bevel.width = 0.003
    bevel.segments = 2
    return thing


def lettering(text, radius, height, size, start, made, inward=False):
    """Letras en relieve siguiendo la curva del costado, como salen del molde."""
    font = bpy.data.fonts.load(t.FONT, check_existing=True)
    angle = start
    for letter in text:
        curve = bpy.data.curves.new("letra", "FONT")
        curve.body = letter if letter != " " else "I"
        curve.font = font
        curve.size = size
        curve.extrude = 0.012
        curve.bevel_depth = 0.0022
        curve.bevel_resolution = 2
        curve.align_x = "CENTER"
        thing = bpy.data.objects.new("letra", curve)
        bpy.context.collection.objects.link(thing)
        bpy.context.view_layer.update()
        advance = (thing.dimensions.x + size * 0.13) / radius
        if letter == " ":
            bpy.data.objects.remove(thing)
            angle += (1 if inward else -1) * size * 0.5 / radius
            continue
        angle += (1 if inward else -1) * advance / 2
        thing.location = (radius * math.cos(angle), radius * math.sin(angle), height)
        thing.rotation_euler = (0, 0, angle + (math.pi / 2 if inward else -math.pi / 2))
        curve.materials.append(made)
        angle += (1 if inward else -1) * advance / 2


def rubber_layer(path, size):
    t.reset(size, size, samples=110)
    t.sky(strength=0.55)
    # Luz alta y ancha: al girar la llanta no se nota que la luz gira con ella.
    t.sun(angle=(0.80, 0.25, 0.4), energy=5.5, softness=0.35)
    made = rubber()
    raised = t.material("relieve", (0.030, 0.028, 0.026), roughness=0.38, bump=0.2, bump_scale=200)
    carcass(made)
    lettering("BROTE", 0.735, 0.176, 0.118, math.radians(127), raised)
    lettering("ECUADOR", 0.735, 0.176, 0.118, math.radians(-3), raised)
    lettering("CADA TACO UNA SEMANA", 0.752, 0.182, 0.040, math.radians(-128), raised)
    # Dentro no hay nada: el hueco queda transparente para la capa del agua.
    t.camera((0, 0, 10), (0, 0, 0), ortho=2.0)
    t.render(path)


def water_layer(path, size):
    t.reset(size, size, samples=140)
    t.sky(strength=1.0, top=(0.22, 0.40, 0.58), horizon=(0.95, 0.93, 0.87))
    t.sun(angle=(0.42, 0.18, 0.0), energy=1.2, softness=0.4)
    t.disc("agua", RIM + 0.03, 0.0, t.water(ripple=0.016, scale=5.0, mirrored=0.32, tint=(0.24, 0.27, 0.13),
                                          depth_color=(0.020, 0.024, 0.011)))
    leaf = t.material("palma", (0.012, 0.022, 0.008), roughness=0.6)
    for k, (x, y, heading, length) in enumerate(((-0.95, 0.42, -0.35, 0.95), (-0.35, 0.98, -1.35, 0.75),
                                                 (0.90, -0.75, 2.45, 0.80), (0.98, -0.20, 2.95, 0.55))):
        t.only_reflected(t.frond((x, y, 4.0), heading, length, leaf, seed=k))
    made = rubber()
    # La pared interior de la llanta, que se mete en el agua y se refleja en el borde.
    t.lathe("pared", [(RIM + 0.012, -0.2), (RIM + 0.006, 0.0), (RIM + 0.012, 0.10)], made, steps=240)
    skin = t.material("gusarapo", (0.30, 0.21, 0.11), roughness=0.3)
    rng = __import__("random").Random(11)
    for k in range(17):
        radius, angle = rng.uniform(0.37, 0.51), rng.uniform(0, 2 * math.pi)
        t.larva((radius * math.cos(angle), radius * math.sin(angle), 0.012), rng.uniform(0, 6.28),
                rng.uniform(0.040, 0.062), skin, bend=rng.choice((-1, 1)) * rng.uniform(0.7, 1.1), seed=k)
    t.camera((0, 0, 10), (0, 0, 0), ortho=2 * RIM + 0.02)
    t.render(path)


if __name__ == "__main__":
    target = sys.argv[1]
    size = int(sys.argv[2]) if len(sys.argv) > 2 else 1600
    os.makedirs(target, exist_ok=True)
    rubber_layer(os.path.join(target, "caucho.png"), size)
    water_layer(os.path.join(target, "agua.png"), size * 5 // 8)
