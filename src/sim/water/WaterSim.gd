extends Node
## Woda komorkowa (SPEC §4–5). Autoload `WaterSim`: jedyny sposob dotykania wody przez systemy.
##
## Siatka 8 px zgodna z terenem, objetosc komorki 0–1 (lekka kompresja do ~1,02 daje naczynia polaczone).
## Krok 20 Hz liczony tylko w aktywnych chunkach (gracz ±1); reszta jest zamrozona (M4-E2).
##
## API dla systemow (TASKS, kontrakt pkt 3):
##   add_rain(volume)            objetosc na kazda kolumne z otwartym niebem
##   add_source(cell, rate)      zrodlo: objetosc na minute, tylko gdy wylot nie jest pelny (M4-E8)
##   volume_in_rect(rect)        suma objetosci komorek, ktorych srodek lezy w rect
##   is_moist(world_pos)         wilgoc biezaca (M5-E3: stan w ciagu dnia)
##   was_moist_today(world_pos)  wilgoc do odrostu przy przeskoku nocy (M5-E2), potem end_day()
##   settle(max_ms)              dojscie do rownowagi calego swiata (sen)
##   serialize() / deserialize()
##   evaporation_mult            0 = brak parowania; DayCycle ustawia 1 w Wysychaniu (wiatr: × wind_evap_mult)

const AIR := -1
const MAX_COMPRESS := 0.02
const DAMP_FLOW := 0.01
const CHUNK_COLS := 32

var cols := 0
var rows := 0
var origin := Vector2.ZERO
var cell := 8.0
## false w testach: kroki wolane recznie przez step().
var auto_tick := true
var paused := false
var evaporation_mult := 0.0

## Bilans (M4-E1): suma + seeped + evaporated - added = stala.
var seeped_total := 0.0
var evaporated_total := 0.0
var added_total := 0.0
## Rosnie przy kazdej zmianie stanu; renderer odswieza teksture.
var version := 0
## Kolumny, w ktorych zmienil sie teren (skala, gestosc): renderer odswieza je osobno od wody.
var ground_from := 0
var ground_to := 0
var last_step_usec := 0
var last_max_flow := 0.0

var _v := PackedFloat32Array()
var _nv := PackedFloat32Array()     # bufor roboczy kroku (bez alokacji co tyk)
var _solid := PackedInt32Array()     # AIR albo material
var _dens := PackedFloat32Array()    # gestosc terenu w lewym gornym rogu komorki (renderer: woda przy zboczu)
var _wet := PackedByteArray()        # dni wilgoci pozostale (M5-E2)
var _sampled := PackedByteArray()    # per kolumna (0 = niepobrudzone)
var _row_active := PackedByteArray() # bufor aktywnych wierszy kroku (bez alokacji co tyk)
var _row_lo := PackedInt32Array()    # zakres kolumn z woda (z zapasem 1 komorki) w tym kroku; pusty = suchy wiersz
var _row_hi := PackedInt32Array()
var _flow_lo := PackedInt32Array()   # zakres poprzedniego kroku: tam _fx/_fy/_sx moga byc niezerowe
var _flow_hi := PackedInt32Array()
var _flow_lo2 := PackedInt32Array()
var _flow_hi2 := PackedInt32Array()
var _all_sampled := false
var _seen := PackedInt32Array()      # numer przejscia wyrownywania, w ktorym komorka byla juz brana
var _pass_id := 0
## Dwa obszary (gracz i drugi gracz): ile krokow do wyrownania i rozlozone na kroki poprawki [komorki, zmiany].
var _area := 0
var _level_in: Array[int] = [0, 0]
var _eases: Array[Array] = [[], []]
## To, co widac: objetosci usrednione z poprzednim krokiem, zeby woda oddawana tam i z powrotem nie migala.
var _show := PackedFloat32Array()
var _snap_show := PackedFloat32Array()
var _show_stale := true
var _cell_fn: Callable               # func(i, j) -> int (AIR / material)
var _terrain: Node = null
var _active_from := 0
var _active_to := 0
## Obszar drugiego gracza, gdy jest daleko (pusty = nie ma). Liczy sie w innej klatce niz pierwszy.
var _second := Vector2i.ZERO
var _acc := 0.0
var _since_step := 0.0        # s od pokazania ostatniego kroku
## Krok liczy sie w watku roboczym. Do _join() pisze tylko watek, a czytajacy dostaja migawke sprzed kroku.
## Kazda funkcja, ktora zmienia siatke, zaczyna sie od _join().
var _task := -1
var _task_ranges: Array[Vector2i] = []
## Kopanie i lepienie w trakcie kroku: siatka wody dowie sie o nich zaraz po nim (kilka ms pozniej).
var _late_ground: Array[Rect2] = []
var _snap_v := PackedFloat32Array()
var _snap_fx := PackedFloat32Array()
var _snap_fy := PackedFloat32Array()
var _snap_sx := PackedFloat32Array()
var _snap_wet := PackedByteArray()
## Zegar doby do rozliczenia zamrozonej wody: sekundy i sekundy parowania (x mnoznik),
## calej kepki i te, ktore kazda kolumna spedzila w obszarze aktywnym.
var _day_s := 0.0
var _day_dry_s := 0.0
var _col_s := PackedFloat32Array()
var _col_dry_s := PackedFloat32Array()
var _sources: Array[Dictionary] = []
var _rain_left := 0.0
var _rain_rate := 0.0
var _seeded := {}                    # klucze wody startowej juz wlanej (seed_water)
var _springs := {}                   # klucz -> {id, rate, head}: kamienie rosy (add_spring)
var _fx := PackedFloat32Array()      # przeplyw ostatniego kroku w prawo (objetosc/krok) -> prad
var _fy := PackedFloat32Array()      # przeplyw ostatniego kroku w dol
## Przeplyw w prawo przeniesiony wyrownaniem lustra (krok 6): w plaskiej rynnie to on jest strumieniem.
## Osobno od _fx, zeby nie zmieniac zachowania wody; czyta go tylko stream_at().
var _sx := PackedFloat32Array()


# --------------------------------------------------------------------------------------
# Podlaczenie
# --------------------------------------------------------------------------------------

## Swiat gry: siatka nad cala kepka, teren probkowany leniwie (chunk po chunku).
func attach_terrain(terrain: Node, x_min: float, x_max: float, height_cells: int) -> void:
	_terrain = terrain
	_setup(int(roundf((x_max - x_min) / cell)), height_cells, Vector2(x_min, 0.0), _terrain_cell)


## Testy i narzedzia: wlasna funkcja komorki func(i, j) -> int (AIR = -1 albo material).
func attach_grid(c: int, r: int, org: Vector2, cell_fn: Callable) -> void:
	_terrain = null
	_setup(c, r, org, cell_fn)
	_ensure_sampled(0, cols)


func detach() -> void:
	_late_ground.clear() # terenu za chwile nie bedzie
	_join()
	_terrain = null
	cols = 0
	rows = 0
	_v = PackedFloat32Array()


func is_attached() -> bool:
	return cols > 0


func _setup(c: int, r: int, org: Vector2, cell_fn: Callable) -> void:
	_late_ground.clear()
	_join()
	cols = c
	rows = r
	origin = org
	cell = float(Tuning.feel.water_cell)
	_cell_fn = cell_fn
	_v = PackedFloat32Array()
	_v.resize(cols * rows)
	_nv = PackedFloat32Array()
	_nv.resize(cols * rows)
	_solid = PackedInt32Array()
	_solid.resize(cols * rows)
	_solid.fill(AIR)
	_dens = PackedFloat32Array()
	_dens.resize(cols * rows)
	_dens.fill(-4.0)
	_wet = PackedByteArray()
	_wet.resize(cols * rows)
	_sampled = PackedByteArray()
	_sampled.resize(cols)
	_row_active = PackedByteArray()
	_row_active.resize(rows)
	for arr: PackedInt32Array in [_row_lo, _row_hi, _flow_lo, _flow_hi, _flow_lo2, _flow_hi2]:
		arr.resize(rows)
		arr.fill(0)
	_all_sampled = false
	_seen = PackedInt32Array()
	_seen.resize(cols * rows)
	_pass_id = 0
	_level_in = [0, 0]
	_eases = [[], []]
	_show_stale = true
	_sources.clear()
	_seeded.clear()
	_springs.clear()
	_fx = PackedFloat32Array()
	_fx.resize(cols * rows)
	_fy = PackedFloat32Array()
	_fy.resize(cols * rows)
	_sx = PackedFloat32Array()
	_sx.resize(cols * rows)
	_rain_left = 0.0
	_day_s = 0.0
	_day_dry_s = 0.0
	_col_s = PackedFloat32Array()
	_col_s.resize(cols)
	_col_dry_s = PackedFloat32Array()
	_col_dry_s.resize(cols)
	seeped_total = 0.0
	evaporated_total = 0.0
	added_total = 0.0
	evaporation_mult = 0.0
	paused = false
	_acc = 0.0
	_active_from = 0
	_active_to = cols
	_mark_ground(0, cols)


func _terrain_cell(i: int, j: int) -> int:
	return _cells_in(i, i + 1, j, j + 1)[0]


## Material komorek prostokata, wierszami. Rogi sa wspolne dla sasiednich komorek, wiec kazdy liczy sie raz
## (probka z generatora, zanim chunk powstanie, kosztuje kilkadziesiat mikrosekund).
func _cells_in(i0: int, i1: int, j0: int, j1: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var w := i1 - i0
	out.resize(w * (j1 - j0))
	if _terrain == null:
		for j in range(j0, j1):
			for i in range(i0, i1):
				out[(j - j0) * w + i - i0] = _cell_fn.call(i, j)
		return out
	out.fill(AIR)
	if not is_instance_valid(_terrain):
		return out
	var cw := w + 1
	var corners := PackedFloat32Array()
	corners.resize(cw * (j1 - j0 + 1))
	for i in cw:
		for j in j1 - j0 + 1:
			corners[j * cw + i] = _terrain.density_at(origin + Vector2(i0 + i, j0 + j) * cell)
	for j in j1 - j0:
		for i in w:
			var k := j * cw + i
			var d := [corners[k], corners[k + 1], corners[k + cw], corners[k + cw + 1]]
			_dens[(j0 + j) * cols + i0 + i] = d[0]
			if d[0] + d[1] + d[2] + d[3] <= 0.0:
				continue
			var best := 0
			for q in range(1, 4):
				if d[q] > d[best]:
					best = q
			out[j * w + i] = _terrain.material_at(origin + Vector2(i0 + i + (best & 1), j0 + j + (best >> 1)) * cell)
	return out


func _ensure_sampled(col_from: int, col_to: int) -> void:
	var a := maxi(0, col_from)
	var b := mini(cols, col_to)
	if _all_sampled or _sampled.find(0, a) < 0 or _sampled.find(0, a) >= b:
		return
	_join()
	var i := a
	while i < b:
		if _sampled[i] == 0:
			var run_start := i
			while i < b and _sampled[i] == 0:
				_sampled[i] = 1
				i += 1
			_resample(run_start, i, 0, rows)
		else:
			i += 1


func _resample(i0: int, i1: int, j0: int, j1: int) -> void:
	var cells := _cells_in(i0, i1, j0, j1)
	for j in range(j0, j1):
		for i in range(i0, i1):
			_solid[j * cols + i] = cells[(j - j0) * (i1 - i0) + i - i0]
	if _terrain == null:
		# siatka testowa bez terenu: gestosc rogu z sasiednich komorek
		for j in range(j0, j1):
			for i in range(i0, i1):
				_dens[j * cols + i] = 4.0 if _solid[j * cols + i] != AIR else -4.0
	_mark_ground(i0, i1)


func _mark_ground(i0: int, i1: int) -> void:
	if ground_from >= ground_to:
		ground_from = i0
		ground_to = i1
	else:
		ground_from = mini(ground_from, i0)
		ground_to = maxi(ground_to, i1)
	version += 1


# --------------------------------------------------------------------------------------
# Obszar aktywny i tykanie
# --------------------------------------------------------------------------------------

## Okolica gracza jest aktywna, reszta zamrozona (granica dziala jak sciana: nic nie ucieka).
func set_focus(world_x: float) -> void:
	if cols == 0:
		return
	var ch := floori((world_x - origin.x) / (cell * CHUNK_COLS))
	_set_second(Vector2i.ZERO)
	var r := _wide(ch, ch)
	set_active_columns(r.x, r.y)


## Dwoch graczy: blisko siebie to jeden szerszy obszar, daleko dwa osobne.
func set_foci(xa: float, xb: float) -> void:
	if cols == 0:
		return
	var a := floori((xa - origin.x) / (cell * CHUNK_COLS))
	var b := floori((xb - origin.x) / (cell * CHUNK_COLS))
	var ra := _wide(a, a)
	var rb := _wide(b, b)
	if ra.x < rb.y and rb.x < ra.y:
		_set_second(Vector2i.ZERO)
		set_active_columns(mini(ra.x, rb.x), maxi(ra.y, rb.y))
		return
	set_active_columns(ra.x, ra.y)
	_set_second(rb)


## Kolumny wokol chunkow a..b: jeden chunk zapasu zawsze, dalsze tylko tam, gdzie teren jest juz sprobkowany
## (probkowanie na zadanie zacieloby gre).
func _wide(a: int, b: int) -> Vector2i:
	var from := clampi((a - 1) * CHUNK_COLS, 0, cols)
	var to := clampi((b + 2) * CHUNK_COLS, 0, cols)
	for _n in Tuning.feel.water_active_chunks - 1:
		var l := maxi(from - CHUNK_COLS, 0)
		var r := mini(to + CHUNK_COLS, cols)
		if _all_sampled or _sampled.slice(l, from).count(0) == 0:
			from = l
		if _all_sampled or _sampled.slice(to, r).count(0) == 0:
			to = r
	return Vector2i(from, to)


func _set_second(r: Vector2i) -> void:
	if r == _second:
		return
	_join()
	_second = r
	for arr: PackedInt32Array in [_flow_lo2, _flow_hi2]:
		arr.fill(0)
	_fx.fill(0.0)
	_fy.fill(0.0)
	_sx.fill(0.0)
	_ensure_sampled(r.x, r.y)


## Kroki w watku roboczym: obszar gracza, a potem drugi, gdy jest. Nic poza siatka nie jest tu ruszane.
func _work(steps: int) -> void:
	for _n in steps:
		_step(_task_ranges[0].x, _task_ranges[0].y)
		if _task_ranges[1].y > _task_ranges[1].x:
			_swap_flow()
			_step(_task_ranges[1].x, _task_ranges[1].y)
			_swap_flow()


## Kroki od razu, w obu obszarach (przespana noc).
func step_all() -> void:
	step()
	if _second.y > _second.x:
		_swap_flow()
		step(_second.x, _second.y)
		_swap_flow()


func _start_work(steps: int) -> void:
	_snap_v = _v.duplicate()
	_snap_show = _v.duplicate() if _show_stale else _show.duplicate()
	_snap_fx = _fx.duplicate()
	_snap_fy = _fy.duplicate()
	_snap_sx = _sx.duplicate()
	_snap_wet = _wet.duplicate()
	_task_ranges = [Vector2i(_active_from, _active_to), _second]
	_task = WorkerThreadPool.add_task(_work.bind(steps), true, "WaterSim")


## Krok jeszcze sie liczy: kto teraz ruszy siatke, ten poczeka kilka ms.
func is_busy() -> bool:
	return _task >= 0 and not WorkerThreadPool.is_task_completed(_task)


## Czeka na krok z watku (zwykle dawno gotowy) i pokazuje jego wynik.
func _join() -> void:
	if _task < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_since_step = 0.0
	version += 1
	var late := _late_ground
	_late_ground = []
	for r in late:
		on_terrain_changed(r)


func _exit_tree() -> void:
	_join()


func _swap_flow() -> void:
	_area = 1 - _area
	var lo := _flow_lo
	var hi := _flow_hi
	_flow_lo = _flow_lo2
	_flow_hi = _flow_hi2
	_flow_lo2 = lo
	_flow_hi2 = hi


func _active_cols() -> Array[int]:
	var out: Array[int] = []
	out.assign(range(_active_from, _active_to))
	out.append_array(range(_second.x, _second.y))
	return out


func set_active_columns(from_col: int, to_col: int) -> void:
	_active_from = clampi(from_col, 0, cols)
	_active_to = clampi(to_col, _active_from, cols)
	_ensure_sampled(_active_from, _active_to)


func _physics_process(delta: float) -> void:
	# krok ma czas az do nastepnego: czekanie na niego co klatke zacinaloby obraz
	if _task >= 0 and _acc + delta < 1.0 / float(Tuning.feel.water_hz) and is_busy():
		_acc += delta
		_since_step += delta
		return
	_join()
	if not auto_tick or paused or cols == 0:
		return
	_since_step += delta
	if _terrain != null and not is_instance_valid(_terrain):
		detach()
		return
	# dociagaj probkowanie reszty swiata po kawalku (max 4 kolumny na klatke), zeby nie zacinalo
	var budget_cols := 0 if _all_sampled else 4
	_all_sampled = _all_sampled or _sampled.count(0) == 0
	for i in (0 if budget_cols == 0 else cols):
		if budget_cols <= 0:
			break
		if _sampled[i] == 0:
			var run_start := i
			var run_end := i
			while run_end < cols and _sampled[run_end] == 0 and budget_cols > 0:
				_sampled[run_end] = 1
				run_end += 1
				budget_cols -= 1
			_resample(run_start, run_end, 0, rows)
	var dt := 1.0 / float(Tuning.feel.water_hz)
	_acc = minf(_acc + delta, dt * 3.0)
	var steps := 0
	while _acc >= dt:
		_acc -= dt
		steps += 1
		if _rain_left > 0.0:
			var dv := minf(_rain_left, _rain_rate * dt)
			_rain_left -= dv
			_rain_columns(dv)
	if steps > 0:
		_start_work(steps)
		advance_clock(steps * dt)


## Czas plynie calej kepce; kolumny aktywne dostaja go od razu (symulacja robi to za nie).
func advance_clock(seconds: float) -> void:
	_day_s += seconds
	_day_dry_s += seconds * evaporation_mult
	for i in _active_cols():
		_col_s[i] += seconds
		_col_dry_s[i] += seconds * evaporation_mult


## Przespany czas: aktywne kolumny sa zaraz krokowane (i parowanie maja w krokach), reszta rozliczy
## te sekundy w end_day().
func skip_clock(seconds: float, dry_seconds: float) -> void:
	_day_s += seconds
	_day_dry_s += dry_seconds
	for i in _active_cols():
		_col_s[i] += seconds
		_col_dry_s[i] += dry_seconds


## Rozliczenie doby dla zamrozonej wody: wsiaka w torf i paruje tyle, ile ja ominelo.
## Jedno przejscie po mokrych komorkach, raz na dobe; woda daleko nie plynie, tylko ubywa.
func _catch_up_frozen() -> void:
	_show_stale = true
	var F: FeelTuning = Tuning.feel
	for i in cols:
		var missed := maxf(0.0, _day_s - _col_s[i])
		var missed_dry := maxf(0.0, _day_dry_s - _col_dry_s[i])
		if missed < 1.0:
			continue
		var evap := F.evaporation_per_min * missed_dry / 60.0
		var cover := 0
		for j in rows:
			var id := j * cols + i
			if _solid[id] != AIR:
				cover += 1
				continue
			var m := _v[id]
			if m <= 0.0:
				continue
			var edges := 0
			for n: int in [id - cols, id + cols, id - 1, id + 1]:
				if n >= 0 and n < _v.size() and _solid[n] in [0, 3, 4]:
					edges += 1
			var loss := minf(m, F.seep_per_min_per_edge * edges * missed / 60.0)
			_v[id] -= loss
			seeped_total += loss
			if evap > 0.0 and cover < F.cover_cells_no_evap:
				var gone := minf(_v[id], evap)
				_v[id] -= gone
				evap -= gone
				evaporated_total += gone
	_day_s = 0.0
	_day_dry_s = 0.0
	_col_s.fill(0.0)
	_col_dry_s.fill(0.0)
	version += 1


# --------------------------------------------------------------------------------------
# Krok symulacji
# --------------------------------------------------------------------------------------

func _stable(total: float) -> float:
	if total <= 1.0:
		return 1.0
	if total < 2.0 + MAX_COMPRESS:
		return (1.0 + total * MAX_COMPRESS) / (1.0 + MAX_COMPRESS)
	return (total + MAX_COMPRESS) * 0.5


## Suche wiersze (zwykle wiekszosc kepki) nie licza sie wcale. Liczenie zer robi silnik, nie skrypt.
func _row_dry(j: int, a: int, b: int) -> bool:
	return _v.slice(j * cols + a, j * cols + b).count(0.0) == b - a


const SPAN := 16

## Zakres mokrych kolumn kazdego wiersza (co SPAN), poszerzony o sasiednie wiersze i 1 komorke na boki:
## krok nigdy nie pisze dalej.
func _find_wet_ranges(a: int, b: int) -> void:
	var lo := PackedInt32Array()
	var hi := PackedInt32Array()
	lo.resize(rows)
	hi.resize(rows)
	for j in rows:
		lo[j] = b
		hi[j] = a
		if _row_dry(j, a, b):
			continue
		var x := a
		while x < b and _row_dry(j, x, mini(x + SPAN, b)):
			x += SPAN
		lo[j] = x
		x = b
		while x > a and _row_dry(j, maxi(x - SPAN, a), x):
			x -= SPAN
		hi[j] = x
	for s in _sources:
		_widen(lo, hi, int(s.id), 0, a, b)
	for key in _springs:
		_widen(lo, hi, int(_springs[key].id), int(_springs[key].head) + 1, a, b)
	for j in rows:
		var l := lo[j]
		var h := hi[j]
		for k: int in [j - 1, j + 1]:
			if k >= 0 and k < rows and lo[k] < hi[k]:
				l = mini(l, lo[k])
				h = maxi(h, hi[k])
		_row_lo[j] = maxi(a, l - 1) if l < h else a
		_row_hi[j] = mini(b, h + 1) if l < h else a


func _widen(lo: PackedInt32Array, hi: PackedInt32Array, id: int, up: int, a: int, b: int) -> void:
	var i := id % cols
	if i < a or i >= b:
		return
	for j in range(maxi(0, id / cols - up), id / cols + 1):
		lo[j] = mini(lo[j], i)
		hi[j] = maxi(hi[j], i + 1)


## Jeden krok 20 Hz na kolumnach [from, to), od razu. Domyslnie obszar aktywny.
func step(from_col: int = -1, to_col: int = -1) -> void:
	if cols == 0:
		return
	_join()
	_step(_active_from if from_col < 0 else from_col, _active_to if to_col < 0 else to_col)
	version += 1


func _step(a: int, b: int) -> void:
	var t0 := Time.get_ticks_usec()
	var F: FeelTuning = Tuning.feel
	var dt := 1.0 / float(F.water_hz)
	var min_side := F.water_min_flow
	var side_max := F.water_side_flow_max
	var seep := F.seep_per_min_per_edge * dt / 60.0
	var evap := F.evaporation_per_min * evaporation_mult * dt / 60.0
	var cover_need := F.cover_cells_no_evap
	var moist_min := F.moist_min_volume
	var wet_days := F.moist_decay_days
	var c := cols
	var r := rows
	var v := _v
	var nv := _nv
	var solid := _solid
	var wet := _wet
	var fx := _fx
	var fy := _fy
	var row_active := _row_active
	row_active.fill(0)
	_find_wet_ranges(a, b)
	var row_lo := _row_lo
	var row_hi := _row_hi
	for j in r:
		var row0 := j * c
		# slady przeplywu z poprzedniego kroku, takze w kolumnach, ktore wlasnie wyszly z okna
		for i in range(_flow_lo[j], _flow_hi[j]):
			fx[row0 + i] = 0.0
			fy[row0 + i] = 0.0
			_sx[row0 + i] = 0.0
		_flow_lo[j] = row_lo[j]
		_flow_hi[j] = row_hi[j]
		for i in range(row_lo[j], row_hi[j]):
			var id0 := row0 + i
			nv[id0] = v[id0]
			fx[id0] = 0.0
			fy[id0] = 0.0
			_sx[id0] = 0.0
	var maxflow := 0.0
	for j in r:
		var row := j * c
		var has_water := false
		for i in range(row_lo[j], row_hi[j]):
			var id := row + i
			var m := v[id]
			if m <= 0.0:
				continue
			has_water = true
			if m >= moist_min:
				wet[id] = wet_days
			var rem := m
			# 1. w dol (najwyzej 1 komorka na krok: M4-E5)
			if j + 1 < r and solid[id + c] == AIR:
				var below := v[id + c]
				var f := clampf(_stable(rem + below) - below, 0.0, minf(1.0, rem))
				if f > 0.0:
					nv[id] -= f
					nv[id + c] += f
					fy[id] += f
					rem -= f
					maxflow = maxf(maxflow, f)
					row_active[j + 1] = 1
			# 2. na boki (do side_max roznicy; roznica < min_side nie plynie: M4-E4)
			if rem > 0.0:
				var fl := 0.0
				var fr := 0.0
				# sasiad nad przepascia (powietrze pod nim): resztki splywaja w calosci,
				# bez progu min_side, zeby zbocza nie zostawaly w schodkach cienkich warstw
				var on_bed := j + 1 >= r or solid[id + c] != AIR or v[id + c] >= 0.99
				if i - 1 >= a and solid[id - 1] == AIR:
					var d := rem - v[id - 1]
					if d >= min_side:
						fl = d * side_max
					elif on_bed and d > 0.0 and rem < min_side * 3.0 and j + 1 < r and solid[id - 1 + c] == AIR and v[id - 1 + c] < 0.99:
						fl = rem
				if i + 1 < b and solid[id + 1] == AIR:
					var d2 := rem - v[id + 1]
					if d2 >= min_side:
						fr = d2 * side_max
					elif on_bed and d2 > 0.0 and rem < min_side * 3.0 and j + 1 < r and solid[id + 1 + c] == AIR and v[id + 1 + c] < 0.99:
						fr = rem
				var tot := fl + fr
				if tot > rem:
					fl *= rem / tot
					fr *= rem / tot
				if fl > 0.0:
					nv[id] -= fl
					nv[id - 1] += fl
				if fr > 0.0:
					nv[id] -= fr
					nv[id + 1] += fr
				fx[id] += fr - fl
				rem -= fl + fr
				maxflow = maxf(maxflow, maxf(fl, fr))
			# 3. nadcisnienie w gore (naczynia polaczone)
			if rem > 1.0 and j > 0 and solid[id - c] == AIR:
				var fu := rem - _stable(rem + v[id - c])
				if fu > DAMP_FLOW:
					fu *= 0.5
				fu = clampf(fu, 0.0, minf(1.0, rem))
				if fu > 0.0:
					nv[id] -= fu
					nv[id - c] += fu
					fy[id] -= fu
					rem -= fu
					maxflow = maxf(maxflow, fu)
					row_active[j - 1] = 1
			# 4. wsiakanie w miekki torf/mech/gestwine (filc i kwarc nie biora)
			if rem > 0.0 and seep > 0.0:
				var edges := 0
				if j + 1 < r:
					var sm := solid[id + c]
					if sm == 0 or sm == 3 or sm == 4:
						edges += 1
				if j > 0:
					var sm := solid[id - c]
					if sm == 0 or sm == 3 or sm == 4:
						edges += 1
				if i > 0:
					var sm := solid[id - 1]
					if sm == 0 or sm == 3 or sm == 4:
						edges += 1
				if i + 1 < c:
					var sm := solid[id + 1]
					if sm == 0 or sm == 3 or sm == 4:
						edges += 1
				if edges > 0:
					var loss := minf(rem, seep * edges)
					nv[id] -= loss
					rem -= loss
					seeped_total += loss
			# 5. parowanie z powierzchni pod golym niebem (przykrycie >= cover_need: zero)
			if rem > 0.0 and evap > 0.0 and (j == 0 or (solid[id - c] == AIR and v[id - c] <= 0.0)):
				var cover := 0
				var k := j - 1
				while k >= 0 and cover < cover_need:
					if solid[k * c + i] != AIR:
						cover += 1
					k -= 1
				if cover < cover_need:
					var loss2 := minf(rem, evap)
					nv[id] -= loss2
					evaporated_total += loss2
		if has_water:
			row_active[j] = 1
	# zrodla (M4-E8)
	for s in _sources:
		var sid: int = s.id
		var sc := sid % c
		if sc >= a and sc < b and nv[sid] < 1.0:
			var add := minf(float(s.rate) * dt / 60.0, 1.0 - nv[sid])
			nv[sid] += add
			added_total += add
			row_active[sid / c] = 1
	# kamienie rosy: woda wychodzi bez konca, ale tylko do wysokosci cisnienia (head) nad wylotem.
	# Pelny slup nad wylotem rosnie w gore (winda w zalanym szybie), poza nim splywa jak kazda woda.
	for key in _springs:
		var sp: Dictionary = _springs[key]
		var sid2: int = int(sp.id)
		var sc2 := sid2 % c
		if sc2 < a or sc2 >= b or solid[sid2] != AIR:
			continue
		var top := sid2
		var lim := maxi(sid2 - int(sp.head) * c, sc2)
		while top - c >= lim and nv[top] >= 0.95 and solid[top - c] == AIR:
			top -= c
		var want := float(sp.rate) * dt / 60.0
		if nv[top] < 1.0:
			var add2 := minf(want, 1.0 - nv[top])
			nv[top] += add2
			added_total += add2
			fy[top] -= add2
			row_active[top / c] = 1
			var rem_add := want - add2
			if rem_add > 0.0 and top - c >= lim and solid[top - c] == AIR and nv[top - c] < 1.0:
				var add_up := minf(rem_add, 1.0 - nv[top - c])
				nv[top - c] += add_up
				added_total += add_up
				fy[top - c] -= add_up
				row_active[(top - c) / c] = 1
	# 6. lustro: polaczony odcinek gornej warstwy lezacy na dnie (skala albo pelna woda) ma jeden
	# poziom. Bez tego rozjazd < min_side zostaje jako ukosna tafla. Objetosc sie nie zmienia.
	for j in r:
		if row_active[j] == 0:
			continue
		var row2 := j * c
		var run_start := -1
		var run_sum := 0.0
		for i in range(row_lo[j], row_hi[j] + 1):
			var ok := false
			if i < row_hi[j]:
				var id2 := row2 + i
				var w := nv[id2]
				if solid[id2] == AIR and w > 0.0 and w < 1.0 \
						and (j + 1 >= r or solid[id2 + c] != AIR or nv[id2 + c] >= 0.99) \
						and (j == 0 or solid[id2 - c] != AIR or nv[id2 - c] < 0.005):
					ok = true
					if run_start < 0:
						run_start = i
						run_sum = 0.0
					run_sum += w
			if not ok and run_start >= 0:
				var n := i - run_start
				if n > 1:
					var avg := run_sum / float(n)
					var through := 0.0
					for k in range(run_start, i):
						through += nv[row2 + k] - avg
						_sx[row2 + k] = through
						nv[row2 + k] = avg
				run_start = -1
	for j in r:
		if row_active[j] == 0:
			continue
		var row3 := j * c
		for i in range(row_lo[j], row_hi[j]):
			var id3 := row3 + i
			v[id3] = nv[id3]
	last_max_flow = maxflow
	_level_in[_area] -= 1
	if _level_in[_area] <= 0:
		_level_in[_area] = F.water_level_every
		_eases[_area].clear()
		_level(a, b, F.water_level_rate)
	_ease()
	_blend_shown(row_lo, row_hi)
	last_step_usec = Time.get_ticks_usec() - t0


# --------------------------------------------------------------------------------------
# Naczynia polaczone: jeden poziom w kazdym zbiorniku
# --------------------------------------------------------------------------------------

## Sama wymiana miedzy sasiadami przenosi cisnienie zbyt slabo: ramiona rury w U zostawaly na roznych
## wysokosciach. Tu kazdy polaczony, lezacy zbiornik dostaje poziom, ktory mialby w spoczynku, i
## dochodzi do niego po `rate` roznicy na przejscie. Objetosc sie nie zmienia. Zwraca najwieksza roznice.
func _level(a: int, b: int, rate: float) -> float:
	_pass_id += 1
	var c := cols
	var worst := 0.0
	for j in range(rows - 1, -1, -1):
		if _row_dry(j, a, b):
			continue
		var row := j * c
		for i in range(_row_lo[j], _row_hi[j]):
			var id := row + i
			if _v[id] > 0.005 and _seen[id] != _pass_id and _rests(id):
				worst = maxf(worst, _level_body(_body(id, a, b), a, b, rate))
	return worst


## Poprawki poziomu po rownej czesci w kazdym kroku. Zrobione naraz co kilka krokow podbijaly lustro, a potem
## woda wracala: tafla skakala o 1-3 px cztery razy na sekunde, dopoki cos do niej wplywalo.
func _ease() -> void:
	for e: Array in _eases[_area]:
		var cells: Array[int] = e[0]
		var by: PackedFloat32Array = e[1]
		var taken := 0.0
		var wanted := 0.0
		for m in cells.size():
			var id := cells[m]
			if _solid[id] != AIR:
				continue
			if by[m] < 0.0:
				var t := minf(_v[id], -by[m])
				_v[id] -= t
				taken += t
			else:
				wanted += by[m]
		if taken <= 0.0:
			continue
		if wanted <= 0.0: # zasypane w miedzyczasie: woda wraca, skad przyszla
			_v[cells[0]] += taken
			continue
		var k := taken / wanted
		for m in cells.size():
			if by[m] > 0.0 and _solid[cells[m]] == AIR:
				_v[cells[m]] += by[m] * k


func _blend_shown(lo: PackedInt32Array, hi: PackedInt32Array) -> void:
	if _show_stale:
		_show = _v.duplicate()
		_show_stale = false
		return
	for j in rows:
		var row := j * cols
		for id in range(row + lo[j], row + hi[j]):
			var x := _v[id]
			var s := _show[id]
			# znikniecie i nagly naplyw widac od razu
			_show[id] = x if x <= 0.0 or absf(x - s) > 0.6 else (x + s) * 0.5


## Woda lezy (na dnie albo na pelnej wodzie), a nie spada.
func _rests(id: int) -> bool:
	var below := id + cols
	return _solid[id] == AIR and (below >= _v.size() or _solid[below] != AIR or _v[below] >= 0.95)


## Komorki zbiornika: polaczona lezaca woda i puste miejsce, do ktorego moze sie podniesc
## (w gore i na boki, ale tylko tam, gdzie ma na czym stanac), nie wyzej niz najwyzsze lustro.
## Pusta lista: zbiornik juz jest rowny albo wlasnie plynie, nic do roboty.
func _body(start: int, a: int, b: int) -> Array[int]:
	var c := cols
	var size := _v.size()
	var v := _v
	var solid := _solid
	var seen := _seen
	var water: Array[int] = [start]
	seen[start] = _pass_id
	var head := 0
	var top := start / c
	var bottom := top
	var high := INF   # najwyzsze i najnizsze lustro (w komorkach, y w dol)
	var low := -INF
	var flow := 0.0
	while head < water.size():
		var id := water[head]
		head += 1
		var i := id % c
		var j := id / c
		if j < top:
			top = j
		elif j > bottom:
			bottom = j
		flow += absf(_fx[id])
		if id < c or solid[id - c] != AIR or v[id - c] <= 0.005:
			var y := float(j + 1) - minf(v[id], 1.0)
			high = minf(high, y)
			low = maxf(low, y)
		var n := id - c
		if n >= 0 and seen[n] != _pass_id and v[n] > 0.005 and _rests(n):
			seen[n] = _pass_id
			water.append(n)
		n = id + c
		if n < size and seen[n] != _pass_id and v[n] > 0.005 and _rests(n):
			seen[n] = _pass_id
			water.append(n)
		n = id - 1
		if i > a and seen[n] != _pass_id and v[n] > 0.005 and _rests(n):
			seen[n] = _pass_id
			water.append(n)
		n = id + 1
		if i + 1 < b and seen[n] != _pass_id and v[n] > 0.005 and _rests(n):
			seen[n] = _pass_id
			water.append(n)
	_seen = seen
	var cells: Array[int] = []
	# strumien (zrodlo, spust) ma miec spadek: wyrownuje sie tylko stojaca woda
	if low - high < Tuning.feel.water_level_tolerance or flow / water.size() > Tuning.feel.water_level_max_flow:
		return cells
	var by_row := {}
	for id in water:
		var j := id / c
		if not by_row.has(j):
			by_row[j] = []
		by_row[j].append(id)
	var member := {}
	var under: Array = []
	for j in range(bottom, top - 1, -1):
		var level: Array = by_row.get(j, [])
		for id in level:
			member[id] = true
		for id: int in under:
			var up := id - c
			if up >= 0 and solid[up] == AIR and not member.has(up):
				member[up] = true
				_seen[up] = _pass_id
				level.append(up)
		var k := 0
		while k < level.size():
			var id: int = level[k]
			k += 1
			var i := id % c
			for n: int in [id - 1 if i > a else -1, id + 1 if i + 1 < b else -1]:
				if n < 0 or member.has(n) or solid[n] != AIR:
					continue
				var below := n + c
				if below >= size or solid[below] != AIR or member.has(below):
					member[n] = true
					_seen[n] = _pass_id
					level.append(n)
		cells.append_array(level)
		under = level
	return cells


## cells: od dolu do gory. Gdy woda nie siega progu miedzy dwiema nieckami, kazda wyrownuje sie osobno.
func _level_body(cells: Array[int], a: int, b: int, rate: float) -> float:
	if cells.size() < 2:
		return 0.0
	var c := cols
	var volume := 0.0
	for id in cells:
		volume += _v[id]
	var full := volume
	var top := cells[0] / c
	for id in cells:
		top = id / c
		full -= 1.0
		if full <= 0.0:
			break
	var wet := {}
	for id in cells:
		if id / c >= top:
			wet[id] = true
	var groups: Array = []
	var taken := {}
	for id in cells:
		if not wet.has(id) or taken.has(id):
			continue
		var group: Array[int] = [id]
		taken[id] = true
		var head := 0
		while head < group.size():
			var cur := group[head]
			head += 1
			var i := cur % c
			for n: int in [cur - c, cur + c, cur - 1 if i > a else -1, cur + 1 if i + 1 < b else -1]:
				if wet.has(n) and not taken.has(n):
					taken[n] = true
					group.append(n)
		groups.append(group)
	if groups.size() == 1:
		return _even_out(cells, volume, rate)
	var worst := 0.0
	for group: Array[int] in groups:
		group.sort_custom(func(x: int, y: int) -> bool: return x > y)
		var v := 0.0
		for id in group:
			v += _v[id]
		worst = maxf(worst, _even_out(group, v, rate))
	return worst


func _even_out(cells: Array[int], volume: float, rate: float) -> float:
	var c := cols
	var target := PackedFloat32Array()
	target.resize(cells.size())
	var left := volume
	var k := 0
	while k < cells.size() and left > 0.0:
		var j := cells[k] / c
		var end := k
		while end < cells.size() and cells[end] / c == j:
			end += 1
		var each := minf(1.0, left / float(end - k))
		for m in range(k, end):
			target[m] = each
		left -= each * float(end - k)
		k = end
	# nadmiar ponad pojemnosc (lekka kompresja w symulacji) zostaje na dnie
	if left > 0.0:
		target[0] += left
	var worst := 0.0
	for m in cells.size():
		worst = maxf(worst, absf(target[m] - _v[cells[m]]))
	if worst < 0.004:
		return 0.0
	if rate < 1.0:
		var by := PackedFloat32Array()
		by.resize(cells.size())
		var part := rate / float(Tuning.feel.water_level_every)
		for m in cells.size():
			by[m] = (target[m] - _v[cells[m]]) * part
		_eases[_area].append([cells, by])
		return worst
	_show_stale = true
	var spare := 0.0
	for m in cells.size():
		var id := cells[m]
		var v := lerpf(_v[id], target[m], rate)
		# ostatnie slady po przelanej wodzie nie zostaja jako mgielka
		if target[m] <= 0.0 and v < 0.01:
			spare += v
			v = 0.0
		_v[id] = v
	_v[cells[0]] += spare
	return worst


## Nowa gra: pierwsza woda uklada sie, zanim gracz ja zobaczy. Zwraca liczbe krokow.
func settle_view(max_ms: float) -> int:
	# od razu na szeroko: na granicy waskiego obszaru woda spietrzylaby sie i opadla juz w grze
	var pad := (Tuning.feel.water_active_chunks - 1) * CHUNK_COLS
	set_active_columns(_active_from - pad, _active_to + pad)
	var t0 := Time.get_ticks_msec()
	var n := 0
	while n < Tuning.feel.water_start_steps and Time.get_ticks_msec() - t0 < max_ms:
		step()
		n += 1
		if last_max_flow < 0.001 and _level(_active_from, _active_to, 1.0) < 0.01:
			break
	return n


## Doprowadza caly swiat do rownowagi (sen). Zwraca liczbe krokow.
func settle(max_ms: float = -1.0) -> int:
	if cols == 0:
		return 0
	_join()
	_ensure_sampled(0, cols)
	if _rain_left > 0.0:
		_rain_columns(_rain_left)
		_rain_left = 0.0
	var F: FeelTuning = Tuning.feel
	var budget := F.settle_budget_ms if max_ms < 0.0 else max_ms
	var t0 := Time.get_ticks_msec()
	var n := 0
	# limit: settle_steps_per_chunk na kazdy chunk swiata, ale nie dluzej niz budzet czasu
	var cap := F.settle_steps_per_chunk * maxi(1, ceili(float(cols) / CHUNK_COLS))
	while n < cap:
		step(0, cols)
		n += 1
		if last_max_flow < 0.001:
			# spokoj miedzy sasiadami to jeszcze nie rowny poziom w naczyniach polaczonych
			if _level(0, cols, 1.0) < 0.01:
				break
		if Time.get_ticks_msec() - t0 >= budget:
			break
	return n


# --------------------------------------------------------------------------------------
# Zmiany terenu: przebicie tamy (M4-E3) i wypieranie przy lepieniu
# --------------------------------------------------------------------------------------

## Wolane przez InfiniteMoss.apply_brush po przebudowie terenu. can_breach = false: nowy chunk, nie kopanie,
## wiec bez dodatkowego kroku i sygnalu przebicia.
func on_terrain_changed(world_rect: Rect2, can_breach: bool = true) -> void:
	if cols == 0:
		return
	if can_breach and is_busy():
		_late_ground.append(world_rect)
		return
	_join()
	var i0 := clampi(floori((world_rect.position.x - origin.x) / cell) - 1, 0, cols)
	var i1 := clampi(ceili((world_rect.end.x - origin.x) / cell) + 1, 0, cols)
	var j0 := clampi(floori((world_rect.position.y - origin.y) / cell) - 1, 0, rows)
	var j1 := clampi(ceili((world_rect.end.y - origin.y) / cell) + 1, 0, rows)
	if i0 >= i1 or j0 >= j1:
		return
	var opened: Array[int] = []
	var closed: Array[int] = []
	var cells := _cells_in(i0, i1, j0, j1)
	for j in range(j0, j1):
		for i in range(i0, i1):
			var id := j * cols + i
			var was := _solid[id]
			var now := cells[(j - j0) * (i1 - i0) + i - i0]
			_solid[id] = now
			if was != AIR and now == AIR:
				opened.append(id)
			elif was == AIR and now != AIR and _v[id] > 0.0:
				closed.append(id)
	var through := {}
	for id in closed:
		through[id] = true
	for id in closed:
		_displace(id, through)
	_mark_ground(i0, i1)
	if opened.is_empty() or not can_breach:
		return
	# przebicie: woda rusza w tej samej klatce, nie czeka na nastepny krok
	var breach_vol := 0.0
	var breach_at := -1
	for id in opened:
		for n in [id - 1, id + 1, id - cols]:
			if n >= 0 and n < _v.size() and _v[n] > breach_vol:
				breach_vol = _v[n]
				breach_at = id
	if breach_vol >= Tuning.feel.breach_volume:
		step(maxi(0, i0 - CHUNK_COLS), mini(cols, i1 + CHUNK_COLS))
		var bi := breach_at % cols
		var bj := breach_at / cols
		EventBus.water_breach.emit(origin + (Vector2(bi, bj) + Vector2(0.5, 0.5)) * cell, breach_vol)


func _displace(id: int, through: Dictionary = {}) -> void:
	# M2-E4: woda z zalepionej komorki idzie do najblizszej polaczonej komorki z miejscem
	# (wyzej przed nizej). Gdy w zasiegu wszystko pelne, wciskamy ja do sasiedniej wody:
	# nadcisnienie wypchnie ja w gore w nastepnych krokach. Woda nigdy nie znika.
	var vol := _v[id]
	_show_stale = true
	_v[id] = 0.0
	var r := int(Tuning.feel.displace_water_radius / cell)
	var ci := id % cols
	var cj := id / cols
	var seen := {id: true}
	var frontier: Array[int] = [id]
	var water_nb: Array[int] = []
	var head := 0
	var free: Array = []
	while head < frontier.size() and head < 4000:
		var cur := frontier[head]
		head += 1
		if _solid[cur] != AIR:
			# komorka zasypana w tym samym pociagnieciu: tylko przejscie dalej
			for n in _neighbors(cur):
				if not seen.has(n) and (_solid[n] == AIR or through.has(n)):
					seen[n] = true
					frontier.append(n)
			continue
		var di := cur % cols - ci
		var dj := cur / cols - cj
		if _v[cur] < 1.0:
			free.append([absi(di) + absi(dj) + (2 if dj > 0 else 0), cur])
		elif water_nb.size() < 8:
			water_nb.append(cur)
		# po wodzie idziemy dalej niz promien (naczynia polaczone), po powietrzu tylko w promieniu
		if absi(di) > r or absi(dj) > r:
			if _v[cur] < 0.5:
				continue
		for n in _neighbors(cur):
			if not seen.has(n) and (_solid[n] == AIR or through.has(n)):
				seen[n] = true
				frontier.append(n)
		if free.size() >= 24:
			break
	free.sort_custom(func(x, y): return x[0] < y[0])
	for e in free:
		if vol <= 0.0:
			break
		var n: int = e[1]
		var add := minf(vol, 1.0 - _v[n])
		_v[n] += add
		vol -= add
	if vol > 0.0 and not water_nb.is_empty():
		_v[water_nb[0]] += vol
		vol = 0.0
	if vol > 0.0:
		# zamknieta komorka bez zadnego sasiedniego powietrza: wchodzi w torf
		seeped_total += vol


func _neighbors(id: int) -> Array[int]:
	var out: Array[int] = []
	var i := id % cols
	if id - cols >= 0:
		out.append(id - cols)
	if i > 0:
		out.append(id - 1)
	if i + 1 < cols:
		out.append(id + 1)
	if id + cols < _v.size():
		out.append(id + cols)
	return out


## Czy zalepienie komorki pod world_pos ma dokad wypchnac wode (M2-E4). Pedzel pyta przed lepieniem.
func can_displace_at(p: Vector2) -> bool:
	# celownik pyta co klatke: wystarczy stan sprzed kroku, czekanie na watek zacinaloby gre przy kopaniu
	var c := world_to_cell(p)
	var id := _id(c)
	if id < 0 or _read_v()[id] <= 0.0:
		return true
	for n in _neighbors(id):
		if _solid[n] == AIR:
			return true
	return false


# --------------------------------------------------------------------------------------
# API dla systemow
# --------------------------------------------------------------------------------------

func world_to_cell(p: Vector2) -> Vector2i:
	return Vector2i(floori((p.x - origin.x) / cell), floori((p.y - origin.y) / cell))


func cell_to_world(c: Vector2i) -> Vector2:
	return origin + (Vector2(c) + Vector2(0.5, 0.5)) * cell


func _id(c: Vector2i) -> int:
	if c.x < 0 or c.x >= cols or c.y < 0 or c.y >= rows:
		return -1
	return c.y * cols + c.x


## Deszcz: `volume` na kazda kolumne z otwartym niebem, na pierwsza wolna komorke nad gruntem.
## duration_s > 0: deszcz pada stopniowo przez tyle sekund (kropla po kropli, sciekajac po zboczach);
## 0 = od razu (testy, przeskok nocy). settle() dolewa reszte zaleglego deszczu od razu.
func add_rain(volume: float, duration_s: float = 0.0) -> void:
	if cols == 0 or volume <= 0.0:
		return
	_ensure_sampled(0, cols)
	if duration_s > 0.0:
		_rain_left += volume
		_rain_rate = _rain_left / duration_s
		return
	_rain_columns(volume)


## Czy w promieniu `r` px od punktu bije zrodlo (kamien rosy).
func spring_near(p: Vector2, r: float) -> bool:
	if cols <= 0: # swiata jeszcze albo juz nie ma
		return false
	for k in _springs:
		var id := int(_springs[k].id)
		if cell_to_world(Vector2i(id % cols, id / cols)).distance_to(p) <= r:
			return true
	return false


func is_raining() -> bool:
	return _rain_left > 0.0


## Czy nad punktem nie ma terenu az do gory swiata (tam padaja krople).
func is_open_to_sky(p: Vector2) -> bool:
	var c := world_to_cell(p)
	if cols == 0 or c.x < 0 or c.x >= cols:
		return false
	for j in range(mini(c.y, rows - 1), -1, -1):
		if _solid[j * cols + c.x] != AIR:
			return false
	return true


func _rain_columns(volume: float) -> void:
	_join()
	for i in cols:
		var top := -1
		for j in rows:
			if _solid[j * cols + i] != AIR:
				top = j
				break
		if top <= 0:
			continue
		var left := volume
		var j := top - 1
		while left > 0.0 and j >= 0:
			var id := j * cols + i
			var add := minf(left, maxf(0.0, 1.0 - _v[id]))
			_v[id] += add
			left -= add
			j -= 1
		added_total += volume - left
	version += 1


## Zrodlo: `rate` objetosci na minute w komorce `c`, tylko gdy nie jest pelna. Zwraca id zrodla.
## Woda startowa z generatora (baseny, kieszenie, szyby): wypelnia komorki powietrza, ktorych
## srodek lezy w wielokacie. Kazdy klucz tylko raz na gre (zapis pamieta klucze), wiec ponowne
## zaladowanie chunka nie dolewa wody. Zwraca dolana objetosc.
func seed_water(key: String, world_poly: PackedVector2Array) -> float:
	if cols == 0 or _seeded.has(key) or world_poly.size() < 3:
		return 0.0
	_seeded[key] = true
	var box := Rect2(world_poly[0], Vector2.ZERO)
	for q in world_poly:
		box = box.expand(q)
	var i0 := clampi(floori((box.position.x - origin.x) / cell), 0, cols)
	var i1 := clampi(ceili((box.end.x - origin.x) / cell), 0, cols)
	var j0 := clampi(floori((box.position.y - origin.y) / cell), 0, rows)
	var j1 := clampi(ceili((box.end.y - origin.y) / cell), 0, rows)
	if i0 >= i1 or j0 >= j1:
		return 0.0
	_join()
	_ensure_sampled(i0, i1)
	_resample(i0, i1, j0, j1)
	var added := 0.0
	for j in range(j0, j1):
		for i in range(i0, i1):
			var id := j * cols + i
			if _solid[id] != AIR or _v[id] >= 1.0:
				continue
			if Geometry2D.is_point_in_polygon(origin + (Vector2(i, j) + Vector2(0.5, 0.5)) * cell, world_poly):
				added += 1.0 - _v[id]
				_v[id] = 1.0
	added_total += added
	version += 1
	return added


## Kamien rosy (zrodlo z generatora, SPEC §4): wylot w komorce p, wydajnosc w komorkach/min,
## cisnienie head w komorkach. Kazdy klucz raz (zapis pamieta zrodla).
func add_spring(key: String, p: Vector2, rate: float, head: int, lift: bool = true) -> bool:
	if cols == 0 or _springs.has(key):
		return false
	var id := _id(world_to_cell(p))
	if id < 0:
		return false
	_join()
	_springs[key] = {"id": id, "rate": rate, "head": head, "lift": lift}
	return true


func has_spring(key: String) -> bool:
	return _springs.has(key)


## Prad wody w punkcie (px/s), z przeplywu ostatniego kroku w okolicy 3x3 komorek.
## Ograniczony do current_max_ratio * swim_speed (M1-E7): pod prad zawsze da sie plynac z chwytem.
func current_at(p: Vector2) -> Vector2:
	if cols == 0:
		return Vector2.ZERO
	var v := _read_v()
	var fx := _snap_fx if _task >= 0 else _fx
	var fy := _snap_fy if _task >= 0 else _fy
	var c0 := world_to_cell(p)
	var flux := Vector2.ZERO
	var vol := 0.0
	for dj in range(-1, 2):
		for di in range(-1, 2):
			var id := _id(c0 + Vector2i(di, dj))
			if id < 0 or _solid[id] != AIR:
				continue
			flux += Vector2(fx[id], fy[id])
			vol += v[id]
	if vol < 0.3:
		return Vector2.ZERO
	var vel := flux / maxf(vol, 1.0) * cell * float(Tuning.feel.water_hz)
	var cap := Tuning.feel.current_max_ratio * Tuning.feel.swim_speed
	return vel.limit_length(cap)


## Strumien w poziomie (px/s, ze znakiem) w trzech komorkach wokol punktu, bez limitu current_at:
## przeplyw krawedziowy plus wyrownanie lustra. Dla splywu rynna (WaterSlide).
func stream_at(p: Vector2) -> float:
	if cols == 0:
		return 0.0
	var v := _read_v()
	var fx := _snap_fx if _task >= 0 else _fx
	var sx := _snap_sx if _task >= 0 else _sx
	var c0 := world_to_cell(p)
	var flux := 0.0
	var vol := 0.0
	for di in range(-1, 2):
		var id := _id(c0 + Vector2i(di, 0))
		if id < 0 or _solid[id] != AIR:
			continue
		flux += fx[id] + sx[id]
		vol += v[id]
	if vol < 0.2:
		return 0.0
	return flux / maxf(vol, 1.0) * cell * float(Tuning.feel.water_hz)


## Winda: unoszenie w zalanym szybie nad kamieniem rosy (px/s, w gore), 0 poza szybem.
func lift_at(p: Vector2) -> float:
	if cols == 0 or _springs.is_empty():
		return 0.0
	var v := _read_v()
	var c0 := world_to_cell(p)
	for key in _springs:
		var sp: Dictionary = _springs[key]
		if not bool(sp.get("lift", true)):
			continue
		var sid: int = int(sp.id)
		var si := sid % cols
		var sj := sid / cols
		if absi(c0.x - si) > 1 or c0.y > sj or c0.y < sj - int(sp.head):
			continue
		# caly slup od punktu do wylotu musi byc woda
		var ok := true
		for j in range(c0.y, sj + 1):
			var id := j * cols + si
			if _solid[id] != AIR or v[id] < 0.9:
				ok = false
				break
		if ok:
			return Tuning.world.spring_lift_speed
	return 0.0


func add_source(c: Vector2i, rate: float) -> int:
	_join()
	var id := _id(c)
	if id < 0:
		return -1
	_sources.append({"id": id, "rate": rate})
	return _sources.size() - 1


func remove_source(source_id: int) -> void:
	_join()
	if source_id >= 0 and source_id < _sources.size():
		_sources[source_id].rate = 0.0


## Objetosci do czytania: podczas kroku w watku stan sprzed kroku.
func _read_v() -> PackedFloat32Array:
	return _snap_v if _task >= 0 else _v


func volume_in_rect(rect: Rect2) -> float:
	var i0 := clampi(floori((rect.position.x - origin.x) / cell - 0.5) + 1, 0, cols)
	var i1 := clampi(floori((rect.end.x - origin.x) / cell - 0.5) + 1, 0, cols)
	var j0 := clampi(floori((rect.position.y - origin.y) / cell - 0.5) + 1, 0, rows)
	var j1 := clampi(floori((rect.end.y - origin.y) / cell - 0.5) + 1, 0, rows)
	var v := _read_v()
	var sum := 0.0
	for j in range(j0, j1):
		for i in range(i0, i1):
			sum += v[j * cols + i]
	return sum


func total_volume() -> float:
	var sum := 0.0
	for x in _read_v():
		sum += x
	return sum


func volume_at(p: Vector2) -> float:
	var id := _id(world_to_cell(p))
	return _read_v()[id] if id >= 0 else 0.0


func set_volume(c: Vector2i, v: float) -> void:
	_join()
	var id := _id(c)
	if id >= 0:
		_show_stale = true
		_v[id] = v
		version += 1


## Kopia terenu w komorkach (AIR albo material) dla pracy w watku.
func solid_copy() -> PackedInt32Array:
	return _solid.duplicate()


func is_solid_cell(c: Vector2i) -> bool:
	var id := _id(c)
	return id < 0 or _solid[id] != AIR


## Y lustra wody nad punktem p (INF, gdy p nie jest w wodzie).
func _col_surface_y(cx: int, start_j: int) -> float:
	if cx < 0 or cx >= cols or start_j < 0 or start_j >= rows:
		return INF
	var v := _read_v()
	var j := start_j
	if _solid[j * cols + cx] != AIR or v[j * cols + cx] < 0.05:
		return INF
	while j > 0 and v[j * cols + cx] >= 0.90 and _solid[(j - 1) * cols + cx] == AIR and v[(j - 1) * cols + cx] >= 0.05:
		j -= 1
	var top := v[j * cols + cx]
	return origin.y + (float(j) + 1.0 - clampf(top, 0.0, 1.0)) * cell


func surface_y_at(p: Vector2) -> float:
	var c := world_to_cell(p)
	var y0 := _col_surface_y(c.x, c.y)
	if not is_finite(y0):
		return INF
	var fx := (p.x - origin.x) / cell - float(c.x)
	var nx := c.x - 1 if fx < 0.5 else c.x + 1
	var t := (0.5 - fx) if fx < 0.5 else (fx - 0.5)
	if nx >= 0 and nx < cols:
		var yn := _col_surface_y(nx, c.y)
		if not is_finite(yn):
			yn = _col_surface_y(nx, c.y + 1)
		if not is_finite(yn):
			yn = _col_surface_y(nx, c.y - 1)
		if is_finite(yn) and absf(yn - y0) <= cell * 1.1:
			return lerpf(y0, yn, t)
	return y0


func is_submerged(p: Vector2) -> bool:
	return p.y > surface_y_at(p)


## Y prawdziwego lustra nad p, czyli granicy z powietrzem. INF, gdy nad woda jest sufit albo p nie jest w wodzie.
## surface_y_at staje na pierwszej niepelnej komorce, a w pradzie i w babelkach takie bywaja gleboko pod woda.
func open_surface_y(p: Vector2) -> float:
	var c := world_to_cell(p)
	if c.x < 0 or c.x >= cols or c.y < 0 or c.y >= rows or _solid[c.y * cols + c.x] != AIR:
		return INF
	var v := _read_v()
	if v[c.y * cols + c.x] < 0.05:
		return INF
	var j := c.y
	while j > 0:
		var up := (j - 1) * cols + c.x
		if _solid[up] != AIR:
			return INF
		if v[up] < 0.5 and j >= 2 and (_solid[up - cols] != AIR or (v[up] >= 0.05 and j >= 3 and _solid[up - 2 * cols] != AIR)):
			return INF # szpara na jedna komorke pod sufitem to jeszcze nie lustro
		if v[up] < 0.5 and (j < 2 or v[up - cols] < 0.5):
			var top := v[j * cols + c.x]
			return origin.y + (float(j) + 1.0 - top) * cell if v[up] < 0.05 else origin.y + (float(j) - v[up]) * cell
		j -= 1
	return INF


## Wilgoc biezaca: w promieniu moist_radius_cells stoi woda >= moist_min_volume (SPEC §5).
func is_moist(p: Vector2) -> bool:
	return _scan_moist(p, false)


## Wilgoc do odrostu przy przeskoku nocy: woda byla tu dzis (M5-E2) albo stoi teraz.
func was_moist_today(p: Vector2) -> bool:
	return _scan_moist(p, true)


func _scan_moist(p: Vector2, use_memory: bool) -> bool:
	if cols == 0:
		return false
	var F: FeelTuning = Tuning.feel
	var v := _read_v()
	var wet := _snap_wet if _task >= 0 else _wet
	var r := F.moist_radius_cells
	var c := world_to_cell(p)
	for j in range(maxi(0, c.y - r), mini(rows, c.y + r + 1)):
		for i in range(maxi(0, c.x - r), mini(cols, c.x + r + 1)):
			var id := j * cols + i
			if v[id] >= F.moist_min_volume:
				return true
			if use_memory and wet[id] > 0:
				return true
	return false


## Koniec doby (po policzeniu odrostu): pamiec wilgoci starzeje sie o dzien.
func end_day() -> void:
	_join()
	_catch_up_frozen()
	var F: FeelTuning = Tuning.feel
	for id in _wet.size():
		if _wet[id] > 0:
			_wet[id] -= 1
		if _v[id] >= F.moist_min_volume:
			_wet[id] = F.moist_decay_days


# --------------------------------------------------------------------------------------
# Zapis
# --------------------------------------------------------------------------------------

func serialize() -> Dictionary:
	_join()
	return {
		"cols": cols, "rows": rows,
		"v": _v.duplicate(), "wet": _wet.duplicate(),
		"sources": _sources.duplicate(true), "seeded": _seeded.keys(), "springs": _springs.duplicate(true),
		"seeped": seeped_total, "evaporated": evaporated_total, "added": added_total,
		"day_s": _day_s, "day_dry_s": _day_dry_s, "col_s": _col_s.duplicate(), "col_dry_s": _col_dry_s.duplicate(),
	}


func deserialize(d: Dictionary) -> bool:
	_join()
	if int(d.get("cols", -1)) != cols or int(d.get("rows", -1)) != rows:
		push_error("WaterSim.deserialize: inny rozmiar siatki")
		return false
	_show_stale = true
	_eases = [[], []]
	_v = (d.v as PackedFloat32Array).duplicate()
	_wet = (d.wet as PackedByteArray).duplicate()
	_sources.assign((d.sources as Array).duplicate(true))
	_seeded.clear()
	for k in d.get("seeded", []):
		_seeded[str(k)] = true
	_springs.clear()
	var sps: Dictionary = d.get("springs", {})
	for k in sps:
		var sp: Dictionary = sps[k]
		_springs[str(k)] = {"id": int(sp.id), "rate": float(sp.rate), "head": int(sp.head), "lift": bool(sp.get("lift", true))}
	seeped_total = float(d.seeped)
	evaporated_total = float(d.evaporated)
	added_total = float(d.added)
	_day_s = float(d.get("day_s", 0.0))
	_day_dry_s = float(d.get("day_dry_s", 0.0))
	if d.has("col_s"):
		_col_s = (d.col_s as PackedFloat32Array).duplicate()
		_col_dry_s = (d.col_dry_s as PackedFloat32Array).duplicate()
	version += 1
	return true


## Woda wokol gracza x dla kolegi w sieci: objetosci w bajtach (VOL_STEP na jednostke), spakowane.
func pack_around(x: float) -> Dictionary:
	_join()
	var ch := floori((x - origin.x) / (cell * CHUNK_COLS))
	var i0 := clampi((ch - 1) * CHUNK_COLS, 0, cols)
	var i1 := clampi((ch + 2) * CHUNK_COLS, 0, cols)
	var part := PackedFloat32Array()
	for j in rows:
		part.append_array(_v.slice(j * cols + i0, j * cols + i1))
	var raw := PackedByteArray()
	raw.resize(part.size())
	for k in part.size():
		if part[k] > 0.0:
			raw[k] = clampi(int(part[k] * VOL_STEP + 0.5), 1, 255)
	return {"a": i0, "b": i1, "v": raw.compress(FileAccess.COMPRESSION_ZSTD)}


const VOL_STEP := 160.0


## Poprawka od gospodarza. Komorki zgodne co do kroku zostaja, zeby tafla nie drgala.
func unpack(part: Dictionary) -> void:
	_join()
	var i0 := int(part.a)
	var i1 := int(part.b)
	var w := i1 - i0
	if i0 < 0 or i1 > cols or w <= 0:
		return
	var raw := (part.v as PackedByteArray).decompress(w * rows, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != w * rows:
		return
	_show_stale = true
	var off := 2.0 / VOL_STEP
	for k in raw.size():
		var id := (k / w) * cols + i0 + k % w
		var want := raw[k] / VOL_STEP
		if absf(_v[id] - want) > off and _solid[id] == AIR:
			_v[id] = want
	version += 1


func follow_rain(left: float, rate: float) -> void:
	_rain_left = left
	_rain_rate = rate


## Do renderera: objetosci calej siatki jako tekstura R32F (kopiuje silnik, bez petli w skrypcie).
func volume_bytes() -> PackedByteArray:
	if _task >= 0:
		return _snap_show.to_byte_array()
	return (_v if _show_stale else _show).to_byte_array()


## Do renderera: G = skala (255), B = gestosc terenu w rogu (128 = 0, 8 na jednostke). Kolumny [i0, i1), RGBA8.
func write_ground_bytes(bytes: PackedByteArray, i0: int, i1: int) -> void:
	for j in rows:
		var row := j * cols
		for i in range(i0, i1):
			var id := row + i
			var b := id * 4
			bytes[b + 1] = 0 if _solid[id] == AIR else 255
			bytes[b + 2] = clampi(int(_dens[id] * 8.0 + 128.0), 0, 255)
			bytes[b + 3] = 255


## Ulamek czasu do nastepnego kroku (renderer plynnie przechodzi miedzy stanami).
func tick_fraction() -> float:
	var t := _since_step + Engine.get_physics_interpolation_fraction() * get_physics_process_delta_time()
	return clampf(t * float(Tuning.feel.water_hz), 0.0, 1.0)
