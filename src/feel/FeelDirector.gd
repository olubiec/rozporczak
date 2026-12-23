extends Node
## Warstwa odczuc (docs/KONCEPT_WDROZENIE.md §5): slucha sygnalow EventBus i dodaje dzwiek,
## okruchy, drgania kamery i pada. Systemy same niczego nie graja. Dzwieki sa skladane w kodzie.

const RATE := 22050
## Okruchy w kolorach materialu (soft, felt, quartz, moss, thicket).
const CRUMBS := [Color("a9774a"), Color("7d8f52"), Color("d8c9a8"), Color("7ea84e"), Color("6b8f45")]

var _sounds := {}
var _players: Array[AudioStreamPlayer] = []
var _last := {}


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
	}
	EventBus.brush_dug.connect(_on_dug)
	EventBus.brush_piled.connect(_on_piled)
	EventBus.brush_refused.connect(func(_p, _r): play(&"no", -10.0, 0.25))
	EventBus.action_refused.connect(func(_p, _r): play(&"no", -10.0, 0.25))
	EventBus.water_breach.connect(_on_breach)
	EventBus.patch_seedling_ready.connect(func(_i, _p): play(&"ready", -16.0, 0.2))
	EventBus.patch_died.connect(func(_i, _p): play(&"wilt", -12.0, 1.0))
	EventBus.tun_awakened.connect(func(_i): play(&"wake", -5.0, 0.5); rumble(0.3, 0.6, 0.5))
	EventBus.resident_slept.connect(func(_i): play(&"sleep", -14.0, 1.0))
	EventBus.resident_woke.connect(func(_i): play(&"ready", -14.0, 1.0))
	EventBus.great_drought_started.connect(func(): play(&"gloom", -6.0, 3.0); rumble(0.5, 0.2, 0.8))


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
func play(name_: StringName, volume_db: float = -10.0, gap: float = 0.0) -> bool:
	var now := Time.get_ticks_msec()
	if now - int(_last.get(name_, -100000)) < int(gap * 1000.0):
		return false
	_last[name_] = now
	for p in _players:
		if not p.playing:
			p.stream = _sounds[name_]
			p.pitch_scale = randf_range(0.94, 1.06)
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


func _on_dug(pos: Vector2, mat: int, _mass: float) -> void:
	if play(&"dig", -13.0, 0.09):
		Juice.burst(pos, CRUMBS[clampi(mat, 0, CRUMBS.size() - 1)], 3, 16.0)


func _on_piled(pos: Vector2, mat: int, _mass: float) -> void:
	if play(&"pile", -14.0, 0.11):
		Juice.burst(pos, CRUMBS[clampi(mat, 0, CRUMBS.size() - 1)].darkened(0.2), 2, 9.0)


func _on_breach(pos: Vector2, volume: float) -> void:
	if not play(&"gush", clampf(-18.0 + volume, -18.0, -6.0), 1.2):
		return
	Juice.burst(pos, Color("9fe6ee"), 10, 46.0)
	if volume >= 6.0:
		EventBus.camera_shake.emit(2.0, 0.3)
		rumble(0.4, 0.2, 0.25)
