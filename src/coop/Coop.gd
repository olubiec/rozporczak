extends Node
## Gra we dwoje (prototyp, docs/COOP.md). Solo nic tu nie robi.
## LOCAL: dwoch graczy na jednym urzadzeniu, wspolny albo podzielony ekran.
## HOST / GUEST: siec lokalna. O swiecie decyduje gospodarz, kazdy sam porusza swoja postacia.
## Na kazdym ekranie "moj" gracz ma slot 0, a kolega slot 1.

signal changed

enum Mode { SOLO, LOCAL, HOST, GUEST }

const PLAYER_SCENE := "res://src/player/Player.tscn"

var mode := Mode.SOLO
var partner: Player = null
var lan: LanLink
## Swiat od gospodarza czekajacy na przeladowanie sceny.
var incoming := {}
## Jak goscinnie otworzyc swiat gospodarza (test podstawia swoje).
var open_world := func() -> void: get_tree().reload_current_scene()

var _world: InfiniteMoss = null
var _frozen := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	lan = LanLink.new()
	lan.name = "Lan"
	add_child(lan)
	Input.joy_connection_changed.connect(func(_id: int, _on: bool) -> void: _share_devices())


func is_lan() -> bool:
	return mode == Mode.HOST or mode == Mode.GUEST


## Czy ten komputer decyduje o swiecie (jedzenie, spizarnia, pogoda, noc).
func owns_world() -> bool:
	return mode != Mode.GUEST


func world() -> InfiniteMoss:
	return _world if is_instance_valid(_world) else null


func me() -> Player:
	return get_tree().get_first_node_in_group(&"player") as Player


## Wszyscy gracze, zawsze moj pierwszy.
func players() -> Array[Player]:
	var out: Array[Player] = []
	for n in get_tree().get_nodes_in_group(&"player"):
		var p := n as Player
		if p != null and not p.is_queued_for_deletion():
			out.append(p)
	return out


## Ten, kto wlasnie dziala (GameState.acting).
func acting_player() -> Player:
	return partner if GameState.acting == 1 and is_instance_valid(partner) else me()


# ---------------------------------------------------------------- dolaczanie

## Pad dla drugiego gracza: ostatni podlaczony. -1, gdy nie ma zadnego.
func partner_pad() -> int:
	var pads := Input.get_connected_joypads()
	return pads.back() if not pads.is_empty() else -1


func join_local() -> bool:
	if mode != Mode.SOLO or world() == null or partner_pad() < 0:
		return false
	_enter(Mode.LOCAL)
	return true


func _enter(m: Mode) -> void:
	mode = m
	_add_partner()
	_share_devices()
	changed.emit()


## Koniec gry we dwoje. Zawartosc brzucha drugiego gracza trafia do spizarni, ile sie zmiesci.
func leave() -> void:
	if mode == Mode.SOLO:
		return
	var was := mode
	mode = Mode.SOLO
	set_paused(false)
	lan.close()
	if was == Mode.GUEST:
		incoming = {}
		partner = null
		GameState.reset_run()
		WeatherManager.remote = false
		WeatherManager.great_drought_active = false
		WeatherManager.set_phase(WeatherManager.WeatherPhase.HUMID)
		InfiniteMoss.pending_seed = 0
		GameMenu.show_title = true
		changed.emit()
		open_world.call()
		return
	_drop_partner()
	changed.emit()


func _drop_partner() -> void:
	GameState.acting = 1
	GameState.deposit_belly()
	GameState.belly.clear()
	GameState.seedling.clear()
	GameState.acting = 0
	if is_instance_valid(partner):
		partner.controls.remote = true  # do konca klatki jeszcze istnieje
		partner.remove_from_group(&"player")
		partner.queue_free()
	partner = null
	var p := me()
	if p != null:
		p.controls = PlayerControls.new()
	for slot in 2:
		PlayerControls.forget(slot)
	if world() != null:
		world().on_players_changed()


func _add_partner() -> void:
	var w := world()
	var p := me()
	if w == null or p == null or is_instance_valid(partner):
		return
	partner = (load(PLAYER_SCENE) as PackedScene).instantiate() as Player
	partner.name = "Partner"
	partner.slot = 1
	if is_lan():
		partner.puppet = PuppetDriver.new(partner)
		partner.controls.remote = true
	partner.position = p.position
	# drugi celownik kamery nie moze przejac okna
	(partner.get_node("Camera2D") as Camera2D).enabled = false
	p.get_parent().add_child(partner)
	partner.spawn_position = p.spawn_position
	partner.visual_root.modulate = Tuning.coop.partner_tint
	w.on_players_changed()


## Klawiatura, mysz i pozostale pady dla pierwszego, ostatni pad dla drugiego.
func _share_devices() -> void:
	if mode != Mode.LOCAL or not is_instance_valid(partner):
		return
	var pads: Array[int] = []
	pads.assign(Input.get_connected_joypads())
	var theirs: Array[int] = []
	if not pads.is_empty():
		theirs.append(pads.pop_back())
	me().controls = PlayerControls.make(0, true, pads)
	partner.controls = PlayerControls.make(1, false, theirs)
	partner.brush.using_pad = true


## Swiat gotowy (tez po przeladowaniu sceny): kolega wraca do gry.
func on_world_ready(w: InfiniteMoss) -> void:
	_world = w
	partner = null
	if mode == Mode.SOLO:
		return
	_add_partner()
	_share_devices()
	if is_lan():
		lan.on_world_ready()


# ---------------------------------------------------------------- wspolny czas

## Okna zatrzymuja swiat. W sieci swiat nie moze stanac, wiec staje tylko moja postac.
func set_paused(on: bool) -> void:
	_frozen = on and is_lan()
	get_tree().paused = on and not is_lan()
	var p := me()
	if p != null:
		p.controls.frozen = _frozen


func is_paused() -> bool:
	return get_tree().paused or _frozen


## Noc mija wszystkim, wiec zasypiamy, gdy obaj chca spac. Goscia usypia gospodarz.
func all_want_sleep(who: Player) -> bool:
	if mode == Mode.SOLO or not is_instance_valid(partner):
		return true
	if mode == Mode.GUEST:
		return false
	var other := partner if who.slot == 0 else me()
	return other.wants_sleep or other.state_machine.get_state_name() == &"Timelapse"


# ---------------------------------------------------------------- gosc pyta gospodarza

## True: to dzialanie zalatwi gospodarz, tu nic nie robic. Norke (okno) gosc otwiera sam.
func asks(verb: StringName, target: Node2D) -> bool:
	if mode != Mode.GUEST:
		return false
	if target is ShelterSpot and (target as ShelterSpot).is_active():
		return false
	lan.ask(verb, target.global_position)
	return true


## Mysz w swiecie widoku tego gracza (przy podzielonym ekranie okno ma dwa kadry).
func mouse_world(p: Player) -> Vector2:
	var w := world()
	if w == null or w.view == null:
		return p.get_global_mouse_position()
	return w.view.to_world(p, p.get_viewport().get_mouse_position())
