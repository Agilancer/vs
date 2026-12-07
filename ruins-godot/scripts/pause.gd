# Esc while playing: the world stops; resume, go back to the hero select, or quit.
class_name PauseMenu
extends CanvasLayer


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.theme = HeroMenu.make_theme()
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.custom_minimum_size = Vector2(300, 0)
	panel.add_child(v)
	var t := Label.new()
	t.text = "Paused"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 30)
	v.add_child(t)
	var items := [["Resume", func(): Main.inst.set_paused(false)], ["Change Hero", func():
			visible = false
			Main.inst.open_menu()]]
	if not OS.has_feature("web"):
		items.append(["Quit", func(): get_tree().quit()])
	for b in items:
		var btn := Button.new()
		btn.text = b[0]
		btn.custom_minimum_size = Vector2(0, 44)
		btn.pressed.connect(b[1])
		v.add_child(btn)


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.physical_keycode == KEY_ESCAPE and Main.playing:
		Main.inst.set_paused(not Main.paused)
		get_viewport().set_input_as_handled()
