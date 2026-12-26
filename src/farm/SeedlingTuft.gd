class_name SeedlingTuft
extends Node2D
## Zalazek niesiony w pyszczku: kepka przy glowie, kolysze sie w rytm krokow.

var _player: Player
var _t := 0.0


func _init(p: Player) -> void:
	_player = p
	z_index = 6
	top_level = true


func _process(delta: float) -> void:
	visible = not GameState.seedlings[_player.slot].is_empty()
	if not visible:
		return
	_t += delta * (8.0 if absf(_player.velocity.x) > 2.0 else 2.0)
	var dir := -1.0 if _player.facing_left else 1.0
	global_position = (_player.draw_anchor() + Vector2(dir * 13.0, -4.0 + sin(_t) * 0.8).rotated(_player.visual_root.rotation)).round()
	queue_redraw()


func _draw() -> void:
	var col := AlgaePatch.SEED_WILD if bool(GameState.seedlings[_player.slot].get("wild", true)) else AlgaePatch.SEED_OWN
	if int(GameState.seedlings[_player.slot].get("tint", 0)) == 1:
		col = AlgaePatch.VIOLET_LIGHT
	draw_line(Vector2(0, 1), Vector2(0, -2), AlgaePatch.GREEN_DARK, 1.0)
	draw_line(Vector2(0, 0), Vector2(2, -2), AlgaePatch.GREEN, 1.0)
	draw_rect(Rect2(-1, -4, 2, 2), col)
