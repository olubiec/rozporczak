class_name PathTrace
extends Node2D
## Slad ubitej sciezki (M1-E9): kilka wydeptanych, jasniejszych pikseli na linii gruntu, po ktorej
## niesporczak chodzi szybciej. Przerysowuje sie tylko wtedy, gdy zmieni sie sciezka albo teren pod nia.

const WORN := Color(0.93, 0.8, 0.55, 0.8)
const EDGE := Color(0.62, 0.45, 0.33, 0.7)
const LOOK_DOWN := 3  # probek w dol od miejsca wizyty do gruntu

const REDRAW_S := 0.3    # kopanie zmienia teren co chwile, slad nadrabia rzadziej

var chunk: TerrainChunk
var _wait := 0.0


func _ready() -> void:
	set_process(false)


func touch() -> void:
	if not is_processing():
		_wait = REDRAW_S
		set_process(true)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		set_process(false)
		queue_redraw()


func _draw() -> void:
	for id: int in chunk.tamped:
		if int(chunk.tamped[id]) != TerrainChunk.TAMPED_BIT:
			continue
		var i := id / (TerrainChunk.NY + 1)
		var j := id % (TerrainChunk.NY + 1)
		if not chunk.has_ground_below(i, j, LOOK_DOWN - 1):
			continue
		var x := float(i) * TerrainChunk.CELL
		for k in 8:
			var px := x - 4.0 + k
			var y := _ground(px, float(j) * TerrainChunk.CELL)
			if y < 0.0:
				continue
			# ubita ziemia: jasny pas z przerwami co kilka krokow, pod nim cieplejszy cien
			if (int(px) + i) % 5 != 0:
				draw_rect(Rect2(px, y, 1, 1), WORN)
			draw_rect(Rect2(px, y + 1.0, 1, 1), EDGE)


func _ground(x: float, from_y: float) -> float:
	for d in int(LOOK_DOWN * TerrainChunk.CELL):
		if chunk.density_bilinear(Vector2(x, from_y + d)) > 0.0:
			return roundf(from_y + d) if d > 0 else -1.0
	return -1.0
