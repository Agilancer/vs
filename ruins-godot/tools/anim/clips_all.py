# The demo's own attack clips, as key poses for tools/anim/bm_anim.py (Rig.build).
#
# Character frame: x to the right, y ahead, z up (metres, from the spot between the feet at the start).
# A key says only what changes; the rest carries over. "ease" says how the motion arrives at the key:
#   smooth (bezier), in (speeds up), out (slows into it), inout, whip (fast at the end: strikes), snap (fast start),
#   soft (gentle stop), lin.
# Hands: {"at", "dir" (the item's line), "palm" (which way the palm faces)}, or {"on": "r", "slide": metres along the
# other hand's item} to hold the same shaft. Bow and shield hands take "hint" (the item's +Z) instead of "palm".
# Feet: {"at": (x, y) of the ball of the foot, "yaw" (toes out), "heel" (heel up, degrees), "lift" (metres)}.
# Spine/neck: (yaw, pitch, roll) in degrees; yaw + turns to the left, pitch + leans forward, roll + leans right.
# "root": "pelvis" gives the game the body's way forward as root motion (the hero really travels with the lunge).
import copy


def K(base, t, ease="smooth", **kw):
    k = copy.deepcopy(base)
    for a, v in kw.items():
        if isinstance(v, dict) and isinstance(k.get(a), dict) and not ("on" in v or ("at" in v and "dir" in v)):
            k[a].update(v)
        else:
            k[a] = v
    k["t"] = t
    k["ease"] = ease
    return k


def shifted(pose, dy, dx=0.0):
    """The same pose moved ahead by dy (a step through)."""
    p = copy.deepcopy(pose)
    p["pelvis"]["at"] = (p["pelvis"]["at"][0] + dx, p["pelvis"]["at"][1] + dy, p["pelvis"]["at"][2])
    for f in ("foot_l", "foot_r"):
        p[f]["at"] = (p[f]["at"][0] + dx, p[f]["at"][1] + dy)
    for h in ("hand_l", "hand_r"):
        if "at" in p[h] and "on" not in p[h]:
            a = p[h]["at"]
            p[h]["at"] = (a[0] + dx, a[1] + dy, a[2])
    return p


def mirror(keys):
    """A clip for the other side: x flips, left and right swap, yaw and roll turn the other way."""
    out = []
    for k in keys:
        m = {}
        for a, v in k.items():
            b = a
            if a.endswith("_l"):
                b = a[:-2] + "_r"
            elif a.endswith("_r"):
                b = a[:-2] + "_l"
            if isinstance(v, dict):
                v = dict(v)
                for f in ("at", "dir", "palm", "hint"):
                    if f in v:
                        v[f] = (-v[f][0],) + tuple(v[f][1:])
                if "rot" in v:
                    y, p_, r = v["rot"]
                    v["rot"] = (-y, p_, -r)
                if "on" in v:
                    v["on"] = "l" if v["on"] == "r" else "r"
            elif a in ("spine", "neck"):
                v = (-v[0], v[1], -v[2])
            elif a.startswith("elbow_"):
                v = (-v[0],) + tuple(v[1:])
            m[b] = v
        out.append(m)
    return out


CLIPS = {}

# ---- spear (Dragoon): two hands on the shaft, the right at the back -----------------------------------------------------
SP_GUARD = {
    "pelvis": {"at": (0.0, 0.0, -0.1), "rot": (-38, 5, 0)},
    "spine": (-12, 8, 0), "neck": (40, -8, 0),
    "clav_l": (0, 4), "clav_r": (0, 0),
    "foot_l": {"at": (-0.10, 0.32), "yaw": 10, "heel": 0},
    "foot_r": {"at": (0.22, -0.24), "yaw": 55, "heel": 6},
    "hand_r": {"at": (0.15, 0.0, 1.0), "dir": (-0.12, 1.0, 0.14), "palm": (-1, 0, 0.3)},
    "hand_l": {"on": "r", "slide": 0.42, "palm": (0, 0, 1)},
    # the rear elbow tucked back at the hip, the front elbow hanging under the shaft (not flared out to the sides)
    "elbow_r": (0.12, -0.3, -0.35), "elbow_l": (-0.06, 0.0, -0.5),
}

CLIPS["SP_Guard"] = {"loop": True, "keys": [
    K(SP_GUARD, 0.0),
    K(SP_GUARD, 1.0, pelvis={"at": (0.0, -0.01, -0.112)}, spine=(-12, 9.5, 0),
      hand_r={"at": (0.15, -0.01, 0.985), "dir": (-0.12, 1.0, 0.11), "palm": (-1, 0, 0.3)}),
    K(SP_GUARD, 2.0),
]}

# a quick thrust with a half step: front foot in, back foot follows
_jab_hit = K(SP_GUARD, 0.22, "whip",
             pelvis={"at": (0.0, 0.2, -0.13), "rot": (-28, 9, 0)}, spine=(-4, 12, 0), neck=(30, -14, 0),
             clav_r=(-2, 14), clav_l=(0, 8),
             foot_l={"at": (-0.10, 0.54)},
             hand_r={"at": (0.06, 0.62, 1.08), "dir": (-0.06, 1.0, 0.04), "palm": (-1, 0, 0.3)},
             hand_l={"on": "r", "slide": 0.40, "palm": (0, 0, 1)})
CLIPS["SP_Jab"] = {"root": "pelvis", "hits": [0.22], "keys": [
    K(SP_GUARD, 0.0),
    K(SP_GUARD, 0.1, "out", pelvis={"at": (0.0, -0.04, -0.12), "rot": (-42, 4, 0)}, spine=(-16, 6, 0),
      hand_r={"at": (0.17, -0.12, 1.02), "dir": (-0.12, 1.0, 0.16), "palm": (-1, 0, 0.3)},
      foot_l={"at": (-0.10, 0.32), "heel": 10}),
    K(SP_GUARD, 0.15, "in", foot_l={"at": (-0.10, 0.42), "lift": 0.06, "heel": 0}),
    _jab_hit,
    K(_jab_hit, 0.3, "out", hand_r={"at": (0.05, 0.63, 1.08)}),
    K(shifted(SP_GUARD, 0.22), 0.52, "inout", foot_r={"at": (0.22, -0.02), "heel": 6}),
    K(shifted(SP_GUARD, 0.22), 0.62, "soft"),
]}

# the lunge: chamber, a long step and a full reach, then the back foot comes up (it carries the dragoon ~0.6 m)
_lunge_hit = K(SP_GUARD, 0.36, "whip",
               pelvis={"at": (0.0, 0.56, -0.2), "rot": (-24, 18, 0)}, spine=(-2, 16, 0), neck=(22, -22, 0),
               clav_r=(-3, 18), clav_l=(0, 10),
               foot_l={"at": (-0.12, 1.0), "yaw": 6, "lift": 0.0, "heel": 0},
               foot_r={"at": (0.22, 0.02), "yaw": 60, "heel": 12},
               hand_r={"at": (0.02, 1.06, 1.04), "dir": (-0.02, 1.0, 0.0), "palm": (-1, 0, 0.3)},
               hand_l={"on": "r", "slide": 0.36, "palm": (0, 0, 1)})
CLIPS["SP_Lunge"] = {"root": "pelvis", "hits": [0.36], "keys": [
    K(SP_GUARD, 0.0),
    K(SP_GUARD, 0.18, "soft", pelvis={"at": (0.02, -0.08, -0.15), "rot": (-46, 2, 0)}, spine=(-20, 3, 0),
      neck=(46, -4, 0), hand_r={"at": (0.2, -0.22, 1.06), "dir": (-0.12, 1.0, 0.18), "palm": (-1, 0, 0.3)},
      foot_l={"heel": 14}),
    K(SP_GUARD, 0.25, "in", pelvis={"at": (0.02, 0.06, -0.16), "rot": (-40, 6, 0)},
      foot_l={"at": (-0.11, 0.6), "lift": 0.12, "heel": 0}, hand_r={"at": (0.17, -0.05, 1.06), "dir": (-0.1, 1.0, 0.14), "palm": (-1, 0, 0.3)}),
    _lunge_hit,
    K(_lunge_hit, 0.46, "out", hand_r={"at": (0.02, 1.1, 1.03)}, pelvis={"at": (0.0, 0.6, -0.21)}),
    K(_lunge_hit, 0.62, "inout", foot_r={"at": (0.22, 0.18), "heel": 20, "lift": 0.05},
      pelvis={"at": (0.0, 0.6, -0.18), "rot": (-32, 10, 0)},
      hand_r={"at": (0.1, 0.72, 1.02), "dir": (-0.1, 1.0, 0.1), "palm": (-1, 0, 0.3)}),
    K(shifted(SP_GUARD, 0.66), 0.82, "inout", foot_l={"at": (-0.10, 0.98)}, foot_r={"at": (0.22, 0.42), "heel": 6}),
    K(shifted(SP_GUARD, 0.66), 1.0, "soft", foot_l={"at": (-0.10, 0.98)}, foot_r={"at": (0.22, 0.42)}),
]}

# the sweep: the shaft swung wide from the right round to the left, the body turning under it
def _sweep(t, ease, yaw, pyaw, sp, hr, d, lft=0.36, **kw):
    return K(SP_GUARD, t, ease, pelvis={"at": kw.pop("pat", (0.0, 0.05, -0.14)), "rot": (pyaw, 6, 0)},
             spine=(sp, 8, 0), neck=(-(pyaw + sp) * 0.7, -6, 0),
             hand_r={"at": hr, "dir": d, "palm": kw.pop("palm", (0, 0, -1))},
             hand_l={"on": "r", "slide": lft, "palm": kw.pop("lpalm", (0, 0, 1))}, **kw)


CLIPS["SP_Sweep"] = {"hits": [0.42], "keys": [
    K(SP_GUARD, 0.0),
    # the point comes back across first (no snap from the jab's level point to the wound-up side)
    _sweep(0.12, "out", 0, -48, -16, (0.22, 0.04, 1.02), (0.45, 1.0, 0.08), palm=(0, 0, -1), foot_r={"heel": 10}),
    _sweep(0.24, "soft", 0, -56, -20, (0.24, 0.0, 1.02), (0.85, 0.75, 0.05), palm=(0, 0, -1), foot_r={"heel": 18}),
    _sweep(0.35, "in", 0, -40, -12, (0.26, 0.2, 1.0), (0.75, 1.0, -0.02), palm=(0, 0, -1)),
    _sweep(0.42, "lin", 0, -12, 0, (0.08, 0.36, 0.98), (-0.05, 1.0, -0.04), palm=(0, 0, -1),
           foot_r={"heel": 30, "yaw": 30}),
    _sweep(0.5, "out", 0, 18, 14, (-0.16, 0.3, 0.97), (-0.8, 0.75, -0.02), palm=(0, 0, -1),
           foot_r={"heel": 34, "yaw": 15}),
    _sweep(0.62, "soft", 0, 26, 20, (-0.22, 0.18, 0.99), (-0.95, 0.35, 0.02), palm=(0, 0, -1),
           foot_r={"heel": 30, "yaw": 15}),
    K(SP_GUARD, 0.98, "inout"),
]}

# the barrage: four stabs, the hips and shoulders driving each one, the front foot creeping in; the fourth is a long
# finisher with a real step behind it, then the back foot comes up
def _stab(t, n, out):
    step = 0.05 * n
    fin = n == 3
    side = 0.03 if n % 2 else -0.03
    if out:
        return K(SP_GUARD, t, "whip",
                 pelvis={"at": (0.0, 0.14 + step + (0.07 if fin else 0.0), -0.14 - (0.05 if fin else 0.0)),
                         "rot": (-22 if fin else -24, 14 if fin else 12, 0)},
                 spine=(0 if fin else 4, 15 if fin else 13, 0), neck=(20 if fin else 26, -16, 0),
                 clav_r=(-3, 18 if fin else 14), clav_l=(0, 10),
                 hand_r={"at": (0.06 + side, (0.82 if fin else 0.56) + step, 1.07 + side),
                         "dir": (-0.05, 1.0, 0.03), "palm": (-1, 0, 0.3)},
                 hand_l={"on": "r", "slide": 0.38, "palm": (0, 0, 1)},
                 foot_l={"at": (-0.10, 0.42 + step + (0.26 if fin else 0.0)), "lift": 0.0},
                 foot_r={"heel": 26 if fin else 12})
    return K(SP_GUARD, t, "out",
             pelvis={"at": (0.0, 0.0 + step, -0.13), "rot": (-42, 5, 0)}, spine=(-16, 7, 0), neck=(44, -8, 0),
             hand_r={"at": (0.16, -0.04 + step, 1.04), "dir": (-0.1, 1.0, 0.14), "palm": (-1, 0, 0.3)},
             foot_l={"at": (-0.10, 0.4 + step), "lift": 0.03 if n else 0.0}, foot_r={"heel": 6})


CLIPS["SP_Barrage"] = {"root": "pelvis", "hits": [0.2, 0.44, 0.68, 0.96], "keys": [
    K(SP_GUARD, 0.0), _stab(0.1, 0, False), _stab(0.2, 0, True), _stab(0.33, 1, False), _stab(0.44, 1, True),
    _stab(0.57, 2, False), _stab(0.68, 2, True), _stab(0.83, 3, False), _stab(0.96, 3, True),
    K(_stab(1.06, 3, True), 1.06, "out", hand_r={"at": (0.06, 0.86, 1.06), "dir": (-0.05, 1.0, 0.03), "palm": (-1, 0, 0.3)}),
    K(shifted(SP_GUARD, 0.46), 1.3, "inout", foot_r={"at": (0.22, 0.22), "heel": 6}),
    K(shifted(SP_GUARD, 0.46), 1.42, "soft"),
]}

# the throw: the spear goes up over the shoulder, the left arm points, the body whips round and lets go
# Every key after the cock is built from the cock, so the spear never drops back to the guard on the way to the release.
_throw_cock = K(SP_GUARD, 0.24, "soft", pelvis={"at": (0.03, -0.12, -0.1), "rot": (-52, -6, 0)}, spine=(-26, -10, 0),
                neck=(64, 0, 0), clav_r=(10, -8),
                hand_r={"at": (0.28, -0.34, 1.63), "dir": (-0.05, 1.0, 0.28), "palm": (0, 0, 1)},
                hand_l={"at": (-0.25, 0.5, 1.42), "dir": (0, 0.3, 1.0), "palm": (0.4, 0, -1), "fingers": "open"},
                foot_l={"at": (-0.10, 0.36), "heel": 0}, foot_r={"heel": 0},
                elbow_r=(0.35, -0.05, 0.05), elbow_l=(-0.3, -0.1, -0.2))
CLIPS["SP_Throw"] = {"hits": [0.44], "keys": [
    K(SP_GUARD, 0.0),
    # the left hand lets go and the spear lifts up the right side, clear of the visor
    K(SP_GUARD, 0.11, "out", pelvis={"at": (0.02, -0.06, -0.1), "rot": (-46, -1, 0)}, spine=(-20, -2, 0), neck=(54, -4, 0),
      clav_r=(6, -4),
      hand_r={"at": (0.36, -0.2, 1.28), "dir": (-0.04, 1.0, 0.2), "palm": (0, 0, 1)},
      hand_l={"at": (-0.2, 0.36, 1.22), "dir": (0, 0.3, 1.0), "palm": (0.4, 0, -1), "fingers": "open"},
      elbow_r=(0.35, -0.15, -0.1), elbow_l=(-0.3, -0.1, -0.2)),
    _throw_cock,
    # the front foot steps out while the spear stays cocked (drawn a little further back), the hips start to open
    K(_throw_cock, 0.35, "in", pelvis={"at": (0.02, -0.02, -0.13), "rot": (-40, 0, 0)}, spine=(-28, -8, 0),
      hand_r={"at": (0.3, -0.4, 1.66), "dir": (-0.05, 1.0, 0.3), "palm": (0, 0, 1)},
      foot_l={"at": (-0.10, 0.62), "lift": 0.06}, foot_r={"heel": 10}),
    K(_throw_cock, 0.44, "whip", pelvis={"at": (0.0, 0.2, -0.14), "rot": (-6, 12, 0)}, spine=(10, 16, 0), neck=(-4, -12, 0),
      clav_r=(4, 16),
      hand_r={"at": (0.14, 0.5, 1.62), "dir": (-0.04, 1.0, 0.1), "palm": (0, 0, 1)},
      hand_l={"at": (-0.32, 0.08, 1.05), "dir": (0, 0.3, 1.0), "palm": (0.4, 0, -1), "fingers": "open"},
      foot_l={"at": (-0.10, 0.72), "lift": 0.0}, foot_r={"heel": 22}),
    K(SP_GUARD, 0.62, "out", pelvis={"at": (0.0, 0.26, -0.14), "rot": (8, 16, 0)}, spine=(16, 18, 0), neck=(-20, -14, 0),
      hand_r={"at": (-0.12, 0.52, 1.08), "dir": (-0.3, 1.0, -0.3), "palm": (0, 0, 1)},
      hand_l={"at": (-0.3, 0.04, 1.02), "dir": (0, 0.3, 1.0), "palm": (0.4, 0, -1), "fingers": "open"},
      foot_l={"at": (-0.10, 0.72)}, foot_r={"heel": 28}),
    K(shifted(SP_GUARD, 0.0), 0.95, "inout", foot_l={"at": (-0.10, 0.6)}, foot_r={"at": (0.22, -0.05)},
      pelvis={"at": (0.0, 0.18, -0.1), "rot": (-30, 5, 0)},
      hand_r={"at": (0.18, 0.1, 1.0), "dir": (-0.1, 1.0, 0.14), "palm": (-1, 0, 0.3)},
      hand_l={"at": (-0.25, 0.15, 1.0), "dir": (0, 0.3, 1.0), "palm": (0.4, 0, -1), "fingers": "open"}),
]}

# ---- lance (Lancer): the lance under the right arm, a tower shield on the left --------------------------------------------
LA_GUARD = {
    "pelvis": {"at": (0.0, 0.0, -0.08), "rot": (-20, 6, 0)},
    "spine": (-4, 8, 0), "neck": (22, -6, 0),
    "clav_l": (2, 8), "clav_r": (0, 0),
    "foot_l": {"at": (-0.12, 0.28), "yaw": 10, "heel": 0},
    "foot_r": {"at": (0.2, -0.22), "yaw": 40, "heel": 4},
    "hand_r": {"at": (0.2, 0.08, 1.06), "dir": (-0.1, 1.0, 0.05), "palm": (-1, 0, 0.2)},
    "hand_l": {"item": "shield", "at": (-0.08, 0.36, 1.16), "dir": (0.05, 0.05, 1.0), "hint": (0.2, 1, 0)},
}
# the lancer's idle: the guard held, breathing (the library shield idle swung the shield to the chest and tipped the
# lance up after every blow)
CLIPS["LA_Guard"] = {"loop": True, "keys": [
    K(LA_GUARD, 0.0),
    K(LA_GUARD, 1.1, pelvis={"at": (0.0, -0.01, -0.092)}, spine=(-4, 9.5, 0),
      hand_r={"at": (0.2, 0.07, 1.048), "dir": (-0.1, 1.0, 0.05), "palm": (-1, 0, 0.2)},
      hand_l={"item": "shield", "at": (-0.08, 0.35, 1.148), "dir": (0.05, 0.05, 1.0), "hint": (0.2, 1, 0)}),
    K(LA_GUARD, 2.2),
]}
_la_hit = K(LA_GUARD, 0.32, "whip", pelvis={"at": (0.0, 0.5, -0.18), "rot": (-12, 15, 0)}, spine=(0, 15, 0),
            neck=(12, -17, 0), clav_r=(-3, 18),
            foot_l={"at": (-0.12, 0.88)}, foot_r={"at": (0.2, -0.06), "heel": 14},
            hand_r={"at": (0.12, 1.04, 1.1), "dir": (-0.04, 1.0, 0.02), "palm": (-1, 0, 0.2)},
            hand_l={"item": "shield", "at": (-0.1, 0.8, 1.14), "dir": (0.05, 0.05, 1.0), "hint": (0.25, 1, 0)})
CLIPS["LA_Thrust"] = {"root": "pelvis", "hits": [0.32], "keys": [
    K(LA_GUARD, 0.0),
    # the lance drawn back a hand's breadth behind the set shield, the weight back
    K(LA_GUARD, 0.16, "soft", pelvis={"at": (0.0, -0.1, -0.13), "rot": (-27, 3, 0)}, spine=(-9, 5, 0),
      hand_r={"at": (0.23, -0.24, 1.07), "dir": (-0.1, 1.0, 0.07), "palm": (-1, 0, 0.2)}, foot_l={"heel": 12}),
    K(LA_GUARD, 0.23, "in", pelvis={"at": (0.0, 0.08, -0.15), "rot": (-20, 8, 0)},
      hand_r={"at": (0.2, 0.08, 1.08), "dir": (-0.08, 1.0, 0.05), "palm": (-1, 0, 0.2)},
      foot_l={"at": (-0.12, 0.58), "lift": 0.09, "heel": 0}),
    _la_hit,
    K(_la_hit, 0.4, "out", hand_r={"at": (0.12, 1.08, 1.1)}),
    K(shifted(LA_GUARD, 0.56), 0.72, "inout", foot_l={"at": (-0.12, 0.88)}, foot_r={"at": (0.2, 0.34)}),
    K(shifted(LA_GUARD, 0.56), 0.84, "soft", foot_l={"at": (-0.12, 0.88)}, foot_r={"at": (0.2, 0.34)}),
]}
CLIPS["LA_Overhand"] = {"hits": [0.38], "keys": [
    K(LA_GUARD, 0.0),
    K(LA_GUARD, 0.22, "soft", pelvis={"at": (0.02, -0.04, -0.06), "rot": (-30, -2, 0)}, spine=(-10, -6, 0),
      neck=(36, 2, 0), clav_r=(14, -6),
      hand_r={"at": (0.3, -0.12, 1.72), "dir": (-0.05, 1.0, -0.22), "palm": (0, 0, -1)}),
    # on the way down the point keeps dropping (without this key the wrist path flicked the tip up between the keys)
    K(LA_GUARD, 0.31, "in", pelvis={"at": (0.01, 0.08, -0.1), "rot": (-18, 6, 0)}, spine=(-3, 5, 0), neck=(20, -6, 0),
      clav_r=(9, 6), foot_l={"at": (-0.12, 0.38), "lift": 0.05},
      hand_r={"at": (0.22, 0.24, 1.64), "dir": (-0.05, 1.0, -0.3), "palm": (0, 0, -1)}),
    K(LA_GUARD, 0.38, "whip", pelvis={"at": (0.0, 0.2, -0.14), "rot": (-8, 14, 0)}, spine=(4, 16, 0), neck=(4, -14, 0),
      clav_r=(4, 16), foot_l={"at": (-0.12, 0.46)},
      hand_r={"at": (0.14, 0.58, 1.5), "dir": (-0.05, 1.0, -0.38), "palm": (0, 0, -1)},
      hand_l={"item": "shield", "at": (-0.12, 0.5, 1.1), "dir": (0.05, 0.05, 1.0), "hint": (0.3, 1, 0)}),
    K(LA_GUARD, 0.48, "out", pelvis={"at": (0.0, 0.22, -0.15), "rot": (-6, 15, 0)}, foot_l={"at": (-0.12, 0.46)},
      hand_r={"at": (0.14, 0.62, 1.44), "dir": (-0.05, 1.0, -0.42), "palm": (0, 0, -1)},
      hand_l={"item": "shield", "at": (-0.12, 0.5, 1.1), "dir": (0.05, 0.05, 1.0), "hint": (0.3, 1, 0)}),
    K(LA_GUARD, 0.85, "inout"),
]}
# the bash: the lance stays couched at the hip; the hips wind the shield back, then the left shoulder drives it out
# with a short step. It ends in the guard, where LA_Overhand starts.
_la_bash = K(LA_GUARD, 0.24, "whip", pelvis={"at": (0.0, 0.3, -0.15), "rot": (-36, 12, 0)}, spine=(-12, 12, 0),
             neck=(40, -14, 0), clav_l=(-6, 18),
             foot_l={"at": (-0.12, 0.6)}, foot_r={"at": (0.2, -0.12), "heel": 12},
             hand_r={"at": (0.22, 0.16, 1.04), "dir": (-0.12, 1.0, 0.1), "palm": (-1, 0, 0.2)},
             hand_l={"item": "shield", "at": (-0.08, 1.0, 1.22), "dir": (0.05, 0.1, 1.0), "hint": (0.1, 1, 0)},
             elbow_l=(-0.3, -0.1, -0.2))
CLIPS["LA_Bash"] = {"root": "pelvis", "hits": [0.24], "keys": [
    K(LA_GUARD, 0.0),
    K(LA_GUARD, 0.12, "soft", pelvis={"at": (0.0, -0.06, -0.11), "rot": (-6, 4, 0)}, spine=(4, 4, 0), neck=(14, -4, 0),
      hand_r={"at": (0.22, -0.02, 1.06), "dir": (-0.1, 1.0, 0.07), "palm": (-1, 0, 0.2)},
      hand_l={"item": "shield", "at": (-0.16, 0.22, 1.14), "dir": (0.05, 0.05, 1.0), "hint": (0.35, 1, 0)},
      foot_l={"heel": 10}),
    K(LA_GUARD, 0.17, "in", pelvis={"at": (0.0, 0.06, -0.12), "rot": (-16, 7, 0)},
      foot_l={"at": (-0.12, 0.46), "lift": 0.08, "heel": 0}),
    _la_bash,
    K(_la_bash, 0.33, "out", hand_l={"item": "shield", "at": (-0.08, 1.03, 1.22), "dir": (0.05, 0.1, 1.0), "hint": (0.1, 1, 0)}),
    K(_la_bash, 0.4, "soft", hand_l={"item": "shield", "at": (-0.09, 0.98, 1.21), "dir": (0.05, 0.1, 1.0), "hint": (0.1, 1, 0)}),
    K(shifted(LA_GUARD, 0.3), 0.68, "inout"),
    K(shifted(LA_GUARD, 0.3), 0.78, "soft"),
]}
# the skill's thrust (F): a deep chamber, then a long drive behind the point; the body travels ~0.8 m
_la_drive = K(LA_GUARD, 0.36, "whip", pelvis={"at": (0.0, 0.72, -0.22), "rot": (-10, 18, 0)}, spine=(2, 16, 0),
              neck=(10, -20, 0), clav_r=(-4, 20), clav_l=(0, 12),
              foot_l={"at": (-0.12, 1.12), "yaw": 6}, foot_r={"at": (0.2, 0.12), "yaw": 55, "heel": 16},
              hand_r={"at": (0.1, 1.3, 1.12), "dir": (-0.03, 1.0, 0.0), "palm": (-1, 0, 0.2)},
              hand_l={"item": "shield", "at": (-0.12, 1.0, 1.14), "dir": (0.05, 0.05, 1.0), "hint": (0.3, 1, 0)})
CLIPS["LA_Drive"] = {"root": "pelvis", "hits": [0.36], "keys": [
    K(LA_GUARD, 0.0),
    K(LA_GUARD, 0.2, "soft", pelvis={"at": (0.02, -0.14, -0.15), "rot": (-30, 2, 0)}, spine=(-10, 4, 0), neck=(30, -6, 0),
      hand_r={"at": (0.24, -0.26, 1.08), "dir": (-0.1, 1.0, 0.08), "palm": (-1, 0, 0.2)},
      foot_l={"heel": 14}, foot_r={"heel": 0}),
    K(LA_GUARD, 0.28, "in", pelvis={"at": (0.01, 0.16, -0.17), "rot": (-24, 8, 0)},
      foot_l={"at": (-0.12, 0.72), "lift": 0.12, "heel": 0}, foot_r={"heel": 10},
      hand_r={"at": (0.2, 0.2, 1.08), "dir": (-0.08, 1.0, 0.05), "palm": (-1, 0, 0.2)}),
    _la_drive,
    K(_la_drive, 0.48, "out", hand_r={"at": (0.1, 1.34, 1.11), "dir": (-0.03, 1.0, 0.0), "palm": (-1, 0, 0.2)},
      pelvis={"at": (0.0, 0.76, -0.23)}),
    K(_la_drive, 0.66, "inout", foot_r={"at": (0.2, 0.36), "heel": 20, "lift": 0.05},
      pelvis={"at": (0.0, 0.78, -0.17), "rot": (-16, 10, 0)},
      hand_r={"at": (0.18, 0.96, 1.08), "dir": (-0.08, 1.0, 0.05), "palm": (-1, 0, 0.2)}),
    K(shifted(LA_GUARD, 0.84), 0.86, "inout"),
    K(shifted(LA_GUARD, 0.84), 1.0, "soft"),
]}

# ---- two-handed maul (Paladin): left hand at the butt, right hand higher up the haft --------------------------------------
# Each key gives both grips (L at the butt, R up the haft); the haft runs through both, so the left hand is always on it
# and always where the left arm reaches.
def two(L, R, palm_r, palm_l):
    d = tuple(r - l for r, l in zip(R, L))
    n = sum(x * x for x in d) ** 0.5
    return {"hand_r": {"at": R, "dir": tuple(x / n for x in d), "palm": palm_r},
            "hand_l": {"on": "r", "slide": -n, "palm": palm_l, "range": (-n - 0.05, -n + 0.08), "fit": True}}


TH_GUARD = {
    "pelvis": {"at": (0.0, 0.0, -0.08), "rot": (-18, 4, 0)},
    "spine": (-4, 6, 0), "neck": (20, -4, 0),
    "clav_l": (0, 8), "clav_r": (0, 4),
    "foot_l": {"at": (-0.16, 0.16), "yaw": 12, "heel": 0},
    "foot_r": {"at": (0.2, -0.14), "yaw": 35, "heel": 0},
    # high ready: hands before the chest, the head up over the right shoulder
    **two((0.0, 0.24, 1.1), (0.12, 0.22, 1.32), (-0.6, -0.8, 0), (0.6, 0.8, 0)),
}
CLIPS["TH_Guard"] = {"loop": True, "keys": [
    K(TH_GUARD, 0.0),
    K(TH_GUARD, 1.1, pelvis={"at": (0.0, -0.01, -0.092)}, spine=(-4, 7.5, 0),
      **two((0.0, 0.235, 1.09), (0.12, 0.215, 1.31), (-0.6, -0.8, 0), (0.6, 0.8, 0))),
    K(TH_GUARD, 2.2),
]}
_th_smash = K(TH_GUARD, 0.5, "whip", pelvis={"at": (0.0, 0.34, -0.26), "rot": (-6, 24, 0)}, spine=(2, 22, 0),
              neck=(4, -26, 0), clav_l=(-4, 14), clav_r=(-4, 12),
              foot_l={"at": (-0.16, 0.58)},
              **two((0.0, 0.6, 0.9), (0.03, 0.82, 0.72), (0, 0.3, 1), (0, -0.3, -1)))
CLIPS["TH_Overhead"] = {"root": "pelvis", "hits": [0.5], "keys": [
    K(TH_GUARD, 0.0),
    # loading: up and back, the weight sinks onto the back leg and the back arches, the head drops behind the shoulders
    K(TH_GUARD, 0.18, "out", pelvis={"at": (0.03, -0.08, -0.08), "rot": (-22, -4, 0)}, spine=(-6, -8, 0),
      neck=(26, 6, 0), clav_l=(10, 4), clav_r=(12, -2), foot_l={"heel": 8},
      **two((0.03, 0.14, 1.8), (0.08, -0.04, 1.92), (0, 1, 0), (0, -1, 0))),
    K(TH_GUARD, 0.3, "soft", pelvis={"at": (0.04, -0.14, -0.13), "rot": (-26, -10, 0)}, spine=(-8, -16, 0),
      neck=(30, 12, 0), clav_l=(14, 4), clav_r=(16, -4), foot_l={"heel": 16},
      foot_r={"heel": 0},
      **two((0.03, 0.08, 1.84), (0.08, -0.14, 1.92), (0, 1, 0), (0, -1, 0))),
    K(TH_GUARD, 0.4, "in", pelvis={"at": (0.02, 0.1, -0.08), "rot": (-16, 0, 0)},
      foot_l={"at": (-0.16, 0.4), "lift": 0.1, "heel": 0},
      **two((0.03, 0.24, 1.9), (0.06, 0.08, 2.02), (0, 1, 0.3), (0, -1, -0.3))),
    _th_smash,
    K(_th_smash, 0.6, "out", **two((0.0, 0.58, 0.92), (0.03, 0.8, 0.77), (0, 0.3, 1), (0, -0.3, -1))),
    K(shifted(TH_GUARD, 0.36), 1.0, "inout", foot_l={"at": (-0.16, 0.58)}, foot_r={"at": (0.2, 0.2)},
      **two((0.0, 0.6, 1.1), (0.12, 0.58, 1.32), (-0.6, -0.8, 0), (0.6, 0.8, 0))),
    K(shifted(TH_GUARD, 0.36), 1.15, "soft", foot_l={"at": (-0.16, 0.58)}, foot_r={"at": (0.2, 0.2)},
      **two((0.0, 0.6, 1.1), (0.12, 0.58, 1.32), (-0.6, -0.8, 0), (0.6, 0.8, 0))),
]}


def _th(t, ease, pyaw, syaw, L, R, palm, lpalm, pz=-0.1, pitch=8, **kw):
    return K(TH_GUARD, t, ease, pelvis={"at": kw.pop("pat", (0.0, 0.04, pz)), "rot": (pyaw, pitch, 0)},
             spine=(syaw, pitch, 0), neck=(-(pyaw + syaw) * 0.75, -6, 0), **two(L, R, palm, lpalm), **kw)


# a flat sweep from the right side across to the left. Loaded like a bat: the hands drop back to the right shoulder with
# the head cocked up behind it, the knees bend and the weight sits on the back foot; then the hips drive, the hands come
# down to the right hip with the head trailing flat, through the foe at belt height, and the follow-through drags the body
# round to the left.
_sweep_end = dict(pyaw=38, syaw=26, L=(-0.14, 0.14, 1.1), R=(-0.35, 0.06, 1.12), palm=(0, 0, -1), lpalm=(0, 0, 1),
                  pitch=10, pat=(-0.03, 0.08, -0.17))
CLIPS["TH_Sweep"] = {"hits": [0.41], "keys": [
    K(TH_GUARD, 0.0),
    _th(0.26, "soft", -50, -28, (0.16, 0.02, 1.2), (0.25, -0.12, 1.38), (-0.6, -0.8, 0), (0.6, 0.8, 0), pz=-0.22, pitch=5,
        foot_l={"heel": 14}, foot_r={"heel": 0}),
    _th(0.35, "in", -36, -14, (0.12, 0.16, 1.06), (0.3, 0.1, 1.04), (0, 0, -1), (0, 0, 1), pz=-0.23, pitch=8,
        foot_l={"heel": 0}, foot_r={"heel": 10}),
    _th(0.41, "lin", -8, 0, (-0.01, 0.34, 1.07), (0.01, 0.57, 1.07), (0, 0, -1), (0, 0, 1), pz=-0.23, pitch=10,
        foot_r={"heel": 26, "yaw": 25}),
    _th(0.49, "out", 24, 18, (-0.1, 0.3, 1.08), (-0.29, 0.43, 1.08), (0, 0, -1), (0, 0, 1), pz=-0.2, pitch=10,
        foot_r={"heel": 32, "yaw": 15}),
    _th(0.63, "soft", foot_r={"heel": 30, "yaw": 15}, **_sweep_end),
    K(TH_GUARD, 1.0, "inout"),
]}
# from low on the left, up through the foe to high on the right. It is the combo's second blow, so it starts where
# the sweep leaves off (the sweep's follow-through on the left) and drops straight to low left: no trip back to the guard.
CLIPS["TH_Rising"] = {"hits": [0.34], "keys": [
    _th(0.0, "smooth", **_sweep_end, foot_r={"heel": 30, "yaw": 15}),
    _th(0.17, "soft", 30, 14, (-0.06, 0.16, 0.98), (-0.2, 0.3, 0.86), (0, -0.4, -1), (0, 0.4, 1), pz=-0.18, pitch=14,
        foot_l={"heel": 10}, foot_r={"heel": 12, "yaw": 25}),
    _th(0.28, "in", 8, 4, (-0.02, 0.26, 1.0), (-0.04, 0.48, 0.93), (0, -0.4, -1), (0, 0.4, 1), pz=-0.16, pitch=12,
        foot_l={"at": (-0.16, 0.36), "lift": 0.04}),
    _th(0.34, "whip", -16, -8, (0.03, 0.3, 1.2), (0.13, 0.44, 1.38), (-0.4, -0.6, 0), (0.4, 0.6, 0), pz=-0.1, pitch=4,
        foot_l={"at": (-0.16, 0.42)}),
    _th(0.46, "out", -26, -14, (0.05, 0.2, 1.4), (0.16, 0.22, 1.62), (-0.4, -0.6, 0), (0.4, 0.6, 0), pz=-0.08, pitch=-2,
        foot_l={"at": (-0.16, 0.42)}),
    K(TH_GUARD, 0.86, "inout", foot_l={"at": (-0.16, 0.3)}),
]}

# ---- daggers (Rogue, Ninja): a blade in each fist -----------------------------------------------------------------------
DG_GUARD = {
    "pelvis": {"at": (0.0, 0.0, -0.12), "rot": (-14, 10, 0)},
    "spine": (-4, 8, 0), "neck": (16, -10, 0),
    "clav_l": (0, 6), "clav_r": (0, 6),
    "foot_l": {"at": (-0.14, 0.22), "yaw": 12, "heel": 0},
    "foot_r": {"at": (0.18, -0.2), "yaw": 30, "heel": 10},
    "hand_r": {"at": (0.2, 0.32, 1.16), "dir": (-0.1, 1.0, 0.4), "palm": (-1, 0, -0.2)},
    "hand_l": {"at": (-0.16, 0.36, 1.22), "dir": (0.1, 1.0, 0.45), "palm": (1, 0, -0.2)},
    # elbows low and in front of the ribs (the default pole sends them out and back: a chicken-wing guard)
    "elbow_r": (0.06, 0.05, -0.55), "elbow_l": (-0.06, 0.05, -0.55),
}
CLIPS["DG_Slash"] = {"root": "pelvis", "hits": [0.2], "keys": [
    K(DG_GUARD, 0.0),
    K(DG_GUARD, 0.1, "soft", pelvis={"at": (0.02, -0.02, -0.11), "rot": (-32, 6, 0)}, spine=(-16, 4, 0), neck=(40, -6, 0),
      hand_r={"at": (0.42, 0.06, 1.48), "dir": (0.55, 0.5, 0.65), "palm": (0, -1, -0.4)}, elbow_r=(0.3, -0.12, -0.2)),
    K(DG_GUARD, 0.2, "whip", pelvis={"at": (0.0, 0.16, -0.15), "rot": (6, 14, 0)}, spine=(12, 12, 0), neck=(-14, -12, 0),
      clav_r=(-2, 16), foot_l={"at": (-0.14, 0.4)},
      hand_r={"at": (-0.18, 0.56, 1.02), "dir": (-0.7, 0.6, -0.35), "palm": (0, 0.3, -1)},
      hand_l={"at": (-0.22, 0.26, 1.2), "dir": (0.1, 1.0, 0.45), "palm": (1, 0, -0.2)}),
    K(DG_GUARD, 0.28, "out", pelvis={"at": (0.0, 0.18, -0.16), "rot": (12, 15, 0)}, spine=(16, 12, 0), neck=(-20, -12, 0),
      foot_l={"at": (-0.14, 0.4)},
      hand_r={"at": (-0.24, 0.44, 0.98), "dir": (-0.8, 0.4, -0.45), "palm": (0, 0.3, -1)},
      hand_l={"at": (-0.22, 0.26, 1.2), "dir": (0.1, 1.0, 0.45), "palm": (1, 0, -0.2)}),
    K(shifted(DG_GUARD, 0.16), 0.5, "inout", foot_l={"at": (-0.14, 0.4)}, foot_r={"at": (0.18, -0.04)}),
]}
CLIPS["DG_Backhand"] = {"root": "pelvis", "hits": [0.2], "keys": mirror([
    K(DG_GUARD, 0.0),
    K(DG_GUARD, 0.1, "soft", pelvis={"at": (0.02, -0.02, -0.11), "rot": (-32, 6, 0)}, spine=(-16, 4, 0), neck=(40, -6, 0),
      hand_r={"at": (0.42, 0.06, 1.48), "dir": (0.55, 0.5, 0.65), "palm": (0, -1, -0.4)}, elbow_r=(0.3, -0.12, -0.2)),
    K(DG_GUARD, 0.2, "whip", pelvis={"at": (0.0, 0.16, -0.15), "rot": (6, 14, 0)}, spine=(12, 12, 0), neck=(-14, -12, 0),
      clav_r=(-2, 16), foot_l={"at": (-0.14, 0.4)},
      hand_r={"at": (-0.18, 0.56, 1.02), "dir": (-0.7, 0.6, -0.35), "palm": (0, 0.3, -1)},
      hand_l={"at": (-0.22, 0.26, 1.2), "dir": (0.1, 1.0, 0.45), "palm": (1, 0, -0.2)}),
    K(DG_GUARD, 0.28, "out", pelvis={"at": (0.0, 0.18, -0.16), "rot": (12, 15, 0)}, spine=(16, 12, 0), neck=(-20, -12, 0),
      foot_l={"at": (-0.14, 0.4)},
      hand_r={"at": (-0.24, 0.44, 0.98), "dir": (-0.8, 0.4, -0.45), "palm": (0, 0.3, -1)},
      hand_l={"at": (-0.22, 0.26, 1.2), "dir": (0.1, 1.0, 0.45), "palm": (1, 0, -0.2)}),
    K(shifted(DG_GUARD, 0.16), 0.5, "inout", foot_l={"at": (-0.14, 0.4)}, foot_r={"at": (0.18, -0.04)}),
])}
CLIPS["DG_Stab"] = {"root": "pelvis", "hits": [0.27], "keys": [
    K(DG_GUARD, 0.0),
    K(DG_GUARD, 0.13, "soft", pelvis={"at": (0.0, -0.06, -0.16), "rot": (-10, 6, 0)}, spine=(-2, 4, 0),
      hand_r={"at": (0.24, -0.02, 1.08), "dir": (-0.05, 1.0, 0.1), "palm": (-1, 0, 0)},
      hand_l={"at": (-0.2, 0.0, 1.1), "dir": (0.05, 1.0, 0.1), "palm": (1, 0, 0)}, foot_l={"heel": 12}),
    K(DG_GUARD, 0.19, "in", foot_l={"at": (-0.14, 0.42), "lift": 0.08, "heel": 0}),
    K(DG_GUARD, 0.27, "whip", pelvis={"at": (0.0, 0.42, -0.22), "rot": (-6, 18, 0)}, spine=(0, 16, 0), neck=(6, -20, 0),
      clav_l=(-2, 18), clav_r=(-2, 18), foot_l={"at": (-0.14, 0.74)}, foot_r={"at": (0.18, -0.06), "heel": 14},
      hand_r={"at": (0.12, 0.86, 1.2), "dir": (-0.04, 1.0, 0.02), "palm": (-1, 0, 0)},
      hand_l={"at": (-0.1, 0.84, 1.24), "dir": (0.04, 1.0, 0.02), "palm": (1, 0, 0)}),
    K(DG_GUARD, 0.35, "out", pelvis={"at": (0.0, 0.44, -0.23), "rot": (-6, 19, 0)}, foot_l={"at": (-0.14, 0.74)},
      hand_r={"at": (0.12, 0.9, 1.19), "dir": (-0.04, 1.0, 0.0), "palm": (-1, 0, 0)},
      hand_l={"at": (-0.1, 0.88, 1.23), "dir": (0.04, 1.0, 0.0), "palm": (1, 0, 0)}),
    K(shifted(DG_GUARD, 0.48), 0.66, "inout", foot_l={"at": (-0.14, 0.74)}, foot_r={"at": (0.18, 0.28)}),
]}

# ---- bow (Archer): the bow in the left fist, the right hand draws ---------------------------------------------------------
# side-on to the mark, feet a shoulder's width apart along the line of the shot, knees soft. The right hand only takes
# the string ("draw") as the draw starts, so the arrow is nocked then, not standing on the string at rest.
BW_READY = {
    "pelvis": {"at": (0.03, 0.02, -0.08), "rot": (-62, 4, 0)},
    "spine": (-14, 6, 0), "neck": (70, -6, 0),
    "clav_l": (0, 4), "clav_r": (0, 0),
    "foot_l": {"at": (-0.05, 0.3), "yaw": 40, "heel": 0},
    "foot_r": {"at": (0.13, -0.24), "yaw": 80, "heel": 0},
    "hand_l": {"item": "bow", "at": (-0.18, 0.3, 1.08), "dir": (0.35, 0.35, 0.87), "hint": (0.6, -0.8, 0)},
    "hand_r": {"at": (-0.06, 0.24, 1.12), "dir": (0.2, 0.3, 0.93), "palm": (-1, 0, 0), "fingers": "grip"},
}
_bw_aim = K(BW_READY, 0.42, "out", spine=(-18, 5, 0), neck=(76, -4, 0), clav_l=(2, 10), clav_r=(4, -6),
            hand_l={"item": "bow", "at": (-0.04, 0.62, 1.46), "dir": (0.08, 0.0, 1.0), "hint": (0, -1, 0)},
            hand_r={"at": (0.05, 0.03, 1.52), "dir": (0.0, 0.25, 0.97), "palm": (0.2, -1, 0.0), "fingers": "draw"})
CLIPS["BW_Shoot"] = {"hits": [0.5], "keys": [
    K(BW_READY, 0.0),
    K(BW_READY, 0.2, "soft", clav_l=(2, 8),
      hand_l={"item": "bow", "at": (-0.06, 0.55, 1.4), "dir": (0.1, 0.0, 1.0), "hint": (0, -1, 0)},
      hand_r={"at": (-0.03, 0.34, 1.46), "dir": (0.0, 0.25, 0.97), "palm": (0.2, -1, 0.0), "fingers": "draw"}),
    _bw_aim,
    K(_bw_aim, 0.5, "lin"),
    K(_bw_aim, 0.56, "snap", hand_r={"at": (0.16, -0.12, 1.5), "dir": (0.3, -0.2, 0.93), "palm": (0.3, -1, 0.3), "fingers": "open"}),
    K(_bw_aim, 0.7, "soft", hand_r={"at": (0.2, -0.14, 1.42), "dir": (0.3, -0.2, 0.93), "palm": (0.3, -1, 0.3), "fingers": "open"},
      hand_l={"item": "bow", "at": (-0.06, 0.6, 1.42), "dir": (0.1, 0.0, 1.0), "hint": (0, -1, 0)}),
    K(BW_READY, 0.95, "inout"),
]}
CLIPS["BW_Aim"] = {"loop": True, "keys": [
    K(_bw_aim, 0.0), K(_bw_aim, 0.8, hand_r={"at": (0.05, 0.02, 1.515)}, hand_l={"at": (-0.04, 0.625, 1.455)}), K(_bw_aim, 1.6),
]}
_bw_sky = K(BW_READY, 0.45, "out", pelvis={"at": (0.0, -0.04, -0.06), "rot": (-62, -6, 0)}, spine=(-18, -14, 0),
            neck=(70, 10, 0), clav_l=(6, 8), clav_r=(4, -6),
            hand_l={"item": "bow", "at": (-0.04, 0.36, 1.82), "dir": (0.06, -0.62, 0.78), "hint": (0, -0.78, -0.62)},
            hand_r={"at": (0.04, -0.04, 1.5), "dir": (0.0, -0.4, 0.92), "palm": (0.2, -0.6, -0.8), "fingers": "draw"})
CLIPS["BW_Sky"] = {"hits": [0.52], "keys": [
    K(BW_READY, 0.0),
    K(BW_READY, 0.22, "soft", spine=(-16, -8, 0), neck=(70, 6, 0),
      hand_l={"item": "bow", "at": (-0.06, 0.45, 1.66), "dir": (0.08, -0.5, 0.86), "hint": (0, -0.86, -0.5)},
      hand_r={"at": (-0.02, 0.22, 1.6), "dir": (0.0, -0.3, 0.95), "palm": (0.2, -0.6, -0.8), "fingers": "draw"}),
    _bw_sky,
    K(_bw_sky, 0.52, "lin"),
    K(_bw_sky, 0.58, "snap", hand_r={"at": (0.14, -0.2, 1.42), "dir": (0.3, -0.4, 0.86), "palm": (0.3, -0.6, -0.8), "fingers": "open"}),
    K(BW_READY, 1.0, "inout"),
]}

# ---- boomerang: a sidearm throw, right and left ---------------------------------------------------------------------------
BM_READY = {
    "pelvis": {"at": (0.0, 0.0, -0.06), "rot": (-10, 6, 0)},
    "spine": (-2, 6, 0), "neck": (12, -6, 0),
    "clav_l": (0, 2), "clav_r": (0, 2),
    "foot_l": {"at": (-0.14, 0.16), "yaw": 10, "heel": 0},
    "foot_r": {"at": (0.16, -0.14), "yaw": 25, "heel": 0},
    "hand_r": {"at": (0.26, 0.16, 1.02), "dir": (0.1, 0.6, 0.8), "palm": (-1, 0, 0)},
    "hand_l": {"at": (-0.24, 0.16, 1.02), "dir": (-0.1, 0.6, 0.8), "palm": (1, 0, 0)},
}
_bm_keys = [
    K(BM_READY, 0.0),
    # sidearm: the throwing hand winds back at the waist (not up at the shoulder), the trunk tilts over to the throwing
    # side and the knees drop, so the arm travels flat through the release
    K(BM_READY, 0.2, "soft", pelvis={"at": (0.04, -0.06, -0.14), "rot": (-48, 2, 0)}, spine=(-24, 6, 8), neck=(60, -6, -6),
      clav_r=(2, -10), foot_l={"heel": 10},
      hand_r={"at": (0.48, -0.26, 1.04), "dir": (0.4, -0.6, 0.7), "palm": (0, 0, -1)},
      hand_l={"at": (-0.3, 0.42, 1.24), "dir": (-0.1, 0.6, 0.8), "palm": (1, 0, 0)}),
    K(BM_READY, 0.27, "in", foot_l={"at": (-0.14, 0.36), "lift": 0.07, "heel": 0},
      pelvis={"at": (0.02, 0.04, -0.14), "rot": (-30, 6, 0)}, spine=(-14, 8, 8),
      hand_r={"at": (0.52, -0.04, 1.06), "dir": (0.6, 0.2, 0.75), "palm": (0, 0, -1)}),
    K(BM_READY, 0.34, "whip", pelvis={"at": (0.0, 0.16, -0.15), "rot": (10, 12, 0)}, spine=(10, 12, 4), neck=(-18, -10, 0),
      clav_r=(-2, 14), foot_l={"at": (-0.14, 0.42), "lift": 0.0},
      hand_r={"at": (0.22, 0.62, 1.1), "dir": (-0.4, 0.4, 0.82), "palm": (0, 0, -1)},
      hand_l={"at": (-0.32, 0.05, 1.05), "dir": (-0.1, 0.6, 0.8), "palm": (1, 0, 0)}),
    K(BM_READY, 0.52, "out", pelvis={"at": (0.0, 0.2, -0.15), "rot": (24, 14, 0)}, spine=(16, 12, 0), neck=(-30, -10, 0),
      foot_l={"at": (-0.14, 0.42)}, foot_r={"heel": 24},
      hand_r={"at": (-0.24, 0.46, 1.0), "dir": (-0.6, 0.2, 0.75), "palm": (0, 0.4, -1)},
      hand_l={"at": (-0.3, 0.04, 1.02), "dir": (-0.1, 0.6, 0.8), "palm": (1, 0, 0)}),
    K(shifted(BM_READY, 0.16), 0.85, "inout", foot_l={"at": (-0.14, 0.42)}, foot_r={"at": (0.16, 0.0)}),
]
CLIPS["BM_Throw"] = {"root": "pelvis", "hits": [0.34], "keys": _bm_keys}
CLIPS["BM_ThrowL"] = {"root": "pelvis", "hits": [0.34], "keys": mirror(_bm_keys)}

# which hands hold which items, for looking at them in Blender (the game attaches its own)
PREVIEW = {"SP": {"r": ("blue_pike", "fist")}, "LA": {"r": ("blue_tourney_lance", "fist"), "l": ("tower_eagle", "shield")},
           "TH": {"r": ("great_morning_star", "fist")}, "DG": {"r": ("horned_dagger", "fist"), "l": ("horned_dagger", "fist")},
           "BW": {"l": ("recurve_bow", "bow")}, "BM": {"r": ("wooden_boomerang", "fist"), "l": ("wooden_boomerang", "fist")}}
# and on which body each family is made (bodies differ in build; the game corrects the two-handed grip per body)
BODY = {"SP": "dragoon_m1", "LA": "lancer_m1", "TH": "paladin_m1", "DG": "rogue_m1", "BW": "archer_f1", "BM": "boomerang_m1"}
