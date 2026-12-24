class_name Herbarium
extends Node
## Zielnik (PLAN_MVP 5): karta za pierwsze znalezisko. Zero wplywu na balans. Stan: GameState.herbarium.
## Wezel w swiecie slucha sygnalow i raz na sekunde sprawdza kilka znanych miejsc.

## [id, nazwa, zdanie] w kolejnosci kart.
const CARDS := [
	[&"algae", "Green algae", "Soft threads. The belly's first friend."],
	[&"seedling", "Seedling", "The last bite can grow again."],
	[&"violet", "Violet algae", "A rain-borne colour. It tastes green."],
	[&"pollen", "Pollen", "Blown down from far above."],
	[&"gold_pollen", "Golden pollen", "Ripens only as the moss dries."],
	[&"diatom", "Diatom glass", "A tiny house of glass."],
	[&"spore", "Glow spore", "It remembers the light."],
	[&"rain", "Rain", "Every pool fills at once."],
	[&"dew", "Dew", "A little water, gently."],
	[&"wind", "Wind", "Puddles hurry to leave."],
	[&"surprise", "Morning gift", "The rain carries things."],
	[&"slide", "Water slide", "Running water gives a ride."],
	[&"last_drop", "Last drop", "So dry, the heart is loud."],
	[&"drought", "Great Drought", "The moss slept, and woke."],
	[&"cyst", "Silica cyst", "Locked in glass, waiting."],
	[&"chamber1", "Dry cup", "A quartz bowl with a peat lid."],
	[&"chamber2", "Felt chamber", "Woven shut against claws."],
	[&"chamber3", "Deep chamber", "Something dreams of green."],
	[&"source", "The Source", "Where the moss drinks."],
	[&"friend", "Woken friend", "A barrel that opened its eyes."],
	[&"molt", "Shed skin", "Too small for who you are now."],
	[&"hatch", "Hatchling", "Eight legs, all of them busy."],
]
## px od srodka miejsca, z ktorych je "znaleziono".
const SEE_RADIUS := 72.0

var _t := 0.0


static func index_of(id: StringName) -> int:
	for i in CARDS.size():
		if CARDS[i][0] == id:
			return i
	return -1


static func has(id: StringName) -> bool:
	return GameState.herbarium.has(id)


## True tylko za pierwszym razem. quiet: uzupelnienie starego zapisu, bez napisu.
static func discover(id: StringName, quiet: bool = false) -> bool:
	var i := index_of(id)
	if i < 0 or GameState.herbarium.has(id):
		return false
	GameState.herbarium[id] = GameState.days
	if quiet:
		return true
	var tree := Engine.get_main_loop() as SceneTree
	var p := tree.get_first_node_in_group(&"player") as Node2D
	if p != null:
		Sfx.play(&"herbarium_new")
		# na pasek komunikatow, nie nad postac: tam nie zaslania nic i czeka w kolejce
		tree.call_group(&"hud", &"toast", "Herbarium: %s" % CARDS[i][1], Color("cfe8a0"), 2.0)
	return true


func _ready() -> void:
	EventBus.food_eaten.connect(func(f: StringName, _n: int, _c: int) -> void: Herbarium.discover(f))
	EventBus.patch_seedling_ready.connect(func(_i: int, _p: Vector2) -> void: Herbarium.discover(&"seedling"))
	EventBus.weather_revealed.connect(func(_d: int, k: StringName) -> void: Herbarium.discover(k))
	EventBus.molted.connect(func(_t2: StringName, _l: int) -> void: Herbarium.discover(&"molt"))
	EventBus.tun_awakened.connect(func(_i: int) -> void: Herbarium.discover(&"friend"))
	EventBus.great_drought_resolved.connect(func(_r: Dictionary) -> void: Herbarium.discover(&"drought"))
	EventBus.rain_counted.connect(func(_r: int, hatched: int, _g: Dictionary) -> void:
		if hatched > 0:
			Herbarium.discover(&"hatch"))
	backfill.call_deferred()


## Stary zapis: to, co gracz na pewno juz widzial.
func backfill() -> void:
	if GameState.instar > 1:
		discover(&"molt", true)
	if GameState.season > 1:
		discover(&"drought", true)
	if GameState.colony > 0:
		discover(&"hatch", true)
	if GameState.awake_residents() > 0:
		discover(&"friend", true)
	if GameState.deed_count(&"cyst_cracked") > 0:
		discover(&"cyst", true)
	if GameState.deed_count(&"source_unclogged") > 0:
		discover(&"source", true)
	for f in GameState.pantry:
		discover(f, true)


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 1.0
	look()


## Miejsca i cysty w poblizu gracza.
func look() -> void:
	var p := get_tree().get_first_node_in_group(&"player") as Node2D
	if p == null:
		return
	var at := p.global_position
	var w := get_tree().get_first_node_in_group(&"terrain_world") as InfiniteMoss
	if w != null and w.gen != null:
		for c in w.gen.stamps.chambers:
			if at.distance_to(c.center) <= SEE_RADIUS:
				discover(StringName("chamber%d" % c.id))
		if at.distance_to(w.gen.stamps.source) <= SEE_RADIUS:
			discover(&"source")
	if not has(&"cyst"):
		for n in get_tree().get_nodes_in_group(&"falls"):
			if n is SilicaCyst and (n as Node2D).global_position.distance_to(at) <= SEE_RADIUS:
				discover(&"cyst")
