# A dark shrine in the fields: a broken obelisk on a dais (Blender's Spawn_Shrine), a ring of runes burning in the grass,
# and every so often something climbs up out of it. The stone circle's shrine raises a giant instead.
class_name Shrine
extends Node3D

static var total_cap := 26

var pool: Array = []
var boss := false
var cap := 4
var every := Vector2(7.0, 13.0)
var timer := 3.0
var spawned: Array = []
var rune_mat: ShaderMaterial
var light: OmniLight3D


func setup(mesh: Mesh) -> void:
	if boss:
		cap = 1
		every = Vector2(45.0, 70.0)
		timer = 25.0
	else:
		timer = randf_range(2.0, 9.0)
	if mesh:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		add_child(mi)
		mi.create_trimesh_collision()
	var disc := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(9, 9) if not boss else Vector2(13, 13)
	disc.mesh = q
	rune_mat = ShaderMaterial.new()
	rune_mat.shader = load("res://shaders/rune.gdshader")
	rune_mat.set_shader_parameter("color", Color(0.75, 0.25, 1.0) if not boss else Color(1.0, 0.3, 0.2))
	disc.material_override = rune_mat
	disc.position.y = 0.72 if mesh else 0.08
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(disc)
	light = OmniLight3D.new()
	light.light_color = Color(0.7, 0.3, 1.0) if not boss else Color(1.0, 0.35, 0.2)
	light.light_energy = 1.2
	light.omni_range = 9.0
	light.position.y = 1.5
	add_child(light)
	var p := GPUParticles3D.new()
	p.amount = 24
	p.lifetime = 3.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = 3.2 if not boss else 5.0
	pm.emission_ring_inner_radius = 2.4 if not boss else 4.0
	pm.emission_ring_height = 0.1
	pm.direction = Vector3.UP
	pm.spread = 10.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.4
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.5
	pm.scale_max = 1.0
	var g := Gradient.new()
	g.set_color(0, Color(light.light_color, 0.0))
	g.add_point(0.3, Color(light.light_color, 0.9))
	g.set_color(g.get_point_count() - 1, Color(light.light_color, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	p.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.14, 0.14)
	var m := StandardMaterial3D.new()
	m.albedo_texture = FX.dot()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	qm.material = m
	p.draw_pass_1 = qm
	p.position.y = 0.7 if mesh else 0.1
	add_child(p)


func _process(delta: float) -> void:
	spawned = spawned.filter(func(e): return is_instance_valid(e) and e.alive())
	var player: Player = Player.inst
	if player == null or not Main.playing:
		return
	var near := global_position.distance_to(player.global_position) < (120.0 if not boss else 90.0)
	light.light_energy = 1.2 + 0.4 * sin(Time.get_ticks_msec() * 0.003)
	if not near:
		return
	timer -= delta
	if timer > 0.0:
		return
	timer = randf_range(every.x, every.y)
	if spawned.size() >= cap or get_tree().get_nodes_in_group("enemies").size() >= total_cap:
		return
	spawn_one()


func spawn_one() -> Enemy:
	var e := Enemy.new()
	var ang := randf() * TAU
	var r := randf_range(1.0, 2.5) if not boss else 0.0
	var at := global_position + Vector3(cos(ang) * r, 0, sin(ang) * r)
	at.y = World.inst.height_at(at.x, at.z) + 0.05
	get_parent().add_child(e)
	e.global_position = at
	e.rotation.y = randf() * TAU
	e.setup(pool[randi() % pool.size()], boss)
	e.home = global_position
	e.died.connect(Main.inst.on_enemy_died)
	spawned.append(e)
	FX.pillar(at, light.light_color, 5.0, 1.1, 1.2)
	FX.ring(at, light.light_color, 4.0, 0.8)
	return e
