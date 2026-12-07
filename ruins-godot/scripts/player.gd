# You: one of the Bellmourn heroes in third person. Moves on the hero clips (bm gaits matched to your speed), fights with
# the blows the bm game gives each style (src/sim/hero.js BLOWS: clip, rate, hit frames, damage, reach, knock), and has
# four of the class's moves (src/core/heroes.js MOVES) on Q, E, R and F. Spears, lances, mauls, daggers, bows and
# boomerangs fight on the demo's own clips (tools/anim, keyed in Blender): their hit times come with the clip (a blow
# without "hit" takes them from DB.clip_hits), and a clip with root motion carries the hero forward as it steps.
class_name Player
extends CharacterBody3D

static var inst: Player

const GRAVITY := 22.0
const RUN := 5.8
const SPRINT := 8.6
const JUMP := 8.2
const DMG_SCALE := 2.3

# (src/sim/hero.js BLOWS, damage before DMG_SCALE)
const BLOWS := {
	# the maul: a flat sweep right to left, up from low on the left, then over the top with a step (each flows into the next)
	# (the sweep is cut at its follow-through, which is where the rising blow starts)
	"two_hand": [{"clip": "TH_Sweep", "rate": 1.0, "dmg": 15, "reach": 2.5, "end": 0.64, "knock": 4, "lead": -1.0, "roll": 0.0, "trail_r": 1.7},
		{"clip": "TH_Rising", "rate": 1.0, "dmg": 15, "reach": 2.4, "end": 0.85, "knock": 5, "vertical": true, "lead": -1.0, "roll": 0.5, "trail_r": 1.45},
		{"clip": "TH_Overhead", "rate": 0.95, "dmg": 21, "reach": 2.7, "knock": 7, "arc": 80.0, "vertical": true, "trail_r": 1.9}],
	"sword_board": [{"clip": "L_Chop", "rate": 1.5, "hit": [0.5], "dmg": 10, "reach": 2.1, "end": 0.78},
		{"clip": "LP_Overhand_cleaver_downward_ch", "rate": 1.9, "hit": [0.27], "dmg": 10, "reach": 2.1, "end": 0.45},
		{"clip": "L_ShieldJab", "rate": 1.1, "hit": [0.55], "dmg": 6, "reach": 1.5, "knock": 4}],
	# the lance: couched thrust from behind the board, a bash with the board, a thrust driven down over the top
	"lance": [{"clip": "LA_Thrust", "rate": 1.0, "dmg": 14, "reach": 3.3, "thrust": true, "end": 0.9, "trail_r": 3.0},
		{"clip": "LA_Bash", "rate": 1.0, "dmg": 7, "reach": 1.9, "knock": 5, "end": 0.86, "trail": false},
		{"clip": "LA_Overhand", "rate": 1.05, "dmg": 12, "reach": 3.1, "thrust": true, "end": 0.9, "trail_r": 2.8}],
	# twin daggers: a cut, a backhand cut the other way, then a stepping stab
	"daggers": [{"clip": "DG_Slash", "rate": 1.0, "dmg": 6, "reach": 1.7, "end": 0.9, "lead": -1.0, "roll": -0.25, "trail_r": 1.0},
		{"clip": "DG_Backhand", "rate": 1.0, "dmg": 7, "reach": 1.7, "end": 0.9, "lead": 1.0, "roll": 0.25, "trail_r": 1.0},
		{"clip": "DG_Stab", "rate": 1.0, "dmg": 9, "reach": 1.9, "thrust": true, "knock": 3, "trail_r": 1.1}],
	# the spear: a quick jab, a sweep of the shaft, then the lunge (a long step in behind the point)
	"spear": [{"clip": "SP_Jab", "rate": 1.0, "dmg": 11, "reach": 3.0, "thrust": true, "end": 0.85, "trail_r": 2.2},
		{"clip": "SP_Sweep", "rate": 1.05, "dmg": 12, "reach": 2.9, "end": 0.85, "knock": 4, "lead": -1.0, "roll": 0.0, "trail_r": 2.2},
		{"clip": "SP_Lunge", "rate": 0.95, "dmg": 18, "reach": 3.6, "thrust": true, "knock": 6, "trail_r": 2.6}],
	"boomerang": [{"clip": "Punch_Jab", "rate": 1.15, "hit": [0.4], "dmg": 6, "reach": 1.5},
		{"clip": "L_SnapKick", "rate": 1.1, "hit": [0.6], "dmg": 6, "reach": 1.7, "knock": 5}],
	"blade": [{"clip": "Sword_Regular_A", "rate": 0.85, "hit": [0.55], "dmg": 9, "reach": 2.1},
		{"clip": "Sword_Regular_B", "rate": 0.85, "hit": [0.48], "dmg": 9, "reach": 2.0},
		{"clip": "L_Slash", "rate": 1.1, "hit": [0.65], "dmg": 10, "reach": 2.1}],
	"bow": [{"clip": "L_SnapKick", "rate": 1.1, "hit": [0.6], "dmg": 5, "reach": 1.7, "knock": 6}],
	"ninja": [{"clip": "L_SnapKick", "rate": 1.15, "hit": [0.6], "dmg": 8, "reach": 1.8, "knock": 4},
		{"clip": "DG_Slash", "rate": 1.15, "dmg": 6, "reach": 1.7, "end": 0.9, "lead": -1.0, "roll": -0.25, "trail_r": 1.0},
		{"clip": "DG_Backhand", "rate": 1.15, "dmg": 7, "reach": 1.7, "end": 0.9, "lead": 1.0, "roll": 0.25, "trail_r": 1.0},
		{"clip": "LP_front_kick_01", "rate": 1.1, "hit": [0.45], "dmg": 8, "reach": 1.8, "knock": 3}],
}
const HP := {"paladin": 170, "lancer": 180, "archer": 120, "rogue": 125, "ninja": 120, "dragoon": 150, "boomerang": 135, "bard": 130}
const SKILLS := {
	"paladin": [{"key": "Q", "name": "Hammer Throw", "cd": 3.5}, {"key": "E", "name": "Blessed Hammers", "cd": 9.0}, {"key": "R", "name": "Consecration", "cd": 12.0}, {"key": "F", "name": "Holy Light", "cd": 16.0}],
	"lancer": [{"key": "Q", "name": "Charge", "cd": 6.0}, {"key": "E", "name": "Shield Wall", "cd": 14.0}, {"key": "R", "name": "Shield Bash", "cd": 5.0}, {"key": "F", "name": "Lance Thrust", "cd": 3.0}],
	"archer": [{"key": "Q", "name": "Volley", "cd": 4.5}, {"key": "E", "name": "Rain of Arrows", "cd": 11.0}, {"key": "R", "name": "Kite", "cd": 6.0}, {"key": "F", "name": "Snap Kick", "cd": 2.0}],
	"rogue": [{"key": "Q", "name": "Flurry", "cd": 6.0}, {"key": "E", "name": "Vanish", "cd": 14.0}, {"key": "R", "name": "Backstab", "cd": 7.0}, {"key": "F", "name": "Fan of Knives", "cd": 7.0}],
	"ninja": [{"key": "Q", "name": "Throwing Stars", "cd": 2.0}, {"key": "E", "name": "Shadow Step", "cd": 5.0}, {"key": "R", "name": "Leaping Kick", "cd": 7.0}, {"key": "F", "name": "Ninja Flurry", "cd": 9.0}],
	"dragoon": [{"key": "Q", "name": "Jump", "cd": 8.0}, {"key": "E", "name": "Spear Barrage", "cd": 6.0}, {"key": "R", "name": "Sweep", "cd": 5.0}, {"key": "F", "name": "Spear Throw", "cd": 4.0}],
	"boomerang": [{"key": "Q", "name": "Double Throw", "cd": 4.5}, {"key": "E", "name": "Boomerang Storm", "cd": 12.0}, {"key": "R", "name": "Ricochet", "cd": 6.0}, {"key": "F", "name": "Snap Kick", "cd": 2.0}],
	"bard": [{"key": "Q", "name": "War Song", "cd": 16.0}, {"key": "E", "name": "Marching Song", "cd": 16.0}, {"key": "R", "name": "Mending Song", "cd": 18.0}, {"key": "F", "name": "Discord", "cd": 6.0}],
}

var body: HeroBody
var cls := ""
var style := ""
var hp := 100.0
var max_hp := 100.0
var kills := 0
var cds := {}
var buffs := {}           # name -> seconds left
var state := "free"       # free, act, dead, air_skill
var act := {}
var queued := false
var combo := 0
var combo_t := 0.0
var aim_forward := false   # throw and shoot straight ahead when no foe is near, not where the camera looks
var yaw := 0.0
var invuln := 0.0
var blocking := false
var aiming := false
var flinch := 0.0
var dead_t := 0.0
var hurt_flash := 0.0
var shake := 0.0
var out_main := false     # a boomerang (or the spear) is away from the hand
var out_off := false
var air_skill := {}
# from the touch controls (scripts/touch.gd)
var touch_move := Vector2.ZERO
var touch_sprint := false
var touch_guard := false

# camera
var pivot: Node3D
var spring: SpringArm3D
var cam: Camera3D
var cam_yaw := 0.0
var cam_pitch := -0.22
var cam_dist := 4.8
var mouse_sens := 0.0026
var _consec: Array = []
var _asked_lock := false   # asked the browser for the mouse once; if it said no, play on without it


func _init() -> void:
	inst = self


func setup(id: String, slots: Dictionary, gear: Dictionary) -> void:
	collision_layer = 2
	collision_mask = 1 | 4
	floor_snap_length = 0.5
	floor_max_angle = deg_to_rad(50)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.75
	cs.shape = cap
	cs.position.y = 0.875
	add_child(cs)
	body = HeroBody.new()
	add_child(body)
	body.build(id, slots, gear)
	cls = body.cls
	style = body.style
	max_hp = HP.get(cls, 130)
	hp = max_hp
	for s in SKILLS[cls]:
		cds[s.key] = 0.0
	pivot = Node3D.new()
	pivot.name = "CamPivot"
	pivot.top_level = true
	add_child(pivot)
	spring = SpringArm3D.new()
	spring.collision_mask = 1
	spring.spring_length = cam_dist
	spring.margin = 0.2
	var sph := SphereShape3D.new()
	sph.radius = 0.25
	spring.shape = sph
	pivot.add_child(spring)
	cam = Camera3D.new()
	cam.fov = 70.0
	cam.far = 900.0
	spring.add_child(cam)
	cam.current = true
	body.rotation.y = yaw


## A finger dragged across the screen turns the camera.
func look(rel: Vector2) -> void:
	var k := 0.0062 * (0.6 if aiming else 1.0)
	cam_yaw -= rel.x * k
	cam_pitch = clampf(cam_pitch - rel.y * k * 0.75, -1.25, 0.75)


func alive() -> bool:
	return state != "dead"


func hidden() -> bool:
	return buffs.has("vanish")


func radius() -> float:
	return 0.38


func forward() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


func cam_forward() -> Vector3:
	return Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))


# ---- input --------------------------------------------------------------------------------------------------------------------

func _unhandled_input(ev: InputEvent) -> void:
	if not Main.playing or Main.paused:
		return
	if TouchControls.active and (ev is InputEventMouseButton or ev is InputEventMouseMotion):
		return   # fingers drive the hero through the touch controls
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED   # the first click takes the mouse back
		if not _asked_lock:
			_asked_lock = true
			return
	if ev is InputEventMouseMotion and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and ev.button_mask != 0:
		look(ev.relative * 0.45)   # no mouse lock (a framed page): drag with a button held to look
	elif ev is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var k := mouse_sens * (0.55 if aiming else 1.0)
		cam_yaw -= ev.relative.x * k
		cam_pitch = clampf(cam_pitch - ev.relative.y * k, -1.25, 0.75)
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_dist = clampf(cam_dist - 0.5, 2.2, 10.0)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_dist = clampf(cam_dist + 0.5, 2.2, 10.0)
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			attack()
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.physical_keycode:
			KEY_Q:
				use_skill("Q")
			KEY_E:
				use_skill("E")
			KEY_R:
				use_skill("R")
			KEY_F:
				use_skill("F")
			KEY_CTRL, KEY_C:
				dodge()
			KEY_SPACE:
				jump()


# ---- the frame ------------------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not Main.playing:
		return
	for k in cds:
		cds[k] = maxf(0.0, cds[k] - delta)
	for b in buffs.keys():
		buffs[b] -= delta
		if buffs[b] <= 0.0:
			_buff_end(b)
			buffs.erase(b)
	invuln = maxf(0.0, invuln - delta)
	flinch = maxf(0.0, flinch - delta)
	hurt_flash = maxf(0.0, hurt_flash - delta)
	combo_t -= delta
	if combo_t <= 0.0:
		combo = 0
	_tick_consecration(delta)
	if buffs.has("mending"):
		heal(max_hp * 0.07 * delta, false)

	var input := Vector2.ZERO
	if not Main.paused:
		input = Input.get_vector("left", "right", "forward", "back")
		if touch_move.length() > input.length():
			input = touch_move
	var fwd := cam_forward()
	var right := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
	var wish := (right * input.x - fwd * input.y)
	if wish.length() > 1.0:
		wish = wish.normalized()
	var guard := touch_guard or (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and not TouchControls.active)
	aiming = style == "bow" and guard and state != "dead" and not Main.paused
	blocking = style != "bow" and guard and state == "free" and is_on_floor() and not Main.paused

	match state:
		"dead":
			dead_t += delta
			velocity.x = 0
			velocity.z = 0
			if dead_t > 3.5:
				_respawn()
		"act":
			_tick_act(delta, wish)
		"air_skill":
			_tick_air_skill(delta)
		_:
			_tick_free(delta, wish)

	if state != "air_skill":
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		move_and_slide()
	var gy := World.inst.height_at(global_position.x, global_position.z)
	if global_position.y < gy - 1.0:
		global_position.y = gy
		velocity.y = 0
	body.rotation.y = lerp_angle(body.rotation.y, yaw, clampf(delta * 14.0, 0.0, 1.0))
	World.inst.follow(global_position)


func _process(delta: float) -> void:
	if pivot == null:
		return
	var target_dist := cam_dist * (0.55 if aiming else 1.0)
	spring.spring_length = lerpf(spring.spring_length, target_dist, clampf(delta * 8.0, 0.0, 1.0))
	var shoulder := 0.55 if aiming else 0.35
	var head := global_position + Vector3(0, 1.65, 0)
	pivot.global_position = pivot.global_position.lerp(head, clampf(delta * 18.0, 0.0, 1.0)) if pivot.global_position.distance_to(head) < 6.0 else head
	pivot.rotation = Vector3(cam_pitch, cam_yaw, 0)
	spring.position = Vector3(shoulder, 0, 0)
	cam.fov = lerpf(cam.fov, 58.0 if aiming else 70.0, clampf(delta * 8.0, 0.0, 1.0))
	if shake > 0.0:
		shake = maxf(0.0, shake - delta * 3.0)
		cam.h_offset = randf_range(-1, 1) * shake * 0.12
		cam.v_offset = randf_range(-1, 1) * shake * 0.12
	else:
		cam.h_offset = 0.0
		cam.v_offset = 0.0


func _tick_free(delta: float, wish: Vector3) -> void:
	var sprint := (Input.is_key_pressed(KEY_SHIFT) or touch_sprint) and not aiming and not blocking
	var sp := (SPRINT if sprint else RUN) * _speed_mult()
	if aiming:
		sp = 2.6
	if blocking:
		sp = 2.0
	var target := wish * sp
	var acc := 40.0 if is_on_floor() else 8.0
	velocity.x = move_toward(velocity.x, target.x, acc * delta)
	velocity.z = move_toward(velocity.z, target.z, acc * delta)
	var flat := Vector2(velocity.x, velocity.z).length()
	if aiming:
		yaw = cam_yaw
	elif wish.length() > 0.1:
		yaw = atan2(-wish.x, -wish.z)
	if not is_on_floor():
		body.play("Jump_Loop", 0.25)
	elif blocking:
		body.play("Sword_Block" if style == "two_hand" else "Idle_Shield_Loop", 0.15)
		if flat > 0.3:
			yaw = cam_yaw
	elif aiming:
		body.play("BW_Aim", 0.15)   # the bow up and drawn
	elif flat > 0.4:
		var clip := "A_sprint" if sprint and flat > RUN + 0.5 else ("A_run" if flat > 3.2 else "A_jog")
		body.play(clip, 0.2, body.gait_rate(clip, flat))
	elif flinch > 0.0:
		pass
	else:
		body.play(body.idle_clip(), 0.25)


func _speed_mult() -> float:
	var m := 1.0
	if buffs.has("march"):
		m *= 1.35
	if buffs.has("kite"):
		m *= 1.4
	return m


func _dmg_mult() -> float:
	var m := DMG_SCALE
	if buffs.has("war"):
		m *= 1.4
	return m


# ---- actions: a clip with timed events ----------------------------------------------------------------------------------------

## clip at rate, played from "from" to "end" (fractions of it); events: [[fraction of that, Callable]]; lunge: m/s
## forward while it plays. A clip with root motion (DB.clip_root) also carries the hero forward as its body steps.
func start_act(clip: String, rate: float, events: Array, opts := {}) -> void:
	var from: float = float(opts.get("from", 0.0))
	var dur: float = body.clip_len(clip) / rate * (float(opts.get("end", 1.0)) - from)
	act = {"clip": clip, "t": 0.0, "dur": dur, "events": events, "fired": [], "lunge": float(opts.get("lunge", 0.0)),
		"rate": rate, "clip_t0": body.clip_len(clip) * from, "root_was": DB.clip_root(clip, body.clip_len(clip) * from),
		"lunge_until": float(opts.get("lunge_until", 0.5)), "move": float(opts.get("move", 0.0)), "on_end": opts.get("on_end"), "combo": opts.get("combo", false),
		"dir": opts.get("dir", Vector3.ZERO), "speed": float(opts.get("speed", 0.0))}
	state = "act"
	body.play(clip, float(opts.get("blend", 0.08)), rate, true)
	if from > 0.0:
		body.anim.seek(body.clip_len(clip) * from, true)


func _tick_act(delta: float, wish: Vector3) -> void:
	act.t += delta
	var u: float = act.t / maxf(0.01, act.dur)
	for i in act.events.size():
		if i in act.fired:
			continue
		if u >= act.events[i][0]:
			act.fired.append(i)
			act.events[i][1].call()
	var v := Vector3.ZERO
	if act.speed > 0.0:
		v = act.dir * act.speed
	elif act.lunge > 0.0 and u < act.lunge_until:
		v = forward() * act.lunge * (1.0 - u / act.lunge_until)
	# root motion: the clip's own way forward, at this body's size
	var root_now := DB.clip_root(act.clip, act.clip_t0 + act.t * act.rate)
	if delta > 0.0 and act.speed <= 0.0:
		v += forward() * (root_now - act.root_was) * body.motion_scale / delta
	act.root_was = root_now
	if act.move > 0.0:
		v += wish * act.move
	velocity.x = v.x
	velocity.z = v.z
	if act.t >= act.dur:
		var cb = act.on_end
		state = "free"
		act = {}
		if cb is Callable and cb.is_valid():
			cb.call()
		if queued and state == "free":
			queued = false
			attack()


# ---- the basic attack -----------------------------------------------------------------------------------------------------------

func attack() -> void:
	if state == "dead" or Main.paused:
		return
	if state == "act":
		if act.get("combo", false) and act.t > act.dur * 0.35:
			queued = true
		return
	if state != "free":
		return
	if style == "bow":
		_shoot_arrow()
		return
	if style == "boomerang":
		var near := _nearest_enemy(2.4, 80.0)
		if near == null and (not out_main or not out_off):
			_throw_boomerang()
			return
	var blows: Array = BLOWS.ninja if cls == "ninja" else BLOWS.get(style, BLOWS.blade)
	var b: Dictionary = blows[combo % blows.size()]
	combo += 1
	combo_t = 1.4
	_face_target(float(b.reach) + 2.5)
	var events := []
	var from := float(b.get("from", 0.0))
	var end := float(b.get("end", 1.0))
	for h in (b.hit if b.has("hit") else DB.clip_hits(b.clip)):
		events.append([(float(h) - from) / (end - from), _melee.bind(b)])
	# a clip that steps on its own (root motion) needs no extra push; the old clips get the bm lunge
	var lunge := 0.0 if DB.clip_meta.get(b.clip, {}).get("root") != null else 3.0
	start_act(b.clip, float(b.rate) * (1.15 if buffs.has("war") else 1.0), events, {"end": end, "from": from, "lunge": lunge, "combo": true})


func _melee(b: Dictionary) -> void:
	var reach: float = b.reach
	var thrust: bool = b.get("thrust", false)
	var arc: float = float(b.get("arc", 50.0 if thrust else 150.0))
	var dmg: float = float(b.dmg) * _dmg_mult()
	var crit := false
	if buffs.has("vanish"):
		dmg *= 3.0
		crit = true
		_break_vanish()
	var n := _hit_arc(reach, arc, dmg, float(b.get("knock", 2.5)), _class_color(), crit)
	# the trail follows the blow: a streak for a thrust, a standing arc for an overhead, otherwise a band swept the way the
	# blow went ("lead": the side it finished on) and tilted the way it travelled ("roll": the right side down if > 0)
	var xf := Transform3D(Basis(Vector3.UP, yaw), global_position + Vector3(0, 1.1, 0))
	var tr := float(b.get("trail_r", reach))   # the weapon head's own radius, not the blow's reach
	if not b.get("trail", true):
		pass
	elif thrust:
		FX.slash(xf.translated_local(Vector3(0, 0.05, 0)), _class_color(), tr, 0.0, 0.14, true)
	elif b.get("vertical", false):
		var up := xf.translated_local(Vector3(0, 0.25, 0)).rotated_local(Vector3.FORWARD, float(b.get("roll", 0.0)))
		FX.slash(up, _class_color(), tr, arc, 0.18, false, float(b.get("lead", 1.0)), true)
	else:
		var roll := float(b.get("roll", randf_range(-0.15, 0.15)))
		FX.slash(xf.rotated_local(Vector3.FORWARD, roll), _class_color(), tr, arc * 0.75, 0.16, false, float(b.get("lead", 1.0)))
	if n > 0:
		shake = 0.5


## Every enemy within reach of you and inside the arc in front: hit. Returns how many.
func _hit_arc(reach: float, arc_deg: float, dmg: float, knock: float, col: Color, crit := false, center := Vector3.INF) -> int:
	var c := global_position if center == Vector3.INF else center
	var f := forward()
	var n := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		var en := e as Enemy
		if not en.alive():
			continue
		var to := en.global_position - c
		to.y = 0
		var d := to.length() - en.radius
		if d > reach:
			continue
		if arc_deg < 359.0 and to.length() > 0.5 and rad_to_deg(f.angle_to(to)) > arc_deg * 0.5:
			continue
		en.take_damage(dmg * randf_range(0.9, 1.1), c, knock, col, crit)
		n += 1
	return n


func _nearest_enemy(max_d: float, arc_deg := 360.0, from := Vector3.INF) -> Enemy:
	var c := global_position if from == Vector3.INF else from
	var best: Enemy = null
	var bd := max_d
	var f := cam_forward()
	for e in get_tree().get_nodes_in_group("enemies"):
		var en := e as Enemy
		if not en.alive():
			continue
		var to := en.global_position - c
		to.y = 0
		var d := to.length()
		if d < bd and (arc_deg >= 359.0 or rad_to_deg(f.angle_to(to)) < arc_deg * 0.5):
			bd = d
			best = en
	return best


func _face_target(r: float) -> void:
	var e := _nearest_enemy(r, 360.0 if TouchControls.active else 120.0)
	if e:
		var to := e.global_position - global_position
		yaw = atan2(-to.x, -to.z)
	else:
		yaw = cam_yaw
	body.rotation.y = yaw


## Where the crosshair points: the first thing the camera's centre ray meets.
func aim_point(max_d := 120.0) -> Vector3:
	var from := cam.global_position
	var dir := -cam.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * max_d, 1 | 4)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		return hit.position
	return from + dir * max_d


func _class_color() -> Color:
	return DB.CLASS_INFO[cls].color


# ---- dodging, jumping, being hurt ------------------------------------------------------------------------------------------------

func dodge() -> void:
	if state != "free" or not is_on_floor():
		return
	var input := Input.get_vector("left", "right", "forward", "back")
	if touch_move.length() > input.length():
		input = touch_move
	var d := forward()
	if input.length() > 0.1:
		var right := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
		d = (right * input.x - cam_forward() * input.y).normalized()
	yaw = atan2(-d.x, -d.z)
	body.rotation.y = yaw
	invuln = 0.45
	start_act("Roll", 1.35, [], {"dir": d, "speed": 8.5, "end": 0.85})


func jump() -> void:
	if state == "free" and is_on_floor():
		velocity.y = JUMP
		body.play("Jump_Start", 0.08, 1.6, true)


func take_damage(amount: float, from: Vector3, _src = null) -> void:
	if state == "dead" or invuln > 0.0 or state == "air_skill":
		return
	var to := from - global_position
	to.y = 0
	var facing := forward().dot(to.normalized()) > 0.1
	var dr := 0.0
	if blocking and facing:
		dr = 0.75 if style in ["lance", "sword_board"] else 0.6
		FX.burst(global_position + Vector3(0, 1.2, 0) + to.normalized() * 0.6, Color(0.9, 0.9, 1.0), 8, 3.0)
	if buffs.has("wall"):
		dr = maxf(dr, 0.75)
	amount *= (1.0 - dr)
	hp -= amount
	hurt_flash = 0.35
	FX.number(global_position + Vector3(0, 2.0, 0), amount, Color(1, 0.3, 0.3))
	if hp <= 0.0:
		_die()
		return
	if state == "free" and not blocking and amount > 4.0:
		flinch = 0.3
		body.play("Hit_Chest", 0.05, 1.0, true)


func heal(amount: float, show := true) -> void:
	if state == "dead":
		return
	var before := hp
	hp = minf(max_hp, hp + amount)
	if show and hp - before > 1.0:
		FX.text(global_position + Vector3(0, 2.1, 0), "+%d" % int(hp - before), Color(0.4, 1, 0.5))


func _die() -> void:
	hp = 0.0
	state = "dead"
	dead_t = 0.0
	act = {}
	body.play("Death01", 0.1, 1.0, true)
	if buffs.has("vanish"):
		_break_vanish()


func _respawn() -> void:
	state = "free"
	hp = max_hp
	global_position = World.START + Vector3(0, World.inst.height_at(World.START.x, World.START.z) + 0.5, 0)
	velocity = Vector3.ZERO
	invuln = 2.0
	yaw = 0.0
	cam_yaw = 0.0
	FX.pillar(global_position, Color(1, 0.95, 0.7), 6.0, 1.0, 1.0)


# ---- skills -------------------------------------------------------------------------------------------------------------------

func use_skill(key: String) -> void:
	if state != "free" or Main.paused:
		return
	if cds.get(key, 1.0) > 0.0:
		return
	var s: Dictionary = {}
	for k in SKILLS[cls]:
		if k.key == key:
			s = k
	if s.is_empty():
		return
	var fn: String = "_sk_" + s.name.to_lower().replace(" ", "_").replace("'", "")
	if has_method(fn):
		cds[key] = s.cd
		call(fn)


func _buff(name: String, secs: float) -> void:
	buffs[name] = secs


func _buff_end(name: String) -> void:
	if name == "vanish":
		_set_ghost(0.0)


func _set_ghost(a: float) -> void:
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		mi.transparency = a


func _break_vanish() -> void:
	buffs.erase("vanish")
	_set_ghost(0.0)


func _throw_at(clip: String, rate: float, release: float, fn: Callable) -> void:
	_face_target(25.0)
	start_act(clip, rate, [[release, fn]], {"end": 0.8})


## Where a clip's first hit falls in an act that plays it from "from" to "end" (fractions of the clip).
func _hit_at(clip: String, from := 0.0, end := 1.0) -> float:
	var hs := DB.clip_hits(clip, [0.5])
	return clampf((float(hs[0]) - from) / (end - from), 0.0, 1.0)


func _aim_dir(from: Vector3) -> Vector3:
	var e := _nearest_enemy(30.0, 40.0)
	if e:
		return (e.center() - from).normalized()
	if aim_forward:   # (the move films: the camera looks from the side, so its aim would send things off sideways)
		return (forward() + Vector3(0, 0.04, 0)).normalized()
	var p := aim_point(80.0)
	var d := p - from
	if d.length() < 2.0:
		return forward()
	return d.normalized()


# paladin --------------------------------------------------------------------------------------------------------------------------

func _hammer(at: Vector3, dir: Vector3, dmg: float) -> Projectile:
	var hm := Projectile.hammer_mesh(Color(1.0, 0.85, 0.4))
	var p := Projectile.make("hammer", at).with_mesh(hm[0], hm[1]).glow(Color(1, 0.85, 0.4), 1.5, 4.0)
	p.vel = dir * 20.0
	p.dmg = dmg
	p.pierce = true
	p.radius = 0.7
	p.knock = 5.0
	p.life = 1.6
	p.spin = Vector3(14, 0, 0)
	p.color = Color(1, 0.85, 0.4)
	return p


func _sk_hammer_throw() -> void:
	_throw_at("OverhandThrow", 1.5, 0.42, func():
		var at := body.hand_pos("r")
		_hammer(at, _aim_dir(at), 26.0 * _dmg_mult()))


func _sk_blessed_hammers() -> void:
	start_act("Spell_Simple_Shoot", 1.0, [[0.4, func():
		for i in 3:
			var hm := Projectile.hammer_mesh(Color(1.0, 0.9, 0.5))
			var p := Projectile.make("orbit", global_position).with_mesh(hm[0], hm[1]).glow(Color(1, 0.85, 0.4), 1.2, 3.0)
			p.center_fn = func(): return global_position if is_instance_valid(self) else Vector3.ZERO
			p.orbit_phase = i * TAU / 3.0
			p.orbit_r0 = 1.0
			p.orbit_r1 = 6.0
			p.orbit_speed = 4.0
			p.life = 3.5
			p.dmg = 14.0 * _dmg_mult()
			p.rehit = 0.6
			p.pierce = true
			p.radius = 0.8
			p.spin = Vector3(0, 0, 12)
			p.color = Color(1, 0.85, 0.4)
		FX.flash(global_position + Vector3(0, 1.5, 0), Color(1, 0.9, 0.5), 4.0, 8.0, 0.4)]])


func _sk_consecration() -> void:
	start_act("Spell_Simple_Shoot", 0.8, [[0.5, func():
		var disc := MeshInstance3D.new()
		var q := PlaneMesh.new()
		q.size = Vector2(13, 13)
		disc.mesh = q
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/rune.gdshader")
		m.set_shader_parameter("color", Color(1.0, 0.8, 0.35))
		m.set_shader_parameter("power", 1.3)
		disc.material_override = m
		FX.root.add_child(disc)
		disc.global_position = global_position + Vector3(0, 0.1, 0)
		var l := OmniLight3D.new()
		l.light_color = Color(1, 0.85, 0.5)
		l.light_energy = 2.0
		l.omni_range = 9.0
		l.position.y = 1.0
		disc.add_child(l)
		_consec.append({"node": disc, "t": 6.0, "tick": 0.0})
		FX.ring(global_position, Color(1, 0.85, 0.4), 6.5, 0.6)]])


func _tick_consecration(delta: float) -> void:
	for c in _consec:
		c.t -= delta
		c.tick -= delta
		var at: Vector3 = c.node.global_position
		if c.tick <= 0.0:
			c.tick = 0.5
			for e in get_tree().get_nodes_in_group("enemies"):
				if e.alive() and e.global_position.distance_to(at) < 6.5:
					e.take_damage(6.0 * _dmg_mult(), at, 0.5, Color(1, 0.85, 0.4))
			if global_position.distance_to(at) < 6.5:
				heal(max_hp * 0.015, false)
		if c.t <= 0.0:
			c.node.queue_free()
	_consec = _consec.filter(func(c): return c.t > 0.0)


func _sk_holy_light() -> void:
	start_act("LP_cheer", 1.3, [[0.3, func():
		heal(max_hp * 0.45)
		FX.pillar(global_position, Color(1, 0.95, 0.6), 9.0, 1.2, 1.2)
		FX.ring(global_position, Color(1, 0.9, 0.5), 5.0, 0.7)
		_hit_arc(5.0, 360.0, 10.0 * _dmg_mult(), 6.0, Color(1, 0.95, 0.6))]], {"end": 0.6})


# lancer --------------------------------------------------------------------------------------------------------------------------

func _sk_charge() -> void:
	_face_target(14.0)
	var hit := {}
	var d := forward()
	start_act("Shield_Dash", 1.0, [], {"dir": d, "speed": 17.0, "end": 0.75})
	act.events = [[0.05, func(): FX.ring(global_position, Color(0.6, 0.8, 1), 2.5, 0.4)]]
	for i in 10:
		act.events.append([0.08 + i * 0.09, func():
			for e in get_tree().get_nodes_in_group("enemies"):
				if e.alive() and not hit.has(e) and e.global_position.distance_to(global_position) < 2.4 + e.radius:
					hit[e] = true
					e.take_damage(24.0 * _dmg_mult(), global_position - d, 11.0, Color(0.6, 0.8, 1))
					e.stagger(0.8)
					shake = 0.7])


func _sk_shield_wall() -> void:
	_buff("wall", 6.0)
	FX.ring(global_position, Color(0.6, 0.8, 1.0), 4.0, 0.6)
	FX.flash(global_position + Vector3(0, 1.5, 0), Color(0.6, 0.8, 1), 4.0, 8.0, 0.6)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.global_position.distance_to(global_position) < 16.0:
			e.aggro = true
	FX.text(global_position + Vector3(0, 2.3, 0), "Shield Wall", Color(0.7, 0.85, 1))


func _sk_shield_bash() -> void:
	_face_target(4.0)
	start_act("LA_Bash", 1.0, [[_hit_at("LA_Bash", 0.0, 0.86), func():
		var n := _hit_arc(3.0, 140.0, 16.0 * _dmg_mult(), 9.0, Color(0.6, 0.8, 1))
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.alive() and e.global_position.distance_to(global_position) < 3.4:
				e.stagger(1.4)
		FX.ring(global_position + forward() * 1.5, Color(0.7, 0.85, 1), 3.0, 0.35)
		if n > 0:
			shake = 0.8]], {"lunge": 1.5, "lunge_until": 0.35, "end": 0.86})


func _sk_lance_thrust() -> void:
	_face_target(6.0)
	# its own clip (a deep chamber and a long drive behind the point), not the combo's opening thrust
	start_act("LA_Drive", 0.9, [[_hit_at("LA_Drive", 0.0, 0.9), func():
		_hit_arc(4.8, 40.0, 34.0 * _dmg_mult(), 7.0, Color(0.6, 0.8, 1))
		FX.slash(Transform3D(Basis(Vector3.UP, yaw), global_position + Vector3(0, 1.15, 0)), Color(0.6, 0.85, 1), 5.0, 8.0, 0.2, true)]], {"lunge": 3.0, "lunge_until": 0.4, "end": 0.9})


# archer --------------------------------------------------------------------------------------------------------------------------

func _arrow(from: Vector3, dir: Vector3, dmg: float) -> Projectile:
	var c: Color = Color(1, 0.85, 0.4)
	if DB.strings.has(body.bow_string):
		var s: Array = DB.strings[body.bow_string]
		c = Color(s[0], s[1], s[2])
	var am := Projectile.arrow_mesh(c)
	var p := Projectile.make("arrow", from).with_mesh(am[0], am[1])
	p.vel = dir * 48.0
	p.gravity = 3.0
	p.dmg = dmg
	p.radius = 0.45
	p.knock = 2.0
	p.life = 2.5
	p.color = c
	return p


func _shoot_arrow() -> void:
	if not aiming:
		_face_target(30.0)
	var aimed := aiming
	# from the hip: the whole draw; already aiming (BW_Aim holds the draw): straight to the loose
	var from := 0.42 if aimed else 0.0
	start_act("BW_Shoot", 1.0 if aimed else 1.3, [[_hit_at("BW_Shoot", from), func():
		var at := body.hand_pos("l") + Vector3(0, 0.05, 0)
		var dir := (aim_point() - at).normalized() if aimed else _aim_dir(at)
		_arrow(at, dir, (17.0 if not aimed else 26.0) * _dmg_mult() / DMG_SCALE * 2.0)]], {"from": from, "end": 0.85, "move": 2.5 if aimed else 0.0, "combo": true})
	if aimed:
		yaw = cam_yaw


func _sk_volley() -> void:
	_face_target(30.0)
	start_act("BW_Shoot", 1.15, [[_hit_at("BW_Shoot"), func():
		var at := body.hand_pos("l")
		var base := _aim_dir(at)
		for i in 7:
			var a := deg_to_rad(-27.0 + i * 9.0)
			_arrow(at, base.rotated(Vector3.UP, a), 14.0 * _dmg_mult() / DMG_SCALE * 2.0)]])


func _sk_rain_of_arrows() -> void:
	var target := aim_point(60.0)
	if target.distance_to(global_position) > 40.0 or target.distance_to(global_position) < 4.0:
		target = global_position + cam_forward() * 14.0
	target.y = World.inst.height_at(target.x, target.z)
	start_act("BW_Sky", 1.0, [[_hit_at("BW_Sky"), func():
		FX.ring(target, Color(0.5, 1, 0.6), 5.5, 0.6)
		var shots := 40
		for i in shots:
			get_tree().create_timer(0.25 + i * 0.07).timeout.connect(func():
				var off := Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
				var land := target + off
				var am := Projectile.arrow_mesh(Color(0.6, 1.0, 0.6))
				var p := Projectile.make("arrow", land + Vector3(1.5, 16, 0)).with_mesh(am[0], am[1])
				p.vel = (land - p.global_position).normalized() * 40.0
				p.dmg = 9.0 * _dmg_mult()
				p.radius = 0.8
				p.knock = 1.0
				p.life = 1.5
				p.color = Color(0.6, 1, 0.6))]])


func _sk_kite() -> void:
	var d := -cam_forward()
	yaw = atan2(-d.x, -d.z)
	body.rotation.y = yaw
	invuln = 0.5
	_buff("kite", 3.0)
	start_act("Roll", 1.4, [[0.6, func(): yaw = cam_yaw]], {"dir": d, "speed": 11.0, "end": 0.8})


func _sk_snap_kick() -> void:
	_face_target(3.0)
	start_act("L_SnapKick", 1.15, [[0.6, func():
		_hit_arc(1.9, 120.0, 10.0 * _dmg_mult(), 9.0, _class_color())
		FX.slash(Transform3D(Basis(Vector3.UP, yaw), global_position + Vector3(0, 0.8, 0)), _class_color(), 1.9, 90.0)]])


# rogue ---------------------------------------------------------------------------------------------------------------------------

func _sk_flurry() -> void:
	_face_target(4.0)
	_flurry_cut(0, 6)


## Six quick cuts, forehand and backhand in turn, each clip flowing into the next.
func _flurry_cut(i: int, n: int) -> void:
	var clip := "DG_Slash" if i % 2 == 0 else "DG_Backhand"
	start_act(clip, 1.7, [[_hit_at(clip, 0.0, 0.8), func():
		var crit := buffs.has("vanish")
		_hit_arc(2.0, 140.0, 8.0 * _dmg_mult() * (3.0 if crit else 1.0), 1.5, _class_color(), crit)
		if crit:
			_break_vanish()
		FX.slash(Transform3D(Basis(Vector3.UP, yaw), global_position + Vector3(0, 1.1, 0)).rotated_local(Vector3.FORWARD, -0.25 if i % 2 == 0 else 0.25), _class_color(), 1.0, 100.0, 0.13, false, -1.0 if i % 2 == 0 else 1.0)]],
		{"end": 0.8, "blend": 0.05, "on_end": func():
			if i + 1 < n and state == "free" and alive():
				_flurry_cut(i + 1, n)})


func _sk_vanish() -> void:
	_buff("vanish", 5.0)
	_set_ghost(0.75)
	FX.burst(global_position + Vector3(0, 1, 0), Color(0.3, 0.3, 0.35), 30, 4.0, 0.25, 0.8)
	for e in get_tree().get_nodes_in_group("enemies"):
		e.aggro = false
	FX.text(global_position + Vector3(0, 2.3, 0), "Vanish", Color(0.8, 0.6, 1))


func _sk_backstab() -> void:
	var e := _nearest_enemy(16.0, 140.0)
	if e == null:
		e = _nearest_enemy(10.0)
	if e == null:
		cds["R"] = 0.5
		return
	FX.burst(global_position + Vector3(0, 1, 0), Color(0.5, 0.2, 0.7), 16, 3.0, 0.15, 0.5)
	var behind := e.global_position - (-e.global_transform.basis.z) * (e.radius + 0.9)
	behind.y = World.inst.height_at(behind.x, behind.z) + 0.1
	global_position = behind
	var to := e.global_position - global_position
	yaw = atan2(-to.x, -to.z)
	body.rotation.y = yaw
	start_act("DG_Stab", 1.1, [[_hit_at("DG_Stab"), func():
		var mult := 3.0 if buffs.has("vanish") else 1.5
		if is_instance_valid(e) and e.alive():
			e.take_damage(30.0 * _dmg_mult() * mult, global_position, 3.0, Color(1, 0.3, 0.3), true)
		_break_vanish()]])


func _sk_fan_of_knives() -> void:
	start_act("Sword_Regular_C", 1.4, [[0.4, func():
		for i in 10:
			var a := i * TAU / 10.0
			var d := Vector3(sin(a), 0, cos(a))
			var p := Projectile.make("star", global_position + Vector3(0, 1.1, 0) + d * 0.5).with_model(body.items.main, 0.9)
			p.vel = d * 22.0
			p.dmg = 12.0 * _dmg_mult()
			p.radius = 0.5
			p.life = 0.8
			p.spin = Vector3(0, 0, 20)
			p.pierce = true
			p.color = _class_color()]], {"end": 0.8})


# ninja ---------------------------------------------------------------------------------------------------------------------------

func _sk_throwing_stars() -> void:
	_throw_at("OverhandThrow", 2.0, 0.4, func():
		var at := body.hand_pos("r")
		var base := _aim_dir(at)
		for i in 3:
			var sm := Projectile.star_mesh(_class_color())
			var p := Projectile.make("star", at).with_mesh(sm[0], sm[1])
			p.vel = base.rotated(Vector3.UP, deg_to_rad(-8 + i * 8)) * 34.0
			p.dmg = 11.0 * _dmg_mult()
			p.radius = 0.4
			p.life = 1.4
			p.spin = Vector3(0, 30, 0)
			p.color = _class_color())


func _sk_shadow_step() -> void:
	var d := cam_forward()
	var from := global_position + Vector3(0, 1, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + d * 10.0, 1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var dist := 10.0
	if hit:
		dist = maxf(0.0, from.distance_to(hit.position) - 0.8)
	FX.burst(from, Color(0.25, 0.2, 0.4), 24, 3.0, 0.22, 0.7)
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.alive():
			continue
		var to: Vector3 = e.global_position - global_position
		var along := to.dot(d)
		if along > 0.0 and along < dist + 1.0 and (to - d * along).length() < 1.6 + e.radius:
			e.take_damage(22.0 * _dmg_mult(), global_position, 2.0, _class_color())
	var to_p := global_position + d * dist
	to_p.y = maxf(World.inst.height_at(to_p.x, to_p.z), global_position.y) + 0.1
	global_position = to_p
	yaw = cam_yaw
	body.rotation.y = yaw
	invuln = 0.3
	FX.burst(global_position + Vector3(0, 1, 0), Color(0.25, 0.2, 0.4), 24, 3.0, 0.22, 0.7)


func _sk_leaping_kick() -> void:
	_face_target(10.0)
	var target := global_position + forward() * 8.0
	var e := _nearest_enemy(12.0, 70.0)
	if e:
		target = e.global_position
	_start_air(target, 4.0, 0.75, "NinjaJump_Start", "NinjaJump_Land", func(at: Vector3):
		_hit_arc(3.5, 360.0, 30.0 * _dmg_mult(), 8.0, _class_color(), false, at)
		FX.ring(at, _class_color(), 4.0, 0.45)
		FX.burst(at + Vector3(0, 0.3, 0), Color(0.6, 0.55, 0.45), 20, 5.0, 0.12, 0.6)
		shake = 1.0)


func _sk_ninja_flurry() -> void:
	var ev := []
	for i in 8:
		ev.append([0.08 + i * 0.1, func():
			yaw += TAU / 8.0
			_hit_arc(3.0, 360.0, 8.0 * _dmg_mult(), 2.0, _class_color())
			FX.slash(Transform3D(Basis(Vector3.UP, yaw), global_position + Vector3(0, 1.0, 0)), _class_color(), 3.0, 140.0, 0.15)])
	start_act("Sword_Regular_Combo", 1.8, ev)


# dragoon -------------------------------------------------------------------------------------------------------------------------

func _sk_jump() -> void:
	var target := global_position + cam_forward() * 10.0
	var e := _nearest_enemy(20.0, 70.0)
	if e:
		target = e.global_position
	_start_air(target, 13.0, 1.5, "Jump_Start", "Jump_Land", func(at: Vector3):
		_hit_arc(4.5, 360.0, 50.0 * _dmg_mult() / DMG_SCALE * 2.0, 10.0, Color(1, 0.5, 0.3), false, at)
		FX.ring(at, Color(1, 0.55, 0.3), 5.5, 0.5)
		FX.burst(at + Vector3(0, 0.3, 0), Color(1, 0.6, 0.3), 30, 7.0, 0.14, 0.7)
		FX.flash(at + Vector3(0, 1, 0), Color(1, 0.6, 0.3), 6.0, 10.0, 0.4)
		shake = 1.4)


func _sk_spear_barrage() -> void:
	_face_target(5.0)
	var ev := []
	for h in DB.clip_hits("SP_Barrage"):
		ev.append([h, func():
			_hit_arc(3.6, 45.0, 13.0 * _dmg_mult(), 1.5, Color(1, 0.5, 0.35))
			FX.slash(Transform3D(Basis(Vector3.UP, yaw + randf_range(-0.12, 0.12)), global_position + Vector3(0, 1.2 + randf_range(-0.15, 0.15), 0)), Color(1, 0.55, 0.35), 2.4, 0.0, 0.12, true)])
	start_act("SP_Barrage", 1.0, ev)   # it steps in on its own (root motion)


func _sk_sweep() -> void:
	start_act("SP_Sweep", 0.85, [[_hit_at("SP_Sweep", 0.0, 0.85), func():
		_hit_arc(3.4, 360.0, 22.0 * _dmg_mult(), 7.0, Color(1, 0.5, 0.35))
		FX.slash(Transform3D(Basis(Vector3.UP, yaw), global_position + Vector3(0, 1.0, 0)), Color(1, 0.55, 0.35), 3.4, 359.0, 0.3)
		shake = 0.6]], {"end": 0.85})


func _sk_spear_throw() -> void:
	_throw_at("SP_Throw", 1.1, _hit_at("SP_Throw", 0.0, 0.8), func():
		var at := body.hand_pos("r") + Vector3(0, 0.2, 0)
		var dir := _aim_dir(at)
		body.show_item("main", false)
		var p := Projectile.make("spear", at).with_model(body.items.main)
		p.visual.rotation = Vector3(-PI / 2, 0, 0)
		p.look_at(at + dir, Vector3.UP)
		p.vel = dir * 36.0
		p.gravity = 4.0
		p.dmg = 36.0 * _dmg_mult()
		p.pierce = true
		p.radius = 0.6
		p.knock = 6.0
		p.life = 1.4
		p.color = Color(1, 0.55, 0.35)
		# the spear comes back to the hand as the throw recovers (a flick of light, and it is there again)
		var back := maxf(0.12, float(act.get("dur", 0.3)) - float(act.get("t", 0.0)) - 0.05)
		get_tree().create_timer(back).timeout.connect(func():
			if is_instance_valid(self) and body:
				body.show_item("main", true)
				FX.flash(body.hand_pos("r"), Color(1, 0.75, 0.55), 0.6, 1.4, 0.25)))


## Up into the air and down on a spot: rise for half, fall for half; the landing hits.
func _start_air(target: Vector3, peak: float, dur: float, up_clip: String, land_clip: String, on_land: Callable) -> void:
	var d := target - global_position
	d.y = 0
	if d.length() > 22.0:
		target = global_position + d.normalized() * 22.0
	target.y = World.inst.height_at(target.x, target.z)
	yaw = atan2(-d.x, -d.z) if d.length() > 0.1 else yaw
	body.rotation.y = yaw
	air_skill = {"from": global_position, "to": target, "peak": peak, "dur": dur, "t": 0.0, "land": land_clip, "on_land": on_land}
	state = "air_skill"
	body.play(up_clip, 0.08, 1.2, true)


func _tick_air_skill(delta: float) -> void:
	air_skill.t += delta
	var u: float = clampf(air_skill.t / air_skill.dur, 0.0, 1.0)
	var p: Vector3 = air_skill.from.lerp(air_skill.to, smoothstep(0.0, 1.0, u))
	p.y += sin(u * PI) * air_skill.peak
	if u > 0.7:
		body.play("Jump_Loop", 0.15)
	var motion := p - global_position
	velocity = motion / maxf(delta, 0.0001)
	move_and_slide()
	if u >= 1.0:
		state = "free"
		velocity = Vector3.ZERO
		air_skill.on_land.call(global_position)
		start_act(air_skill.land, 1.4, [], {"end": 0.6})
		invuln = 0.2


# boomerang knight -------------------------------------------------------------------------------------------------------------

func _boomerang(side_hand: String, dir: Vector3, curve: float, dmg: float) -> void:
	var item: String = body.items.main if side_hand == "r" else (body.items.off if body.items.off != "" else body.items.main)
	var which := "main" if side_hand == "r" else "off"
	body.show_item(which, false)
	if which == "main":
		out_main = true
	else:
		out_off = true
	var at := body.hand_pos(side_hand)
	var p := Projectile.make("boomerang", at).with_model(item, 1.2)
	p.origin = at
	p.out_dir = Vector3(dir.x, 0, dir.z).normalized()
	p.side = curve
	p.range_m = 17.0
	p.dur = 1.3
	p.dmg = dmg
	p.pierce = true
	p.rehit = 0.5
	p.radius = 0.7
	p.knock = 3.0
	p.spin = Vector3(0, 26, 0)
	p.color = _class_color()
	p.home_fn = func(): return body.hand_pos(side_hand) if is_instance_valid(self) else at
	p.on_done = func():
		if is_instance_valid(self):
			body.show_item(which, true)
			if which == "main":
				out_main = false
			else:
				out_off = false


func _throw_boomerang() -> void:
	var hand := "r" if not out_main else "l"
	var clip := "BM_Throw" if hand == "r" else "BM_ThrowL"
	_throw_at(clip, 1.25, _hit_at(clip, 0.0, 0.8), func():
		_boomerang(hand, _aim_dir(body.hand_pos(hand)), 1.0 if hand == "r" else -1.0, 15.0 * _dmg_mult()))


func _sk_double_throw() -> void:
	if out_main or out_off:
		cds["Q"] = 0.3
		return
	# right, then left straight after: two sidearm throws that cross on the way out
	_throw_at("BM_Throw", 1.5, _hit_at("BM_Throw", 0.0, 0.62), func():
		_boomerang("r", _aim_dir(body.hand_pos("r")), 1.0, 15.0 * _dmg_mult()))
	act.dur = body.clip_len("BM_Throw") / 1.5 * 0.62
	act.on_end = func():
		if state == "free" and alive():
			_throw_at("BM_ThrowL", 1.5, _hit_at("BM_ThrowL", 0.0, 0.8), func():
				_boomerang("l", _aim_dir(body.hand_pos("l")), -1.0, 15.0 * _dmg_mult()))


func _sk_boomerang_storm() -> void:
	start_act("Spell_Simple_Shoot", 1.0, [[0.4, func():
		for i in 4:
			var p := Projectile.make("orbit", global_position).with_model(body.items.main, 1.3)
			p.center_fn = func(): return global_position if is_instance_valid(self) else Vector3.ZERO
			p.orbit_phase = i * TAU / 4.0
			p.orbit_r0 = 2.6
			p.orbit_r1 = 3.4
			p.orbit_speed = 5.5
			p.life = 6.0
			p.dmg = 9.0 * _dmg_mult()
			p.rehit = 0.5
			p.radius = 0.8
			p.spin = Vector3(0, 28, 0)
			p.color = _class_color()]])


func _sk_ricochet() -> void:
	_throw_at("BM_Throw", 1.2, _hit_at("BM_Throw", 0.0, 0.8), func():
		var at := body.hand_pos("r")
		var p := Projectile.make("chain", at).with_model(body.items.main, 1.2).glow(_class_color(), 1.5, 3.0)
		p.vel = _aim_dir(at) * 24.0
		p.dmg = 20.0 * _dmg_mult()
		p.bounces = 6
		p.radius = 0.7
		p.life = 3.0
		p.spin = Vector3(0, 30, 0)
		p.color = _class_color())


# bard ----------------------------------------------------------------------------------------------------------------------------

func _song(buff: String, secs: float, col: Color, label: String) -> void:
	start_act("LP_cheer", 1.4, [[0.3, func():
		_buff(buff, secs)
		FX.ring(global_position, col, 8.0, 0.8)
		FX.flash(global_position + Vector3(0, 1.5, 0), col, 4.0, 10.0, 0.6)
		FX.text(global_position + Vector3(0, 2.4, 0), label, col)
		for i in 10:
			get_tree().create_timer(i * 0.3).timeout.connect(func():
				if is_instance_valid(self):
					FX.burst(global_position + Vector3(randf_range(-1, 1), 1.8, randf_range(-1, 1)), col, 4, 1.5, 0.14, 1.0))]], {"end": 0.6})


func _sk_war_song() -> void:
	_song("war", 9.0, Color(1.0, 0.55, 0.35), "War Song: +40% damage")


func _sk_marching_song() -> void:
	_song("march", 9.0, Color(0.5, 0.85, 1.0), "Marching Song: +35% speed")
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.global_position.distance_to(global_position) < 10.0:
			e.slow = 5.0


func _sk_mending_song() -> void:
	_song("mending", 6.0, Color(0.5, 1.0, 0.6), "Mending Song")


func _sk_discord() -> void:
	start_act("Spell_Simple_Shoot", 1.2, [[0.45, func():
		_hit_arc(6.0, 360.0, 18.0 * _dmg_mult(), 9.0, Color(1, 0.55, 0.75))
		FX.ring(global_position, Color(1, 0.55, 0.75), 6.5, 0.45)
		FX.ring(global_position, Color(1, 0.8, 0.9), 4.0, 0.35)
		shake = 0.7]])
