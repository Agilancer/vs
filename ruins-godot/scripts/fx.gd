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


## A swept arc of light in front of the swinger (a blow's trail).
static func slash(origin: Transform3D, col: Color, reach := 2.0, arc_deg := 120.0, life := 0.22) -> void:
	if root == null:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 14
	var a0 := deg_to_rad(-arc_deg * 0.5)
	for i in segs:
		var t0 := a0 + deg_to_rad(arc_deg) * i / segs
		var t1 := a0 + deg_to_rad(arc_deg) * (i + 1) / segs
		var p0 := Vector3(sin(t0), 0, -cos(t0))
		var p1 := Vector3(sin(t1), 0, -cos(t1))
		var al0 := float(i) / segs
		var al1 := float(i + 1) / segs
		st.set_color(Color(col.r, col.g, col.b, al0 * 0.0))
		st.add_vertex(p0 * reach * 0.45)
		st.set_color(Color(col.r, col.g, col.b, al0))
		st.add_vertex(p0 * reach)
		st.set_color(Color(col.r, col.g, col.b, al1))
		st.add_vertex(p1 * reach)
		st.set_color(Color(col.r, col.g, col.b, al0 * 0.0))
		st.add_vertex(p0 * reach * 0.45)
		st.set_color(Color(col.r, col.g, col.b, al1))
		st.add_vertex(p1 * reach)
		st.set_color(Color(col.r, col.g, col.b, al1 * 0.0))
		st.add_vertex(p1 * reach * 0.45)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := _unshaded(Color(1, 1, 1, 0.9))
	m.vertex_color_use_as_albedo = true
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	mi.global_transform = origin
	var tw := mi.create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, life)
	tw.tween_callback(mi.queue_free)
