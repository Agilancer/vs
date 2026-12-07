# Touch play for phones and tablets: a stick that appears under the left thumb (push to the rim to sprint), drag anywhere
# on the right to turn the camera, a big attack button (hold for the combo, drag it to aim), the four class skills round it,
# guard or aim, roll, jump, and pause. Comes on by itself on a phone, or the moment a finger touches the screen; a real
# mouse click on a computer turns it off again.
class_name TouchControls
extends CanvasLayer

static var active := false
static var locked := false     # a phone: never hand back to mouse and keys
static var inst: TouchControls

const STICK_R := 80.0
const INK := Color(0.05, 0.04, 0.03, 0.42)
const GOLD := Color(0.95, 0.8, 0.45)

var canvas: Control
var font: Font
var touches := {}             # finger index -> role ("stick", "look", "btn:<id>", "none")
var stick_center := Vector2.ZERO
var stick_vec := Vector2.ZERO
var stick_on := false
var attack_held := false


func _init() -> void:
	inst = self


func _ready() -> void:
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	canvas = Control.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	canvas.draw.connect(_draw_ui)
	font = ThemeDB.fallback_font


func _pl() -> Player:
	return Player.inst if Main.playing and not Main.paused and Player.inst and is_instance_valid(Player.inst) else null


func _buttons() -> Array:
	var s := canvas.size
	var a := Vector2(s.x - 112, s.y - 104)
	var out := [{"id": "attack", "at": a, "r": 60.0}]
	var keys := ["Q", "E", "R", "F"]
	for i in 4:
		var ang := deg_to_rad(180.0 + i * 30.0)
		out.append({"id": keys[i], "at": a + Vector2(cos(ang), sin(ang)) * 152.0, "r": 37.0})
	out.append({"id": "guard", "at": a + Vector2(-274, 46), "r": 35.0})
	out.append({"id": "roll", "at": a + Vector2(-272, -100), "r": 33.0})
	out.append({"id": "jump", "at": a + Vector2(-168, -228), "r": 33.0})
	out.append({"id": "pause", "at": Vector2(s.x - 250, 40), "r": 24.0})
	return out


func _hit(pos: Vector2) -> Dictionary:
	for b in _buttons():
		if pos.distance_to(b.at) < b.r + 8.0:
			return b
	return {}


# ---- fingers ------------------------------------------------------------------------------------------------------------

func _input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if not active and ev.pressed:
			active = true
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		var pl := _pl()
		if pl == null:
			if not ev.pressed:
				touches.erase(ev.index)
			return
		if ev.pressed:
			_press(pl, ev.index, ev.position)
		else:
			_release(pl, ev.index)
		get_viewport().set_input_as_handled()
	elif ev is InputEventScreenDrag:
		var pl := _pl()
		if pl == null or not active:
			return
		_drag(pl, ev.index, ev.position, ev.relative)
		get_viewport().set_input_as_handled()
	elif ev is InputEventMouseButton and ev.pressed and ev.device != InputEvent.DEVICE_ID_EMULATION and active and not locked:
		active = false   # a real mouse on a computer: back to mouse and keys
		_clear()


func _press(pl: Player, idx: int, pos: Vector2) -> void:
	var b := _hit(pos)
	if not b.is_empty():
		touches[idx] = "btn:" + b.id
		match b.id:
			"attack":
				attack_held = true
				pl.attack()
			"guard":
				pl.touch_guard = true
			"roll":
				pl.dodge()
			"jump":
				pl.jump()
			"pause":
				touches[idx] = "none"
				_clear()
				Main.inst.set_paused(true)
			_:
				pl.use_skill(b.id)
		return
	if pos.x < canvas.size.x * 0.45 and not stick_on:
		touches[idx] = "stick"
		stick_on = true
		stick_center = pos
		stick_vec = Vector2.ZERO
		return
	touches[idx] = "look"


func _drag(pl: Player, idx: int, pos: Vector2, rel: Vector2) -> void:
	var role: String = touches.get(idx, "")
	match role:
		"stick":
			var v := pos - stick_center
			var far := STICK_R * 1.5
			if v.length() > far:
				stick_center += v.normalized() * (v.length() - far)
				v = pos - stick_center
			stick_vec = (v / STICK_R).limit_length(1.0)
			pl.touch_move = stick_vec
			pl.touch_sprint = v.length() > STICK_R * 1.2
		"look", "btn:attack", "btn:guard":
			pl.look(rel)


func _release(pl: Player, idx: int) -> void:
	var role: String = touches.get(idx, "")
	touches.erase(idx)
	match role:
		"stick":
			stick_on = false
			stick_vec = Vector2.ZERO
			pl.touch_move = Vector2.ZERO
			pl.touch_sprint = false
		"btn:attack":
			attack_held = false
		"btn:guard":
			pl.touch_guard = false


func _clear() -> void:
	touches.clear()
	stick_on = false
	stick_vec = Vector2.ZERO
	attack_held = false
	if Player.inst and is_instance_valid(Player.inst):
		Player.inst.touch_move = Vector2.ZERO
		Player.inst.touch_sprint = false
		Player.inst.touch_guard = false


func _process(_d: float) -> void:
	var pl := _pl()
	if pl and attack_held:
		pl.attack()   # held: the combo keeps going
	canvas.queue_redraw()


# ---- drawing ----------------------------------------------------------------------------------------------------------

func _label(at: Vector2, s: String, size: int, col: Color) -> void:
	var w := 200.0
	canvas.draw_string_outline(font, at + Vector2(-w * 0.5, size * 0.36), s, HORIZONTAL_ALIGNMENT_CENTER, w, size, 4, Color(0, 0, 0, 0.7))
	canvas.draw_string(font, at + Vector2(-w * 0.5, size * 0.36), s, HORIZONTAL_ALIGNMENT_CENTER, w, size, col)


func _draw_ui() -> void:
	var s := canvas.size
	if locked and s.y > s.x:
		canvas.draw_rect(Rect2(Vector2.ZERO, s), Color(0.03, 0.02, 0.02, 0.88))
		_label(s * 0.5, "Turn your phone sideways to play", 30, GOLD)
		return
	if not active:
		return
	var pl := _pl()
	if pl == null:
		return
	# the stick
	if stick_on:
		canvas.draw_circle(stick_center, STICK_R, INK)
		canvas.draw_arc(stick_center, STICK_R, 0, TAU, 48, Color(1, 1, 1, 0.35), 2.0)
		canvas.draw_circle(stick_center + stick_vec * STICK_R, 32, Color(1, 0.95, 0.85, 0.55 if not pl.touch_sprint else 0.85))
	else:
		var c := Vector2(150, s.y - 140)
		canvas.draw_arc(c, STICK_R, 0, TAU, 48, Color(1, 1, 1, 0.16), 2.0)
		canvas.draw_circle(c, 30, Color(1, 1, 1, 0.1))
	var held := {}
	for k in touches:
		held[touches[k]] = true
	var col: Color = DB.CLASS_INFO[pl.cls].color
	var names := {}
	for sk in Player.SKILLS[pl.cls]:
		names[sk.key] = sk
	var bl := _buttons()
	var hub: Vector2 = bl[0].at
	for b in bl:
		var down: bool = held.has("btn:" + b.id) or (b.id == "attack" and attack_held)
		var at: Vector2 = b.at
		var r: float = b.r
		canvas.draw_circle(at, r, Color(0.08, 0.06, 0.04, 0.62 if down else 0.42))
		var ring := Color(1, 1, 1, 0.45)
		var txt := ""
		var size := 15
		match b.id:
			"attack":
				ring = col
				txt = "Shoot" if pl.style == "bow" else ("Throw" if pl.style == "boomerang" else "Attack")
				size = 18
			"guard":
				txt = "Aim" if pl.style == "bow" else "Guard"
			"roll":
				txt = "Roll"
			"jump":
				txt = "Jump"
			"pause":
				txt = "II"
			_:
				var sk: Dictionary = names[b.id]
				var cd: float = pl.cds.get(b.id, 0.0)
				ring = col if cd <= 0.0 else Color(0.6, 0.6, 0.6, 0.6)
				txt = _initials(sk.name)
				if cd > 0.0:
					var f: float = clampf(cd / float(sk.cd), 0.0, 1.0)
					var pts := PackedVector2Array([at])
					for i in 25:
						var a := -PI * 0.5 + TAU * f * float(i) / 24.0
						pts.append(at + Vector2(cos(a), sin(a)) * r)
					canvas.draw_colored_polygon(pts, Color(0, 0, 0, 0.55))
					txt = "%d" % ceili(cd)
				# the skill's name on the far side of the button from the attack button
				var out := (at - hub).normalized()
				_label(hub + out * ((at - hub).length() + r + 12.0 + absf(out.x) * 36.0), sk.name, 11, Color(1, 1, 1, 0.85))
		canvas.draw_arc(at, r, 0, TAU, 40, ring if not down else Color(1, 1, 1, 0.95), 2.5 if b.id == "attack" else 2.0)
		_label(at, txt, size, Color(1, 0.97, 0.9, 0.95))


func _initials(s: String) -> String:
	var out := ""
	for w in s.split(" "):
		if w.length() > 0 and out.length() < 2:
			out += w[0]
	return out.to_upper()
