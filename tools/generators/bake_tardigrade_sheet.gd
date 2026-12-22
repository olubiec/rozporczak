extends Node2D
## Wypala arkusz klatek z niesporczaka rysowanego shaderem: menu, mlode w norce, wylinki.
## godot --path . res://tools/generators/BakeTardigradeSheet.tscn
## Klatki 40x32, stopy na y=26, srodek x=20. Wiersz 0: bezruch (8), wiersz 1: chod (9).

const FRAME := Vector2i(40, 32)
const OUT := "res://assets/sprites/player/tardigrade_sheet.png"


func _ready() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(64, 64)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var rig: TardigradeSprite = (load("res://src/player/TardigradeSprite.tscn") as PackedScene).instantiate()
	rig.position = Vector2(32, 50)
	vp.add_child(rig)
	rig.set_process(false)
	var sheet := Image.create(FRAME.x * 9, FRAME.y * 2, false, Image.FORMAT_RGBA8)
	for row in 2:
		var n := 8 if row == 0 else 9
		var step := TAU / 1.9 / 8.0 if row == 0 else TardigradeSprite.CYCLE / 22.0 / 9.0
		rig.debug_play(&"idle" if row == 0 else &"crawl")
		for i in (0 if row == 0 else 27):
			rig._process(step)
		for i in n:
			rig._process(step)
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var im := vp.get_texture().get_image()
			im.convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(im, Rect2i(Vector2i(12, 24), FRAME), Vector2i(i * FRAME.x, row * FRAME.y))
	sheet.save_png(OUT)
	print("zapisano ", OUT)
	get_tree().quit()
