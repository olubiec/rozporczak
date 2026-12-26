class_name LanLink
extends Node
## Siec lokalna dla dwoch graczy (ENet). Gospodarz wysyla swiat raz, potem same zmiany:
##  poza postaci (obie strony), pociagniecia pedzla (obie strony), stan gry, pogoda i woda (gospodarz).
## Gosc liczy wode i teren u siebie tym samym kodem, a gospodarz co chwile go poprawia.
## Dzialania goscia na przedmiotach (jedzenie, sadzenie, karmienie, linienie) to prosby: wykonuje je gospodarz.

signal found_changed
signal failed(reason: String)
signal joined

const VERSION := 1
const MAGIC := "rozporczak"
const VERBS: Array[StringName] = [&"interact", &"on_pierced"]
## Stan, ktory kazdy ma swoj: mgla mapy, znaczniki, podpowiedzi, zegar.
const OWN_STATE: Array[StringName] = [&"seen", &"walked", &"map_marks", &"tips", &"herbarium_new", &"play_time", &"belly", &"seedling"]
## Wydarzenia swiata, o ktorych gosc musi uslyszec w tej samej chwili.
const ECHO: Array[StringName] = [&"molted", &"tun_awakened", &"tun_condition_met", &"resident_slept", &"resident_woke",
	&"great_drought_started", &"great_drought_resolved", &"source_unclogged", &"patch_planted"]
## To, co gospodarz mowi w imieniu goscia (brzuch, odmowy).
const TOLD: Array[StringName] = [&"belly_full_bumped", &"belly_lost", &"food_eaten", &"action_refused", &"belly_deposited",
	&"interaction_prompt_changed"]

## Znalezione gry: ip -> {name, seen}
var found := {}

var _beacon: PacketPeerUDP = null
var _ears: PacketPeerUDP = null
var _beacon_t := 0.0
var _peer := 0                 # id kolegi, 0 = nikogo
var _loading := false          # gosc przeladowuje swiat; wiesci czekaja
var _later: Array[Callable] = []
var _clock := 0.0
var _due := {}
var _sent := {}                # klucz stanu -> skrot tego, co gosc juz ma
var _full_t := 0.0
var _check_chunk := 0
var _acts := 0                 # >0: wlasnie odtwarzam cudze pociagniecie, nie odsylac go
var rx_bytes := 0              # odebrane dane (pomiar)
var tx_bytes := 0


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(func() -> void: _hello.rpc_id(1, VERSION))
	multiplayer.connection_failed.connect(func() -> void: _fail("No answer from the host"))
	multiplayer.server_disconnected.connect(func() -> void: _fail("The host left"))
	for s in ECHO:
		EventBus.connect(s, _echo.bind(s))
	EventBus.partner_told.connect(func(what: StringName, args: Array) -> void:
		if live() and Coop.mode == Coop.Mode.HOST and TOLD.has(what):
			_told.rpc_id(_peer, what, args))
	EventBus.timelapse_requested.connect(func(_e: int) -> void:
		if live() and Coop.mode == Coop.Mode.HOST:
			_night.rpc_id(_peer, WeatherManager._timelapse_remaining))
	EventBus.night_resolved.connect(func(report: Dictionary) -> void:
		if live() and Coop.mode == Coop.Mode.HOST:
			_send_state(true)
			_send_weather()
			_night_over.rpc_id(_peer, report))


## Polaczenie dziala i obaj maja ten sam swiat.
func live() -> bool:
	return _peer != 0 and Coop.is_lan() and not _loading


func waiting() -> bool:
	return Coop.mode == Coop.Mode.HOST and _peer == 0


# ---------------------------------------------------------------- zakladanie i szukanie

func host() -> bool:
	if Coop.mode != Coop.Mode.SOLO or Coop.world() == null:
		return false
	var p := ENetMultiplayerPeer.new()
	if p.create_server(Tuning.coop.port, 1) != OK:
		failed.emit(Loc.t("Port %d is busy") % Tuning.coop.port)
		return false
	multiplayer.multiplayer_peer = p
	_beacon = PacketPeerUDP.new()
	_beacon.set_broadcast_enabled(true)
	Coop.mode = Coop.Mode.HOST
	Coop.changed.emit()
	return true


func look(on: bool) -> void:
	found.clear()
	if _ears != null:
		_ears.close()
		_ears = null
	if on:
		_ears = PacketPeerUDP.new()
		if _ears.bind(Tuning.coop.beacon_port) != OK:
			_ears = null


func join(ip: String) -> bool:
	if Coop.mode != Coop.Mode.SOLO:
		return false
	var p := ENetMultiplayerPeer.new()
	if p.create_client(ip, Tuning.coop.port) != OK:
		failed.emit(Loc.t("Cannot reach %s") % ip)
		return false
	multiplayer.multiplayer_peer = p
	return true


func close() -> void:
	look(false)
	if _beacon != null:
		_beacon.close()
		_beacon = null
	_peer = 0
	_loading = false
	_later.clear()
	_sent.clear()
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func _fail(reason: String) -> void:
	var was_guest := Coop.mode == Coop.Mode.GUEST
	close()
	failed.emit(reason)
	if was_guest:
		Coop.leave()


func _tick_beacon(delta: float) -> void:
	_beacon_t -= delta
	if _beacon != null and _beacon_t <= 0.0 and _peer == 0:
		_beacon_t = Tuning.coop.beacon_s
		var msg := ("%s %d %d" % [MAGIC, VERSION, Coop.world().world_seed if Coop.world() != null else 0]).to_utf8_buffer()
		for to: String in ["255.255.255.255", "127.0.0.1"]:
			_beacon.set_dest_address(to, Tuning.coop.beacon_port)
			_beacon.put_packet(msg)
	if _ears == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	var before := found.size()
	while _ears.get_available_packet_count() > 0:
		var parts := _ears.get_packet().get_string_from_utf8().split(" ")
		var ip := _ears.get_packet_ip()
		if parts.size() == 3 and parts[0] == MAGIC and int(parts[1]) == VERSION:
			found[ip] = {"seed": int(parts[2]), "seen": now}
	for ip: String in found.keys():
		if now - float(found[ip].seen) > Tuning.coop.beacon_forget_s:
			found.erase(ip)
	if found.size() != before:
		found_changed.emit()


# ---------------------------------------------------------------- wejscie do gry

func _on_peer_connected(_id: int) -> void:
	pass  # gosc przedstawia sie sam (_hello)


func _on_peer_disconnected(id: int) -> void:
	if Coop.mode != Coop.Mode.HOST or id != _peer:
		return
	_peer = 0
	_sent.clear()
	Coop._drop_partner()
	Coop.changed.emit()
	_say("Your friend left")


func _say(text: String) -> void:
	var hud := get_tree().get_first_node_in_group(&"hud")
	if hud != null:
		hud.toast(text, Color("9fe6ee"))


@rpc("any_peer", "call_remote", "reliable")
func _hello(version: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if Coop.mode != Coop.Mode.HOST or _peer != 0 or Coop.world() == null:
		return
	if version != VERSION:
		_refused.rpc_id(id, "Different game version")
		return
	_peer = id
	Coop._add_partner()
	var data := SaveGame.snapshot(Coop.world())
	data["partner_belly"] = GameState.bellies[0].duplicate()
	(data.game as Dictionary)[&"belly"] = []
	(data.game as Dictionary)[&"seedling"] = {}
	var raw := var_to_bytes(data)
	var packed := raw.compress(FileAccess.COMPRESSION_ZSTD)
	tx_bytes += packed.size()
	_world.rpc_id(id, packed, raw.size())
	Coop.changed.emit()
	_say("A friend joined your moss")


@rpc("authority", "call_remote", "reliable")
func _refused(reason: String) -> void:
	_fail(reason)


@rpc("authority", "call_remote", "reliable")
func _world(packed: PackedByteArray, size: int) -> void:
	var data: Variant = bytes_to_var(packed.decompress(size, FileAccess.COMPRESSION_ZSTD))
	if not data is Dictionary:
		_fail("Broken world data")
		return
	rx_bytes += packed.size()
	if Coop.world() != null:
		Coop.world().save_now()  # moj wlasny swiat czeka nietkniety w slocie
	_peer = 1
	_loading = true
	Coop.mode = Coop.Mode.GUEST
	Coop.incoming = data
	WeatherManager.remote = true
	GameState.reset_run()
	GameMenu.show_title = false
	look(false)
	get_tree().paused = false
	Coop.open_world.call()


func on_world_ready() -> void:
	if Coop.mode != Coop.Mode.GUEST or not _loading:
		return
	_loading = false
	var waiting_calls := _later.duplicate()
	_later.clear()
	for c in waiting_calls:
		c.call()
	joined.emit()
	Coop.changed.emit()


## Wiesc, ktora przyszla w trakcie wczytywania, poczeka. True = odlozona.
func _hold(c: Callable) -> bool:
	if _loading:
		_later.append(c)
	return _loading or Coop.world() == null or not Coop.is_lan()


# ---------------------------------------------------------------- rytm wysylania

func _every(what: StringName, hz: float) -> bool:
	if _clock < float(_due.get(what, 0.0)):
		return false
	_due[what] = _clock + 1.0 / hz
	return true


func _process(delta: float) -> void:
	_clock += delta
	_tick_beacon(delta)
	if not live() or not is_instance_valid(Coop.partner):
		return
	var T: CoopTuning = Tuning.coop
	if _every(&"pose", T.pose_hz):
		_pose.rpc_id(_peer, PuppetDriver.pose_of(Coop.me(), _clock))
	if Coop.mode != Coop.Mode.HOST:
		return
	if _every(&"state", T.state_hz):
		_send_state(false)
	if _every(&"weather", T.weather_hz):
		_send_weather()
	if _every(&"water", T.water_hz):
		_send_water()
	if _every(&"terrain", T.terrain_check_hz):
		_send_terrain_check()


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _pose(pose: Dictionary) -> void:
	if not _loading and Coop.is_lan() and is_instance_valid(Coop.partner) and Coop.partner.puppet != null:
		Coop.partner.puppet.take(pose)


# ---------------------------------------------------------------- pedzel

## Wolane przez InfiniteMoss po prawdziwym pociagnieciu.
func brushed(args: Array) -> void:
	if live() and _acts == 0:
		_brush.rpc_id(_peer, args)


@rpc("any_peer", "call_remote", "reliable")
func _brush(args: Array) -> void:
	if _hold(_brush.bind(args)) or args.size() != 7:
		return
	var at: Vector2 = args[0]
	var radius := float(args[1])
	# gospodarz nie wierzy na slowo: pedzel dziala tylko blisko postaci i ma zwykly rozmiar
	if Coop.mode == Coop.Mode.HOST and (not _near_partner(at) or radius > Tuning.feel.brush_radius * 2.0):
		return
	_acts += 1
	Coop.world().apply_brush(at, radius, args[2], args[3], args[4], {}, args[5], args[6])
	_acts -= 1
	Juice.burst(at, FeelDirector.CRUMBS[0], 3, 20.0)


func _near_partner(at: Vector2) -> bool:
	return is_instance_valid(Coop.partner) and at.distance_to(Coop.partner.global_position) <= Tuning.coop.reach_px


func _send_terrain_check() -> void:
	var w := Coop.world()
	var ids := w.chunks.keys()
	_check_chunk = (_check_chunk + 1) % ids.size()
	var ch: TerrainChunk = w.chunks[ids[_check_chunk]]
	if ch.is_done():
		_terrain_hash.rpc_id(_peer, ids[_check_chunk], ch.edits_hash())


@rpc("authority", "call_remote", "reliable")
func _terrain_hash(c: int, h: int) -> void:
	if _hold(_terrain_hash.bind(c, h)):
		return
	var ch: TerrainChunk = Coop.world().chunks.get(c)
	if ch != null and ch.is_done() and ch.edits_hash() != h:
		_want_chunk.rpc_id(1, c)


@rpc("any_peer", "call_remote", "reliable")
func _want_chunk(c: int) -> void:
	if Coop.mode == Coop.Mode.HOST and Coop.world() != null and Coop.world().chunks.has(c):
		_chunk.rpc_id(_peer, c, (Coop.world().chunks[c] as TerrainChunk).serialize_edits())


@rpc("authority", "call_remote", "reliable")
func _chunk(c: int, edits: Dictionary) -> void:
	if not _hold(_chunk.bind(c, edits)):
		Coop.world().replace_edits(c, edits)


# ---------------------------------------------------------------- stan gry

func _send_state(everything: bool) -> void:
	_full_t -= 1.0 / Tuning.coop.state_hz
	if _full_t <= 0.0:
		_full_t = Tuning.coop.full_state_s
		everything = true
	var all := GameState.serialize()
	for k in OWN_STATE:
		all.erase(k)
	all[&"_your_belly"] = GameState.bellies[1]
	all[&"_your_seedling"] = GameState.seedlings[1]
	all[&"_my_belly"] = GameState.bellies[0]
	all[&"_my_seedling"] = GameState.seedlings[0]
	all[&"_drops"] = _drops()
	var news := {}
	for k in all:
		var h := hash(all[k])
		if everything or _sent.get(k) != h:
			_sent[k] = h
			news[k] = all[k]
	if not news.is_empty():
		_state.rpc_id(_peer, news)


## Kesy z rozbitych cyst: nie maja miejsca w stanie gry, wiec leca osobno.
func _drops() -> Dictionary:
	var out := {}
	for n in get_tree().get_nodes_in_group(&"food"):
		var r := n as ResourceNode
		if r != null and r.one_shot and not r.is_collected:
			out[Vector2i(r.position.round())] = r.resource_type
	return out


@rpc("authority", "call_remote", "reliable")
func _state(news: Dictionary) -> void:
	if not _hold(_state.bind(news)):
		GuestSync.apply_state(Coop.world(), news)


func _send_weather() -> void:
	_weather.rpc_id(_peer, {
		"phase": int(WeatherManager.current_phase), "t": WeatherManager.phase_timer, "gd": WeatherManager.great_drought_active,
		"kind": WeatherManager.weather_kind, "days": GameState.days, "rain": WaterSim._rain_left, "rate": WaterSim._rain_rate})


@rpc("authority", "call_remote", "reliable")
func _weather(w: Dictionary) -> void:
	if not _hold(_weather.bind(w)):
		WeatherManager.follow(w)


func _send_water() -> void:
	var part := WaterSim.pack_around(Coop.partner.global_position.x)
	tx_bytes += (part.v as PackedByteArray).size()
	_water.rpc_id(_peer, part)


@rpc("authority", "call_remote", "unreliable_ordered", 2)
func _water(part: Dictionary) -> void:
	if not _loading and Coop.mode == Coop.Mode.GUEST and WaterSim.is_attached():
		rx_bytes += (part.v as PackedByteArray).size()
		WaterSim.unpack(part)


func _echo(a: Variant = null, b: Variant = null, c: Variant = null) -> void:
	if not live() or Coop.mode != Coop.Mode.HOST:
		return
	# ostatni argument to nazwa sygnalu (bind), przed nim jego wlasne argumenty
	var args := [a, b, c].filter(func(x: Variant) -> bool: return x != null)
	var what: StringName = args.pop_back()
	_send_state(false)
	_heard.rpc_id(_peer, what, args)


@rpc("authority", "call_remote", "reliable")
func _heard(what: StringName, args: Array) -> void:
	if _hold(_heard.bind(what, args)) or not ECHO.has(what):
		return
	if what == &"source_unclogged":
		Coop.world().open_source()
		return
	EventBus.callv(&"emit_signal", [what] + args)


@rpc("authority", "call_remote", "reliable")
func _told(what: StringName, args: Array) -> void:
	if not _hold(_told.bind(what, args)) and TOLD.has(what):
		EventBus.callv(&"emit_signal", [what] + args)


# ---------------------------------------------------------------- prosby goscia

func ask(verb: StringName, at: Vector2) -> void:
	if live():
		_request.rpc_id(1, verb, at)


func ask_own(what: StringName, arg: Variant = null) -> void:
	if live():
		_request_own.rpc_id(1, what, arg)


@rpc("any_peer", "call_remote", "reliable")
func _request(verb: StringName, at: Vector2) -> void:
	if Coop.mode != Coop.Mode.HOST or not VERBS.has(verb) or not _near_partner(at):
		return
	var target := GuestSync.find_target(Coop.world(), verb, at)
	if target == null:
		return
	# prosba bywa szybsza niz poza z wcisnietym przyciskiem: skubanie nie moze sie od tego urwac
	if verb == &"interact":
		Coop.partner.controls.held[&"interact"] = true
	GameState.acting = 1
	target.call(verb, Coop.partner)
	GameState.acting = 0


## Sadzenie, wyschniecie i linienie goscia.
@rpc("any_peer", "call_remote", "reliable")
func _request_own(what: StringName, arg: Variant) -> void:
	if Coop.mode != Coop.Mode.HOST or not is_instance_valid(Coop.partner):
		return
	GameState.acting = 1
	match what:
		&"plant":
			Coop.partner.try_plant()
		&"dried":
			GameState.drop_non_gut_items()
			GameState.dried_since_molt = true
		&"molt":
			if arg is StringName and GameState.can_molt(arg):
				GameState.molt(arg)
	GameState.acting = 0


# ---------------------------------------------------------------- efekty i noc

## Juice i Sfx mowia tu o tym, co zrobily w imieniu goscia.
func mirror(what: StringName, args: Array) -> void:
	if GameState.acting == 1 and live() and Coop.mode == Coop.Mode.HOST:
		_fx.rpc_id(_peer, what, args)


@rpc("authority", "call_remote", "unreliable")
func _fx(what: StringName, args: Array) -> void:
	if _loading or Coop.world() == null:
		return
	match what:
		&"float_text":
			Juice.float_text(args[0], args[1], args[2])
		&"burst":
			Juice.burst(args[0], args[1], args[2], args[3])
		&"orb":
			var me := Coop.me()
			Juice.fly_orb(args[0], me if args[1] == null else args[1], args[2])
		&"sfx":
			Sfx.play(args[0], Juice.tone)


func refill_partner() -> void:
	if live():
		_refill.rpc_id(_peer)


@rpc("authority", "call_remote", "reliable")
func _refill() -> void:
	if not _loading and Coop.me() != null:
		Coop.me().refill()


@rpc("authority", "call_remote", "reliable")
func _night(seconds: float) -> void:
	if _hold(_night.bind(seconds)):
		return
	WeatherManager.start_timelapse(0, seconds)
	Coop.me().state_machine.transition_to(&"Timelapse")


@rpc("authority", "call_remote", "reliable")
func _night_over(report: Dictionary) -> void:
	if _hold(_night_over.bind(report)):
		return
	WeatherManager.end_remote_night(report)
