class_name NightPictures
extends Control
## Przejscie nocy (PLAN_MVP etap 4): przez czas snu lampka gasnie, pojawiaja sie trzy obrazki
## (noc, grzadka rosnie albo schnie, spizarnia) i ranek z ikona pogody.

const KIT := "res://assets/sprites/ui/kit/"
const LIGHT := "res://assets/sprites/vfx/radial_light.png"
const FRAME := Vector2(64, 52)
const INK := Color("F5E6B8")

## Co pokaza obrazki: [&"moon", &"bed_grows"/&"bed_dries"/&"bare", &"meal"/&"hungry"/&"free"].
var pictures: Array[StringName] = []
var morning: StringName = &"rain"
var progress := 0.0
var duration := 1.0

var _veil: ColorRect
var _light: Texture2D
var _weather: Texture2D


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_light = load(LIGHT)
	visible = false
	set_process(false)


func start(seconds: float, veil: ColorRect) -> void:
	_veil = veil
	duration = maxf(0.05, seconds)
	progress = 0.0
	pictures = [&"moon", _bed_fate(), _meal()]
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
	var cost := GameState.eased(Tuning.economy.night_cost_player)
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
		var sun := Vector2(160, 46 - roundf(18.0 * up))
		draw_circle(sun, 11.0, Color(1.0, 0.75, 0.35, up * 0.6))
		draw_texture(_weather, (sun - _weather.get_size() * 0.5).round(), Color(1, 1, 1, up))


## Obrazek w ukladzie ramki 64x52; k = postep tego, co sie na nim dzieje.
func _picture(kind: StringName, a: float, k: float) -> void:
	var ground := Color(0.24, 0.2, 0.14, a)
	draw_rect(Rect2(0, 42, FRAME.x, 10), ground)
	match kind:
		&"moon":
			var m := Vector2(14.0 + 34.0 * k, 16.0 - 7.0 * sin(k * PI))
			draw_circle(m, 6.0, Color(INK, a))
			draw_circle(m + Vector2(3, -2), 5.0, Color(0.07, 0.09, 0.16, a))
			for s: Vector2 in [Vector2(8, 8), Vector2(52, 24), Vector2(34, 6), Vector2(24, 28)]:
				draw_rect(Rect2(s, Vector2.ONE), Color(INK, a * (0.4 + 0.6 * absf(sin(progress * 14.0 + s.x)))))
			# zwinieta beczulka w norce
			draw_circle(Vector2(32, 39), 5.0, Color(0.62, 0.45, 0.3, a))
		&"bed_grows", &"bed_dries":
			var grows := kind == &"bed_grows"
			var green := Color("7EA84E") if grows else Color("7EA84E").lerp(Color("8c7a4a"), k)
			for i in 9:
				var x := 12.0 + i * 5.0
				var h := 8.0 + float((i * 7) % 5)
				h += 14.0 * k if grows else -5.0 * k
				var lean := 0.0 if grows else 5.0 * k
				draw_line(Vector2(x, 42), Vector2(x + lean, 42 - h), Color(green, a), 1.0)
				if grows and k > 0.6 and i % 2 == 0:
					draw_rect(Rect2(x - 1, 41 - h, 2, 2), Color(0.85, 0.95, 0.55, a))
			if grows:
				for i in 3:
					draw_rect(Rect2(16 + i * 14, 36 - (i % 2) * 4, 1, 2), Color(0.7, 0.9, 1.0, a))
			else:
				for i in 3:
					draw_line(Vector2(12 + i * 18, 43), Vector2(17 + i * 18, 49), Color(0.05, 0.03, 0.02, a * k), 1.0)
		&"bare":
			for i in 5:
				draw_rect(Rect2(10 + i * 11, 40 - (i % 2), 2, 2), Color(0.45, 0.55, 0.3, a))
		&"meal", &"free", &"hungry":
			draw_arc(Vector2(32, 34), 13.0, 0.0, PI, 14, Color(0.62, 0.45, 0.3, a), 2.0)
			if kind == &"hungry":
				draw_line(Vector2(24, 18), Vector2(40, 28), Color(1.0, 0.42, 0.3, a), 2.0)
				draw_line(Vector2(40, 18), Vector2(24, 28), Color(1.0, 0.42, 0.3, a), 2.0)
			else:
				# kesy znikaja przez noc (na Spokojnym zostaja)
				var left := 4 - (int(k * 2.9) if kind == &"meal" else 0)
				for i in left:
					draw_circle(Vector2(23 + i * 6, 35 - (i % 2) * 3), 2.5, Color(0.55, 0.72, 0.35, a))
