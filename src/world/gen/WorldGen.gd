class_name WorldGen
extends RefCounted
## Nieskonczony swiat kepki mchu z jednego seeda (jak w Minecrafcie).
## Swiat jest nieskonczony w poziomie, w pionie ma 760 px (Korona / Gestwina / Podloze).
## Cala geometria to funkcja density(x, y): > 0 = lita masa, < 0 = powietrze. Nic nie jest zapisane:
## ten sam seed zawsze daje ten sam swiat, a chunki mozna generowac w dowolnej kolejnosci.
##
## Z czego sklada sie pole gestosci:
##   1. wzgorza mchu: powierzchnia z 3 oktaw szumu 1D, zbocza lagodne (chodliwe do ~45 stopni)
##   2. zaglebienia i nawisy: szum 2D zniekształca brzeg, wiec nic nie jest gladka krzywa
##   3. jaskinie: tunely (|szum| < r), komory w Podlozu, wejscia tylko tam, gdzie pozwala szum
##   4. glazy: bloby w jaskiniach (kwarc i zbity torf)
##   5. lodygi z liscmi: wysokie pedy, a liscie zwisaja jak dachy nad ziemia (miejsce na norki)
##   6. litosc dna swiata

const WORLD_H := 760.0
const CANOPY_Y := 235.0
const THICKET_END_Y := 455.0
const SUBSTRATE_Y := 515.0
const STALK_CELL := 150.0
const PASSAGE_CELL := 320.0
const CACHE_LIMIT := 400
## Skonczona kepka: chunki CHUNK_MIN..CHUNK_MAX, na brzegach niezniszczalne ziarna kwarcu.
const CHUNK_MIN := -6
const CHUNK_MAX := 5
const X_MIN := CHUNK_MIN * 256.0
const X_MAX := (CHUNK_MAX + 1) * 256.0
const EDGE_WALL := 44.0
## Materialy terenu (twardosc i rodzaj). Pedzel kopie tylko do swojego progu.
enum { MAT_SOFT = 0, MAT_FELT = 1, MAT_QUARTZ = 2, MAT_MOSS = 3, MAT_THICKET = 4 }


static func is_soft_mat(m: int) -> bool:
	return m == MAT_SOFT or m == MAT_MOSS or m == MAT_THICKET


static func can_dig(mat: int, max_mat: int) -> bool:
	return is_soft_mat(mat) or (mat == MAT_FELT and max_mat >= MAT_FELT)

var world_seed: int = 1
var spawn_overhang_pos: Vector2 = Vector2.INF
var forced_spawn_passage: Dictionary = {}

var _n_s1: FastNoiseLite
var _n_s2: FastNoiseLite
var _n_s3: FastNoiseLite
var _n_blob: FastNoiseLite
var _n_cave: FastNoiseLite
var _n_cave_w: FastNoiseLite
var _n_cav: FastNoiseLite
var _n_ent: FastNoiseLite
var _n_bould: FastNoiseLite
var _n_floor: FastNoiseLite
var _n_felt: FastNoiseLite
var _n_felt_w: FastNoiseLite
var _n_quartz: FastNoiseLite
var _stalk_cache := {}
var _passage_cache := {}


func _init(p_seed: int = 1) -> void:
	world_seed = p_seed
	_n_s1 = _mk(1, 0.0011)
	_n_s2 = _mk(2, 0.0042)
	_n_s3 = _mk(3, 0.013)
	_n_blob = _mk(4, 0.011)
	_n_cave = _mk(5, 0.0065)
	_n_cave_w = _mk(6, 0.006)
	_n_cav = _mk(7, 0.0042)
	_n_ent = _mk(8, 0.0035)
	_n_bould = _mk(9, 0.02)
	_n_floor = _mk(10, 0.012)
	_n_felt = _mk(11, 0.009)
	_n_felt_w = _mk(12, 0.021)
	_n_quartz = _mk(13, 0.026)


func _mk(offset: int, freq: float) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_type = FastNoiseLite.FRACTAL_NONE
	n.seed = int(hash2(world_seed, offset, 77) & 0x7fffffff)
	n.frequency = freq
	return n


# --------------------------------------------------------------------------------------
# Hashe (deterministyczne, niezalezne od kolejnosci wywolan)
# --------------------------------------------------------------------------------------

static func hash2(a: int, b: int, s: int) -> int:
	var h := (a * 73856093) ^ (b * 19349663) ^ (s * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return absi(h) & 0x7fffffff


static func hf(a: int, b: int, s: int) -> float:
	return float(hash2(a, b, s) % 100003) / 100003.0


## Strefa (swiatlo/klimat) wg wysokosci z poszarpana granica: 0 Korona, 1 Gestwina, 3 Podloze.
## Pas ryzoidow (2) nie jest juz strefa, tylko materialem (filc) — patrz material_at.
## Ten sam wzor jest w organic_moss_world.gdshader (world_biome).
static func biome_at(x: float, y: float) -> int:
	var w := y + 30.0 * sin(x * 0.0113 + 1.7) + 16.0 * sin(x * 0.0371 + 0.4) + 12.0 * sin(x * 0.0097 + y * 0.021)
	if w < CANOPY_Y:
		return 0
	if w < (THICKET_END_Y + SUBSTRATE_Y) * 0.5:
		return 1
	return 3


## Twardosc terenu w punkcie (tylko tam, gdzie density > 0 ma to znaczenie).
## Kwarc: brzegi kepki, glazy w glebi, rozsiane ziarna. Filc: zyly z szumu, glebiej czestsze.
func material_at(x: float, y: float, s: float) -> int:
	if _edge_wall(x, y) > -6.0:
		return MAT_QUARTZ
	var depth := y - s
	if depth > 24.0 and _n_quartz.get_noise_2d(x, y) > 0.63:
		return MAT_QUARTZ
	# glazy w glebi: polowa to kwarc, polowa zbity (miekki) torf
	if y > 470.0 and _n_bould.get_noise_2d(x, y) > 0.47 and _n_cav.get_noise_2d(x * 0.37 + 900.0, y * 0.37) > -0.05:
		return MAT_QUARTZ
	if depth < 22.0:
		return _soft_for_pos(x, y)
	if spawn_overhang_pos != Vector2.INF and absf(x - spawn_overhang_pos.x) < 70.0 and depth < 90.0:
		return _soft_for_pos(x, y)
	var t := clampf((depth - 30.0) / 380.0, 0.0, 1.0)
	var f := _n_felt.get_noise_2d(x * 0.8 + _n_felt_w.get_noise_2d(x, y) * 40.0, y * 1.3)
	if f > lerpf(0.42, 0.08, t):
		return MAT_FELT
	return _soft_for_pos(x, y)


func _soft_for_pos(x: float, y: float) -> int:
	var bm := biome_at(x, y)
	if bm == 0:
		return MAT_MOSS
	if bm == 1:
		return MAT_THICKET
	return MAT_SOFT


## > 0 wewnatrz sciany brzegowej kepki.
func _edge_wall(x: float, y: float) -> float:
	var wob := _n_s2.get_noise_1d(y * 2.7 + 500.0) * 14.0
	return maxf(X_MIN + EDGE_WALL + wob - x, x - (X_MAX - EDGE_WALL - wob))


func in_bounds(x: float) -> bool:
	return x >= X_MIN and x <= X_MAX


# --------------------------------------------------------------------------------------
# Powierzchnia, gestosc
# --------------------------------------------------------------------------------------

func surface(x: float) -> float:
	return 252.0 + _n_s1.get_noise_1d(x) * 140.0 + _n_s2.get_noise_1d(x) * 26.0 + _n_s3.get_noise_1d(x) * 4.0


func floor_y(x: float) -> float:
	return 735.0 - _n_floor.get_noise_1d(x) * 9.0


## s = surface(x), podane z zewnatrz, bo chunk liczy je raz na kolumne.
func density(x: float, y: float, s: float) -> float:
	if y >= WORLD_H - 2.0:
		return 60.0
	var depth := y - s
	var d := depth
	if y > s - 460.0:
		d += _n_blob.get_noise_2d(x, y) * 8.0
		if depth > 6.0:
			var air := _cave_air(x, y, depth)
			if air > -60.0:
				d = minf(d, -air)
		if y > 470.0:
			# glazy kwarcu / zbity torf: organiczne bloby w jaskiniach
			var b := _n_bould.get_noise_2d(x, y)
			if b > 0.5:
				d = maxf(d, (b - 0.5) * 70.0)
		if depth > 24.0:
			# rozsiane ziarna kwarcu: niezniszczalne glazy w kazdej strefie
			var q := _n_quartz.get_noise_2d(x, y)
			if q > 0.67:
				d = maxf(d, (q - 0.67) * 200.0)
		var corr := _corridor_air(x, y, s)
		if corr > 0.0:
			d = minf(d, -corr)
		var pass_air := _passage_air(x, y)
		if pass_air > 0.0:
			d = minf(d, -pass_air)
		d = maxf(d, y - floor_y(x))
		d = maxf(d, _stalks(x, y))
	if spawn_overhang_pos != Vector2.INF:
		var dx := x - spawn_overhang_pos.x
		if absf(dx) < 46.0:
			var t := clampf(absf(dx) / 42.0, 0.0, 1.0)
			var arch_cy := spawn_overhang_pos.y - 36.0 + t * t * 7.0
			var arch_r := 5.5 * (1.0 - 0.35 * t * t)
			var arch_d := arch_r - absf(y - arch_cy) - maxf(0.0, absf(dx) - 40.0)
			d = maxf(d, arch_d)
	var wall := _edge_wall(x, y)
	if wall > -20.0:
		d = maxf(d, wall * 1.6)
	return d


func _cave_air(x: float, y: float, depth: float) -> float:
	var w := absf(_n_cave.get_noise_2d(x, y * 1.5))
	# tunele tylko w "zyznych" regionach, reszta to lita masa
	var region := smoothstep(-0.05, 0.4, _n_cave_w.get_noise_2d(x * 0.8, y * 1.2))
	var r := 0.08 + 0.2 * region
	if region <= 0.0:
		r = 0.0
	var open := clampf((depth - 16.0) / 55.0, 0.0, 1.0)
	var ent := smoothstep(0.50, 0.72, _n_ent.get_noise_1d(x))
	open = maxf(open, ent * clampf(depth / 12.0, 0.0, 1.0))
	var air := (r * open - w) * 80.0
	if y > 430.0:
		var c := _n_cav.get_noise_2d(x, y)
		if c > 0.5:
			air = maxf(air, (c - 0.5) * 170.0 - (1.0 - clampf((y - 430.0) / 70.0, 0.0, 1.0)) * 70.0)
	return air


# --------------------------------------------------------------------------------------
# Guaranteed underground corridors, walkable ramps & vertical water shafts
# --------------------------------------------------------------------------------------

func upper_corridor_y(x: float) -> float:
	var s := surface(x)
	return clampf(maxf(s + 90.0, 430.0 + _n_cave.get_noise_1d(x * 0.35) * 55.0), 390.0, 505.0)


func lower_corridor_y(x: float) -> float:
	return clampf(595.0 + _n_cav.get_noise_1d(x * 0.3) * 55.0, 535.0, 665.0)


func _corridor_air(x: float, y: float, s: float) -> float:
	var air := -1.0
	if y > s + 55.0:
		var yu := upper_corridor_y(x)
		var r_u := 15.0 + 4.0 * sin(x * 0.017)
		air = maxf(air, (r_u - absf(y - yu)) * 2.2)
	var yl := lower_corridor_y(x)
	var r_l := 17.0 + 5.0 * cos(x * 0.013)
	air = maxf(air, (r_l - absf(y - yl)) * 2.2)
	return air


func _make_passage(x_top: float, is_shaft: bool, seed_key: int) -> Dictionary:
	var y_start := surface(x_top) - (14.0 if is_shaft else 18.0)
	var pts := PackedVector2Array()
	var radius := 15.0
	var chamber_r := 0.0
	var steps := 9
	if is_shaft:
		var y_end := lower_corridor_y(x_top)
		var phase := hf(seed_key, 7, 707) * TAU
		for i in range(steps + 1):
			var t := float(i) / float(steps)
			var px := x_top + sin(t * TAU + phase) * 9.0
			var py := lerpf(y_start, y_end, t)
			pts.append(Vector2(px, py))
		radius = lerpf(13.0, 16.0, hf(seed_key, 8, 708))
		chamber_r = 28.0
	else:
		var dir := 1.0 if hf(seed_key, 4, 704) < 0.5 else -1.0
		var y_end_est := upper_corridor_y(x_top + dir * 200.0)
		var dy := maxf(90.0, y_end_est - y_start)
		var dx_total := dy * lerpf(1.25, 1.55, hf(seed_key, 5, 705)) * dir
		var x_end := x_top + dx_total
		var y_end := upper_corridor_y(x_end)
		for i in range(steps + 1):
			var t := float(i) / float(steps)
			var px := lerpf(x_top, x_end, t) + sin(t * TAU) * 10.0
			var py := lerpf(y_start, y_end, t)
			pts.append(Vector2(px, py))
		radius = lerpf(16.0, 19.0, hf(seed_key, 6, 706))

	var pad := maxf(radius, chamber_r) + 4.0
	var minx := pts[0].x
	var maxx := pts[0].x
	var miny := pts[0].y
	var maxy := pts[0].y
	for p in pts:
		minx = minf(minx, p.x)
		maxx = maxf(maxx, p.x)
		miny = minf(miny, p.y)
		maxy = maxf(maxy, p.y)
	return {
		"type": "shaft" if is_shaft else "ramp",
		"x_top": x_top,
		"pts": pts,
		"radius": radius,
		"chamber_r": chamber_r,
		"minx": minx - pad,
		"maxx": maxx + pad,
		"miny": miny - pad,
		"maxy": maxy + pad,
	}


func passages_in_cell(ci: int) -> Array:
	if _passage_cache.has(ci):
		return _passage_cache[ci]
	if _passage_cache.size() > CACHE_LIMIT:
		_passage_cache.clear()
	var out: Array = []
	var x_top := (float(ci) + 0.18 + 0.64 * hf(ci, 1, 701)) * PASSAGE_CELL
	if spawn_overhang_pos == Vector2.INF or absf(x_top - spawn_overhang_pos.x) >= 110.0:
		var is_shaft := ((ci + (world_seed & 1)) & 1) == 1
		out.append(_make_passage(x_top, is_shaft, ci))
	_passage_cache[ci] = out
	return out


func passages_in_chunk(cx: int) -> Array:
	var x0 := float(cx) * 256.0
	var x1 := x0 + 256.0
	var c_min := int(floorf((x0 - 40.0) / PASSAGE_CELL)) - 1
	var c_max := int(floorf((x1 + 40.0) / PASSAGE_CELL)) + 1
	var out: Array = []
	for ci in range(c_min, c_max + 1):
		for p in passages_in_cell(ci):
			var xt: float = float(p["x_top"])
			if xt >= x0 and xt < x1:
				out.append(p)
	if not forced_spawn_passage.is_empty():
		var fxt: float = float(forced_spawn_passage["x_top"])
		if fxt >= x0 and fxt < x1:
			out.append(forced_spawn_passage)
	return out


func _eval_single_passage_air(p: Dictionary, x: float, y: float) -> float:
	if x < float(p["minx"]) or x > float(p["maxx"]) or y < float(p["miny"]) or y > float(p["maxy"]):
		return -1.0
	var pts: PackedVector2Array = p["pts"]
	var pt := Vector2(x, y)
	var min_d := 1e9
	for si in range(pts.size() - 1):
		var a := pts[si]
		var ab := pts[si + 1] - a
		var len_sq := ab.length_squared()
		var t := clampf((pt - a).dot(ab) / len_sq, 0.0, 1.0) if len_sq > 0.0001 else 0.0
		var d := pt.distance_to(a + ab * t)
		if d < min_d:
			min_d = d
	var best := (float(p["radius"]) - min_d) * 2.5
	var cr := float(p["chamber_r"])
	if cr > 0.0:
		var end_pt := pts[pts.size() - 1]
		best = maxf(best, (cr - pt.distance_to(end_pt)) * 2.5)
	return best


func _passage_air(x: float, y: float) -> float:
	var best := -1.0
	var ci0 := int(floorf(x / PASSAGE_CELL))
	for ci in range(ci0 - 1, ci0 + 2):
		for p in passages_in_cell(ci):
			best = maxf(best, _eval_single_passage_air(p, x, y))
	if not forced_spawn_passage.is_empty():
		best = maxf(best, _eval_single_passage_air(forced_spawn_passage, x, y))
	return best


# --------------------------------------------------------------------------------------
# Lodygi z liscmi
# --------------------------------------------------------------------------------------

func stalks_in_cell(ci: int) -> Array:
	if _stalk_cache.has(ci):
		return _stalk_cache[ci]
	if _stalk_cache.size() > CACHE_LIMIT:
		_stalk_cache.clear()
	var out: Array = []
	if hf(ci, 0, 11) < 0.66:
		var xc := (float(ci) + 0.15 + 0.7 * hf(ci, 1, 12)) * STALK_CELL
		var base_y := surface(xc) + 16.0
		var top := maxf(base_y - (95.0 + 190.0 * hf(ci, 2, 13)), 34.0)
		if base_y - top > 50.0:
			var st := {
				"xc": xc, "base": base_y, "top": top,
				"bend": (hf(ci, 3, 14) - 0.5) * 80.0,
				"r0": 5.5 + 5.5 * hf(ci, 4, 15),
				"leaves": [],
			}
			var nl := 1 + int(hf(ci, 5, 16) * 3.0)
			for k in range(nl):
				var u := 0.18 + 0.62 * hf(ci, 20 + k, 17)
				var py: float = lerpf(base_y, top, u)
				var px := _stalk_x(st, py)
				var side := 1.0 if hf(ci, 30 + k, 18) < 0.5 else -1.0
				var ang := deg_to_rad(24.0 + 20.0 * hf(ci, 40 + k, 19))
				var q := Vector2.ZERO
				var found := false
				var length := 26.0
				while length < 175.0:
					q = Vector2(px + side * cos(ang) * length, py + sin(ang) * length)
					if q.y >= surface(q.x) - 44.0:
						found = true
						break
					length += 4.0
				if not found:
					continue
				var rmax := 4.6 + 3.6 * hf(ci, 50 + k, 20)
				var p := Vector2(px, py)
				var chord := q - p
				var ctrl := p + chord * 0.5 + Vector2(-chord.y, chord.x).normalized() * (-side) * chord.length() * (0.16 + 0.2 * hf(ci, 60 + k, 21))
				var pts := PackedVector2Array()
				for bi in range(6):
					var bt := float(bi) / 5.0
					pts.append(p.lerp(ctrl, bt).lerp(ctrl.lerp(q, bt), bt))
				# liscie sa dachami (nie rampami): pod calym liściem musi zostac przejscie dla niesporczaka
				var clear := true
				for cp in pts:
					if cp.y + rmax * 1.3 + 4.0 > surface(cp.x) - 26.0:
						clear = false
						break
				if not clear:
					continue
				(st["leaves"] as Array).append({
					"pts": pts, "rmax": rmax,
					"minx": minf(minf(p.x, q.x), ctrl.x) - rmax - 4.0, "maxx": maxf(maxf(p.x, q.x), ctrl.x) + rmax + 4.0,
					"miny": minf(minf(p.y, q.y), ctrl.y) - rmax - 4.0, "maxy": maxf(maxf(p.y, q.y), ctrl.y) + rmax + 4.0,
				})
			out.append(st)
	_stalk_cache[ci] = out
	return out


func _stalk_x(st: Dictionary, y: float) -> float:
	var t := clampf((float(st["base"]) - y) / maxf(1.0, float(st["base"]) - float(st["top"])), 0.0, 1.0)
	return float(st["xc"]) + float(st["bend"]) * t * t


## Pnie nie maja kolizji (niesporczak nie skacze, wiec pion w poprzek drogi zablokowalby swiat),
## za to rysujemy je w siatce. Kolizje maja tylko liscie: rampy od ziemi do pnia i dachy nad norkami.
func trunk_density(x: float, y: float) -> float:
	var best := -99.0
	var ci0 := int(floorf(x / STALK_CELL))
	for ci in range(ci0 - 1, ci0 + 2):
		for st in stalks_in_cell(ci):
			if y > float(st["base"]) + 20.0:
				continue
			var top: float = st["top"]
			var t := clampf((float(st["base"]) - y) / maxf(1.0, float(st["base"]) - top), 0.0, 1.0)
			var r: float = float(st["r0"]) * (1.0 - 0.55 * t) + 1.3
			var dx := absf(x - _stalk_x(st, y))
			var f: float
			if y < top:
				f = r - Vector2(dx, top - y).length()
			else:
				f = r - dx
			best = maxf(best, f)
	return best


func _stalks(x: float, y: float) -> float:
	var best := -99.0
	var ci0 := int(floorf(x / STALK_CELL))
	for ci in range(ci0 - 1, ci0 + 2):
		for st in stalks_in_cell(ci):
			for lf in st["leaves"]:
				if x < float(lf["minx"]) or x > float(lf["maxx"]) or y < float(lf["miny"]) or y > float(lf["maxy"]):
					continue
				var pts: PackedVector2Array = lf["pts"]
				var pt := Vector2(x, y)
				var dist := 1e9
				var u := 0.0
				for si in range(pts.size() - 1):
					var ab := pts[si + 1] - pts[si]
					var us := clampf((pt - pts[si]).dot(ab) / ab.length_squared(), 0.0, 1.0)
					var ds := (pt - (pts[si] + ab * us)).length()
					if ds < dist:
						dist = ds
						u = (float(si) + us) / float(pts.size() - 1)
				var rad := lerpf(float(lf["rmax"]), 1.4, u) * (1.0 + 0.3 * sin(u * PI))
				best = maxf(best, rad - dist)
	return best


# --------------------------------------------------------------------------------------
# Zapytania punktowe (rozmieszczanie obiektow)
# --------------------------------------------------------------------------------------

func is_solid(x: float, y: float) -> bool:
	return density(x, y, surface(x)) > 0.0


## Pierwsza lita komorka w dol od y0 (krok 3 px). Zwraca y powierzchni albo -1.
func floor_below(x: float, y0: float, y1: float = 748.0) -> float:
	var s := surface(x)
	var y := y0
	var prev_air := not (density(x, y, s) > 0.0)
	if not prev_air:
		return -1.0
	while y < y1:
		y += 3.0
		if density(x, y, s) > 0.0:
			return y - 1.5
	return -1.0


func ceiling_above(x: float, y0: float, max_up: float = 120.0) -> float:
	var s := surface(x)
	var y := y0
	while y > y0 - max_up:
		y -= 3.0
		if density(x, y, s) > 0.0:
			return y + 1.5
	return -1.0


## Wygodne miejsce startu: nisko nachylona dolina blisko x = 0.
func find_spawn() -> Vector2:
	var best := Vector2(0.0, surface(0.0) - 24.0)
	var best_score := 1e9
	for i in range(-12, 13):
		var x := float(i) * 24.0
		var s := surface(x)
		var slope := absf(surface(x + 20.0) - surface(x - 20.0)) / 40.0
		var score := slope * 200.0 + absf(x) * 0.05 + absf(s - 330.0) * 0.2
		if score < best_score and not is_solid(x, s - 26.0):
			best_score = score
			best = Vector2(x, s - 24.0)
	var fy := floor_below(best.x, best.y)
	if fy > 0.0:
		best.y = fy - 14.0
	spawn_overhang_pos = Vector2(best.x, fy if fy > 0.0 else best.y + 14.0)
	_passage_cache.clear()
	forced_spawn_passage = {}
	var has_near_passage := false
	var ci0 := int(floorf(best.x / PASSAGE_CELL))
	for ci in range(ci0 - 2, ci0 + 3):
		for p in passages_in_cell(ci):
			var dist := absf(float(p["x_top"]) - best.x)
			if dist >= 180.0 and dist <= 320.0:
				has_near_passage = true
				break
		if has_near_passage:
			break
	if not has_near_passage:
		var is_shaft := (world_seed & 1) == 0
		forced_spawn_passage = _make_passage(best.x + 230.0, is_shaft, 99991)
	return best
