# What's on screen while you play: health, the four class skills with their cooldowns, kills, a turning minimap with the
# shrines and foes, the crosshair, a champion's bar, and the controls. All drawn by hand on one Control.
class_name Hud
extends CanvasLayer

const GOLD := Color(0.95, 0.8, 0.45)
const INK := Color(0.05, 0.04, 0.03, 0.72)

var pl: Player
var canvas: Control
var font: Font
var help := true


func _ready() -> void:
	layer = 5
	canvas = Control.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	canvas.draw.connect(_draw_hud)
	font = ThemeDB.fallback_font


func bind(p: Player) -> void:
	pl = p


func _process(_d: float) -> void:
	if visible:
		canvas.queue_redraw()


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.physical_keycode == KEY_F1:
		help = not help


func _text(at: Vector2, s: String, size := 16, col := Color(0.95, 0.92, 0.85), align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	canvas.draw_string_outline(font, at, s, align, width, size, 5, Color(0, 0, 0, 0.75))
	canvas.draw_string(font, at, s, align, width, size, col)


func _draw_hud() -> void:
	if pl == null or not is_instance_valid(pl):
		return
	var sz := canvas.size
	var col: Color = DB.CLASS_INFO[pl.cls].color
	# hurt vignette
	if pl.hurt_flash > 0.0:
		var a := pl.hurt_flash * 0.9
		for i in 6:
			var w := 18.0 + i * 16.0
			var c := Color(0.8, 0.05, 0.05, a * (0.22 - i * 0.035))
			canvas.draw_rect(Rect2(0, 0, w, sz.y), c)
			canvas.draw_rect(Rect2(sz.x - w, 0, w, sz.y), c)
			canvas.draw_rect(Rect2(0, 0, sz.x, w * 0.6), c)
			canvas.draw_rect(Rect2(0, sz.y - w * 0.6, sz.x, w * 0.6), c)

	# who you are, what you've done
	var name := DB.display_name(pl.body.hero_id)
	_text(Vector2(26, 40), name, 26, Color(1, 0.96, 0.88))
	_text(Vector2(26, 64), DB.CLASS_INFO[pl.cls].name, 17, col)
	var near := 0
	var alive := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.alive():
			alive += 1
			if e.global_position.distance_to(pl.global_position) < 50.0:
				near += 1
	_text(Vector2(26, 94), "Kills  %d" % pl.kills, 17, GOLD)
	_text(Vector2(26, 116), "Foes near  %d   (in the land: %d)" % [near, alive], 15, Color(0.9, 0.85, 0.8))

	# health
	var touch := TouchControls.active
	var bw := 460.0 if not touch else 360.0
	var bx := (sz.x - bw) * 0.5
	var by := sz.y - 128.0 if not touch else 22.0
	canvas.draw_rect(Rect2(bx - 3, by - 3, bw + 6, 22), INK)
	var f := clampf(pl.hp / pl.max_hp, 0.0, 1.0)
	var hc := Color(0.75, 0.12, 0.1).lerp(Color(0.85, 0.25, 0.15), f)
	canvas.draw_rect(Rect2(bx, by, bw * f, 16), hc)
	canvas.draw_rect(Rect2(bx, by, bw * f, 5), Color(1, 0.5, 0.4, 0.35))
	_text(Vector2(bx, by + 13), "%d / %d" % [ceili(pl.hp), int(pl.max_hp)], 13, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, bw)
	# buffs over the bar
	var bt := ""
	var names := {"war": "War Song", "march": "Marching Song", "mending": "Mending Song", "wall": "Shield Wall", "vanish": "Vanished", "kite": "Kiting"}
	for b in pl.buffs:
		bt += "%s %ds    " % [names.get(b, b), ceili(pl.buffs[b])]
	if bt != "":
		_text(Vector2(bx, by - 10 if not touch else by + 36), bt.strip_edges(), 14, Color(0.75, 0.95, 1.0), HORIZONTAL_ALIGNMENT_CENTER, bw)
	if touch:
		_minimap(Vector2(sz.x - 96, 96), 76.0)
		_boss_bar(sz)
		_dead_overlay(sz)
		return

	# the attack buttons and the four skills
	var boxes := [{"key": "LMB", "name": _lmb_name(), "cd": 0.0, "max": 1.0}, {"key": "RMB", "name": "Aim" if pl.style == "bow" else "Block", "cd": 0.0, "max": 1.0}]
	for s in Player.SKILLS[pl.cls]:
		boxes.append({"key": s.key, "name": s.name, "cd": pl.cds.get(s.key, 0.0), "max": s.cd})
	var bs := 62.0
	var gap := 26.0
	var total := boxes.size() * bs + (boxes.size() - 1) * gap + 18.0
	var x := (sz.x - total) * 0.5
	var y := sz.y - 98.0
	for i in boxes.size():
		var b: Dictionary = boxes[i]
		if i == 2:
			x += 18.0
		var r := Rect2(x, y, bs, bs)
		canvas.draw_rect(r, INK)
		var ready: bool = b.cd <= 0.0
		var edge := col if ready and i >= 2 else Color(0.6, 0.55, 0.45, 0.8)
		canvas.draw_rect(r, edge, false, 2.0)
		_text(Vector2(x, y + bs * 0.62), _initials(b.name), 20, edge if ready else Color(0.6, 0.6, 0.6), HORIZONTAL_ALIGNMENT_CENTER, bs)
		if not ready:
			var k: float = clampf(b.cd / b.max, 0.0, 1.0)
			canvas.draw_rect(Rect2(x, y, bs, bs * k), Color(0, 0, 0, 0.62))
			_text(Vector2(x, y + bs * 0.62), "%.1f" % b.cd if b.cd < 10.0 else "%d" % ceili(b.cd), 17, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, bs)
		_text(Vector2(x + 4, y + 15), b.key, 12, GOLD)
		_text(Vector2(x - 12, y + bs + 17), b.name, 11, Color(0.92, 0.9, 0.85), HORIZONTAL_ALIGNMENT_CENTER, bs + 24)
		x += bs + gap

	_minimap(Vector2(sz.x - 128, 128), 104.0)
	_boss_bar(sz)

	# crosshair
	var c := sz * 0.5
	if pl.aiming:
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			canvas.draw_line(c + d * 5, c + d * 14, Color(1, 1, 1, 0.9), 2.0)
	else:
		canvas.draw_circle(c, 2.5, Color(1, 1, 1, 0.55))

	_dead_overlay(sz)

	if help:
		var lines := ["WASD move    Shift sprint    Space jump    Ctrl / C roll", "LMB attack (hold the combo)    RMB " + ("aim" if pl.style == "bow" else "block") + "    Q E R F skills",
			"Mouse look    Wheel zoom    Esc pause    F1 hide help"]
		for i in lines.size():
			_text(Vector2(26, sz.y - 70 + i * 20), lines[i], 14, Color(0.9, 0.88, 0.82, 0.9))


func _dead_overlay(sz: Vector2) -> void:
	if pl.state == "dead":
		canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.1, 0.0, 0.0, minf(0.45, pl.dead_t * 0.3)))
		_text(Vector2(0, sz.y * 0.42), "Fallen", 64, Color(0.95, 0.3, 0.25), HORIZONTAL_ALIGNMENT_CENTER, sz.x)
		_text(Vector2(0, sz.y * 0.42 + 44), "You rise again at the castle gate...", 20, Color(0.95, 0.9, 0.85), HORIZONTAL_ALIGNMENT_CENTER, sz.x)


func _initials(s: String) -> String:
	var out := ""
	for w in s.split(" "):
		if w.length() > 0 and out.length() < 2:
			out += w[0]
	return out.to_upper()


func _lmb_name() -> String:
	match pl.style:
		"bow":
			return "Shoot"
		"boomerang":
			return "Throw / Punch"
		"two_hand":
			return "Maul Combo"
		"lance":
			return "Lance Combo"
		"spear":
			return "Spear Combo"
		"daggers":
			return "Knife Combo"
	return "Sword Combo"


# ---- a turning minimap: up is where the camera looks --------------------------------------------------------------------

func _minimap(c: Vector2, r: float) -> void:
	var rng := 115.0
	var k := r / rng
	canvas.draw_circle(c, r + 4, Color(0.75, 0.6, 0.35, 0.65))
	canvas.draw_circle(c, r, Color(0.12, 0.16, 0.08, 0.82))
	var me := pl.global_position
	var cy := pl.cam_yaw
	var fwd := Vector2(-sin(cy), -cos(cy))
	var right := Vector2(cos(cy), -sin(cy))
	var to_map := func(p: Vector2) -> Vector2:
		var rel := p - Vector2(me.x, me.z)
		return c + Vector2(rel.dot(right), -rel.dot(fwd)) * k
	var inside := func(q: Vector2) -> bool:
		return q.distance_to(c) < r - 2
	# paths
	for path in World.PATHS:
		for i in path.size() - 1:
			var a: Vector2 = path[i]
			var b: Vector2 = path[i + 1]
			var n := int(a.distance_to(b) / 6.0) + 1
			for j in n:
				var p0: Vector2 = to_map.call(a.lerp(b, float(j) / n))
				var p1: Vector2 = to_map.call(a.lerp(b, float(j + 1) / n))
				if inside.call(p0) and inside.call(p1):
					canvas.draw_line(p0, p1, Color(0.62, 0.52, 0.36, 0.8), 2.5)
	# the castle and the outlying ruins
	var sq := [Vector2(-29, -29), Vector2(29, -29), Vector2(29, 29), Vector2(-29, 29)]
	var pts := PackedVector2Array()
	for q in sq:
		var m: Vector2 = to_map.call(q)
		pts.append(m.lerp(c, 0.0) if inside.call(m) else c + (m - c).limit_length(r - 2))
	pts.append(pts[0])
	canvas.draw_polyline(pts, Color(0.85, 0.82, 0.75, 0.9), 2.0)
	for ru in World.RUINS:
		var m: Vector2 = to_map.call(ru.at)
		if inside.call(m):
			canvas.draw_rect(Rect2(m - Vector2(4, 4), Vector2(8, 8)), Color(0.85, 0.82, 0.75, 0.9))
	# shrines
	for s in World.SHRINES:
		var m: Vector2 = to_map.call(s.at)
		var boss: bool = s.get("boss", false)
		if inside.call(m):
			canvas.draw_circle(m, 6.0 if boss else 4.0, Color(0.75, 0.3, 1.0) if boss else Color(1.0, 0.45, 0.2))
		else:
			var e := c + (m - c).normalized() * (r - 5)
			canvas.draw_circle(e, 3.0, Color(0.75, 0.3, 1.0, 0.7) if boss else Color(1.0, 0.45, 0.2, 0.5))
	# foes
	for en in get_tree().get_nodes_in_group("enemies"):
		if not en.alive():
			continue
		var m: Vector2 = to_map.call(Vector2(en.global_position.x, en.global_position.z))
		if inside.call(m):
			canvas.draw_circle(m, 4.0 if en.boss else 2.5, Color(1, 0.2, 0.15))
	# you
	var face := pl.yaw - cy
	var d := Vector2(-sin(face), -cos(face))
	var side := Vector2(-d.y, d.x)
	canvas.draw_colored_polygon(PackedVector2Array([c + d * 9, c - d * 6 + side * 6, c - d * 3, c - d * 6 - side * 6]), Color(1, 0.95, 0.7))
	# north
	var n_at: Vector2 = c + (to_map.call(Vector2(me.x, me.z - 1000)) - c).normalized() * (r - 10)
	_text(n_at + Vector2(-5, 6), "N", 14, GOLD)


func _boss_bar(sz: Vector2) -> void:
	var best: Enemy = null
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.boss and e.alive() and e.global_position.distance_to(pl.global_position) < 45.0:
			best = e
	if best == null:
		return
	var w := 520.0
	var x := (sz.x - w) * 0.5
	_text(Vector2(x, 44), "Champion of the Stone Circle: " + best.kind.replace("_", " ").capitalize(), 18, Color(0.9, 0.75, 1.0), HORIZONTAL_ALIGNMENT_CENTER, w)
	canvas.draw_rect(Rect2(x - 3, 53, w + 6, 18), INK)
	canvas.draw_rect(Rect2(x, 56, w * clampf(best.hp / best.max_hp, 0, 1), 12), Color(0.6, 0.2, 0.85))
