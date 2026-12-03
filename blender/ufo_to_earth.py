"""
UFO Gaming Studios — Blender test shot: the saucer flies to Earth.

Builds the whole scene from scratch (no external assets) and renders PNG frames.

    python3 blender/ufo_to_earth.py --out /tmp/frames                 # full shot
    python3 blender/ufo_to_earth.py --out /tmp/stills --frames 20,60  # look-dev stills
    python3 blender/ufo_to_earth.py --save blender/ufo_to_earth.blend --no-render

Needs the `bpy` Python package (pip install bpy) or run inside Blender:
    blender -b -P blender/ufo_to_earth.py -- --out /tmp/frames
"""
import argparse
import math
import os
import sys

import bpy
from mathutils import Vector

FPS = 24
LAST_FRAME = 96  # 4 seconds
GREEN = (0.36, 1.0, 0.18)


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    p = argparse.ArgumentParser()
    p.add_argument("--out", default="/tmp/ufo_frames")
    p.add_argument("--frames", default="", help="comma list or a-b range; default: whole shot")
    p.add_argument("--engine", default="CYCLES", choices=["CYCLES", "BLENDER_EEVEE"])
    p.add_argument("--samples", type=int, default=48)
    p.add_argument("--width", type=int, default=1280)
    p.add_argument("--height", type=int, default=720)
    p.add_argument("--save", default="", help="also save a .blend file here")
    p.add_argument("--no-render", action="store_true")
    return p.parse_args(argv)


# ---------- helpers ----------
def new_material(name):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    return mat, nt


def principled(nt, **inputs):
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    for key, value in inputs.items():
        bsdf.inputs[key].default_value = value
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return bsdf, out


def simple_material(name, color, metallic=0.0, roughness=0.5, emission=None, strength=0.0):
    mat, nt = new_material(name)
    inputs = {"Base Color": (*color, 1), "Metallic": metallic, "Roughness": roughness}
    if emission:
        inputs["Emission Color"] = (*emission, 1)
        inputs["Emission Strength"] = strength
    principled(nt, **inputs)
    return mat


def ramp(nt, stops):
    node = nt.nodes.new("ShaderNodeValToRGB")
    cr = node.color_ramp
    while len(cr.elements) < len(stops):
        cr.elements.new(0.5)
    for el, (pos, col) in zip(cr.elements, stops):
        el.position = pos
        el.color = (*col, 1) if len(col) == 3 else col
    return node


def smooth(obj):
    for poly in obj.data.polygons:
        poly.use_smooth = True


def add_sphere(name, radius, location=(0, 0, 0), segments=64, rings=32, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=radius, location=location, segments=segments, ring_count=rings)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    smooth(obj)
    return obj


def key(obj, frame, **props):
    for prop, value in props.items():
        setattr(obj, prop, value)
        obj.keyframe_insert(prop, frame=frame)


# ---------- scene ----------
def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.frame_start = 1
    scene.frame_end = LAST_FRAME
    scene.render.fps = FPS
    return scene


def build_world(scene):
    world = bpy.data.worlds.new("Space")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    coord = nt.nodes.new("ShaderNodeTexCoord")

    # Stars: tiny bright cores at the centre of Voronoi cells, with random brightness.
    vor = nt.nodes.new("ShaderNodeTexVoronoi")
    vor.inputs["Scale"].default_value = 220
    core = ramp(nt, [(0.0, (1, 1, 1)), (0.035, (0.35, 0.35, 0.4)), (0.06, (0, 0, 0))])
    bright = nt.nodes.new("ShaderNodeSeparateColor")
    pick = nt.nodes.new("ShaderNodeMath")
    pick.operation = "POWER"
    pick.inputs[1].default_value = 3.0
    stars = nt.nodes.new("ShaderNodeMixRGB")
    stars.blend_type = "MULTIPLY"
    stars.inputs["Fac"].default_value = 1.0

    # Faint violet nebula so space isn't flat black.
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 1.4
    noise.inputs["Detail"].default_value = 8
    neb = ramp(nt, [(0.45, (0, 0, 0)), (0.75, (0.02, 0.012, 0.05)), (1.0, (0.05, 0.02, 0.09))])
    add = nt.nodes.new("ShaderNodeMixRGB")
    add.blend_type = "ADD"
    add.inputs["Fac"].default_value = 1.0

    L = nt.links.new
    L(coord.outputs["Generated"], vor.inputs["Vector"])
    L(coord.outputs["Generated"], noise.inputs["Vector"])
    L(vor.outputs["Distance"], core.inputs["Fac"])
    L(vor.outputs["Color"], bright.inputs["Color"])
    L(bright.outputs[0], pick.inputs[0])
    L(core.outputs["Color"], stars.inputs["Color1"])
    L(pick.outputs[0], stars.inputs["Color2"])
    L(noise.outputs["Fac"], neb.inputs["Fac"])
    L(stars.outputs["Color"], add.inputs["Color1"])
    L(neb.outputs["Color"], add.inputs["Color2"])
    L(add.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 1.6
    L(bg.outputs["Background"], out.inputs["Surface"])


def build_earth(sun_dir):
    R = 10.0
    earth = add_sphere("Earth", R, segments=128, rings=64)

    # Surface: procedural oceans, coasts, land, mountains and ice caps.
    mat, nt = new_material("EarthSurface")
    bsdf, _ = principled(nt)
    coord = nt.nodes.new("ShaderNodeTexCoord")
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 0.17
    noise.inputs["Detail"].default_value = 14
    noise.inputs["Roughness"].default_value = 0.62
    land = ramp(nt, [
        (0.00, (0.005, 0.02, 0.09)),
        (0.50, (0.01, 0.07, 0.25)),
        (0.535, (0.03, 0.22, 0.42)),
        (0.545, (0.55, 0.47, 0.28)),
        (0.58, (0.10, 0.28, 0.07)),
        (0.68, (0.22, 0.20, 0.10)),
        (0.80, (0.45, 0.40, 0.34)),
    ])
    rough = ramp(nt, [(0.535, (0.18, 0.18, 0.18)), (0.55, (0.85, 0.85, 0.85))])
    # Ice caps from latitude.
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    absz = nt.nodes.new("ShaderNodeMath")
    absz.operation = "ABSOLUTE"
    caps = ramp(nt, [(0.80 * R, (0, 0, 0)), (0.90 * R, (1, 1, 1))])
    scale_z = nt.nodes.new("ShaderNodeMapRange")
    scale_z.inputs["From Max"].default_value = R
    capnoise = nt.nodes.new("ShaderNodeMath")
    capnoise.operation = "ADD"
    ice = nt.nodes.new("ShaderNodeMixRGB")
    ice.inputs["Color2"].default_value = (0.9, 0.95, 1.0, 1)
    L = nt.links.new
    L(coord.outputs["Object"], noise.inputs["Vector"])
    L(noise.outputs["Fac"], land.inputs["Fac"])
    L(noise.outputs["Fac"], rough.inputs["Fac"])
    L(coord.outputs["Object"], sep.inputs["Vector"])
    L(sep.outputs["Z"], absz.inputs[0])
    L(absz.outputs[0], scale_z.inputs["Value"])
    L(scale_z.outputs["Result"], capnoise.inputs[0])
    L(noise.outputs["Fac"], capnoise.inputs[1])
    icemask = ramp(nt, [(1.28, (0, 0, 0)), (1.36, (1, 1, 1))])
    L(capnoise.outputs[0], icemask.inputs["Fac"])
    L(icemask.outputs["Color"], ice.inputs["Fac"])
    L(land.outputs["Color"], ice.inputs["Color1"])
    L(ice.outputs["Color"], bsdf.inputs["Base Color"])
    L(rough.outputs["Color"], bsdf.inputs["Roughness"])
    earth.data.materials.append(mat)

    # Clouds: a slightly larger shell with noise-driven transparency.
    clouds = add_sphere("Clouds", R * 1.008, segments=128, rings=64)
    cmat, cnt = new_material("Clouds")
    cb, _ = principled(cnt, **{"Base Color": (1, 1, 1, 1), "Roughness": 0.9})
    ccoord = cnt.nodes.new("ShaderNodeTexCoord")
    cnoise = cnt.nodes.new("ShaderNodeTexNoise")
    cnoise.inputs["Scale"].default_value = 0.36
    cnoise.inputs["Detail"].default_value = 12
    cnoise.inputs["Roughness"].default_value = 0.68
    cnoise.inputs["Distortion"].default_value = 1.1
    cmask = ramp(cnt, [(0.50, (0, 0, 0)), (0.68, (1, 1, 1))])
    cnt.links.new(ccoord.outputs["Object"], cnoise.inputs["Vector"])
    cnt.links.new(cnoise.outputs["Fac"], cmask.inputs["Fac"])
    cnt.links.new(cmask.outputs["Color"], cb.inputs["Alpha"])
    for attr, value in (("blend_method", "BLEND"), ("surface_render_method", "DITHERED")):
        try:
            setattr(cmat, attr, value)
        except Exception:
            pass
    clouds.data.materials.append(cmat)

    # Atmosphere: a blue rim that only glows on the sunlit side.
    atmo = add_sphere("Atmosphere", R * 1.03, segments=128, rings=64)
    amat, ant = new_material("Atmosphere")
    aout = ant.nodes.new("ShaderNodeOutputMaterial")
    mix = ant.nodes.new("ShaderNodeMixShader")
    clear = ant.nodes.new("ShaderNodeBsdfTransparent")
    glow = ant.nodes.new("ShaderNodeEmission")
    glow.inputs["Color"].default_value = (0.22, 0.5, 1.0, 1)
    glow.inputs["Strength"].default_value = 2.2
    lw = ant.nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.22
    rim = ant.nodes.new("ShaderNodeMath")
    rim.operation = "POWER"
    rim.inputs[1].default_value = 2.2
    geo = ant.nodes.new("ShaderNodeNewGeometry")
    dot = ant.nodes.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    dot.inputs[1].default_value = sun_dir
    lit = ant.nodes.new("ShaderNodeMapRange")
    lit.inputs["From Min"].default_value = -0.25
    lit.inputs["From Max"].default_value = 0.45
    fac = ant.nodes.new("ShaderNodeMath")
    fac.operation = "MULTIPLY"
    A = ant.links.new
    A(lw.outputs["Facing"], rim.inputs[0])
    A(geo.outputs["Normal"], dot.inputs[0])
    A(dot.outputs["Value"], lit.inputs["Value"])
    A(rim.outputs[0], fac.inputs[0])
    A(lit.outputs["Result"], fac.inputs[1])
    A(fac.outputs[0], mix.inputs["Fac"])
    A(clear.outputs["BSDF"], mix.inputs[1])
    A(glow.outputs["Emission"], mix.inputs[2])
    A(mix.outputs["Shader"], aout.inputs["Surface"])
    for attr, value in (("blend_method", "BLEND"), ("surface_render_method", "BLENDED")):
        try:
            setattr(amat, attr, value)
        except Exception:
            pass
    atmo.data.materials.append(amat)
    atmo.visible_shadow = False
    clouds.visible_shadow = False

    # Slow rotation; clouds drift a little faster.
    for obj, turn in ((earth, 4), (clouds, 6)):
        obj.parent = None
        key(obj, 1, rotation_euler=(0.41, 0, 0))
        key(obj, LAST_FRAME, rotation_euler=(0.41, 0, math.radians(turn)))
    return earth


def build_ufo():
    root = bpy.data.objects.new("UFO", None)
    bpy.context.collection.objects.link(root)

    hull_mat = simple_material("Hull", (0.12, 0.14, 0.17), metallic=1.0, roughness=0.32)
    deck_mat = simple_material("Deck", (0.32, 0.36, 0.42), metallic=1.0, roughness=0.25)
    dark_mat = simple_material("Dark", (0.02, 0.025, 0.03), metallic=0.8, roughness=0.5)
    neon_mat = simple_material("Neon", GREEN, emission=GREEN, strength=14.0)
    core_mat = simple_material("Core", GREEN, emission=(0.6, 1.0, 0.4), strength=22.0)
    alien_mat = simple_material("Alien", (0.12, 0.5, 0.1), roughness=0.5, emission=(0.1, 0.6, 0.08), strength=0.6)
    eye_mat = simple_material("Eye", (0, 0, 0), roughness=0.1)

    glass, gnt = new_material("Dome")
    principled(gnt, **{
        "Base Color": (0.55, 1.0, 0.5, 1), "Roughness": 0.03, "Transmission Weight": 1.0,
        "IOR": 1.08, "Emission Color": (*GREEN, 1), "Emission Strength": 0.12,
    })

    def part(obj, mat):
        obj.data.materials.append(mat)
        obj.parent = root
        return obj

    # Saucer body: a flattened sphere, a raised deck and a dark underside dish.
    part(add_sphere("Hull", 1.7, scale=(1, 1, 0.19)), hull_mat)
    part(add_sphere("Deck", 1.22, location=(0, 0, 0.12), scale=(1, 1, 0.22)), deck_mat)
    part(add_sphere("Belly", 0.95, location=(0, 0, -0.16), scale=(1, 1, 0.22)), dark_mat)

    bpy.ops.mesh.primitive_torus_add(major_radius=1.66, minor_radius=0.05, major_segments=96, minor_segments=12)
    rim = bpy.context.object
    rim.name = "Rim"
    smooth(rim)
    part(rim, deck_mat)

    bpy.ops.mesh.primitive_torus_add(major_radius=0.66, minor_radius=0.07, location=(0, 0, 0.36), major_segments=64, minor_segments=12)
    collar = bpy.context.object
    collar.name = "Collar"
    smooth(collar)
    part(collar, hull_mat)

    # Glass dome with the pilot inside.
    part(add_sphere("Dome", 0.64, location=(0, 0, 0.34), scale=(1, 1, 0.95)), glass)
    part(add_sphere("Head", 0.2, location=(0, 0, 0.62), scale=(0.85, 0.8, 1.15), segments=24, rings=12), alien_mat)
    for sx in (-1, 1):
        eye = add_sphere("Eye", 0.07, location=(sx * 0.08, -0.14, 0.64), scale=(1, 0.5, 0.62), segments=16, rings=8)
        eye.rotation_euler = (0, sx * 0.5, 0)
        part(eye, eye_mat)

    # Spinning ring of neon panels around the rim.
    lights = bpy.data.objects.new("LightRing", None)
    bpy.context.collection.objects.link(lights)
    lights.parent = root
    count = 12
    for i in range(count):
        ang = 2 * math.pi * i / count
        bpy.ops.mesh.primitive_cube_add(size=1, location=(math.cos(ang) * 1.38, math.sin(ang) * 1.38, -0.105))
        panel = bpy.context.object
        panel.name = "Panel"
        panel.scale = (0.34, 0.11, 0.04)
        panel.rotation_euler = (0.0, 0.0, ang + math.pi / 2)
        panel.data.materials.append(neon_mat)
        panel.parent = lights
        # Matching bulb on the top face so the ring reads from above too.
        bulb = add_sphere("Bulb", 0.075, location=(math.cos(ang) * 1.40, math.sin(ang) * 1.40, 0.185),
                          scale=(1, 1, 0.6), segments=16, rings=8)
        bulb.data.materials.append(neon_mat)
        bulb.parent = lights
    key(lights, 1, rotation_euler=(0, 0, 0))
    key(lights, LAST_FRAME, rotation_euler=(0, 0, math.radians(300)))

    # Glowing tractor emitter underneath, plus a real light so it spills onto the hull.
    bpy.ops.mesh.primitive_cylinder_add(radius=0.55, depth=0.05, location=(0, 0, -0.335), vertices=48)
    core = bpy.context.object
    core.name = "Emitter"
    part(core, core_mat)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.62, minor_radius=0.04, location=(0, 0, -0.33), major_segments=48, minor_segments=8)
    ring = bpy.context.object
    smooth(ring)
    part(ring, dark_mat)

    lamp_data = bpy.data.lights.new("UFOGlow", "POINT")
    lamp_data.color = GREEN
    lamp_data.energy = 900
    lamp_data.shadow_soft_size = 0.5
    lamp = bpy.data.objects.new("UFOGlow", lamp_data)
    lamp.location = (0, 0, -0.9)
    bpy.context.collection.objects.link(lamp)
    lamp.parent = root
    # The glow should light the saucer only, not show up as a highlight on the planet.
    try:
        lit = bpy.data.collections.new("UFOLit")
        for child in root.children_recursive:
            if child.type == "MESH":
                lit.objects.link(child)
        lamp.light_linking.receiver_collection = lit
    except Exception:
        pass
    return root


def animate_ufo(ufo):
    # From behind the camera, past the lens, then away towards the planet.
    path = [
        (1, (-3.2, -45.5, 3.4), (0.10, -0.55, 0.3)),
        (16, (-2.6, -37.2, 2.3), (0.25, -0.50, 0.1)),
        (44, (-4.6, -27.0, 3.3), (0.42, -0.22, -0.2)),
        (LAST_FRAME, (-3.6, -12.4, 2.6), (0.55, 0.06, -0.5)),
    ]
    for frame, loc, rot in path:
        key(ufo, frame, location=loc, rotation_euler=rot)
    key(ufo, 1, scale=(1, 1, 1))
    key(ufo, LAST_FRAME, scale=(0.75, 0.75, 0.75))


def build_camera(scene):
    cam_data = bpy.data.cameras.new("Camera")
    cam_data.lens = 32
    cam_data.clip_end = 500
    cam = bpy.data.objects.new("Camera", cam_data)
    bpy.context.collection.objects.link(cam)
    scene.camera = cam

    target = bpy.data.objects.new("CameraTarget", None)
    bpy.context.collection.objects.link(target)
    track = cam.constraints.new("TRACK_TO")
    track.target = target
    track.track_axis = "TRACK_NEGATIVE_Z"
    track.up_axis = "UP_Y"

    # Slow push-in while the aim drifts from open space to the planet.
    key(cam, 1, location=(0.0, -41.0, 2.0))
    key(cam, LAST_FRAME, location=(-0.8, -38.5, 2.4))
    key(target, 1, location=(-7.5, 0.0, 4.5))
    key(target, LAST_FRAME, location=(-5.5, 0.0, 3.4))
    return cam


def build_lights(sun_dir):
    sun_data = bpy.data.lights.new("Sun", "SUN")
    sun_data.energy = 5.5
    sun_data.angle = math.radians(1.0)
    sun = bpy.data.objects.new("Sun", sun_data)
    bpy.context.collection.objects.link(sun)
    # A sun lamp shines along its local -Z; point that away from sun_dir.
    sun.rotation_euler = Vector(sun_dir).to_track_quat("Z", "Y").to_euler()

    # Cool fill from the camera side so the saucer's shadow side still reads.
    fill_data = bpy.data.lights.new("Fill", "SUN")
    fill_data.energy = 0.5
    fill_data.color = (0.5, 0.6, 1.0)
    fill = bpy.data.objects.new("Fill", fill_data)
    bpy.context.collection.objects.link(fill)
    fill.rotation_euler = Vector((0.4, -1.0, 0.2)).to_track_quat("Z", "Y").to_euler()


def setup_render(scene, args):
    r = scene.render
    r.engine = args.engine
    r.resolution_x = args.width
    r.resolution_y = args.height
    r.resolution_percentage = 100
    r.image_settings.file_format = "PNG"
    r.use_motion_blur = True
    r.motion_blur_shutter = 0.4
    try:
        scene.view_settings.view_transform = "AgX"
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass
    if args.engine == "CYCLES":
        c = scene.cycles
        c.device = "CPU"
        c.samples = args.samples
        c.use_denoising = True
        c.use_adaptive_sampling = True
        c.adaptive_threshold = 0.03
        c.max_bounces = 6
        c.transparent_max_bounces = 8
        r.threads_mode = "AUTO"
    else:
        try:
            scene.eevee.taa_render_samples = args.samples
        except Exception:
            pass


def frame_list(spec):
    if not spec:
        return list(range(1, LAST_FRAME + 1))
    if "-" in spec:
        a, b = spec.split("-")
        return list(range(int(a), int(b) + 1))
    return [int(x) for x in spec.split(",")]


def main():
    args = parse_args()
    scene = reset_scene()
    sun_dir = Vector((-0.75, -0.55, 0.38)).normalized()  # direction *towards* the sun

    build_world(scene)
    build_earth(sun_dir)
    ufo = build_ufo()
    animate_ufo(ufo)
    build_camera(scene)
    build_lights(sun_dir)
    setup_render(scene, args)

    if args.save:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(args.save))
    if args.no_render:
        return

    os.makedirs(args.out, exist_ok=True)
    for f in frame_list(args.frames):
        scene.frame_set(f)
        scene.render.filepath = os.path.join(args.out, "f%04d.png" % f)
        bpy.ops.render.render(write_still=True)
        print("rendered frame", f, flush=True)


if __name__ == "__main__":
    main()
