# The land: 520 m of rolling grass around the castle ruins, paths out to the outlying ruins, groves, rocks, the enemy
# shrines, and a sky that stays at noon. Everything from Blender comes in res://assets/ruins/ruins.glb.
class_name World
extends Node3D

static var inst: World

const SIZE := 520.0
const HALF := 260.0
const GRID := 520          # 1 m cells for heights and the grass field
const MESH_STEP := 2       # the drawn ground: a vertex every 2 m
const PLAY_HALF := 238.0   # where the invisible walls stand

const CASTLE := Vector2(0, 0)
const START := Vector3(0, 0, 52)
# the outlying ruins: name in ruins.glb, where, turned how much (degrees), how wide a flat they need
const RUINS := [
	{"mesh": "Ruin_Chapel", "at": Vector2(125, -55), "rot": 30.0, "r": 14.0},
	{"mesh": "Ruin_Watchtower", "at": Vector2(-135, -75), "rot": 0.0, "r": 12.0},
	{"mesh": "Ruin_WallGate", "at": Vector2(75, 128), "rot": -20.0, "r": 16.0},
	{"mesh": "Ruin_StoneCircle", "at": Vector2(-115, 118), "rot": 0.0, "r": 13.0},
]
# where the enemies come from: pools of bm Tripo monsters (assets/monsters)
const SHRINES := [
	{"at": Vector2(66, 32), "pool": ["goblin_green_1", "goblin_red_armored_1"]},
	{"at": Vector2(-64, 40), "pool": ["possessed_man_1", "possessed_woman_2"]},
	{"at": Vector2(38, -78), "pool": ["kobold_armored_1", "goblin_green_1"]},
	{"at": Vector2(-44, -86), "pool": ["spider_black", "goblin_red_armored_1"]},
	{"at": Vector2(155, 22), "pool": ["goatman_black", "kobold_armored_1"]},
	{"at": Vector2(-168, 12), "pool": ["plague_knight_red", "possessed_man_1"]},
	{"at": Vector2(104, 168), "pool": ["werewolf_brown", "goatman_black"]},
	{"at": Vector2(-28, 172), "pool": ["velscour_knight_1", "plague_knight_red"]},
	{"at": Vector2(175, -140), "pool": ["night_demon_red", "spider_black"]},
	{"at": Vector2(-115, 118), "pool": ["skeleton_knight_giant", "bone_golem"], "boss": true},
]
const PATHS := [
	[Vector2(0, 26), Vector2(0, 72), Vector2(40, 112), Vector2(75, 128)],
	[Vector2(0, 72), Vector2(-60, 102), Vector2(-115, 118)],
	[Vector2(27, 0), Vector2(82, -18), Vector2(125, -55)],
	[Vector2(-27, 4), Vector2(-80, -36), Vector2(-135, -75)],
	[Vector2(0, 72), Vector2(66, 32)],
	[Vector2(-27, 4), Vector2(-64, 40)],
]

var heights := PackedFloat32Array()
var grass := PackedFloat32Array()
var grass_short := PackedFloat32Array()   # 1 where the tall wild grass is kept down (roads, ruins, shrines: places to fight)
var h_min := 0.0
var h_max := 1.0
var sun: DirectionalLight3D
var env: Environment
var templates := {}    # mesh name in ruins.glb -> Mesh
var shrine_nodes := []
var grass_mats: Array[ShaderMaterial] = []
var grass_count := 0
var motes: GPUParticles3D

var _noise := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _flats := []


func _init() -> void:
	inst = self


func build() -> void:
	_noise.seed = 1337
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.0042
	_noise.fractal_octaves = 4
	_detail.seed = 99
	_detail.frequency = 0.045
	_flats = [{"at": CASTLE, "r": 44.0, "blend": 40.0, "h": 0.0}]
	for r in RUINS:
		_flats.append({"at": r.at, "r": r.r, "blend": 22.0, "h": _raw(r.at.x, r.at.y)})
	for s in SHRINES:
		if not s.get("boss", false):
			_flats.append({"at": s.at, "r": 7.0, "blend": 14.0, "h": _raw(s.at.x, s.at.y)})
	_build_heights()
	_build_sky()
	_build_ground()
	_load_ruins()
	_build_grass()
	_scatter()
	_build_shrines()
	_build_walls()
	_build_motes()


# ---- the shape of the land ------------------------------------------------------------------------------------------

func _raw(x: float, z: float) -> float:
	var h := _noise.get_noise_2d(x, z) * 17.0 + 4.0
	var e: float = max(absf(x), absf(z))
	h += smoothstep(195.0, 258.0, e) * 34.0   # hills close the fields in
	return h


func _height_fn(x: float, z: float) -> float:
	var h := _raw(x, z) + _detail.get_noise_2d(x, z) * 0.6
	for f in _flats:
		var d: float = Vector2(x, z).distance_to(f.at)
		var t := smoothstep(f.r, f.r + f.blend, d)
		h = lerpf(f.h, h, t)
	return h


func _path_dist(p: Vector2) -> float:
	var best := 1e9
	for path in PATHS:
		for i in path.size() - 1:
			var a: Vector2 = path[i]
			var b: Vector2 = path[i + 1]
			var ab := b - a
			var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
			best = minf(best, p.distance_to(a + ab * t))
	return best


func _build_heights() -> void:
	var n := GRID + 1
	heights.resize(n * n)
	grass.resize(n * n)
	grass_short.resize(n * n)
	h_min = 1e9
	h_max = -1e9
	for j in n:
		var z := -HALF + j
		for i in n:
			var x := -HALF + i
			var h := _height_fn(x, z)
			heights[j * n + i] = h
			h_min = minf(h_min, h)
			h_max = maxf(h_max, h)
			var p := Vector2(x, z)
			var pd := _path_dist(p)
			var g := smoothstep(1.4, 3.2, pd)
			var sh := 1.0 - smoothstep(3.5, 7.0, pd)
			for sp in SHRINES:
				sh = maxf(sh, 1.0 - smoothstep(12.0, 22.0, p.distance_to(sp.at)))
			for r in RUINS:
				sh = maxf(sh, 1.0 - smoothstep(float(r.r) + 2.0, float(r.r) + 10.0, p.distance_to(r.at)))
			grass_short[j * n + i] = sh
			# no grass on the courtyard paving, the keep's floor, or under the walls
			if absf(x) < 3.6 and z > -7.0 and z < 25.0:
				g = 0.0
			if absf(x) < 10.0 and absf(z) < 4.6:
				g = 0.0
			if absf(x) < 9.2 and z < -6.8 and z > -20.2:
				g = 0.0
			grass[j * n + i] = g


## Ground height anywhere (bilinear over the 1 m grid).
func height_at(x: float, z: float) -> float:
	var n := GRID + 1
	var fx := clampf(x + HALF, 0.0, GRID - 0.001)
	var fz := clampf(z + HALF, 0.0, GRID - 0.001)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var v := fz - j
	var a := heights[j * n + i]
	var b := heights[j * n + i + 1]
	var c := heights[(j + 1) * n + i]
	var d := heights[(j + 1) * n + i + 1]
	return lerpf(lerpf(a, b, u), lerpf(c, d, u), v)


func normal_at(x: float, z: float) -> Vector3:
	var hx := height_at(x + 1.0, z) - height_at(x - 1.0, z)
	var hz := height_at(x, z + 1.0) - height_at(x, z - 1.0)
	return Vector3(-hx, 2.0, -hz).normalized()


func _tex(name: String) -> Texture2D:
	return load("res://assets/tex/%s.webp" % name)


func _build_ground() -> void:
	var n := GRID / MESH_STEP + 1
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	verts.resize(n * n)
	norms.resize(n * n)
	cols.resize(n * n)
	for j in n:
		for i in n:
			var x := -HALF + i * MESH_STEP
			var z := -HALF + j * MESH_STEP
			var k := j * n + i
			verts[k] = Vector3(x, height_at(x, z), z)
			norms[k] = normal_at(x, z)
			var path := 1.0 - smoothstep(1.2, 3.4, _path_dist(Vector2(x, z)))
			cols[k] = Color(path, 0, 0)
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			idx.append_array([a, a + 1, a + n, a + 1, a + n + 1, a + n])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/terrain.gdshader")
	mat.set_shader_parameter("grass_a", _tex("grass_1_c"))
	mat.set_shader_parameter("grass_a_n", _tex("grass_1_d"))
	mat.set_shader_parameter("grass_b", _tex("grass_2_c"))
	mat.set_shader_parameter("dirt", _tex("dirt_1_c"))
	mat.set_shader_parameter("dirt_n", _tex("dirt_1_d"))
	mat.set_shader_parameter("rock", _tex("stone_c"))
	mat.set_shader_parameter("rock_n", _tex("stone_d"))
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = mesh
	add_child(mi)
	# collision: the 1 m heights as a height map
	var body := StaticBody3D.new()
	body.name = "GroundBody"
	var shape := HeightMapShape3D.new()
	shape.map_width = GRID + 1
	shape.map_depth = GRID + 1
	shape.map_data = heights
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


# ---- noon ------------------------------------------------------------------------------------------------------------

func _build_sky() -> void:
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-66, -32, 0)   # high: it's noon, and it stays noon
	sun.light_color = Color(1.0, 0.97, 0.9)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 160.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_blur = 1.2
	add_child(sun)
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.fog_enabled = true
	env.fog_light_color = Color(0.68, 0.79, 0.92)
	env.fog_density = 0.0011
	env.fog_aerial_perspective = 0.55
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.04
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


# ---- the ruins from Blender -------------------------------------------------------------------------------------------

func _stone(tex: String, scale := Vector2(0.25, 0.4375), top := 0.3, moss := 0.55, tint := Color(1, 1, 1)) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/stone.gdshader")
	m.set_shader_parameter("albedo_tex", _tex(tex + "_c"))
	m.set_shader_parameter("normal_tex", _tex(tex + "_d"))
	m.set_shader_parameter("moss_tex", _tex("moss_1_c"))
	m.set_shader_parameter("scale", scale)
	m.set_shader_parameter("top_scale", top)
	m.set_shader_parameter("moss", moss)
	m.set_shader_parameter("tint", tint)
	return m


var _mats := {}


func material_for(name: String) -> Material:
	if _mats.has(name):
		return _mats[name]
	var m: Material
	match name:
		"Stone_Ashlar":
			m = _stone("ashlar")
		"Stone_Rubble":
			m = _stone("rubble", Vector2(0.3, 0.52), 0.35, 0.45)
		"Flagstone":
			m = _stone("road_flag", Vector2(0.3, 0.3), 0.3, 0.25)
		"Stone_Dark":
			m = _stone("ph_keep_wall", Vector2(0.25, 0.4375), 0.3, 0.6, Color(1.25, 1.2, 1.15))
		"Rock":
			m = _stone("stone", Vector2(0.2, 0.2), 0.2, 0.35, Color(0.95, 0.95, 0.92))
		"Bark":
			var sm := StandardMaterial3D.new()
			sm.albedo_texture = _tex("bark_2_c")
			sm.normal_enabled = true
			sm.normal_texture = _tex("bark_2_d")
			sm.uv1_triplanar = true
			sm.uv1_scale = Vector3(0.6, 0.6, 0.6)
			sm.roughness = 0.95
			m = sm
		"Leaves":
			var lm := ShaderMaterial.new()
			lm.shader = load("res://shaders/foliage.gdshader")
			lm.set_shader_parameter("leaf_tex", _tex("leaves_2_c"))
			m = lm
		"PineNeedles":
			var pm := ShaderMaterial.new()
			pm.shader = load("res://shaders/foliage.gdshader")
			pm.set_shader_parameter("leaf_tex", _tex("pine_2_c"))
			pm.set_shader_parameter("color_a", Color(0.07, 0.2, 0.1))
			pm.set_shader_parameter("color_b", Color(0.14, 0.3, 0.13))
			pm.set_shader_parameter("sway", 0.06)
			m = pm
		_:
			m = _stone("ashlar")
	_mats[name] = m
	return m


func _restyle(mesh: Mesh) -> void:
	for s in mesh.get_surface_count():
		var old := mesh.surface_get_material(s)
		var nm := old.resource_name if old else ""
		mesh.surface_set_material(s, material_for(nm.split(".")[0]))


func _load_ruins() -> void:
	var path := "res://assets/ruins/ruins.glb"
	if not ResourceLoader.exists(path):
		push_warning("ruins.glb missing: the fields stand empty")
		return
	var root: Node3D = load(path).instantiate()
	var castle := Node3D.new()
	castle.name = "Castle"
	add_child(castle)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var nm: String = mi.name
		var mesh: Mesh = mi.mesh
		_restyle(mesh)
		if nm.begins_with("Ruin_") or nm.begins_with("Spawn_") or nm.begins_with("Tree_") or nm.begins_with("Rock_") or nm.begins_with("Bush_"):
			templates[nm] = mesh
			continue
		var m := MeshInstance3D.new()
		m.name = nm
		m.mesh = mesh
		var xf: Transform3D = mi.transform
		var up: Node = mi.get_parent()
		while up != null and up != root and up is Node3D:
			xf = (up as Node3D).transform * xf
			up = up.get_parent()
		m.transform = root.transform * xf
		castle.add_child(m)
		m.create_trimesh_collision()
	root.free()
	for r in RUINS:
		if not templates.has(r.mesh):
			continue
		var m := MeshInstance3D.new()
		m.name = r.mesh
		m.mesh = templates[r.mesh]
		m.position = Vector3(r.at.x, height_at(r.at.x, r.at.y) - 0.15, r.at.y)
		m.rotation_degrees.y = r.rot
		add_child(m)
		m.create_trimesh_collision()


# ---- grass, trees, rocks ------------------------------------------------------------------------------------------------

## The grass: layers of clumps modelled in Blender (assets/grass/grass.glb), each a MultiMesh grid that follows the hero
## (shaders/grass.gdshader places, sizes, tints and sways them). A grid instance holds only its whole-number cell offset
## from the hero's cell, so every clump is tied to a cell of the land and never changes as the grid moves.
func _build_grass() -> void:
	var glb: Node = load("res://assets/grass/grass.glb").instantiate()
	var meshes := {}
	for mi in glb.find_children("*", "MeshInstance3D", true, false):
		meshes[String(mi.name)] = (mi as MeshInstance3D).mesh
	glb.free()
	# the field texture: r height (0..1 over the land's range), g how much grass grows, b keep it short (fighting ground)
	var n := GRID + 1
	var img := Image.create(n, n, false, Image.FORMAT_RGBF)
	var span := maxf(0.001, h_max - h_min)
	for j in n:
		for i in n:
			img.set_pixel(i, j, Color((heights[j * n + i] - h_min) / span, grass[j * n + i], grass_short[j * n + i]))
	var field := ImageTexture.create_from_image(img)
	var ga := _average(_tex("grass_1_c"), Color(0.28, 0.36, 0.14))
	var gb := _average(_tex("grass_2_c"), Color(0.32, 0.38, 0.16))
	var shader: Shader = load("res://shaders/grass.gdshader")
	for layer in Main.grass_layers:
		var L: Dictionary = layer
		var mesh: Mesh = meshes.get(L.mesh)
		if mesh == null:
			push_warning("grass.glb has no %s" % L.mesh)
			continue
		var sp: float = L.spacing
		var r_out: float = L.r_out + sp * 2.0
		var r_in: float = maxf(0.0, L.get("r_in", 0.0) - L.get("band_in", 0.0) - sp * 2.0)
		var cells := int(ceil(r_out / sp))
		var offs := PackedVector2Array()
		for j in range(-cells, cells + 1):
			for i in range(-cells, cells + 1):
				var d := Vector2(i, j).length() * sp
				if d <= r_out and d >= r_in:
					offs.append(Vector2(i, j))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = offs.size()
		for k in offs.size():
			mm.set_instance_transform(k, Transform3D.IDENTITY)
			mm.set_instance_custom_data(k, Color(offs[k].x, 0, offs[k].y, 0))
		mm.custom_aabb = AABB(Vector3(-HALF, -50, -HALF), Vector3(SIZE, 200, SIZE))
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("field", field)
		mat.set_shader_parameter("field_origin", Vector2(-HALF - 0.5, -HALF - 0.5))
		mat.set_shader_parameter("field_size", float(n))
		mat.set_shader_parameter("h_min", h_min)
		mat.set_shader_parameter("h_range", span)
		mat.set_shader_parameter("ground_a", ga)
		mat.set_shader_parameter("ground_b", gb)
		mat.set_shader_parameter("spacing", sp)
		mat.set_shader_parameter("r_in", L.get("r_in", 0.0))
		mat.set_shader_parameter("band_in", L.get("band_in", 4.0))
		mat.set_shader_parameter("r_out", L.r_out)
		mat.set_shader_parameter("band_out", L.get("band_out", 5.0))
		mat.set_shader_parameter("salt", L.get("salt", 0))
		mat.set_shader_parameter("size", L.get("size", 1.0))
		mat.set_shader_parameter("patch_freq", L.get("patch_freq", 0.0))
		mat.set_shader_parameter("patch_cover", L.get("patch_cover", 1.0))
		mat.set_shader_parameter("patch_fill", L.get("patch_fill", 1.0))
		mat.set_shader_parameter("widen", L.get("widen", 0.0))
		mat.set_shader_parameter("thin", L.get("thin", 1.0))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Grass_" + String(L.mesh)
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		grass_mats.append(mat)
		grass_count += offs.size()
	print("grass: %d clumps in %d layers" % [grass_count, grass_mats.size()])


## A picture's average colour (in its own sRGB), for the grass to blend into the ground under it.
func _average(tex: Texture2D, fallback: Color) -> Color:
	if tex == null:
		return fallback
	var img := tex.get_image()
	if img == null or img.is_empty():
		return fallback
	if img.is_compressed() and img.decompress() != OK:
		return fallback
	var sum := Color(0, 0, 0, 0)
	var k := 0
	var step := maxi(1, img.get_width() / 64)
	for y in range(0, img.get_height(), step):
		for x in range(0, img.get_width(), step):
			sum += img.get_pixel(x, y)
			k += 1
	return Color(sum.r / k, sum.g / k, sum.b / k) if k > 0 else fallback


func follow(pos: Vector3) -> void:
	for m in grass_mats:
		m.set_shader_parameter("center", pos)
	if motes:
		motes.global_position = pos + Vector3(0, 2, 0)


func _clear_of_things(p: Vector2, margin: float) -> bool:
	if p.length() < 46.0 + margin:
		return false
	for r in RUINS:
		if p.distance_to(r.at) < r.r + 5.0 + margin:
			return false
	for s in SHRINES:
		if p.distance_to(s.at) < 9.0 + margin:
			return false
	if _path_dist(p) < 3.5 + margin:
		return false
	if absf(p.x) > PLAY_HALF - 4.0 or absf(p.y) > PLAY_HALF - 4.0:
		return false
	return true


func _scatter() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var groves := FastNoiseLite.new()
	groves.seed = 17
	groves.frequency = 0.012
	var kinds := {"Tree_Oak_0": [], "Tree_Oak_1": [], "Tree_Oak_2": [], "Tree_Pine_0": [], "Tree_Pine_1": [], "Rock_0": [], "Rock_1": [], "Rock_2": [], "Rock_3": [], "Bush_0": [], "Bush_1": []}
	var trees_body := StaticBody3D.new()
	trees_body.name = "Trees"
	add_child(trees_body)
	var tries := 0
	var placed := 0
	while placed < 700 and tries < 20000:
		tries += 1
		var p := Vector2(rng.randf_range(-PLAY_HALF, PLAY_HALF), rng.randf_range(-PLAY_HALF, PLAY_HALF))
		var g := groves.get_noise_2d(p.x, p.y)
		var edge := maxf(absf(p.x), absf(p.y)) > 190.0
		if g < 0.15 and not edge and rng.randf() > 0.06:
			continue
		if not _clear_of_things(p, 1.0):
			continue
		var pine := g > 0.42 or edge
		var key: String = ("Tree_Pine_%d" % rng.randi_range(0, 1)) if pine else ("Tree_Oak_%d" % rng.randi_range(0, 2))
		var s := rng.randf_range(0.85, 1.3)
		var y := height_at(p.x, p.y) - 0.1
		kinds[key].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(p.x, y, p.y)))
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.38 * s
		cyl.height = 6.0
		cs.shape = cyl
		cs.position = Vector3(p.x, y + 3.0, p.y)
		trees_body.add_child(cs)
		placed += 1
	# rocks: some alone in the grass, some near the ruins
	for i in 260:
		var p := Vector2(rng.randf_range(-PLAY_HALF, PLAY_HALF), rng.randf_range(-PLAY_HALF, PLAY_HALF))
		if not _clear_of_things(p, 0.0):
			continue
		var key := "Rock_%d" % (rng.randi_range(0, 3) if rng.randf() < 0.85 else 2)
		var s := rng.randf_range(0.6, 1.3)
		var y := height_at(p.x, p.y) - 0.2 * s
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.2, 0.2))).scaled(Vector3.ONE * s)
		kinds[key].append(Transform3D(b, Vector3(p.x, y, p.y)))
		if key != "Rock_0":
			var cs := CollisionShape3D.new()
			var sph := SphereShape3D.new()
			sph.radius = {"Rock_1": 1.6, "Rock_2": 2.6, "Rock_3": 1.2}[key] * s
			cs.shape = sph
			cs.position = Vector3(p.x, y, p.y)
			trees_body.add_child(cs)
	for i in 500:
		var p := Vector2(rng.randf_range(-PLAY_HALF, PLAY_HALF), rng.randf_range(-PLAY_HALF, PLAY_HALF))
		if not _clear_of_things(p, -1.5):
			continue
		var s := rng.randf_range(0.7, 1.4)
		kinds["Bush_%d" % rng.randi_range(0, 1)].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(p.x, height_at(p.x, p.y) - 0.15, p.y)))
	for key in kinds:
		if not templates.has(key) or kinds[key].is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = templates[key]
		mm.instance_count = kinds[key].size()
		for k in kinds[key].size():
			mm.set_instance_transform(k, kinds[key][k])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = key
		mmi.multimesh = mm
		if key.begins_with("Bush"):
			mmi.visibility_range_end = 140.0
		add_child(mmi)


# ---- shrines, walls, motes ------------------------------------------------------------------------------------------------

func _build_shrines() -> void:
	for s in SHRINES:
		var sh := Shrine.new()
		sh.pool = s.pool
		sh.boss = s.get("boss", false)
		add_child(sh)
		var y := height_at(s.at.x, s.at.y)
		sh.global_position = Vector3(s.at.x, y, s.at.y)
		sh.setup(templates.get("Spawn_Shrine") if not sh.boss else null)
		shrine_nodes.append(sh)


func _build_walls() -> void:
	var body := StaticBody3D.new()
	body.name = "Bounds"
	add_child(body)
	for k in 4:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(SIZE, 200, 2)
		cs.shape = b
		cs.rotation.y = k * PI / 2
		cs.position = Vector3(sin(k * PI / 2), 0, cos(k * PI / 2)) * (PLAY_HALF + 1.0)
		body.add_child(cs)


func _build_motes() -> void:
	# pollen and seeds drifting in the noon light around wherever you are
	motes = GPUParticles3D.new()
	motes.name = "Motes"
	motes.amount = 160 if not Main.lite else 60
	motes.lifetime = 9.0
	motes.preprocess = 9.0
	motes.local_coords = false
	motes.visibility_aabb = AABB(Vector3(-40, -10, -40), Vector3(80, 30, 80))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(28, 5, 28)
	pm.direction = Vector3(1, 0.2, 0.4)
	pm.spread = 40.0
	pm.initial_velocity_min = 0.2
	pm.initial_velocity_max = 0.7
	pm.gravity = Vector3(0, -0.02, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	motes.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.07)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = FX.dot()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.98, 0.85, 0.75)
	m.emission_enabled = true
	m.emission = Color(1, 0.95, 0.8)
	m.emission_energy_multiplier = 0.6
	# a mote drifting right past the lens would be a big soft blob: gone within 1 m of the camera, whole from 3 m
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 1.0
	m.distance_fade_max_distance = 3.0
	q.material = m
	motes.draw_pass_1 = q
	add_child(motes)
