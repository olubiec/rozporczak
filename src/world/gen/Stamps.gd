class_name Stamps
extends RefCounted
## Stemple (SPEC §10, W7): autorskie komory beczulek i Zrodlo, nadpisujace szum generatora.
## Wszystko liczone na siatce probek 8 px, wiec szwy chunkow i woda widza to samo.
##   komora 1: plytka, sucha miska z kwarcu z torfowym deklem (kopalnym od poczatku),
##   komora 2 i 3: szczelna skorupa z filcu, niekopalna bez nagrody &"felt" (Kropla),
##   Zrodlo: kwarcowa rura nad kamieniem rosy, zatkana filcem; rynny idace z jej wylotu.

const CELL := 8.0
const AIR_D := -8.0
const SOLID_D := 8.0


class Chamber:
	var id := 1
	var center := Vector2.ZERO
	var half := Vector2.ZERO
	var shell := 16.0
	var outer := Rect2()

	## Obrys z naroslami; `outer` zostaje gola skorupa (od niej liczy sie pokrywa i Zrodlo).
	var reach := Rect2()

	## > 0 wewnatrz komory, odleglosc do sciany wewnetrznej (px). Kopula z plaska podloga, nie pudelko:
	## gorne rogi maja duzy promien, dolne maly.
	func hole(x: float, y: float) -> float:
		var W: WorldTuning = Tuning.world
		var r := minf(W.chamber_dome_px if y < center.y else W.chamber_foot_px, minf(half.x, half.y * 2.0))
		# promien wiekszy niz pol wysokosci: srodek luku lezy pod osia komory
		var top := y < center.y - half.y + r
		if not top:
			r = minf(W.chamber_foot_px, r)
		var q := Vector2(absf(x - center.x) - half.x, absf(y - center.y) - half.y) + Vector2.ONE * r
		return r - (Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0))

	## Grubosc skorupy w tym kierunku: nigdy ciensza niz `shell`, na bokach i od spodu guzowata.
	func rind(x: float, y: float) -> float:
		var W: WorldTuning = Tuning.world
		var a := atan2((y - center.y) * half.x / half.y, x - center.x)
		var lump := 0.5 + 0.3 * sin(a * 3.0 + id * 1.7) + 0.2 * sin(a * 7.0 + id * 2.9)
		return shell + W.chamber_lump_px * lump * clampf((y - outer.position.y) / shell - 1.0, 0.0, 1.0)

	## Punkt na podlodze komory (tam spi beczulka).
	func floor_point() -> Vector2:
		return center + Vector2(0.0, half.y)


var chambers: Array[Chamber] = []
## Os rury (x) i rzad podlogi rynien (y), w pikselach na siatce probek.
var source := Vector2.ZERO
var _source_bounds := Rect2()
var _halo := 32.0
var _left := 11
var _right := 8


static func build(gen: WorldGen, spawn: Vector2) -> Stamps:
	var W: WorldTuning = Tuning.world
	var s := Stamps.new()
	s._halo = W.stamp_halo_px
	for id in [1, 2, 3]:
		var c := Chamber.new()
		c.id = id
		c.half = W.chamber3_half if id == 3 else W.chamber_half
		c.shell = W.chamber_shell_px
		var x := spawn.x + W.tun_offsets[id - 1].x
		x = _snap(clampf(x, WorldGen.X_MIN + 200.0, WorldGen.X_MAX - 280.0))
		var top := 0.0
		for dx in range(-int(c.half.x + c.shell), int(c.half.x + c.shell) + 1, 8):
			top = maxf(top, gen.surface(x + dx))
		var y := W.chamber3_y
		if id == 1:
			y = top + W.chamber1_cover_px + c.shell + c.half.y
		elif id == 2:
			y = clampf(top + W.chamber2_depth_px, W.chamber2_y_min, W.chamber2_y_max)
		c.center = Vector2(x, _snap(y))
		var ext := c.half + Vector2.ONE * c.shell
		c.outer = Rect2(c.center - ext, ext * 2.0)
		c.reach = c.outer.grow_individual(W.chamber_lump_px, 0.0, W.chamber_lump_px, W.chamber_lump_px)
		s.chambers.append(c)
	var three := s.chambers[2]
	s.source = Vector2(three.center.x + _snap(W.source_offset_px), three.outer.position.y)
	s._left = roundi(W.source_offset_px / CELL) + 1
	s._right = roundi(W.source_gutter_right_px / CELL)
	s._source_bounds = Rect2(s.source + Vector2(-(s._left + 2), -3) * CELL, Vector2(s._left + s._right + 4, 10) * CELL)
	return s


static func _snap(v: float) -> float:
	return roundf(v / CELL) * CELL


static func is_source_open() -> bool:
	return GameState.deed_count(&"source_unclogged") > 0


## Probki filcowego czopa (prostokat na siatce, z brzegami).
func plug_rect() -> Rect2:
	return Rect2(source + Vector2(-CELL, 0.0), Vector2(2.0 * CELL, 2.0 * CELL))


## Wylot Zrodla: komorka wody na dnie rury.
func source_outlet() -> Vector2:
	return source + Vector2(CELL * 0.5, 5.5 * CELL)


## Rola probki w strukturze Zrodla: -1 = powietrze, MAT_* = lity, -2 = nie dotyczy.
func _source_cell(x: float, y: float) -> int:
	if not _source_bounds.has_point(Vector2(x, y)):
		return -2
	var i := roundi((x - source.x) / CELL)
	var j := roundi((y - source.y) / CELL)
	if absi(i) <= 1 and j >= 0 and j <= 2:
		return -1 if is_source_open() else WorldGen.MAT_FELT
	if (absi(i) <= 1 and j >= -2 and j <= 5) or (i >= -_left and i <= _right and j >= -2 and j <= -1):
		return -1
	if absi(i) <= 3 and j >= 0 and j <= 7:
		return WorldGen.MAT_QUARTZ
	if j >= -3 and j <= 1:
		if i < -_left and i >= -_left - 2:
			return WorldGen.MAT_QUARTZ
		# prawy koniec to torfowa zastawka: mozna ja przebic i puscic wode dalej
		if i > _right and i <= _right + 2:
			return WorldGen.MAT_SOFT
		if j >= 0 and i >= -_left and i <= _right:
			return WorldGen.MAT_QUARTZ
	return -2


func density(x: float, y: float, base: float) -> float:
	for c in chambers:
		if x < c.reach.position.x or x > c.reach.end.x or y < c.reach.position.y or y > c.reach.end.y:
			continue
		var h := c.hole(x, y)
		if h > 0.0:
			return maxf(-h, AIR_D)
		var rind := c.rind(x, y)
		if h >= -rind:
			# +1: brzegowe probki tez sa lite, wiec skorupa ma pelne 2 komorki
			return minf(1.0 - h, maxf(rind + h + 1.0, base))
	var k := _source_cell(x, y)
	if k == -2:
		return base
	return AIR_D if k == -1 else SOLID_D


func material(x: float, y: float, base: int) -> int:
	var p := Vector2(x, y)
	for c in chambers:
		if x >= c.reach.position.x and x <= c.reach.end.x and y >= c.reach.position.y and y <= c.reach.end.y \
				and c.hole(x, y) >= -c.rind(x, y):
			if c.id != 1:
				return WorldGen.MAT_FELT
			# komora 1: torfowy dekiel na gorze, reszta to kwarcowa miska
			var lid := absf(x - c.center.x) <= CELL and y < c.center.y - c.half.y + 1.0
			return WorldGen.MAT_SOFT if lid else WorldGen.MAT_QUARTZ
	var k := _source_cell(x, y)
	if k >= 0:
		return k
	# otulina: ziarna sieci nie zamykaja dojscia do stempli
	if base == WorldGen.MAT_QUARTZ and p.x > WorldGen.X_MIN + 64.0 and p.x < WorldGen.X_MAX - 64.0:
		for c in chambers:
			if c.outer.grow(_halo).has_point(p):
				return WorldGen.MAT_SOFT
		if _source_bounds.grow(_halo).has_point(p):
			return WorldGen.MAT_SOFT
	return base


## Zapieczetowana komora (albo czop Zrodla) w punkcie: pedzel nie rusza tych probek.
func sealed(p: Vector2) -> bool:
	return seal_hit(p, 0.0) != 0


## 0 = wolne; 2 / 3 = skorupa komory; 4 = czop Zrodla.
func seal_hit(p: Vector2, radius: float) -> int:
	if not GameState.has_boon(&"felt"):
		for c in chambers:
			if c.id != 1 and _near(c.reach, p, radius):
				return c.id
	if not is_source_open() and _near(plug_rect(), p, radius):
		return 4
	return 0


static func _near(r: Rect2, p: Vector2, radius: float) -> bool:
	var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
	return q.distance_to(p) <= radius + 0.01


## Czy prostokat zachodzi na ktorys stempel (generator nie stawia tam wody, zrodel ani przedmiotow).
func overlaps(r: Rect2) -> bool:
	for c in chambers:
		if c.reach.intersects(r):
			return true
	return _source_bounds.intersects(r)


## Caly obszar stempli (do migracji starych zapisow).
func covers(p: Vector2, margin: float = 0.0) -> bool:
	return overlaps(Rect2(p, Vector2.ZERO).grow(margin + 0.5))
