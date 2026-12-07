# The demo: builds the land, shows the hero select with your hero standing in the grass in front of the castle, then puts
# you in the world. Esc pauses (resume, change hero, quit).
class_name Main
extends Node3D

static var inst: Main
static var playing := false
static var paused := false
static var lite := false          # in a browser or on a phone: lighter shadows, grass and crowds
static var phone := false
# the grass layers (see World._build_grass): a dense near grid, a coarser far grid, wild tufts and flowers in patches
static var grass_layers := [
	{"mesh": "GrassNear", "spacing": 0.2, "r_out": 20.0, "band_out": 6.0, "salt": 0},
	{"mesh": "GrassFar", "spacing": 0.4, "r_in": 20.0, "band_in": 6.0, "r_out": 58.0, "band_out": 12.0, "salt": 100, "widen": 0.35},
	{"mesh": "GrassTuft", "spacing": 1.3, "r_out": 40.0, "band_out": 8.0, "salt": 200, "size": 0.9, "patch_freq": 0.05, "patch_cover": 0.38, "patch_fill": 0.8},
	{"mesh": "Flower", "spacing": 0.7, "r_out": 32.0, "band_out": 8.0, "salt": 300, "size": 1.7, "patch_freq": 0.06, "patch_cover": 0.45, "patch_fill": 0.75},
]

var world: World
var fx_root: Node3D
var player: Player
var hud: Hud
var menu: HeroMenu
var pause_menu: PauseMenu
var menu_cam: Camera3D
var preview: HeroBody
var preview_turn := 0.0
var kills := 0
var _show_t := 0.0
var _was_captured := false
var touch: TouchControls

const PREVIEW_AT := Vector3(3.0, 0.0, 47.0)


func _init() -> void:
	inst = self


func _ready() -> void:
	_input_map()
	_platform()
	fx_root = Node3D.new()
	fx_root.name = "FX"
	add_child(fx_root)
	FX.root = fx_root
	world = World.new()
	world.name = "World"
	add_child(world)
	world.build()
	_after_world()
	menu_cam = Camera3D.new()
	menu_cam.name = "MenuCam"
	menu_cam.fov = 38.0
	menu_cam.far = 900.0
	add_child(menu_cam)
	hud = Hud.new()
	add_child(hud)
	hud.visible = false
	menu = HeroMenu.new()
	add_child(menu)
	menu.preview_changed.connect(_show_preview)
	menu.play_pressed.connect(start)
	pause_menu = PauseMenu.new()
	add_child(pause_menu)
	touch = TouchControls.new()
	add_child(touch)
	open_menu()
	for a in OS.get_cmdline_user_args():
		if a == "--test" or a == "--grip" or a.begins_with("--shots=") or a.begins_with("--grass=") or a.begins_with("--moves="):
			add_child(TestDriver.new())


func _input_map() -> void:
	var keys := {"forward": [KEY_W, KEY_UP], "back": [KEY_S, KEY_DOWN], "left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT]}
	for a in keys:
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.2)
		for k in keys[a]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(a, ev)


## Phones and browsers get lighter settings; phones get the touch controls and a bigger interface.
func _platform() -> void:
	var args := OS.get_cmdline_user_args()
	phone = OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") or "--touch" in args
	lite = phone or OS.has_feature("web") or "--lite" in args
	if lite:
		grass_layers = [
			{"mesh": "GrassNear", "spacing": 0.22, "r_out": 12.0, "band_out": 4.0, "salt": 0, "thin": 0.72},
			{"mesh": "GrassFar", "spacing": 0.55, "r_in": 12.0, "band_in": 4.0, "r_out": 34.0, "band_out": 8.0, "salt": 100, "widen": 0.45},
			{"mesh": "GrassTuft", "spacing": 1.8, "r_out": 26.0, "band_out": 6.0, "salt": 200, "size": 0.9, "patch_freq": 0.05, "patch_cover": 0.38, "patch_fill": 0.85},
			{"mesh": "Flower", "spacing": 1.1, "r_out": 22.0, "band_out": 6.0, "salt": 300, "size": 1.7, "patch_freq": 0.06, "patch_cover": 0.42, "patch_fill": 0.8},
		]
		Shrine.total_cap = 18
		RenderingServer.directional_shadow_atlas_set_size(4096, true)
	if phone:
		grass_layers = [
			{"mesh": "GrassNear", "spacing": 0.32, "r_out": 8.0, "band_out": 3.0, "salt": 0},
			{"mesh": "GrassFar", "spacing": 0.6, "r_in": 8.0, "band_in": 3.0, "r_out": 22.0, "band_out": 6.0, "salt": 100, "widen": 0.5},
			{"mesh": "GrassTuft", "spacing": 2.4, "r_out": 16.0, "band_out": 4.0, "salt": 200, "size": 0.9, "patch_freq": 0.05, "patch_cover": 0.38, "patch_fill": 0.9},
			{"mesh": "Flower", "spacing": 1.5, "r_out": 14.0, "band_out": 4.0, "salt": 300, "size": 1.7, "patch_freq": 0.06, "patch_cover": 0.42, "patch_fill": 0.85},
		]
		Shrine.total_cap = 14
		RenderingServer.directional_shadow_atlas_set_size(2048, true)
		get_window().content_scale_size = Vector2i(1040, 560)
		get_viewport().scaling_3d_scale = 0.62
		TouchControls.active = true
		TouchControls.locked = true


func _after_world() -> void:
	if lite:
		world.sun.directional_shadow_max_distance = 70.0 if not phone else 45.0
		world.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		world.env.ssao_enabled = false
		world.env.ssil_enabled = false
		world.env.sdfgi_enabled = false
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		# the browser's renderer has no ambient occlusion, so the same light reads washed out and lime: settle it
		world.env.tonemap_exposure = 0.9
		world.env.adjustment_saturation = 0.93


# ---- the hero select ------------------------------------------------------------------------------------------------

func open_menu() -> void:
	playing = false
	paused = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if player:
		Player.inst = null
		player.queue_free()
		player = null
	for n in fx_root.get_children():
		if n is Projectile and n.kind != "orb":
			n.queue_free()
	hud.visible = false
	menu_cam.current = true
	menu.open()


func _show_preview(id: String, slots: Dictionary, gear: Dictionary) -> void:
	var turn := preview.rotation.y if preview else PI + 0.5
	if preview:
		preview.queue_free()
	preview = HeroBody.new()
	add_child(preview)
	preview.build(id, slots, gear)
	var at := PREVIEW_AT
	at.y = world.height_at(at.x, at.z)
	preview.global_position = at
	preview.rotation.y = turn
	world.follow(at)
	_show_t = 0.0


func _process(delta: float) -> void:
	# in a browser, Esc lets go of the mouse before the game sees the key: treat losing the mouse as Esc
	if playing and not paused and not TouchControls.active and OS.has_feature("web"):
		var cap := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		if _was_captured and not cap:
			set_paused(true)
		_was_captured = cap
	if preview and not playing:
		preview.rotation.y += delta * 0.35
		_show_t += delta
		var h := preview.height
		var at := preview.global_position
		# the hero a little right of centre, between the two menu panels
		var eye := at + Vector3(-0.15, h * 0.62, 3.0 + h * 0.55)
		menu_cam.global_position = eye
		menu_cam.look_at(at + Vector3(-0.55, h * 0.5, 0), Vector3.UP)


## Swings once with the chosen weapon, so the select shows how it fights.
func preview_flourish() -> void:
	if preview == null:
		return
	var clip := ""
	match preview.style:
		"two_hand":
			clip = "Sword_Attack"
		"sword_board":
			clip = "L_Chop"
		"lance", "spear":
			clip = "Punch_Cross"
		"daggers", "blade":
			clip = "Sword_Regular_A"
		"bow":
			clip = "Spell_Simple_Shoot"
		"boomerang":
			clip = "OverhandThrow"
	if clip == "":
		return
	preview.play(clip, 0.1, 1.0, true)
	var back := preview.idle_clip()
	var p := preview
	get_tree().create_timer(preview.clip_len(clip) * 0.92).timeout.connect(func():
		if is_instance_valid(p) and p.cur == clip:
			p.play(back, 0.3))


# ---- playing -----------------------------------------------------------------------------------------------------------

func start(id: String, slots: Dictionary, gear: Dictionary) -> void:
	menu.close()
	if preview:
		preview.queue_free()
		preview = null
	if player:
		player.queue_free()   # only ever one hero in the field
	player = Player.new()
	player.name = "Player"
	add_child(player)
	var at := World.START
	at.y = world.height_at(at.x, at.z) + 0.1
	player.global_position = at
	player.setup(id, slots, gear)
	player.kills = kills
	hud.bind(player)
	hud.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if TouchControls.active else Input.MOUSE_MODE_CAPTURED
	_was_captured = false
	playing = true
	paused = false
	FX.pillar(at, DB.CLASS_INFO[player.cls].color, 6.0, 1.0, 1.0)


func set_paused(on: bool) -> void:
	if not playing:
		return
	paused = on
	get_tree().paused = on
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on or TouchControls.active else Input.MOUSE_MODE_CAPTURED
	_was_captured = false
	pause_menu.visible = on


func on_enemy_died(e: Enemy) -> void:
	kills += 1
	if player:
		player.kills = kills
	if e.boss:
		FX.text(e.center() + Vector3(0, 2, 0), "Champion slain!", Color(1, 0.85, 0.4))
		for i in 3:
			Projectile.orb(e.global_position + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5)))
	elif randf() < 0.3:
		Projectile.orb(e.global_position)
