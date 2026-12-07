# Authoring hero attack clips in Blender for the Bellmourn Ruins demo.
#
# Run inside Blender (the live session through Blender MCP, or `blender -b --python`):
#     exec(open(r"<project>/tools/anim/bm_anim.py", encoding="utf-8").read())
#
# A hero body (assets/heroes/<id>.glb) comes in with its armature; an IK rig is built on it (arms and legs on IK with
# pole targets, hands and feet turned by their controls, pelvis and spine keyed directly). Clips are written as key poses
# in the character's own frame (tools/anim/clips_*.py), keyed onto the controls with chosen easing, then sampled frame by
# frame and converted to the game's convention: each joint's local rotation as a glTF node rotation, the pelvis's place
# in the master skeleton's units (assets/data/clips.json). tools/build_anims.gd merges them into hero_anims.res.
#
# Only joints turn: bones keep their lengths and the mesh is never touched.
import bpy
import json
import math
import os
import struct
from mathutils import Matrix, Quaternion, Vector

PROJ = r"C:\Godot\CLAUDE GODOT\BellmournARPG"
FPS = 30
A4 = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))   # glTF (Y up) -> Blender (Z up)
A4i = A4.inverted()
CLIPS = None
CLIPS_BIN = None


def glb_json(path):
    b = open(path, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    return json.loads(b[20:20 + n])


def trs(nd):
    t = Vector(nd.get("translation", [0, 0, 0]))
    r = nd.get("rotation", [0, 0, 0, 1])
    s = nd.get("scale", [1, 1, 1])
    return Matrix.Translation(t) @ Quaternion((r[3], r[0], r[1], r[2])).to_matrix().to_4x4() @ Matrix.Diagonal((s[0], s[1], s[2], 1))


def library():
    global CLIPS, CLIPS_BIN
    if CLIPS is None:
        CLIPS = json.load(open(os.path.join(PROJ, "assets", "data", "clips.json"), encoding="utf-8"))
        CLIPS_BIN = open(os.path.join(PROJ, "assets", "data", "clips.bin"), "rb").read()
    return CLIPS


class Body:
    """A hero's skeleton as the game sees it (glTF joints), and its armature in Blender."""

    def __init__(self, hero):
        self.hero = hero
        self.path = os.path.join(PROJ, "assets", "heroes", hero + ".glb")
        j = glb_json(self.path)
        nodes = j["nodes"]
        parent = {}
        for i, nd in enumerate(nodes):
            for c in nd.get("children", []):
                parent[c] = i

        def world(i):
            m = trs(nodes[i])
            while i in parent:
                i = parent[i]
                m = trs(nodes[i]) @ m
            return m

        joints = j["skins"][0]["joints"]
        self.names = [nodes[i]["name"] for i in joints]
        self.G = {nodes[i]["name"]: world(i) for i in joints}
        self.parent = {}
        for i in joints:
            p = parent.get(i)
            self.parent[nodes[i]["name"]] = nodes[p]["name"] if p in joints else None
        r0 = joints[0]
        self.root_parent = world(parent[r0]) if r0 in parent else Matrix()
        ex = j["scenes"][0].get("extras", {})
        self.motion_scale = ex.get("motionScale", 1.0)
        self.pelvis_base = Vector(ex.get("pelvisBase", [0, 0, 1]))
        self.pelvis_rest = Vector(ex.get("pelvisRest", library()["pelvisRest"]))
        self.height = ex.get("height", 1.8)
        # parent-first order
        order, seen = [], set()

        def visit(nm):
            if nm in seen:
                return
            p = self.parent[nm]
            if p:
                visit(p)
            seen.add(nm)
            order.append(nm)

        for nm in self.names:
            visit(nm)
        self.order = order
        self.arm = None
        self.C = {}

    def rest_local(self, nm):
        p = self.parent[nm]
        P = self.G[p] if p else self.root_parent
        return P.inverted() @ self.G[nm]

    # ---- Blender side ----
    def bring_in(self, scene_name="BM_Anim"):
        sc = bpy.data.scenes.get(scene_name) or bpy.data.scenes.new(scene_name)
        bpy.context.window.scene = sc
        for o in list(sc.objects):
            bpy.data.objects.remove(o, do_unlink=True)
        before = {o.name for o in bpy.data.objects}
        # the game poses the joints from their node rest, not the skin's bind pose: so must Blender
        bpy.ops.import_scene.gltf(filepath=self.path, guess_original_bind_pose=False)
        # the importer can leave a stray icosphere behind (it lands in the first scene): take it away
        stray = [o.name for o in bpy.data.objects if o.name not in before and o.type == "MESH" and o.name.startswith("Icosphere")]
        for nm in stray:
            bpy.data.objects.remove(bpy.data.objects[nm], do_unlink=True)
        new = [o for o in bpy.data.objects if o.name not in before]
        self.arm = next(o for o in new if o.type == "ARMATURE")
        self.arm.name = "Hero"
        self.meshes = [o for o in new if o.type == "MESH"]
        self.arm.animation_data_clear()
        for pb in self.arm.pose.bones:
            pb.rotation_mode = "QUATERNION"
            pb.rotation_quaternion = Quaternion()
            pb.location = Vector()
            for c in list(pb.constraints):
                pb.constraints.remove(c)
        bpy.context.view_layer.update()
        mw = self.arm.matrix_world
        worst = 0.0
        for b in self.arm.data.bones:
            if b.name in self.G:
                Wbl = mw @ b.matrix_local
                Wgl = A4 @ self.G[b.name]
                self.C[b.name] = Wbl.inverted() @ Wgl
                worst = max(worst, self.C[b.name].translation.length)
        return worst

    def pose_world(self, nm):
        """A joint's posed frame (glTF node axes) in Blender world space."""
        return self.arm.matrix_world @ self.arm.pose.bones[nm].matrix @ self.C[nm]

    def rest_world(self, nm):
        return A4 @ self.G[nm]

    def sample(self):
        """The current pose as the game's clip values: {joint: Quaternion (glTF local)}, pelvis place (master units)."""
        Gp = {nm: A4i @ self.pose_world(nm) for nm in self.names}
        out = {}
        pel = None
        for nm in self.names:
            p = self.parent[nm]
            P = Gp[p] if p else self.root_parent
            L = P.inverted() @ Gp[nm]
            out[nm] = L.to_quaternion().normalized()
            if nm == "pelvis":
                pel = L.translation.copy()
        master = self.pelvis_rest + (pel - self.pelvis_base) / self.motion_scale
        return out, master

    def apply(self, rots, pelvis_master=None):
        """Puts a pose given as the game's clip values on the armature (FK, no constraints)."""
        Gp = {}
        for nm in self.order:
            p = self.parent[nm]
            P = Gp[p] if p else self.root_parent
            rl = self.rest_local(nm)
            t = rl.translation
            if nm == "pelvis" and pelvis_master is not None:
                t = self.pelvis_base + (Vector(pelvis_master) - self.pelvis_rest) * self.motion_scale
            q = rots.get(nm, rl.to_quaternion())
            Gp[nm] = P @ Matrix.Translation(t) @ q.to_matrix().to_4x4()
        mwi = self.arm.matrix_world.inverted()
        Mp = {nm: mwi @ A4 @ Gp[nm] @ self.C[nm].inverted() for nm in self.names}
        for nm in self.names:
            b = self.arm.data.bones[nm]
            pb = self.arm.pose.bones[nm]
            if b.parent:
                rest = b.parent.matrix_local.inverted() @ b.matrix_local
                basis = rest.inverted() @ Mp[b.parent.name].inverted() @ Mp[nm]
            else:
                basis = b.matrix_local.inverted() @ Mp[nm]
            pb.rotation_quaternion = basis.to_quaternion()
            pb.location = basis.translation


def clip_frame(name, frame):
    """A frame of a library clip: ({joint: Quaternion}, pelvis in master units)."""
    meta = library()
    c = meta["clips"][name]
    frames = c["frames"]
    i = max(0, min(frame, frames - 1))
    rots = {}
    for j, off, still in c["tracks"]:
        k = 0 if still else i
        b = (off + k * 4) * 2
        x, y, z, w = struct.unpack("<4h", CLIPS_BIN[b:b + 8])
        rots[meta["skeleton"][j]["name"]] = Quaternion((w / 32767.0, x / 32767.0, y / 32767.0, z / 32767.0)).normalized()
    b = meta["pelvisByteOffset"] + (c["pelvis"] + i * 3) * 4
    pel = Vector(struct.unpack("<3f", CLIPS_BIN[b:b + 12]))
    return rots, pel


# ---- the character's frame ---------------------------------------------------------------------------------------------
# Clip poses are written in the character's frame: x to its right, y ahead, z up, metres from the spot between its feet.
# The imported hero faces Blender's -Y with its left hand on +X.
CH = Matrix(((-1, 0, 0), (0, -1, 0), (0, 0, 1)))
RIGHT = CH @ Vector((1, 0, 0))
FWD = CH @ Vector((0, 1, 0))
UP = Vector((0, 0, 1))


def cv(v):
    """Character-frame vector -> Blender world."""
    return CH @ Vector(v)


def rot_char(yaw=0.0, pitch=0.0, roll=0.0):
    """yaw + turns the front to the left, pitch + leans forward, roll + leans to the right (degrees)."""
    return (Quaternion(UP, math.radians(yaw)) @ Quaternion(RIGHT, -math.radians(pitch))
            @ Quaternion(FWD, math.radians(roll)))


def frame(x, y, z, o):
    m = Matrix.Identity(4)
    for i in range(3):
        m[i][0], m[i][1], m[i][2], m[i][3] = x[i], y[i], z[i], o[i]
    return m


def basis_from(y, hint):
    """An orthonormal frame with +Y along y and +Z as near hint as it can be."""
    y = Vector(y).normalized()
    z = Vector(hint) - y * Vector(hint).dot(y)
    if z.length < 1e-6:
        z = y.orthogonal()
    z.normalize()
    return y.cross(z), y, z


def grip_frames(body, side):
    """Item frames in a hand (glTF hand-local), as the game builds them (scripts/hero_body.gd)."""
    g = library()["grip"][side]
    f, k, p = Vector(g["fingers"]), Vector(g["knuckles"]), Vector(g["palm"])
    length = body.rest_local("middle_01_" + side).translation.length
    fist = f * length * 0.66 + p * length * 0.3
    y = (k * 0.95 + f * 0.31).normalized()
    z = (f - y * f.dot(y)).normalized()
    out = {"fist": frame(y.cross(z), y, z, fist)}
    y2 = (k - f * k.dot(f)).normalized()
    z2 = -f
    z2 = (z2 - y2 * z2.dot(y2)).normalized()
    out["bow"] = frame(y2.cross(z2), y2, z2, fist)
    y3 = k.normalized()
    z3 = -p
    z3 = (z3 - y3 * z3.dot(y3)).normalized()
    out["shield"] = frame(y3.cross(z3), y3, z3, fist - p * 0.07)
    out["palm"] = p
    return out


class Rig:
    """IK controls on a Body. Key poses go on the controls; the pose is read back frame by frame."""

    ARMS = {"l": ("upperarm_l", "lowerarm_l", "hand_l"), "r": ("upperarm_r", "lowerarm_r", "hand_r")}
    LEGS = {"l": ("thigh_l", "calf_l", "foot_l"), "r": ("thigh_r", "calf_r", "foot_r")}
    SPINE = (("spine_01", 0.25), ("spine_02", 0.35), ("spine_03", 0.4))
    NECK = (("neck_01", 0.4), ("Head", 0.6))

    def __init__(self, body):
        self.body = body
        arm = body.arm
        self.arm = arm
        self.coll = bpy.data.collections.get("BM_Rig") or bpy.data.collections.new("BM_Rig")
        sc = bpy.context.window.scene
        if self.coll.name not in sc.collection.children:
            sc.collection.children.link(self.coll)
        for o in list(self.coll.objects):
            bpy.data.objects.remove(o, do_unlink=True)
        self.grips = {s: grip_frames(body, s) for s in ("l", "r")}
        # rest frames (Blender world) of the controlled bones, with the pose cleared
        for pb in arm.pose.bones:
            pb.rotation_quaternion = Quaternion()
            pb.location = Vector()
        bpy.context.view_layer.update()
        self.rest = {pb.name: (arm.matrix_world @ pb.matrix).copy() for pb in arm.pose.bones}
        self.rest_gl = {nm: body.pose_world(nm).copy() for nm in body.names}
        self.ctl = {}
        self.ctl["pelvis"] = self._empty("ctl_pelvis", 0.25)
        for s in ("l", "r"):
            self.ctl["hand_" + s] = self._empty("ctl_hand_" + s, 0.12)
            self.ctl["foot_" + s] = self._empty("ctl_foot_" + s, 0.12)
            self.ctl["elbow_" + s] = self._empty("pole_elbow_" + s, 0.06, "SPHERE")
            self.ctl["knee_" + s] = self._empty("pole_knee_" + s, 0.06, "SPHERE")
        pc = arm.pose.bones["pelvis"].constraints.new("COPY_TRANSFORMS")
        pc.target = self.ctl["pelvis"]
        for s, (up, low, hand) in self.ARMS.items():
            self._ik(low, hand, self.ctl["hand_" + s], self.ctl["elbow_" + s])
        for s, (up, low, foot) in self.LEGS.items():
            self._ik(low, foot, self.ctl["foot_" + s], self.ctl["knee_" + s])
        self.set_rest_controls()
        self._calibrate()

    def _empty(self, name, size, shape="ARROWS"):
        o = bpy.data.objects.new(name, None)
        o.empty_display_type = shape
        o.empty_display_size = size
        o.rotation_mode = "QUATERNION"
        self.coll.objects.link(o)
        return o

    def _ik(self, low, end, target, pole):
        c = self.arm.pose.bones[low].constraints.new("IK")
        c.target = target
        c.pole_target = pole
        c.chain_count = 2
        c.use_tail = True
        c.use_stretch = False
        c.iterations = 200
        r = self.arm.pose.bones[end].constraints.new("COPY_ROTATION")
        r.target = target
        for b in (low, self.arm.pose.bones[low].parent.name):
            self.arm.pose.bones[b].ik_stretch = 0.0

    def set_rest_controls(self):
        self.ctl["pelvis"].matrix_world = self.rest["pelvis"]
        for s, (up, low, hand) in self.ARMS.items():
            self.ctl["hand_" + s].matrix_world = self.rest[hand]
            el = self.rest[low].translation
            self.ctl["elbow_" + s].location = el + cv((0, -0.5, -0.2))
        for s, (up, low, foot) in self.LEGS.items():
            self.ctl["foot_" + s].matrix_world = self.rest[foot]
            kn = self.rest[low].translation
            self.ctl["knee_" + s].location = kn + cv((0, 0.6, 0))
        bpy.context.view_layer.update()

    def _calibrate(self):
        """Finds each chain's pole angle: the one that bends the joint toward its pole."""
        self.pole_angle = {}
        chains = [("hand_" + s, "elbow_" + s, self.ARMS[s]) for s in ("l", "r")] + \
                 [("foot_" + s, "knee_" + s, self.LEGS[s]) for s in ("l", "r")]
        for tgt, pole, (up, low, end) in chains:
            c = next(c for c in self.arm.pose.bones[low].constraints if c.type == "IK")
            # pull the end 8 cm toward the root of the chain so the joint must bend
            root = self.rest[up].translation
            endp = self.rest[end].translation
            self.ctl[tgt].location = endp + (root - endp).normalized() * 0.08
            best, best_a = -9.0, 0.0
            for deg in range(-180, 180, 2):
                c.pole_angle = math.radians(deg)
                bpy.context.view_layer.update()
                j = (self.arm.matrix_world @ self.arm.pose.bones[low].matrix).translation
                mid = (root + endp) * 0.5
                d = (j - mid)
                pd = (self.ctl[pole].location - mid)
                score = d.normalized().dot(pd.normalized()) if d.length > 1e-5 else -1
                if score > best:
                    best, best_a = score, deg
            # refine
            for deg10 in range(int((best_a - 2) * 10), int((best_a + 2) * 10)):
                c.pole_angle = math.radians(deg10 / 10.0)
                bpy.context.view_layer.update()
                j = (self.arm.matrix_world @ self.arm.pose.bones[low].matrix).translation
                mid = (root + endp) * 0.5
                score = (j - mid).normalized().dot((self.ctl[pole].location - mid).normalized())
                if score > best:
                    best, best_a = score, deg10 / 10.0
            c.pole_angle = math.radians(best_a)
            self.pole_angle[low] = (best_a, best)
        self.set_rest_controls()

    # ---- posing ----------------------------------------------------------------------------------------------------------
    def _rest_rot(self, nm):
        return self.rest[nm].to_quaternion()

    def fk_local(self, nm, q_world):
        """A rotation about character/world axes as the bone's own (rest-relative) rotation."""
        r = self._rest_rot(nm)
        return r.inverted() @ q_world @ r

    def item_world(self, side, kind, at, ydir, hint):
        """An item's frame in world space from where it should be (character frame): origin, +Y, and a hint for +Z (for
        the fist: a hint for the palm's facing instead)."""
        g = self.grips[side]
        F = g[kind]
        if kind == "fist":
            # a palm hint: find the item +Z that puts the palm there
            p_loc = F.to_3x3().inverted() @ g["palm"]
            e1 = Vector((0, 1, 0))
            e2 = (p_loc - e1 * p_loc.dot(e1)).normalized()
            e3 = e1.cross(e2)
            t1 = cv(ydir).normalized()
            hp = cv(hint)
            t2 = (hp - t1 * hp.dot(t1)).normalized()
            t3 = t1.cross(t2)
            T = Matrix((t1, t2, t3)).transposed()
            E = Matrix((e1, e2, e3)).transposed()
            R = T @ E.transposed()
        else:
            x, y, z = basis_from(cv(ydir), cv(hint))
            R = Matrix((x, y, z)).transposed()
        W = R.to_4x4()
        W.translation = self.root_at(at)
        return W

    def root_at(self, at):
        return cv(at)

    def hand_target(self, side, item_W, kind):
        """The hand bone's world matrix that puts the item there."""
        F = self.grips[side][kind]
        H = item_W @ F.inverted()
        return H @ self.body.C["hand_" + side].inverted()

    def pose(self, st):
        """Puts a full key pose (state dict) on the controls and the directly keyed bones. Returns extra data
        (item frames) for the preview."""
        b = self.body
        arm = self.arm
        extra = {}
        # pelvis
        pv = st["pelvis"]
        R = rot_char(*pv.get("rot", (0, 0, 0)))
        rp = self.rest["pelvis"]
        M = (R @ rp.to_quaternion()).to_matrix().to_4x4()
        M.translation = rp.translation + cv(pv.get("at", (0, 0, 0)))
        self.ctl["pelvis"].matrix_world = M
        # spine, neck (relative to the bone below), clavicles
        sy, sp, sr = st.get("spine", (0, 0, 0))
        for nm, w in self.SPINE:
            arm.pose.bones[nm].rotation_quaternion = self.fk_local(nm, rot_char(sy * w, sp * w, sr * w))
        ny, np_, nr = st.get("neck", (0, 0, 0))
        for nm, w in self.NECK:
            arm.pose.bones[nm].rotation_quaternion = self.fk_local(nm, rot_char(ny * w, np_ * w, nr * w))
        for s, sign in (("l", 1), ("r", -1)):
            up, fwd = st.get("clav_" + s, (0, 0))
            q = Quaternion(FWD, math.radians(up) * sign) @ Quaternion(UP, -math.radians(fwd) * sign)
            arm.pose.bones["clavicle_" + s].rotation_quaternion = self.fk_local("clavicle_" + s, q)
        # feet
        for s in ("l", "r"):
            fs = st["foot_" + s]
            ball_rest = self.rest_gl["ball_" + s].translation
            ank_rest = self.rest_gl["foot_" + s].translation
            yaw = math.radians(fs.get("yaw", 0.0) * (1 if s == "l" else -1))
            q_yaw = Quaternion(UP, yaw)
            lat = q_yaw @ RIGHT
            heel = math.radians(fs.get("heel", 0.0))
            q = Quaternion(lat, -heel) @ q_yaw
            at = fs.get("at")
            ball = cv((at[0], at[1], 0.0)) + Vector((0, 0, ball_rest.z + fs.get("lift", 0.0)))
            ank = ball + q @ (ank_rest - ball_rest)
            Mf = (q @ self.rest["foot_" + s].to_quaternion()).to_matrix().to_4x4()
            Mf.translation = ank
            self.ctl["foot_" + s].matrix_world = Mf
            arm.pose.bones["ball_" + s].rotation_quaternion = self.fk_local("ball_" + s, Quaternion(lat, heel * fs.get("toe", 1.0)))
            kp = fs.get("knee")
            if kp is None:
                kp = (0.0, 0.5, 0.0)
            self.ctl["knee_" + s].location = (ank + ball) * 0.5 + Vector((0, 0, 0.45)) + cv(kp) + q_yaw @ (FWD * 0.3)
        # hands: the right first (the left can hold the right's item)
        items = {}
        for s in ("r", "l"):
            hs = st["hand_" + s]
            kind = hs.get("item", "fist")
            if "on" in hs:
                other = items[hs["on"]]
                ydir_w = other.to_3x3() @ Vector((0, 1, 0))
                at_w = other.translation + ydir_w * hs.get("slide", 0.4)
                ydir_c = CH.inverted() @ (ydir_w * (-1 if hs.get("flip") else 1))
                W = self.item_world(s, kind, CH.inverted() @ at_w, ydir_c, hs.get("palm", (0, 0, -1)))
            else:
                W = self.item_world(s, kind, hs["at"], hs["dir"], hs.get("palm", hs.get("hint", (0, 0, 1))))
            items[s] = W
            Hb = self.hand_target(s, W, kind)
            self.ctl["hand_" + s].matrix_world = Hb
            ep = st.get("elbow_" + s)
            if ep is None:
                ep = (0.25 if s == "r" else -0.25, -0.35, -0.25)
            sh = self.rest["upperarm_" + s].translation
            self.ctl["elbow_" + s].location = (sh + Hb.translation) * 0.5 + cv(ep)
            fg = hs.get("fingers", "grip")
            for nm, q in self.fingers(s, fg).items():
                arm.pose.bones[nm].rotation_quaternion = q
        extra["items"] = items
        return extra

    _finger_cache = {}

    def fingers(self, side, kind):
        key = (side, kind)
        if key in self._finger_cache:
            return self._finger_cache[key]
        src = {"grip": ("Sword_Idle", 0, "r"), "open": ("Idle_Loop", 0, None), "fist": ("Punch_Jab", 0, None),
               "draw": ("Sword_Idle", 0, "r")}[kind]
        rots, _ = clip_frame(src[0], src[1])
        out = {}
        b = self.body
        for nm in b.names:
            if not nm.endswith("_" + side) or not any(nm.startswith(f) for f in ("index", "middle", "ring", "pinky", "thumb")):
                continue
            from_nm = nm
            q = None
            if src[2] and src[2] != side:
                from_nm = nm[:-1] + src[2]
                qq = rots.get(from_nm)
                if qq is not None:
                    q = Quaternion((qq.w, qq.x, -qq.y, -qq.z))   # mirror across the body's middle
            else:
                q = rots.get(nm)
            if q is None:
                continue
            if kind == "draw" and (nm.startswith("index") or nm.startswith("middle") or nm.startswith("ring")):
                rl = b.rest_local(nm).to_quaternion()
                q = rl.slerp(q, 0.55)
            rl = b.rest_local(nm).to_quaternion()
            Cb = b.C[nm].to_quaternion()
            out[nm] = Cb @ (rl.inverted() @ q) @ Cb.inverted()
        self._finger_cache[key] = out
        return out

    # ---- keying and reading back -------------------------------------------------------------------------------------
    FK_BONES = ("spine_01", "spine_02", "spine_03", "neck_01", "Head", "clavicle_l", "clavicle_r", "ball_l", "ball_r")
    EASE = {"smooth": ("BEZIER", "AUTO"), "lin": ("LINEAR", "AUTO"), "in": ("CUBIC", "EASE_IN"),
            "out": ("CUBIC", "EASE_OUT"), "inout": ("SINE", "EASE_IN_OUT"), "snap": ("EXPO", "EASE_OUT"),
            "whip": ("QUART", "EASE_IN"), "soft": ("QUAD", "EASE_OUT")}

    @staticmethod
    def resolve(keys):
        """Keys are whole poses (tools/anim/clips_all.py builds each from a stance): taken as they are."""
        out = []
        for k in keys:
            st = dict(k)
            st.setdefault("ease", "smooth")
            out.append(st)
        return out

    def _keyables(self):
        objs = list(self.ctl.values())
        bones = [self.arm.pose.bones[n] for n in self.FK_BONES]
        bones += [pb for pb in self.arm.pose.bones if any(pb.name.startswith(f) for f in ("index", "middle", "ring", "pinky", "thumb"))]
        return objs, bones

    def build(self, clip):
        states = self.resolve(clip["keys"])
        objs, bones = self._keyables()
        for o in objs:
            o.animation_data_clear()
        self.arm.animation_data_clear()
        prevq = {}
        frames = []
        self.reach = []
        self.fitted = []
        for st in states:
            f = int(round(st["t"] * FPS))
            frames.append(f)
            self.pose(st)
            bpy.context.view_layer.update()
            self._fit_reach(st)
            far = {}
            for c in ("hand_l", "hand_r", "foot_l", "foot_r"):
                m = (self.arm.matrix_world @ self.arm.pose.bones[c].matrix).translation
                d = (m - self.ctl[c].matrix_world.translation).length
                if d > 0.01 and not (c == "hand_l" and "on" in st["hand_l"]) and not (c == "hand_r" and "on" in st["hand_r"]):
                    far[c] = round(d, 3)
            if far:
                self.reach.append((st["t"], far))
            for o in objs:
                q = o.rotation_quaternion.copy()
                if o.name in prevq and q.dot(prevq[o.name]) < 0:
                    q.negate()
                    o.rotation_quaternion = q
                prevq[o.name] = q
                o.keyframe_insert("location", frame=f)
                o.keyframe_insert("rotation_quaternion", frame=f)
            for pb in bones:
                q = pb.rotation_quaternion.copy()
                if pb.name in prevq and q.dot(prevq[pb.name]) < 0:
                    q.negate()
                    pb.rotation_quaternion = q
                prevq[pb.name] = q
                pb.keyframe_insert("rotation_quaternion", frame=f)
        # easing per stretch: a key's "ease" says how the motion arrives at it
        for owner in objs + [self.arm]:
            for fc in fcurves(owner):
                kps = fc.keyframe_points
                for i in range(len(kps) - 1):
                    mode = states[min(i + 1, len(states) - 1)]["ease"]
                    interp, easing = self.EASE.get(mode, self.EASE["smooth"])
                    kps[i].interpolation = interp
                    kps[i].easing = easing
                    if interp == "BEZIER":
                        kps[i].handle_left_type = kps[i].handle_right_type = "AUTO_CLAMPED"
                fc.update()
        sc = bpy.context.scene
        sc.render.fps = FPS
        sc.frame_start = 0
        sc.frame_end = frames[-1]
        self.frames = frames
        self.states = states
        return frames[-1]

    def _fit_reach(self, st, tries=4):
        """A hand set where its arm can't reach is pulled straight in toward its shoulder, item and all, until the
        arm reaches with a little bend left; a hand that holds that item comes along (and is checked the same way,
        moving both). The key's "at" is changed in place, so later reads see the fitted pose."""
        arm = self.arm
        for _ in range(tries):
            moved = False
            for s in ("r", "l"):
                hs = st["hand_" + s]
                owner = s if "at" in hs and "on" not in hs else hs.get("on")
                if owner is None or "at" not in st["hand_" + owner]:
                    continue
                if "on" in hs and not hs.get("fit"):
                    continue    # a hand on a long shaft slides along it instead (Rig._hold_shaft)
                up, low, _ = self.ARMS[s]
                reach = (arm.data.bones[up].length + arm.data.bones[low].length) * 0.975
                sh = (arm.matrix_world @ arm.pose.bones[up].matrix).translation
                w = self.ctl["hand_" + s].matrix_world.translation
                d = (w - sh).length
                if d <= reach + 1e-4:
                    continue
                shift = (sh - w).normalized() * (d - reach + 0.002)
                sc = Vector((-shift.x, -shift.y, shift.z))   # world to the character frame
                a = st["hand_" + owner]["at"]
                st["hand_" + owner]["at"] = (a[0] + sc.x, a[1] + sc.y, a[2] + sc.z)
                self.fitted.append((st["t"], s, round(shift.length, 3)))
                self.pose(st)
                bpy.context.view_layer.update()
                moved = True
            if not moved:
                break

    def _on_weight(self, side, f):
        """How much the hand holds the other's item at frame f (keys say 'on' or not; in between it eases), and the
        key it borrows the grip from."""
        fr, sts = self.frames, self.states
        hk = "hand_" + side
        if f <= fr[0]:
            return (1.0 if "on" in sts[0][hk] else 0.0), sts[0][hk], sts[0][hk]
        for i in range(len(fr) - 1):
            if fr[i] <= f <= fr[i + 1]:
                a, b = sts[i][hk], sts[i + 1][hk]
                u = (f - fr[i]) / max(1, fr[i + 1] - fr[i])
                u = u * u * (3 - 2 * u)
                wa, wb = (1.0 if "on" in a else 0.0), (1.0 if "on" in b else 0.0)
                return wa + (wb - wa) * u, a, b, u
        last = sts[-1][hk]
        return (1.0 if "on" in last else 0.0), last, last

    def _hold_shaft(self, f):
        """Puts a hand that holds the other's item exactly on it, at this frame (the keys only come close)."""
        b = self.body
        out = {}
        for side in ("l", "r"):
            r = self._on_weight(side, f)
            w, ka, kb = r[0], r[1], r[2]
            u = r[3] if len(r) > 3 else 0.0
            if w <= 0.0:
                continue
            src = ka if "on" in ka else kb
            if "on" in ka and "on" in kb:
                slide = ka.get("slide", 0.4) + (kb.get("slide", 0.4) - ka.get("slide", 0.4)) * u
                pa, pb = Vector(ka.get("palm", (0, 0, 1))), Vector(kb.get("palm", (0, 0, 1)))
                palm = pa.lerp(pb, u)
            else:
                slide = src.get("slide", 0.4)
                palm = Vector(src.get("palm", (0, 0, 1)))
            other = src["on"]
            okind = self.states[0]["hand_" + other].get("item", "fist")
            Wo = b.pose_world("hand_" + other) @ self.grips[other][okind]
            ydir_w = Wo.to_3x3() @ Vector((0, 1, 0))
            # a hand slides along the shaft rather than leave it: the nearest place on it the arm can reach
            up, low, _ = self.ARMS[side]
            sh = (self.arm.matrix_world @ self.arm.pose.bones[up].matrix).translation
            reach = (self.arm.data.bones[up].length + self.arm.data.bones[low].length) * 0.985 + 0.06
            best = slide
            lo, hi = src.get("range", (slide - 0.6, slide + 0.3))
            if (Wo.translation + ydir_w * slide - sh).length > reach:
                for k in range(1, 30):
                    for cand in (slide - 0.02 * k, slide + 0.01 * k):
                        if lo <= cand <= hi and (Wo.translation + ydir_w * cand - sh).length <= reach:
                            best = cand
                            break
                    else:
                        continue
                    break
            slide = best
            self.slid = max(getattr(self, "slid", 0.0), abs(best - (src.get("slide", 0.4))))
            at_w = Wo.translation + ydir_w * slide
            ydir_c = CH.inverted() @ (ydir_w * (-1 if src.get("flip") else 1))
            W = self.item_world(side, src.get("item", "fist"), CH.inverted() @ at_w, ydir_c, palm)
            Hb = self.hand_target(side, W, src.get("item", "fist"))
            if src.get("fit"):
                # between keys the item can swing where this arm can't follow: bring the item in instead (the
                # other hand, item and all, straight toward this shoulder), as Rig._fit_reach does at the keys
                arm_len = (self.arm.data.bones[up].length + self.arm.data.bones[low].length) * 0.975
                oc = self.ctl["hand_" + other]
                for _ in range(4):
                    d = (Hb.translation - sh).length
                    if d <= arm_len + 1e-4:
                        break
                    shift = (sh - Hb.translation).normalized() * (d - arm_len + 0.002)
                    M = oc.matrix_world.copy()
                    M.translation = M.translation + shift
                    oc.matrix_world = M
                    bpy.context.view_layer.update()
                    self.pulled = max(getattr(self, "pulled", 0.0), shift.length)
                    Wo = b.pose_world("hand_" + other) @ self.grips[other][okind]
                    ydir_w = Wo.to_3x3() @ Vector((0, 1, 0))
                    at_w = Wo.translation + ydir_w * slide
                    ydir_c = CH.inverted() @ (ydir_w * (-1 if src.get("flip") else 1))
                    W = self.item_world(side, src.get("item", "fist"), CH.inverted() @ at_w, ydir_c, palm)
                    Hb = self.hand_target(side, W, src.get("item", "fist"))
                out[other] = oc.matrix_world.copy()
            cur = self.ctl["hand_" + side].matrix_world
            if w < 1.0:
                tgt = Hb
                Hb = cur.to_quaternion().slerp(tgt.to_quaternion(), w).to_matrix().to_4x4()
                Hb.translation = cur.translation.lerp(tgt.translation, w)
            self.ctl["hand_" + side].matrix_world = Hb
            out[side] = Hb.copy()
        if out:
            bpy.context.view_layer.update()
        return out

    def read(self, clip, twist=0.5):
        """Plays the keyed clip frame by frame and turns it into the game's values."""
        b = self.body
        sc = bpy.context.scene
        last = self.frames[-1]
        rows, pel, items, pel_world = [], [], [], []
        held = {}
        for f in range(0, last + 1):
            sc.frame_set(f)
            for side, M in self._hold_shaft(f).items():
                held.setdefault(side, {})[f] = M
            rots, pm = b.sample()
            if twist > 0:
                for s in ("l", "r"):
                    self._spread_twist(rots, s, twist)
            rows.append(rots)
            pel.append(pm)
            pel_world.append(b.pose_world("pelvis").translation.copy())
            items.append({s: b.pose_world("hand_" + s) for s in ("l", "r")})
        # key the held hands frame by frame, so Blender plays what the game gets
        for side, per in held.items():
            o = self.ctl["hand_" + side]
            for f in range(0, last + 1):
                if f in per:
                    o.matrix_world = per[f]
                    o.keyframe_insert("location", frame=f)
                    o.keyframe_insert("rotation_quaternion", frame=f)
        # root motion: the body's way forward (the pelvis over the ground, smoothed), taken off the pelvis and given
        # to the game to move the hero by
        root = None
        if clip.get("root") == "pelvis":
            fw = [(p - pel_world[0]).dot(FWD) for p in pel_world]
            sm = []
            for i in range(len(fw)):
                lo, hi = max(0, i - 2), min(len(fw), i + 3)
                sm.append(sum(fw[lo:hi]) / (hi - lo))
            sm[0] = 0.0
            sm[-1] = fw[-1]
            root = [v / b.motion_scale for v in sm]
            # off the pelvis: forward is -Y in the pelvis's parent (the root joint) frame, in master units
            groot = (b.root_parent @ b.rest_local("root")).to_3x3()
            fwd_local = (groot.inverted() @ (A4i.to_3x3() @ FWD)).normalized()
            pel = [p - fwd_local * r for p, r in zip(pel, root)]
        return {"rows": rows, "pelvis": pel, "root": root, "hands": items}

    def _spread_twist(self, rots, side, k):
        """Moves part of the hand's turn about the forearm into the forearm, so the wrist doesn't wring."""
        b = self.body
        low, hand = "lowerarm_" + side, "hand_" + side
        a = b.rest_local(hand).translation.normalized()     # the forearm's line, in the forearm's frame
        r0 = b.rest_local(hand).to_quaternion()
        delta = rots[hand] @ r0.inverted()
        v = Vector((delta.x, delta.y, delta.z))
        phi = 2.0 * math.atan2(v.dot(a), delta.w)
        if phi > math.pi:
            phi -= 2 * math.pi
        if phi < -math.pi:
            phi += 2 * math.pi
        tw = Quaternion(a, phi * k)
        rots[low] = rots[low] @ tw
        rots[hand] = tw.inverted() @ rots[hand]


def fcurves(owner):
    ad = owner.animation_data
    if not ad or not ad.action:
        return []
    act = ad.action
    out = []
    try:
        slot = ad.action_slot
        for layer in act.layers:
            for strip in layer.strips:
                cb = strip.channelbag(slot)
                if cb:
                    out.extend(cb.fcurves)
    except Exception:
        out = list(getattr(act, "fcurves", []))
    return out


# ---- held things, for looking at in Blender ------------------------------------------------------------------------------
def preview_item(rig, side, item, kind="fist"):
    """The game's model of an item, in the hand the way the game holds it (kept up to date by key_items)."""
    name = "item_" + side
    old = bpy.data.objects.get(name)
    if old:
        for c in list(old.children):
            bpy.data.objects.remove(c, do_unlink=True)
        bpy.data.objects.remove(old, do_unlink=True)
    holder = bpy.data.objects.new(name, None)
    holder.empty_display_size = 0.05
    holder.rotation_mode = "QUATERNION"
    rig.coll.objects.link(holder)
    if item:
        before = {o.name for o in bpy.data.objects}
        bpy.ops.import_scene.gltf(filepath=os.path.join(PROJ, "assets", "kit", item + ".glb"))
        new = [o for o in bpy.data.objects if o.name not in before]
        for o in new:
            for c in list(o.users_collection):
                c.objects.unlink(o)
            rig.coll.objects.link(o)
            if o.parent is None:
                # the importer turned the item from glTF's Y-up to Blender's Z-up; the holder is in glTF item axes
                m = o.matrix_basis.copy()
                o.parent = holder
                o.matrix_parent_inverse = Matrix()
                o.matrix_basis = A4i @ m
    rig.items = getattr(rig, "items", {})
    rig.items[side] = (holder, kind)
    return holder


def key_items(rig, last):
    sc = bpy.context.scene
    hs = getattr(rig, "items", {})
    for side, (holder, kind) in hs.items():
        holder.animation_data_clear()
    for f in range(0, last + 1):
        sc.frame_set(f)
        for side, (holder, kind) in hs.items():
            holder.matrix_world = rig.body.pose_world("hand_" + side) @ rig.grips[side][kind]
            holder.keyframe_insert("location", frame=f)
            holder.keyframe_insert("rotation_quaternion", frame=f)
    for side, (holder, kind) in hs.items():
        for fc in fcurves(holder):
            for kp in fc.keyframe_points:
                kp.interpolation = "LINEAR"
