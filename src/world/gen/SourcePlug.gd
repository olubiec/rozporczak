class_name SourcePlug
extends Area2D
## Filcowy czop w rurze nad kamieniem rosy. Krzemionkowe Sztylety go przebijaja: Zrodlo rusza,
## zapelnia rure (winda) i rynny. Stan to czyn &"source_unclogged" (zapis); teren robi InfiniteMoss.

signal unclogged

var _hint_cd := 0.0


func _ready() -> void:
	collision_layer = 8
	collision_mask = 0
	monitoring = false
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 16.0
	cs.shape = c
	add_child(cs)
	z_index = 2
	add_to_group(&"coop_synced")
	monitorable = not Stamps.is_source_open()
	visible = monitorable


func _process(delta: float) -> void:
	_hint_cd = maxf(0.0, _hint_cd - delta)


## Kolega przebil czop u siebie (gra w sieci).
func sync_from_state() -> void:
	monitorable = not Stamps.is_source_open()
	visible = monitorable


func get_prompt_text() -> String:
	if Stamps.is_source_open():
		return ""
	if GameState.trait_level(&"stylets") > 0:
		return "{pierce} Break the felt plug"
	return "Felt plug - needs Silica Stylets"


func on_pierced(_player: Player) -> void:
	if Stamps.is_source_open():
		return
	if GameState.trait_level(&"stylets") <= 0:
		Sfx.play(&"refuse", Juice.tone.bind(0.5, -9.0), Tuning.feel.audio_refuse_gap_s)
		if _hint_cd <= 0.0:
			_hint_cd = Tuning.world.shell_hint_cooldown_s
			Juice.float_text(global_position + Vector2(0, -12), "TOO HARD", Color("BFE3EA"))
		return
	GameState.mark_deed(&"source_unclogged")
	set_deferred(&"monitorable", false)
	visible = false
	Juice.hitstop(0.12, 0.03)
	Juice.burst(global_position, Color("c0582a"), 18, 80.0)
	Juice.burst(global_position + Vector2(0, -8), Color("bceef2"), 30, 110.0)
	Sfx.play(&"source_unclog", Juice.tone.bind(0.45, -2.0))
	MusicDirector.sting(&"sting_source")
	Juice.float_text(global_position + Vector2(0, -20), "THE SPRING FLOWS!", Color("9fe6ee"))
	EventBus.camera_shake.emit(5.0, 0.7)
	unclogged.emit()
	EventBus.source_unclogged.emit(global_position)


## Splatane wlokna czopa (teren pod spodem jest filcem, tu tylko wezel, ktory widac).
func _draw() -> void:
	for k in 5:
		var x := -8.0 + 4.0 * k
		draw_line(Vector2(x, -2), Vector2(-x * 0.4, 5), Color("82351a"), 1.0)
	draw_circle(Vector2(0, 0), 3.0, Color("c0582a"))
	draw_rect(Rect2(-1, -2, 1, 1), Color("eb9a58"))
