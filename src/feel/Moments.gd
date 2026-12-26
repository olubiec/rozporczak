class_name Moments
extends Node
## Chwile, ktore maja zostac w pamieci (C-12): kamera podchodzi, a pierwszy raz dostaje slowa.
## Dzwiek i okruchy robia FeelDirector i same przedmioty; koniec Wielkiej Suszy ma DroughtSky i YearCard.
## To, co juz bylo, pamieta GameState.tips, wiec pierwszy raz zdarza sie raz na swiat.

## W grze we dwoje kamera nie podchodzi: drugi gracz stracilby z oczu to, co robi.
var zoom_allowed := true

var _player: Player
var _tween: Tween
var _regrown_before := 0
var _regrown_waits := false


func _init(p: Player) -> void:
	name = "Moments"
	_player = p


func _ready() -> void:
	_regrown_before = GameState.deed_count(&"patch_regrown")
	EventBus.water_breach.connect(_on_breach)
	EventBus.night_resolved.connect(_on_night_resolved)
	EventBus.tun_awakened.connect(func(_id: int) -> void: push_in())
	EventBus.source_unclogged.connect(func(_pos: Vector2) -> void: push_in())


func _first(id: StringName) -> bool:
	if GameState.tips.has(id):
		return false
	GameState.tips[id] = true
	return true


## Pierwsza woda w moim kanale: dopiero prawdziwy strumien, nie kapanie.
func _on_breach(pos: Vector2, _volume: float) -> void:
	var F: FeelTuning = Tuning.feel
	if GameState.tips.has(&"first_channel") or pos.distance_to(_player.global_position) > F.moment_reach:
		return
	if WaterSim.volume_in_rect(Rect2(pos - Vector2(48, 48), Vector2(96, 72))) < F.breach_medium_volume:
		return
	_first(&"first_channel")
	push_in()
	get_tree().create_timer(F.breach_silence_s + F.breach_rush_rise_s * 0.5, false).timeout.connect(
			Juice.float_text.bind(pos + Vector2(0, -14), "THE WATER FOLLOWS YOU", Color("9fe6ee")))


func _on_night_resolved(_report: Dictionary) -> void:
	var now := GameState.deed_count(&"patch_regrown")
	_regrown_waits = _regrown_waits or (now > _regrown_before and not GameState.tips.has(&"first_regrowth"))
	_regrown_before = now


## Pierwszy odrost czeka, az gracz sie obudzi i podejdzie do grzadki.
func _process(_delta: float) -> void:
	if not _regrown_waits or _player.state_machine.get_state_name() == &"Timelapse":
		return
	for n in get_tree().get_nodes_in_group(&"patches"):
		var bed := n as AlgaePatch
		if bed.sown and not bed.is_collected and bed.wet_streak > 0 \
				and bed.global_position.distance_to(_player.global_position) <= Tuning.feel.moment_reach:
			_regrown_waits = false
			if _first(&"first_regrowth"):
				bed.greet()
				push_in()
				Juice.float_text(bed.global_position + Vector2(0, -16), "IT GREW OVERNIGHT", Color("e6f28a"))
				Sfx.play(&"seedling_ready", Juice.tone.bind(1.5, -8.0), 0.2)
			return


## Kamera podchodzi, zostaje chwile i wraca.
func push_in() -> void:
	var cam := _player.smooth_camera
	if not zoom_allowed or cam == null or _player.state_machine.get_state_name() == &"Molt":
		return
	var F: FeelTuning = Tuning.feel
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(cam, "zoom", Vector2.ONE * F.moment_zoom, F.moment_in_s)
	_tween.tween_interval(F.moment_hold_s)
	_tween.tween_property(cam, "zoom", Vector2.ONE, F.moment_out_s)
