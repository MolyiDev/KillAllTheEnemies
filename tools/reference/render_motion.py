"""Frames of a reference animation (a downloaded .blend, .fbx or .glb) from several sides, to study how a creature
moves before keying ours (Animations.md 46: the dragon, bat and demon wings the Gargoyle's flap was built from).
Runs inside Blender with its auto-run scripts off: a downloaded .blend can carry Python that runs on open.

    blender -b -Y --factory-startup <file.blend> --python tools/reference/render_motion.py -- <out folder> [action] [first last step] [views]
    blender -b -Y --factory-startup --python tools/reference/render_motion.py -- <out folder> [action] [first last step] [views] --import <file.fbx|.glb>

`--follow` keeps the camera on the creature's middle each frame (a clip that travels: a flight across the scene), and
`--size <px>` sets the frame's side (360).

Without an action it uses the armature's active one (and lists every action); views are any of back, front, side,
other, top (default all five), named as the creature's own axes are guessed from its bounds at the first frame: check
them on the first contact sheet. Writes <view>_<frame>.png (Workbench, 360 px) and <view>_sheet.png per view. The top
view is the one that shows a forward and back sweep (the bat's wings meeting in front of its chest).
"""
import sys

import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1 :]
imported = None
if "--import" in args:
    at = args.index("--import")
    imported = args[at + 1]
    args = args[:at] + args[at + 2 :]
follow = "--follow" in args
if follow:
    args.remove("--follow")
pixels = 360
if "--size" in args:
    at = args.index("--size")
    pixels = int(args[at + 1])
    args = args[:at] + args[at + 2 :]
VIEW_NAMES = ("back", "front", "side", "other", "top")
out, rest = args[0], args[1:]
action_name = rest.pop(0) if rest and not rest[0].lstrip("-").isdigit() and rest[0] not in VIEW_NAMES else None
numbers = []
while rest and rest[0].lstrip("-").isdigit() and len(numbers) < 3:
    numbers.append(int(rest.pop(0)))
wanted = [name for name in rest if name in VIEW_NAMES] or list(VIEW_NAMES)

if imported:
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    if imported.lower().endswith(".fbx"):
        bpy.ops.import_scene.fbx(filepath=imported)
    else:
        bpy.ops.import_scene.gltf(filepath=imported)

scene = bpy.context.scene
arms = [o for o in scene.objects if o.type == "ARMATURE"]
print("ACTIONS", [(a.name, tuple(a.frame_range)) for a in bpy.data.actions])
arm = arms[0] if arms else None
action = bpy.data.actions.get(action_name) if action_name else None
if arm and action:
    arm.animation_data_create().action = action
    try:
        if len(action.slots):
            arm.animation_data.action_slot = action.slots[0]
    except AttributeError:
        pass
    for track in arm.animation_data.nla_tracks:
        track.mute = True
if not action and arm and arm.animation_data and arm.animation_data.action:
    action = arm.animation_data.action
frames = action.frame_range if action else (scene.frame_start, scene.frame_end)
first, last, step = numbers if len(numbers) == 3 else (int(frames[0]), int(frames[1]), 2)
print("USING", action.name if action else None, first, last, step)

# Skinned meshes only (the bone-shape widgets a rig carries are hidden).
meshes = [o for o in scene.objects if o.type == "MESH" and any(m.type == "ARMATURE" for m in o.modifiers)]
meshes = meshes or [o for o in scene.objects if o.type == "MESH"]
for o in scene.objects:
    if o.type == "MESH" and o not in meshes:
        o.hide_render = True


def bounds():
    deps = bpy.context.evaluated_depsgraph_get()
    pts = []
    for m in meshes:
        ev = m.evaluated_get(deps)
        pts += [ev.matrix_world @ Vector(c) for c in ev.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return lo, hi


scene.frame_set(first)
lo, hi = bounds()
middle, size = (lo + hi) / 2, (hi - lo).length * 1.3
scene.render.engine = "BLENDER_WORKBENCH"
scene.render.image_settings.media_type = "IMAGE"
scene.render.image_settings.file_format = "PNG"
scene.display.shading.light = "STUDIO"
scene.render.resolution_x = scene.render.resolution_y = pixels
camera = bpy.data.objects.new("ReferenceCamera", bpy.data.cameras.new("ReferenceCamera"))
scene.collection.objects.link(camera)
scene.camera = camera
VIEWS = {
    "back": Vector((0, 1, 0.12)),
    "front": Vector((0, -1, 0.12)),
    "side": Vector((1, 0, 0.12)),
    "other": Vector((-1, 0, 0.12)),
    "top": Vector((0, 0.05, 1)),
}
for name in wanted:
    for frame in range(first, last + 1, step):
        scene.frame_set(frame)
        if follow:
            lo, hi = bounds()
            middle = (lo + hi) / 2
        camera.location = middle + VIEWS[name].normalized() * size
        camera.rotation_euler = (middle - camera.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = f"{out}/{name}_{frame:04d}.png"
        bpy.ops.render.render(write_still=True)

try:
    from PIL import Image, ImageDraw
    import glob

    for name in wanted:
        files = sorted(glob.glob(f"{out}/{name}_[0-9]*.png"))
        sheet = Image.new("RGB", (180 * min(len(files), 10), 180 * ((len(files) + 9) // 10)))
        for index, path in enumerate(files):
            image = Image.open(path).resize((180, 180))
            ImageDraw.Draw(image).text((4, 4), path.split("_")[-1][:-4], fill=(255, 80, 80))
            sheet.paste(image, ((index % 10) * 180, (index // 10) * 180))
        sheet.save(f"{out}/{name}_sheet.png")
except ImportError:
    print("no PIL in Blender's Python: make the sheets outside")
