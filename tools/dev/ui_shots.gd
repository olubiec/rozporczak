extends Node
## Zrzuty interfejsu w grze: godot --path . res://tools/dev/UiShots.tscn -- <prefiks> [seed]

var _prefix := ""


func _ready() -> void:
	_run.call_deferred()


func _snap(n: String, frames := 12) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [_prefix, n])


func _key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	_prefix = a[0]
	WeatherManager.auto_cycle = false
	InfiniteMoss.pending_seed = int(a[1]) if a.size() > 1 else 7
	var w: InfiniteMoss = load("res://src/world/InfiniteMoss.tscn").instantiate()
	add_child(w)
	var menu: GameMenu = w.get_node("HUD/GameMenu")
	await _snap("hud_start", 60)
	menu.open(&"title")
	await _snap("title")
	await _key(KEY_S)
	await _key(KEY_S)
	await _key(KEY_E)
	await _snap("options")
	await _key(KEY_D)
	await _snap("options_controls")
	await _key(KEY_D)
	await _snap("options_display")
	await _key(KEY_D)
	await _snap("options_game")
	await _key(KEY_Q)
	await _snap("title_back")
	menu.open(&"guide")
	await _snap("guide")
	(menu.find_children("*", "GuidePage", true, false)[0] as GuidePage).show_page(5, 0)
	await _snap("guide_beds")
	menu.close()
	for i in 30:
		await get_tree().process_frame
	await _key(KEY_ESCAPE)
	await _snap("pause")
	await _key(KEY_W)
	await _key(KEY_W)
	await _key(KEY_E)
	await _snap("pause_confirm")
	await _key(KEY_ESCAPE)
	GameState.eat(&"algae")
	GameState.eat(&"pollen")
	GameState.pantry[&"algae"] = 4
	GameState.pantry[&"pollen"] = 2
	GameState.traits[&"cuticle"] = 1
	EventBus.burrow_menu_requested.emit()
	await _snap("burrow", 20)
	await _key(KEY_S)
	await _snap("burrow_off")
	await _key(KEY_Q)
	EventBus.curl_progress_changed.emit(0.6)
	w.player.hydration = 55.0
	await _snap("curl", 40)
	EventBus.curl_progress_changed.emit(0.0)
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DROUGHT)
	WeatherManager.phase_timer = 14.0
	w.dryness = 0.95
	w.player.hydration = 20.0
	GameState.traits[&"belly"] = 4
	EventBus.inventory_updated.emit(GameState.inventory)
	await _snap("drought", 40)
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DRYING_WARNING)
	WeatherManager.phase_timer = 8.0
	w.dryness = 0.4
	GameState.colony = 3
	EventBus.colony_changed.emit(3, 2)
	await _snap("drying", 20)
	EventBus.timelapse_requested.emit(1)
	await _snap("timelapse")
	get_tree().quit()
