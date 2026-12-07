# Bellmourn hero clips (assets/data/clips.json + clips.bin, the bm repo's packed UAL clips) -> a Godot AnimationLibrary.
# Run: Godot --headless --path <project> --script res://tools/build_anims.gd
# Rotations: int16 quaternions per joint per frame (a "still" track has one frame). The pelvis's place is a float track,
# in master units; each body fixes it to its own proportions at run time (scripts/hero_body.gd).
extends SceneTree

func _init() -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/clips.json"))
	var bin := FileAccess.get_file_as_bytes("res://assets/data/clips.bin")
	var fps: float = meta.fps
	var skel: Array = meta.skeleton
	var pel_off: int = int(meta.pelvisByteOffset)
	var lib := AnimationLibrary.new()
	var count := 0
	for clip_name in meta.clips:
		var c: Dictionary = meta.clips[clip_name]
		var frames: int = int(c.frames)
		var dur: float = c.dur
		var anim := Animation.new()
		anim.length = dur
		anim.loop_mode = Animation.LOOP_LINEAR if c.loop else Animation.LOOP_NONE
		var dt: float = dur / maxf(1.0, float(frames - 1))
		for tr in c.tracks:
			var j: int = int(tr[0])
			var off: int = int(tr[1])
			var still: bool = int(tr[2]) == 1
			var t := anim.add_track(Animation.TYPE_ROTATION_3D)
			anim.track_set_path(t, NodePath("Skeleton3D:" + str(skel[j].name)))
			anim.track_set_interpolation_type(t, Animation.INTERPOLATION_LINEAR)
			var n: int = 1 if still else frames
			var prev := Quaternion.IDENTITY
			for i in n:
				var b := (off + i * 4) * 2
				var q := Quaternion(bin.decode_s16(b) / 32767.0, bin.decode_s16(b + 2) / 32767.0, bin.decode_s16(b + 4) / 32767.0, bin.decode_s16(b + 6) / 32767.0).normalized()
				if i > 0 and q.dot(prev) < 0.0:
					q = -q
				prev = q
				anim.rotation_track_insert_key(t, i * dt, q)
		var pt := anim.add_track(Animation.TYPE_POSITION_3D)
		anim.track_set_path(pt, NodePath("Skeleton3D:pelvis"))
		var p0: int = int(c.pelvis)
		for i in frames:
			var b := pel_off + (p0 + i * 3) * 4
			anim.position_track_insert_key(pt, i * dt, Vector3(bin.decode_float(b), bin.decode_float(b + 4), bin.decode_float(b + 8)))
		lib.add_animation(clip_name, anim)
		count += 1
	var err := ResourceSaver.save(lib, "res://assets/anims/hero_anims.res", ResourceSaver.FLAG_COMPRESS)
	print("built %d clips, save err %d" % [count, err])
	quit()
