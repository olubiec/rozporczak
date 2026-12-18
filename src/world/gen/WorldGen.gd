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
const CACHE_LIMIT := 400

var world_seed: int = 1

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
var _stalk_cache := {}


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


## Material wg wysokosci z falujaca granica. Ten sam wzor jest w organic_moss_world.gdshader.
static func biome_at(x: float, y: float) -> int:
	var w := y + 22.0 * sin(x * 0.0113 + 1.7) + 11.0 * sin(x * 0.0371 + 0.4) + 7.0 * sin(x * 0.0097 + y * 0.021)
	if w < CANOPY_Y:
		return 0
	if w < THICKET_END_Y:
		return 1
	if w < SUBSTRATE_Y:
		return 2
	return 3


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
		d = maxf(d, y - floor_y(x))
		d = maxf(d, _stalks(x, y))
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
	return best
