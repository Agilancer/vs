# Short-lived things: damage numbers, sparks where a blow lands, rings on the ground, flashes of light.
class_name FX
extends RefCounted

static var root: Node3D
static var _dot: GradientTexture2D


## A soft round spot, so sparks and motes are not little squares.
static func dot() -> GradientTexture2D:
	if _dot == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.add_point(0.35, Color(1, 1, 1, 0.75))
		g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
		_dot = GradientTexture2D.new()
		_dot.gradient = g
		_dot.fill = GradientTexture2D.FILL_RADIAL
		_dot.fill_from = Vector2(0.5, 0.5)
		_dot.fill_to = Vector2(0.5, 0.0)
		_dot.width = 32
		_dot.height = 32
	return _dot


static func _unshaded(c: Color, add := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func number(at: Vector3, amount: float, col := Color(1, 0.92, 0.6), big := false) -> void:
	if root == null:
		return
	var l := Label3D.new()
	l.text = str(int(round(amount)))
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0012 if not big else 0.0017
	l.font_size = 48
	l.outline_size = 12
	l.modulate = col
	l.outline_modulate = Color(0.1, 0.05, 0.0, 0.9)
	root.add_child(l)
	l.global_position = at + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3))
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "global_position", l.global_position + Vector3(0, 1.4, 0), 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.35)
	tw.chain().tween_callback(l.queue_free)


static func text(at: Vector3, s: String, col := Color(0.7, 1.0, 0.7)) -> void:
	if root == null:
		return
	var l := Label3D.new()
	l.text = s
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0011
	l.font_size = 40
	l.outline_size = 10
	l.modulate = col
	root.add_child(l)
	l.global_position = at
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "global_position", at + Vector3(0, 1.0, 0), 1.2)
	tw.tween_property(l, "modulate:a", 0.0, 1.2).set_delay(0.5)
	tw.chain().tween_callback(l.queue_free)


static func burst(at: Vector3, col: Color, count := 14, speed := 5.0, size := 0.08, life := 0.45) -> void:
	if root == null:
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = count
	p.lifetime = life
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -6, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var q := QuadMesh.new()
	q.size = Vector2(size, size) * 1.6
	var m := _unshaded(col)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = dot()
	q.material = m
	p.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(col.r * 2.0, col.g * 2.0, col.b * 2.0, 1))
	g.set_color(1, Color(col.r, col.g, col.b, 0))
	p.color_ramp = g
	root.add_child(p)
	p.global_position = at
	p.emitting = true
	root.get_tree().create_timer(life + 0.3).timeout.connect(p.queue_free)


## A flat ring that grows on the ground (shockwaves, landings, spawns).
static func ring(at: Vector3, col: Color, radius := 3.0, life := 0.5, width := 0.5) -> void:
	if root == null:
		return
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 1.0 - width * 0.25
	t.outer_radius = 1.0
	t.rings = 32
	t.ring_segments = 6
	mi.mesh = t
	mi.material_override = _unshaded(col)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	mi.global_position = at + Vector3(0, 0.15, 0)
	mi.scale = Vector3(0.2, 0.05, 0.2)
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius, 0.05, radius), life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(mi.material_override, "albedo_color:a", 0.0, life)
	tw.chain().tween_callback(mi.queue_free)


static func flash(at: Vector3, col: Color, energy := 4.0, rng := 6.0, life := 0.3) -> void:
	if root == null:
		return
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	root.add_child(l)
	l.global_position = at
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, life)
	tw.tween_callback(l.queue_free)


## A column of light (heals, spawns, smites).
static func pillar(at: Vector3, col: Color, height := 6.0, radius := 0.8, life := 0.8) -> void:
	if root == null:
		return
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = radius * 0.6
	c.bottom_radius = radius
	c.height = height
	c.cap_top = false
	c.cap_bottom = false
	mi.mesh = c
	mi.material_override = _unshaded(Color(col.r, col.g, col.b, 0.55))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	mi.global_position = at + Vector3(0, height * 0.5, 0)
	mi.scale = Vector3(0.3, 1, 0.3)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(1, 1, 1), life * 0.25)
	tw.tween_property(mi.material_override, "albedo_color:a", 0.0, life * 0.75)
	tw.tween_callback(mi.queue_free)
	flash(at + Vector3(0, 1.5, 0), col, 3.0, 8.0, life)


## A blow's trail: a thin band of light where the weapon's head travelled, brightest at the leading edge, gone in a
## blink. The band runs in origin's XZ plane (forward is -Z); `lead` says which end the blow finished at (+1 right, -1
## left); `vertical` stands it up in front (an overhead blow, coming down); `thrust` makes it a thin streak ahead.
static func slash(origin: Transform3D, col: Color, reach := 2.0, arc_deg := 120.0, life := 0.16, thrust := false,
		lead := 1.0, vertical := false) -> void:
	if root == null:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	col = col.lerp(Color(0.92, 0.96, 1.0), 0.45)   # light, so on bright grass it reads as light and not as a patch of earth
	var c0 := Color(col.r, col.g, col.b, 0.0)
	if thrust:
		# a tapered streak along the line of the thrust, widest just behind the point
		var segs := 8
		for i in segs:
			var u0 := float(i) / segs
			var u1 := float(i + 1) / segs
			var z0 := -lerpf(reach * 0.45, reach, u0)
			var z1 := -lerpf(reach * 0.45, reach, u1)
			var w0 := 0.035 * sin(u0 * PI * 0.92 + 0.08)
			var w1 := 0.035 * sin(u1 * PI * 0.92 + 0.08)
			var a0 := Color(col.r, col.g, col.b, 0.55 * u0)
			var a1 := Color(col.r, col.g, col.b, 0.55 * u1)
			for q in [[Vector3(-w0, 0, z0), a0], [Vector3(w0, 0, z0), a0], [Vector3(w1, 0, z1), a1],
					[Vector3(-w0, 0, z0), a0], [Vector3(w1, 0, z1), a1], [Vector3(-w1, 0, z1), a1]]:
				st.set_color(q[1])
				st.add_vertex(q[0])
			# the same streak stood on edge, so it reads from the side as well as from above
			for q in [[Vector3(0, -w0, z0), a0], [Vector3(0, w0, z0), a0], [Vector3(0, w1, z1), a1],
					[Vector3(0, -w0, z0), a0], [Vector3(0, w1, z1), a1], [Vector3(0, -w1, z1), a1]]:
				st.set_color(q[1])
				st.add_vertex(q[0])
	else:
		var segs := 16
		var inner := reach * 0.83
		for i in segs:
			# along the arc in the blow's direction: k = 0 where it started, 1 where it finished (the bright edge)
			var k0 := float(i) / segs
			var k1 := float(i + 1) / segs
			var t0 := deg_to_rad(arc_deg) * (k0 - 0.5) * lead
			var t1 := deg_to_rad(arc_deg) * (k1 - 0.5) * lead
			if vertical:
				# lead > 0: from high in front down to the ground before the feet (an overhead);
				# lead < 0: from low in front up to straight overhead (a rising blow; the bright end is where the head
				# finishes, above the helmet, so the trail stays on the weapon instead of hanging out in front)
				var top := 62.0 if lead > 0.0 else 92.0
				var low := -24.0 if lead > 0.0 else -20.0
				t0 = deg_to_rad(lerpf(top, low, k0) if lead > 0.0 else lerpf(low, top, k0))
				t1 = deg_to_rad(lerpf(top, low, k1) if lead > 0.0 else lerpf(low, top, k1))
			var p0 := Vector3(sin(t0), 0, -cos(t0)) if not vertical else Vector3(0, sin(t0), -cos(t0))
			var p1 := Vector3(sin(t1), 0, -cos(t1)) if not vertical else Vector3(0, sin(t1), -cos(t1))
			var a0 := Color(col.r, col.g, col.b, 0.5 * k0 * k0)
			var a1 := Color(col.r, col.g, col.b, 0.5 * k1 * k1)
			for q in [[p0 * inner, c0], [p0 * reach, a0], [p1 * reach, a1], [p0 * inner, c0], [p1 * reach, a1], [p1 * inner, c0]]:
				st.set_color(q[1])
				st.add_vertex(q[0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := _unshaded(Color(1, 1, 1, 0.8))
	m.vertex_color_use_as_albedo = true
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	mi.global_transform = origin
	var tw := mi.create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, life).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(mi.queue_free)
