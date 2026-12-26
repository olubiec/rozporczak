class_name MoltState
extends PlayerState
## Linienie (_archiwum/plany/MOLT_ANIMATION.md): zacisze -> sztywnienie -> pekniecie -> wychodzenie ->
## oskorek opada -> otrzasniecie. Sterowanie zablokowane; po pierwszym razie mozna pominac,
## trzymajac interakcje. Cecha i jaja sa juz policzone w GameState, wiec pominiecie nic nie zmienia.

enum Step { HUSH, STIFFEN, CRACK, EMERGE, SETTLE, SHAKE }

const ROMAN := ["", "I", "II", "III", "IV", "V"]

var step := Step.HUSH
var _t := 0.0
var _skip_t := 0.0
var _trait: StringName = &""
var _level := 1
var _skin: Exuvia
var _dir := 1.0
var _zoom := Vector2.ONE
var _pairs := 0
var _walk := 0.0


func enter(msg: Dictionary = {}) -> void:
	step = Step.HUSH
	_t = 0.0
	_skip_t = 0.0
	_pairs = 0
	_trait = msg.get("trait", &"")
	_level = int(msg.get("level", 1))
	_dir = -1.0 if player.facing_left else 1.0
	# wychodzi tam, gdzie jest miejsce i podloga: stara skora ma zostac za nim, a on nie moze spasc z progu
	_walk = _room(_dir)
	if _walk < Tuning.feel.molt_crawl_px and _room(-_dir) > _walk:
		_dir = -_dir
		_walk = _room(_dir)
		player.set_facing_vector(Vector2(_dir, 0.0))
	player.velocity = Vector2.ZERO
	player.play_anim(&"idle")
	if player.smooth_camera != null:
		_zoom = player.smooth_camera.zoom
	# fraza sting_molt (MusicDirector na sygnale molted) zastepuje tony
	if not MusicDirector.has_sting(&"sting_molt"):
		Juice.tone(0.6, -14.0)


func exit() -> void:
	player.visual_root.position.x = 0.0
	if player.rig != null:
		player.rig.modulate = Color.WHITE
		player.rig.set_curl_target(0.0)
	if player.smooth_camera != null:
		player.smooth_camera.zoom = _zoom
	if is_instance_valid(_skin):
		_skin.queue_free()
	_skin = null


func _length(s: Step) -> float:
	var F: FeelTuning = Tuning.feel
	return [F.molt_hush_s, F.molt_stiffen_s, F.molt_crack_s, F.molt_emerge_s, F.molt_settle_s, F.molt_shake_s][s]


## Ile px w te strone da sie przejsc po podlodze (najwyzej molt_crawl_px). W wodzie podloga niepotrzebna.
func _room(dir: float) -> float:
	var at := player.global_transform
	var got := 0.0
	var step_px := 2.0
	while got < Tuning.feel.molt_crawl_px:
		at.origin.y -= 2.0
		if player.test_move(at, Vector2(dir * step_px, 0.0)):
			break
		at.origin.x += dir * step_px
		var hit := KinematicCollision2D.new()
		# przod ciala tez musi miec na czym stac, stad sprawdzenie wysunietego punktu
		if player.is_in_water():
			at.origin.y += 2.0
		elif player.test_move(at, Vector2(0.0, 8.0), hit) \
				and player.test_move(at.translated(Vector2(dir * 6.0, 0.0)), Vector2(0.0, 9.0)):
			at.origin.y += hit.get_travel().y
		else:
			break
		got += step_px
	return got


## Cala sekwencja w sekundach.
func total_length() -> float:
	var sum := 0.0
	for s in Step.size():
		sum += _length(s)
	return sum


func physics_update(delta: float) -> void:
	# nowe cialo naprawde idzie: wolno rusza, wolno staje
	var ek := clampf(_t / maxf(0.01, Tuning.feel.molt_emerge_s), 0.0, 1.0)
	player.velocity.x = _dir * _walk / Tuning.feel.molt_emerge_s * PI * 0.5 * sin(PI * ek) if step == Step.EMERGE else 0.0
	if not player.is_in_water():
		player.apply_gravity(delta)
	player.move_and_slide()
	player.update_hydration(delta, true)
	_t += delta
	if _can_skip() and player.controls.pressed(&"interact"):
		_skip_t += delta
		if _skip_t >= Tuning.feel.molt_skip_hold_s:
			_finish()
			return
	else:
		_skip_t = 0.0
	var k := clampf(_t / maxf(0.01, _length(step)), 0.0, 1.0)
	var rig := player.rig
	match step:
		Step.HUSH:
			_set_zoom(k)
		Step.STIFFEN:
			# nogi sie podkurczaja, skora matowieje, dreszcze
			player.visual_root.position.x = signf(sin(_t * 46.0)) * k
			if rig != null:
				rig.set_curl_target(0.3 * k)
				rig.modulate = Color.WHITE.lerp(Color(0.8, 0.76, 0.66), k)
		Step.EMERGE:
			# nowe cialo wysuwa sie przodem, para nog po parze
			var pair := int(k * 4.0)
			if pair > _pairs:
				_pairs = pair
				Sfx.play(&"molt_crack", Juice.tone.bind(0.75 + 0.12 * pair, -12.0))
				if rig != null:
					rig.add_squash_impulse(0.35)
		Step.SETTLE:
			if is_instance_valid(_skin):
				_skin.set_sag(k)
				_skin.fade = 1.0 - 0.5 * k
		Step.SHAKE:
			player.visual_root.position.x = signf(sin(_t * 60.0)) * (1.0 - k)
			_set_zoom(1.0 - k)
	if _t >= _length(step):
		_next()


func _set_zoom(k: float) -> void:
	if player.smooth_camera != null:
		player.smooth_camera.zoom = _zoom * lerpf(1.0, Tuning.feel.molt_zoom, k * k * (3.0 - 2.0 * k))


func _can_skip() -> bool:
	return GameState.instar > 2


func _next() -> void:
	_t = 0.0
	var rig := player.rig
	match step:
		Step.HUSH:
			step = Step.STIFFEN
			FeelDirector.rumble(0.2, 0.0, Tuning.feel.molt_stiffen_s)
		Step.STIFFEN:
			step = Step.CRACK
			Juice.hitstop(0.12, 0.08)
			FeelDirector.take_large(true) # linienie jest duze: przebicie tuz po nim nie zatrzesie ekranem
			EventBus.camera_shake.emit(3.0, 0.25)
			FeelDirector.rumble(0.3, 0.7, 0.2)
			Juice.burst(player.global_position + Vector2(_dir * 7.0, -9), Color("fff0c2"), 16, 60.0)
			Sfx.play(&"molt_crack", FeelDirector.play.bind(&"crack", -4.0))
		Step.CRACK:
			step = Step.EMERGE
			player.visual_root.position.x = 0.0
			player.play_directional_anim(&"crawl")
			_skin = Exuvia.new(_dir)
			_skin.position = player.draw_anchor() + Vector2(0, 0)
			_skin.z_index = 0
			player.get_parent().add_child(_skin)
			if rig != null:
				rig.set_curl_target(0.0)
				rig.modulate = Color(1.35, 1.32, 1.18)
		Step.EMERGE:
			step = Step.SETTLE
			player.play_directional_anim(&"idle")
			if rig != null:
				create_tween().tween_property(rig, "modulate", Color.WHITE, Tuning.feel.molt_settle_s)
			if not MusicDirector.has_sting(&"sting_molt"):
				Juice.tone(0.5, -12.0)
		Step.SETTLE:
			step = Step.SHAKE
			_announce()
		Step.SHAKE:
			_done()


func _announce() -> void:
	if not GameState.TRAITS.has(_trait):
		return
	var nm := Loc.t(str(GameState.TRAITS[_trait]["name"])).to_upper()
	Juice.float_text(player.global_position + Vector2(0, -16), "%s %s" % [nm, ROMAN[clampi(_level, 0, 5)]], Color("FFE36E"))
	Juice.burst(player.global_position + Vector2(0, -8), Color("ffc860"), 10, 36.0)
	if not MusicDirector.has_sting(&"sting_molt"):
		Juice.tone(2.0, -6.0)
	if player.rig != null:
		player.rig.add_squash_impulse(1.0)


func _finish() -> void:
	_announce()
	_done()


func _done() -> void:
	state_machine.transition_to(&"Swim" if player.is_in_water() else &"Crawl")
