extends Node
## Warstwa odczuc (docs/KONCEPT_WDROZENIE.md §5): slucha sygnalow EventBus i dodaje dzwiek,
## okruchy, drgania kamery i pada. Systemy same niczego nie graja. Dzwieki sa skladane w kodzie.

const RATE := 22050
const CRUMB_SHAPES := [Juice.Shape.DOT, Juice.Shape.FIBRE, Juice.Shape.SHARD, Juice.Shape.LEAF, Juice.Shape.TWIG]
## Trzy wagi efektu (PLAN_MVP 4.1).
enum Weight { SMALL, MEDIUM, LARGE }
## Odmowa zawsze brzmi tak samo, a napis mowi, czego brakuje. Inne systemy (action_refused) pisza same.
const REFUSALS := {
	&"quartz": "QUARTZ: NO WAY THROUGH", &"felt_locked": "NEEDS STYLETS II", &"full": "BACK IS FULL",
	&"empty_hands": "DIG FIRST", &"self": "STEP ASIDE", &"no_support": "NEEDS SUPPORT",
	&"no_room": "NO ROOM", &"shell": "SEALED", &"patch": "ALGAE IN THE WAY",
}
## Okruchy w kolorach materialu (soft, felt, quartz, moss, thicket).
const CRUMBS := [Color("a9774a"), Color("7d8f52"), Color("d8c9a8"), Color("7ea84e"), Color("6b8f45")]

var _sounds := {}
var _players: Array[AudioStreamPlayer] = []
var _last := {}
var _large_at := -1.0e12
var _said := {}
var _bite_at := -1.0e12
var _streak := 0
var _rush: AudioStreamPlayer
var _breach_t := -1.0          # s od przebicia, -1 = cisza po wszystkim
var _breach_end := 0.0
var _breach_pos := Vector2.ZERO
var _breach_db := 0.0
var _foam_t := 0.0
var _silenced := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 5:
		var p := AudioStreamPlayer.new()
		p.bus = &"Effects"
		add_child(p)
		_players.append(p)
	# nazwa: ton startowy, koncowy (Hz), dlugosc (s), udzial szumu, obwiednia (wieksza = krotszy ogon)
	_sounds = {
		&"dig": _synth(190.0, 90.0, 0.07, 0.85, 3.0),
		&"pile": _synth(120.0, 70.0, 0.11, 0.5, 2.5),
		&"no": _synth(150.0, 105.0, 0.16, 0.05, 1.5),
		&"gush": _synth(260.0, 80.0, 0.6, 0.9, 1.2),
		&"ready": _synth(660.0, 990.0, 0.22, 0.0, 1.5),
		&"wilt": _synth(300.0, 140.0, 0.4, 0.15, 1.2),
		&"wake": _synth(220.0, 880.0, 0.9, 0.05, 0.9),
		&"sleep": _synth(330.0, 220.0, 0.5, 0.0, 1.0),
		&"gloom": _synth(90.0, 55.0, 1.6, 0.35, 0.7),
		&"creak": _synth(95.0, 135.0, 0.22, 0.25, 1.4),
		&"rustle": _synth(900.0, 600.0, 0.06, 0.97, 2.0),
		&"smack": _synth(420.0, 110.0, 0.09, 0.35, 2.2),
		&"crack": _synth(1400.0, 200.0, 0.14, 0.8, 3.5),
	}
	_rush = AudioStreamPlayer.new()
	_rush.bus = &"Effects"
	var loop := _synth(140.0, 140.0, 0.8, 1.0, 0.0)
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = loop.data.size() / 2
	_rush.stream = loop
	add_child(_rush)
	EventBus.brush_dug.connect(_on_dug)
	EventBus.brush_piled.connect(_on_piled)
	EventBus.brush_refused.connect(_on_refused)
	EventBus.patch_bitten.connect(_on_bitten)
	EventBus.action_refused.connect(_on_action_refused)
	EventBus.water_breach.connect(_on_breach)
	EventBus.patch_seedling_ready.connect(func(_i, _p): Sfx.play(&"seedling_ready", play.bind(&"ready", -16.0, 0.2), 0.2))
	EventBus.patch_died.connect(func(_i, _p): Sfx.play(&"patch_die", play.bind(&"wilt", -12.0, 1.0), 1.0))
	EventBus.tun_awakened.connect(func(_i): Sfx.play(&"tun_awaken", play.bind(&"wake", -5.0, 0.5), 0.5); rumble(0.3, 0.6, 0.5))
	EventBus.resident_slept.connect(func(_i): Sfx.play(&"resident_sleep", play.bind(&"sleep", -14.0, 1.0), 1.0))
	EventBus.resident_woke.connect(func(_i): Sfx.play(&"resident_hello", play.bind(&"ready", -14.0, 1.0), 1.0))
	EventBus.great_drought_started.connect(func(): Sfx.play(&"drought_start", play.bind(&"gloom", -6.0, 3.0), 3.0); rumble(0.5, 0.2, 0.8))


func _synth(f0: float, f1: float, dur: float, noise: float, decay: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f0 * 7.0 + f1)
	var phase := 0.0
	var low := 0.0
	for i in n:
		var t := float(i) / float(n)
		phase += TAU * lerpf(f0, f1, t) / RATE
		low = lerpf(low, rng.randf_range(-1.0, 1.0), 0.35)
		var v := lerpf(sin(phase), low * 1.6, noise)
		v *= pow(1.0 - t, decay) * minf(1.0, i / (0.004 * RATE))
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 14000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	return s


## Gra dzwiek z losowa wysokoscia +-6%; `gap` to najkrotszy odstep miedzy powtorkami.
func play(name_: StringName, volume_db: float = -10.0, gap: float = 0.0, pitch: float = 1.0) -> bool:
	var now := Time.get_ticks_msec()
	if now - int(_last.get(name_, -100000)) < int(gap * 1000.0):
		return false
	_last[name_] = now
	for p in _players:
		if not p.playing:
			p.stream = _sounds[name_]
			p.pitch_scale = pitch * randf_range(0.94, 1.06)
			p.volume_db = volume_db
			p.play()
			return true
	return false


## Drgania pada: tylko duze zdarzenia, wylaczalne w opcjach razem z kamera.
func rumble(weak: float, strong: float, seconds: float) -> void:
	if not Settings.vibration or InputPrompts.current_device == InputPrompts.DeviceType.KEYBOARD:
		return
	for device in Input.get_connected_joypads():
		Input.start_joy_vibration(device, weak, strong, seconds)


## Czy wolno teraz na duzy efekt; zuzywa limit. force: rzadkie z natury (linienie) zawsze moze.
func take_large(force: bool = false) -> bool:
	var now := float(Time.get_ticks_msec())
	if not force and now - _large_at < Tuning.feel.large_effect_cooldown_s * 1000.0:
		return false
	_large_at = now
	return true


## Efekt o danej wadze. Duzy ponad limit schodzi do sredniego. Zwraca wage, jaka faktycznie poszla.
func effect(weight: Weight, pos: Vector2, color: Color, shake: float = 2.0) -> Weight:
	if weight == Weight.LARGE and not take_large():
		weight = Weight.MEDIUM
	Juice.burst(pos, color, 4 if weight == Weight.SMALL else 8, 16.0 if weight == Weight.SMALL else 36.0)
	if weight == Weight.SMALL:
		return weight
	var rig := _rig()
	if rig != null:
		rig.add_squash_impulse(-0.5)
	rumble(0.3, 0.0, 0.15)
	if weight == Weight.LARGE:
		EventBus.camera_shake.emit(shake, 0.5) # SmoothCamera respektuje Settings.screen_shake
		rumble(0.4, 0.4, 0.4)
	return weight


func _rig() -> TardigradeSprite:
	var p := get_tree().get_first_node_in_group(&"player") as Player
	return p.rig if p != null else null


func _on_dug(pos: Vector2, mat: int, _mass: float) -> void:
	var m := clampi(mat, 0, CRUMBS.size() - 1)
	var file: StringName = [&"dig_soft", &"dig_felt", &"dig_soft", &"dig_moss", &"dig_moss"][m]
	if Sfx.play(file, play.bind(&"dig", -13.0, 0.09, Tuning.feel.dig_pitch[m]), 0.09):
		Juice.burst(pos, CRUMBS[m], 3, 16.0, CRUMB_SHAPES[m])


func _on_piled(pos: Vector2, mat: int, _mass: float) -> void:
	var m := clampi(mat, 0, CRUMBS.size() - 1)
	if Sfx.play(&"pile", play.bind(&"pile", -14.0, 0.11, Tuning.feel.dig_pitch[m]), 0.11):
		Juice.burst(pos, CRUMBS[m].darkened(0.2), 2, 9.0, CRUMB_SHAPES[m])


func _on_refused(pos: Vector2, reason: StringName) -> void:
	var file: StringName = {&"quartz": &"quartz_bounce", &"shell": &"shell_refuse", &"belly_empty": &"belly_empty"}.get(reason, &"refuse")
	_play_refusal(file)
	if not REFUSALS.has(reason):
		return
	var now := float(Time.get_ticks_msec())
	if now - float(_said.get(reason, -1.0e12)) < Tuning.feel.refusal_text_gap_s * 1000.0:
		return
	_said[reason] = now
	Juice.float_text(pos, REFUSALS[reason], Color("FF9A6A"))


## Pelny brzuch i pelna spizarnia maja wlasne pliki; wtedy zwykle "nu-nu" milczy.
func _on_action_refused(_pos: Vector2, reason: StringName) -> void:
	if (reason == &"full" and Sfx.has(&"belly_full")) or (reason == &"pantry_full" and Sfx.has(&"pantry_full")):
		return
	_play_refusal(&"refuse")


func _play_refusal(file: StringName) -> void:
	Sfx.play(file, play.bind(&"no", -10.0, 0.25), Tuning.feel.audio_refuse_gap_s)


func is_breaching() -> bool:
	return _breach_t >= 0.0


func _on_bitten(_id: int, _pos: Vector2, _left: int, _cap: int) -> void:
	var now := GameState.play_time * 1000.0  # stoi w pauzie
	_streak = _streak + 1 if absf(now - _bite_at) <= Tuning.feel.bite_streak_s * 1000.0 else 1
	_bite_at = now
	if _streak == 3:
		Sfx.play(&"bite_smack", play.bind(&"smack", -8.0))
		var rig := _rig()
		if rig != null:
			rig.flash_belly()


## Przebicie tamy: chwila ciszy, potem szum rosnacy z przeplywem i piana na czole.
func _on_breach(pos: Vector2, _volume: float) -> void:
	var F: FeelTuning = Tuning.feel
	var total := WaterSim.volume_in_rect(Rect2(pos - Vector2(48, 48), Vector2(96, 72)))
	if _breach_t >= 0.0:
		_breach_end = maxf(_breach_end, _breach_t + F.breach_rush_fade_s)
		return
	if total < F.breach_medium_volume:
		if Sfx.play(&"water_breach", play.bind(&"gush", -16.0, 1.2), 1.2, -8.0):
			Juice.burst(pos, Color("9fe6ee"), 5, 30.0)
		return
	_breach_pos = pos
	_breach_t = 0.0
	_breach_end = F.breach_silence_s + F.breach_rush_rise_s
	_breach_db = F.breach_rush_db + clampf(total - F.breach_large_volume, -6.0, 3.0)
	_foam_t = 0.0
	_set_silence(true)
	var weight := Weight.LARGE if total >= F.breach_large_volume else Weight.MEDIUM
	get_tree().create_timer(F.breach_silence_s, false, false, true).timeout.connect(func() -> void:
		_set_silence(false)
		# plik water_breach niesie caly przelew, wiec syntetyczny szum wtedy nie startuje
		Sfx.play(&"water_breach", func() -> void:
			_rush.volume_db = -40.0
			_rush.play()
			play(&"gush", -10.0))
		effect(weight, pos, Color("9fe6ee"), minf(F.breach_shake_max, total * F.breach_shake_per_volume)))


## Cisza na chwile: wycisza Master i przywraca ustawienie gracza z Settings.
func _set_silence(on: bool) -> void:
	_silenced = on
	if on:
		AudioServer.set_bus_mute(0, true)
	else:
		Settings.set_volume(&"Master", Settings.volumes[&"Master"])


func _process(delta: float) -> void:
	if _breach_t < 0.0:
		return
	_rush.stream_paused = get_tree().paused
	if get_tree().paused:
		return
	var F: FeelTuning = Tuning.feel
	_breach_t += delta
	if _breach_t < F.breach_silence_s:
		return
	var rise := clampf((_breach_t - F.breach_silence_s) / F.breach_rush_rise_s, 0.0, 1.0)
	var fade := clampf((_breach_t - _breach_end) / F.breach_rush_fade_s, 0.0, 1.0)
	var flow := WaterSim.current_at(_breach_pos)
	var strength := rise * (1.0 - fade) * clampf(0.6 + flow.length() / 20.0, 0.6, 1.0)
	_rush.volume_db = _breach_db + linear_to_db(maxf(0.01, strength))
	_rush.pitch_scale = lerpf(0.8, 1.15, rise)
	_foam_t -= delta
	if _foam_t <= 0.0 and fade <= 0.0:
		_foam_t = 0.12
		var front := _breach_pos + flow.limit_length(24.0) * (_breach_t - F.breach_silence_s)
		Juice.burst(front, Color("e8fbff"), 3, 14.0)
	if fade >= 1.0:
		_breach_t = -1.0
		_rush.stop()


func _exit_tree() -> void:
	if _silenced:
		_set_silence(false)
