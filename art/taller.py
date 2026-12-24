"""Piezas comunes para los dibujos de brote: luz, materiales y agua. Se usa con el módulo bpy.

Todo lo que se ve en la página es geometría con materiales físicos y luz de cielo. No hay íconos ni
fotos ajenas.
"""

import math
import os
import random

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
FONT = os.path.join(HERE, "letra", "Anybody-ExtraExpanded.ttf")


def reset(width, height, samples=96, transparent=True):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 8
    scene.cycles.transparent_max_bounces = 12
    scene.cycles.caustics_reflective = False
    scene.cycles.caustics_refractive = False
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.film_transparent = transparent
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA" if transparent else "RGB"
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    return scene


def sky(strength=0.5, top=(0.55, 0.68, 0.80), horizon=(0.93, 0.92, 0.88)):
    """Cielo nublado: claro y parejo, con nubes que se ven reflejadas en el agua."""
    world = bpy.data.worlds.new("cielo")
    bpy.context.scene.world = world
    world.use_nodes = True
    nodes, links = world.node_tree.nodes, world.node_tree.links
    nodes.clear()
    coordinates = nodes.new("ShaderNodeTexCoord")
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 2.6
    noise.inputs["Detail"].default_value = 7
    noise.inputs["Roughness"].default_value = 0.55
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.42
    ramp.color_ramp.elements[0].color = (*top, 1)
    ramp.color_ramp.elements[1].position = 0.62
    ramp.color_ramp.elements[1].color = (*horizon, 1)
    background = nodes.new("ShaderNodeBackground")
    background.inputs["Strength"].default_value = strength
    output = nodes.new("ShaderNodeOutputWorld")
    links.new(coordinates.outputs["Generated"], noise.inputs["Vector"])
    links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], background.inputs["Color"])
    links.new(background.outputs["Background"], output.inputs["Surface"])


def sun(angle=(0.75, 0.1, 0.9), energy=3.0, softness=0.12):
    data = bpy.data.lights.new("sol", "SUN")
    data.energy = energy
    data.angle = softness
    data.color = (1.0, 0.95, 0.88)
    light = bpy.data.objects.new("sol", data)
    light.rotation_euler = angle
    bpy.context.collection.objects.link(light)
    return light


def material(name, color, roughness=0.5, metallic=0.0, bump=0.0, bump_scale=60.0, spots=None,
             spot_scale=6.0, transmission=0.0, ior=1.45, coat=0.0):
    """Material físico con manchas y relieve finos: nada en un patio es liso ni de un solo color."""
    made = bpy.data.materials.new(name)
    made.use_nodes = True
    nodes, links = made.node_tree.nodes, made.node_tree.links
    shader = nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["IOR"].default_value = ior
    shader.inputs["Transmission Weight"].default_value = transmission
    shader.inputs["Coat Weight"].default_value = coat
    coordinates = nodes.new("ShaderNodeTexCoord")
    if spots is not None:
        noise = nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = spot_scale
        noise.inputs["Detail"].default_value = 9
        noise.inputs["Roughness"].default_value = 0.68
        links.new(coordinates.outputs["Object"], noise.inputs["Vector"])
        ramp = nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.elements[0].position = 0.40
        ramp.color_ramp.elements[0].color = (*spots, 1)
        ramp.color_ramp.elements[1].position = 0.62
        ramp.color_ramp.elements[1].color = (*color, 1)
        links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
        links.new(ramp.outputs["Color"], shader.inputs["Base Color"])
        rough = nodes.new("ShaderNodeMapRange")
        rough.inputs["To Min"].default_value = min(1.0, roughness + 0.22)
        rough.inputs["To Max"].default_value = max(0.05, roughness - 0.06)
        links.new(noise.outputs["Fac"], rough.inputs["Value"])
        links.new(rough.outputs["Result"], shader.inputs["Roughness"])
    if bump:
        grain = nodes.new("ShaderNodeTexNoise")
        grain.inputs["Scale"].default_value = bump_scale
        grain.inputs["Detail"].default_value = 6
        links.new(coordinates.outputs["Object"], grain.inputs["Vector"])
        relief = nodes.new("ShaderNodeBump")
        relief.inputs["Strength"].default_value = bump
        relief.inputs["Distance"].default_value = 0.01
        links.new(grain.outputs["Fac"], relief.inputs["Height"])
        links.new(relief.outputs["Normal"], shader.inputs["Normal"])
    return made


def water(name="agua", tint=(0.55, 0.62, 0.45), depth_color=(0.075, 0.085, 0.045), ripple=0.05, scale=7.0,
          mirrored=None):
    """Agua guardada: espejo arriba y fondo verdoso. No hace falta simular el volumen.

    `mirrored` fija cuánto refleja cuando se mira justo desde arriba, donde el agua casi no refleja.
    """
    made = bpy.data.materials.new(name)
    made.use_nodes = True
    nodes, links = made.node_tree.nodes, made.node_tree.links
    nodes.clear()
    coordinates = nodes.new("ShaderNodeTexCoord")
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = scale
    noise.inputs["Detail"].default_value = 2
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = ripple
    bump.inputs["Distance"].default_value = 0.05
    links.new(coordinates.outputs["Object"], noise.inputs["Vector"])
    links.new(noise.outputs["Fac"], bump.inputs["Height"])
    silt = nodes.new("ShaderNodeTexNoise")
    silt.inputs["Scale"].default_value = 3.0
    silt.inputs["Detail"].default_value = 8
    links.new(coordinates.outputs["Object"], silt.inputs["Vector"])
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.35
    ramp.color_ramp.elements[0].color = (*depth_color, 1)
    ramp.color_ramp.elements[1].position = 0.75
    ramp.color_ramp.elements[1].color = (*(channel * 0.42 for channel in tint), 1)
    links.new(silt.outputs["Fac"], ramp.inputs["Fac"])
    bottom = nodes.new("ShaderNodeBsdfDiffuse")
    links.new(ramp.outputs["Color"], bottom.inputs["Color"])
    mirror = nodes.new("ShaderNodeBsdfGlossy")
    mirror.inputs["Roughness"].default_value = 0.015
    links.new(bump.outputs["Normal"], mirror.inputs["Normal"])
    fresnel = nodes.new("ShaderNodeFresnel")
    fresnel.inputs["IOR"].default_value = 1.9
    links.new(bump.outputs["Normal"], fresnel.inputs["Normal"])
    mix = nodes.new("ShaderNodeMixShader")
    if mirrored is None:
        links.new(fresnel.outputs["Fac"], mix.inputs["Fac"])
    else:
        mix.inputs["Fac"].default_value = mirrored
    links.new(bottom.outputs["BSDF"], mix.inputs[1])
    links.new(mirror.outputs["BSDF"], mix.inputs[2])
    output = nodes.new("ShaderNodeOutputMaterial")
    links.new(mix.outputs["Shader"], output.inputs["Surface"])
    return made


def mesh(name, vertices, faces, made=None, smooth=True):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.update()
    thing = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(thing)
    if smooth:
        for polygon in data.polygons:
            polygon.use_smooth = True
    if made is not None:
        data.materials.append(made)
    return thing


def lathe(name, profile, made, steps=160, smooth=True, closed=False):
    """Gira un perfil (radio, altura) alrededor del eje vertical."""
    vertices, faces = [], []
    count = len(profile)
    for step in range(steps):
        angle = 2 * math.pi * step / steps
        for radius, height in profile:
            vertices.append((radius * math.cos(angle), radius * math.sin(angle), height))
    for step in range(steps):
        following = (step + 1) % steps
        for i in range(count if closed else count - 1):
            j = (i + 1) % count
            faces.append((step * count + i, following * count + i, following * count + j, step * count + j))
    return mesh(name, vertices, faces, made, smooth)


def disc(name, radius, height, made, steps=128):
    vertices = [(0, 0, height)]
    vertices += [(radius * math.cos(2 * math.pi * k / steps), radius * math.sin(2 * math.pi * k / steps), height)
                 for k in range(steps)]
    faces = [(0, k + 1, (k + 1) % steps + 1) for k in range(steps)]
    return mesh(name, vertices, faces, made)


def round_profile(points, radius=0.02, steps=5):
    """Redondea las esquinas de un perfil para que los bordes atrapen la luz."""
    result = [points[0]]
    for before, corner, after in zip(points, points[1:], points[2:]):
        def toward(target):
            dx, dy = target[0] - corner[0], target[1] - corner[1]
            length = math.hypot(dx, dy) or 1
            reach = min(radius, length / 2.2)
            return corner[0] + dx / length * reach, corner[1] + dy / length * reach
        start, end = toward(before), toward(after)
        for k in range(steps + 1):
            t = k / steps
            result.append(tuple((1 - t) ** 2 * a + 2 * t * (1 - t) * c + t ** 2 * b
                                for a, c, b in zip(start, corner, end)))
    result.append(points[-1])
    return result


def frond(origin, heading, length, made, droop=0.25, leaflets=34, seed=0):
    """Hoja de palma: un nervio y muchas hojuelas. Sirve para que el agua tenga algo que reflejar."""
    rng = random.Random(seed)
    vertices, faces = [], []
    ux, uy = math.cos(heading), math.sin(heading)
    for k in range(leaflets):
        along = (k + 1) / leaflets
        base = (origin[0] + ux * length * along, origin[1] + uy * length * along, origin[2] - droop * along ** 2)
        reach = length * 0.42 * math.sin(math.pi * (0.12 + 0.86 * along)) * rng.uniform(0.85, 1.1)
        for side in (-1, 1):
            tilt = heading + side * (1.15 - 0.55 * along) + rng.uniform(-0.05, 0.05)
            tip = (base[0] + math.cos(tilt) * reach, base[1] + math.sin(tilt) * reach, base[2] - 0.12 * reach)
            wide = length * 0.011
            start = len(vertices)
            vertices += [(base[0] - uy * wide, base[1] + ux * wide, base[2]),
                         (base[0] + uy * wide, base[1] - ux * wide, base[2]),
                         ((base[0] + tip[0]) / 2 + uy * wide * 1.6, (base[1] + tip[1]) / 2 - ux * wide * 1.6, base[2]),
                         tip]
            faces.append((start, start + 1, start + 2, start + 3))
    return mesh("palma", vertices, faces, made, smooth=False)


def only_reflected(thing):
    """Que se vea en el agua y en ningún otro lado."""
    thing.visible_camera = False
    thing.visible_shadow = False
    thing.visible_diffuse = False


def larva(where, heading, size, made, bend=0.9, seed=0):
    """Gusarapo: cabeza abajo, colgado de la superficie por la cola, con el cuerpo en segmentos."""
    rng = random.Random(seed)
    curve = bpy.data.curves.new("gusarapo", "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = 0.075 * size
    curve.bevel_resolution = 3
    curve.resolution_u = 6
    spline = curve.splines.new("BEZIER")
    count = 7
    spline.bezier_points.add(count - 1)
    x = y = 0.0
    direction = heading
    for k, point in enumerate(spline.bezier_points):
        point.co = (where[0] + x, where[1] + y, where[2] - 0.05 * size * k)
        point.handle_left_type = point.handle_right_type = "AUTO"
        point.radius = (0.35, 0.55, 0.72, 0.85, 1.05, 1.45, 1.25)[k]
        direction += bend * (0.42 if k < 3 else -0.5) + rng.uniform(-0.1, 0.1)
        x += math.cos(direction) * size * 0.17
        y += math.sin(direction) * size * 0.17
    thing = bpy.data.objects.new("gusarapo", curve)
    curve.materials.append(made)
    bpy.context.collection.objects.link(thing)
    return thing


def camera(location, target, lens=50, ortho=None):
    data = bpy.data.cameras.new("camara")
    if ortho:
        data.type = "ORTHO"
        data.ortho_scale = ortho
    else:
        data.lens = lens
    thing = bpy.data.objects.new("camara", data)
    thing.location = location
    from mathutils import Vector
    aim = Vector(target) - Vector(location)
    thing.rotation_euler = aim.to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(thing)
    bpy.context.scene.camera = thing
    return thing


def shadow_floor(height=0.0, size=30):
    floor = mesh("piso", [(-size, -size, height), (size, -size, height), (size, size, height), (-size, size, height)],
                 [(0, 1, 2, 3)], smooth=False)
    floor.is_shadow_catcher = True
    return floor


def render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
