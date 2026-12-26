extends Node
## Single access point for all game numbers (TASKS contract, rule 1).
## Usage: Tuning.feel.crawl_speed, Tuning.economy.belly_cap_t, Tuning.world.phase_day_s.

const FEEL_PATH := "res://data/tuning/feel.tres"
const ECONOMY_PATH := "res://data/tuning/economy.tres"
const WORLD_PATH := "res://data/tuning/world.tres"
const EXTRAS_PATH := "res://data/tuning/extras.tres"
const COOP_PATH := "res://data/tuning/coop.tres"

var feel: FeelTuning
var economy: EconomyTuning
var world: WorldTuning
var extras: ExtrasTuning
var coop: CoopTuning


func _init() -> void:
	feel = _load(FEEL_PATH, FeelTuning)
	economy = _load(ECONOMY_PATH, EconomyTuning)
	world = _load(WORLD_PATH, WorldTuning)
	extras = _load(EXTRAS_PATH, ExtrasTuning)
	coop = _load(COOP_PATH, CoopTuning)


func day_length_s() -> float:
	return world.phase_morning_s + world.phase_day_s + world.phase_drying_s + world.phase_drought_s


static func ug_text(tenths: int) -> String:
	return "%d,%d µg" % [tenths / 10, absi(tenths) % 10]


func _load(path: String, type: Script) -> Resource:
	var res := load(path)
	if res == null or res.get_script() != type:
		push_error("Tuning: cannot load %s, using defaults" % path)
		return type.new()
	return res
