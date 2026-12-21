extends Control
## Podglad zestawu UI na makietach menu, ktorych gra jeszcze nie ma (AG-14 moze z nich skorzystac).
## godot --path . res://tools/dev/UiKit.tscn            strzalki lewo/prawo zmieniaja ekran
## godot --path . res://tools/dev/UiKit.tscn -- <prefiks>  zapisuje zrzuty wszystkich ekranow

const KIT := "res://assets/sprites/ui/kit/"
const PAGES: Array[StringName] = [&"title", &"pause", &"options", &"slots", &"map_legend"]
var _page := 0
var _root: Control


func _ready() -> void:
	theme = load("res://assets/ui/moss_theme.tres")
	set_anchors_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.set_anchors_preset(PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/pore_depth.gdshader")
	m.set_shader_parameter(&"cam", Vector2(160, 90))
	bg.material = m
	add_child(bg)
	Input.set_custom_mouse_cursor(_mouse_cursor(), Input.CURSOR_ARROW, Vector2(0, 0))
	_show(0)
	var a := OS.get_cmdline_user_args()
	if not a.is_empty():
		_capture.call_deferred(a[0])


func _mouse_cursor() -> ImageTexture:
	# kursor systemowy nie skaluje sie z oknem, wiec powiekszamy go recznie
	var img := (load(KIT + "cursor.png") as Texture2D).get_image()
	img.resize(img.get_width() * 3, img.get_height() * 3, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)


func _capture(prefix: String) -> void:
	for k in PAGES.size():
		_show(k)
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, PAGES[k]])
	get_tree().quit()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed(&"move_right"):
		_show((_page + 1) % PAGES.size())
	elif e.is_action_pressed(&"move_left"):
		_show((_page + PAGES.size() - 1) % PAGES.size())


func _show(k: int) -> void:
	_page = k
	if _root != null:
		_root.free()
	_root = Control.new()
	_root.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_root)
	call(PAGES[k])


func _icon(n: String) -> Texture2D:
	return load(KIT + n + ".png")


func _button(p: Node, text: String, icon_name: String, variation := &"") -> Button:
	var b := Button.new()
	b.text = text
	b.icon = _icon(icon_name)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.theme_type_variation = variation
	p.add_child(b)
	return b


func _panel(r: Rect2, variation := &"") -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.theme_type_variation = variation
	pc.position = r.position
	pc.size = r.size
	_root.add_child(pc)
	var v := VBoxContainer.new()
	pc.add_child(v)
	return v


func _label(p: Node, text: String, col := Color("f5e6b8")) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", col)
	p.add_child(l)
	return l


func _row(p: Node, text: String, c: Control) -> void:
	var h := HBoxContainer.new()
	var l := _label(h, text)
	l.custom_minimum_size.x = 76
	c.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(c)
	p.add_child(h)


func title() -> void:
	var logo := TextureRect.new()
	logo.texture = _icon("logo")
	logo.position = Vector2(roundf((320 - logo.texture.get_width()) * 0.5), 22)
	_root.add_child(logo)
	var v := VBoxContainer.new()
	v.position = Vector2(110, 70)
	v.size = Vector2(100, 90)
	_root.add_child(v)
	_button(v, "Continue", "icon_play").grab_focus()
	_button(v, "New game", "icon_new")
	_button(v, "Load", "icon_load")
	_button(v, "Options", "icon_options")
	_button(v, "Quit", "icon_quit")


func pause() -> void:
	var v := _panel(Rect2(100, 26, 120, 122))
	_label(v, "PAUSED", Color("ffe08a")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(HSeparator.new())
	_button(v, "Resume", "icon_play").grab_focus()
	_button(v, "Map", "icon_map")
	_button(v, "Options", "icon_options")
	var b := _button(v, "Load", "icon_load")
	b.disabled = true


func options() -> void:
	var t := TabContainer.new()
	t.position = Vector2(50, 18)
	t.size = Vector2(220, 144)
	_root.add_child(t)
	var v := VBoxContainer.new()
	v.name = "Sound"
	t.add_child(v)
	for n in [["Music", 70], ["Effects", 90], ["Ambience", 45]]:
		var s := HSlider.new()
		s.value = n[1]
		_row(v, n[0], s)
	v.add_child(HSeparator.new())
	for n in [["Screen shake", true], ["Vibration", false]]:
		var c := CheckButton.new()
		c.button_pressed = n[1]
		_row(v, n[0], c)
	var h := HBoxContainer.new()
	var g := ButtonGroup.new()
	for n in ["Auto", "Pad", "Keys"]:
		var r := CheckBox.new()
		r.text = n
		r.button_group = g
		r.button_pressed = n == "Auto"
		h.add_child(r)
	_row(v, "Prompts", h)
	for n in ["Controls", "Display"]:
		var o := VBoxContainer.new()
		o.name = n
		t.add_child(o)


func slots() -> void:
	var v := _panel(Rect2(40, 20, 240, 140))
	_label(v, "SAVE SLOTS", Color("ffe08a"))
	v.add_child(HSeparator.new())
	for n in [["Moss 1    Day 7    Colony 12", "icon_colony"], ["Moss 2    Day 2    Colony 0", "icon_egg"], ["Empty", "icon_new"]]:
		var b := _button(v, n[0], n[1], &"SlotButton")
		if n[1] == "icon_colony":
			b.grab_focus()
	var p := ProgressBar.new()
	p.value = 62
	p.show_percentage = false
	p.custom_minimum_size = Vector2(0, 9)
	v.add_child(p)


func map_legend() -> void:
	var sets := [[Rect2(12, 16, 144, 148), &"", "MAP", ["map_player", "map_home", "map_niche", "map_tun", "map_patch_wet", "map_patch_dry", "map_patch_dying", "map_spring", "map_marker"]],
		[Rect2(164, 16, 144, 70), &"PanelDanger", "REFUSED", ["no_quartz", "no_felt", "no_full", "no_empty", "no_self", "no_support", "no_shell"]],
		[Rect2(164, 94, 144, 70), &"PanelAlt", "WEATHER", ["weather_humid", "weather_dew", "weather_rain", "weather_wind", "weather_drying", "weather_drought"]]]
	for s in sets:
		var v := _panel(s[0], s[1])
		_label(v, s[2], Color("ffe08a"))
		var g := GridContainer.new()
		g.columns = 1 if s[2] == "MAP" else 7
		g.add_theme_constant_override("v_separation", 3)
		v.add_child(g)
		for n: String in s[3]:
			var h := HBoxContainer.new()
			var i := TextureRect.new()
			i.texture = _icon(n)
			i.custom_minimum_size = Vector2(13, 9)
			i.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			h.add_child(i)
			if s[2] == "MAP":
				_label(h, n.trim_prefix("map_").replace("_", " "))
			g.add_child(h)
