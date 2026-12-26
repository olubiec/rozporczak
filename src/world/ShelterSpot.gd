class_name ShelterSpot
extends Area2D
## Norka w kacie lisciowym. Aktywna norka to "dom" petli:
## - wejscie z pelnym brzuchem = trawienie do spizarni (ulga + nagroda),
## - menisk wody powoli nawilza,
## - [E] otwiera norke: linienie, spizarnia, kolonia.
## Obca norka daje schronienie i sen od pierwszego wejscia, ale domem staje sie dopiero, gdy gracz
## przespi w niej kilka nocy pod rzad i zaplaci prowiantem za przeprowadzke.

@export var is_starting_shelter: bool = false
@export var shelter_label: String = "Burrow"

const HOME_RADIUS := 26.0
const HOME_REGEN := 9.0

var is_claimed: bool = false
var _colony: BurrowColony = null
var _deposit_cd := [0.0, 0.0]   # osobno dla kazdego gracza
var _ready_pulse: float = 0.0
var _full_told := [false, false]
var _confirm_t := 0.0

@onready var glow_spore: GlowSpore = get_node_or_null("GlowSpore")
@onready var marker: Sprite2D = get_node_or_null("Sprite2D")


func _ready() -> void:
	add_to_group(&"shelters")
	if is_starting_shelter:
		is_claimed = true
		GameState.set_active_shelter(global_position)
	is_claimed = is_claimed or GameState.discovered_shelters.has(global_position)
	_sync_spore()
	EventBus.active_shelter_changed.connect(_on_active_shelter_changed)
	EventBus.timelapse_finished.connect(_on_night_over)


func is_active() -> bool:
	return GameState.active_shelter_pos.distance_to(global_position) < 10.0


func interact(player: Player) -> void:
	if is_active():
		EventBus.burrow_menu_requested.emit()
		return
	_find(player)
	var E: EconomyTuning = Tuning.economy
	var why := GameState.move_block_reason(global_position)
	if why != &"":
		var left := E.settle_nights - GameState.settle_nights_at(global_position)
		Juice.float_text(global_position + Vector2(0, -16), Loc.t("NEEDS %d FOOD IN PANTRY") % E.move_food if why == &"food"
				else "SLEEP HERE 1 MORE NIGHT" if left == 1 else Loc.t("SLEEP HERE %d MORE NIGHTS") % left, Color("FF9A6A"))
		EventBus.action_refused.emit(global_position, &"no_shelter")
		return
	if _confirm_t <= 0.0:
		_confirm_t = E.move_confirm_s
		player.tell(&"interaction_prompt_changed", [Loc.t("{interact} again: leave the old home (-%d food)") % E.move_food])
		return
	_confirm_t = 0.0
	GameState.move_home(global_position)
	_sync_spore()
	Juice.burst(global_position + Vector2(0, -8), Color("ffb648"), 10, 40.0)
	Juice.float_text(global_position + Vector2(0, -12), "NEW HOME", Color("FFE36E"))
	player.tell(&"interaction_prompt_changed", [get_prompt_text()])


## Pierwsze wejscie: norka trafia na mape i mozna w niej spac.
func _find(_player: Player) -> void:
	if is_claimed:
		return
	is_claimed = true
	if GameState.discover_shelter(global_position):
		Juice.float_text(global_position + Vector2(0, -16), "SHELTER FOUND", Color("9fe6ee"))
	_sync_spore()


## Oswajanie liczy sie po kazdej przespanej tu nocy.
func _on_night_over(was_blown_away: bool, _pos: Vector2) -> void:
	if was_blown_away or not Coop.owns_world():
		return
	var p := get_tree().get_first_node_in_group(&"player") as Player
	if p == null or p.global_position.distance_to(global_position) > Tuning.economy.sleep_radius:
		return
	GameState.count_settle_night(global_position)
	if is_active():
		return
	var n := GameState.settle_nights_at(global_position)
	get_tree().call_group(&"hud", &"toast", "This burrow feels like home now. You may move in." if n >= Tuning.economy.settle_nights
			else Loc.t("The new burrow smells a little like you (%d/%d)") % [n, Tuning.economy.settle_nights], Color("cfe8a0"), 3.5)


func get_prompt_text() -> String:
	if is_active():
		if GameState.can_molt_any():
			return "{interact} Burrow - READY TO MOLT!"
		return Loc.t("{interact} Burrow (pantry %d/%d)") % [GameState.pantry_total(), GameState.pantry_cap()]
	var n := GameState.settle_nights_at(global_position)
	if n >= Tuning.economy.settle_nights:
		return Loc.t("{interact} Move home here (-%d food)") % Tuning.economy.move_food
	return Loc.t("Shelter, not home (slept %d/%d)") % [n, Tuning.economy.settle_nights]


func _physics_process(delta: float) -> void:
	_confirm_t = maxf(0.0, _confirm_t - delta)
	if not is_active():
		if not is_claimed and Coop.owns_world():
			for p in Coop.players():
				if p.global_position.distance_to(global_position + Vector2(0, -6)) <= HOME_RADIUS:
					_find(p)
		return
	for p in Coop.players():
		GameState.acting = p.slot
		_host(p, delta)
	GameState.acting = 0


## Dom dla jednego gracza: menisk i spizarnia.
func _host(player: Player, delta: float) -> void:
	var who := player.slot
	_deposit_cd[who] = maxf(0.0, _deposit_cd[who] - delta)
	if player.global_position.distance_to(global_position + Vector2(0, -6)) > HOME_RADIUS:
		_full_told[who] = false
		return
	var st := player.state_machine.get_state_name()
	if st == &"Dehydrated" or st == &"Timelapse":
		return
	# menisk w kacie lisciowym: dom powoli nawilza
	if player.puppet == null and player.hydration < player.max_hydration:
		var regen := HOME_REGEN * (Tuning.economy.hunger_regen_mult if GameState.hunger_left > 0.0 else 1.0)
		player.hydration = minf(player.max_hydration, player.hydration + regen * delta)
		player.tell(&"hydration_changed", [player.hydration, player.max_hydration])
	if not GameState.belly.is_empty() and _deposit_cd[who] <= 0.0 and Coop.owns_world():
		_deposit_cd[who] = 1.0
		if GameState.can_deposit():
			_deposit(player)
		elif not _full_told[who]:
			_full_told[who] = true
			Juice.float_text(global_position + Vector2(0, -16), "PANTRY FULL", Color("FF9A6A"))
			Sfx.play(&"pantry_full", Juice.tone.bind(0.55, -10.0), Tuning.feel.audio_refuse_gap_s)
			EventBus.action_refused.emit(global_position, &"pantry_full")


## Kulki pokarmu wylatuja z brzucha do spizarni jedna po drugiej, z rosnacym tonem.
func _deposit(player: Player) -> void:
	var from := player.global_position + Vector2(0, -10)
	var foods := GameState.deposit_belly()
	var value := 0
	for i in range(foods.size()):
		var f: StringName = foods[i]
		value += int(GameState.FOODS[f]["value"])
		var col := GameState.food_color(f)
		var pitch := 1.0 + 0.12 * i
		Juice.fly_orb(from, global_position + Vector2(0, -4), col, 0.09 * i, func():
			Sfx.play(&"deposit", Juice.tone.bind(pitch, -7.0))
			Juice.burst(global_position + Vector2(0, -4), col, 4, 18.0))
	var msg := Loc.t("+%d STORED") % value
	if not GameState.belly.is_empty():
		_full_told[player.slot] = true
		msg += Loc.t(" - PANTRY FULL")
	if GameState.can_molt_any():
		msg += Loc.t(" - MOLT READY!")
	get_tree().create_timer(0.09 * foods.size() + 0.4).timeout.connect(func():
		Juice.float_text(global_position + Vector2(0, -16), msg, Color("FFE36E"))
		if GameState.can_molt_any():
			Sfx.play(&"seedling_ready", Juice.tone.bind(1.8, -4.0), 0.2))


func _process(delta: float) -> void:
	# znacznik pulsuje, gdy w spizarni jest dosc na linienie (cel w zasiegu wzroku)
	if marker == null:
		return
	if is_active() and GameState.can_molt_any():
		_ready_pulse += delta * 5.0
		var k := 1.0 + 0.35 * (0.5 + 0.5 * sin(_ready_pulse))
		marker.modulate = Color(k, k, 0.9 * k, 1.0)
	else:
		marker.modulate = Color.WHITE


func _on_active_shelter_changed(_pos: Vector2) -> void:
	_sync_spore()


func _sync_spore() -> void:
	var active := is_active()
	if active and _colony == null:
		_colony = BurrowColony.new()
		_colony.name = "Colony"
		_colony.position = Vector2(0, 2)
		add_child(_colony)
	elif not active and _colony != null:
		_colony.queue_free()
		_colony = null
	if glow_spore == null:
		return
	glow_spore.base_energy = 0.42 if (is_claimed or active) else 0.14
	if glow_spore.halo != null:
		glow_spore.halo.visible = is_claimed or active
