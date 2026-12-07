# Builds the demo's attack clips in Blender and writes assets/data/authored_clips.json.
# In Blender:  exec(open(r"<project>/tools/anim/make_clips.py").read())   (set ONLY = ["SP_Lunge", ...] first to remake some)
import bpy, json, os, time
PROJ = r"C:\Godot\CLAUDE GODOT\BellmournARPG"
ns = {}
exec(open(os.path.join(PROJ, "tools", "anim", "bm_anim.py"), encoding="utf-8").read(), ns)
spec = {}
exec(open(os.path.join(PROJ, "tools", "anim", "clips_all.py"), encoding="utf-8").read(), spec)
only = globals().get("ONLY") or list(spec["CLIPS"].keys())
out_path = os.path.join(PROJ, "tools", "anim", "authored_clips.json")     # the poses (tools/build_anims.gd reads them)
meta_path = os.path.join(PROJ, "assets", "data", "authored_meta.json")    # what the game needs to know at run time
data = json.load(open(out_path, encoding="utf-8")) if os.path.exists(out_path) else {"fps": ns["FPS"], "clips": {}}
master = [b["name"] for b in ns["library"]()["skeleton"]]
families = []
for name in only:
    fam = name.split("_")[0]
    if fam not in families:
        families.append(fam)
report = []
t0 = time.time()
for fam in families:
    body = ns["Body"](spec["BODY"][fam])
    body.bring_in("BM_Anim")
    rig = ns["Rig"](body)
    for side, (item, kind) in spec["PREVIEW"].get(fam, {}).items():
        ns["preview_item"](rig, side, item, kind)
    for name in [n for n in only if n.split("_")[0] == fam]:
        clip = spec["CLIPS"][name]
        rig.slid = 0.0
        rig.pulled = 0.0
        last = rig.build(clip)
        res = rig.read(clip)
        ns["key_items"](rig, last)
        # how well the controls were met: hands and feet, worst miss over the clip
        miss = {}
        sc = bpy.context.scene
        for f in range(0, last + 1):
            sc.frame_set(f)
            for c in ("hand_l", "hand_r", "foot_l", "foot_r"):
                d = (body.pose_world(c).translation - (rig.arm.matrix_world @ rig.arm.pose.bones[c].matrix).translation).length
                tgt = rig.ctl[c].matrix_world.translation
                m = (rig.arm.matrix_world @ rig.arm.pose.bones[c].matrix).translation
                miss[c] = max(miss.get(c, 0.0), (m - tgt).length)
        n = last + 1
        # how much the left hand holds the right's item, frame by frame (the game seats it on the shaft by this much)
        on_l = [round(rig._on_weight("l", f)[0], 2) for f in range(n)]
        # how far the right hand draws the bowstring, frame by frame (1 at a key whose fingers draw, eased between)
        draw_r = None
        if rig.states[0]["hand_l"].get("item") == "bow":
            ks = [1.0 if st["hand_r"].get("fingers") == "draw" else 0.0 for st in rig.states]
            draw_r = []
            for f in range(n):
                v = ks[-1]
                for i in range(len(rig.frames) - 1):
                    if rig.frames[i] <= f <= rig.frames[i + 1]:
                        u = (f - rig.frames[i]) / max(1, rig.frames[i + 1] - rig.frames[i])
                        u = u * u * (3 - 2 * u)
                        v = ks[i] + (ks[i + 1] - ks[i]) * u
                        break
                draw_r.append(round(v, 2))
        tracks = {}
        for j in master:
            qs = [r[j] for r in res["rows"]]
            flat = []
            prev = None
            for q in qs:
                if prev is not None and q.dot(prev) < 0:
                    q = -q
                prev = q
                flat += [round(q.x, 5), round(q.y, 5), round(q.z, 5), round(q.w, 5)]
            still = all(abs(flat[i] - flat[i % 4]) < 2e-5 for i in range(len(flat)))
            tracks[j] = flat[:4] if still else flat
        pel = []
        for p in res["pelvis"]:
            pel += [round(p.x, 5), round(p.y, 5), round(p.z, 5)]
        data["clips"][name] = {"frames": n, "dur": (n - 1) / ns["FPS"], "loop": bool(clip.get("loop")),
                               "hits": clip.get("hits", []), "root": [round(r, 5) for r in res["root"]] if res["root"] else None,
                               "body": body.hero, "tracks": tracks, "pelvis": pel, "on_l": on_l if max(on_l) > 0 else None, "draw_r": draw_r}
        report.append((name, n, {k: round(v, 3) for k, v in miss.items()}, round(res["root"][-1], 3) if res["root"] else None, "out of reach at keys:", rig.reach, "slid", round(rig.slid, 2), "pulled in", rig.fitted, "between keys", round(rig.pulled, 3)))
json.dump(data, open(out_path, "w", encoding="utf-8"), separators=(",", ":"))
meta = {n: {k: c.get(k) for k in ("frames", "dur", "loop", "hits", "root", "body", "on_l", "draw_r")} for n, c in data["clips"].items()}
json.dump(meta, open(meta_path, "w", encoding="utf-8"), separators=(",", ":"))
for r in report:
    print(r)
print("wrote", out_path, os.path.getsize(out_path), "bytes in %.1f s" % (time.time() - t0))
bpy.app.driver_namespace["bm_rig"] = rig
# for looking: the mesh and the items only
rig.arm.hide_set(True)
for o in rig.coll.objects:
    if o.type == "EMPTY" and not o.name.startswith("item_"):
        o.hide_set(True)
bpy.app.driver_namespace["bm_ns"] = ns
