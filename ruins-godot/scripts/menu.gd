# The hero select: pick a class, one of its Bellmourn bodies, then dress them the way the bm game lets you, any of the six
# armour pieces worn from another body of the same class and sex, and the weapon, off hand, back shield, bowstring and lute
# swapped for others of the same kind. The hero stands in the grass behind the panels and turns.
class_name HeroMenu
extends CanvasLayer

signal preview_changed(id: String, slots: Dictionary, gear: Dictionary)
signal play_pressed(id: String, slots: Dictionary, gear: Dictionary)

# what each style may hold, by item kind (assets/data/kit.json props)
const MAIN_KINDS := {"two_hand": ["great_mace"], "sword_board": ["mace", "sword"], "blade": ["sword", "mace"], "daggers": ["dagger"],
	"spear": ["spear"], "lance": ["lance"], "bow": ["bow"], "boomerang": ["boomerang"]}
const OFF_KINDS := {"sword_board": ["kite", "tower"], "lance": ["tower", "kite"], "daggers": ["dagger"], "boomerang": ["boomerang"]}
const GEAR_NAMES := {"main": "Weapon", "off": "Off hand", "back": "On the back", "string": "Bowstring", "lute": "Lute"}

var cls := "paladin"
var id := ""
var slots := {}
var gear := {}

var root: Control
var class_btns := {}
var blurb: Label
var hero_grid: GridContainer
var slot_rows := {}
var gear_box: VBoxContainer
var name_label: Label
var sub_label: Label
var moves_label: Label
var _footer: VBoxContainer


static func make_theme() -> Theme:
	var t := Theme.new()
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.07, 0.06, 0.05, 0.8)
	panel.border_color = Color(0.78, 0.62, 0.36, 0.55)
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(6)
	panel.set_content_margin_all(16)
	t.set_stylebox("panel", "PanelContainer", panel)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.17, 0.14, 0.11, 0.92)
	normal.border_color = Color(0.5, 0.4, 0.25, 0.7)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(4)
	normal.set_content_margin_all(6)
	var hover := normal.duplicate()
	hover.bg_color = Color(0.26, 0.21, 0.15, 0.95)
	hover.border_color = Color(0.9, 0.72, 0.4, 0.9)
	var pressed := normal.duplicate()
	pressed.bg_color = Color(0.42, 0.32, 0.17, 0.98)
	pressed.border_color = Color(1.0, 0.82, 0.45, 1.0)
	t.set_stylebox("normal", "Button", normal)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("hover_pressed", "Button", pressed)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", Color(0.93, 0.89, 0.8))
	t.set_color("font_hover_color", "Button", Color(1, 0.95, 0.82))
	t.set_color("font_pressed_color", "Button", Color(1, 0.93, 0.7))
	t.set_color("font_hover_pressed_color", "Button", Color(1, 0.93, 0.7))
	t.set_color("font_color", "Label", Color(0.93, 0.89, 0.8))
	t.set_font_size("font_size", "Button", 15)
	t.set_font_size("font_size", "Label", 15)
	t.set_constant("outline_size", "Label", 4)
	t.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.6))
	return t


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = make_theme()
	add_child(root)
	_build_left()
	_build_right()
	_build_bottom()
	visible = false


func open() -> void:
	visible = true
	if id == "":
		pick_class(cls)
	else:
		_emit()


func close() -> void:
	visible = false


func _unhandled_input(ev: InputEvent) -> void:
	if visible and ev is InputEventKey and ev.pressed and not ev.echo and ev.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
		_play()


# ---- layout -------------------------------------------------------------------------------------------------------------------

func _panel(left: bool, w: float) -> VBoxContainer:
	var p := PanelContainer.new()
	p.anchor_top = 0.0
	p.anchor_bottom = 1.0
	p.anchor_left = 0.0 if left else 1.0
	p.anchor_right = p.anchor_left
	p.offset_top = 18
	p.offset_bottom = -18
	p.offset_left = 18 if left else -18 - w
	p.offset_right = 18 + w if left else -18
	root.add_child(p)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	p.add_child(outer)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(sc)
	_footer = VBoxContainer.new()
	_footer.add_theme_constant_override("separation", 8)
	outer.add_child(_footer)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	sc.add_child(v)
	return v


func _heading(parent: Control, s: String, size := 13) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(0.95, 0.78, 0.42))
	parent.add_child(l)
	return l


func _build_left() -> void:
	var v := _panel(true, 392)
	var t := Label.new()
	t.text = "Bellmourn Ruins"
	t.add_theme_font_size_override("font_size", 30)
	v.add_child(t)
	var st := Label.new()
	st.text = "A third-person demo with the Bellmourn heroes"
	st.add_theme_font_size_override("font_size", 13)
	st.add_theme_color_override("font_color", Color(0.75, 0.72, 0.65))
	v.add_child(st)
	v.add_child(HSeparator.new())
	_heading(v, "CLASS")
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	v.add_child(g)
	for c in DB.CLASS_ORDER:
		var b := Button.new()
		b.text = DB.CLASS_INFO[c].name
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(176, 40)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(pick_class.bind(c))
		g.add_child(b)
		class_btns[c] = b
	blurb = Label.new()
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blurb.custom_minimum_size = Vector2(350, 64)
	blurb.add_theme_color_override("font_color", Color(0.85, 0.82, 0.75))
	blurb.add_theme_font_size_override("font_size", 14)
	v.add_child(blurb)
	v.add_child(HSeparator.new())
	_heading(v, "HERO")
	hero_grid = GridContainer.new()
	hero_grid.columns = 2
	hero_grid.add_theme_constant_override("h_separation", 8)
	hero_grid.add_theme_constant_override("v_separation", 8)
	v.add_child(hero_grid)


func _build_right() -> void:
	var v := _panel(false, 404)
	_heading(v, "ARMOUR  ·  wear any piece of another %s of the same build" % "hero", 12)
	for s in DB.SLOTS:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		v.add_child(h)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(52, 52)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(icon)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 0)
		h.add_child(col)
		var a := Label.new()
		a.text = DB.SLOT_NAMES[s]
		a.add_theme_font_size_override("font_size", 12)
		a.add_theme_color_override("font_color", Color(0.95, 0.78, 0.42))
		col.add_child(a)
		var b := Label.new()
		b.clip_text = true
		col.add_child(b)
		h.add_child(_arrow("<", _cycle_slot.bind(s, -1)))
		h.add_child(_arrow(">", _cycle_slot.bind(s, 1)))
		slot_rows[s] = {"icon": icon, "label": b}
	v.add_child(HSeparator.new())
	_heading(v, "ARMS")
	gear_box = VBoxContainer.new()
	gear_box.add_theme_constant_override("separation", 6)
	v.add_child(gear_box)
	var foot := _footer
	foot.add_child(HSeparator.new())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	foot.add_child(row)
	for b in [["Randomize", _randomize], ["Reset", _reset], ["Swing", func(): Main.inst.preview_flourish()]]:
		var btn := Button.new()
		btn.text = b[0]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 36)
		btn.pressed.connect(b[1])
		row.add_child(btn)
	var play := Button.new()
	play.text = "PLAY"
	play.custom_minimum_size = Vector2(0, 58)
	play.add_theme_font_size_override("font_size", 24)
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.55, 0.38, 0.12, 0.95)
	ps.border_color = Color(1, 0.85, 0.5)
	ps.set_border_width_all(2)
	ps.set_corner_radius_all(5)
	play.add_theme_stylebox_override("normal", ps)
	var ph := ps.duplicate()
	ph.bg_color = Color(0.7, 0.5, 0.16, 1)
	play.add_theme_stylebox_override("hover", ph)
	play.pressed.connect(_play)
	foot.add_child(play)
	var tip := Label.new()
	tip.text = "Enter also plays. In the field: WASD, mouse, LMB / RMB, Q E R F."
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_font_size_override("font_size", 12)
	tip.add_theme_color_override("font_color", Color(0.7, 0.68, 0.62))
	if Main.phone:
		tip.text = "Left thumb moves, right thumb turns the camera; the buttons fight."
	foot.add_child(tip)


func _build_bottom() -> void:
	var v := VBoxContainer.new()
	v.anchor_left = 0.5
	v.anchor_right = 0.5
	v.anchor_top = 1.0
	v.anchor_bottom = 1.0
	v.offset_left = -360
	v.offset_right = 360
	v.offset_top = -132
	v.offset_bottom = -22
	v.alignment = BoxContainer.ALIGNMENT_END
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(v)
	name_label = Label.new()
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 36)
	name_label.add_theme_constant_override("outline_size", 8)
	v.add_child(name_label)
	sub_label = Label.new()
	sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_label.add_theme_font_size_override("font_size", 17)
	v.add_child(sub_label)
	moves_label = Label.new()
	moves_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	moves_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	moves_label.add_theme_font_size_override("font_size", 14)
	moves_label.add_theme_color_override("font_color", Color(0.88, 0.85, 0.78))
	v.add_child(moves_label)


func _arrow(s: String, fn: Callable) -> Button:
	var b := Button.new()
	b.text = s
	b.custom_minimum_size = Vector2(34, 34)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(fn)
	return b


# ---- choosing -----------------------------------------------------------------------------------------------------------------

func pick_class(c: String) -> void:
	cls = c
	for k in class_btns:
		class_btns[k].set_pressed_no_signal(k == c)
	blurb.text = DB.CLASS_INFO[c].blurb
	for ch in hero_grid.get_children():
		ch.queue_free()
	var list := DB.heroes_of(c)
	for h in list:
		var b := Button.new()
		b.text = "%s  · %s" % [DB.display_name(h), "F" if DB.roster[h].sex == "f" else "M"]
		b.toggle_mode = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(176, 50)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var icon := "res://assets/icons/%s_helm.webp" % h
		if ResourceLoader.exists(icon):
			b.icon = load(icon)
			b.expand_icon = true
		b.set_meta("hero", h)
		b.pressed.connect(pick_hero.bind(h))
		hero_grid.add_child(b)
	pick_hero(list[0])


func pick_hero(h: String) -> void:
	id = h
	for b in hero_grid.get_children():
		if b.has_meta("hero"):
			b.set_pressed_no_signal(b.get_meta("hero") == h)
	_reset()


func _reset() -> void:
	slots = {}
	for s in DB.SLOTS:
		slots[s] = id
	var k: Dictionary = DB.kit[id]
	gear = {}
	for g in ["main", "off", "back", "lute"]:
		gear[g] = str(k.get(g)) if k.get(g) != null else ""
	if k.get("string") != null:
		gear["string"] = str(k.string)
	_refresh()
	_emit()


func _options(g: String) -> Array:
	var style: String = DB.kit[id].style
	match g:
		"main":
			return _items_of(MAIN_KINDS.get(style, []))
		"off":
			return _items_of(OFF_KINDS.get(style, []))
		"back":
			return _items_of(["kite", "tower"])
		"lute":
			return _items_of(["lute"])
		"string":
			var s := DB.strings.keys()
			s.sort()
			return s
	return []


func _items_of(kinds: Array) -> Array:
	var out := []
	for k in kinds:
		out.append_array(DB.by_kind.get(k, []))
	return out


func _cycle(list: Array, cur: String, d: int) -> String:
	if list.is_empty():
		return cur
	var i := list.find(cur)
	return list[posmod(i + d, list.size())] if i >= 0 else list[0]


func _cycle_slot(s: String, d: int) -> void:
	slots[s] = _cycle(DB.slot_donors(id), slots[s], d)
	_refresh()
	_emit()


func _cycle_gear(g: String, d: int) -> void:
	gear[g] = _cycle(_options(g), gear[g], d)
	_refresh()
	_emit()
	if g in ["main", "off"]:
		Main.inst.preview_flourish()


func _randomize() -> void:
	var donors := DB.slot_donors(id)
	for s in DB.SLOTS:
		slots[s] = donors[randi() % donors.size()]
	for g in gear:
		var o := _options(g)
		if gear[g] != "" and not o.is_empty():
			gear[g] = o[randi() % o.size()]
	_refresh()
	_emit()


func _suit(donor: String, s: String) -> String:
	var g: String = DB.roster[donor].groups.get(s, "")
	g = g.replace("FEMALE - ", "").replace("MALE - ", "")
	return "%s  ·  %s's" % [g.capitalize(), DB.display_name(donor)]


func _refresh() -> void:
	for s in DB.SLOTS:
		var donor: String = slots[s]
		var icon := "res://assets/icons/%s_%s.webp" % [donor, s]
		slot_rows[s].icon.texture = load(icon) if ResourceLoader.exists(icon) else null
		slot_rows[s].label.text = _suit(donor, s) + ("" if donor == id else "  (swapped)")
	for c in gear_box.get_children():
		c.queue_free()
	for g in ["main", "off", "back", "string", "lute"]:
		if not gear.has(g) or gear[g] == "":
			continue
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		gear_box.add_child(h)
		var a := Label.new()
		a.text = GEAR_NAMES[g]
		a.custom_minimum_size = Vector2(96, 0)
		a.add_theme_font_size_override("font_size", 12)
		a.add_theme_color_override("font_color", Color(0.95, 0.78, 0.42))
		h.add_child(a)
		var b := Label.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.text = DB.item_title(gear[g]) if g != "string" else gear[g].capitalize() + " string"
		if g == "string":
			var sc: Array = DB.strings[gear[g]]
			b.add_theme_color_override("font_color", Color(sc[0], sc[1], sc[2]))
		h.add_child(b)
		var n := _options(g).size()
		var l := _arrow("<", _cycle_gear.bind(g, -1))
		var r := _arrow(">", _cycle_gear.bind(g, 1))
		l.disabled = n < 2
		r.disabled = n < 2
		h.add_child(l)
		h.add_child(r)
	name_label.text = DB.display_name(id)
	var col: Color = DB.CLASS_INFO[cls].color
	sub_label.text = "%s  ·  %s" % [DB.CLASS_INFO[cls].name, DB.item_title(gear.main)]
	sub_label.add_theme_color_override("font_color", col)
	var m := []
	for s in Player.SKILLS[cls]:
		m.append("%s %s" % [s.key, s.name])
	moves_label.text = "   ".join(m)


func _emit() -> void:
	preview_changed.emit(id, slots.duplicate(), gear.duplicate())


func _play() -> void:
	play_pressed.emit(id, slots.duplicate(), gear.duplicate())
