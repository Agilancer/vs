# A monster from the bm Tripo roster (assets/monsters/<id>.glb, with its own clips: idle, walk, run, atk1..5, hit,
# death, roar). Rises out of its shrine, hunts you, swings, staggers, dies and sinks back into the ground.
class_name Enemy
extends CharacterBody3D

signal died(enemy: Enemy)

const GRAVITY := 22.0

var kind := ""
var info := {}
var boss := false
var model: Node3D
var ap: AnimationPlayer
var hp := 50.0
var max_hp := 50.0
var dmg := 8.0
var run_speed := 4.6
var walk_speed := 1.6
var reach := 1.8
var height := 1.8
var radius := 0.5
var state := "spawn"
var t := 0.0
var atk_clip := ""
var atk_len := 1.0
var atk_hit_at := 0.5
var atk_done := false
var atk_cd := 0.0
var home := Vector3.ZERO
var wander_to := Vector3.ZERO
var aggro := false
var knock := Vector3.ZERO
var stun := 0.0
var slow := 0.0
var hp_bar: MeshInstance3D
var clips := {}
var _cur := ""
var _spawn_y := 0.0
var _bar_t := 0.0
var foot_y := 0.0

static var bar_mat: ShaderMaterial


func setup(id: String, is_boss := false) -> void:
	kind = id
	boss = is_boss
	info = DB.monsters.get(id, {})
	height = float(info.get("height", 1.8)) * (1.0 if not boss else 1.25)
	clips = info.get("clips", {})
	collision_layer = 4
	collision_mask = 1 | 2
	model = DB.scene("res://assets/monsters/%s.glb" % id).instantiate()
	add_child(model)
	model.rotation.y = PI
	var aps := model.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0:
		ap = aps[0]
		for n in ap.get_animation_list():
			if n.begins_with("idle") or n.begins_with("walk") or n.begins_with("run") or n.begins_with("fly"):
				ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	_fit_height()
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var scale_k := height / 1.8
	var spider: bool = info.get("kind", "") == "spider"
	radius = clampf(0.35 * scale_k * (1.6 if spider else 1.0), 0.3, 1.4)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = radius
	cap.height = maxf(height * (0.6 if spider else 0.95), radius * 2.0 + 0.1)
	col.shape = cap
	col.position.y = cap.height * 0.5
	add_child(col)
	max_hp = 45.0 * pow(scale_k, 1.7) * (7.0 if boss else 1.0)
	if info.get("family", "") == "knight":
		max_hp *= 1.5
	hp = max_hp
	dmg = 7.0 * pow(scale_k, 1.1) * (1.6 if boss else 1.0)
	reach = 1.1 + height * 0.38 + (0.5 if spider else 0.0)
	run_speed = {"spider": 6.2}.get(info.get("kind", ""), 4.8) * (0.8 if height > 3.0 else 1.0) * randf_range(0.9, 1.1)
	walk_speed = 1.5
	home = global_position
	_build_bar()
	state = "spawn"
	t = 0.0
	_spawn_y = height * 1.05
	model.position.y = -_spawn_y
	_play("roar" if clips.has("roar") else "idle", 0.0)
	add_to_group("enemies")


func _fit_height() -> void:
	# measure the model standing at rest and scale it to the roster's height
	var lo := INF
	var hi := -INF
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var aabb: AABB = mi.mesh.get_aabb()
		var xf := _rel_xf(mi)
		for k in 8:
			var p: Vector3 = xf * aabb.get_endpoint(k)
			lo = minf(lo, p.y)
			hi = maxf(hi, p.y)
	if hi > lo:
		var s := height / (hi - lo)
		model.scale = Vector3.ONE * s
		foot_y = -lo * s
		model.position.y = foot_y


func _rel_xf(n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != model and cur is Node3D:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _build_bar() -> void:
	if bar_mat == null:
		bar_mat = ShaderMaterial.new()
		bar_mat.shader = load("res://shaders/hpbar.gdshader")
	hp_bar = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.1 if not boss else 2.4, 0.11 if not boss else 0.2)
	hp_bar.mesh = q
	hp_bar.material_override = bar_mat
	hp_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hp_bar.position.y = height + 0.35
	hp_bar.visible = boss
	add_child(hp_bar)
	hp_bar.set_instance_shader_parameter("bar_color", Color(0.9, 0.2, 0.1) if not boss else Color(0.75, 0.25, 0.95))


func _play(n: String, blend := 0.2, speed := 1.0, restart := false) -> void:
	if ap == null or not ap.has_animation(n):
		return
	if n == _cur and not restart:
		ap.speed_scale = speed
		return
	_cur = n
	ap.speed_scale = speed
	ap.play(n, blend)
	if restart:
		ap.seek(0.0, true)


func clip_len(n: String) -> float:
	return float(clips.get(n, 1.0))


func alive() -> bool:
	return state != "dead" and state != "gone"


func center() -> Vector3:
	return global_position + Vector3(0, height * 0.55, 0)


# ---- being hit -------------------------------------------------------------------------------------------------------------

func take_damage(amount: float, from: Vector3, knock_force := 3.0, col := Color(1, 0.9, 0.5), crit := false) -> void:
	if not alive() or state == "spawn":
		return
	hp -= amount
	aggro = true
	_bar_t = 6.0
	hp_bar.visible = true
	hp_bar.set_instance_shader_parameter("fill", clampf(hp / max_hp, 0.0, 1.0))
	FX.number(center() + Vector3(0, height * 0.4, 0), amount, Color(1, 0.35, 0.25) if crit else col, crit or amount > 30.0)
	FX.burst(center(), col, 10, 4.0)
	var away := global_position - from
	away.y = 0
	if away.length() > 0.01:
		knock = away.normalized() * knock_force * (0.35 if boss else 1.0)
	if hp <= 0.0:
		_die()
		return
	var heavy := amount > max_hp * 0.12 or knock_force > 5.0
	if (not boss and (state != "attack" or heavy)) or (boss and amount > max_hp * 0.08):
		state = "hurt"
		t = 0.0
		stun = maxf(stun, 0.35 if not heavy else 0.6)
		_play("hit" if randf() < 0.6 or not clips.has("hit2") else "hit2", 0.05, 1.4, true)


func stagger(seconds: float) -> void:
	if not alive():
		return
	stun = maxf(stun, seconds)
	state = "hurt"
	t = 0.0
	_play("hit", 0.05, 1.0, true)


func _die() -> void:
	state = "dead"
	t = 0.0
	hp_bar.visible = false
	collision_layer = 0
	collision_mask = 1
	_play("death" if randf() < 0.6 or not clips.has("death2") else "death2", 0.1, 1.0, true)
	FX.burst(center(), Color(0.6, 0.2, 0.9), 22, 6.0, 0.1, 0.7)
	remove_from_group("enemies")
	died.emit(self)


# ---- thinking ---------------------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	t += delta
	_bar_t -= delta
	if hp_bar.visible and _bar_t <= 0.0 and not boss:
		hp_bar.visible = false
	var player: Player = Player.inst
	match state:
		"spawn":
			model.position.y = lerpf(-_spawn_y, 0.0, smoothstep(0.0, 1.0, t / 1.3)) + _ground_offset()
			if t > 1.3:
				model.position.y = _ground_offset()
				state = "idle"
				t = 0.0
				aggro = true
			_gravity_move(delta, Vector3.ZERO)
			return
		"dead":
			_gravity_move(delta, Vector3.ZERO)
			if t > 3.2:
				model.position.y -= delta * 0.9
			if t > 5.5:
				state = "gone"
				queue_free()
			return
		"gone":
			return
	if stun > 0.0:
		stun -= delta
	slow = maxf(0.0, slow - delta)
	var to_p := Vector3.ZERO
	var dist := 1e9
	if player and player.alive() and not player.hidden():
		to_p = player.global_position - global_position
		to_p.y = 0
		dist = to_p.length()
		if dist < 32.0:
			aggro = true
	else:
		aggro = false
	atk_cd -= delta
	var want := Vector3.ZERO
	match state:
		"hurt":
			if stun <= 0.0:
				state = "chase" if aggro else "idle"
		"idle":
			_play(_pick("idle"), 0.3)
			if aggro:
				state = "chase"
			elif t > 4.0:
				wander_to = home + Vector3(randf_range(-8, 8), 0, randf_range(-8, 8))
				state = "wander"
				t = 0.0
		"wander":
			var d := wander_to - global_position
			d.y = 0
			if d.length() < 1.0 or t > 8.0:
				state = "idle"
				t = 0.0
			else:
				want = d.normalized() * walk_speed
				_play(_pick("walk"), 0.3)
			if aggro:
				state = "chase"
		"chase":
			if not aggro or dist > 70.0:
				state = "idle"
				t = 0.0
			elif dist < reach + player.radius() and atk_cd <= 0.0:
				_start_attack()
			else:
				var sp := run_speed * (0.45 if slow > 0.0 else 1.0)
				if dist < reach + player.radius():
					sp = 0.0
				want = to_p.normalized() * sp + _separation() * 2.0
				if want.length() > 0.2:
					_play(_pick("run"), 0.25, clampf(want.length() / run_speed, 0.6, 1.3))
				else:
					_play(_pick("idle"), 0.3)
		"attack":
			if t < atk_len * 0.4 and dist < 30.0:
				_face(to_p, delta * 8.0)
			if not atk_done and t >= atk_hit_at:
				atk_done = true
				if player and dist < reach + player.radius() + 0.7:
					var fwd := -global_transform.basis.z
					if fwd.dot(to_p.normalized()) > 0.2:
						player.take_damage(dmg * randf_range(0.85, 1.15), global_position, self)
			if t >= atk_len:
				state = "chase"
				t = 0.0
				atk_cd = randf_range(0.5, 1.4) * (1.5 if boss else 1.0)
	if want.length() > 0.1:
		_face(want, delta * 9.0)
	_gravity_move(delta, want)


func _ground_offset() -> float:
	return foot_y


func _pick(base: String) -> String:
	return base if clips.has(base) or ap == null or ap.has_animation(base) else "idle"


func _start_attack() -> void:
	var opts := []
	for n in ["atk1", "atk2", "atk3", "atk4"]:
		if clips.has(n) and float(clips[n]) < 3.2:
			opts.append(n)
	if opts.is_empty():
		opts = ["atk1"]
	atk_clip = opts[randi() % opts.size()]
	var rate := float(info.get("rate", 1.0)) * 1.15
	atk_len = clip_len(atk_clip) / rate
	atk_hit_at = atk_len * 0.42
	atk_done = false
	state = "attack"
	t = 0.0
	_play(atk_clip, 0.12, rate, true)


func _face(dir: Vector3, k: float) -> void:
	if dir.length() < 0.01:
		return
	var target_yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(k, 0.0, 1.0))


func _separation() -> Vector3:
	var push := Vector3.ZERO
	for e in get_tree().get_nodes_in_group("enemies"):
		if e == self:
			continue
		var d: Vector3 = global_position - e.global_position
		d.y = 0
		var r: float = radius + e.radius + 0.3
		var l := d.length()
		if l < r and l > 0.001:
			push += d / l * (r - l) / r
	return push


func _gravity_move(delta: float, want: Vector3) -> void:
	velocity.x = want.x + knock.x
	velocity.z = want.z + knock.z
	knock = knock.move_toward(Vector3.ZERO, delta * 14.0)
	if is_on_floor():
		velocity.y = -1.0
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()
	# never fall through the land
	var gy := World.inst.height_at(global_position.x, global_position.z)
	if global_position.y < gy - 0.5:
		global_position.y = gy
