# For checking the demo without hands on the keys (not used in play):
#   -- --test          builds all the bodies with swapped pieces, then plays every class: every skill, combos, rolls, kills
#   -- --shots=<dir>   a windowed tour that saves pictures: the hero select, then the field with several classes fighting
#   -- --grass=<dir>   pictures of the grass, and a check that it holds still while its grid steps after the hero
#   -- --grip          on every spear and two-handed hero, how far the left hand strays from the shaft in each clip
#   -- --moves=<dir>   each fighting style's combo and skills, filmed frame by frame from the side and the front
class_name TestDriver
extends Node

var errors := 0
var shots_dir := ""
var grass_mode := false
var grip_mode := false
var moves_mode := false
var n := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots_dir = a.substr(8)
		if a.begins_with("--grass="):
			shots_dir = a.substr(8)
			grass_mode = true
		if a == "--grip":
			grip_mode = true
		if a.begins_with("--moves="):
			shots_dir = a.substr(8)
			moves_mode = true
	await get_tree().process_frame
	await get_tree().process_frame
	if grip_mode:
		_grip_check()
	elif moves_mode:
		await _moves_tour()
	elif grass_mode:
		await _grass_tour()
	elif shots_dir != "":
		await _tour()
	else:
		await _sweep()
	get_tree().quit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, false).timeout


func _shot(name: String) -> void:
	if shots_dir == "":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	n += 1
	var p := "%s/%02d_%s.png" % [shots_dir, n, name]
	img.save_png(p)
	print("SHOT ", p)


func _near_shrine(i: int) -> Shrine:
	return World.inst.shrine_nodes[i]


func _fight_setup(shrine_i: int, count: int) -> void:
	var pl := Player.inst
	var s := _near_shrine(shrine_i)
	var at := s.global_position + Vector3(0, 0, 7)
	at.y = World.inst.height_at(at.x, at.z) + 0.2
	pl.global_position = at
	pl.yaw = 0.0
	pl.cam_yaw = 0.0
	for i in count:
		var e := s.spawn_one()
		if e:
			e.global_position = s.global_position + Vector3(randf_range(-2.5, 2.5), 0, randf_range(1.5, 3.5))


func _sweep() -> void:
	var main := Main.inst
	print("TEST bodies: ", DB.roster.size())
	var t0 := Time.get_ticks_msec()
	for id in DB.roster:
		var hb := HeroBody.new()
		add_child(hb)
		var donors := DB.slot_donors(id)
		var slots := {}
		for s in DB.SLOTS:
			slots[s] = donors[randi() % donors.size()]
		hb.build(id, slots)
		var meshes := hb.skel.find_children("slot_*", "MeshInstance3D", true, false).size()
		if meshes != 6 or hb.holders.get("main") == null:
			print("TEST BAD BODY ", id, " slots=", meshes, " holders=", hb.holders.keys())
		hb.queue_free()
		await get_tree().process_frame
	print("TEST bodies built in %d ms" % (Time.get_ticks_msec() - t0))
	var shrine_i := 0
	for cls in DB.CLASS_ORDER:
		var id: String = DB.heroes_of(cls)[0]
		main.menu.pick_class(cls)
		main.start(id, {}, {})
		await _wait(0.5)
		_fight_setup(shrine_i % 9, 3)
		shrine_i += 1
		await _wait(1.6)
		var pl := Player.inst
		for key in ["Q", "E", "R", "F"]:
			await _until_free(pl)
			pl.use_skill(key)
			await _wait(1.8)
		for i in 6:
			await _until_free(pl)
			pl.attack()
			await _wait(0.35)
		await _until_free(pl)
		pl.dodge()
		await _wait(0.8)
		pl.jump()
		await _wait(1.0)
		print("TEST %-10s %-12s hp %d/%d kills %d foes %d state %s" % [cls, id, pl.hp, pl.max_hp, main.kills, get_tree().get_nodes_in_group("enemies").size(), pl.state])
		main.open_menu()
		await _wait(0.2)
	if TouchControls.active:
		await _touch_check()
	# dying and coming back
	main.start(DB.heroes_of("bard")[0], {}, {})
	await _wait(0.3)
	Player.inst.take_damage(9999, Player.inst.global_position + Vector3(1, 0, 0))
	await _wait(4.0)
	print("TEST respawn state=", Player.inst.state, " hp=", Player.inst.hp)
	print("TEST DONE kills=", main.kills)


# touch events arrive in window pixels; the controls work in the stretched interface's units
func _win(at: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * at


func _finger(idx: int, at: Vector2, down: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.index = idx
	t.position = _win(at)
	t.pressed = down
	Input.parse_input_event(t)


func _slide(idx: int, at: Vector2, rel: Vector2) -> void:
	var d := InputEventScreenDrag.new()
	d.index = idx
	d.position = _win(at)
	d.relative = get_viewport().get_final_transform().basis_xform(rel)
	Input.parse_input_event(d)


## Real touch events through the touch controls: the stick walks, a drag turns the camera, the buttons fight.
func _touch_check() -> void:
	var main := Main.inst
	main.start(DB.heroes_of("lancer")[0], {}, {})
	await _wait(0.6)
	var pl := Player.inst
	var tc := TouchControls.inst
	var sz := tc.canvas.size
	var from := pl.global_position
	var c := Vector2(160, sz.y - 150)
	_finger(0, c, true)
	await get_tree().process_frame
	for i in 8:
		_slide(0, c + Vector2(0, -12.0 * (i + 1)), Vector2(0, -12))
		await get_tree().process_frame
	await _wait(1.2)
	var walked := pl.global_position.distance_to(from)
	_finger(0, c + Vector2(0, -96), false)
	var yaw0 := pl.cam_yaw
	var r := Vector2(sz.x * 0.6, sz.y * 0.35)
	_finger(1, r, true)
	for i in 6:
		_slide(1, r + Vector2(15.0 * (i + 1), 0), Vector2(15, 0))
		await get_tree().process_frame
	_finger(1, r + Vector2(90, 0), false)
	var turned := absf(pl.cam_yaw - yaw0)
	await _until_free(pl)
	var bl: Array = tc._buttons()
	var atk: Vector2 = bl[0].at
	_finger(2, atk, true)
	await get_tree().process_frame
	var attacked := pl.state == "act"
	await _wait(0.6)
	_finger(2, atk, false)
	await _until_free(pl)
	var q: Vector2 = bl[1].at
	_finger(3, q, true)
	await get_tree().process_frame
	_finger(3, q, false)
	var skilled: bool = pl.cds["Q"] > 0.0
	print("TEST touch walked %.1f m, camera turned %.2f rad, attack %s, Q skill %s, sprint %s" % [walked, turned, attacked, skilled, pl.touch_sprint])
	main.open_menu()
	await _wait(0.2)


func _until_free(pl: Player) -> void:
	var t := 0.0
	while pl.state != "free" and t < 4.0:
		await get_tree().process_frame
		t += get_process_delta_time()


func _tour() -> void:
	var main := Main.inst
	await _wait(1.5)
	await _shot("menu_paladin")
	main.menu.pick_class("lancer")
	await _wait(1.0)
	await _shot("menu_lancer")
	main.menu.pick_class("archer")
	main.menu._randomize()
	await _wait(1.0)
	await _shot("menu_archer_random")
	var tours := [["paladin", 0, "E"], ["lancer", 1, "Q"], ["archer", 2, "Q"], ["dragoon", 3, "Q"], ["boomerang", 4, "E"], ["ninja", 5, "F"], ["rogue", 6, "Q"], ["bard", 7, "R"]]
	for t in tours:
		main.menu.pick_class(t[0])
		main.start(main.menu.id, main.menu.slots, main.menu.gear)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		await _wait(0.6)
		if t[0] == "paladin":
			# the castle from the start, then the land
			await _wait(1.5)
			await _shot("start_view")
			var pl := Player.inst
			pl.cam_pitch = -0.08
			pl.cam_dist = 9.0
			pl.cam_yaw = PI * 0.8
			await _wait(1.2)
			await _shot("start_view_turned")
		_fight_setup(t[1], 3)
		await _wait(2.2)
		await _shot(t[0] + "_fight_start")
		Player.inst.use_skill(t[2])
		await _wait(0.45)
		await _shot(t[0] + "_skill")
		for i in 3:
			await _until_free(Player.inst)
			Player.inst.attack()
			await _wait(0.3)
		await _shot(t[0] + "_attack")
		main.open_menu()
		await _wait(0.3)
	# a wide look from high over the castle
	main.menu.pick_class("paladin")
	main.start(main.menu.id, {}, {})
	var pl2 := Player.inst
	pl2.global_position = Vector3(0, World.inst.height_at(0, 30) + 0.2, 30)
	pl2.cam_dist = 10.0
	pl2.cam_pitch = -0.45
	pl2.cam_yaw = 0.0
	await _wait(1.5)
	await _shot("castle_high")


func _place(at: Vector3, yaw: float, pitch: float, dist: float) -> void:
	var pl := Player.inst
	pl.global_position = Vector3(at.x, World.inst.height_at(at.x, at.z) + 0.1, at.z)
	pl.velocity = Vector3.ZERO
	pl.yaw = yaw
	pl.cam_yaw = yaw
	pl.cam_pitch = pitch
	pl.cam_dist = dist


func _grab() -> Image:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


## The share of pixels (lower 60% of the picture, where the grass is) that changed between two pictures.
func _changed(a: Image, b: Image) -> float:
	var w := a.get_width()
	var h := a.get_height()
	var changed := 0
	var total := 0
	for y in range(int(h * 0.4), h, 2):
		for x in range(0, w, 2):
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			total += 1
			if absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) > 0.1:
				changed += 1
	return float(changed) / maxf(1.0, total)


func _grass_tour() -> void:
	var main := Main.inst
	main.menu.pick_class("dragoon")
	main.start(main.menu.id, main.menu.slots, main.menu.gear)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("TEST grass clumps ", World.inst.grass_count)
	var views := [
		["hero_eye", Vector3(60, 0, 90), 2.4, 0.02, 3.2],
		["third_person", Vector3(60, 0, 90), 2.4, -0.22, 4.8],
		["wide", Vector3(60, 0, 90), 2.4, -0.42, 10.0],
		["toward_castle", Vector3(6, 0, 58), 0.0, -0.1, 5.5],
		["meadow", Vector3(-80, 0, 40), -1.2, -0.16, 5.0],
		["high", Vector3(30, 0, 110), 0.5, -0.7, 10.0],
	]
	for v in views:
		_place(v[1], v[2], v[3], v[4])
		await _wait(1.2)
		await _shot("grass_" + v[0])
	# the stability check: with the breeze held still, step the grid after the hero (not the camera or the hero's body)
	_place(Vector3(60, 0, 90), 2.4, -0.22, 4.8)
	await _wait(1.0)
	get_tree().paused = true
	for m in World.inst.grass_mats:
		m.set_shader_parameter("freeze_time", 7.0)
	var p0 := Player.inst.global_position
	World.inst.follow(p0)
	var a := await _grab()
	World.inst.follow(p0 + Vector3(0.37, 0, 0.29))
	var b := await _grab()
	World.inst.follow(p0 + Vector3(2.9, 0, -1.7))
	var b2 := await _grab()
	World.inst.follow(p0)
	var c := await _grab()
	a.save_png("%s/stable_a.png" % shots_dir)
	b2.save_png("%s/stable_b_stepped_3m.png" % shots_dir)
	c.save_png("%s/stable_c_back.png" % shots_dir)   # the grid stepped 3.4 m away and back again
	print("TEST grass stability: step 0.47 m changed %.2f%% of pixels, step 3.4 m %.2f%%, back again %.3f%%" % [_changed(a, b) * 100.0, _changed(a, b2) * 100.0, _changed(a, c) * 100.0])
	for m in World.inst.grass_mats:
		m.set_shader_parameter("freeze_time", -1.0)
	get_tree().paused = false
	# a run through the meadow, frame by frame
	_place(Vector3(60, 0, 90), 2.4, -0.22, 4.8)
	await _wait(0.5)
	Player.inst.touch_move = Vector2(0, -1)
	for i in 6:
		await _wait(0.25)
		await _shot("grass_run_%d" % i)
	Player.inst.touch_move = Vector2.ZERO


## The left hand on a two-handed shaft: its fist against the line of the right hand's item, frame by frame.
func _grip_check() -> void:
	for seat in [false, true]:
		print("GRIP seated: ", seat)
		_grip_pass(seat)


func _grip_pass(seat: bool) -> void:
	var clips := {"spear": ["SP_Guard", "SP_Jab", "SP_Lunge", "SP_Sweep", "SP_Barrage"], "two_hand": ["TH_Guard", "TH_Overhead", "TH_Sweep", "TH_Rising"]}
	for id in DB.roster:
		var st: String = DB.kit[id].style
		if not clips.has(st):
			continue
		var hb := HeroBody.new()
		add_child(hb)
		hb.build(id)
		var fl: Transform3D = hb._fist_xf("l")
		var fr: Transform3D = hb._fist_xf("r")
		var jl := hb.skel.find_bone("hand_l")
		var jr := hb.skel.find_bone("hand_r")
		var line := ""
		for c in clips[st]:
			var worst := 0.0
			var worst_t := 0.0
			var t := 0.0
			hb.play(c, 0.0, 1.0, true)
			while t <= DB.clip_dur(c) + 0.001:
				hb.anim.seek(t, true)
				hb._fix_pelvis()
				if seat:
					hb._seat = 1.0
					hb._seat_left_hand(0.0)
				# the item's frame from the bone itself (a BoneAttachment3D only catches up on the next frame)
				var it: Transform3D = hb.skel.global_transform * hb.skel.get_bone_global_pose(jr) * fr
				var y := it.basis.y.normalized()
				var p: Vector3 = (hb.skel.global_transform * hb.skel.get_bone_global_pose(jl) * fl).origin
				var d := p - it.origin
				var off := (d - y * d.dot(y)).length()
				if off > worst:
					worst = off
					worst_t = t
				t += 1.0 / 30.0
			line += "  %s %.3f@%.2f" % [c, worst, worst_t]
		print("GRIP ", id, " ms=", hb.motion_scale, line)
		hb.queue_free()


## Films a move: starts it, then saves a picture every "step" seconds of game time (slowed down) until the hero is free.
## "chain" more presses of attack during each blow, so a combo flows as it does in play.
func _film(tag: String, start: Callable, chain := 0, step := 0.1, face := 0.0, cam_off := 0.0, tail := 0.35) -> void:
	var pl := Player.inst
	Engine.time_scale = 0.4
	# with no foe about, a blow turns the hero to where the camera looks: hold both still for the film
	var hold := func():
		pl.yaw = face
		pl.body.rotation.y = face
		pl.cam_yaw = face + cam_off
	start.call()
	hold.call()
	var i := 0
	var t := 0.0
	var next := step
	var pressed := 0
	var pressed_in = null
	var log_lines := PackedStringArray()
	var free_t := 0.0   # keeps filming a moment after the move ends (a thrown spear coming back, the settle)
	while t < 6.0:
		await get_tree().process_frame
		t += get_process_delta_time()
		if pl.state == "act" and pressed < chain and pl.act.t > pl.act.dur * 0.5 and not is_same(pl.act, pressed_in):
			pressed_in = pl.act   # one press per blow, as a player would
			pl.attack()
			pressed += 1
		hold.call()
		if t >= next:
			next += step
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%s_%03d.jpg" % [shots_dir, tag, i], 0.92)
			log_lines.append("%s_%03d %s %.2f %.2f" % [tag, i, pl.body.cur, pl.body.anim.current_animation_position, t])
			i += 1
		if pl.state == "free" and t > 0.1 and not pl.queued:
			free_t += get_process_delta_time()
			if free_t >= tail:
				break
		else:
			free_t = 0.0
	Engine.time_scale = 1.0
	var f := FileAccess.open("%s/%s.txt" % [shots_dir, tag], FileAccess.WRITE)
	f.store_string("
".join(log_lines))
	f.close()
	print("MOVES ", tag, " frames ", i)


func _moves_tour() -> void:
	var main := Main.inst
	var spot := Vector3(60, 0, 90)
	Shrine.total_cap = 0   # no foes: nothing to turn toward, nothing in the way
	# [hero, what, how]: "combo" presses attack three times; a key uses that skill
	var plan := [["dragoon_m1", "combo"], ["dragoon_m1", "E"], ["dragoon_m1", "R"], ["dragoon_m1", "F"],
		["paladin_m1", "combo"], ["lancer_m1", "combo"], ["lancer_m1", "R"], ["lancer_m1", "F"], ["rogue_m1", "combo"], ["rogue_m1", "Q"],
		["archer_f1", "shot"], ["archer_f1", "Q"], ["archer_f1", "E"], ["boomerang_m1", "shot"], ["boomerang_m1", "Q"],
		["dragoon_f1", "combo"], ["paladin_f1", "combo"], ["ninja_m1", "combo"]]
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	for p in plan:
		var id: String = p[0]
		var wanted := only == ""
		for o in only.split(",", false):   # --only=a,b,c: any of these
			if ("%s_%s" % [id, p[1]]).contains(o):
				wanted = true
		if not wanted:
			continue
		main.menu.pick_class(DB.roster[id].cls)
		main.start(id, {}, {})
		Player.inst.aim_forward = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		for e in get_tree().get_nodes_in_group("enemies"):
			e.queue_free()
		for view in ["side", "front"]:
			_place(spot, 2.4, -0.06, 4.2)
			var pl := Player.inst
			var off := PI * 0.5 if view == "side" else PI * 0.85
			pl.cam_yaw = pl.yaw + off
			pl.combo = 0
			for k in pl.cds:
				pl.cds[k] = 0.0
			await _wait(0.9)
			var tag := "%s_%s_%s" % [id, p[1], view]
			match p[1]:
				"combo":
					await _film(tag, func(): pl.attack(), 2, 0.1, 2.4, off)
				"shot":
					await _film(tag, func(): pl.attack(), 0, 0.1, 2.4, off)
				_:
					await _film(tag, func(): pl.use_skill(p[1]), 0, 0.1, 2.4, off)
			for e in get_tree().get_nodes_in_group("enemies"):
				e.queue_free()
			await _wait(1.2)
		main.open_menu()   # lets this hero go before the next one comes on
		await _wait(0.3)
