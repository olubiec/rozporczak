class_name AlgaePatch
extends Area2D
## Kepka glonow (SPEC §6): dzika albo posadzona. Skubie sie kesami (przytrzymaj interakcje albo dzgnij),
## ostatni kes to zalazek: zjesc, zabrac w pyszczek albo zostawic. Posadzona rosnie tylko przy wodzie.
## Stan trzyma GameState.patches pod kluczem = pozycja, wiec przezywa zapis i ponowne budowanie chunka.

const GREEN := Color("7EA84E")
const GREEN_DARK := Color("4f7a3c")
const GREEN_LIGHT := Color("b9d877")
const DRY := Color("8c7a4a")
const SEED_WILD := Color("7fe0c0")
const SEED_OWN := Color("e6f28a")
## Odmiana z porannej niespodzianki: ten sam smak, inna barwa (tylko rysunek).
const VIOLET := Color("9a7fd0")
const VIOLET_DARK := Color("6a5298")
const VIOLET_LIGHT := Color("d3bdf5")

var planted := false
var mass := 2
var cap := 2
var dry_days := 0
var wet_streak := 0
var gone := false       # dziki zalazek zjedzony: nie wroci
var dead := false       # obumarla posadzona: slad na jeden dzien
var sown := false       # posadzona przez gracza (nie startowa): jej odrost jest czynem
var guard := false      # dzika od straznika kepek (PatchGuard odtwarza ja po wczytaniu)
var tint := 0           # 1 = fioletowa odmiana (zalazek z porannej niespodzianki)
var is_collected: bool:
	get:
		return gone or dead or mass <= 0

var _key := Vector2i.ZERO
var _nibbler: Player = null
var _bite_t := 0.0
var _bites_in_row := 0
var _squash := 0.0
var _shown := -1.0      # masa na rysunku: dogania prawdziwa, wiec kepka kurczy sie plynnie
var _tug := 0.0         # 0..1: ile brakuje do oderwania kesa
var _lean := 0.0
var _t := 0.0
var _moist := false
var _moist_t := 0.0
var _seen: VisibleOnScreenNotifier2D
var _bites: Bites
var _near := 0.0        # 0..1: gracz obok, wiec widac licznik kesow


func _ready() -> void:
	add_to_group(&"food")
	add_to_group(&"patches")
	collision_layer = 8
	collision_mask = 0
	monitoring = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 8.0
	shape.shape = circle
	shape.position = Vector2(0, -4)
	add_child(shape)
	z_index = 2
	_bites = Bites.new()
	_bites.of = self
	_bites.z_index = 20
	add_child(_bites)
	_seen = VisibleOnScreenNotifier2D.new()
	_seen.rect = Rect2(-16, -24, 32, 32)
	add_child(_seen)
	_key = Vector2i(global_position.round())
	_t = randf() * TAU
	if GameState.patches.has(_key):
		_read(GameState.patches[_key])
	elif planted:
		_store()
	else:
		var E: EconomyTuning = Tuning.economy
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(_key)
		cap = rng.randi_range(E.patch_wild_bites_min, E.patch_wild_bites_max)
		mass = cap
	EventBus.grow_cycle_completed.connect(_on_new_day)
	EventBus.patch_planted.connect(_on_planted)
	_sync_shape()


func _read(d: Dictionary) -> void:
	planted = bool(d.planted)
	mass = int(d.m)
	cap = int(d.cap)
	dry_days = int(d.dry)
	wet_streak = int(d.wet)
	gone = bool(d.gone)
	dead = bool(d.dead)
	sown = bool(d.get("sown", false))
	guard = bool(d.get("guard", false))
	tint = int(d.get("tint", 0))


func _on_planted(_id: int, pos: Vector2) -> void:
	if Vector2i(pos.round()) == _key and planted:
		sown = true
		_touch()


func key() -> Vector2i:
	return _key


## Stan od gospodarza (gra w sieci).
func sync_from_state() -> void:
	if not GameState.patches.has(_key):
		if planted:
			queue_free()
		return
	var before := mass
	_read(GameState.patches[_key])
	if mass != before:
		_squash = 1.0 if mass < before else -1.0
	_sync_shape()
	queue_redraw()


## Kes zerwany przez mlode (GameState.gather_from_beds).
func harvest_bite() -> void:
	mass -= 1
	_squash = 1.0
	_touch()


func _store() -> void:
	GameState.patches[_key] = {"planted": planted, "m": mass, "cap": cap, "dry": dry_days, "wet": wet_streak,
		"gone": gone, "dead": dead, "sown": sown, "guard": guard, "tint": tint, "day": int((GameState.patches.get(_key, {}) as Dictionary).get("day", GameState.days))}


func _touch() -> void:
	_store()
	GameState.patches[_key].day = GameState.days
	_sync_shape()
	queue_redraw()


func _sync_shape() -> void:
	monitorable = not is_collected


func is_seedling() -> bool:
	return mass == 1 and not gone and not dead


func get_food_id() -> StringName:
	return &"algae"


## Woda w poblizu dzisiaj albo menisk przy aktywnej norce.
func is_moist() -> bool:
	if GameState.active_shelter_pos.distance_to(global_position) <= Tuning.economy.home_moist_radius:
		return true
	return WaterSim.was_moist_today(global_position + Vector2(0, 3))


# --------------------------------------------------------------------------------------
# Skubanie
# --------------------------------------------------------------------------------------

func interact(player: Player) -> void:
	if is_collected:
		return
	# zalazek sie zabiera; zjesc go mozna dopiero, gdy pyszczek niesie juz inny
	if is_seedling() and GameState.seedling.is_empty():
		_take()
		return
	if GameState.is_belly_full():
		_refuse("BELLY FULL")
		EventBus.belly_full_bumped.emit()
		return
	if _nibbler == null:
		_nibbler = player
		_bite_t = 0.0
		_bites_in_row = 0


func on_pierced(player: Player) -> void:
	if is_collected:
		return
	# dzgniecie zalazka = zabranie do pyszczka (gdy wolny), inaczej jeden kes
	if is_seedling() and GameState.seedling.is_empty():
		_take()
		return
	_bite(player)


func _bite(player: Player) -> bool:
	if not GameState.eat(&"algae"):
		_refuse("BELLY FULL")
		return false
	mass -= 1
	_bites_in_row += 1
	_squash = 1.0
	_lean = signf(player.global_position.x - global_position.x) if player != null else 0.0
	Juice.burst(global_position + Vector2(0, -5), GREEN_LIGHT, 5, 22.0)
	Sfx.play(&"bite", Juice.tone.bind(0.85 + 0.12 * _bites_in_row, -9.0))
	if player != null:
		Juice.fly_orb(global_position + Vector2(0, -6), player, GREEN)
	EventBus.patch_bitten.emit(hash(_key), global_position, mass, cap)
	if mass <= 0 and not planted:
		gone = true
		Juice.float_text(global_position + Vector2(0, -8), "GONE", Color("c9b79a"))
	elif mass <= 0:
		dead = true
	elif mass == 1:
		EventBus.patch_seedling_ready.emit(hash(_key), global_position)
		Juice.float_text(global_position + Vector2(0, -16), "LAST BITE = SEEDLING", SEED_OWN)
		Sfx.play(&"seedling_ready", Juice.tone.bind(1.7, -12.0), 0.2)
	_touch()
	if GameState.acting == 0:
		EventBus.interaction_prompt_changed.emit(get_prompt_text())
	return true


func _take() -> void:
	GameState.seedling = {"wild": not planted}
	if tint != 0:
		GameState.seedling["tint"] = tint
	mass = 0
	if planted:
		GameState.patches.erase(_key)
		queue_free()
	else:
		gone = true
		_touch()
	Sfx.play(&"seedling_pick", Juice.tone.bind(1.4, -8.0))
	Juice.float_text(global_position + Vector2(0, -10), "SEEDLING", SEED_OWN)
	if GameState.acting == 0:
		EventBus.interaction_prompt_changed.emit("")


## Pierwszy odrost (Moments): kepka przeciaga sie i blyszczy.
func greet() -> void:
	_squash = -1.0
	Juice.burst(global_position + Vector2(0, -8), GREEN_LIGHT, 14, 34.0)


func _refuse(text: String) -> void:
	_squash = 0.4
	Juice.float_text(global_position + Vector2(0, -10), text, Color("FF9A6A"))
	EventBus.action_refused.emit(global_position, &"full")


func _process(delta: float) -> void:
	_t += delta
	_squash = move_toward(_squash, 0.0, delta * 4.0)
	_lean = move_toward(_lean, 0.0, delta * 3.0)
	_tug = move_toward(_tug, 0.0, delta * 6.0)
	_shown = float(mass) if _shown < 0.0 else move_toward(_shown, float(mass), delta * Tuning.feel.patch_shrink_speed)
	_moist_t -= delta
	if _moist_t <= 0.0:
		_moist_t = 0.5 + randf() * 0.2
		_moist = is_moist()
	if _nibbler != null:
		GameState.acting = _nibbler.slot if is_instance_valid(_nibbler) else 0
		_nibble(delta)
		GameState.acting = 0
	if _seen.is_on_screen():
		var p := Coop.me()
		var close := p != null and p.global_position.distance_to(global_position) < Tuning.economy.nibble_reach * 2.5
		_near = move_toward(_near, 1.0 if close and not is_collected else 0.0, delta * 5.0)
		queue_redraw()
		_bites.queue_redraw()


func _nibble(delta: float) -> void:
	var p := _nibbler
	var reach: float = Tuning.economy.nibble_reach + 6.0
	if not is_instance_valid(p) or is_collected or not p.controls.pressed(&"interact") \
			or p.global_position.distance_to(global_position) > reach + 4.0 or p.velocity.length() > 30.0:
		_nibbler = null
		return
	# nitki ciagna sie do pyska
	_lean = move_toward(_lean, signf(p.global_position.x - global_position.x), delta * 8.0)
	_bite_t += delta
	# zalazek zjada sie dluzej i osobnym przytrzymaniem, zeby nie zniknal z rozpedu
	var need: float = Tuning.economy.seed_eat_time if is_seedling() else Tuning.economy.bite_time
	_tug = _bite_t / need
	if _bite_t < need:
		return
	_bite_t = 0.0
	var was_seed := mass == 2
	if not _bite(p) or was_seed or is_collected:
		_nibbler = null


func get_prompt_text() -> String:
	if is_collected:
		return ""
	var wet := "" if not planted else Loc.t("  (moist)" if _moist else "  (dry!)")
	if is_seedling():
		return Loc.t("{interact} take the seedling%s" if GameState.seedling.is_empty() else "Mouth full: hold {interact} to eat it%s") % wet
	return Loc.t("hold {interact} eat, %d to the seedling%s") % [mass - 1, wet]


# --------------------------------------------------------------------------------------
# Nowa doba: wzrost, odrost, obumieranie
# --------------------------------------------------------------------------------------

func _on_new_day() -> void:
	if dead:
		GameState.patches.erase(_key)
		queue_free()
		return
	if gone:
		return
	var E: EconomyTuning = Tuning.economy
	var moist := is_moist()
	if planted:
		if moist:
			dry_days = 0
			wet_streak += 1
			cap = E.patch_planted_cap_max + GameState.patch_cap_bonus() if wet_streak >= E.patch_cap_streak else E.patch_planted_cap
			# +1 kes na dobe; nadmiarowe grzadki (ponad limit) nie rosna, stare zapasy zostaja
			if mass < cap and GameState.bed_grows(_key):
				mass = mini(cap, mass + E.patch_growth_per_day)
				_squash = -1.0
				if sown:
					GameState.mark_deed(&"patch_regrown")
		else:
			wet_streak = 0
			dry_days += 1
			if dry_days >= E.planted_dry_nights_to_die + GameState.patch_dry_bonus():
				dead = true
				mass = 0
				EventBus.patch_died.emit(hash(_key), global_position)
		_store()
	elif mass < cap and GameState.patches.has(_key):
		var since := GameState.days - int(GameState.patches[_key].day)
		if since >= (E.wild_regrow_days - 1 if moist else E.wild_regrow_days):
			mass = cap
			_squash = -1.0
			_touch()
	_sync_shape()
	queue_redraw()


# --------------------------------------------------------------------------------------
# Rysunek
# --------------------------------------------------------------------------------------

## Licznik nad kepka: tyle kesow zostalo, a ostatni (zolty) to sadzonka.
class Bites extends Node2D:
	var of: AlgaePatch
	func _draw() -> void:
		if of._near <= 0.0 or of.is_collected:
			return
		var w := 6.0 * of.mass + 1.0
		var at := Vector2(-floorf(w * 0.5), -27.0)
		draw_rect(Rect2(at, Vector2(w, 7)), Color(0.05, 0.04, 0.05, 0.85 * of._near))
		for i in of.mass:
			var c := Color("ffd84a") if i == 0 else GREEN_LIGHT if of.tint == 0 else VIOLET_LIGHT
			draw_rect(Rect2(at + Vector2(1 + 6 * i, 1), Vector2(5, 5)), Color(c.darkened(0.45), of._near))
			draw_rect(Rect2(at + Vector2(2 + 6 * i, 1), Vector2(3, 4)), Color(c, of._near))


func _draw() -> void:
	if gone:
		return
	if dead or mass <= 0:
		for x: float in [-4.0, -1.0, 2.0, 4.0]:
			draw_rect(Rect2(x, -1.0 - fmod(absf(x), 2.0), 1, 1), Color(DRY, 0.7))
		return
	var dry := planted and dry_days > 0 and not _moist
	var base := DRY if dry else VIOLET if tint == 1 else GREEN
	var dark := DRY.darkened(0.3) if dry else VIOLET_DARK if tint == 1 else GREEN_DARK
	var light := DRY.lightened(0.2) if dry else VIOLET_LIGHT if tint == 1 else GREEN_LIGHT
	var tall := 1.0 - 0.35 * maxf(0.0, _squash) + 0.3 * maxf(0.0, -_squash)
	if is_seedling():
		var col := VIOLET_LIGHT if tint == 1 else SEED_OWN if planted else SEED_WILD
		var pulse := 0.5 + 0.5 * sin(_t * 3.0)
		draw_circle(Vector2(0, -4), 3.5 + pulse, Color(col, 0.18))
		for k in 3:
			var tip := Vector2(-2.0 + 2.0 * k + _lean * 2.0, (-4.0 - (1.0 if k == 1 else 0.0)) * tall)
			draw_line(Vector2(-1.0 + k, 0), tip, dark, 1.0)
		draw_rect(Rect2(Vector2(-1, -6 * tall), Vector2(2, 2)), col)
		draw_rect(Rect2(Vector2(-1, -6 * tall), Vector2(1, 1)), Color(1, 1, 1, 0.5 + 0.5 * pulse))
		return
	var shown := maxf(1.0, _shown if _shown >= 0.0 else float(mass))
	var n := clampf(3.0 + shown * 2.0, 5.0, 15.0)
	for k in ceili(n):
		var f := minf(float(k) / (n - 1.0), 1.0) - 0.5
		# ostatnia nitka chowa sie w podloze, zamiast zniknac
		var grown := clampf(n - float(k), 0.0, 1.0)
		var h := (4.0 + minf(shown, 6.0) * 1.1 - absf(f) * 5.0 + float((k * 7) % 3)) * tall * grown
		var sway := sin(_t * (1.6 + 0.2 * (k % 3)) + k) * (0.4 if dry else 1.0) + _lean * 3.0 + sin(_t * 46.0 + k) * _tug * _tug * Tuning.feel.patch_tug_px
		var root := Vector2(f * 9.0, 0.0)
		var mid := root + Vector2(f * 2.0 + sway * 0.4, -h * 0.55)
		var tip := root + Vector2(f * 4.0 + sway, -h)
		draw_line(root, mid, dark, 1.0)
		draw_line(mid, tip, base if k % 2 == 0 else light, 1.0)
		if k % 3 == 0:
			draw_rect(Rect2(tip.round() - Vector2(1, 1), Vector2(2, 2)), light)
	if _moist and planted:
		# krople na nitkach: widac, ze kepka ma wode
		for k in 3:
			var glint := pow(maxf(0.0, sin(_t * 2.0 + k * 2.1)), 6.0)
			draw_rect(Rect2(-4 + k * 4, -4 - (k % 2) * 3, 1, 1), Color(0.75, 0.93, 1.0, 0.45 + 0.55 * glint))
	elif dry:
		draw_rect(Rect2(-5, 0, 2, 1), Color("3a2322"))
		draw_rect(Rect2(3, 0, 2, 1), Color("3a2322"))
