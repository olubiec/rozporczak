class_name SaveGame
extends RefCounted
## Zapis gry (SPEC §14): jeden slot, skompresowany, przez plik tymczasowy, z wersja i suma kontrolna.

const VERSION := 1

## Testy podmieniaja sciezke, zeby nie ruszac zapisu gracza.
static var path := "user://save_0.dat"


static func exists() -> bool:
	return not read().is_empty()


static func delete() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


static func write(world: InfiniteMoss) -> bool:
	var p := world.player as Player
	if p == null:
		return false
	var data := {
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
	# M14-E1: podmiana dopiero po pelnym zapisie
	return DirAccess.rename_absolute(tmp, path) == OK


## {} gdy zapisu nie ma albo jest uszkodzony lub z innej wersji (wtedy gra startuje od nowa i to mowi).
static func read() -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null or f.get_32() != VERSION:
		push_warning("SaveGame: zapis uszkodzony albo z innej wersji gry, pomijam")
		return {}
	var sum := f.get_32()
	var bytes := f.get_buffer(f.get_32())
	if hash(bytes) != sum:
		push_warning("SaveGame: zla suma kontrolna, pomijam zapis")
		return {}
	var data: Variant = bytes_to_var(bytes)
	return data if data is Dictionary else {}
