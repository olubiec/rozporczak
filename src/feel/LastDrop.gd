class_name LastDrop
extends Node
## Na styk (PLAN_MVP 5): ostatnie 10% wilgoci to bicie serca i winieta, a dotarcie do wody daje ulge.
## Zadnej kary, tylko napiecie.

const SHADER := "shader_type canvas_item;
uniform float strength = 0.0;
uniform float beat = 0.0;
void fragment() {
	vec2 d = (UV - vec2(0.5)) * vec2(1.25, 1.0);
	float edge = smoothstep(0.22 - 0.05 * beat, 0.62, length(d));
	COLOR = vec4(0.16, 0.02, 0.03, edge * strength * (0.75 + 0.25 * beat));
}"

var armed := false
var beat := 0.0
var reliefs := 0

var _player: Player
var _layer: CanvasLayer
var _mat: ShaderMaterial
var _beat_t := 0.0
var _second := false
var _strength := 0.0


func _init(p: Player = null) -> void:
	_player = p


func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = SmoothView.LAYER + 1 # nad gotowym obrazem swiata, inaczej by go nie bylo widac
	_layer.visible = false
	add_child(_layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = Shader.new()
	_mat.shader.code = SHADER
	rect.material = _mat
	_layer.add_child(rect)


func _process(delta: float) -> void:
	if _player == null:
		return
	var state := _player.state_machine.get_state_name()
	# linienie i sen same przywracaja wilgoc: bez "ulgi"
	if state == &"Molt" or state == &"Timelapse":
		armed = false
	var ratio := _player.hydration / maxf(1.0, _player.max_hydration)
	update(delta, ratio, _player.is_in_water() or WaterSim.is_raining() or _at_home(), state != &"Dehydrated")


func _at_home() -> bool:
	return _player.global_position.distance_to(GameState.active_shelter_pos) < 28.0


## ratio: ulamek wilgoci, wet: cos wlasnie nawadnia, alive: serce bije (nie przy odwodnieniu).
func update(delta: float, ratio: float, wet: bool, alive: bool = true) -> void:
	var E: ExtrasTuning = Tuning.extras
	beat = move_toward(beat, 0.0, delta * 4.0)
	if ratio <= E.last_drop_ratio and not wet:
		if not armed:
			armed = true
			_beat_t = 0.0
			Herbarium.discover(&"last_drop")
		if alive:
			_beat_t -= delta
			if _beat_t <= 0.0:
				_thump(clampf(ratio / maxf(0.001, E.last_drop_ratio), 0.0, 1.0))
	elif armed and wet:
		armed = false
		_relief()
	elif ratio > E.last_drop_ratio * 2.0:
		armed = false
	_strength = move_toward(_strength, E.vignette_alpha if armed else 0.0, delta * (1.5 if armed else 3.0))
	if _layer != null:
		_layer.visible = _strength > 0.01
		_mat.set_shader_parameter(&"strength", _strength)
		_mat.set_shader_parameter(&"beat", beat)


## Dwa uderzenia ("lub-dub"), potem przerwa tym krotsza, im bardziej sucho.
func _thump(k: float) -> void:
	var E: ExtrasTuning = Tuning.extras
	beat = 1.0
	# plik heartbeat_loop gra AudioWatcher; synteza tylko, gdy go nie ma
	if not Sfx.has(&"heartbeat_loop"):
		FeelDirector.play(&"pile", E.heartbeat_db - (4.0 if _second else 0.0), 0.0, 0.5 if _second else 0.6)
	FeelDirector.rumble(0.0 if _second else 0.25, 0.0, 0.07)
	_beat_t = lerpf(E.heartbeat_fast_s, E.heartbeat_slow_s, k) if _second else 0.18
	_second = not _second


func _relief() -> void:
	reliefs += 1
	_second = false
	if _player == null:
		return
	var at := _player.global_position + Vector2(0, -6)
	Juice.burst(at, Color("cdf2f8"), 18, 60.0)
	Juice.float_text(at + Vector2(0, -10), "AHHH...", Color("9fe6ee"))
	FeelDirector.play(&"gush", -12.0, 0.5, 1.2)
	FeelDirector.play(&"wake", -14.0, 0.5)
	if _player.rig != null:
		_player.rig.add_squash_impulse(-0.7)
