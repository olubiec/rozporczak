class_name AudioTable
extends RefCounted
## Spis nazw z docs/AUDIO_SPEC.md i ladowanie plikow. Nazwa i katalog sa kontraktem: plik dorzucony
## do assets/audio/ jest brany bez zmian w kodzie. Liczby mieszania sa w Tuning.feel (grupa "Audio").

const ROOT := "res://assets/audio/"
const MAX_VARIANTS := 8

const SFX: Array[StringName] = [
	# ruch
	&"step_soft", &"step_moss", &"step_felt", &"step_quartz", &"step_path", &"climb", &"land_soft",
	&"land_hard", &"squeeze", &"curl_tun", &"wake",
	# woda
	&"splash_in", &"splash_out", &"swim", &"bubble", &"drip", &"water_breach", &"water_trickle_loop", &"slide_loop",
	# kopanie i lepienie
	&"dig_soft", &"dig_moss", &"dig_felt", &"quartz_bounce", &"pile", &"lump_spill", &"shell_refuse",
	# jedzenie, farma, zbieranie
	&"bite", &"bite_smack", &"pickup_pollen", &"pickup_diatom", &"pickup_spore", &"seedling_pick", &"plant",
	&"seedling_ready", &"patch_die", &"deposit", &"pantry_full", &"cyst_crack", &"barrier_break", &"pierce",
	&"sense_pulse",
	# postep, domownicy, dzien
	&"molt_crack", &"egg_tap", &"egg_hatch", &"young_chirp", &"resident_hello", &"resident_sleep", &"tun_awaken",
	&"source_unclog", &"drying_warn", &"wind", &"morning_dew", &"drought_start", &"drought_end",
	&"heartbeat_loop", &"dehydrate",
	# interfejs
	&"ui_move", &"ui_click", &"ui_back", &"ui_toggle_on", &"ui_toggle_off", &"ui_slider", &"menu_open",
	&"menu_close", &"map_open", &"map_close", &"marker_place", &"marker_remove", &"refuse", &"belly_full",
	&"belly_empty", &"year_result", &"herbarium_new",
]

## Warstwy dzienne i susza: grane razem, zsynchronizowane.
const STEMS: Array[StringName] = [&"mus_base", &"mus_home", &"mus_explore_a", &"mus_explore_b", &"mus_dusk", &"mus_drought"]
const TITLE: StringName = &"mus_title"
## Fraza -> priorytet: nowa przerywa grajaca tylko, gdy nie jest slabsza.
const STINGS := {
	&"sting_night": 1, &"sting_morning": 1, &"sting_hatch": 2, &"sting_molt": 3, &"sting_awaken": 3,
	&"sting_survived": 3, &"sting_source": 4,
}
const AMBIENCE: Array[StringName] = [&"amb_moss_day", &"amb_moss_night", &"amb_rain", &"amb_drought", &"amb_burrow"]


## Pliki dla nazwy: <name>.ogg albo warianty <name>_1..n.ogg. Pusta tablica, gdy nie ma zadnego.
static func load_streams(root: String, sub: String, name_: StringName) -> Array[AudioStream]:
	var out: Array[AudioStream] = []
	var base := "%s%s/%s" % [root, sub, name_]
	var one := _load(base + ".ogg")
	if one != null:
		out.append(one)
		return out
	for i in range(1, MAX_VARIANTS + 1):
		var v := _load("%s_%d.ogg" % [base, i])
		if v == null:
			break
		out.append(v)
	return out


## Zaimportowany zasob, a gdy go nie ma (swiezo dorzucony plik, test w user://), surowy OGG z dysku.
static func _load(path: String) -> AudioStream:
	if ResourceLoader.exists(path):
		return load(path) as AudioStream
	if FileAccess.file_exists(path):
		return AudioStreamOggVorbis.load_from_file(path)
	return null


static func looped(stream: AudioStream) -> AudioStream:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamWAV:
		var w := stream as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		# Bez loop_end petla ma zerowa dlugosc i nic nie slychac.
		if w.loop_end <= w.loop_begin:
			w.loop_end = int(w.get_length() * w.mix_rate)
	return stream
