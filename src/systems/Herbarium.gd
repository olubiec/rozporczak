class_name Herbarium
extends Node
## Ksiega mchu (dawny zielnik): karta za pierwsze spotkanie z pokarmem, stworzeniem, miejscem, zjawiskiem
## albo umiejetnoscia. Zero wplywu na balans, za to karta tlumaczy, jak dana rzecz dziala.
## Stan: GameState.herbarium. Zdjecia: assets/sprites/ui/codex/<id>.png, zrobione w samej grze
## (tools/dev/codex_photos.gd). Wezel w swiecie slucha sygnalow i raz na sekunde sprawdza znane miejsca.

const GROUPS := {&"food": "FOOD", &"life": "LIFE", &"places": "PLACES", &"sky": "WATER & SKY", &"skill": "YOUR DAYS"}

## [id, nazwa, zdanie, dzial, opis] w kolejnosci kart. Opis do ok. 200 znakow, dzial do 8 kart (tyle miesci sie w ksiedze).
const CARDS := [
	[&"algae", "Green algae", "Soft threads. The belly's first friend.", &"food",
		"Grows in tufts close to water. Every molt asks for it, so it is never wasted. A wild tuft eaten to the end never comes back. Leave the last bite."],
	[&"seedling", "Seedling", "The last bite can grow again.", &"food",
		"When one bite is left on a tuft, you can take it: that is a seedling. Plant it on wet peat near water. Each night it grows a little. Kept dry for days it dies."],
	[&"violet", "Violet algae", "A rain-borne colour. It tastes green.", &"food",
		"A rare tint of the common algae, carried in by morning rain. Plant its seedling and your whole bed turns violet. It feeds just like the green one."],
	[&"pollen", "Pollen", "Blown down from far above.", &"food",
		"Yellow balls that stick to the highest moss. Good for a thick cuticle, which keeps your water in. Climb for it in the morning, while the air is wet."],
	[&"gold_pollen", "Golden pollen", "Ripens only as the moss dries.", &"food",
		"At dusk the pollen high above turns gold and counts double. But dusk also dries you faster, and home is far below. That is the whole gamble."],
	[&"diatom", "Diatom glass", "A tiny house of glass.", &"food",
		"Shells of glass left by algae long gone. They harden your stylets, the needles in your mouth. Glass alone is not enough to molt: algae always comes first."],
	[&"spore", "Glow spore", "It remembers the light.", &"food",
		"Glows in the dark parts of the moss, where little else grows. Feeds the light under your skin. Needed only for later molts, so it can wait."],
	[&"you", "Water bear", "Eight legs. No hurry at all.", &"life",
		"You. Half a millimetre of patience. Claws hold on to any wall or ceiling, and you can stretch from one wall to the next. Dry air is the one thing you must respect."],
	[&"molt", "Shed skin", "Too small for who you are now.", &"life",
		"A water bear grows by leaving its old skin. Each molt needs food in the pantry and one deed. Open the burrow to see both. Later skins hold eggs."],
	[&"hatch", "Hatchling", "Eight legs, all of them busy.", &"life",
		"Eggs are laid only in the skins of later molts. They hatch at home after a night. Young ones eat from the pantry, then grow up and gather from your beds."],
	[&"friend", "Woken friend", "A barrel that opened its eyes.", &"life",
		"Other water bears slept through a drought so long that they forgot to wake. Give one what it lacks and it moves in with you, bringing something it knows."],
	[&"tun1", "Droplet", "Slept in a cup nobody filled.", &"life",
		"Lay curled in the dry quartz cup. A little water was all it wanted. Droplet teaches your claws to dig felt, which opens the deeper chambers."],
	[&"tun2", "Mosswife", "Hungry even in her dreams.", &"life",
		"Slept behind felt walls and woke only for a proper meal. With her at home, the peat you pile up holds water, so you can build pools."],
	[&"tun3", "Glimmer", "It dreamed of green.", &"life",
		"The deepest sleeper. Living algae beside it brought it back. Glimmer knows the ways between burrows: pick one on the map and you are there."],
	[&"home", "Home burrow", "It smells like you.", &"places",
		"Food you carry in goes to the pantry. The walls keep you moist. Here you molt, and here your young live. Come back before the drought."],
	[&"shelter", "Strange burrow", "Dry walls, no smell yet.", &"places",
		"Any burrow will hide you for a night. To make it your home, sleep there a few nights in a row, then move in. The move costs food, and the old home is left behind."],
	[&"cyst", "Silica cyst", "Locked in glass, waiting.", &"places",
		"A glass ball with food shut inside. Bare needles slide off. Once you own Silica Stylets, stab it until it cracks. One cracked cyst is a deed for a later molt."],
	[&"chamber1", "Quartz cup", "A stone bowl with a peat lid.", &"places",
		"A rounded cup of quartz with somebody curled up inside. The walls cannot be dug, but the lid on top is soft peat. Dig in from above and let water follow you."],
	[&"chamber2", "Felt chamber", "Woven shut against claws.", &"places",
		"Its walls are felted roots, too tough for untaught claws. The sleeper in the quartz cup knows how to dig them. Inside waits a very hungry guest."],
	[&"chamber3", "Deep chamber", "Something dreams of green.", &"places",
		"The lowest of the felt rooms. Whoever sleeps here is not thirsty or hungry. It wants something green growing next to it, and water to keep it so."],
	[&"source", "The Source", "Where the moss drinks.", &"places",
		"An old quartz pipe above the deep chamber, clogged with felt. Free it and water runs down through the moss every day, even when no rain falls."],
	[&"edge", "Edge of the moss", "The world is one cushion.", &"places",
		"The moss ends here, at a wall of quartz. Your world is one cushion of moss on a stone. It is wide enough for a life, and it has a bottom, too."],
	[&"spring", "Dew stone", "A stone that never stops crying.", &"sky",
		"A crack in quartz where water seeps out drop by drop. It keeps a pool alive on dry days, which makes it the best place for a bed of algae."],
	[&"rain", "Rain", "Every pool fills at once.", &"sky",
		"The good mornings. Rain fills every pool open to the sky and wets you as you walk. Under a leaf it stays dry. Dig a gutter and the rain goes where you want."],
	[&"dew", "Dew", "A little water, gently.", &"sky",
		"No rain, only drops on the leaves. Pools rise a finger high. Beds far from water may go thirsty today."],
	[&"wind", "Wind", "Puddles hurry to leave.", &"sky",
		"Wind drinks the puddles. Expect less water by dusk. Do not fall asleep in the open: the wind may carry you off and you lose what you ate."],
	[&"slide", "Water slide", "Running water gives a ride.", &"sky",
		"Step along with water running down a slope and it carries you. Stand still and your claws hold. You can dig your own slide."],
	[&"surprise", "Morning gift", "The rain carries things.", &"sky",
		"Some rainy mornings leave something near your home. Look around before you set off. It will not wait for the next day."],
	[&"drought", "Great Drought", "The moss slept, and woke.", &"sky",
		"After a run of days no rain comes at all. Pools vanish, beds wither, everyone eats from the pantry. Fill it early. Those who sleep it through start a new year."],
	[&"sleep", "Sleep", "Curl up. Let the dark pass.", &"skill",
		"From dusk on, stand in a burrow and hold the curl button until you close up. You sleep till morning. The night costs a bite from the pantry."],
	[&"curl", "The barrel", "Nothing gets in. Nothing gets out.", &"skill",
		"Hold curl to become a barrel. You stop losing water, even in drought, but you cannot do anything else. Outside a burrow the night will not pass."],
	[&"dig", "Digging", "The moss gives way.", &"skill",
		"Moss, peat and thicket can be dug and piled up again. Quartz never can. What you dig rides on your back until you set it down. Water follows every hole."],
	[&"bed", "Garden bed", "Your own green corner.", &"skill",
		"A planted seedling beside water. Bite it down to the last bite and let it regrow: the first regrown bed opens the way to your first molt."],
	[&"last_drop", "Last drop", "So dry, the heart is loud.", &"skill",
		"When the water in you is nearly gone, the world narrows. Any pool saves you, and so does home. Run out and you wake in the burrow with an emptier belly."],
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


## Karta znaleziona, ale jeszcze nie otwarta w ksiedze.
static func is_new(id: StringName) -> bool:
	return GameState.herbarium_new.has(id)


static func mark_read(id: StringName) -> void:
	GameState.herbarium_new.erase(id)


## True tylko za pierwszym razem. quiet: uzupelnienie starego zapisu, bez napisu.
static func discover(id: StringName, quiet: bool = false) -> bool:
	var i := index_of(id)
	if i < 0 or GameState.herbarium.has(id):
		return false
	GameState.herbarium[id] = GameState.days
	if quiet:
		return true
	GameState.herbarium_new[id] = true
	var tree := Engine.get_main_loop() as SceneTree
	var p := tree.get_first_node_in_group(&"player") as Node2D
	if p != null:
		Sfx.play(&"herbarium_new")
		# na pasek komunikatow, nie nad postac: tam nie zaslania nic i czeka w kolejce
		# dopiero przy pierwszym zjedzonym kesie: na starcie wazniejsza jest podpowiedz, jak jesc
		if CARDS[i][3] == &"food":
			tree.call_group(&"hud", &"tip", &"book", "New page in the Moss Book (pause menu)")
		tree.call_group(&"hud", &"toast", Loc.t("Moss Book: %s") % Loc.t(CARDS[i][1]), Color("cfe8a0"), 2.0)
	return true


func _ready() -> void:
	EventBus.food_eaten.connect(func(f: StringName, _n: int, _c: int) -> void: Herbarium.discover(f))
	EventBus.patch_seedling_ready.connect(func(_i: int, _p: Vector2) -> void: Herbarium.discover(&"seedling"))
	EventBus.weather_revealed.connect(func(_d: int, k: StringName) -> void: Herbarium.discover(k))
	EventBus.molted.connect(func(_t2: StringName, _l: int) -> void: Herbarium.discover(&"molt"))
	EventBus.tun_awakened.connect(func(i: int) -> void:
		Herbarium.discover(&"friend")
		Herbarium.discover(StringName("tun%d" % i)))
	EventBus.patch_planted.connect(func(_i: int, _p: Vector2) -> void: Herbarium.discover(&"bed"))
	EventBus.brush_dug.connect(func(_p: Vector2, _m: int, _k: float) -> void: Herbarium.discover(&"dig"))
	EventBus.night_resolved.connect(func(_r: Dictionary) -> void: Herbarium.discover(&"sleep"))
	EventBus.player_state_changed.connect(func(st: StringName) -> void:
		if st == &"Tun":
			Herbarium.discover(&"curl"))
	EventBus.great_drought_resolved.connect(func(_r: Dictionary) -> void: Herbarium.discover(&"drought"))
	EventBus.rain_counted.connect(func(_r: int, hatched: int, _g: Dictionary) -> void:
		if hatched > 0:
			Herbarium.discover(&"hatch"))
	backfill.call_deferred()


## Stary zapis: to, co gracz na pewno juz widzial.
func backfill() -> void:
	discover(&"you", true)
	discover(&"home", true)
	if GameState.days > 0:
		discover(&"sleep", true)
	for i: int in Tun.ORDER:
		if bool((GameState.tuns.get(i, {}) as Dictionary).get("awake", false)):
			discover(StringName("tun%d" % i), true)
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
	if minf(at.x - WorldGen.X_MIN, WorldGen.X_MAX - at.x) <= SEE_RADIUS * 2.0:
		discover(&"edge")
	for sh in get_tree().get_nodes_in_group(&"shelters"):
		if not (sh as ShelterSpot).is_active() and (sh as Node2D).global_position.distance_to(at) <= SEE_RADIUS * 0.6:
			discover(&"shelter")
	if not has(&"spring") and WaterSim.spring_near(at, SEE_RADIUS * 0.6):
		discover(&"spring")
	if not has(&"cyst"):
		for n in get_tree().get_nodes_in_group(&"falls"):
			if n is SilicaCyst and (n as Node2D).global_position.distance_to(at) <= SEE_RADIUS:
				discover(&"cyst")
