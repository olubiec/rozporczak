class_name MorningSurprise
extends Node
## Poranna niespodzianka (PLAN_MVP 5): po deszczu jedna kaluza cos przynosi (zarodnik albo zalazek
## fioletowej odmiany). Bez losowania "czy": deszcz = prezent, miejsce i rodzaj z seeda i doby.
## Stan w GameState.surprise, wiec przezywa zapis. Nieodebrany znika nastepnego ranka.

var gift: MorningGift = null

var _wait := -1.0
var _col := 0
var _from := 0
var _to := 0
var _found: Array[Vector2] = []


func _ready() -> void:
	add_to_group(&"morning_surprise")
	EventBus.weather_revealed.connect(_on_weather)


func _on_weather(day: int, kind: StringName) -> void:
	_wait = -1.0
	if int(GameState.surprise.get("day", -1)) == day:
		if not bool(GameState.surprise.get("taken", false)):
			_spawn()
		return
	_clear()
	if Coop.owns_world() and kind == &"rain" and day >= Tuning.extras.surprise_first_day:
		_wait = Tuning.extras.surprise_delay_s
		_col = 0


## Stan od gospodarza (gra w sieci).
func sync_from_state() -> void:
	var there := not GameState.surprise.is_empty() and not bool(GameState.surprise.get("taken", false))
	if there != is_instance_valid(gift):
		if there:
			_spawn()
		else:
			_clear()


func _process(delta: float) -> void:
	if _wait < 0.0 or not WaterSim.is_attached():
		return
	if _wait > 0.0:
		_wait = maxf(0.0, _wait - delta)
		if _wait == 0.0:
			_begin_scan(GameState.active_shelter_pos.x)
		return
	if _scan_step():
		_wait = -1.0
		_place(GameState.days)


func _begin_scan(home_x: float) -> void:
	var reach: float = Tuning.extras.surprise_max_distance
	_from = maxi(0, WaterSim.world_to_cell(Vector2(home_x - reach, 0)).x)
	_to = mini(WaterSim.cols, WaterSim.world_to_cell(Vector2(home_x + reach, 0)).x + 1)
	_col = _from
	_found.clear()


## Kilka kolumn na klatke. True, gdy przejrzane wszystkie.
func _scan_step() -> bool:
	var E: ExtrasTuning = Tuning.extras
	var end := mini(_to, _col + E.surprise_cols_per_frame)
	var home := GameState.active_shelter_pos.x
	var world := get_tree().get_first_node_in_group(&"terrain_world") as InfiniteMoss
	while _col < end:
		for j in range(1, WaterSim.rows - 1):
			var c := Vector2i(_col, j)
			var at := WaterSim.cell_to_world(c)
			if absf(at.x - home) < E.surprise_min_distance or not is_puddle(c):
				continue
			if world != null and world.gen.stamps.covers(at, 8.0):
				continue
			# podloga kaluzy: prezent nie zawisnie, gdy woda wyschnie
			_found.append(at + Vector2(0, WaterSim.cell * 0.5))
		_col += 1
	return _col >= _to


## Kaluza: woda na dnie, powietrze nad nia i sasiad z woda (nie pojedyncza kropla).
static func is_puddle(c: Vector2i) -> bool:
	var vmin: float = Tuning.extras.surprise_min_volume
	var at := WaterSim.cell_to_world(c)
	var s := WaterSim.cell
	if WaterSim.is_solid_cell(c) or WaterSim.volume_at(at) < vmin or not WaterSim.is_solid_cell(c + Vector2i(0, 1)):
		return false
	if WaterSim.is_solid_cell(c - Vector2i(0, 1)) or WaterSim.volume_at(at - Vector2(0, s)) > 0.1:
		return false
	return WaterSim.volume_at(at - Vector2(s, 0)) >= vmin or WaterSim.volume_at(at + Vector2(s, 0)) >= vmin


func _place(day: int) -> void:
	if _found.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([WeatherManager.weather_seed, day, "gift"])
	var near := same_floor(_found, GameState.active_shelter_pos.y)
	var at := near[rng.randi_range(0, near.size() - 1)]
	GameState.surprise = {"day": day, "x": at.x, "y": at.y, "kind": kind_for(day), "taken": false}
	_spawn()
	var p := get_tree().get_first_node_in_group(&"player") as Node2D
	if p != null:
		Juice.float_text(p.global_position + Vector2(0, -20), "The rain left something", Color("d3bdf5"))


## Kaluze na wysokosci domu; gdy nie ma zadnej, ta najblizsza w pionie (deszcz zawsze cos daje).
static func same_floor(found: Array[Vector2], home_y: float) -> Array[Vector2]:
	var best := found[0]
	var near: Array[Vector2] = []
	for p in found:
		if absf(p.y - home_y) <= Tuning.extras.surprise_max_height:
			near.append(p)
		if absf(p.y - home_y) < absf(best.y - home_y):
			best = p
	if near.is_empty():
		near.append(best)
	return near


## Na zmiane: co surprise_spore_every-ty prezent to zarodnik.
static func kind_for(day: int) -> StringName:
	return &"spore" if day % maxi(1, Tuning.extras.surprise_spore_every) == 0 else &"seedling"


func _spawn() -> void:
	_clear()
	gift = MorningGift.new()
	gift.kind = StringName(GameState.surprise.kind)
	gift.position = Vector2(float(GameState.surprise.x), float(GameState.surprise.y))
	var w := get_tree().get_first_node_in_group(&"terrain_world")
	var host: Node = w.get_node_or_null("Gameplay") if w != null else null
	(host if host != null else get_parent()).add_child(gift)


func _clear() -> void:
	if is_instance_valid(gift):
		gift.queue_free()
	gift = null
