"""A reference animation's bones as numbers, a frame a line, before any picture is judged (Animations.md 46, round 5):
where a limb's root stops and where its tip does are then two frame numbers, and a tip that trails its arm is a lag
you can count. Runs inside Blender with auto-run scripts off, as render_motion.py does.

    blender -b -Y --factory-startup <file.blend> --python tools/reference/measure_bones.py -- - <body bone> <first> <last> <bone> ...
    blender -b -Y --factory-startup --python tools/reference/measure_bones.py -- <file.fbx|.glb> <body bone> <first> <last> <bone> ...

Prints, each frame: the body bone's height, each named bone's elevation (degrees its own direction stands over level:
name a limb's bones root to tip), and where the last one's tip is from the body bone (x, y, z). List a file's bones
first with any Blender one-liner over `armature.data.bones`.
"""
import bpy, sys, math
from mathutils import Vector
args = sys.argv[sys.argv.index("--") + 1:]
path, body, first, last = args[0], args[1], int(args[2]), int(args[3])
chain = args[4:]
if path != "-":
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    if path.lower().endswith(".fbx"): bpy.ops.import_scene.fbx(filepath=path)
    else: bpy.ops.import_scene.gltf(filepath=path)
scene = bpy.context.scene
arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
pb = arm.pose.bones
print("COLS frame bodyZ | per bone: elevation(deg) of its direction, then tip's (x y z) from the body")
for f in range(first, last + 1):
    scene.frame_set(f)
    o = arm.matrix_world @ pb[body].head
    out = []
    for n in chain:
        b = pb[n]
        d = (arm.matrix_world @ b.tail) - (arm.matrix_world @ b.head)
        out.append(f"{math.degrees(math.asin(max(-1,min(1,d.normalized().z)))):6.1f}")
    t = (arm.matrix_world @ pb[chain[-1]].tail) - o
    print(f"ROW {f:4d} {o.z:8.3f} | {' '.join(out)} | {t.x:7.2f} {t.y:7.2f} {t.z:7.2f}")
