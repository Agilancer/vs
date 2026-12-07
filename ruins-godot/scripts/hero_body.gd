# One Bellmourn hero, put together the way the bm game does it: a body (assets/heroes/<id>.glb, split into six slot
# meshes by tools/split_heroes.py), any slot swapped for the same slot of another body of the same class and sex, the
# kit's weapon, off hand and back item held by the hands' grip from clips.json, and the shared hero clips played with
# the body's own pelvis height and motion scale (src/sim/anim.js solveFK: pelvis = base + (clip - rest) * scale).
class_name HeroBody
extends Node3D

const HERO_SHIELD := 1.15

var hero_id := ""
var cls := ""
var sex := ""
var style := "blade"
var height := 1.8
var motion_scale := 1.0
var pelvis_base := Vector3.ZERO
var pelvis_rest := Vector3.ZERO
var slot_src := {}
var items := {"main": "", "off": "", "back": "", "lute": ""}
var bow_string := ""

var model: Node3D
var skel: Skeleton3D
var anim: AnimationPlayer
var holders := {}      # "main", "off", "back", "lute" -> Node3D carrying that item's model
var cur := ""
var _pelvis := -1
var _last_pelvis := Vector3.INF
var _seat := 0.0          # how much the left hand is being seated on the right's shaft (eases in and out)
var _arm_l := PackedInt32Array()
var _string: Array = []   # a bow's string: two thin pieces, tip to nock to tip
var _nocked: MeshInstance3D   # the arrow on the string while it is drawn
var _tips: Array = []     # the bow's tips in its own frame
var _draw := 0.0


func build(id: String, slots: Dictionary = {}, gear: Dictionary = {}) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	holders.clear()
	cur = ""
	_last_pelvis = Vector3.INF
	hero_id = id
	var r: Dictionary = DB.roster[id]
	cls = r.cls
	sex = r.sex
	var b: Dictionary = DB.bodies[id]
	height = b.height
	motion_scale = b.motionScale
	pelvis_base = _v3(b.pelvisBase)
	pelvis_rest = _v3(b.pelvisRest)
	model = DB.scene("res://assets/heroes/%s.glb" % id).instantiate()
	model.rotation.y = PI   # bm bodies face +Z; in Godot forward is -Z
	add_child(model)
	skel = model.find_children("*", "Skeleton3D", true, false)[0]
	skel.name = "Skeleton3D"
	_pelvis = skel.find_bone("pelvis")
	_arm_l = PackedInt32Array([skel.find_bone("upperarm_l"), skel.find_bone("lowerarm_l"), skel.find_bone("hand_l")])
	for s in DB.SLOTS:
		slot_src[s] = id
	for m in _slot_meshes():
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for s in slots:
		if slots[s] != id:
			set_slot(s, slots[s])
	anim = AnimationPlayer.new()
	anim.name = "Anim"
	skel.get_parent().add_child(anim)
	anim.add_animation_library("", DB.anim_lib)
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var k: Dictionary = DB.kit[id]
	style = k.style
	bow_string = str(k.get("string", "")) if k.get("string") != null else ""
	items.main = str(k.main) if k.main != null else ""
	items.off = str(k.off) if k.off != null else ""
	items.back = str(k.back) if k.back != null else ""
	items.lute = str(k.get("lute", "")) if k.get("lute") != null else ""
	for g in gear:
		if g == "string":
			bow_string = gear[g]
		else:
			items[g] = gear[g]
	# stand at rest once, so the back items can be hung where the spine is
	play(idle_clip(), 0.0)
	anim.advance(0.0)
	_fix_pelvis()
	_attach_items()
	_make_string()


func _v3(a: Variant) -> Vector3:
	if a == null:
		return Vector3.ZERO
	return Vector3(a[0], a[1], a[2])


func _slot_meshes() -> Array:
	var out := []
	for n in skel.find_children("slot_*", "MeshInstance3D", true, false):
		out.append(n)
	return out


func _slot_mesh(s: String) -> MeshInstance3D:
	for n in _slot_meshes():
		if n.name == "slot_" + s:
			return n
	return null


## Wears another body's piece in this slot (same class and sex: its shape fits this skeleton).
func set_slot(s: String, donor: String) -> void:
	var old := _slot_mesh(s)
	if old:
		old.get_parent().remove_child(old)
		old.free()
	var d: Node3D = DB.scene("res://assets/heroes/%s.glb" % donor).instantiate()
	var dm: MeshInstance3D = null
	for n in d.find_children("slot_" + s, "MeshInstance3D", true, false):
		dm = n
	if dm == null:
		d.free()
		return
	dm.get_parent().remove_child(dm)
	d.free()
	dm.owner = null
	skel.add_child(dm)
	dm.name = "slot_" + s
	dm.skeleton = NodePath("..")
	dm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	slot_src[s] = donor


func idle_clip() -> String:
	match style:
		"lance":
			return "LA_Guard"        # the lance guard held: couched at the hip, the tower shield set on the left
		"sword_board":
			return "Idle_Shield_Loop"
		"spear":
			return "SP_Guard"        # the demo's own guard: pike low and level, left hand on the shaft
		"two_hand":
			return "TH_Guard"
		"blade", "daggers":
			return "Sword_Idle"
	return "Idle_Loop"


# ---- held things ---------------------------------------------------------------------------------------------------

func _attach(bone: String, xf: Transform3D, item: String, scale_by := 1.0) -> Node3D:
	if item == "":
		return null
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone
	skel.add_child(ba)
	var holder := Node3D.new()
	holder.transform = xf
	holder.scale = Vector3.ONE * scale_by
	ba.add_child(holder)
	var m: Node3D = DB.scene("res://assets/kit/%s.glb" % item).instantiate()
	holder.add_child(m)
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return holder


func _grip(side: String) -> Dictionary:
	var g: Dictionary = DB.grip[side]
	var k := _v3(g.knuckles)
	var f := _v3(g.fingers)
	var palm := _v3(g.palm)
	var mid := skel.find_bone("middle_01_" + side)
	var length := skel.get_bone_rest(mid).origin.length() if mid >= 0 else 0.1
	return {"k": k, "f": f, "palm": palm, "fist": f * length * 0.66 + palm * length * 0.3}


## A held item's frame in the hand: its shaft (+Y) through the fist, its face along the fingers (hero.js offQ/offT).
func _fist_xf(side: String) -> Transform3D:
	var g := _grip(side)
	var y: Vector3 = (g.k * 0.95 + g.f * 0.31).normalized()
	var z: Vector3 = (g.f - y * g.f.dot(y)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), g.fist)


## The bow in the left fist: limbs up through the fist, string back toward the archer (hero.js, style 'bow').
func _bow_xf() -> Transform3D:
	var g := _grip("l")
	var d: Vector3 = g.f
	var y: Vector3 = (g.k - d * g.k.dot(d)).normalized()
	var z: Vector3 = -d
	z = (z - y * z.dot(y)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), g.fist)


## A shield on the left forearm: upright along the thumb, its face out from the back of the hand.
func _arm_shield_xf() -> Transform3D:
	var g := _grip("l")
	var y: Vector3 = g.k.normalized()
	var z: Vector3 = -g.palm
	z = (z - y * z.dot(y)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), g.fist - g.palm * 0.07)


## Where a shield rides on the back: found once with the body at rest, then kept by the chest (hero.js backQ/backT).
func _back_xf(tower: bool, lute := false) -> Transform3D:
	var j := skel.find_bone("spine_03")
	var bone_model := _skel_to_model() * skel.get_bone_global_pose(j)
	var y := Vector3(0.12, 1, 0.05).normalized()
	var z := Vector3(0, 0.1, 1)
	z = (z - y * z.dot(y)).normalized()
	var at := Vector3(0.08, bone_model.origin.y - 0.22 * height / 1.8, -0.2 - (0.04 if tower else 0.0))
	if lute:
		y = Vector3(-0.55, 0.83, 0.05).normalized()
		z = Vector3(0, 0.05, 1)
		z = (z - y * z.dot(y)).normalized()
		at = Vector3(-0.02, bone_model.origin.y - 0.12 * height / 1.8, -0.31)
	return bone_model.affine_inverse() * Transform3D(Basis(y.cross(z), y, z), at)


## The skeleton's frame in the body's own (unrotated glTF) frame.
func _skel_to_model() -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node = skel
	while n != model and n is Node3D:
		xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf


func _attach_items() -> void:
	var main: String = items.main
	var off: String = items.off
	match style:
		"bow":
			holders.main = _attach("hand_l", _bow_xf(), main)
		"lance", "sword_board":
			holders.main = _attach("hand_r", _fist_xf("r"), main)
			holders.off = _attach("hand_l", _arm_shield_xf(), off, HERO_SHIELD)
		"daggers", "boomerang":
			holders.main = _attach("hand_r", _fist_xf("r"), main)
			holders.off = _attach("hand_l", _fist_xf("l"), off if off != "" else main)
		_:
			holders.main = _attach("hand_r", _fist_xf("r"), main)
	if items.back != "":
		var tower: bool = DB.props.get(items.back, {}).get("kind", "") == "tower"
		holders.back = _attach("spine_03", _back_xf(tower), items.back, HERO_SHIELD)
	if items.lute != "":
		holders.lute = _attach("spine_03", _back_xf(false, true), items.lute)


func show_item(which: String, on: bool) -> void:
	if holders.get(which):
		holders[which].visible = on


## World position of a hand's fist (for spawning arrows and thrown things).
func hand_pos(side: String) -> Vector3:
	var j := skel.find_bone("hand_" + side)
	return skel.global_transform * skel.get_bone_global_pose(j).origin


func bone_pos(bone: String) -> Vector3:
	var j := skel.find_bone(bone)
	return skel.global_transform * skel.get_bone_global_pose(j).origin


# ---- clips ---------------------------------------------------------------------------------------------------------

func play(clip: String, blend := 0.18, speed := 1.0, restart := false) -> void:
	if anim == null or not anim.has_animation(clip):
		return
	if clip == cur and not restart:
		anim.speed_scale = speed
		return
	cur = clip
	anim.speed_scale = speed
	anim.play(clip, blend)
	if restart:
		anim.seek(0.0, false)


func clip_len(clip: String) -> float:
	return DB.clip_dur(clip)


## A gait clip's playback rate for a ground speed (bm's stride data: the pace each loop was made for).
func gait_rate(clip: String, speed: float) -> float:
	var st: Variant = DB.clip_meta.get(clip, {}).get("stride")
	if st == null:
		return 1.0
	return clampf(speed / (float(st.pace) * motion_scale), 0.4, 2.2)


func _process(delta: float) -> void:
	if anim == null:
		return
	anim.advance(delta)
	_fix_pelvis()
	_seat_left_hand(delta)
	_update_string(delta)


## The bm bows come without their string (the bm game draws it, in the kit's string colour): two thin pieces from the
## tips to the nock, which the right hand pulls back while a clip draws (DB.clip_draw) and lets go at the loose.
func _make_string() -> void:
	_string.clear()
	_tips.clear()
	if style != "bow" or items.main == "" or not DB.props.get(items.main, {}).has("tips"):
		return
	for t in DB.props[items.main].tips:
		_tips.append(Vector3(t[0], t[1], t[2]))
	var col := Color(0.85, 0.8, 0.65)
	if DB.strings.has(bow_string):
		var c: Array = DB.strings[bow_string]
		col = Color(c[0], c[1], c[2])
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.6
	mat.emission_enabled = true
	mat.emission = col * 0.25
	for i in 2:
		var cm := CylinderMesh.new()
		cm.top_radius = 0.004
		cm.bottom_radius = 0.004
		cm.height = 1.0
		cm.radial_segments = 4
		cm.rings = 1
		cm.cap_top = false
		cm.cap_bottom = false
		var mi := MeshInstance3D.new()
		mi.mesh = cm
		mi.material_override = mat
		mi.top_level = true
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_string.append(mi)
	# the arrow on the string: a plain arrow (wooden shaft, steel head, three vanes), not the glowing shot
	_nocked = MeshInstance3D.new()
	_nocked.mesh = nocked_arrow_mesh()
	_nocked.top_level = true
	_nocked.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_nocked)
	_update_string(0.0)


## An arrow 0.8 m long along +Y, centred: nock end at -0.4, point at +0.4.
static func nocked_arrow_mesh() -> ArrayMesh:
	var am := ArrayMesh.new()
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.0055
	shaft.bottom_radius = 0.0055
	shaft.height = 0.74
	shaft.radial_segments = 6
	shaft.rings = 1
	var head := CylinderMesh.new()
	head.top_radius = 0.0
	head.bottom_radius = 0.013
	head.height = 0.07
	head.radial_segments = 6
	head.rings = 1
	var parts := [[shaft, Vector3(0, -0.03, 0), Color(0.46, 0.33, 0.2), 0.0, 0.8], [head, Vector3(0, 0.375, 0), Color(0.6, 0.62, 0.66), 0.8, 0.35]]
	for p in parts:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.append_from(p[0], 0, Transform3D(Basis(), p[1]))
		st.commit(am)
		var m := StandardMaterial3D.new()
		m.albedo_color = p[2]
		m.metallic = p[3]
		m.roughness = p[4]
		am.surface_set_material(am.get_surface_count() - 1, m)
	# the fletching: three vanes near the nock
	var fl := SurfaceTool.new()
	fl.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var o := Vector3(cos(i * TAU / 3.0), 0, sin(i * TAU / 3.0))
		var p0 := Vector3(0, -0.385, 0) + o * 0.005
		var p1 := Vector3(0, -0.36, 0) + o * 0.024
		var p2 := Vector3(0, -0.27, 0) + o * 0.016
		var p3 := Vector3(0, -0.24, 0) + o * 0.005
		for v in [p0, p1, p3, p1, p2, p3]:
			fl.set_normal(o.cross(Vector3.UP).normalized())
			fl.add_vertex(v)
	fl.commit(am)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.78, 0.74, 0.66)
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	fm.roughness = 0.9
	am.surface_set_material(am.get_surface_count() - 1, fm)
	return am


func _update_string(delta: float) -> void:
	if _string.is_empty() or not is_inside_tree():
		return
	var want := DB.clip_draw(cur, anim.current_animation_position) if anim.is_playing() else 0.0
	# the loose is a snap; taking the string up again is a draw
	_draw = want if want < _draw or delta <= 0.0 else move_toward(_draw, want, delta * 9.0)
	var sx := skel.global_transform
	var bow := sx * skel.get_bone_global_pose(skel.find_bone("hand_l")) * _bow_xf()
	var a: Vector3 = bow * _tips[0]
	var b: Vector3 = bow * _tips[1]
	var fist := (sx * skel.get_bone_global_pose(skel.find_bone("hand_r")) * _fist_xf("r")).origin
	var nock := ((a + b) * 0.5).lerp(fist, _draw)
	_piece(_string[0], a, nock)
	_piece(_string[1], nock, b)
	var shown: bool = holders.get("main") != null and holders.main.visible
	for p in _string:
		p.visible = shown
	# nocked from the string out past the bow hand while drawn; gone at the loose (the shot takes over)
	_nocked.visible = shown and _draw > 0.35
	if _nocked.visible:
		var d := (bow.origin - nock).normalized()
		_piece(_nocked, nock - d * 0.1, nock + d * 0.9)   # unit length on a 0.8 m shaft: nock to 0.8 m out


func _piece(mi: MeshInstance3D, p: Vector3, q: Vector3) -> void:
	var d := q - p
	var l := d.length()
	if l < 0.001:
		return
	var y := d / l
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	mi.global_transform = Transform3D(Basis(x, y * l, z), (p + q) * 0.5)


## The two-handed clips were keyed on one body of each class; on a body of other proportions the left fist comes off
## the shaft by a few centimetres. This puts it back: the fist goes to the nearest point on the right hand's item, the
## arm bends to reach it (the elbow stays on its side) and the hand keeps its turn.
func _seat_left_hand(delta: float) -> void:
	if style != "spear" and style != "two_hand":
		return
	var want := DB.clip_on_l(cur, anim.current_animation_position) if anim.is_playing() else 0.0
	_seat = move_toward(_seat, want, delta * 6.0)
	if _seat <= 0.001 or _arm_l[0] < 0:
		return
	var up := _arm_l[0]
	var lo := _arm_l[1]
	var hd := _arm_l[2]
	var gu := skel.get_bone_global_pose(up)
	var gl := skel.get_bone_global_pose(lo)
	var gh := skel.get_bone_global_pose(hd)
	var item := skel.get_bone_global_pose(skel.find_bone("hand_r")) * _fist_xf("r")
	var fist := (gh * _fist_xf("l")).origin
	var y := item.basis.y.normalized()
	var onto := item.origin + y * (fist - item.origin).dot(y)
	var miss := (onto - fist) * _seat
	if miss.length() < 0.002:
		return
	miss = miss.limit_length(0.25)
	var s := gu.origin
	var e := gl.origin
	var w := gh.origin
	var t := w + miss
	var a := (e - s).length()
	var b := (w - e).length()
	var c := clampf((t - s).length(), absf(a - b) + 0.001, a + b - 0.001)
	var u := (t - s).normalized()
	var side := (e - s) - u * (e - s).dot(u)
	if side.length() < 0.0001:
		return
	var v := side.normalized()
	var ca := clampf((a * a + c * c - b * b) / (2.0 * a * c), -1.0, 1.0)
	var e2 := s + (u * ca + v * sqrt(1.0 - ca * ca)) * a
	var t2 := s + u * c
	var r1 := Quaternion((e - s).normalized(), (e2 - s).normalized())
	var w1 := s + r1 * (w - s)
	var r2 := Quaternion((w1 - e2).normalized(), (t2 - e2).normalized())
	var up_new := Basis(r1) * gu.basis
	var lo_new := Basis(r2 * r1) * gl.basis
	var parent_up := skel.get_bone_parent(up)
	var pb := skel.get_bone_global_pose(parent_up).basis if parent_up >= 0 else Basis.IDENTITY
	skel.set_bone_pose_rotation(up, (pb.orthonormalized().inverse() * up_new.orthonormalized()).get_rotation_quaternion())
	skel.set_bone_pose_rotation(lo, (up_new.orthonormalized().inverse() * lo_new.orthonormalized()).get_rotation_quaternion())
	skel.set_bone_pose_rotation(hd, (lo_new.orthonormalized().inverse() * gh.basis.orthonormalized()).get_rotation_quaternion())


func _fix_pelvis() -> void:
	if _pelvis < 0:
		return
	var p := skel.get_bone_pose_position(_pelvis)
	if p == _last_pelvis:
		return   # nothing new from the clips this frame: already fixed
	var fixed := pelvis_base + (p - pelvis_rest) * motion_scale
	skel.set_bone_pose_position(_pelvis, fixed)
	_last_pelvis = fixed
