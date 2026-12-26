class_name NightPictures
extends Control
## Przejscie nocy (PLAN_MVP etap 4): przez czas snu lampka gasnie, pojawiaja sie trzy obrazki
## (noc, grzadka rosnie albo schnie, spizarnia) i ranek z ikona pogody.

const KIT := "res://assets/sprites/ui/kit/"
const LIGHT := "res://assets/sprites/vfx/radial_light.png"
const FRAME := Vector2(64, 50)
const INK := Color("F5E6B8")

## Co pokaza obrazki: [&"night", &"bed_grows"/&"bed_dries"/&"bare", &"meal"/&"hungry"/&"free"].
var pictures: Array[StringName] = []
var morning: StringName = &"rain"
var progress := 0.0
var duration := 1.0

var _veil: ColorRect
var _light: Texture2D
var _weather: Texture2D
var _slice: Texture2D


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_light = load(LIGHT)
	_slice = load(KIT + "weather_slice.png")
	visible = false
	set_process(false)


func start(seconds: float, veil: ColorRect) -> void:
	_veil = veil
	duration = maxf(0.05, seconds)
	progress = 0.0
	pictures = [&"night", _bed_fate(), _meal()]
	morning = &"drought" if GameState.rains + 1 >= GameState.great_drought_at \
			else WeatherManager.weather_for(GameState.days + 1)
	_weather = load(KIT + "weather_%s.png" % morning)
	visible = true
	set_process(true)
	queue_redraw()


func stop() -> void:
	visible = false
	set_process(false)


func _bed_fate() -> StringName:
	# suchosc wygrywa: gracz ma zobaczyc grzadke, ktora wymaga wody
	var wet := false
	for n in get_tree().get_nodes_in_group(&"patches"):
		var p := n as AlgaePatch
		if p.planted and not p.dead:
			if not p.is_moist():
				return &"bed_dries"
			wet = true
	return &"bed_grows" if wet else &"bare"


func _meal() -> StringName:
	if Tuning.economy.difficulty_night_cost[GameState.difficulty()] == 0:
		return &"free"
	var cost := GameState.night_cost()
	return &"meal" if GameState.pantry_total() >= cost else &"hungry"


func _process(delta: float) -> void:
	progress = minf(1.0, progress + delta / duration)
	if _veil != null:
		# noc ciemnieje, a o swicie ustepuje
		var W: Array[float] = Tuning.world.night_beats
		var a := 0.82 * smoothstep(0.0, W[0], progress) * (1.0 - 0.55 * smoothstep(W[3], 1.0, progress))
		_veil.color = Color(0.03, 0.04, 0.09, a).lerp(Color(0.25, 0.16, 0.08, a), smoothstep(W[3], 1.0, progress))
	queue_redraw()


func _draw() -> void:
	var beats: Array[float] = Tuning.world.night_beats
	# lampka norki przygasa
	var lamp := 1.0 - smoothstep(0.0, beats[1], progress)
	if lamp > 0.0:
		var r := 30.0 + 50.0 * lamp
		draw_texture_rect(_light, Rect2(Vector2(160, 126) - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1.0, 0.7, 0.35, 0.5 * lamp))
	for i in 3:
		if progress < beats[i]:
			continue
		var appear := clampf((progress - beats[i]) / 0.1, 0.0, 1.0)
		var at := Vector2(52 + i * 76, 56 + roundf((1.0 - appear) * 6.0))
		draw_rect(Rect2(at - Vector2.ONE, FRAME + Vector2(2, 2)), Color(0.55, 0.42, 0.28, appear))
		draw_rect(Rect2(at, FRAME), Color(0.07, 0.09, 0.16, appear))
		draw_set_transform(at)
		_picture(pictures[i], appear, clampf((progress - beats[i]) / (beats[3] - beats[i]) * 1.4, 0.0, 1.0))
		draw_set_transform(Vector2.ZERO)
	if progress >= beats[3] and _weather != null:
		var up := clampf((progress - beats[3]) / (1.0 - beats[3]) * 1.6, 0.0, 1.0)
		# pogoda dnia na tym samym plastrze drewna, ktory gracz zna z rogu ekranu
		var at := Vector2(160, 46 - roundf(20.0 * up))
		draw_texture(_slice, (at - _slice.get_size() * 0.5).round(), Color(1, 1, 1, up))
		draw_texture(_weather, (at - _weather.get_size() * 0.5).round(), Color(1, 1, 1, up))


## Ujecie z gry (to samo co w ksiedze mchu) i lewy brzeg kadru 64 px.
const SHOTS := {&"night": ["sleep", 60.0], &"bed_grows": ["bed", 38.0], &"bed_dries": ["bed", 38.0],
	&"bare": ["drought", 0.0], &"meal": ["home", 66.0], &"free": ["home", 66.0], &"hungry": ["home", 66.0]}
const GLOW := [Color("6ff0d8"), Color("ffc860"), Color("a8f07a")]

var _shots := {}


func _shot(id: String) -> Texture2D:
	if not _shots.has(id):
		_shots[id] = load("res://assets/sprites/ui/codex/%s.png" % id)
	return _shots[id]


## Obrazek w ukladzie ramki 64x50; k = postep tego, co sie na nim dzieje.
func _picture(kind: StringName, a: float, k: float) -> void:
	var tint := Color(0.85, 0.85, 0.95)
	match kind:
		&"night":
			tint = Color(0.5, 0.56, 0.85)
		&"bed_grows":
			tint = Color(0.6, 0.65, 0.85).lerp(Color(1.05, 1.1, 1.0), k)
		&"bed_dries":
			tint = Color(0.85, 0.85, 0.9).lerp(Color(0.85, 0.55, 0.32), k)
		&"hungry":
			tint = Color(0.6, 0.5, 0.55)
	var photo: Array = SHOTS[kind]
	draw_texture_rect_region(_shot(photo[0]), Rect2(Vector2.ZERO, FRAME), Rect2(photo[1], 0.0, FRAME.x, FRAME.y), Color(tint, a))
	match kind:
		&"night":
			# w mchu nieba nie widac: noc poznaje sie po zarodnikach, ktore zaczynaja swiecic
			for i in 6:
				var lit := clampf(k * 3.0 - i * 0.3, 0.0, 1.0) * (0.65 + 0.35 * sin(k * 9.0 + i * 2.1))
				var m := Vector2(6.0 + i * 10.0 + 3.0 * sin(k * 5.0 + i), 9.0 + fmod(i * 17.0, 26.0) - 6.0 * k).round()
				var col: Color = GLOW[i % GLOW.size()]
				draw_rect(Rect2(m - Vector2(1, 0), Vector2(3, 1)), Color(col, 0.35 * lit * a))
				draw_rect(Rect2(m - Vector2(0, 1), Vector2(1, 3)), Color(col, 0.35 * lit * a))
				draw_rect(Rect2(m, Vector2.ONE), Color(col.lightened(0.4), lit * a))
		&"bed_grows":
			# iskry wzrostu nad kepka
			for i in 4:
				var t := fmod(k * 2.0 + i * 0.27, 1.0)
				draw_rect(Rect2(roundf(43.0 + i * 3.0), roundf(27.0 - 16.0 * t), 1, 2), Color(0.8, 1.0, 0.6, a * (1.0 - t)))
		&"meal", &"free", &"hungry":
			if kind == &"hungry":
				var t := load(KIT + "no_empty.png") as Texture2D
				draw_circle(FRAME * 0.5, t.get_width() * 0.5 + 3.0, Color(0.07, 0.05, 0.05, 0.9 * a))
				draw_texture(t, (FRAME * 0.5 - t.get_size() * 0.5).round(), Color(1, 1, 1, a))
			else:
				# kesy znikaja przez noc (na Spokojnym zostaja)
				var orb := load(KIT + "food_orb.png") as Texture2D
				var w := orb.get_width() + 1.0
				var left := 4 - (int(k * 2.9) if kind == &"meal" else 0)
				for i in left:
					draw_texture(orb, Vector2(roundf(32.0 - w * 2.0 + i * w), 5), Color(0.66, 0.88, 0.42, a))
