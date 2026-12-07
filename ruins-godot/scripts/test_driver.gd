# For checking the demo without hands on the keys (not used in play):
#   -- --test          builds all the bodies with swapped pieces, then plays every class: every skill, combos, rolls, kills
#   -- --shots=<dir>   a windowed tour that saves pictures: the hero select, then the field with several classes fighting
class_name TestDriver
extends Node

var errors := 0
var shots_dir := ""
var n := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots_dir = a.substr(8)
	await get_tree().process_frame
	await get_tree().process_frame
	if shots_dir != "":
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
