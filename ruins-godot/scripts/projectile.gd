# Things thrown and shot: arrows, throwing stars, holy hammers, boomerangs that come home, blades that orbit you, and the
# spear a dragoon hurls. Each moves itself, hits each enemy once (or once per pass), and stops at walls unless it flies home.
class_name Projectile
extends Node3D

var kind := "arrow"
var vel := Vector3.ZERO
var dmg := 10.0
var radius := 0.4
var life := 3.0
var pierce := false
var gravity := 0.0
var knock := 2.0
var color := Color(1, 0.9, 0.5)
var spin := Vector3.ZERO
var hits := {}
var rehit := 0.0          # seconds before the same enemy can be hit again (orbiters, boomerangs on the way home)
var t := 0.0
var visual: Node3D
var on_done: Callable
# boomerang
var origin := Vector3.ZERO
var out_dir := Vector3.FORWARD
var side := 1.0
var range_m := 18.0
var dur := 1.4
var home_fn: Callable
# orbit
var orbit_r0 := 1.0
var orbit_r1 := 3.0
var orbit_phase := 0.0
var orbit_speed := 6.0
var center_fn: Callable
# chain (ricochet)
var bounces := 0


static func make(k: String, at: Vector3) -> Projectile:
	var p := Projectile.new()
	p.kind = k
	FX.root.add_child(p)
	p.global_position = at
	return p


func with_model(item: String, scale_by := 1.0) -> Projectile:
	visual = DB.scene("res://assets/kit/%s.glb" % item).instantiate()
	visual.scale = Vector3.ONE * scale_by
	add_child(visual)
	return self


func with_mesh(mesh: Mesh, mat: Material) -> Projectile:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual = mi
	add_child(mi)
	return self


func glow(c: Color, energy := 1.5, rng := 4.0) -> Projectile:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = energy
	l.omni_range = rng
	add_child(l)
	return self


static func arrow_mesh(c: Color) -> Array:
	var cm := CylinderMesh.new()
	cm.top_radius = 0.015
	cm.bottom_radius = 0.015
	cm.height = 0.8
	cm.radial_segments = 5
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 2.5
	return [cm, m]


static func star_mesh(c: Color) -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var a := i * TAU / 4.0
		var tip := Vector3(cos(a), 0, sin(a)) * 0.22
		var l := Vector3(cos(a + 0.6), 0, sin(a + 0.6)) * 0.06
		var r := Vector3(cos(a - 0.6), 0, sin(a - 0.6)) * 0.06
		for v in [Vector3.ZERO, l, tip, Vector3.ZERO, tip, r]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.75, 0.78, 0.85)
	m.metallic = 0.9
	m.roughness = 0.25
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 0.8
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return [st.commit(), m]


static func hammer_mesh(c: Color) -> Array:
	var st := SurfaceTool.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.42, 0.24, 0.24)
	var cm := CylinderMesh.new()
	cm.top_radius = 0.035
	cm.bottom_radius = 0.035
	cm.height = 0.6
	st.append_from(bm, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 0)))
	st.append_from(cm, 0, Transform3D.IDENTITY)
	var m := StandardMaterial3D.new()
	m.albedo_color = c * 0.8
	m.metallic = 0.85
	m.roughness = 0.3
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 0.45
	return [st.commit(), m]


func _physics_process(delta: float) -> void:
	t += delta
	if kind in ["orbit", "boomerang"] and (Player.inst == null or not is_instance_valid(Player.inst)):
		queue_free()   # whoever threw it is gone (a new hero was chosen)
		return
	var from := global_position
	match kind:
		"boomerang":
			var u := clampf(t / dur, 0.0, 1.0)
			var out := sin(u * PI) * range_m
			var lateral := sin(u * TAU) * range_m * 0.22 * side
			var right := out_dir.cross(Vector3.UP).normalized()
			var home: Vector3 = home_fn.call() if home_fn.is_valid() else origin
			var base := origin.lerp(home, smoothstep(0.45, 1.0, u))
			global_position = base + out_dir * out + right * lateral + Vector3(0, 0.2 * sin(u * PI), 0)
			if u >= 1.0:
				_finish()
				return
		"orbit":
			var c: Vector3 = center_fn.call() if center_fn.is_valid() else origin
			var u := clampf(t / life, 0.0, 1.0)
			var r := lerpf(orbit_r0, orbit_r1, smoothstep(0.0, 0.35, u))
			var a := orbit_phase + t * orbit_speed
			global_position = c + Vector3(cos(a) * r, 1.0, sin(a) * r)
		_:
			vel.y -= gravity * delta
			global_position += vel * delta
			if vel.length() > 0.1 and kind == "arrow":
				look_at(global_position + vel, Vector3.UP)
				if visual:
					visual.rotation = Vector3(-PI / 2, 0, 0)
	if visual and spin != Vector3.ZERO:
		visual.rotate_object_local(spin.normalized(), spin.length() * delta)
	# hits
	for e in get_tree().get_nodes_in_group("enemies"):
		var en := e as Enemy
		if not en.alive():
			continue
		var last: float = hits.get(en.get_instance_id(), -1e9)
		if last > -1e8 and (rehit <= 0.0 or t - last < rehit):
			continue
		var c := en.global_position
		var p := global_position
		var flat := Vector2(p.x - c.x, p.z - c.z).length()
		if flat < en.radius + radius and p.y > c.y - 0.3 and p.y < c.y + en.height + 0.3:
			hits[en.get_instance_id()] = t
			en.take_damage(dmg * randf_range(0.9, 1.1), from - vel.normalized() * 2.0 if vel.length() > 0.1 else (Player.inst.global_position if Player.inst else origin), knock, color)
			if kind == "chain":
				_bounce(en)
				return
			if not pierce:
				_finish()
				return
	# walls and the ground
	if kind in ["arrow", "star", "hammer", "spear", "chain"]:
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(from, global_position, 1)
		var hit := space.intersect_ray(q)
		if hit:
			global_position = hit.position
			FX.burst(hit.position, color, 6, 2.0, 0.05, 0.3)
			_finish()
			return
	if t > life:
		_finish()


func _bounce(from_enemy: Enemy) -> void:
	bounces -= 1
	if bounces <= 0:
		_finish()
		return
	var best: Enemy = null
	var bd := 12.0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e == from_enemy or not e.alive() or hits.has(e.get_instance_id()):
			continue
		var d: float = e.global_position.distance_to(global_position)
		if d < bd:
			bd = d
			best = e
	if best == null:
		_finish()
		return
	vel = (best.center() - global_position).normalized() * 24.0


func _finish() -> void:
	if on_done.is_valid():
		on_done.call()
	queue_free()


# ---- a health orb a monster leaves behind ---------------------------------------------------------------------------------

static func orb(at: Vector3) -> void:
	var p := Projectile.make("orb", at + Vector3(0, 0.6, 0))
	var sm := SphereMesh.new()
	sm.radius = 0.22
	sm.height = 0.44
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.3, 1.0, 0.4)
	m.emission_enabled = true
	m.emission = Color(0.3, 1.0, 0.4)
	m.emission_energy_multiplier = 3.0
	p.with_mesh(sm, m).glow(Color(0.3, 1.0, 0.4), 1.2, 3.0)
	p.life = 25.0
	p.set_physics_process(false)
	p.set_process(true)


func _process(delta: float) -> void:
	if kind != "orb":
		return
	t += delta
	if visual:
		visual.position.y = 0.15 * sin(t * 3.0)
	var pl := Player.inst
	if pl and pl.alive():
		var d := pl.global_position + Vector3(0, 1, 0) - global_position
		if d.length() < 6.0:
			global_position += d.normalized() * minf(d.length(), delta * 9.0)
		if d.length() < 1.1:
			pl.heal(pl.max_hp * 0.18)
			FX.burst(global_position, Color(0.3, 1, 0.4), 12, 3.0)
			queue_free()
			return
	if t > life:
		queue_free()
