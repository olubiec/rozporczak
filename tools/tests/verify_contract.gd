extends Node
## C-00: tuning resources and SPEC §17 signal contract.

const SIGNALS := {
	&"brush_dug": 3, &"brush_piled": 3, &"brush_refused": 2, &"water_breach": 2,
	&"patch_bitten": 4, &"patch_seedling_ready": 2, &"patch_planted": 2, &"patch_died": 2,
	&"action_refused": 2, &"day_phase_changed": 2, &"weather_revealed": 2,
	&"night_started": 1, &"night_resolved": 1, &"belly_changed": 2, &"pantry_changed_ug": 2,
	&"tun_condition_met": 1, &"tun_awakened": 1, &"resident_slept": 1, &"resident_woke": 1,
}

var _passed := 0
var _failed := 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] " + msg)
	else:
		_failed += 1
		push_error("[FAIL] " + msg)


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	for path in [Tuning.FEEL_PATH, Tuning.ECONOMY_PATH, Tuning.WORLD_PATH]:
		_assert(ResourceLoader.exists(path), "tuning file exists: " + path)
	_assert(Tuning.feel is FeelTuning, "Tuning.feel is FeelTuning")
	_assert(Tuning.economy is EconomyTuning, "Tuning.economy is EconomyTuning")
	_assert(Tuning.world is WorldTuning, "Tuning.world is WorldTuning")
	_assert(is_equal_approx(Tuning.day_length_s(), 300.0), "day = 300 s (SPEC §8)")
	var e := Tuning.economy
	_assert(e.belly_cap_t == 120 and e.pantry_cap_t == 400, "belly 12 µg, pantry 40 µg (SPEC §7)")
	_assert(e.dig_cost_t * 60 == e.belly_cap_t, "M7-E4: 0.2 × 60 strokes = 12.0 exactly")
	_assert(e.planted_cap_start_t <= e.planted_cap_max_t, "planted cap start <= max")
	_assert(e.wild_mass_min_t <= e.wild_mass_max_t, "wild mass min <= max")
	var w_sum := 0
	for v in Tuning.world.weather_weights.values():
		w_sum += int(v)
	_assert(w_sum == 100, "weather weights sum to 100")
	_assert(Tuning.ug_text(125) == "12,5 µg", "ug_text formats tenths")

	var have := {}
	for s in EventBus.get_signal_list():
		have[StringName(s.name)] = s.args.size()
	for sig in SIGNALS:
		_assert(have.get(sig, -1) == SIGNALS[sig], "EventBus.%s(%d args)" % [sig, SIGNALS[sig]])

	print("verify_contract: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)
