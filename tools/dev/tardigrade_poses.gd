extends Node2D
## Arkusz poz niesporczaka z bliska (6x): kazdy wiersz to jeden ruch w kolejnych chwilach.
## godot --path . res://tools/dev/TardigradePoses.tscn -- <plik.png>

const CELL := Vector2i(44, 36)
const ROWS := [&"idle", &"crawl", &"rear_up", &"turn", &"pierce", &"swim", &"curl_in", &"dehydrated"]
const STEPS := [0.4, 0.05, 0.24, 0.033, 0.045, 0.09, 0.16, 0.12]


func _ready() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(64, 64)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color("141a30")
	bg.size = Vector2(64, 64)
	vp.add_child(bg)
	var rig: TardigradeSprite = (load("res://src/player/TardigradeSprite.tscn") as PackedScene).instantiate()
	rig.position = Vector2(32, 50)
	vp.add_child(rig)
	rig.set_process(false)
	rig.set_gut_color(Color(0.494, 0.659, 0.306, 0.6))
	var sheet := Image.create(CELL.x * 8, CELL.y * ROWS.size(), false, Image.FORMAT_RGBA8)
	for r in ROWS.size():
		rig.debug_play(&"idle")
		for i in 20:
			rig._process(0.05)
		rig.debug_play(ROWS[r])
		for i in 8:
			var k := ceili(float(STEPS[r]) / 0.016)
			for j in k:
				rig._process(float(STEPS[r]) / k)
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var im := vp.get_texture().get_image()
			im.convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(im, Rect2i(Vector2i(10, 20), CELL), Vector2i(i * CELL.x, r * CELL.y))
	sheet.resize(sheet.get_width() * 6, sheet.get_height() * 6, Image.INTERPOLATE_NEAREST)
	sheet.save_png(OS.get_cmdline_user_args()[0])
	get_tree().quit()
