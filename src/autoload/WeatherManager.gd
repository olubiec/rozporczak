extends Node

enum WeatherPhase {
	HUMID = 0,
	DRYING_WARNING = 1,
	DROUGHT = 2,
}

var current_phase: WeatherPhase = WeatherPhase.HUMID


func set_phase(phase: WeatherPhase) -> void:
	if current_phase == phase:
		return
	current_phase = phase
	EventBus.weather_phase_changed.emit(int(current_phase))


func cycle_phase() -> void:
	var next_phase: int = (int(current_phase) + 1) % 3
	set_phase(next_phase as WeatherPhase)


func get_drying_multiplier() -> float:
	match current_phase:
		WeatherPhase.HUMID:
			return 1.0
		WeatherPhase.DRYING_WARNING:
			return 2.0
		WeatherPhase.DROUGHT:
			return 5.0
	return 1.0


func get_phase_label() -> String:
	match current_phase:
		WeatherPhase.HUMID:
			return "HUMID"
		WeatherPhase.DRYING_WARNING:
			return "DRYING"
		WeatherPhase.DROUGHT:
			return "DROUGHT"
	return "HUMID"
