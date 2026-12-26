class_name SaveGame
extends RefCounted
## Zapis gry (SPEC §14): trzy sloty, skompresowane, przez plik tymczasowy, z wersja i suma kontrolna.
## Przed kazdym nadpisaniem poprzedni dobry plik idzie do .bak. Pliku, ktorego nie da sie odczytac
## (uszkodzony albo z nowszej gry), zapis NIE nadpisuje: menu to mowi, a gracz sam decyduje.

const VERSION := 1
const SLOTS := 3
## Klucze, bez ktorych swiat nie umie sie wczytac.
const REQUIRED: Array[String] = ["seed", "game", "phase", "phase_timer", "great_drought", "pos",
	"hydration", "brush", "terrain", "water"]

enum Status { EMPTY, OK, BROKEN, NEWER }

## Testy podmieniaja te sciezki, zeby nie ruszac zapisu gracza.
static var dir := "user://"
static var slot := 1
static var path := "user://save_slot_1.dat"
static var legacy_path := "user://save_0.dat"


static func slot_path(n: int) -> String:
	return dir.path_join("save_slot_%d.dat" % n)


static func select_slot(n: int) -> void:
	slot = clampi(n, 1, SLOTS)
	path = slot_path(slot)


## Jedyny zapis sprzed slotow staje sie slotem 1 (takze uszkodzony: menu o nim powie).
static func migrate_legacy() -> bool:
	var target := slot_path(1)
	if not FileAccess.file_exists(legacy_path) or FileAccess.file_exists(target):
		return false
	return DirAccess.rename_absolute(legacy_path, target) == OK


static func status(p := "") -> Status:
	return _load(p if p != "" else path)[0]


static func exists() -> bool:
	return status() == Status.OK


## {} gdy zapisu nie ma albo nie da sie go odczytac (ktore z dwojga, mowi status()).
static func read(p := "") -> Dictionary:
	var r := _load(p if p != "" else path)
	if r[0] == Status.BROKEN:
		push_warning("SaveGame: zapis uszkodzony, nie wczytuje i nie nadpisuje")
	elif r[0] == Status.NEWER:
		push_warning("SaveGame: zapis z nowszej wersji gry, nie wczytuje i nie nadpisuje")
	return r[1]


static func has_backup() -> bool:
	return status(path + ".bak") == Status.OK


## Przywraca kopie sprzed ostatniego zapisu; nieczytelny plik zostaje obok jako .broken.
static func restore_backup() -> bool:
	if not has_backup():
		return false
	var s := status()
	if s == Status.BROKEN or s == Status.NEWER:
		DirAccess.rename_absolute(path, path + ".broken")
	return DirAccess.copy_absolute(path + ".bak", path) == OK


## "New moss": dobry zapis zostaje jako .bak, nieczytelny jako .broken.
static func delete() -> void:
	if not FileAccess.file_exists(path):
		return
	DirAccess.rename_absolute(path, path + (".bak" if status() == Status.OK else ".broken"))


## Skrot slotu do menu.
static func info(n: int) -> Dictionary:
	var r := _load(slot_path(n))
	var game: Dictionary = (r[1] as Dictionary).get("game", {})
	return {
		"status": r[0],
		"instar": int(game.get(&"instar", 1)),
		"days": int(game.get(&"days", 0)),
		"minutes": int(float(game.get(&"play_time", 0.0)) / 60.0),
	}


static func write(world: InfiniteMoss) -> bool:
	var data := snapshot(world)
	return not data.is_empty() and write_data(data)


## Caly stan swiata: do pliku albo dla kolegi, ktory dolacza przez siec.
static func snapshot(world: InfiniteMoss) -> Dictionary:
	var p := world.player as Player
	if p == null:
		return {}
	return {
		"seed": world.world_seed,
		"game": GameState.serialize(),
		"phase": int(WeatherManager.current_phase),
		"phase_timer": WeatherManager.phase_timer,
		"great_drought": WeatherManager.great_drought_active,
		"pos": p.global_position,
		"hydration": p.hydration,
		"brush": p.brush.serialize(),
		"terrain": world.serialize_terrain(),
		"water": WaterSim.serialize(),
	}


static func write_data(data: Dictionary) -> bool:
	var old := status()
	if old == Status.BROKEN or old == Status.NEWER:
		return false
	var bytes := var_to_bytes(data)
	var tmp := path + ".tmp"
	var f := FileAccess.open_compressed(tmp, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		push_warning("SaveGame: nie moge zapisac %s" % tmp)
		return false
	f.store_32(VERSION)
	f.store_32(hash(bytes))
	f.store_32(bytes.size())
	f.store_buffer(bytes)
	f.close()
	if old == Status.OK and DirAccess.copy_absolute(path, path + ".bak") != OK:
		push_warning("SaveGame: nie udala sie kopia .bak")
	# M14-E1: podmiana dopiero po pelnym zapisie
	return DirAccess.rename_absolute(tmp, path) == OK


## [Status, Dictionary]
static func _load(p: String) -> Array:
	if not FileAccess.file_exists(p):
		return [Status.EMPTY, {}]
	var f := FileAccess.open_compressed(p, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null or f.get_length() < 12:
		return [Status.BROKEN, {}]
	var version := f.get_32()
	if version > VERSION:
		return [Status.NEWER, {}]
	var sum := f.get_32()
	var size := f.get_32()
	if version < 1 or size > f.get_length() - 12:
		return [Status.BROKEN, {}]
	var bytes := f.get_buffer(size)
	if hash(bytes) != sum:
		return [Status.BROKEN, {}]
	var data: Variant = bytes_to_var(bytes)
	if not data is Dictionary:
		return [Status.BROKEN, {}]
	var d := _migrate(version, data)
	if not REQUIRED.all(func(k: String) -> bool: return d.has(k)):
		return [Status.BROKEN, {}]
	return [Status.OK, d]


## Starsze wersje formatu przepisywane krok po kroku. Na razie istnieje tylko 1; nowe pola
## GameState nie wymagaja wersji (brakujacy klucz = wartosc domyslna).
static func _migrate(_version: int, data: Dictionary) -> Dictionary:
	return data
