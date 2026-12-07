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
		"lance", "sword_board":
			return "Idle_Shield_Loop"
		"blade", "daggers", "two_hand", "spear":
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


func _fix_pelvis() -> void:
	if _pelvis < 0:
		return
	var p := skel.get_bone_pose_position(_pelvis)
	if p == _last_pelvis:
		return   # nothing new from the clips this frame: already fixed
	var fixed := pelvis_base + (p - pelvis_rest) * motion_scale
	skel.set_bone_pose_position(_pelvis, fixed)
	_last_pelvis = fixed
