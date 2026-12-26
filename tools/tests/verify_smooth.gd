extends Node
## Plynny obraz (SmoothView): rowne kroki kamery i postaci, warstwy, wlaczanie i wylaczanie, limit klatek.

var _fails := 0


func check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	_fails += int(not ok)


func _ready() -> void:
	Engine.max_fps = 120
	InfiniteMoss.pending_seed = 5
	var w := (load("res://src/world/InfiniteMoss.tscn") as PackedScene).instantiate() as InfiniteMoss
	add_child(w)
	await get_tree().process_frame
	check(w.view == null, "w testach swiat rysuje sie po staremu, dopoki ktos nie poprosi")
	w.refresh_view(true)
	var p := w.player as Player
	var win := get_window()
	check(w.view != null and w.view.views.size() == 1, "jeden gracz = jeden widok")
	check(win.content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS, "okno sklada obraz w swojej rozdzielczosci")
	check(p.visual_root.visibility_layer == SmoothView.actor_bit(0), "postac ma wlasny obrazek")
	check(p.rig.visibility_layer == SmoothView.actor_bit(0), "warstwa siega do rysunku postaci")
	for n in w.find_children("*", "CanvasItem", true, false):
		var item := n as CanvasItem
		if item.visibility_layer == SmoothView.SCREEN_UI and _in_world(item, w):
			check(false, "%s bez warstwy: nie bylo by go widac" % item.get_path())
			break
	var bed := w.add_patch(p.global_position + Vector2(40, 0))
	var glow := w.get_node_or_null("Gameplay/SourceGlow") as CanvasItem
	await get_tree().process_frame
	await get_tree().process_frame
	check(bed.visibility_layer == SmoothView.FRONT, "kepka dodana w grze zaslania postac")
	check(glow != null and glow.visibility_layer == SmoothView.WORLD, "poswiata zostaje przy swiecie")
	await _steps(p)
	Settings.smooth_motion = false
	w.refresh_view(false)
	check(w.view == null and win.content_scale_mode == Window.CONTENT_SCALE_MODE_VIEWPORT, "wylaczenie przywraca stare rysowanie")
	Settings.smooth_motion = true
	print("[pilnowanie klatek]")
	var watch: FrameWatch = w.get_node("FrameWatch")
	var T: WorldTuning = Tuning.world
	var windows := func(ms: float, n: int) -> void:
		for i in n * ceili(T.frame_watch_window_s * 1000.0 / ms):
			watch.take(ms)
	windows.call(20.0, T.frame_watch_windows * 2)
	check(Settings.auto_level == 0, "50 klatek: nic sie nie wylacza")
	windows.call(40.0, T.frame_watch_windows - 1)
	check(Settings.auto_level == 0, "chwilowe zaciecie to jeszcze nie powod")
	windows.call(40.0, 1)
	check(Settings.auto_level == 1 and not w.light_shafts.visible and w.view != null, "dlugo wolno: znikaja smugi i poswiata")
	windows.call(40.0, T.frame_watch_windows * 3)
	check(Settings.auto_level == 1 and w.view != null and Settings.smooth_now(), "dalej wolno: plynna kamera i tak zostaje")
	Settings.set_auto_level(0)
	for i in T.frame_watch_windows * 2:
		watch._script_us = int(T.frame_watch_window_s * 0.8e6)
		windows.call(40.0, 1)
	check(Settings.auto_level == 0, "klatki zjada procesor: grafika nie jest winna i zostaje")
	check(FrameWatch.verdict(75.0, 5.0, 10.0, 5.0, "Microsoft Basic Render Driver").contains("no graphics driver")
			and FrameWatch.verdict(75.0, 50.0, 10.0, 5.0, "GeForce").contains("processor")
			and FrameWatch.verdict(75.0, 5.0, 10.0, 60.0, "GeForce").contains("graphics card")
			and FrameWatch.verdict(12.0, 5.0, 3.0, 3.0, "GeForce") == "Smooth enough", "F3 nazywa winnego jednym zdaniem")
	var cfg := ConfigFile.new()
	cfg.set_value("display", "auto_level", 2)
	check(Settings.saved_auto_level(cfg) == 0, "zapis sprzed przyspieszenia gry: komputer dostaje druga szanse na plynna kamere")
	cfg.set_value("display", "perf_rev", Settings.PERF_REV)
	check(Settings.saved_auto_level(cfg) == 1, "nowszy zapis: ocena komputera zostaje")
	Settings.set_graphics(Settings.Graphics.FULL)
	windows.call(40.0, T.frame_watch_windows * 2)
	check(Settings.light_level() == 0 and w.light_shafts.visible and w.view != null, "Full: gracz chce wszystko, wiec nic nie znika")
	Settings.set_graphics(Settings.Graphics.AUTO)
	print("[limit klatek]")
	check(Settings.frame_cap(0, 60.0) == 0 and Settings.frame_cap(0, 144.0) == 0, "monitor do 170 Hz: tyle, ile odswieza")
	check(Settings.frame_cap(0, 240.0) == 120, "240 Hz: rowno co drugie odswiezenie")
	check(Settings.frame_cap(60, 240.0) == 60, "wybor gracza ma pierwszenstwo")
	print("VerifySmooth: %s" % ("OK" if _fails == 0 else "%d bledow" % _fails))
	get_tree().quit(1 if _fails > 0 else 0)


func _in_world(n: Node, w: Node) -> bool:
	while n != w:
		if n is CanvasLayer or n is Viewport:
			return false
		n = n.get_parent()
	return true


## Na calych pikselach obraz stoi kilka klatek, a potem skacze o 1 px. Plynny rusza sie w kazdej klatce o ulamek.
## Klatki dluzsze niz 12 ms (zajety komputer) maja prawo do dluzszego kroku.
func _steps(p: Player) -> void:
	Input.action_press(&"move_right")
	for _i in 60:
		await get_tree().process_frame
	var last_world := p.smooth_camera.global_position.x
	var last_actor := p.draw_anchor().x + p.draw_remainder().x
	var jumps := 0
	var still_world := 0
	var still_actor := 0
	for _i in 60:
		await get_tree().process_frame
		var cam := p.smooth_camera.global_position.x
		var actor := p.draw_anchor().x + p.draw_remainder().x
		if get_process_delta_time() < 0.012:
			jumps += int(absf(cam - last_world) >= 1.0 or absf(actor - last_actor) >= 1.0)
		still_world += int(cam == last_world)
		still_actor += int(actor == last_actor)
		last_world = cam
		last_actor = actor
	Input.action_release(&"move_right")
	check(jumps == 0, "obraz nie skacze o caly piksel (%d skokow)" % jumps)
	check(still_world <= 6 and still_actor <= 6, "swiat i postac ruszaja sie w kazdej klatce marszu (staly %d i %d z 60)" % [still_world, still_actor])
