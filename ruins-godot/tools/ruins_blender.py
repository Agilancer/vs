"""The castle ruins, outlying ruins, trees, rocks and the enemy shrine for the Bellmourn ARPG demo, built in Blender
(run through Blender MCP, or: blender -b --factory-startup --python ruins_blender.py). Writes assets/ruins/ruins.glb.
Materials are only names (Stone_Ashlar, Stone_Rubble, Flagstone, Stone_Dark, Rock, Bark, Leaves, PineNeedles): Godot
gives each its stone or foliage shader (scripts/world.gd material_for)."""
import bpy, bmesh, math, random, os
from mathutils import Vector, Matrix, Euler, noise

OUT = os.environ.get("RUINS_OUT", r"C:/Godot/CLAUDE GODOT/BellmournARPG/assets/ruins/ruins.glb")
if bpy.app.background:
    SCN = bpy.context.scene
    SCN.name = "BM_Ruins"
else:
    SCN = bpy.data.scenes.get("BM_Ruins") or bpy.data.scenes.new("BM_Ruins")
    bpy.context.window.scene = SCN   # booleans need the scene evaluated, so show it
for ob in [o for o in SCN.objects if o.name.startswith("cutter")]:
    me = ob.data; bpy.data.objects.remove(ob); bpy.data.meshes.remove(me)


def coll(name):
    c = bpy.data.collections.get("RUIN_" + name)
    if c is None:
        c = bpy.data.collections.new("RUIN_" + name)
        SCN.collection.children.link(c)
    for ob in list(c.objects):
        me = ob.data; bpy.data.objects.remove(ob)
        if me and me.users == 0: bpy.data.meshes.remove(me)
    return c


def mat(name, rgb):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Roughness"].default_value = 0.92
    return m


M_ASHLAR = mat("Stone_Ashlar", (0.42, 0.40, 0.36)); M_RUBBLE = mat("Stone_Rubble", (0.38, 0.36, 0.33))
M_FLAG = mat("Flagstone", (0.45, 0.44, 0.41)); M_DARK = mat("Stone_Dark", (0.2, 0.2, 0.22))
M_BARK = mat("Bark", (0.22, 0.15, 0.09)); M_LEAF = mat("Leaves", (0.18, 0.36, 0.12))
M_PINE = mat("PineNeedles", (0.1, 0.25, 0.12)); M_ROCK = mat("Rock", (0.4, 0.39, 0.37))


def new_obj(name, bm, material, collection, loc=(0, 0, 0), rot_z=0.0):
    me = bpy.data.meshes.new(name)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update(); bm.to_mesh(me); bm.free()
    me.materials.append(material)
    for p in me.polygons: p.use_smooth = False
    ob = bpy.data.objects.new(name, me)
    ob.location = loc; ob.rotation_euler = (0, 0, rot_z)
    collection.objects.link(ob)
    return ob


def prism(bm, outline, y0, y1):
    front = [bm.verts.new((x, y0, z)) for x, z in outline]
    back = [bm.verts.new((x, y1, z)) for x, z in outline]
    n = len(outline)
    bm.faces.new(list(reversed(front))); bm.faces.new(back)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((front[i], front[j], back[j], back[i]))


def stepped_profile(length, h, rng, broken=0.5, course=0.45, min_w=0.6, max_w=1.4, notch=0.0):
    """the top of a ruined wall: columns of blocks, heights in whole courses, falling away where broken"""
    pts = [(0.0, 0.0)]; x = 0.0
    while x < length - 1e-4:
        w = min(rng.uniform(min_w, max_w), length - x)
        if length - x - w < min_w * 0.5: w = length - x
        top = h * (1 - broken * rng.random() ** 1.6)
        if notch and rng.random() < notch: top *= rng.uniform(0.25, 0.55)
        top = max(course, round(top / course) * course)
        pts.append((x, top)); pts.append((x + w, top)); x += w
    pts.append((length, 0.0))
    out = [pts[0]]
    for p in pts[1:]:
        if abs(p[0] - out[-1][0]) < 1e-6 and abs(p[1] - out[-1][1]) < 1e-6: continue
        out.append(p)
    return out


def wall(name, a, b, h, thick, rng, collection, broken=0.45, notch=0.15, merlons=False, material=None):
    a = Vector(a); b = Vector(b); d = b - a; L = d.length
    bm = bmesh.new()
    prof = stepped_profile(L, h, rng, broken=broken, notch=notch)
    prism(bm, prof, -thick / 2, thick / 2)
    if merlons:
        x = 0.4
        while x < L - 0.8:
            tops = [z for px, z in prof if px <= x + 0.01]
            top = tops[-1] if tops else h
            if top >= h * 0.92 and rng.random() < 0.8:
                bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((x + 0.45, 0, top + 0.5)) @ Matrix.Diagonal((0.9, thick, 1.0, 1)))
            x += 1.8
    return new_obj(name, bm, material or M_ASHLAR, collection, loc=(a.x, a.y, 0), rot_z=math.atan2(d.y, d.x)), prof


def tower(name, center, r, h, thick, rng, collection, broken=0.5, segs=20, merlons=False, door_dir=None):
    bm = bmesh.new(); tops = []
    for i in range(segs):
        t = h * (1 - broken * rng.random() ** 1.4)
        tops.append(max(0.9, round(t / 0.45) * 0.45))
    tops = [max(0.9, (tops[i - 1] + 2 * tops[i] + tops[(i + 1) % segs]) / 4) for i in range(segs)]
    for i in range(segs):
        a0 = 2 * math.pi * i / segs; a1 = 2 * math.pi * (i + 1) / segs
        if door_dir is not None:
            da = math.atan2(math.sin((a0 + a1) / 2 - door_dir), math.cos((a0 + a1) / 2 - door_dir))
            if abs(da) < math.pi / segs * 1.01: continue
        top = tops[i]; ro, ri = r, r - thick
        pts = [(ro * math.cos(a0), ro * math.sin(a0)), (ro * math.cos(a1), ro * math.sin(a1)), (ri * math.cos(a1), ri * math.sin(a1)), (ri * math.cos(a0), ri * math.sin(a0))]
        bot = [bm.verts.new((x, y, 0)) for x, y in pts]; topv = [bm.verts.new((x, y, top)) for x, y in pts]
        bm.faces.new(list(reversed(bot))); bm.faces.new(topv)
        for k in range(4):
            l = (k + 1) % 4; bm.faces.new((bot[k], bot[l], topv[l], topv[k]))
        if merlons and i % 2 == 0 and top >= h * 0.9:
            am = (a0 + a1) / 2; rm = r - thick / 2
            bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((rm * math.cos(am), rm * math.sin(am), top + 0.55)) @ Matrix.Rotation(am, 4, 'Z') @ Matrix.Diagonal((thick, 1.1, 1.1, 1)))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.001)
    return new_obj(name, bm, M_ASHLAR, collection, loc=center)


def block(bm, center, size, rot):
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation(center) @ rot.to_matrix().to_4x4() @ Matrix.Diagonal((*size, 1)))


def rubble(name, center, radius, count, rng, collection, scale=1.0, material=None):
    bm = bmesh.new()
    for _ in range(count):
        ang = rng.uniform(0, 2 * math.pi); d = radius * math.sqrt(rng.random()); s = scale * rng.uniform(0.35, 0.9)
        size = (s * rng.uniform(0.9, 1.6), s * rng.uniform(0.6, 1.0), s * rng.uniform(0.45, 0.75))
        z = size[2] * 0.3 + max(0, (1 - d / radius)) * scale * 0.6 * rng.random()
        block(bm, (math.cos(ang) * d, math.sin(ang) * d, z), size, Euler((rng.uniform(-0.4, 0.4), rng.uniform(-0.4, 0.4), rng.uniform(0, 3.14))))
    return new_obj(name, bm, material or M_RUBBLE, collection, loc=center)


def cut(ob, cutters):
    """boolean difference with throwaway cutters, baked into the object's own mesh"""
    for c in cutters:
        mod = ob.modifiers.new("cut", 'BOOLEAN'); mod.operation = 'DIFFERENCE'; mod.object = c; mod.solver = 'EXACT'; mod.use_self = True
    dg = bpy.context.evaluated_depsgraph_get(); dg.update()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    old = ob.data; ob.modifiers.clear(); ob.data = me; bpy.data.meshes.remove(old)
    mats = list(me.materials)
    if any(m is None for m in mats):
        keep = [m for m in mats if m is not None]
        remap = [keep.index(m) if m is not None else 0 for m in mats]
        for p in me.polygons: p.material_index = remap[p.material_index]
        me.materials.clear()
        for m in keep: me.materials.append(m)
    for c in cutters:
        cm = c.data; bpy.data.objects.remove(c); bpy.data.meshes.remove(cm)


def cutter_box(center, size, rot_z=0.0, arch=True):
    """a door or window: a box with a round top"""
    bm = bmesh.new(); w, d, h = size
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, 0, (h - w / 2) / 2)) @ Matrix.Diagonal((w, d, h - w / 2, 1)))
    if arch:
        bmesh.ops.create_cone(bm, cap_ends=True, segments=16, radius1=w / 2, radius2=w / 2, depth=d, matrix=Matrix.Translation((0, 0, h - w / 2)) @ Matrix.Rotation(math.pi / 2, 4, 'X'))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("cutter"); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new("cutter", me); ob.location = center; ob.rotation_euler = (0, 0, rot_z)
    SCN.collection.objects.link(ob); ob.hide_render = True
    return ob


def join(name, objs, coll_):
    bm = bmesh.new(); mats = []
    for o in objs:
        me = o.data.copy(); me.transform(o.matrix_world)
        for m in me.materials:
            if m.name not in mats: mats.append(m.name)
        remap = [mats.index(m.name) for m in me.materials]
        for p in me.polygons: p.material_index = remap[p.material_index]
        bm.from_mesh(me); bpy.data.meshes.remove(me)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for m in mats: me.materials.append(bpy.data.materials[m])
    for o in objs:
        om = o.data; bpy.data.objects.remove(o)
        if om.users == 0: bpy.data.meshes.remove(om)
    ob = bpy.data.objects.new(name, me); coll_.objects.link(ob); return ob


# ---------------------------------------------------------------- the castle: 48 m square, gate to the south (-Y)
C = coll("Castle")
rng = random.Random(7)
H = 24.0; T = 2.2; TR = 4.2


def run(name, a, b, h, broken, notch, merlons=True, gaps=()):
    a = Vector(a); b = Vector(b); d = (b - a); L = d.length; u = d / L
    cuts = [0.0]
    for s_, e_ in gaps: cuts += [s_, e_]
    cuts.append(L)
    for i in range(0, len(cuts), 2):
        s_, e_ = cuts[i], cuts[i + 1]
        if e_ - s_ < 0.8: continue
        wall(f"{name}_{i // 2}", a + u * s_, a + u * e_, h, T, rng, C, broken=broken, notch=notch, merlons=merlons)


inset = TR - 1.0
run("Wall_S", (-H + inset, -H), (-7.5, -H), 7.5, 0.35, 0.1)
run("Wall_S2", (7.5, -H), (H - inset, -H), 7.0, 0.55, 0.25)
run("Wall_E", (H, -H + inset), (H, H - inset), 7.5, 0.45, 0.2, gaps=((17.0, 25.0),))
run("Wall_N", (H - inset, H), (-H + inset, H), 8.5, 0.25, 0.08)
run("Wall_W", (-H, H - inset), (-H, -H + inset), 5.0, 0.75, 0.35, merlons=False, gaps=((12.0, 18.0),))
tower("Tower_NE", (H, H, 0), TR, 15.0, 1.3, rng, C, broken=0.08, merlons=True, door_dir=math.radians(225))
tower("Tower_NW", (-H, H, 0), TR, 6.0, 1.3, rng, C, broken=0.85, door_dir=math.radians(315))
tower("Tower_SE", (H, -H, 0), TR, 12.0, 1.3, rng, C, broken=0.6, door_dir=math.radians(135))
tower("Tower_SW", (-H, -H, 0), TR, 13.0, 1.3, rng, C, broken=0.3, merlons=True, door_dir=math.radians(45))


def square_tower(name, cx, cy, w, h, broken, merlons):
    for k, (a, b) in enumerate((((cx - w / 2, cy - w / 2 + T / 2), (cx + w / 2, cy - w / 2 + T / 2)), ((cx + w / 2 - T / 2, cy - w / 2), (cx + w / 2 - T / 2, cy + w / 2)),
                                 ((cx + w / 2, cy + w / 2 - T / 2), (cx - w / 2, cy + w / 2 - T / 2)), ((cx - w / 2 + T / 2, cy + w / 2), (cx - w / 2 + T / 2, cy - w / 2)))):
        wall(f"{name}_{k}", a, b, h, T, rng, C, broken=broken, notch=0.05, merlons=merlons)


square_tower("Gate_W", -6.0, -H, 4.6, 11.0, 0.15, True)
square_tower("Gate_E", 6.0, -H, 4.6, 10.0, 0.45, True)
arch, _ = wall("Gate_Arch", (-3.8, -H), (3.8, -H), 9.0, T + 0.4, rng, C, broken=0.15, notch=0.0, merlons=True)
cut(arch, [cutter_box((0, -H, -0.1), (5.2, 6.0, 6.4))])

rng = random.Random(21)
KX0, KX1, KY0, KY1 = -9.0, 9.0, 7.0, 20.0
KT = 1.6
objs = {}
for name, a, b, h, br in [("Keep_S", (KX0, KY0 + KT / 2), (KX1, KY0 + KT / 2), 11.0, 0.35), ("Keep_E", (KX1 - KT / 2, KY0), (KX1 - KT / 2, KY1), 13.0, 0.2),
                          ("Keep_N", (KX1, KY1 - KT / 2), (KX0, KY1 - KT / 2), 13.5, 0.15), ("Keep_W", (KX0 + KT / 2, KY1), (KX0 + KT / 2, KY0), 9.0, 0.7)]:
    objs[name], _ = wall(name, a, b, h, KT, rng, C, broken=br, notch=0.12, merlons=(br < 0.3), material=M_DARK)
cut(objs["Keep_S"], [cutter_box((0, KY0 + KT / 2, -0.1), (3.0, 3.0, 4.6)), cutter_box((-5.5, KY0 + KT / 2, 5.5), (1.3, 3.0, 2.6)), cutter_box((5.5, KY0 + KT / 2, 5.5), (1.3, 3.0, 2.6))])
cut(objs["Keep_E"], [cutter_box((KX1 - KT / 2, 11.0, 6.0), (1.3, 3.0, 2.6), rot_z=math.pi / 2), cutter_box((KX1 - KT / 2, 16.0, 6.0), (1.3, 3.0, 2.6), rot_z=math.pi / 2)])
cut(objs["Keep_N"], [cutter_box((-4.0, KY1 - KT / 2, 7.0), (1.3, 3.0, 2.8)), cutter_box((4.0, KY1 - KT / 2, 7.0), (1.3, 3.0, 2.8))])
bm = bmesh.new()
bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation(((KX0 + KX1) / 2, (KY0 + KY1) / 2, 0.3)) @ Matrix.Diagonal((KX1 - KX0 - 0.2, KY1 - KY0 - 0.2, 0.6, 1)))
for i in range(2):
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, KY0 - 0.35 - i * 0.7, 0.1 + 0.1 * (1 - i))) @ Matrix.Diagonal((4.4, 0.7, 0.2 + 0.2 * (1 - i), 1)))
new_obj("Keep_Floor", bm, M_FLAG, C)
bm = bmesh.new()
bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, -8.0, 0.04)) @ Matrix.Diagonal((7.0, 30.0, 0.08, 1)))
bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, 0.0, 0.04)) @ Matrix.Diagonal((20.0, 9.0, 0.08, 1)))
new_obj("Court_Paving", bm, M_FLAG, C)
bm = bmesh.new()
for side in (-1, 1):
    for i in range(6):
        x = side * 8.5; y = -16.0 + i * 4.2
        h = 5.5 if rng.random() < 0.35 else rng.uniform(1.0, 4.0)
        bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((x, y, 0.25)) @ Matrix.Diagonal((1.3, 1.3, 0.5, 1)))
        bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=0.45, radius2=0.42, depth=h, matrix=Matrix.Translation((x, y, 0.5 + h / 2)))
        if h > 5: bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((x, y, 0.5 + h + 0.2)) @ Matrix.Diagonal((1.2, 1.2, 0.4, 1)))
        elif rng.random() < 0.7:
            a = rng.uniform(0, math.pi * 2); L = 5.5 - h
            m = Matrix.Translation((x + math.cos(a) * L / 2 * 0.9 + side * 0.6, y + math.sin(a) * L / 2 * 0.9, 0.42)) @ Matrix.Rotation(a, 4, 'Z') @ Matrix.Rotation(math.pi / 2, 4, 'Y')
            bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=0.42, radius2=0.42, depth=L * 0.9, matrix=m)
new_obj("Colonnade", bm, M_ASHLAR, C)
bm = bmesh.new()
bmesh.ops.create_cone(bm, cap_ends=True, segments=20, radius1=1.6, radius2=1.6, depth=1.0, matrix=Matrix.Translation((14.0, -6.0, 0.5)))
ob = new_obj("Well", bm, M_RUBBLE, C)
cut(ob, [cutter_box((14.0, -6.0, 0.2), (2.2, 2.2, 3.0), arch=False)])
rng = random.Random(33)
for name, c, r, n, s_ in [("Rubble_Breach_E", (H + 1.0, -H + 4.2 + 21.0, 0), 5.0, 70, 1.1), ("Rubble_W", (-H + 1.5, 0.0, 0), 5.5, 80, 1.0),
                          ("Rubble_NW", (-H + 4.0, H - 4.0, 0), 4.0, 50, 1.0), ("Rubble_Keep", (KX0 + 2.5, KY0 + 3.0, 0.6), 3.5, 40, 0.9),
                          ("Rubble_SE", (H - 4.5, -H + 4.5, 0), 3.5, 40, 0.9), ("Rubble_Gate", (-9.5, -H + 2.5, 0), 2.5, 22, 0.8),
                          ("Rubble_Court", (-14.0, -10.0, 0), 2.2, 18, 0.7), ("Rubble_Out_S", (12.0, -H - 4.0, 0), 3.5, 30, 0.9)]:
    rubble(name, c, r, n, rng, C, scale=s_)

# ---------------------------------------------------------------- the outlying ruins (each at the origin; Godot places them)
P = coll("Props")
rng = random.Random(5)
parts = []
ob, _ = wall("Chapel_WallL", (-4.5, -7), (-4.5, 7), 6.5, 1.2, rng, P, broken=0.55, notch=0.25); parts.append(ob)
cut(ob, [cutter_box((-4.5, -2.5, 2.2), (1.4, 3, 3.0), rot_z=math.pi / 2), cutter_box((-4.5, 2.5, 2.2), (1.4, 3, 3.0), rot_z=math.pi / 2)])
ob, _ = wall("Chapel_WallR", (4.5, 7), (4.5, -7), 6.0, 1.2, rng, P, broken=0.75, notch=0.35); parts.append(ob)
ob, _ = wall("Chapel_End", (-5.1, 7), (5.1, 7), 10.0, 1.4, rng, P, broken=0.25, notch=0.05); parts.append(ob)
cut(ob, [cutter_box((0, 7, 2.5), (3.2, 3, 6.0))])
ob, _ = wall("Chapel_Arch", (-3.2, -7), (3.2, -7), 7.5, 1.3, rng, P, broken=0.2, notch=0.0); parts.append(ob)
cut(ob, [cutter_box((0, -7, -0.1), (4.0, 3, 5.6))])
bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, 0, 0.05)) @ Matrix.Diagonal((8.4, 14, 0.1, 1)))
parts.append(new_obj("Chapel_Floor", bm, M_FLAG, P))
parts.append(rubble("Chapel_Rubble", (3.0, -1.0, 0), 3.0, 30, rng, P, scale=0.8))
join("Ruin_Chapel", parts, P)
join("Ruin_Watchtower", [tower("WT_Shell", (0, 0, 0), 3.2, 11.0, 1.1, rng, P, broken=0.7, segs=16, door_dir=math.radians(270)), rubble("WT_Rubble", (4.5, 1.0, 0), 4.0, 45, rng, P, scale=0.9)], P)
parts = []
ob, _ = wall("OW_A", (-12, 0), (-2.2, 0), 4.5, 1.6, rng, P, broken=0.6, notch=0.3); parts.append(ob)
ob, _ = wall("OW_B", (2.2, 0), (13, 0), 4.0, 1.6, rng, P, broken=0.7, notch=0.4); parts.append(ob)
ob, _ = wall("OW_Gate", (-2.4, 0), (2.4, 0), 6.2, 2.0, rng, P, broken=0.1, notch=0.0); parts.append(ob)
cut(ob, [cutter_box((0, 0, -0.1), (3.2, 3.0, 4.8))])
parts.append(rubble("OW_Rubble", (6, 2.5, 0), 3.0, 30, rng, P, scale=0.8))
join("Ruin_WallGate", parts, P)
bm = bmesh.new()
for i in range(11):
    a = 2 * math.pi * i / 11 + rng.uniform(-0.08, 0.08); r = 7.0
    if rng.random() < 0.25:
        m = Matrix.Translation((math.cos(a) * (r + 1.2), math.sin(a) * (r + 1.2), 0.45)) @ Matrix.Rotation(a + rng.uniform(-0.6, 0.6), 4, 'Z') @ Matrix.Diagonal((3.4, 1.2, 0.9, 1))
    else:
        h = rng.uniform(2.6, 4.2)
        m = Matrix.Translation((math.cos(a) * r, math.sin(a) * r, h / 2 - 0.3)) @ Matrix.Rotation(a, 4, 'Z') @ Euler((rng.uniform(-0.08, 0.08), rng.uniform(-0.1, 0.1), 0)).to_matrix().to_4x4() @ Matrix.Diagonal((0.8, 1.4, h, 1))
    bmesh.ops.create_cube(bm, size=1.0, matrix=m)
bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, 0, 0.45)) @ Matrix.Diagonal((2.6, 1.4, 0.9, 1)))
new_obj("Ruin_StoneCircle", bm, M_ROCK, P)
bm = bmesh.new()
bmesh.ops.create_cone(bm, cap_ends=True, segments=10, radius1=3.4, radius2=3.2, depth=0.4, matrix=Matrix.Translation((0, 0, 0.2)))
bmesh.ops.create_cone(bm, cap_ends=True, segments=10, radius1=2.4, radius2=2.3, depth=0.3, matrix=Matrix.Translation((0, 0, 0.55)))
bmesh.ops.create_cone(bm, cap_ends=True, segments=4, radius1=0.75, radius2=0.45, depth=4.2, matrix=Matrix.Translation((0, 0, 2.8)) @ Matrix.Rotation(math.pi / 4, 4, 'Z'))
bmesh.ops.create_cone(bm, cap_ends=True, segments=4, radius1=0.45, radius2=0.0, depth=0.8, matrix=Matrix.Translation((0.35, 0.2, 5.15)) @ Euler((0.25, -0.2, math.pi / 4)).to_matrix().to_4x4())
for i in range(4):
    a = math.pi / 4 + i * math.pi / 2
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((math.cos(a) * 2.9, math.sin(a) * 2.9, 0.9)) @ Matrix.Rotation(a, 4, 'Z') @ Matrix.Diagonal((0.5, 0.5, 1.4 - 0.3 * i, 1)))
new_obj("Spawn_Shrine", bm, M_DARK, P)

# ---------------------------------------------------------------- trees, rocks, bushes
V = coll("Vegetation")


def blob(bm, center, radius, squash, rng, subdiv=2, amp=0.28, seed=0.0):
    vs = bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=radius)["verts"]
    off = Vector((seed * 13.1, seed * 7.7, seed * 3.3))
    for v in vs:
        n = v.co.normalized()
        d = 1 + amp * noise.noise(n * 1.8 + off) + 0.1 * noise.noise(n * 5 + off)
        v.co = Vector((v.co.x * d, v.co.y * d, v.co.z * d * squash)) + Vector(center)
    return vs


def multi(name, bm_parts):
    me = bpy.data.meshes.new(name); big = bmesh.new()
    for k, (b, m) in enumerate(bm_parts):
        tmp = bpy.data.meshes.new("tmp"); b.normal_update(); b.to_mesh(tmp); b.free()
        for p in tmp.polygons: p.material_index = k
        big.from_mesh(tmp); bpy.data.meshes.remove(tmp)
    big.to_mesh(me); big.free()
    for _, m in bm_parts: me.materials.append(m)
    for p in me.polygons: p.use_smooth = True
    ob = bpy.data.objects.new(name, me); V.objects.link(ob); return ob


def oak(name, seed):
    rng = random.Random(seed); trunk = bmesh.new(); h = rng.uniform(4.5, 6.0)
    bmesh.ops.create_cone(trunk, cap_ends=True, segments=8, radius1=0.42, radius2=0.22, depth=h, matrix=Matrix.Translation((0, 0, h / 2)))
    crowns = []
    for i in range(3):
        a = rng.uniform(0, 6.28) + i * 2.1; L = rng.uniform(1.6, 2.4)
        tip = Vector((math.cos(a) * L, math.sin(a) * L, h * rng.uniform(0.75, 0.95) + 0.8)); base = Vector((0, 0, h * rng.uniform(0.45, 0.65)))
        d = tip - base
        bmesh.ops.create_cone(trunk, cap_ends=True, segments=6, radius1=0.16, radius2=0.08, depth=d.length, matrix=Matrix.Translation((base + tip) / 2) @ d.to_track_quat('Z', 'Y').to_matrix().to_4x4())
        crowns.append(tip)
    leaves = bmesh.new()
    blob(leaves, (0, 0, h + 1.2), 2.6, 0.8, rng, seed=seed)
    for k, c in enumerate(crowns): blob(leaves, c + Vector((0, 0, 0.4)), rng.uniform(1.7, 2.2), 0.8, rng, seed=seed + k + 1)
    return multi(name, [(trunk, M_BARK), (leaves, M_LEAF)])


def pine(name, seed):
    rng = random.Random(seed); trunk = bmesh.new(); h = rng.uniform(8, 11)
    bmesh.ops.create_cone(trunk, cap_ends=True, segments=7, radius1=0.32, radius2=0.08, depth=h, matrix=Matrix.Translation((0, 0, h / 2)))
    nd = bmesh.new(); tiers = 5
    for i in range(tiers):
        z = 1.8 + i * (h - 2.4) / tiers; r = 2.6 * (1 - i / (tiers + 0.6)) + 0.4
        ret = bmesh.ops.create_cone(nd, cap_ends=True, segments=9, radius1=r, radius2=0.05, depth=r * 1.35, matrix=Matrix.Translation((0, 0, z + r * 0.62)) @ Matrix.Rotation(rng.uniform(0, 6.28), 4, 'Z'))
        for v in ret["verts"]:
            if v.co.z < z + 0.1: v.co.z -= rng.uniform(0.0, 0.45)
    return multi(name, [(trunk, M_BARK), (nd, M_PINE)])


def rock(name, seed, size):
    rng = random.Random(seed); bm = bmesh.new()
    vs = blob(bm, (0, 0, 0), size, rng.uniform(0.45, 0.7), rng, subdiv=3, amp=0.35, seed=seed)
    for v in vs:
        if v.co.z < -size * 0.15: v.co.z = -size * 0.15 + (v.co.z + size * 0.15) * 0.2
    me = bpy.data.meshes.new(name); bm.normal_update(); bm.to_mesh(me); bm.free(); me.materials.append(M_ROCK)
    ob = bpy.data.objects.new(name, me); V.objects.link(ob); return ob


def bush(name, seed):
    rng = random.Random(seed); bm = bmesh.new()
    for k in range(4): blob(bm, (rng.uniform(-0.6, 0.6), rng.uniform(-0.6, 0.6), 0.5 + rng.uniform(0, 0.3)), rng.uniform(0.6, 0.9), 0.75, rng, subdiv=2, seed=seed + k)
    return multi(name, [(bm, M_LEAF)])


for i in range(3): oak(f"Tree_Oak_{i}", 100 + i)
for i in range(2): pine(f"Tree_Pine_{i}", 200 + i)
for i, s in enumerate((1.2, 2.2, 3.5, 1.6)): rock(f"Rock_{i}", 300 + i, s)
for i in range(2): bush(f"Bush_{i}", 400 + i)

# ---------------------------------------------------------------- export: this scene only
vl = SCN.view_layers[0]
export = list(C.objects) + list(P.objects) + list(V.objects)
for ob in SCN.objects: ob.select_set(ob in export, view_layer=vl)
os.makedirs(os.path.dirname(OUT), exist_ok=True)
ctx = {"scene": SCN, "view_layer": vl}
if bpy.context.window: ctx["window"] = bpy.context.window
with bpy.context.temp_override(**ctx):
    bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=True, use_active_scene=True, export_apply=True, export_yup=True,
                              export_materials='EXPORT', export_cameras=False, export_lights=False)
print("RUINS_DONE", OUT, os.path.getsize(OUT), len(export), "objects")
