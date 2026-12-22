extends SceneTree
## Sklada motyw Godota z zestawu UI: godot --headless --path . -s res://tools/generators/build_ui_theme.gd
## Wynik: assets/ui/moss_theme.tres. Uzycie: ustaw `theme` na korzeniu menu, reszta dziedziczy.

const KIT := "res://assets/sprites/ui/kit/"
const CREAM := Color("f5e6b8")
const DIM := Color("a58a68")
const AMBER := Color("fff6d0")
const INK := Color("0b0709")


func _t(n: String) -> Texture2D:
	return load(KIT + n + ".png")


## margin = koniec drzazgi; margin_y = 0: drewno o stalej wysokosci, tylko srodek sie wydluza
func _box(n: String, margin: int, pad_x: float = 6.0, pad_y: float = 3.0, margin_y: int = 4) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = _t(n)
	s.texture_margin_left = margin
	s.texture_margin_right = margin
	s.texture_margin_top = margin_y
	s.texture_margin_bottom = margin_y
	s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


func _tab(n: String) -> StyleBoxTexture:
	var s := _box(n, 8, 8, 5)
	s.content_margin_bottom = 1.0
	return s


func _init() -> void:
	var th := Theme.new()
	th.default_font = load("res://assets/fonts/pixel_8px.fnt")
	th.default_font_size = 8
	for t in ["Button", "OptionButton", "MenuButton"]:
		th.set_stylebox("normal", t, _box("button", 10))
		th.set_stylebox("hover", t, _box("button_focus", 10))
		th.set_stylebox("pressed", t, _box("button_pressed", 10))
		th.set_stylebox("disabled", t, _box("button_disabled", 10))
		th.set_stylebox("focus", t, _box("button_focus", 10))
		th.set_color("font_color", t, CREAM)
		th.set_color("font_hover_color", t, AMBER)
		th.set_color("font_focus_color", t, AMBER)
		th.set_color("font_pressed_color", t, CREAM)
		th.set_color("font_disabled_color", t, Color("7c684e"))
		th.set_constant("h_separation", t, 5)
	for t in ["Label", "RichTextLabel"]:
		th.set_color("font_color" if t == "Label" else "default_color", t, CREAM)
		th.set_color("font_shadow_color", t, INK)
		th.set_constant("shadow_offset_x", t, 1)
		th.set_constant("shadow_offset_y", t, 1)
	for t in ["Panel", "PanelContainer", "PopupPanel"]:
		th.set_stylebox("panel", t, _box("panel", 14, 14, 12, 14))
	th.set_stylebox("panel", "TooltipPanel", _box("panel_inset", 6, 6, 3))
	th.set_stylebox("panel", "PopupMenu", _box("panel_inset", 6, 6, 4))
	th.set_stylebox("hover", "PopupMenu", _box("slot_selected", 10, 4, 1))
	th.set_color("font_color", "PopupMenu", CREAM)
	# odmiany paneli i slotow: theme_type_variation
	for v in {"PanelAlt": "panel_alt", "PanelDanger": "panel_danger", "PanelInset": "panel_inset"}.keys():
		th.set_type_variation(v, "PanelContainer")
	th.set_stylebox("panel", "PanelAlt", _box("panel_alt", 14, 14, 12, 14))
	th.set_stylebox("panel", "PanelDanger", _box("panel_danger", 14, 14, 12, 14))
	th.set_stylebox("panel", "PanelInset", _box("panel_inset", 6, 6, 5))
	th.set_type_variation("SlotButton", "Button")
	th.set_stylebox("normal", "SlotButton", _box("slot", 10, 7, 6))
	for st in ["hover", "focus", "pressed"]:
		th.set_stylebox(st, "SlotButton", _box("slot_selected", 10, 7, 6))
	# zakladka jako przycisk: wybrana swieci zywica
	th.set_type_variation("TabButton", "Button")
	th.set_stylebox("normal", "TabButton", _tab("tab"))
	for st in ["hover", "focus", "pressed", "hover_pressed"]:
		th.set_stylebox(st, "TabButton", _tab("tab_active"))
	th.set_color("font_pressed_color", "TabButton", AMBER)
	for t in ["CheckBox", "CheckButton"]:
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			var e := StyleBoxEmpty.new()
			e.set_content_margin_all(2)
			th.set_stylebox(st, t, e)
		var ring := StyleBoxFlat.new()
		ring.draw_center = false
		ring.set_border_width_all(1)
		ring.border_color = Color("e8962f")
		ring.set_corner_radius_all(3)
		th.set_stylebox("focus", t, ring)
		th.set_color("font_color", t, CREAM)
		th.set_color("font_pressed_color", t, CREAM)
		th.set_color("font_hover_color", t, AMBER)
		th.set_color("font_hover_pressed_color", t, AMBER)
		th.set_color("font_focus_color", t, AMBER)
		th.set_constant("h_separation", t, 5)
	th.set_icon("checked", "CheckBox", _t("check_on"))
	th.set_icon("unchecked", "CheckBox", _t("check_off"))
	th.set_icon("radio_checked", "CheckBox", _t("radio_on"))
	th.set_icon("radio_unchecked", "CheckBox", _t("radio_off"))
	th.set_icon("checked", "CheckButton", _t("toggle_on"))
	th.set_icon("unchecked", "CheckButton", _t("toggle_off"))
	for part in {"slider": "slider_track", "grabber_area": "slider_fill", "grabber_area_highlight": "slider_fill"}.keys():
		var sl := StyleBoxTexture.new()
		sl.texture = _t({"slider": "slider_track", "grabber_area": "slider_fill", "grabber_area_highlight": "slider_fill"}[part])
		sl.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		sl.texture_margin_left = 4
		sl.texture_margin_right = 4
		sl.content_margin_top = 3.5
		sl.content_margin_bottom = 3.5
		th.set_stylebox(part, "HSlider", sl)
	th.set_icon("grabber", "HSlider", _t("slider_grab"))
	th.set_icon("grabber_highlight", "HSlider", _t("slider_grab_focus"))
	th.set_icon("grabber_disabled", "HSlider", _t("slider_grab"))
	th.set_stylebox("background", "ProgressBar", _box("bar_back", 6, 3, 3, 0))
	var fill := StyleBoxTexture.new()
	fill.texture = _t("bar_fill")
	fill.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	th.set_stylebox("fill", "ProgressBar", fill)
	th.set_stylebox("tab_selected", "TabContainer", _box("tab_active", 8, 8, 3))
	th.set_stylebox("tab_unselected", "TabContainer", _box("tab", 8, 8, 3))
	th.set_stylebox("tab_hovered", "TabContainer", _box("tab_active", 8, 8, 3))
	th.set_stylebox("panel", "TabContainer", _box("panel", 14, 14, 12, 14))
	th.set_color("font_selected_color", "TabContainer", AMBER)
	th.set_color("font_unselected_color", "TabContainer", DIM)
	th.set_stylebox("normal", "LineEdit", _box("panel_inset", 6, 6, 3))
	th.set_stylebox("focus", "LineEdit", _box("slot_selected", 10, 6, 3))
	th.set_color("font_color", "LineEdit", CREAM)
	th.set_color("caret_color", "LineEdit", AMBER)
	var grab := _box("scroll_grab", 3, 3, 3, 3)
	for st in ["grabber", "grabber_highlight", "grabber_pressed"]:
		th.set_stylebox(st, "VScrollBar", grab)
	var tr := StyleBoxFlat.new()
	tr.bg_color = Color("140d10")
	tr.set_content_margin_all(3)
	th.set_stylebox("scroll", "VScrollBar", tr)
	var sep := StyleBoxTexture.new()
	sep.texture = _t("divider")
	sep.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	th.set_stylebox("separator", "HSeparator", sep)
	th.set_constant("separation", "HSeparator", 5)
	for t in ["VBoxContainer", "HBoxContainer"]:
		th.set_constant("separation", t, 3)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/ui"))
	print("theme: ", error_string(ResourceSaver.save(th, "res://assets/ui/moss_theme.tres")))
	quit()
